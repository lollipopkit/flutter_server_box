import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/ssh/system_detector.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/model/server/system.dart';

import '../../helpers/rust_lib_helper.dart';

final class _FakeClient implements SSHClient {
  _FakeClient(this._handler);

  final Future<SSHSession> Function(String command) _handler;
  final List<String> commands = [];

  @override
  Future<SSHSession> execute(
    String command, {
    SSHPtyConfig? pty,
    SSHX11Config? x11,
    Map<String, String>? environment,
    bool forwardAgent = false,
  }) {
    commands.add(command);
    return _handler(command);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _FakeSession implements SSHSession {
  _FakeSession({String stdout = '', String stderr = '', this.exitCode = 0})
    : stdout = Stream.value(Uint8List.fromList(utf8.encode(stdout))),
      stderr = Stream.value(Uint8List.fromList(utf8.encode(stderr))) {
    stdin.stream.drain<void>();
  }

  @override
  final Stream<Uint8List> stdout;

  @override
  final Stream<Uint8List> stderr;

  @override
  final StreamController<Uint8List> stdin = StreamController();

  @override
  Future<void> get done => Future.value();

  @override
  final int? exitCode;

  @override
  Future<int?> waitForExit({Duration? timeout}) async => exitCode;

  @override
  void close() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Spi _spi({SystemType? customSystemType}) => Spi(
  name: 'test-host',
  ssh: const SshCredential(ip: '127.0.0.1', port: 22, user: 'root'),
  customSystemType: customSystemType,
);

void main() {
  setUpAll(initRustLibForTest);

  group('SystemDetector.detect', () {
    test('returns customSystemType immediately without executing commands', () async {
      final client = _FakeClient((_) async => _FakeSession());

      final bsd = await SystemDetector.detect(
        client,
        _spi(customSystemType: SystemType.bsd),
      );
      final win = await SystemDetector.detect(
        client,
        _spi(customSystemType: SystemType.windows),
      );

      expect(bsd, SystemType.bsd);
      expect(win, SystemType.windows);
      expect(client.commands, isEmpty);
    });

    test('detects Linux from uname without running ver probe', () async {
      final client = _FakeClient((_) async => _FakeSession(stdout: 'Linux\n'));

      final result = await SystemDetector.detect(client, _spi());

      expect(result, SystemType.linux);
      expect(client.commands, hasLength(1));
    });

    test('detects BSD from Darwin/FreeBSD uname output', () async {
      for (final out in ['Darwin\n', 'FreeBSD\n', 'OpenBSD\n']) {
        final client = _FakeClient((_) async => _FakeSession(stdout: out));
        final result = await SystemDetector.detect(client, _spi());
        expect(result, SystemType.bsd, reason: 'uname=$out');
        expect(client.commands, hasLength(1));
      }
    });

    test('falls back to ver probe and detects Windows', () async {
      var call = 0;
      final client = _FakeClient((_) async {
        call++;
        if (call == 1) {
          return _FakeSession(
            stdout: '',
            stderr: "'uname' is not recognized",
            exitCode: 1,
          );
        }
        return _FakeSession(
          stdout: 'Microsoft Windows [Version 10.0.19045.3803]\r\n',
        );
      });

      final result = await SystemDetector.detect(client, _spi());

      expect(result, SystemType.windows);
      expect(client.commands, hasLength(2));
    });

    test('defaults to Linux when neither uname nor ver matches', () async {
      final client = _FakeClient(
        (_) async => _FakeSession(stdout: 'UnknownOS 1.0\n'),
      );

      final result = await SystemDetector.detect(client, _spi());

      expect(result, SystemType.linux);
      expect(client.commands, hasLength(2));
    });

    test('defaults to Linux when SSH execution throws', () async {
      final client = _FakeClient((_) => Future.error(StateError('channel closed')));

      final result = await SystemDetector.detect(client, _spi());

      expect(result, SystemType.linux);
      expect(client.commands, hasLength(1));
    });
  });
}
