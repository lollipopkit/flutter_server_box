import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/file/backend/scp.dart';
import 'package:server_box/data/file/backend/sftp_escalation.dart';
import 'package:server_box/data/file/backend/shell_file_ops.dart';
import 'package:server_box/data/model/file/file_backend.dart';

import '../../helpers/rust_lib_helper.dart';

const _outMark = '__sb_out__';
const _okMark = '__sb_ok__';

String _record(String name, String perm, String type, String size, String at) =>
    '$name\u0000$perm\u0000$type\u0000$size\u0000$at\u0000';

String _framed(String body, {String banner = ''}) =>
    '$banner$_outMark$body$_okMark';

final class _FakeSession implements SSHSession {
  _FakeSession({
    String stdoutText = '',
    String stderrText = '',
    this.exitCode = 0,
    this.onStdin,
    bool autoClose = true,
  }) {
    _stdinController.stream.listen((data) {
      stdinBytes.add(data);
      onStdin?.call(this, data);
    });
    if (stdoutText.isNotEmpty) {
      _stdout.add(Uint8List.fromList(utf8.encode(stdoutText)));
    }
    if (stderrText.isNotEmpty) {
      _stderr.add(Uint8List.fromList(utf8.encode(stderrText)));
    }
    if (autoClose) {
      scheduleMicrotask(finish);
    }
  }

  final _stdout = StreamController<Uint8List>();
  final _stderr = StreamController<Uint8List>();
  final _stdinController = StreamController<Uint8List>();
  final _done = Completer<void>();
  final void Function(_FakeSession session, Uint8List data)? onStdin;

  final stdinBytes = BytesBuilder(copy: false);
  @override
  int? exitCode;
  var closed = false;

  void emitStdout(List<int> bytes) {
    if (!_stdout.isClosed) _stdout.add(Uint8List.fromList(bytes));
  }

  void finish([int? code]) {
    if (code != null) exitCode = code;
    if (!_stdout.isClosed) unawaited(_stdout.close());
    if (!_stderr.isClosed) unawaited(_stderr.close());
    if (!_done.isCompleted) _done.complete();
  }

  @override
  Stream<Uint8List> get stdout => _stdout.stream;

  @override
  Stream<Uint8List> get stderr => _stderr.stream;

  @override
  StreamSink<Uint8List> get stdin => _stdinController.sink;

  @override
  Future<void> get done => _done.future;

  @override
  Future<void> flush() async {}

  @override
  Future<int?> waitForExit({Duration? timeout}) async {
    if (timeout == null) {
      await _done.future;
    } else {
      await _done.future.timeout(timeout);
    }
    return exitCode;
  }

  @override
  void close() {
    closed = true;
    finish();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _FakeEscalation implements SftpEscalation {
  _FakeEscalation({required this.onRun});

  final Future<String> Function(String command) onRun;
  var escalated = false;

  @override
  bool get available => true;

  @override
  bool get always => false;

  @override
  Future<bool> confirmRetry() async => true;

  @override
  Future<String> run(String command) => onRun(command);

  @override
  void onEscalated() {
    escalated = true;
  }
}

final class _FakeSshClient implements SSHClient {
  _FakeSshClient(this._onExecute);

  final Future<SSHSession> Function(String command) _onExecute;
  final commands = <String>[];

  @override
  Future<SSHSession> execute(
    String command, {
    bool forwardAgent = false,
    SSHPtyConfig? pty,
    SSHX11Config? x11,
    Map<String, String>? environment,
  }) {
    commands.add(command);
    return _onExecute(command);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A fake `scp -t` session that speaks the SCP sink handshake:
/// sends `\x00` ready, acks the `C<mode> <size> <name>\n` header,
/// collects payload bytes + trailing `\x00`, acks and exits 0.
_FakeSession _scpSinkSession(BytesBuilder receivedPayload, {required int size}) {
  var headerDone = false;
  final headerBuf = <int>[];
  var bodyRead = 0;
  var trailingAcked = false;

  late final _FakeSession session;
  session = _FakeSession(
    autoClose: false,
    onStdin: (s, chunk) {
      var i = 0;
      if (!headerDone) {
        while (i < chunk.length) {
          final b = chunk[i++];
          headerBuf.add(b);
          if (b == 0x0A) {
            headerDone = true;
            s.emitStdout([0]);
            break;
          }
        }
      }
      if (headerDone && i < chunk.length) {
        final remaining = size - bodyRead;
        if (remaining > 0) {
          final take = (chunk.length - i) < remaining
              ? (chunk.length - i)
              : remaining;
          receivedPayload.add(chunk.sublist(i, i + take));
          bodyRead += take;
          i += take;
        }
        if (bodyRead == size && i < chunk.length && !trailingAcked) {
          trailingAcked = true;
          s.emitStdout([0]);
          s.finish(0);
        }
      }
    },
  );
  scheduleMicrotask(() => session.emitStdout([0]));
  return session;
}

void main() {
  setUpAll(initRustLibForTest);

  group('ScpFileBackend commands', () {
    test('list parses framed records and strips login banner', () async {
      final client = _FakeSshClient((command) async {
        return _FakeSession(
          stdoutText: _framed(
            _record('alpha.txt', '644', 'f', '42', '1700000000') +
                _record('sub', '755', 'd', '4096', '1700000100'),
            banner: 'Welcome to OpenWrt\n',
          ),
        );
      });

      final backend = ScpFileBackend(client);
      final entries = await backend.list('/etc');

      expect(entries, hasLength(2));
      expect(entries[0].name, 'alpha.txt');
      expect(entries[0].kind, FileKind.file);
      expect(entries[0].size, 42);
      expect(entries[0].mode, 0x1A4);
      expect(entries[1].name, 'sub');
      expect(entries[1].kind, FileKind.dir);
    });

    test('stat returns entry when present, null when absent, throws on denied', () async {
      var step = 0;
      final client = _FakeSshClient((command) async {
        step++;
        if (step == 1) {
          return _FakeSession(
            stdoutText: '$_outMark${_record('hosts', '644', 'f', '128', '1700000000')}',
          );
        }
        if (step == 2) {
          return _FakeSession(
            stdoutText: '$_outMark$kShellStatAbsentMark\n',
            exitCode: kShellStatAbsent,
          );
        }
        return _FakeSession(
          stdoutText: '$_outMark$kShellStatDeniedMark\n',
          exitCode: kShellStatDenied,
        );
      });

      final backend = ScpFileBackend(client);
      final found = await backend.stat('/etc/hosts');
      expect(found, isNotNull);
      expect(found!.name, 'hosts');
      expect(found.size, 128);

      final missing = await backend.stat('/etc/missing');
      expect(missing, isNull);

      await expectLater(
        backend.stat('/root/secret'),
        throwsA(isA<ScpShellException>()),
      );
    });

    test('write stages via scp -t, carries mode, stats staging, and renames', () async {
      final payload = utf8.encode('hello scp backend');
      final received = BytesBuilder(copy: false);
      String? reportedStaging;
      FileEntry? writtenEntry;
      var chmodCalled = false;
      var renameCalled = false;

      final client = _FakeSshClient((command) async {
        if (command.startsWith('scp -t ')) {
          return _scpSinkSession(received, size: payload.length);
        }
        if (command.contains('chmod ')) {
          chmodCalled = true;
          return _FakeSession(stdoutText: _framed(''));
        }
        if (command.contains('mv ')) {
          renameCalled = true;
          return _FakeSession(stdoutText: _framed(''));
        }
        // stat calls: first on destination (0755), second on staging file
        if (reportedStaging != null && command.contains(reportedStaging!)) {
          return _FakeSession(
            stdoutText:
                '$_outMark${_record('staged', '755', 'f', '${payload.length}', '1700000200')}',
          );
        }
        return _FakeSession(
          stdoutText: '$_outMark${_record('run.sh', '755', 'f', '10', '1700000000')}',
        );
      });

      final backend = ScpFileBackend(client);
      await backend.write(
        '/opt/run.sh',
        () => Stream.value(payload),
        size: payload.length,
        onStaging: (path) => reportedStaging = path,
        onWrittenEntry: (entry) => writtenEntry = entry,
      );

      expect(reportedStaging, isNotNull);
      expect(reportedStaging, startsWith('/opt/run.sh$kStagingSuffix'));
      expect(received.takeBytes(), payload);
      expect(chmodCalled, isTrue);
      expect(renameCalled, isTrue);
      expect(writtenEntry, isNotNull);
      expect(writtenEntry!.size, payload.length);
      expect(writtenEntry!.mode, 0x1ED);
    });

    test('write removes staging file when rename fails', () async {
      final payload = utf8.encode('data');
      final received = BytesBuilder(copy: false);
      var removedStaging = false;
      String? reportedStaging;

      final client = _FakeSshClient((command) async {
        if (command.startsWith('scp -t ')) {
          return _scpSinkSession(received, size: payload.length);
        }
        if (command.contains('mv ')) {
          return _FakeSession(stderrText: 'mv: cannot move', exitCode: 1);
        }
        if (command.contains('rm ')) {
          if (reportedStaging != null && command.contains(reportedStaging!)) {
            removedStaging = true;
          }
          return _FakeSession(stdoutText: _framed(''));
        }
        return _FakeSession(
          stdoutText: '$_outMark$kShellStatAbsentMark\n',
          exitCode: kShellStatAbsent,
        );
      });

      final backend = ScpFileBackend(client);
      await expectLater(
        backend.write(
          '/opt/out.bin',
          () => Stream.value(payload),
          size: payload.length,
          onStaging: (path) => reportedStaging = path,
        ),
        throwsA(isA<ScpShellException>()),
      );
      expect(removedStaging, isTrue);
    });

    test('list falls back to sudo escalation on permission denied', () async {
      var sudoCalled = false;
      final client = _FakeSshClient((command) async {
        return _FakeSession(
          stderrText: 'ls: cannot open directory: Permission denied',
          exitCode: 1,
        );
      });

      final escalation = _FakeEscalation(
        onRun: (cmd) async {
          sudoCalled = true;
          return _record('shadow', '600', 'f', '512', '1700000000');
        },
      );

      final backend = ScpFileBackend(client, escalation: escalation);
      final entries = await backend.list('/root');

      expect(sudoCalled, isTrue);
      expect(entries, hasLength(1));
      expect(entries.single.name, 'shadow');
    });
  });

  group('ScpFileBackend close races', () {
    test('close during _exec closes late session and rejects later calls', () async {
      final execStarted = Completer<void>();
      final execRelease = Completer<SSHSession>();
      final lateSession = _FakeSession(autoClose: false);

      final client = _FakeSshClient((command) {
        execStarted.complete();
        return execRelease.future;
      });

      final backend = ScpFileBackend(client);
      final pending = backend.mkdir('/tmp/newdir');
      await execStarted.future;

      await backend.close();
      execRelease.complete(lateSession);

      await expectLater(pending, throwsA(isA<ScpShellException>()));
      expect(lateSession.closed, isTrue);

      final countBefore = client.commands.length;
      await expectLater(
        backend.mkdir('/tmp/after'),
        throwsA(isA<ScpShellException>()),
      );
      expect(client.commands.length, countBefore);
    });

    test('close during _opened closes late scp channel', () async {
      final openStarted = Completer<void>();
      final openRelease = Completer<SSHSession>();
      final lateSession = _FakeSession(autoClose: false);

      final client = _FakeSshClient((command) {
        openStarted.complete();
        return openRelease.future;
      });

      final backend = ScpFileBackend(client);
      final reading = backend.read('/tmp/file').toList();
      await openStarted.future;

      await backend.close();
      openRelease.complete(lateSession);

      await expectLater(reading, throwsA(isA<ScpShellException>()));
      expect(lateSession.closed, isTrue);
    });
  });
}
