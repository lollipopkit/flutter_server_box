import 'dart:convert';
import 'dart:io';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/file/backend/sftp_escalation.dart';
import 'package:server_box/data/file/backend/sftp_sudo.dart';
import 'package:server_box/data/file/ssh_file_edit.dart';
import 'package:server_box/data/model/file/file_backend.dart';
import 'package:server_box/data/model/server/server_exec.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/src/rust/api/files.dart' as files;

import '../../helpers/route_fixture.dart';
import '../../helpers/rust_lib_helper.dart';
import '../../helpers/test_db.dart';

final class _RemoteNode {
  _RemoteNode.file(
    this.content, {
    required this.mtimeSecs,
    this.mode = 0x1A4, // 0644
    this.readableWithoutSudo = true,
    this.writableWithoutSudo = true,
    this.statWithoutSudo = true,
  }) : kind = FileKind.file,
       linkTarget = null;

  _RemoteNode.link(this.linkTarget)
    : kind = FileKind.link,
      content = '',
      mtimeSecs = 0,
      mode = 0x1FF,
      readableWithoutSudo = true,
      writableWithoutSudo = true,
      statWithoutSudo = true;

  _RemoteNode.other()
    : kind = FileKind.other,
      content = '',
      mtimeSecs = 1000,
      mode = 0x1A4,
      linkTarget = null,
      readableWithoutSudo = true,
      writableWithoutSudo = true,
      statWithoutSudo = true;

  FileKind kind;
  String content;
  int mtimeSecs;
  int mode;
  String? linkTarget;
  bool readableWithoutSudo;
  bool writableWithoutSudo;
  bool statWithoutSudo;

  int get size => utf8.encode(content).length;
}

final class _FakeRemoteBackend implements FileBackend {
  _FakeRemoteBackend({
    Map<String, _RemoteNode>? sharedNodes,
    this.escalation,
  }) : nodes = sharedNodes ?? <String, _RemoteNode>{};

  final Map<String, _RemoteNode> nodes;
  final SftpEscalation? escalation;
  int writeTick = 10;

  @override
  FileBackendTraits get traits => const FileBackendTraits(
    permissions: true,
    symlinks: true,
    sudoFallback: true,
  );

  @override
  FileBackend withoutEscalation() =>
      escalation == null ? this : _FakeRemoteBackend(sharedNodes: nodes);

  String? _resolveTarget(String path, {required bool requireAuth}) {
    var cur = path;
    for (var hops = 0; hops < 16; hops++) {
      final node = nodes[cur];
      if (node == null) return null;
      if (requireAuth && !node.statWithoutSudo) {
        throw SftpStatusError(SftpStatusCode.permissionDenied, 'denied');
      }
      if (node.kind != FileKind.link) return cur;
      cur = node.linkTarget!;
    }
    throw SftpStatusError(SftpStatusCode.failure, 'symlink loop');
  }

  @override
  Future<String> resolvePath(String path) => escalate(
    escalation: escalation,
    normal: () async {
      final resolved = _resolveTarget(path, requireAuth: true);
      if (resolved == null) {
        throw SftpStatusError(SftpStatusCode.noSuchFile, 'missing');
      }
      return resolved;
    },
    sudoCommand: () => files.filesResolvePathCommand(path: path),
    fromOutput: (out) => files.filesParseResolvedPath(output: out),
  );

  @override
  Future<FileEntry?> stat(String path, {bool followLinks = false}) => escalate(
    escalation: escalation,
    normal: () async {
      final direct = nodes[path];
      if (direct == null) return null;
      if (!direct.statWithoutSudo) {
        throw SftpStatusError(SftpStatusCode.permissionDenied, 'denied');
      }
      if (!followLinks && direct.kind == FileKind.link) {
        return FileEntry(name: path.split('/').last, kind: FileKind.link);
      }
      final targetPath = _resolveTarget(path, requireAuth: true);
      if (targetPath == null) return null;
      final f = nodes[targetPath]!;
      return FileEntry(
        name: path.split('/').last,
        kind: f.kind,
        size: f.kind == FileKind.file ? f.size : null,
        mode: f.mode,
        modified: DateTime.fromMillisecondsSinceEpoch(f.mtimeSecs * 1000),
      );
    },
    sudoCommand: () =>
        files.filesSudoStatCommand(path: path, followLinks: followLinks),
    fromOutput: (_) => throw UnimplementedError('rawBackend should be used'),
  );

  @override
  Stream<List<int>> read(String path, {int offset = 0}) async* {
    final targetPath = _resolveTarget(path, requireAuth: true);
    if (targetPath == null) {
      throw SftpStatusError(SftpStatusCode.noSuchFile, 'missing');
    }
    final f = nodes[targetPath]!;
    if (!f.readableWithoutSudo) {
      throw SftpStatusError(SftpStatusCode.permissionDenied, 'denied');
    }
    yield utf8.encode(f.content).sublist(offset);
  }

  @override
  Future<void> write(
    String path,
    Stream<List<int>> Function() open, {
    int? size,
    void Function(String staging)? onStaging,
    void Function(FileEntry entry)? onWrittenEntry,
    bool replace = true,
  }) async {
    final existing = nodes[path];
    if (existing != null && !existing.writableWithoutSudo) {
      throw SftpStatusError(SftpStatusCode.permissionDenied, 'denied');
    }
    final staging = '$path.staging';
    final chunks = <int>[];
    await for (final chunk in open()) {
      chunks.addAll(chunk);
    }
    final text = utf8.decode(chunks);
    nodes[staging] = _RemoteNode.file(
      text,
      mtimeSecs: (existing?.mtimeSecs ?? 2000) + writeTick,
      mode: 0x1A4, // default umask 0644 before carryModeToStaging
    );
    await carryModeToStaging(this, staging, path);
    final stagedNode = nodes.remove(staging)!;
    final stagedEntry = FileEntry(
      name: path.split('/').last,
      kind: FileKind.file,
      size: stagedNode.size,
      mode: stagedNode.mode,
      modified: DateTime.fromMillisecondsSinceEpoch(
        stagedNode.mtimeSecs * 1000,
      ),
    );
    nodes[path] = stagedNode;
    onWrittenEntry?.call(stagedEntry);
  }

  @override
  Future<List<String>> reachableRoots() async => const [];
  @override
  Future<List<FileEntry>> list(String path) async => const [];
  @override
  Future<void> mkdir(String path) async {}
  @override
  Future<void> remove(String path, {bool recursive = false}) async {}
  @override
  Future<void> rename(String from, String to, {bool replace = true}) async {}
  @override
  Future<void> chmod(String path, int mode) async {
    nodes[path]?.mode = mode;
  }

  @override
  Future<void> close() async {}
}

final class _BombEscalation implements SftpEscalation {
  int confirmCalls = 0;

  @override
  bool get available => true;
  @override
  bool get always => false;
  @override
  Future<bool> confirmRetry() async {
    confirmCalls++;
    return false;
  }

  @override
  Future<String> run(String command) =>
      throw StateError('Escalation on outer backend should never run');
  @override
  void onEscalated() {}
}

void main() {
  setUpAll(initRustLibForTest);

  late Directory localDir;
  late _FakeRemoteBackend backend;
  late ValueNotifier<bool> sudoMode;
  late Spi spi;
  late List<String?> passwordPrompts;
  late int passwordAskCalls;
  late int sudoConfirmCalls;
  late bool sudoConfirmAnswer;

  String localAt(String name) => '${localDir.path}/$name';

  SftpSudoHelper makeSudoHelper() => SftpSudoHelper(
    spi: spi,
    askPassword: () async {
      passwordAskCalls++;
      return passwordPrompts.isEmpty ? null : passwordPrompts.removeAt(0);
    },
    exec: _FnExec((script) async {
      if (!script.contains('secret-pwd')) {
        return const ExecResult(exitCode: 1, stdout: '', stderr: 'Sorry, try again.');
      }
      var unquoted = script;
      while (unquoted.contains(r"'\''")) {
        unquoted = unquoted.replaceAll(r"'\''", "'");
      }
      // Atomic sudo write script via heredoc (`__SB_SUDO_B64_EOF__`).
      if (script.contains('__SB_SUDO_B64_EOF__')) {
        final b64Match = RegExp(
          r"<<'__SB_SUDO_B64_EOF__' > [^\n]+\n([A-Za-z0-9+/=]*)\n__SB_SUDO_B64_EOF__",
        ).firstMatch(script);
        final pathMatch = RegExp(r"p='([^']+)'").firstMatch(unquoted);
        final rawPath = pathMatch!.group(1)!;
        final targetPath =
            backend._resolveTarget(rawPath, requireAuth: false) ?? rawPath;
        final decoded = utf8.decode(base64Decode(b64Match!.group(1)!));
        final existing = backend.nodes[targetPath];
        final _RemoteNode writtenNode;
        if (existing != null) {
          existing
            ..content = decoded
            ..mtimeSecs += backend.writeTick;
          writtenNode = existing;
        } else {
          writtenNode = _RemoteNode.file(decoded, mtimeSecs: 3000);
          backend.nodes[targetPath] = writtenNode;
        }
        final modeOct = writtenNode.mode.toRadixString(8);
        final record =
            'f\x00$modeOct\x00f\x00${writtenNode.size}\x00${writtenNode.mtimeSecs}\x00';
        return ExecResult(
          exitCode: 0,
          stdout: '__sb_out__${record}__sb_ok__',
          stderr: '',
        );
      }
      // Stat command framed with OUT_MARK / OK_MARK.
      if (unquoted.contains(files.filesStatMarkers().absentMark)) {
        final pathMatch = RegExp(r"path='([^']+)'").firstMatch(unquoted);
        final rawPath = pathMatch?.group(1) ?? '';
        final targetPath = backend._resolveTarget(rawPath, requireAuth: false);
        final f = targetPath == null ? null : backend.nodes[targetPath];
        if (f == null) {
          final mark = files.filesStatMarkers().absentMark;
          return ExecResult(
            exitCode: 0,
            stdout: '__sb_out__${mark}__sb_ok__',
            stderr: '',
          );
        }
        final name = rawPath.split('/').last;
        final kindCode = f.kind == FileKind.file
            ? 'f'
            : f.kind == FileKind.dir
            ? 'd'
            : 'u';
        final modeOct = f.mode.toRadixString(8);
        final record =
            '$name\x00$modeOct\x00$kindCode\x00${f.size}\x00${f.mtimeSecs}\x00';
        return ExecResult(
          exitCode: 0,
          stdout: '__sb_out__${record}__sb_ok__',
          stderr: '',
        );
      }
      // Binary-safe framed sudo read (`head -c ... < "$p" | base64`).
      if (unquoted.contains('| base64')) {
        final pathMatch = RegExp(r"p='([^']+)'").firstMatch(unquoted);
        final maxMatch = RegExp(r'-le (\d+)').firstMatch(unquoted);
        final rawPath = pathMatch!.group(1)!;
        final maxBytes = int.parse(maxMatch!.group(1)!);
        final targetPath = backend._resolveTarget(rawPath, requireAuth: false)!;
        final f = backend.nodes[targetPath]!;
        final raw = utf8.encode(f.content);
        final payload = raw.length <= maxBytes
            ? '${raw.length}\n${base64Encode(raw)}\n'
            : '${raw.length}\n';
        return ExecResult(
          exitCode: 0,
          stdout: 'sudo lecture\n__sb_out__${payload}__sb_ok__',
          stderr: '',
        );
      }
      throw StateError('Unhandled sudo script: $script');
    }),
  );

  setUp(() async {
    await openTestDb();
    spi = seedSshServer(name: 'box', id: 'box', host: '10.0.0.1', user: 'alice');
    localDir = await Directory.systemTemp.createTemp('sb-ssh-edit-');
    backend = _FakeRemoteBackend();
    sudoMode = ValueNotifier<bool>(false);
    passwordPrompts = [];
    passwordAskCalls = 0;
    sudoConfirmCalls = 0;
    sudoConfirmAnswer = true;
  });

  tearDown(() async {
    sudoMode.dispose();
    if (await localDir.exists()) await localDir.delete(recursive: true);
    await closeTestDb();
  });

  SshFileEdit makeCoordinator({FileBackend? customBackend}) => SshFileEdit(
    backend: customBackend ?? backend,
    sudoHelper: makeSudoHelper(),
    sudoMode: sudoMode,
    confirmSudoRetry: () async {
      sudoConfirmCalls++;
      return sudoConfirmAnswer;
    },
  );

  test(
    'uses live stat at open and refreshes baseline across multiple saves',
    () async {
      backend.nodes['/app/config.yaml'] = _RemoteNode.file(
        'v1',
        mtimeSecs: 500,
      );
      final local = localAt('config.yaml');
      final opened = await makeCoordinator().open(
        remotePath: '/app/config.yaml',
        localPath: local,
        maxBytes: 1024,
      );
      final session = (opened as SshFileEditOpened).session;
      expect(await File(local).readAsString(), 'v1');

      var overwritePrompts = 0;
      await File(local).writeAsString('v2');
      expect(
        await session.save(
          local,
          confirmOverwrite: () async {
            overwritePrompts++;
            return true;
          },
        ),
        isTrue,
      );
      expect(overwritePrompts, 0);
      expect(backend.nodes['/app/config.yaml']!.content, 'v2');

      await File(local).writeAsString('v3');
      expect(
        await session.save(
          local,
          confirmOverwrite: () async {
            overwritePrompts++;
            return true;
          },
        ),
        isTrue,
      );
      expect(overwritePrompts, 0);
      expect(backend.nodes['/app/config.yaml']!.content, 'v3');

      backend.nodes['/app/config.yaml']!
        ..content = 'remote-v4'
        ..mtimeSecs += 1;
      await File(local).writeAsString('local-v4');

      expect(
        await session.save(
          local,
          confirmOverwrite: () async {
            overwritePrompts++;
            return false;
          },
        ),
        isFalse,
      );
      expect(overwritePrompts, 1);
      expect(backend.nodes['/app/config.yaml']!.content, 'remote-v4');

      expect(
        await session.save(
          local,
          confirmOverwrite: () async {
            overwritePrompts++;
            return true;
          },
        ),
        isTrue,
      );
      expect(overwritePrompts, 2);
      expect(backend.nodes['/app/config.yaml']!.content, 'local-v4');
    },
  );

  test(
    'saving through a symlink preserves the symlink and 0600 target permissions and detects target edits',
    () async {
      backend.nodes['/srv/shared/.env'] = _RemoteNode.file(
        'SECRET=1',
        mtimeSecs: 1000,
        mode: 0x180, // 0600
      );
      backend.nodes['/srv/app/.env'] = _RemoteNode.link('/srv/shared/.env');

      final local = localAt('.env');
      final opened = await makeCoordinator().open(
        remotePath: '/srv/app/.env',
        localPath: local,
        maxBytes: 1024,
      );
      final session = (opened as SshFileEditOpened).session;

      await File(local).writeAsString('SECRET=2');
      expect(
        await session.save(local, confirmOverwrite: () async => true),
        isTrue,
      );

      // Symlink stays a symlink; target gets new content and keeps 0600 mode!
      expect(backend.nodes['/srv/app/.env']!.kind, FileKind.link);
      expect(backend.nodes['/srv/shared/.env']!.content, 'SECRET=2');
      expect(backend.nodes['/srv/shared/.env']!.mode, 0x180);

      // Same-second target size change is detected through the symlink.
      backend.nodes['/srv/shared/.env']!.content = 'SECRET=external-longer';
      await File(local).writeAsString('SECRET=3');
      var prompted = 0;
      expect(
        await session.save(
          local,
          confirmOverwrite: () async {
            prompted++;
            return false;
          },
        ),
        isFalse,
      );
      expect(prompted, 1);
    },
  );

  test('refuses non-regular files such as device nodes and FIFOs', () async {
    backend.nodes['/dev/zero'] = _RemoteNode.other();
    final result = await makeCoordinator().open(
      remotePath: '/dev/zero',
      localPath: localAt('zero'),
      maxBytes: 1024,
    );
    expect(result, isA<SshFileEditUnsupported>());
  });

  test('detects remote deletion after open as a conflict', () async {
    backend.nodes['/tmp/ephemeral.txt'] = _RemoteNode.file(
      'initial',
      mtimeSecs: 1000,
    );
    final local = localAt('ephemeral.txt');
    final opened = await makeCoordinator().open(
      remotePath: '/tmp/ephemeral.txt',
      localPath: local,
      maxBytes: 1024,
    );
    final session = (opened as SshFileEditOpened).session;

    backend.nodes.remove('/tmp/ephemeral.txt');
    await File(local).writeAsString('recreated');

    var prompted = 0;
    expect(
      await session.save(
        local,
        confirmOverwrite: () async {
          prompted++;
          return false;
        },
      ),
      isFalse,
    );
    expect(prompted, 1);
    expect(backend.nodes.containsKey('/tmp/ephemeral.txt'), isFalse);
  });

  test(
    'bypasses outer backend escalation, handles cancelled sudo cleanly, and asks password once per action',
    () async {
      final bomb = _BombEscalation();
      final wrapped = _FakeRemoteBackend(
        sharedNodes: backend.nodes,
        escalation: bomb,
      );
      backend.nodes['/root/secret.conf'] = _RemoteNode.file(
        'root-v1',
        mtimeSecs: 700,
        statWithoutSudo: false,
        readableWithoutSudo: false,
        writableWithoutSudo: false,
      );
      final local = localAt('secret.conf');

      // Declining "Try sudo?" at open returns SshFileEditCancelled without
      // touching outer backend's escalation or throwing an error.
      sudoConfirmAnswer = false;
      final declined = await makeCoordinator(customBackend: wrapped).open(
        remotePath: '/root/secret.conf',
        localPath: local,
        maxBytes: 1024,
      );
      expect(declined, isA<SshFileEditCancelled>());
      expect(bomb.confirmCalls, 0);
      expect(sudoConfirmCalls, 1);

      // Accepting "Try sudo?" asks password once for both stat and download.
      sudoConfirmAnswer = true;
      passwordPrompts = ['secret-pwd'];
      passwordAskCalls = 0;
      final opened = await makeCoordinator(customBackend: wrapped).open(
        remotePath: '/root/secret.conf',
        localPath: local,
        maxBytes: 1024,
      );
      final session = (opened as SshFileEditOpened).session;
      expect(passwordAskCalls, 1);
      expect(sudoMode.value, isTrue);
      expect(await File(local).readAsString(), 'root-v1');

      // Save >100 KiB payload over sudo with a single password prompt.
      final largePayload = 'x' * (110 * 1024);
      backend.nodes['/root/secret.conf']!
        ..content = 'root-external'
        ..mtimeSecs = 705;
      await File(local).writeAsString(largePayload);
      passwordPrompts = ['secret-pwd'];
      passwordAskCalls = 0;

      var overwriteAsked = 0;
      final saved = await session.save(
        local,
        confirmOverwrite: () async {
          overwriteAsked++;
          return true;
        },
      );
      expect(saved, isTrue);
      expect(overwriteAsked, 1);
      expect(passwordAskCalls, 1);
      expect(backend.nodes['/root/secret.conf']!.content.length, 110 * 1024);
    },
  );

  test(
    'refreshes baseline when read-stage sudo escalation occurs after an external write',
    () async {
      backend.nodes['/etc/shadow_cfg'] = _RemoteNode.file(
        'old',
        mtimeSecs: 800,
        statWithoutSudo: true,
        readableWithoutSudo: false,
        writableWithoutSudo: false,
      );
      final coord = SshFileEdit(
        backend: backend,
        sudoHelper: makeSudoHelper(),
        sudoMode: sudoMode,
        confirmSudoRetry: () async {
          // Simulate remote update while user is answering the sudo prompt.
          backend.nodes['/etc/shadow_cfg']!
            ..content = 'updated-during-prompt'
            ..mtimeSecs = 820;
          return true;
        },
      );
      final local = localAt('shadow_cfg');
      passwordPrompts = ['secret-pwd'];

      final opened = await coord.open(
        remotePath: '/etc/shadow_cfg',
        localPath: local,
        maxBytes: 1024,
      );
      final session = (opened as SshFileEditOpened).session;
      expect(await File(local).readAsString(), 'updated-during-prompt');

      // Saving should NOT false-alarm because baseline was refreshed to 820!
      await File(local).writeAsString('edited-after');
      passwordPrompts = ['secret-pwd'];
      var overwriteAsked = 0;
      expect(
        await session.save(
          local,
          confirmOverwrite: () async {
            overwriteAsked++;
            return true;
          },
        ),
        isTrue,
      );
      expect(overwriteAsked, 0);
    },
  );

  test(
    'escalates to sudo instead of overwriting symlink when symlink target requires root',
    () async {
      backend.nodes['/root/secret.conf'] = _RemoteNode.file(
        'v1',
        mtimeSecs: 500,
        mode: 0x180,
        statWithoutSudo: false,
        readableWithoutSudo: false,
        writableWithoutSudo: false,
      );
      backend.nodes['/srv/app/linked.conf'] = _RemoteNode.link(
        '/root/secret.conf',
      );
      sudoMode.value = true;
      passwordPrompts = ['secret-pwd'];

      final local = localAt('linked.conf');
      final opened = await makeCoordinator().open(
        remotePath: '/srv/app/linked.conf',
        localPath: local,
        maxBytes: 1024,
      );
      final session = (opened as SshFileEditOpened).session;

      // User toggles sudo mode off before saving; resolvePath throws permission
      // denied and escalates back to sudo without replacing the symlink.
      sudoMode.value = false;
      await File(local).writeAsString('v2');
      passwordPrompts = ['secret-pwd'];

      expect(
        await session.save(local, confirmOverwrite: () async => true),
        isTrue,
      );
      expect(backend.nodes['/srv/app/linked.conf']!.kind, FileKind.link);
      expect(backend.nodes['/root/secret.conf']!.content, 'v2');
    },
  );
}

final class _FnExec implements CommandExec {
  const _FnExec(this._run);

  final Future<ExecResult> Function(String script) _run;

  @override
  Future<ExecResult> run(
    String script, {
    String? entry,
    Map<String, String>? env,
    String? stdin,
    OnExecOutput? onStdout,
    OnExecOutput? onStderr,
    Future<void>? cancel,
  }) => _run(script);
}
