import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/ssh/client.dart';
import 'package:server_box/core/tailscale/engine.dart';
import 'package:server_box/core/tailscale/errors.dart';
import 'package:server_box/core/tailscale/manager.dart';
import 'package:server_box/core/tailscale/tailcat_addr.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/snippet.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';

import '../../helpers/rust_lib_helper.dart';

const _kValidTailcatAddr =
    'tco2FwWCDivNzXCmXJFJTNWGEyzFvTBxEhLpcNwyAppjTOLyI0S2FrWCCBYiRc1wicESP20oKnaespZ2GJ96KMYsycpXMZVEUuRGFpAQ';

final class _FakeTailcatConn implements TailscaleConn {
  final _incoming = StreamController<Uint8List>.broadcast();
  final _done = Completer<void>();
  bool closed = false;

  @override
  Stream<Uint8List> get stream => _incoming.stream;

  @override
  Future<void> write(Uint8List data) async {}

  @override
  Future<void> flush() async {}

  @override
  Future<void> closeWrite() async {}

  @override
  Future<void> close() async {
    if (closed) return;
    closed = true;
    await _incoming.close();
    if (!_done.isCompleted) _done.complete();
  }

  @override
  void destroy() {
    unawaited(close());
  }

  @override
  Future<void> get done => _done.future;
}

final class _FakeTailcatEngine implements TailscaleEngine {
  _FakeTailcatEngine({this.available = true});

  final bool available;
  final validated = <String>[];
  final dialed = <(String addr, int port, String? derpMapUrl, Duration timeout)>[];
  bool Function(String)? onValidate;
  Future<TailscaleConn> Function(
    String addr,
    int port, {
    String? derpMapUrl,
    required Duration timeout,
  })?
  onDial;

  @override
  bool get isAvailable => available;

  @override
  bool validateTailcatAddr(String address) {
    validated.add(address);
    return onValidate?.call(address) ?? true;
  }

  @override
  Future<TailscaleConn> dialTailcatTcp(
    String address,
    int port, {
    String? derpMapUrl,
    required Duration timeout,
  }) async {
    dialed.add((address, port, derpMapUrl, timeout));
    if (onDial != null) {
      return onDial!(address, port, derpMapUrl: derpMapUrl, timeout: timeout);
    }
    return _FakeTailcatConn();
  }

  @override
  Future<int> openNode({
    required TailscaleAccount account,
    required String stateDir,
    required String defaultHostname,
  }) => throw UnimplementedError();

  @override
  int lookupNode(String accountId) => 0;

  @override
  Future<void> startNode(int handle) => throw UnimplementedError();

  @override
  Future<void> startLoginInteractive(int handle) => throw UnimplementedError();

  @override
  Future<void> waitUp(int handle, Duration timeout) => throw UnimplementedError();

  @override
  Future<TailscaleNodeState> getState(int handle) => throw UnimplementedError();

  @override
  Future<String> statusJson(int handle, Duration timeout) =>
      throw UnimplementedError();

  @override
  Future<TailscaleConn> dialTcp(
    int handle,
    String host,
    int port,
    Duration timeout,
  ) => throw UnimplementedError();

  @override
  Future<void> logoutNode(int handle, Duration timeout) =>
      throw UnimplementedError();

  @override
  Future<void> closeNode(int handle) async {}

  @override
  void setAccountDeleted(String accountId, {required bool deleted}) {}
}

void main() {
  group('TailcatAddress', () {
    test('isPlausible validates prefix, length, and base64url alphabet', () {
      expect(TailcatAddress.isPlausible(_kValidTailcatAddr), isTrue);
      expect(TailcatAddress.isPlausible('  $_kValidTailcatAddr  '), isTrue);
      expect(TailcatAddress.isPlausible(''), isFalse);
      expect(TailcatAddress.isPlausible('tcshort'), isFalse);
      expect(TailcatAddress.isPlausible('ab${_kValidTailcatAddr.substring(2)}'), isFalse);
      expect(TailcatAddress.isPlausible('tc!@#\$%^&*()1234567890'), isFalse);
    });

    test('extractFromQr supports bare tokens and tailcat:// URIs', () {
      expect(TailcatAddress.extractFromQr(_kValidTailcatAddr), _kValidTailcatAddr);
      expect(
        TailcatAddress.extractFromQr('tailcat://$_kValidTailcatAddr'),
        _kValidTailcatAddr,
      );
      expect(
        TailcatAddress.extractFromQr('TAILCAT://$_kValidTailcatAddr/'),
        _kValidTailcatAddr,
      );
      expect(TailcatAddress.extractFromQr('tailcat://invalid'), isNull);
      expect(TailcatAddress.extractFromQr('https://example.com'), isNull);
    });

    test('isValidDerpMapUrl allows https and local/private http only', () {
      expect(TailcatAddress.isValidDerpMapUrl(''), isTrue);
      expect(TailcatAddress.isValidDerpMapUrl('   '), isTrue);
      expect(
        TailcatAddress.isValidDerpMapUrl('https://derp.example.com/map.json'),
        isTrue,
      );
      for (final localHttp in [
        'http://localhost:8080/derp',
        'http://sub.localhost/derp',
        'http://127.0.0.1:8080/derp',
        'http://[::1]:8080/derp',
        'http://10.0.0.5/derp',
        'http://172.16.0.1/derp',
        'http://192.168.1.10/derp',
        'http://[fd00::1]:8080/derp',
      ]) {
        expect(
          TailcatAddress.isValidDerpMapUrl(localHttp),
          isTrue,
          reason: localHttp,
        );
      }
      for (final rejected in [
        'http://derp.example.com/map.json',
        'http://1.1.1.1/map.json',
        'http://[2001:4860:4860::8888]/map.json',
        'ftp://derp.example.com',
        'https://',
        'https://user:pass@derp.example.com/map.json',
        'https://@derp.example.com/map.json',
      ]) {
        expect(
          TailcatAddress.isValidDerpMapUrl(rejected),
          isFalse,
          reason: rejected,
        );
      }
    });
  });

  group('Spi Tailcat validation and Mosh exclusion', () {
    test('rejects Tailcat combined with jump, proxy, Tailscale, ProxyCommand, or Mosh', () {
      const base = SshCredential(
        ip: '',
        tailcatAddress: _kValidTailcatAddr,
      );
      expect(const Spi(name: 'ok', ssh: base).validate(), isNull);
      expect(
        const Spi(name: 'empty-host', ssh: SshCredential(ip: '')).validate(),
        SpiValidationError.missingSshHost,
      );
      expect(
        Spi(name: 'jump', ssh: base.copyWith(jumpIds: () => ['j1'])).validate(),
        SpiValidationError.tailcatConflict,
      );
      expect(
        Spi(name: 'proxy', ssh: base.copyWith(proxyId: () => 'p1')).validate(),
        SpiValidationError.tailcatConflict,
      );
      expect(
        Spi(
          name: 'ts',
          ssh: base.copyWith(tailscaleAccountId: () => 'ts1'),
        ).validate(),
        SpiValidationError.tailcatConflict,
      );
      expect(
        Spi(
          name: 'cmd',
          ssh: base.copyWith(proxyCommand: () => 'nc %h %p'),
        ).validate(),
        SpiValidationError.tailcatConflict,
      );
      expect(
        Spi(name: 'mosh', ssh: base.copyWith(moshEnabled: true)).validate(),
        SpiValidationError.tailcatConflict,
      );
      expect(base.copyWith(moshEnabled: true).canUseMosh, isFalse);
    });
    test('genClient rejects an empty host without Tailcat address before dialing', () async {
      await expectLater(
        () => genClient(const Spi(name: 'stripped-tc', ssh: SshCredential(ip: ''))),
        throwsA(isA<SSHErr>().having((e) => e.type, 'type', SSHErrType.connect)),
      );
    });

    test('Snippet refuses \${host} expansion on Tailcat servers instead of expanding a placeholder', () async {
      await initRustLibForTest();
      const tcSpi = Spi(
        name: 'tc-box',
        ssh: SshCredential(ip: '', tailcatAddress: _kValidTailcatAddr),
      );
      expect(
        () => const Snippet(id: 'snip-1', name: 'ping', script: r'echo ${host}')
            .fmtWithSpi(tcSpi),
        throwsA(isA<SnippetException>()),
      );
    });
  });

  group('TailscaleManager Tailcat integration', () {
    test('connectTailcatSsh honors caller timeout and passes derpMapUrl', () async {
      final fake = _FakeTailcatEngine();
      final manager = TailscaleManager(engine: fake);

      expect(manager.validateTailcatAddress(_kValidTailcatAddr), isTrue);
      expect(manager.verifyTailcatAddressIfAvailable(_kValidTailcatAddr), isTrue);
      expect(fake.validated, [_kValidTailcatAddr, _kValidTailcatAddr]);

      final socket = await manager.connectTailcatSsh(
        _kValidTailcatAddr,
        2222,
        derpMapUrl: 'https://derp.example.com/map.json',
        timeout: const Duration(seconds: 5),
      );
      expect(fake.dialed, hasLength(1));
      final (addr, port, derp, timeout) = fake.dialed.single;
      expect(addr, _kValidTailcatAddr);
      expect(port, 2222);
      expect(derp, 'https://derp.example.com/map.json');
      expect(timeout, const Duration(seconds: 5));

      await socket.close();
    });

    test('verifyTailcatAddressIfAvailable falls back to syntax when unavailable and rejects internal errors', () {
      final unavailable = TailscaleManager(engine: _FakeTailcatEngine(available: false));
      expect(unavailable.verifyTailcatAddressIfAvailable(_kValidTailcatAddr), isTrue);
      expect(unavailable.verifyTailcatAddressIfAvailable('not-valid'), isFalse);

      final failing = _FakeTailcatEngine()
        ..onValidate = (_) => throw const TailscaleErr(
              type: TailscaleErrType.internal,
              message: 'panic',
            );
      expect(
        TailscaleManager(engine: failing).verifyTailcatAddressIfAvailable(_kValidTailcatAddr),
        isFalse,
      );
    });

    test('connectTailcatSsh throws unavailable when native library is missing', () async {
      final manager = TailscaleManager(engine: _FakeTailcatEngine(available: false));
      await expectLater(
        () => manager.connectTailcatSsh(_kValidTailcatAddr, 22),
        throwsA(
          isA<TailscaleErr>().having(
            (e) => e.type,
            'type',
            TailscaleErrType.unavailable,
          ),
        ),
      );
    });

    test('genClient falls back to alterUrl on retryable Tailcat errors but not on invalidArg', () async {
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);
      var accepted = 0;
      final acceptedDone = Completer<void>();
      final sub = server.listen((client) {
        accepted++;
        client.destroy();
        if (!acceptedDone.isCompleted) acceptedDone.complete();
      });
      addTearDown(sub.cancel);

      final prev = TailscaleManager.shared;
      addTearDown(() => TailscaleManager.shared = prev);

      final retryableEngine = _FakeTailcatEngine()
        ..onDial = (_, _, {derpMapUrl, required timeout}) async {
          throw const TailscaleErr(
            type: TailscaleErrType.timeout,
            message: 'tailcat timed out',
          );
        };
      TailscaleManager.shared = TailscaleManager(engine: retryableEngine);

      final spi = Spi(
        id: 'tc-alter',
        name: 'tc-alter',
        ssh: SshCredential(
          ip: '',
          port: 22,
          user: 'ops',
          tailcatAddress: _kValidTailcatAddr,
          alterUrl: 'alt@127.0.0.1:${server.port}',
        ),
      );
      final client = await genClient(
        spi,
        timeout: const Duration(seconds: 2),
        hostCertAuthorities: const [],
      );
      addTearDown(client.close);
      await acceptedDone.future.timeout(const Duration(seconds: 2));
      expect(retryableEngine.dialed, hasLength(1));
      expect(accepted, 1, reason: 'retryable Tailcat error must dial alterUrl');
      client.close();

      final invalidEngine = _FakeTailcatEngine()
        ..onDial = (_, _, {derpMapUrl, required timeout}) async {
          throw const TailscaleErr(
            type: TailscaleErrType.invalidArg,
            message: 'invalid tailcat address',
          );
        };
      TailscaleManager.shared = TailscaleManager(engine: invalidEngine);

      await expectLater(
        () => genClient(
          spi,
          timeout: const Duration(seconds: 2),
          hostCertAuthorities: const [],
        ),
        throwsA(isA<SSHErr>().having((e) => e.type, 'type', SSHErrType.connect)),
      );
      expect(accepted, 1, reason: 'invalidArg must not fall back to alterUrl');
      expect(
        isJumpFailoverError(
          const TailscaleErr(
            type: TailscaleErrType.unavailable,
            message: 'missing native lib',
          ),
        ),
        isTrue,
      );
    });

    test('native FFI validateTailcatAddr accepts real CBOR address and rejects garbage', () {
      const native = NativeTailscaleEngine();
      if (!native.isAvailable) return;
      expect(native.validateTailcatAddr(_kValidTailcatAddr), isTrue);
      expect(native.validateTailcatAddr('tc-not-valid-cbor'), isFalse);
      expect(native.validateTailcatAddr(''), isFalse);
    });
  });
}
