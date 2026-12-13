import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/route/connection.dart';
import 'package:server_box/core/route/route_dial_service.dart';
import 'package:server_box/core/route/route_planner.dart';
import 'package:server_box/core/ssh/client.dart';
import 'package:server_box/core/tailscale/engine.dart';
import 'package:server_box/core/tailscale/errors.dart';
import 'package:server_box/core/tailscale/manager.dart';
import 'package:server_box/core/tailscale/tailcat_addr.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/route/credential.dart' as rc;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/route_graph.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/snippet.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/store/stores.dart';

import '../../helpers/idle_ssh_socket.dart';
import '../../helpers/route_fixture.dart';
import '../../helpers/rust_lib_helper.dart';
import '../../helpers/test_db.dart';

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

  group('RoutePlanner Tailcat validation and Mosh exclusion', () {
    setUp(openTestDb);
    tearDown(closeTestDb);

    test('validates Tailcat on SSH, rejects Tailcat on Monitor, and excludes Mosh on hopped routes', () {
      const cred = rc.SshCredential(id: 'c1', ownerServerId: 's1', user: 'root');
      const tcHop = TailcatNode(
        id: 'tc1',
        ownerServerId: 's1',
        address: _kValidTailcatAddr,
      );
      const sshViaTc = SshNode(
        id: 'n-ssh',
        ownerServerId: 's1',
        host: TailcatNode.displayHost,
        port: 22,
        credentialId: 'c1',
        via: 'tc1',
      );
      const okSpi = Spi(
        id: 's1',
        name: 'ok',
        routes: [ServerRoute(nodeId: 'n-ssh')],
      );
      final okPlanner = RoutePlanner(
        nodesById: const {'n-ssh': sshViaTc, 'tc1': tcHop},
        credentialsById: const {'c1': cred},
        tailscaleAccountsById: const {},
      );
      expect(okPlanner.validate(okSpi).isValid, isTrue);
      expect(tcHop.kind.isDeviceLocalHop, isTrue);
      expect(tcHop.via, isNull);

      // TailcatNode is rejected as a hop for MonitorNode.
      const monCred = rc.MonitorCredential(id: 'mc1', ownerServerId: 's1');
      final monViaTc = MonitorNode(
        id: 'n-mon',
        ownerServerId: 's1',
        url: Uri.parse('https://10.0.0.1:3770'),
        credentialId: 'mc1',
        via: 'tc1',
      );
      final monPlanner = RoutePlanner(
        nodesById: {'n-mon': monViaTc, 'tc1': tcHop},
        credentialsById: {'mc1': monCred},
        tailscaleAccountsById: const {},
      );
      expect(
        monPlanner
            .validate(
              const Spi(
                id: 's1',
                name: 'mon-tc',
                routes: [ServerRoute(nodeId: 'n-mon')],
              ),
            )
            .errors
            .map((e) => e.kind),
        contains(RouteValidationErrorKind.tailcatOnlyForSsh),
      );

      // TailcatNode cannot be placed directly in Spi.routes as a destination.
      expect(
        okPlanner
            .validate(
              const Spi(
                id: 's1',
                name: 'tc-dest',
                routes: [ServerRoute(nodeId: 'tc1')],
              ),
            )
            .errors
            .map((e) => e.kind),
        contains(RouteValidationErrorKind.nonDestinationRoute),
      );

      // Mosh is only eligible on direct SshNode routes (via == null).
      final dummyClient = SSHClient(IdleSshSocket(), username: 'root');
      addTearDown(dummyClient.close);
      final hoppedConn = SshConnection(
        route: const ServerRoute(nodeId: 'n-ssh'),
        destination: sshViaTc,
        client: dummyClient,
      );
      expect(hoppedConn.canUseMosh, isFalse);
    });

    test('a dial rejects an empty host without Tailcat address before dialing', () async {
      final spi = seedSshServer(id: 'stripped-tc', name: 'stripped-tc', host: '');
      await expectLater(
        () => RouteDialService.dialSsh(spi),
        throwsA(isA<SSHErr>().having((e) => e.type, 'type', SSHErrType.connect)),
      );
    });

    test('Snippet refuses \${host} expansion on Tailcat servers instead of expanding a placeholder', () async {
      await initRustLibForTest();
      const tcSpi = Spi(
        id: 'tc-box',
        name: 'tc-box',
        routes: [ServerRoute(nodeId: 'tc-box:ssh')],
      );
      Stores.server.saveWithOwned(
        tcSpi,
        credentials: const [
          rc.SshCredential(id: 'tc-box:cred', ownerServerId: 'tc-box', user: 'root'),
        ],
        nodes: const [
          TailcatNode(
            id: 'tc-box:tc',
            ownerServerId: 'tc-box',
            address: _kValidTailcatAddr,
          ),
          SshNode(
            id: 'tc-box:ssh',
            ownerServerId: 'tc-box',
            host: TailcatNode.displayHost,
            port: 22,
            credentialId: 'tc-box:cred',
            via: 'tc-box:tc',
          ),
        ],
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

    test('a dial falls back to the secondary route on retryable Tailcat errors but not on invalidArg', () async {
      await openTestDb();
      addTearDown(closeTestDb);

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

      const spi = Spi(
        id: 'tc-alter',
        name: 'tc-alter',
        routes: [
          ServerRoute(nodeId: 'tc-alter:ssh'),
          ServerRoute(nodeId: 'tc-alter:ssh-alt'),
        ],
      );
      Stores.server.saveWithOwned(
        spi,
        credentials: const [
          rc.SshCredential(id: 'tc-alter:cred', ownerServerId: 'tc-alter', user: 'ops'),
          rc.SshCredential(id: 'tc-alter:cred-alt', ownerServerId: 'tc-alter', user: 'alt'),
        ],
        nodes: [
          const TailcatNode(
            id: 'tc-alter:tc',
            ownerServerId: 'tc-alter',
            address: _kValidTailcatAddr,
          ),
          const SshNode(
            id: 'tc-alter:ssh',
            ownerServerId: 'tc-alter',
            host: TailcatNode.displayHost,
            port: 22,
            credentialId: 'tc-alter:cred',
            via: 'tc-alter:tc',
          ),
          SshNode(
            id: 'tc-alter:ssh-alt',
            ownerServerId: 'tc-alter',
            host: '127.0.0.1',
            port: server.port,
            credentialId: 'tc-alter:cred-alt',
          ),
        ],
      );
      // The secondary address hangs up on accept: the dial fails, after it.
      await expectLater(
        RouteDialService.dialSsh(
          spi,
          timeout: const Duration(seconds: 2),
          hostCertAuthorities: const [],
        ),
        throwsA(anything),
      );
      await acceptedDone.future.timeout(const Duration(seconds: 2));
      expect(retryableEngine.dialed, hasLength(1));
      expect(accepted, 1, reason: 'retryable Tailcat error must dial secondary route');

      final invalidEngine = _FakeTailcatEngine()
        ..onDial = (_, _, {derpMapUrl, required timeout}) async {
          throw const TailscaleErr(
            type: TailscaleErrType.invalidArg,
            message: 'invalid tailcat address',
          );
        };
      TailscaleManager.shared = TailscaleManager(engine: invalidEngine);

      await expectLater(
        () => RouteDialService.dialSsh(
          spi,
          timeout: const Duration(seconds: 2),
          hostCertAuthorities: const [],
        ),
        throwsA(isA<SSHErr>().having((e) => e.type, 'type', SSHErrType.connect)),
      );
      expect(accepted, 1, reason: 'invalidArg must not fall back to secondary route');
      expect(
        isTransientSshError(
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
