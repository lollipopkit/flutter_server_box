import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/ssh_discovery/tailscale.dart';
import 'package:server_box/core/tailscale/engine.dart';
import 'package:server_box/core/tailscale/errors.dart';
import 'package:server_box/core/tailscale/manager.dart';
import 'package:server_box/core/tailscale/peers.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/src/rust/api/tailscale.dart' as ts_ffi;

void main() {
  group('TailscaleTailnetStatus.fromFfi', () {
    test('normalizes peers, sorts online first then case-insensitively, and drops addressless entries', () {
      const raw = ts_ffi.TailscaleStatusItem(
        state: 'Running',
        tailnet: 'me@example.com',
        magicDnsEnabled: true,
        magicDnsSuffix: 'example.ts.net',
        peers: [
          ts_ffi.TailscalePeerItem(
            id: 'p-off',
            name: 'Alpha',
            dnsName: 'alpha.example.ts.net.',
            ips: ['100.64.0.2'],
            os: 'linux',
            online: false,
          ),
          ts_ffi.TailscalePeerItem(
            id: 'p-empty',
            name: 'ghost',
            dnsName: '   ',
            ips: [],
            os: 'linux',
            online: true,
          ),
          ts_ffi.TailscalePeerItem(
            id: 'p-zeta',
            name: 'zeta',
            dnsName: 'zeta.example.ts.net.',
            ips: ['fd7a::9', '100.64.0.9'],
            os: 'Android',
            online: true,
          ),
          ts_ffi.TailscalePeerItem(
            id: 'p-beta',
            name: 'Beta',
            dnsName: 'beta.example.ts.net.',
            ips: ['fd7a::3'],
            os: 'freebsd',
            online: true,
          ),
          ts_ffi.TailscalePeerItem(
            id: '',
            name: '',
            dnsName: 'unnamed.example.ts.net.',
            ips: ['100.64.0.12'],
            os: 'iOS',
            online: true,
          ),
        ],
      );

      final status = TailscaleTailnetStatus.fromFfi(raw);
      expect(status.isRunning, isTrue);
      expect(status.onlineCount, 3);
      expect(status.hasIpv4, isTrue);
      expect(status.canToggleMagicDns, isTrue);
      expect(status.displayTailnet, 'example.ts.net');
      expect(status.peers.map((p) => p.name), ['Beta', 'unnamed', 'zeta', 'Alpha']);

      final beta = status.peers[0];
      expect(beta.ipv4, isNull);
      expect(beta.ipv6, 'fd7a::3');
      expect(beta.primaryIp, 'fd7a::3');
      expect(beta.isMobile, isFalse);
      expect(beta.addressFor(TailscalePeerAddressKind.ip), 'fd7a::3');
      expect(beta.addressFor(TailscalePeerAddressKind.magicDns), 'beta.example.ts.net');

      final unnamed = status.peers[1];
      expect(unnamed.id, '100.64.0.12');
      expect(unnamed.isMobile, isTrue);

      final zeta = status.peers[2];
      expect(zeta.ipv4, '100.64.0.9');
      expect(zeta.ipv6, 'fd7a::9');
      expect(zeta.isMobile, isTrue);
      expect(zeta.addressFor(TailscalePeerAddressKind.ip), '100.64.0.9');
      expect(zeta.addressFor(TailscalePeerAddressKind.magicDns), 'zeta.example.ts.net');
      expect(zeta.matchesQuery('ZETA'), isTrue);
      expect(zeta.matchesQuery('fd7a::9'), isTrue);
      expect(zeta.matchesQuery('android'), isTrue);
      expect(zeta.matchesQuery('100.64.0.9'), isTrue);
      expect(zeta.matchesQuery('example.ts.net'), isTrue);
      expect(zeta.matchesQuery('nomatch'), isFalse);
    });

    test('canToggleMagicDns is false when MagicDNS is disabled or no peer has dnsName', () {
      const disabled = ts_ffi.TailscaleStatusItem(
        state: 'Running',
        magicDnsEnabled: false,
        peers: [
          ts_ffi.TailscalePeerItem(
            id: '1',
            name: 'nas',
            dnsName: 'nas.example.ts.net',
            ips: ['100.64.0.1'],
            online: true,
          ),
        ],
      );
      expect(TailscaleTailnetStatus.fromFfi(disabled).canToggleMagicDns, isFalse);

      const noDns = ts_ffi.TailscaleStatusItem(
        state: 'Running',
        magicDnsEnabled: true,
        peers: [
          ts_ffi.TailscalePeerItem(
            id: '1',
            name: 'nas',
            ips: ['100.64.0.1'],
            online: true,
          ),
        ],
      );
      expect(TailscaleTailnetStatus.fromFfi(noDns).canToggleMagicDns, isFalse);
    });
  });

  group('formatMonitorUrlForPeer', () {
    test('formats defaults and preserves scheme, port, and path', () {
      expect(formatMonitorUrlForPeer('100.64.0.5'), 'https://100.64.0.5:3770');
      expect(formatMonitorUrlForPeer('fd7a::5'), 'https://[fd7a::5]:3770');
      expect(formatMonitorUrlForPeer('[fd7a::5]'), 'https://[fd7a::5]:3770');
      expect(
        formatMonitorUrlForPeer('nas.example.ts.net'),
        'https://nas.example.ts.net:3770',
      );
      expect(
        formatMonitorUrlForPeer(
          '100.64.0.5',
          existingUrl: 'http://100.64.0.1:8080',
        ),
        'http://100.64.0.5:8080',
      );
      expect(
        formatMonitorUrlForPeer(
          '100.64.0.5',
          existingUrl: 'https://100.64.0.1:8443/agent',
        ),
        'https://100.64.0.5:8443/agent',
      );
      expect(
        formatMonitorUrlForPeer(
          '100.64.0.5',
          existingUrl: 'https://old.example.com',
        ),
        'https://100.64.0.5',
      );
      expect(
        formatMonitorUrlForPeer('100.64.0.5', existingUrl: 'http://'),
        'http://100.64.0.5:3770',
      );
      expect(
        formatMonitorUrlForPeer('100.64.0.5', existingUrl: 'not a url'),
        'https://100.64.0.5:3770',
      );
    });
  });

  group('TailscaleManager.fetchStatus and UserspaceTailscaleDiscovery.auto', () {
    late TailscaleManager previousManager;

    setUp(() {
      previousManager = TailscaleManager.shared;
    });

    tearDown(() {
      TailscaleManager.shared = previousManager;
    });

    test('fetchStatus parses status and wraps parser errors in TailscaleErrType.io', () async {
      final engine = _FakeEngine('{"raw":true}');
      final mgr = TailscaleManager(
        engine: engine,
        stateRootResolver: () async => '/fake/ts',
        defaultHostnameResolver: () => 'test-host',
        statusParser: (_) => const ts_ffi.TailscaleStatusItem(
          state: 'Running',
          tailnet: 'lab.ts.net',
          magicDnsEnabled: true,
          peers: [
            ts_ffi.TailscalePeerItem(
              id: 'p1',
              name: 'nas',
              dnsName: 'nas.lab.ts.net.',
              ips: ['100.64.0.10'],
              os: 'linux',
              online: true,
            ),
          ],
        ),
      );

      const acc = TailscaleAccount(
        id: 'acc-1',
        name: 'Lab',
        authMode: TailscaleAuthMode.authKey,
        authKey: 'tskey-auth-1',
      );

      final parsed = await mgr.fetchStatus(acc);
      expect(parsed.isRunning, isTrue);
      expect(parsed.peers.single.name, 'nas');
      expect(parsed.peers.single.ipv4, '100.64.0.10');

      final brokenMgr = TailscaleManager(
        engine: engine,
        stateRootResolver: () async => '/fake/ts',
        defaultHostnameResolver: () => 'test-host',
        statusParser: (_) => throw StateError('bad status'),
      );
      await expectLater(
        () => brokenMgr.fetchStatus(acc),
        throwsA(
          isA<TailscaleErr>().having(
            (e) => e.type,
            'type',
            TailscaleErrType.io,
          ),
        ),
      );
    });

    test('UserspaceTailscaleDiscovery.auto tracks whether the account node is running', () async {
      final engine = _FakeEngine('{}');
      final mgr = TailscaleManager(
        engine: engine,
        stateRootResolver: () async => '/fake/ts',
        defaultHostnameResolver: () => 'test-host',
      );
      TailscaleManager.shared = mgr;

      const acc = TailscaleAccount(
        id: 'acc-auto',
        name: 'AutoLab',
        authMode: TailscaleAuthMode.authKey,
        authKey: 'tskey-auth-1',
      );
      final discovery = UserspaceTailscaleDiscovery(acc);
      expect(discovery.auto, isFalse);

      await mgr.ensureRunning(acc);
      expect(discovery.auto, isTrue);

      await mgr.disconnect(acc.id);
      expect(discovery.auto, isFalse);
    });
  });
}

final class _FakeEngine implements TailscaleEngine {
  _FakeEngine(this.rawStatus);

  final String rawStatus;
  final _handles = <String, int>{};
  int _next = 1;

  @override
  bool get isAvailable => true;

  @override
  Future<int> openNode({
    required TailscaleAccount account,
    required String stateDir,
    required String defaultHostname,
  }) async {
    return _handles.putIfAbsent(account.id, () => _next++);
  }

  @override
  int lookupNode(String accountId) => _handles[accountId] ?? 0;

  @override
  Future<void> startNode(int handle) async {}

  @override
  Future<void> startLoginInteractive(int handle) async {}

  @override
  Future<void> waitUp(int handle, Duration timeout) async {}

  @override
  Future<TailscaleNodeState> getState(int handle) async =>
      const TailscaleNodeState(
        state: TailscaleBackendState.running,
        ips: ['100.64.0.2'],
      );

  @override
  Future<String> statusJson(int handle, Duration timeout) async => rawStatus;

  @override
  Future<TailscaleConn> dialTcp(
    int handle,
    String host,
    int port,
    Duration timeout,
  ) {
    throw UnimplementedError();
  }

  @override
  Future<void> logoutNode(int handle, Duration timeout) async {}

  @override
  Future<void> closeNode(int handle) async {
    _handles.removeWhere((_, v) => v == handle);
  }

  @override
  void setAccountDeleted(String accountId, {required bool deleted}) {}

  @override
  bool validateTailcatAddr(String address) => true;

  @override
  Future<TailscaleConn> dialTailcatTcp(
    String address,
    int port, {
    String? derpMapUrl,
    required Duration timeout,
  }) {
    throw UnimplementedError();
  }
}
