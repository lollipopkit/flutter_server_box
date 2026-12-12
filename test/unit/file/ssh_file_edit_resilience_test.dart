import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/file/backend/sftp_sudo.dart';
import 'package:server_box/data/file/ssh_file_edit.dart';
import 'package:server_box/data/model/file/file_backend.dart';
import 'package:server_box/data/model/server/server_exec.dart';
import 'package:server_box/data/model/server/server_private_info.dart';

import '../../helpers/route_fixture.dart';
import '../../helpers/rust_lib_helper.dart';
import '../../helpers/test_db.dart';

final class _ResilienceBackend implements FileBackend {
  String content = 'initial';
  int reportedStatSize = 7;
  int? mtimeSecs = 1000;
  int nextPreSaveStatFailures = 0;
  bool nextPreSaveStatNull = false;
  bool nextWriteOmitsEntry = false;
  void Function()? onReadStart;
  void Function()? afterWriteRename;
  bool writeThrowsDenied = false;

  @override
  FileBackendTraits get traits => const FileBackendTraits(
    permissions: true,
    symlinks: true,
    sudoFallback: true,
  );

  @override
  FileBackend withoutEscalation() => this;

  @override
  Future<FileEntry?> stat(String path, {bool followLinks = false}) async {
    if (nextPreSaveStatFailures > 0) {
      nextPreSaveStatFailures--;
      throw SocketException('pre-save stat failed');
    } else if (nextPreSaveStatNull) {
      nextPreSaveStatNull = false;
      return null;
    }
    return FileEntry(
      name: path.split('/').last,
      kind: FileKind.file,
      size: reportedStatSize,
      modified: mtimeSecs == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(mtimeSecs! * 1000),
    );
  }

  @override
  Future<String> resolvePath(String path) async => path;

  @override
  Stream<List<int>> read(String path, {int offset = 0}) async* {
    onReadStart?.call();
    final bytes = utf8.encode(content);
    for (var i = offset; i < bytes.length; i += 8) {
      final end = (i + 8 < bytes.length) ? i + 8 : bytes.length;
      yield bytes.sublist(i, end);
    }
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
    if (writeThrowsDenied) {
      throw SftpStatusError(SftpStatusCode.permissionDenied, 'denied');
    }
    final chunks = <int>[];
    await for (final chunk in open()) {
      chunks.addAll(chunk);
    }
    content = utf8.decode(chunks);
    reportedStatSize = chunks.length;
    if (mtimeSecs != null) mtimeSecs = mtimeSecs! + 10;
    final stagedEntry = FileEntry(
      name: path.split('/').last,
      kind: FileKind.file,
      size: reportedStatSize,
      modified: mtimeSecs == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(mtimeSecs! * 1000),
    );
    final hook = afterWriteRename;
    afterWriteRename = null;
    hook?.call();
    if (nextWriteOmitsEntry) {
      nextWriteOmitsEntry = false;
    } else {
      onWrittenEntry?.call(stagedEntry);
    }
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
  Future<void> chmod(String path, int mode) async {}
  @override
  Future<void> close() async {}
}

void main() {
  setUpAll(initRustLibForTest);

  late Directory localDir;
  late _ResilienceBackend backend;
  late ValueNotifier<bool> sudoMode;
  late Spi spi;

  String localAt(String name) => '${localDir.path}/$name';

  SshFileEdit makeCoordinator() => SshFileEdit(
    backend: backend,
    sudoHelper: SftpSudoHelper(
      spi: spi,
      askPassword: () async => null,
      exec: _FnExec(
        (_) async => const ExecResult(exitCode: 1, stdout: '', stderr: ''),
      ),
    ),
    sudoMode: sudoMode,
    confirmSudoRetry: () async => false,
  );

  setUp(() async {
    await openTestDb();
    spi = seedSshServer(name: 'box', id: 'box', host: '10.0.0.1', user: 'alice');
    localDir = await Directory.systemTemp.createTemp('sb-ssh-resilience-');
    backend = _ResilienceBackend();
    sudoMode = ValueNotifier<bool>(false);
  });

  tearDown(() async {
    sudoMode.dispose();
    if (await localDir.exists()) {
      await localDir.delete(recursive: true);
    }
    await closeTestDb();
  });

  test('enforces maxBytes while streaming when file grew after stat', () async {
    backend
      ..reportedStatSize = 5
      ..content = 'x' * 64
      // Simulate the file growing before/during read so the post-cap fresh stat
      // reports the true full size (64) rather than a partial capped count.
      ..onReadStart = () => backend.reportedStatSize = 64;
    final local = localAt('grown.log');
    await File(local).writeAsString('previous');

    final res = await makeCoordinator().open(
      remotePath: '/var/log/grown.log',
      localPath: local,
      maxBytes: 16,
    );
    expect(res, isA<SshFileEditTooLarge>());
    expect((res as SshFileEditTooLarge).size, 64);
    expect(await File(local).readAsString(), 'previous');
  });

  test('propagates retryable error when fresh stat fails after hitting maxBytes', () async {
    backend
      ..reportedStatSize = 5
      ..content = 'x' * 64
      ..onReadStart = () => backend.nextPreSaveStatFailures = 1;
    final local = localAt('grown_stat_fail.log');
    await File(local).writeAsString('previous');

    await expectLater(
      makeCoordinator().open(
        remotePath: '/var/log/grown_stat_fail.log',
        localPath: local,
        maxBytes: 16,
      ),
      throwsA(isA<FileTooLargeException>()),
    );
    expect(await File(local).readAsString(), 'previous');
  });

  test('prompts confirmOverwrite when pre-save stat fails transiently', () async {
    final local = localAt('app.conf');
    final opened = await makeCoordinator().open(
      remotePath: '/etc/app.conf',
      localPath: local,
      maxBytes: 1024,
    );
    final session = (opened as SshFileEditOpened).session;

    await File(local).writeAsString('updated');
    backend.nextPreSaveStatFailures = 1;
    var prompts = 0;
    expect(
      await session.save(
        local,
        confirmOverwrite: () async {
          prompts++;
          return false;
        },
      ),
      isFalse,
    );
    expect(prompts, 1);
    expect(backend.content, 'initial');
  });

  test(
    'keeps conflict protection active across session when upload omits staged metadata',
    () async {
      final local = localAt('app.conf');
      final opened = await makeCoordinator().open(
        remotePath: '/etc/app.conf',
        localPath: local,
        maxBytes: 1024,
      );
      final session = (opened as SshFileEditOpened).session;

      // First save succeeds, but backend could not stat its staged copy.
      await File(local).writeAsString('v2');
      backend.nextWriteOmitsEntry = true;
      expect(
        await session.save(local, confirmOverwrite: () async => true),
        isTrue,
      );
      expect(session.version, isNull);
      expect(session.versionUnverified, isTrue);

      // Next save must prompt because previous upload baseline was uncertain.
      await File(local).writeAsString('v3');
      var prompts = 0;
      expect(
        await session.save(
          local,
          confirmOverwrite: () async {
            prompts++;
            return true;
          },
        ),
        isTrue,
      );
      expect(prompts, 1);
      expect(session.versionUnverified, isFalse);

      // Third save without remote modifications proceeds without false prompt.
      await File(local).writeAsString('v4');
      expect(
        await session.save(
          local,
          confirmOverwrite: () async {
            prompts++;
            return true;
          },
        ),
        isTrue,
      );
      expect(prompts, 1);
    },
  );

  test(
    'baselines on uploaded staged inode so a concurrent writer after rename is still detected',
    () async {
      final local = localAt('app.conf');
      final opened = await makeCoordinator().open(
        remotePath: '/etc/app.conf',
        localPath: local,
        maxBytes: 1024,
      );
      final session = (opened as SshFileEditOpened).session;

      // Another writer replaces the remote file immediately after our rename.
      await File(local).writeAsString('mine');
      backend.afterWriteRename = () {
        backend
          ..content = 'concurrent-writer'
          ..reportedStatSize = 17
          ..mtimeSecs = 9999;
      };
      expect(
        await session.save(local, confirmOverwrite: () async => true),
        isTrue,
      );
      // Baseline must represent OUR staged upload, not the concurrent writer's!
      expect(session.version, '${1010 * 1000}-4');

      // Next save compares against remote (mtime 9999) and prompts before overwriting.
      await File(local).writeAsString('mine-2');
      var prompts = 0;
      expect(
        await session.save(
          local,
          confirmOverwrite: () async {
            prompts++;
            return false;
          },
        ),
        isFalse,
      );
      expect(prompts, 1);
      expect(backend.content, 'concurrent-writer');
    },
  );

  test(
    'clears unverified when uploaded file has no mtime without spamming prompts',
    () async {
      final local = localAt('app.conf');
      final opened = await makeCoordinator().open(
        remotePath: '/etc/app.conf',
        localPath: local,
        maxBytes: 1024,
      );
      final session = (opened as SshFileEditOpened).session;

      await File(local).writeAsString('v2');
      backend.nextWriteOmitsEntry = true;
      expect(
        await session.save(local, confirmOverwrite: () async => true),
        isTrue,
      );
      expect(session.version, isNull);
      expect(session.versionUnverified, isTrue);

      var prompts = 0;
      await File(local).writeAsString('v3');
      backend.mtimeSecs = null;
      expect(
        await session.save(
          local,
          confirmOverwrite: () async {
            prompts++;
            return true;
          },
        ),
        isTrue,
      );
      expect(prompts, 1);
      // Staged upload entry was present without mtime: clear unverified.
      expect(session.version, isNull);
      expect(session.versionUnverified, isFalse);

      // Next save on an mtime-less file does not spam overwrite prompts.
      await File(local).writeAsString('v4');
      expect(
        await session.save(
          local,
          confirmOverwrite: () async {
            prompts++;
            return true;
          },
        ),
        isTrue,
      );
      expect(prompts, 1);
    },
  );

  test(
    're-stats under sudo after blind confirm or version change during password prompt',
    () async {
      var sudoStatCalls = 0;
      var onAskPassword = () {};
      final sudoHelper = SftpSudoHelper(
        spi: spi,
        askPassword: () async {
          onAskPassword();
          return 'secret-pwd';
        },
        exec: _FnExec((script) async {
          if (script.contains('__SB_SUDO_B64_EOF__')) {
            final b64 = RegExp(
              r"<<'__SB_SUDO_B64_EOF__' > [^\n]+\n([A-Za-z0-9+/=]*)\n__SB_SUDO_B64_EOF__",
            ).firstMatch(script)!.group(1)!;
            backend.content = utf8.decode(base64Decode(b64));
            backend.mtimeSecs = (backend.mtimeSecs ?? 1000) + 10;
            final record =
                'f\x00644\x00f\x00${backend.content.length}\x00${backend.mtimeSecs}\x00';
            return ExecResult(
              exitCode: 0,
              stdout: '__sb_out__${record}__sb_ok__',
              stderr: '',
            );
          }
          sudoStatCalls++;
          final record =
              'app.conf\x00644\x00f\x00${backend.content.length}\x00${backend.mtimeSecs}\x00';
          return ExecResult(
            exitCode: 0,
            stdout: '__sb_out__${record}__sb_ok__',
            stderr: '',
          );
        }),
      );
      final coord = SshFileEdit(
        backend: backend,
        sudoHelper: sudoHelper,
        sudoMode: sudoMode,
        confirmSudoRetry: () async => true,
      );
      final local = localAt('app.conf');
      final opened = await coord.open(
        remotePath: '/etc/app.conf',
        localPath: local,
        maxBytes: 1024,
      );
      final session = (opened as SshFileEditOpened).session;

      // Case 1: Pre-save stat fails (blind confirm), write triggers sudo, and
      // file changed during password entry -> sudo re-stat prompts again.
      backend
        ..nextPreSaveStatFailures = 1
        ..writeThrowsDenied = true;
      onAskPassword = () {
        backend.mtimeSecs = 2000;
      };
      await File(local).writeAsString('mine');
      var prompts = 0;
      expect(
        await session.save(
          local,
          confirmOverwrite: () async {
            prompts++;
            return prompts == 1; // Confirm first blind prompt, decline second.
          },
        ),
        isFalse,
      );
      expect(sudoStatCalls, 1);
      expect(prompts, 2);
      expect(backend.content, 'initial');

      // Case 2: Pre-save stat sees v2000, user confirms v2000; if remote stays
      // v2000 across sudo password entry, no duplicate prompt is shown.
      sudoMode.value = false;
      onAskPassword = () {};
      prompts = 0;
      expect(
        await session.save(
          local,
          confirmOverwrite: () async {
            prompts++;
            return true;
          },
        ),
        isTrue,
      );
      expect(prompts, 1);
      expect(backend.content, 'mine');

      // Case 3: Remote file was deleted before save; user confirms once, sudo
      // re-stat still sees it absent -> no duplicate prompt.
      sudoMode.value = false;
      var sudoSeesAbsent = true;
      final deletedHelper = SftpSudoHelper(
        spi: spi,
        askPassword: () async => 'secret-pwd',
        exec: _FnExec((script) async {
          if (script.contains('__SB_SUDO_B64_EOF__')) {
            sudoSeesAbsent = false;
            return const ExecResult(
              exitCode: 0,
              stdout: '__sb_out__f\x00644\x00f\x004\x003000\x00__sb_ok__',
              stderr: '',
            );
          }
          final out = sudoSeesAbsent
              ? '__sb_out____sb_absent____sb_ok__'
              : '__sb_out__app.conf\x00644\x00f\x004\x003000\x00__sb_ok__';
          return ExecResult(exitCode: 0, stdout: out, stderr: '');
        }),
      );
      final deletedCoord = SshFileEdit(
        backend: backend,
        sudoHelper: deletedHelper,
        sudoMode: sudoMode,
        confirmSudoRetry: () async => true,
      );
      final opened3 = await deletedCoord.open(
        remotePath: '/etc/app.conf',
        localPath: local,
        maxBytes: 1024,
      );
      final session3 = (opened3 as SshFileEditOpened).session;
      backend.nextPreSaveStatNull = true;
      prompts = 0;
      expect(
        await session3.save(
          local,
          confirmOverwrite: () async {
            prompts++;
            return true;
          },
        ),
        isTrue,
      );
      expect(prompts, 1);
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
