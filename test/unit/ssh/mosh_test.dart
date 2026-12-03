import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/ssh/mosh.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/terminal/terminal_session.dart';
import 'package:server_box/src/rust/api/mosh.dart' as mosh_ffi;

class _FakeMoshBridgeSession implements mosh_ffi.MoshBridgeSession {
  final _events = StreamController<mosh_ffi.MoshBridgeEvent?>();
  late final StreamIterator<mosh_ffi.MoshBridgeEvent?> _eventIter =
      StreamIterator(_events.stream);

  Object? writeError;
  Object? controlError;
  bool _disposed = false;
  bool closed = false;

  void emitEvent(mosh_ffi.MoshBridgeEvent? event) {
    if (!_events.isClosed) _events.add(event);
  }

  @override
  Future<mosh_ffi.MoshBridgeEvent?> nextEvent() async {
    if (await _eventIter.moveNext()) {
      return _eventIter.current;
    }
    return null;
  }

  @override
  void write({required List<int> data}) {
    if (writeError != null) throw writeError!;
  }

  @override
  void resize({required int cols, required int rows}) {
    if (controlError != null) throw controlError!;
  }

  @override
  void syncCursor({
    required int row,
    required int col,
    required int cols,
    required int rows,
    required bool inAltScreen,
  }) {
    if (controlError != null) throw controlError!;
  }

  @override
  void setPredictionMode({required mosh_ffi.MoshPredictionMode mode}) {
    if (controlError != null) throw controlError!;
  }

  @override
  void rebind() {
    if (controlError != null) throw controlError!;
  }

  @override
  void close() {
    closed = true;
    if (!_events.isClosed) _events.close();
  }

  @override
  void dispose() {
    _disposed = true;
    if (!_events.isClosed) _events.close();
  }

  @override
  bool get isDisposed => _disposed;
}

void main() {
  group('SshCredential Mosh fields', () {
    test('defaults and backwards-compatible JSON decoding', () {
      final cred = SshCredential.fromJson({
        'ip': '192.0.2.10',
        'port': 22,
        'user': 'root',
      });
      expect(cred.moshEnabled, isFalse);
      expect(cred.moshPort, isNull);
      expect(cred.moshServerPath, isNull);
      expect(cred.moshPrediction, MoshPrediction.adaptive);
      expect(cred.canUseMosh, isFalse);

      // Unknown enum values from newer builds fall back cleanly.
      final futureCred = SshCredential.fromJson({
        'ip': '192.0.2.10',
        'moshEnabled': true,
        'moshPrediction': 'future_mode',
      });
      expect(futureCred.moshEnabled, isTrue);
      expect(futureCred.moshPrediction, MoshPrediction.adaptive);
    });

    test('roundtrip, equality, hashCode, and isSameAs', () {
      const base = SshCredential(ip: '192.0.2.10', user: 'ops');
      final withMosh = base.copyWith(
        moshEnabled: true,
        moshPort: () => '60000:60100',
        moshServerPath: () => '/opt/homebrew/bin/mosh-server',
        moshPrediction: MoshPrediction.always,
      );

      final roundtrip = SshCredential.fromJson(withMosh.toJson());
      expect(roundtrip, equals(withMosh));
      expect(roundtrip.hashCode, equals(withMosh.hashCode));
      expect(roundtrip.canUseMosh, isTrue);

      // Mosh settings change equality, not the underlying SSH TCP identity.
      expect(withMosh == base, isFalse);
      expect(withMosh.isSameAs(base), isTrue);
    });

    test('canUseMosh is false when jump host, proxy, or ProxyCommand is set', () {
      const withJump = SshCredential(
        ip: '192.0.2.10',
        moshEnabled: true,
        jumpIds: ['bastion'],
      );
      expect(withJump.canUseMosh, isFalse);

      const withProxyId = SshCredential(
        ip: '192.0.2.10',
        moshEnabled: true,
        proxyId: 'proxy-1',
      );
      expect(withProxyId.canUseMosh, isFalse);

      const withBlankProxyId = SshCredential(
        ip: '192.0.2.10',
        moshEnabled: true,
        proxyId: '   ',
      );
      expect(withBlankProxyId.canUseMosh, isTrue);

      const withProxy = SshCredential(
        ip: '192.0.2.10',
        moshEnabled: true,
        proxyCommand: 'nc %h %p',
      );
      expect(withProxy.canUseMosh, isFalse);

      const direct = SshCredential(ip: '192.0.2.10', moshEnabled: true);
      expect(direct.canUseMosh, isTrue);
    });
  });

  group('Mosh helpers', () {
    test('parseNativeSocketHost handles DirectSshSocket, IPv4, IPv6, and unix sockets', () {
      expect(parseNativeSocketHost('DirectSshSocket(203.0.113.5:22)'), '203.0.113.5');
      expect(parseNativeSocketHost('_SSHNativeSocket(203.0.113.5:22)'), '203.0.113.5');
      expect(parseNativeSocketHost('_SSHNativeSocket([2001:db8::1]:22)'), '2001:db8::1');
      expect(parseNativeSocketHost('_SSHNativeSocket(2001:db8::1:22)'), '2001:db8::1');
      expect(parseNativeSocketHost('_SSHNativeSocket(alt.example.com:22)'), 'alt.example.com');
      expect(parseNativeSocketHost('_SSHNativeSocket(/tmp/ssh.sock)'), isNull);
      expect(parseNativeSocketHost('OwningSocket(...)'), isNull);
    });

    test('redactMoshSecrets masks keys anywhere in output', () {
      expect(
        redactMoshSecrets('warn: MOSH CONNECT 60001 4NeCCgvZFe2RnPgrcU1PQw tail'),
        'warn: MOSH CONNECT [REDACTED] tail',
      );
    });

    test('selectMoshLocaleFromEnv prefers UTF-8 locale assignments', () {
      expect(selectMoshLocaleFromEnv(null), isNull);
      expect(selectMoshLocaleFromEnv({'LANG': 'C'}), isNull);
      expect(
        selectMoshLocaleFromEnv({'LANG': 'en_US.UTF-8', 'LC_ALL': 'C.UTF-8'}),
        'LC_ALL=C.UTF-8',
      );
      expect(selectMoshLocaleFromEnv({'LANG': 'en_US.UTF-8;id'}), isNull);
    });

    test('isValidMoshPort accepts empty, single port, and valid ranges', () {
      expect(isValidMoshPort(''), isTrue);
      expect(isValidMoshPort('60001'), isTrue);
      expect(isValidMoshPort('60000:61000'), isTrue);
      expect(isValidMoshPort('60000:60000'), isTrue);
      expect(isValidMoshPort('0'), isFalse);
      expect(isValidMoshPort('65536'), isFalse);
      expect(isValidMoshPort('61000:60000'), isFalse);
      expect(isValidMoshPort('60000:61000:62000'), isFalse);
      expect(isValidMoshPort('60000;id'), isFalse);
    });

    test('isValidMoshServerPath rejects shell metacharacters and leading dash', () {
      expect(isValidMoshServerPath(''), isTrue);
      expect(isValidMoshServerPath('mosh-server'), isTrue);
      expect(isValidMoshServerPath('/opt/homebrew/bin/mosh-server'), isTrue);
      expect(isValidMoshServerPath('-p'), isFalse);
      expect(isValidMoshServerPath('mosh=server'), isFalse);
      expect(isValidMoshServerPath('mosh-server; id'), isFalse);
      expect(isValidMoshServerPath('mosh-server \$(id)'), isFalse);
    });

    test('MoshException is not blindly retried', () {
      expect(
        isRetryableTerminalConnectionError(
          const MoshException(MoshErrType.udpTimeout, 'timeout'),
        ),
        isFalse,
      );
      expect(
        isRetryableTerminalConnectionError(
          const MoshException(MoshErrType.serverNotFound, 'missing'),
        ),
        isFalse,
      );
    });

    test('MoshLinkStatus.isStale threshold allows idle heartbeat headroom', () {
      expect(const MoshLinkStatus(connected: true, lastContactMs: 3500).isStale, isFalse);
      expect(const MoshLinkStatus(connected: true, lastContactMs: 7499).isStale, isFalse);
      expect(const MoshLinkStatus(connected: true, lastContactMs: 7500).isStale, isTrue);
      expect(const MoshLinkStatus(connected: false, lastContactMs: 0).isStale, isTrue);
    });
  });

  group('Typed MoshBridgeError classification', () {
    test('classifyMoshWriteError maps variants without matching strings', () {
      expect(
        classifyMoshWriteError(const mosh_ffi.MoshBridgeError.sessionClosed()),
        isNull,
      );

      final full = classifyMoshWriteError(
        const mosh_ffi.MoshBridgeError.sendBufferFull(
          message: 'limit hit MOSH CONNECT 60001 secretkey',
        ),
      );
      expect(full, isNotNull);
      expect(full!.type, MoshErrType.sendBufferFull);
      expect(full.message, 'limit hit MOSH CONNECT [REDACTED]');

      final timeout = classifyMoshWriteError(
        const mosh_ffi.MoshBridgeError.handshakeTimeout(message: 'timeout'),
      );
      expect(timeout!.type, MoshErrType.udpTimeout);

      final invalid = classifyMoshWriteError(
        const mosh_ffi.MoshBridgeError.invalidConfig(message: 'bad key'),
      );
      expect(invalid!.type, MoshErrType.invalidConfig);

      // Variant drives classification even when the message mentions keywords
      // that old string-matching logic used to inspect.
      final other = classifyMoshWriteError(
        const mosh_ffi.MoshBridgeError.other(
          message: 'session closed / send buffer limit',
        ),
      );
      expect(other!.type, MoshErrType.connectFailed);
      expect(other.message, 'session closed / send buffer limit');
    });

    test('classifyMoshConnectError maps variants and port hints', () {
      final timeoutDefault = classifyMoshConnectError(
        const mosh_ffi.MoshBridgeError.handshakeTimeout(message: 'timed out'),
        targetHost: '203.0.113.5',
        port: 60001,
      );
      expect(timeoutDefault.type, MoshErrType.udpTimeout);
      expect(timeoutDefault.message, contains('203.0.113.5:60001'));
      expect(timeoutDefault.message, contains('60000-61000'));

      final timeoutCustom = classifyMoshConnectError(
        const mosh_ffi.MoshBridgeError.handshakeTimeout(message: 'timed out'),
        targetHost: '203.0.113.5',
        port: 60005,
        moshPort: ' 60000:60010 ',
      );
      expect(timeoutCustom.type, MoshErrType.udpTimeout);
      expect(timeoutCustom.message, contains('60000:60010'));

      final timeoutBlankPort = classifyMoshConnectError(
        const mosh_ffi.MoshBridgeError.handshakeTimeout(message: 'timed out'),
        targetHost: '203.0.113.5',
        port: 60005,
        moshPort: '   ',
      );
      expect(timeoutBlankPort.message, contains('60000-61000'));

      // DNS lookup timeout arrives as `Other` and must not be misclassified as
      // a UDP firewall timeout.
      final dnsTimeout = classifyMoshConnectError(
        const mosh_ffi.MoshBridgeError.other(
          message: "timed out resolving Mosh host 'example.invalid'",
        ),
        targetHost: 'example.invalid',
        port: 60001,
      );
      expect(dnsTimeout.type, MoshErrType.connectFailed);

      final invalid = classifyMoshConnectError(
        const mosh_ffi.MoshBridgeError.invalidConfig(
          message: 'bad MOSH CONNECT 60001 secretkey',
        ),
        targetHost: '203.0.113.5',
        port: 60001,
      );
      expect(invalid.type, MoshErrType.invalidConfig);
      expect(invalid.message, 'bad MOSH CONNECT [REDACTED]');

      final closed = classifyMoshConnectError(
        const mosh_ffi.MoshBridgeError.sessionClosed(),
        targetHost: '203.0.113.5',
        port: 60001,
      );
      expect(closed.type, MoshErrType.connectFailed);
    });

    test('classifyMoshBuildCommandError only maps InvalidConfig as invalidConfig', () {
      final invalid = classifyMoshBuildCommandError(
        const mosh_ffi.MoshBridgeError.invalidConfig(
          message: 'invalid bootstrap option: unsafe binary',
        ),
      );
      expect(invalid.type, MoshErrType.invalidConfig);
      expect(invalid.message, 'invalid bootstrap option: unsafe binary');

      final other = classifyMoshBuildCommandError(
        const mosh_ffi.MoshBridgeError.other(message: 'unexpected failure'),
      );
      expect(other.type, MoshErrType.connectFailed);
      expect(other.message, 'unexpected failure');
    });
  });

  group('MoshShellSession typed write error handling', () {
    test(
      'silently drops write racing with SessionClosed while preserving later Closed error',
      () async {
        final bridge = _FakeMoshBridgeSession()
          ..writeError = const mosh_ffi.MoshBridgeError.sessionClosed()
          ..controlError = const mosh_ffi.MoshBridgeError.sessionClosed();
        final session = MoshShellSession(bridge);
        final reported = <MoshException>[];
        session.onWriteError = reported.add;

        // Before the Closed event is drained, write/control calls hit
        // SessionClosed and must not throw or notify onWriteError.
        expect(() => session.write([0x61]), returnsNormally);
        expect(() => session.resizeTerminal(80, 24), returnsNormally);
        expect(
          () => session.syncCursor(
            row: 0,
            col: 0,
            cols: 80,
            rows: 24,
            inAltScreen: false,
          ),
          returnsNormally,
        );
        expect(
          () => session.setPredictionMode(MoshPrediction.never),
          returnsNormally,
        );
        expect(() => session.rebind(), returnsNormally);
        expect(reported, isEmpty);

        // Real transport error still propagates through the Closed event.
        bridge.emitEvent(
          const mosh_ffi.MoshBridgeEvent.closed(
            remoteExit: false,
            error: 'udp fatal',
          ),
        );
        await session.done;
        expect(session.isClosed, isTrue);
        expect(session.closeReason, MoshCloseReason.error);
      },
    );

    test('surfaces SendBufferFull and Other errors via callback and throw', () async {
      final bridge = _FakeMoshBridgeSession()
        ..writeError = const mosh_ffi.MoshBridgeError.sendBufferFull(
          message: 'unacknowledged send buffer limit exceeded',
        );
      final session = MoshShellSession(bridge);
      final reported = <MoshException>[];
      session.onWriteError = reported.add;

      expect(
        () => session.write([0x61]),
        throwsA(
          isA<MoshException>().having(
            (e) => e.type,
            'type',
            MoshErrType.sendBufferFull,
          ),
        ),
      );
      expect(reported, hasLength(1));
      expect(reported.single.type, MoshErrType.sendBufferFull);

      bridge.writeError = const mosh_ffi.MoshBridgeError.other(
        message: 'session closed text in other error',
      );
      expect(
        () => session.write([0x62]),
        throwsA(
          isA<MoshException>().having(
            (e) => e.type,
            'type',
            MoshErrType.connectFailed,
          ),
        ),
      );
      expect(reported, hasLength(2));
      expect(reported.last.type, MoshErrType.connectFailed);

      bridge.emitEvent(
        const mosh_ffi.MoshBridgeEvent.closed(remoteExit: true),
      );
      await session.done;
      expect(session.closeReason, MoshCloseReason.remoteExit);
    });
  });
}
