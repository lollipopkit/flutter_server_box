import 'dart:async';
import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/utils/sudo_password.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/server/server_exec.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/provider/container.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/res/status.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/src/rust/api/container.dart' as ffi;

import '../../helpers/route_fixture.dart';
import '../../helpers/rust_lib_helper.dart';

const _sid = 'box';

/// Answers each refresh batch with one segment per command it holds, after
/// the gate [hold] returns for it, if any.
final class _Exec implements CommandExec {
  final scripts = <String>[];
  final stdins = <String?>[];
  Future<void>? Function(String script)? hold;
  ExecResult? Function(String script, String? stdin)? onRun;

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
    scripts.add(script);
    stdins.add(stdin);
    await hold?.call(script);
    if (onRun?.call(script, stdin) case final custom?) return custom;
    final sep = RegExp('${RegExp.escape(ffi.containerSeparatorPrefix())}_\\d+_\\d+')
        .firstMatch(script)
        ?.group(0);
    if (sep == null) return const ExecResult(exitCode: 0, stdout: '', stderr: '');
    final segments = [
      if (script.contains('docker version')) '{"Client":{"Version":"24.0.0"}}',
      if (script.contains('docker ps')) '',
      if (script.contains('docker image ls')) '',
    ];
    return ExecResult(exitCode: 0, stdout: segments.join('$sep\n0\n'), stderr: '');
  }
}

final class _Server extends ServerNotifier {
  _Server(this.exec);

  final _Exec exec;

  @override
  ServerState build(String id) =>
      ServerState(spi: sshServerFixture(id: id, name: id).spi, status: InitStatus.status);

  @override
  Future<CommandExec> ensureExec({VoidCallback? onSshDial}) async => exec;

  @override
  bool isExecCurrent(CommandExec exec, Spi spi) => state.spi == spi;

  /// An edit that keeps the id and moves the route.
  void move() => state = state.copyWith(
    spi: state.spi.copyWith(routes: const [ServerRoute(nodeId: '$_sid:ssh-moved')]),
  );
}

bool _runs(String s, String kind) => s.contains('docker $kind');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUpAll(() async {
    await initRustLibForTest();
    tempDir = await Directory.systemTemp.createTemp('sbm-container-');
    Paths.doc = tempDir.path;
  });

  tearDownAll(() async => tempDir.delete(recursive: true));

  late _Exec exec;
  late ProviderContainer container;

  setUp(() async {
    SqliteDb.openInMemory();
    await Stores.init();
    Stores.setting.containerTrySudo.put(false);
    Stores.setting.containerParseStat.put(false);
    exec = _Exec();
    container = ProviderContainer(
      overrides: [serverProvider(_sid).overrideWith(() => _Server(exec))],
    );
    // Auto-dispose: held the way the page holds it.
    container.listen(containerProvider(_sid), (_, _) {});
  });

  tearDown(() async {
    container.dispose();
    await getIt.reset();
    await SqliteDb.close();
  });

  _Server server() => container.read(serverProvider(_sid).notifier) as _Server;
  ContainerNotifier notifier() => container.read(containerProvider(_sid).notifier);

  test('a command superseded by a server change still releases its log', () async {
    final refreshGate = Completer<void>();
    final commandGate = Completer<void>();
    exec.hold = (s) {
      if (_runs(s, 'ps') && !refreshGate.isCompleted) return refreshGate.future;
      if (s.contains('docker stop')) return commandGate.future;
      return null;
    };
    final n = notifier();
    final refresh = n.refreshContainers(isAuto: true);
    await pumpEventQueue();
    final command = n.run('docker stop web', refreshTarget: null);
    await pumpEventQueue();
    expect(container.read(containerProvider(_sid)).runLog, isNotNull);

    server().move();
    refreshGate.complete();
    await refresh;
    commandGate.complete();
    await command;
    await pumpEventQueue();

    expect(container.read(containerProvider(_sid)).runLog, isNull);
    // The retry queued behind the command ran once the log was released.
    expect(exec.scripts.where((s) => _runs(s, 'ps')), hasLength(2));
    expect(await n.run('docker start web', refreshTarget: null), isNull);
  });

  test('a manual refresh queued behind a restarted one still runs', () async {
    final gate = Completer<void>();
    exec.hold = (s) => _runs(s, 'ps') && !gate.isCompleted ? gate.future : null;
    final n = notifier();
    final auto = n.refreshContainers(isAuto: true);
    await pumpEventQueue();
    final images = n.refreshImages();

    server().move();
    gate.complete();
    await auto;
    expect(await images, isNull);
    expect(exec.scripts.where((s) => _runs(s, 'image ls')), hasLength(1));
    expect(container.read(containerProvider(_sid)).images, isNotNull);
  });

  test('a restart queued behind a command keeps the other target queued', () async {
    final refreshGate = Completer<void>();
    final commandGate = Completer<void>();
    exec.hold = (s) {
      if (_runs(s, 'ps') && !refreshGate.isCompleted) return refreshGate.future;
      if (s.contains('docker pull')) return commandGate.future;
      return null;
    };
    final n = notifier();
    final refresh = n.refreshContainers(isAuto: true);
    await pumpEventQueue();
    final command = n.run('docker pull nginx', refreshTarget: null);
    await pumpEventQueue();
    final images = n.refreshImages();

    server().move();
    refreshGate.complete();
    await refresh;
    commandGate.complete();
    await command;

    expect(await images, isNull);
    await pumpEventQueue();
    expect(exec.scripts.where((s) => _runs(s, 'ps')), hasLength(2));
    expect(exec.scripts.where((s) => _runs(s, 'image ls')), hasLength(1));
  });

  test('a server change drops the runtime version cached for the old host', () async {
    final n = notifier();
    await n.refreshContainers();
    expect(container.read(containerProvider(_sid)).version, '24.0.0');

    final gate = Completer<void>();
    exec.scripts.clear();
    exec.hold = (s) => !gate.isCompleted ? gate.future : null;
    final pending = n.refreshContainers();
    await pumpEventQueue();
    expect(exec.scripts.single.contains('docker version'), isFalse);

    server().move();
    gate.complete();
    await pending;
    expect(exec.scripts.last.contains('docker version'), isTrue);
  });

  group('saved sudo password lifecycle (#2168)', () {
    setUp(() {
      Stores.setting.containerTrySudo.put(true);
      SudoPassword.forgetAll();
    });

    tearDown(SudoPassword.forgetAll);

    test(
      'refreshDiskUsage and auto-refresh reuse saved password, stop after rejection, stay blocked across typed recovery, and resume when saved password changes',
      () async {
        const goodPw = 'good-pw';
        const badPw = 'bad-pw';
        SudoPassword.save(_sid, goodPw);

        // Non-root user without direct docker socket access: the unprivileged
        // `docker ps` probe fails with permission denied so `_requiresSudo`
        // resolves to true.
        exec.onRun = (script, stdin) {
          if (!script.contains('sudo -S') && script.contains('docker ps')) {
            return const ExecResult(
              exitCode: 1,
              stdout: '',
              stderr:
                  'permission denied while trying to connect to the Docker daemon socket\n',
            );
          }
          if (script.contains('sudo -S')) {
            if (stdin != '$goodPw\n') {
              return const ExecResult(
                exitCode: 1,
                stdout: '',
                stderr: 'Sorry, try again.\n',
              );
            }
            if (script.contains('system df')) {
              return const ExecResult(
                exitCode: 0,
                stdout:
                    '{"Type":"Images","TotalCount":"2","Active":"1","Size":"100MB","Reclaimable":"50MB (50%)"}\n',
                stderr: '',
              );
            }
          }
          return null;
        };

        final n = notifier();
        // Initial manual refresh succeeds with saved password.
        expect(await n.refreshContainers(), isNull);

        // refreshDiskUsage reuses the saved password (not only `typed`).
        await n.refreshDiskUsage();
        expect(container.read(containerProvider(_sid)).diskUsage, isNotNull);

        // Auto refresh reuses the saved password.
        exec.scripts.clear();
        expect(await n.refreshContainers(isAuto: true), isNull);
        expect(exec.scripts.where((s) => _runs(s, 'ps')), hasLength(1));

        // Interactive terminal command uses interactive `sudo` (no `-S -p ''`)
        // and sets needSudo = true so the PTY prompt remains visible.
        final prepared = await n.prepareInteractiveCommand('docker logs web');
        expect(prepared, isNotNull);
        expect(prepared!.needSudo, isTrue);
        expect(prepared.command, startsWith('sudo env '));
        expect(prepared.command, isNot(contains("-p ''")));

        // Replace saved password with a wrong one -> rejected once, then
        // unattended auto-refresh stops retrying that bad saved password.
        SudoPassword.save(_sid, badPw);
        final err = await n.refreshContainers(isAuto: true);
        expect(err?.type, ContainerErrType.sudoPasswordIncorrect);

        exec.scripts.clear();
        expect(await n.refreshContainers(isAuto: true), isNull);
        expect(exec.scripts, isEmpty);

        // Manually supplying the correct password without remembering it must
        // NOT unblock the known-bad saved password for later auto-refreshes.
        Stores.setting.rememberPwdInMem.put(false);
        expect(await n.refreshContainers(password: goodPw), isNull);
        exec.scripts.clear();
        expect(await n.refreshContainers(isAuto: true), isNull);
        expect(exec.scripts, isEmpty);

        // Updating the saved password to the valid one immediately unblocks
        // unattended auto-refresh without needing a full server reload.
        SudoPassword.save(_sid, goodPw);
        expect(await n.refreshContainers(isAuto: true), isNull);
        expect(exec.scripts.where((s) => _runs(s, 'ps')), hasLength(1));

        // A late disk-usage rejection for a stale saved password must not
        // clear a newer valid typed password remembered meanwhile.
        const stalePw = 'stale-pw';
        Stores.setting.rememberPwdInMem.put(true);
        SudoPassword.forgetAll();
        SudoPassword.save(_sid, stalePw);
        exec.scripts.clear();
        final dfGate = Completer<void>();
        exec.hold = (s) => s.contains('system df') && !dfGate.isCompleted
            ? dfGate.future
            : null;
        final lateDf = n.refreshDiskUsage();
        await pumpEventQueue();
        expect(exec.scripts.any((s) => s.contains('system df')), isTrue);
        SudoPassword.remember(_sid, goodPw);
        dfGate.complete();
        await lateDf;
        expect(SudoPassword.typed(_sid), goodPw);
      },
    );
  });
}
