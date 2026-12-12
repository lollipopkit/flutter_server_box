import 'dart:async';
import 'dart:io';

import 'package:dartssh2/dartssh2.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:fl_pi_llm/fl_pi_llm.dart' show LlmException;
import 'package:fl_tty/fl_tty.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/local/device.dart';
import 'package:server_box/core/ssh/adhoc_prompt.dart';
import 'package:server_box/core/ssh/host_keys.dart';
import 'package:server_box/data/model/ai/agent_command.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/provider/ai/adhoc_ssh.dart';
import 'package:server_box/data/provider/ai/global_agent_tools.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/store/stores.dart';

import '../../helpers/route_fixture.dart';
import '../../helpers/rust_lib_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUpAll(() async {
    await initRustLibForTest();
    tempDir = await Directory.systemTemp.createTemp('sbm-agent-tool-svc-');
    Paths.doc = tempDir.path;
  });

  tearDownAll(() async => tempDir.delete(recursive: true));

  setUp(() async {
    SqliteDb.openInMemory();
    await Stores.init();
  });

  tearDown(() async {
    await getIt.reset();
    await SqliteDb.close();
  });

  group('GlobalAgentToolService dispatch', () {
    late Spi remoteSpi;
    late _FakeExec exec;
    late _ExecNotifier notifier;
    late ProviderContainer container;
    GlobalAgentToolService service() =>
        container.read(globalAgentToolServiceProvider);

    setUp(() {
      exec = _FakeExec();
      notifier = _ExecNotifier(exec);
      remoteSpi = seedSshServer(
        name: 'Prod',
        id: 'srv-prod',
        host: '10.0.0.10',
        port: 22,
        user: 'root',
      );
      container = ProviderContainer(
        overrides: [
          serverProvider(remoteSpi.id).overrideWith(() => notifier),
        ],
      );
      container.read(serversProvider);
    });

    tearDown(() => container.dispose());

    test('dispatches run_shell_command to server exec', () async {
      exec.stdout = 'hello world\n';
      exec.stderr = 'warn\n';
      exec.exitCode = 0;

      final result = await service().execute(
        AgentCommand.forTool(
          kind: AgentToolKind.shell,
          args: const {'server_id': 'srv-prod', 'command': 'echo hello'},
        ),
      );

      expect(exec.commands, ['echo hello']);
      expect(result.succeeded, isTrue);
      expect(result.toolName, 'run_shell_command');
      expect(result.serverId, remoteSpi.id);
      final data = result.data as Map<String, Object?>;
      expect(data['stdout'], 'hello world\n');
      expect(data['stderr'], 'warn\n');
      expect(data['exit_code'], 0);
    });

    test('cancelling run_shell_command stops execution and marks cancelled', () async {
      exec.waitForCancel = true;
      final cancel = Completer<void>();

      final pending = service().execute(
        AgentCommand.forTool(
          kind: AgentToolKind.shell,
          args: const {'server_id': 'srv-prod', 'command': 'sleep 60'},
        ),
        cancel: cancel.future,
      );

      await exec.started.future;
      cancel.complete();

      final result = await pending;
      expect(result.cancelled, isTrue);
      expect(result.succeeded, isFalse);
      expect(result.summary, 'Command cancelled.');
    });

    test('dispatches serverbox list_servers and get_status', () async {
      final listResult = await service().execute(
        AgentCommand.forTool(
          kind: AgentToolKind.serverbox,
          args: const {'action': 'list_servers', 'server_id': ''},
        ),
      );
      expect(listResult.succeeded, isTrue);
      final servers = listResult.data as List<Object?>;
      expect(servers, hasLength(1));
      expect((servers.first as Map<String, Object?>)['id'], remoteSpi.id);

      final statusResult = await service().execute(
        AgentCommand.forTool(
          kind: AgentToolKind.serverbox,
          args: const {'action': 'get_status', 'server_id': 'srv-prod'},
        ),
      );
      expect(statusResult.succeeded, isTrue);
      expect(statusResult.serverId, remoteSpi.id);
      final status = statusResult.data as Map<String, Object?>;
      expect(status['id'], remoteSpi.id);
      expect(status['name'], remoteSpi.name);
    });

    test('dispatches ssh_connect validation errors', () async {
      await expectLater(
        service().execute(
          AgentCommand.forTool(
            kind: AgentToolKind.sshConnect,
            args: const {'host': '', 'user': 'root', 'port': 22},
          ),
        ),
        throwsA(isA<LlmException>()),
      );

      await expectLater(
        service().execute(
          AgentCommand.forTool(
            kind: AgentToolKind.sshConnect,
            args: const {'host': '10.0.0.2', 'user': 'root', 'port': 70000},
          ),
        ),
        throwsA(isA<LlmException>()),
      );
    });

    test('dispatches ssh_disconnect and closes open ad-hoc session', () async {
      final client = _FakeSshClient();
      final draft = AdHocSshSession.draftFor(
        host: '10.0.0.9',
        port: 22,
        user: 'deploy',
        credential: const AdHocSshCredential.password('pw'),
      );
      container
          .read(adHocSshSessionsProvider.notifier)
          .add(
            AdHocSshSession(
              id: 'sess-1',
              spi: draft.spi,
              sshNode: draft.node,
              sshCredential: draft.credential,
              client: client,
              nodeId: draft.node.id,
            ),
          );

      final result = await service().execute(
        AgentCommand.forTool(
          kind: AgentToolKind.sshDisconnect,
          args: const {'session_id': 'sess-1'},
        ),
      );

      expect(result.succeeded, isTrue);
      expect(client.closed, isTrue);
      expect(container.read(adHocSshSessionsProvider), isEmpty);

      // Disconnecting an already-closed session still succeeds.
      final again = await service().execute(
        AgentCommand.forTool(
          kind: AgentToolKind.sshDisconnect,
          args: const {'session_id': 'sess-1'},
        ),
      );
      expect(again.succeeded, isTrue);
      expect(again.summary, contains('No connection'));
    });

    test('throws UnsupportedError for unknown tool name', () async {
      final unknown = AgentCommand.fromToolCall(
        id: 'c-1',
        name: 'non_existent_tool',
        args: const {},
      );

      await expectLater(
        service().execute(unknown),
        throwsA(isA<UnsupportedError>()),
      );
    });
  });

  group('local exec gate and file caps', () {
    final hostLocalAvailable =
        LocalExec.forThisDevice() != null &&
        !(LocalExec.forThisDevice()?.inRootfs ?? true);
    final skipHostLocal = hostLocalAvailable
        ? null
        : 'host local exec is not available on this platform';

    late Spi remoteSpi;
    late Spi localSpi;
    late _FakeExec localExec;
    late _ExecNotifier localNotifier;
    late ProviderContainer container;
    GlobalAgentToolService service() =>
        container.read(globalAgentToolServiceProvider);

    setUp(() {
      localExec = _FakeExec();
      localNotifier = _ExecNotifier(localExec);
      remoteSpi = seedSshServer(
        name: 'Prod',
        id: 'srv-prod',
        host: '10.0.0.10',
        port: 22,
        user: 'root',
      );
      localSpi = seedLocalServer(name: 'This Mac', id: 'srv-local');
      container = ProviderContainer(
        overrides: [
          serverProvider(localSpi.id).overrideWith(() => localNotifier),
        ],
      );
      container.read(serversProvider);
    });

    tearDown(() => container.dispose());

    test('serverContexts hides local spi when LocalDevice is not offered', () async {
      await Stores.setting.agentLocalExec.set(false);
      expect(LocalDevice.isOffered, isFalse);

      final hidden = service().serverContexts().map((s) => s.id).toList();
      expect(hidden, [remoteSpi.id]);
      expect(hidden, isNot(contains(localSpi.id)));

      if (hostLocalAvailable) {
        await Stores.setting.agentLocalExec.set(true);
        expect(LocalDevice.isOffered, isTrue);
        final shown = service().serverContexts().map((s) => s.id).toList();
        expect(shown, containsAll([remoteSpi.id, localSpi.id]));
      }
    });

    test('rejects #local and configured Spi.local when LocalDevice is not offered', () async {
      await Stores.setting.agentLocalExec.set(false);

      await expectLater(
        service().execute(
          AgentCommand.forTool(
            kind: AgentToolKind.shell,
            args: const {'server_id': LocalDevice.id, 'command': 'echo hi'},
          ),
        ),
        throwsA(isA<LlmException>()),
      );

      await expectLater(
        service().execute(
          AgentCommand.forTool(
            kind: AgentToolKind.shell,
            args: const {'server_id': 'srv-local', 'command': 'echo hi'},
          ),
        ),
        throwsA(isA<LlmException>()),
      );
      expect(localNotifier.ensureExecCalls, 0);
    });

    test('get_status refuses configured Spi.local when LocalDevice is not offered', () async {
      await Stores.setting.agentLocalExec.set(false);
      await expectLater(
        service().execute(
          AgentCommand.forTool(
            kind: AgentToolKind.serverbox,
            args: const {'action': 'get_status', 'server_id': 'srv-local'},
          ),
        ),
        throwsA(isA<LlmException>()),
      );
    });

    test('read_file enforces maxReadBytes cap', () async {
      await Stores.setting.agentLocalExec.set(true);
      final target = File('${tempDir.path}/oversized_read.txt');
      final totalBytes = GlobalAgentToolService.maxReadBytes + 64;
      await target.writeAsString('A' * totalBytes);

      final result = await service().execute(
        AgentCommand.forTool(
          kind: AgentToolKind.readFile,
          args: {'server_id': LocalDevice.id, 'path': target.path},
        ),
      );

      expect(result.succeeded, isTrue);
      expect(result.truncated, isTrue);
      final data = result.data as Map<String, Object?>;
      expect(data['size_bytes'], totalBytes);
      expect(
        (data['content'] as String).length,
        GlobalAgentToolService.maxReadBytes,
      );
    }, skip: skipHostLocal);

    test('write_file writes within cap and rejects content over maxWriteBytes', () async {
      await Stores.setting.agentLocalExec.set(true);
      final target = File('${tempDir.path}/agent_write_test.txt');

      final ok = await service().execute(
        AgentCommand.forTool(
          kind: AgentToolKind.writeFile,
          args: {
            'server_id': LocalDevice.id,
            'path': target.path,
            'content': 'hello agent',
          },
        ),
      );
      expect(ok.succeeded, isTrue);
      expect(await target.readAsString(), 'hello agent');

      final oversized = File('${tempDir.path}/agent_write_oversized.txt');
      await expectLater(
        service().execute(
          AgentCommand.forTool(
            kind: AgentToolKind.writeFile,
            args: {
              'server_id': LocalDevice.id,
              'path': oversized.path,
              'content': 'B' * (GlobalAgentToolService.maxWriteBytes + 1),
            },
          ),
        ),
        throwsA(isA<LlmException>()),
      );
      expect(await oversized.exists(), isFalse);
    }, skip: skipHostLocal);
  });

  group('AdHocSshSessions.close', () {
    late ProviderContainer container;

    setUp(() {
      container = ProviderContainer();
    });

    tearDown(() => container.dispose());

    test('forgets host key when keepHostKey is false', () async {
      final client = _FakeSshClient();
      final draft = AdHocSshSession.draftFor(
        host: '10.0.0.21',
        port: 22,
        user: 'root',
        credential: const AdHocSshCredential.password('pw'),
      );
      final key = hostKeyStorageKeyForNode(draft.node.id, 'ssh-ed25519');
      await persistHostKeyFingerprint(key, 'SHA256:forget-me');
      expect(Stores.setting.sshKnownHostFingerprints.get()[key], isNotNull);

      final notifier = container.read(adHocSshSessionsProvider.notifier);
      notifier.add(
        AdHocSshSession(
          id: 's-drop',
          spi: draft.spi,
          sshNode: draft.node,
          sshCredential: draft.credential,
          client: client,
          nodeId: draft.node.id,
        ),
      );
      notifier.close('s-drop');
      // Wait for the queued host-key write started by close().
      await forgetHostKeyFingerprints('noop-flush');

      expect(client.closed, isTrue);
      expect(container.read(adHocSshSessionsProvider), isEmpty);
      expect(Stores.setting.sshKnownHostFingerprints.get()[key], isNull);
    });

    test('preserves host key when keepHostKey is true', () async {
      final client = _FakeSshClient();
      final draft = AdHocSshSession.draftFor(
        host: '10.0.0.22',
        port: 22,
        user: 'root',
        credential: const AdHocSshCredential.password('pw'),
      );
      final key = hostKeyStorageKeyForNode(draft.node.id, 'ssh-ed25519');
      await persistHostKeyFingerprint(key, 'SHA256:keep-me');

      final notifier = container.read(adHocSshSessionsProvider.notifier);
      notifier.add(
        AdHocSshSession(
          id: 's-keep',
          spi: draft.spi,
          sshNode: draft.node,
          sshCredential: draft.credential,
          client: client,
          nodeId: draft.node.id,
        ),
      );
      notifier.close('s-keep', keepHostKey: true);
      await forgetHostKeyFingerprints('noop-flush');

      expect(client.closed, isTrue);
      expect(container.read(adHocSshSessionsProvider), isEmpty);
      expect(
        Stores.setting.sshKnownHostFingerprints.get()[key],
        'SHA256:keep-me',
      );
    });

    Future<(AdHocSshSessions, String)> heldSession(String id, String ip) async {
      final draft = AdHocSshSession.draftFor(
        host: ip,
        port: 22,
        user: 'root',
        credential: const AdHocSshCredential.password('pw'),
      );
      final key = hostKeyStorageKeyForNode(draft.node.id, 'ssh-ed25519');
      await persistHostKeyFingerprint(key, 'SHA256:held');
      final notifier = container.read(adHocSshSessionsProvider.notifier)
        ..add(
          AdHocSshSession(
            id: id,
            spi: draft.spi,
            sshNode: draft.node,
            sshCredential: draft.credential,
            client: _FakeSshClient(),
            nodeId: draft.node.id,
          ),
        )
        ..hold(id)
        ..close(id);
      await forgetHostKeyFingerprints('noop-flush');
      expect(Stores.setting.sshKnownHostFingerprints.get()[key], 'SHA256:held');
      return (notifier, key);
    }

    test('a held session closed meanwhile keeps its key once committed', () async {
      final (notifier, key) = await heldSession('s-commit', '10.0.0.23');
      notifier
        ..commitHeld('s-commit')
        ..releaseHeld('s-commit');
      await forgetHostKeyFingerprints('noop-flush');
      expect(Stores.setting.sshKnownHostFingerprints.get()[key], 'SHA256:held');
    });

    test('one save ending leaves the hold another save still needs', () async {
      final (notifier, key) = await heldSession('s-two', '10.0.0.25');
      notifier
        ..hold('s-two')
        ..releaseHeld('s-two');
      await forgetHostKeyFingerprints('noop-flush');
      expect(Stores.setting.sshKnownHostFingerprints.get()[key], 'SHA256:held');
      notifier.releaseHeld('s-two');
      await forgetHostKeyFingerprints('noop-flush');
      expect(Stores.setting.sshKnownHostFingerprints.get()[key], isNull);
    });

    test('a held session closed meanwhile loses its key once released', () async {
      final (notifier, key) = await heldSession('s-release', '10.0.0.24');
      notifier.releaseHeld('s-release');
      await forgetHostKeyFingerprints('noop-flush');
      expect(Stores.setting.sshKnownHostFingerprints.get()[key], isNull);
    });
  });
}

class _ExecNotifier extends ServerNotifier {
  _ExecNotifier(this.exec);

  final CommandExec exec;
  int ensureExecCalls = 0;

  @override
  Future<CommandExec> ensureExec({VoidCallback? onSshDial}) async {
    ensureExecCalls++;
    return exec;
  }

  @override
  bool isExecCurrent(CommandExec candidate, Spi expected) =>
      identical(candidate, exec);
}

class _FakeExec implements CommandExec {
  final List<String> commands = [];
  String stdout = '';
  String stderr = '';
  int? exitCode = 0;
  bool waitForCancel = false;
  final Completer<void> started = Completer<void>();

  @override
  Future<ExecResult> run(
    String script, {
    String? entry,
    Map<String, String>? env,
    String? stdin,
    OnExecOutput? onStdout,
    OnExecOutput? onStderr,
    Future<void>? cancel,
  }) async {
    commands.add(script);
    if (!started.isCompleted) started.complete();
    if (waitForCancel && cancel != null) {
      await cancel;
      return const ExecResult(exitCode: null, stdout: '', stderr: '');
    }
    if (stdout.isNotEmpty) onStdout?.call(stdout);
    if (stderr.isNotEmpty) onStderr?.call(stderr);
    return ExecResult(exitCode: exitCode, stdout: stdout, stderr: stderr);
  }
}

class _FakeSshClient implements SSHClient {
  bool closed = false;

  @override
  bool get isClosed => closed;

  @override
  void close() {
    closed = true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
