import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/ssh_discovery/cloudflare.dart';
import 'package:server_box/core/ssh_discovery/ssh_config.dart';
import 'package:server_box/core/ssh_discovery/ssh_discovery.dart';
import 'package:server_box/core/ssh_discovery/tailscale.dart';
import 'package:server_box/core/tailscale/engine.dart';
import 'package:server_box/core/tailscale/manager.dart';
import 'package:server_box/core/tailscale/peers.dart';
import 'package:server_box/data/model/route/legacy_spi.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';

import '../../helpers/rust_lib_helper.dart';

void main() {
  setUpAll(initRustLibForTest);

  group('Tailscale', () {
    const ts = TailscaleDiscovery('/usr/bin/tailscale');

    Map<String, Object?> peer(String host, String os, {bool online = true}) => {
      'ID': 'n-$host',
      'HostName': host,
      'DNSName': '$host.example.ts.net.',
      'OS': os,
      'Online': online,
      'TailscaleIPs': ['100.64.0.${host.length}', 'fd7a::1'],
    };

    String status({bool magicDns = true, String state = 'Running'}) =>
        jsonEncode({
          'BackendState': state,
          'CurrentTailnet': {
            'Name': 'me@example.com',
            'MagicDNSSuffix': 'example.ts.net',
            'MagicDNSEnabled': magicDns,
          },
          'Peer': {
            'a': peer('nas', 'linux'),
            'b': peer('phone', 'iOS'),
            'c': peer('desk', 'windows', online: false),
          },
        });

    test('peers by MagicDNS name, phones left out', () {
      final run = ts.parse(status());
      expect(run.scope, 'example.ts.net');
      expect(run.hosts.map((e) => (e.server.base.name, e.host, e.online)), [
        ('nas', 'nas.example.ts.net', true),
        ('desk', 'desk.example.ts.net', false),
      ]);
      expect(run.hosts.first.detail, '100.64.0.3 · linux');
    });

    test('by IPv4 without MagicDNS', () {
      final run = ts.parse(status(magicDns: false));
      expect(run.hosts.map((e) => e.host), ['100.64.0.3', '100.64.0.4']);
    });

    test('a backend not running is an error, not an empty list', () {
      expect(
        () => ts.parse(status(state: 'Stopped')),
        throwsA(isA<SshDiscoveryException>()),
      );
    });

    test('invalid json is treated as a stopped backend error', () {
      expect(
        () => ts.parse('not json'),
        throwsA(isA<SshDiscoveryException>()),
      );
    });

    test('fallbacks for empty hostname, id, suffix and IPv6-only peers', () {
      final raw = jsonEncode({
        'BackendState': 'Running',
        'CurrentTailnet': {
          'Name': 'fallback-tailnet',
          'MagicDNSSuffix': '',
          'MagicDNSEnabled': false,
        },
        'Peer': {
          'a': {
            'ID': '',
            'HostName': '',
            'DNSName': 'box.example.ts.net.',
            'OS': 'linux',
            'Online': true,
            'TailscaleIPs': ['fd7a::2', '100.64.0.9'],
          },
          'b': {
            'ID': '',
            'HostName': '',
            'DNSName': '',
            'OS': 'android',
            'Online': true,
            'TailscaleIPs': ['100.64.0.10'],
          },
          'c': {
            'ID': '',
            'HostName': '',
            'DNSName': '',
            'OS': 'freebsd',
            'Online': true,
            'TailscaleIPs': ['fd7a::3'],
          },
        },
      });
      final run = ts.parse(raw);
      expect(run.scope, 'fallback-tailnet');
      expect(run.hosts.map((e) => (e.key, e.server.base.name, e.host, e.detail)), [
        ('100.64.0.9', 'box', '100.64.0.9', '100.64.0.9 · linux'),
        ('fd7a::3', 'fd7a::3', 'fd7a::3', 'fd7a::3 · freebsd'),
      ]);
    });

    test('TailscaleManager.fetchStatus parses status JSON through Rust FFI', () async {
      final mgr = TailscaleManager(
        engine: _FakeStatusEngine(status()),
        stateRootResolver: () async => '/fake/ts',
        defaultHostnameResolver: () => 'test-host',
      );
      const acc = TailscaleAccount(
        id: 'ts-ffi-1',
        name: 'Lab',
        authMode: TailscaleAuthMode.authKey,
        authKey: 'tskey-auth-1',
      );

      final TailscaleTailnetStatus parsed = await mgr.fetchStatus(acc);
      expect(parsed.isRunning, isTrue);
      expect(parsed.canToggleMagicDns, isTrue);
      expect(parsed.displayTailnet, 'example.ts.net');
      expect(parsed.peers.map((p) => (p.name, p.online, p.isMobile, p.ipv4, p.ipv6)), [
        ('nas', true, false, '100.64.0.3', 'fd7a::1'),
        ('phone', true, true, '100.64.0.5', 'fd7a::1'),
        ('desk', false, false, '100.64.0.4', 'fd7a::1'),
      ]);
    });
  });

  group('Cloudflare', () {
    test('ssh:// rules with a hostname, through cloudflared', () {
      final hosts = CloudflareDiscovery.hostsOf(
        {'name': 'home', 'status': 'healthy'},
        {
          'config': {
            'ingress': [
              {'hostname': 'ssh.example.com', 'service': 'ssh://localhost:22'},
              {'hostname': 'web.example.com', 'service': 'http://localhost:80'},
              {'hostname': '*.example.com', 'service': 'ssh://localhost:22'},
              {'service': 'http_status:404'},
            ],
          },
        },
      );
      expect(hosts.single.host, 'ssh.example.com');
      expect(hosts.single.online, isTrue);
      expect(hosts.single.detail, 'home · ssh://localhost:22');
      expect(
        hosts.single.server.ssh?.proxyCommand,
        CloudflareDiscovery.proxyCommand,
      );
    });

    test('a locally managed tunnel has no configuration to read', () {
      expect(
        CloudflareDiscovery.hostsOf({'status': 'down'}, {'config': null}),
        isEmpty,
      );
    });
  });

  test('SSH config: each host carries the hops its jumps name', () {
    const bastion = LegacySpiData(
      base: Spi(name: 'bastion', id: 'b'),
      ssh: SshCredential(ip: 'bastion.example.com'),
    );
    const edge = LegacySpiData(
      base: Spi(name: 'edge', id: 'e'),
      ssh: SshCredential(ip: '10.0.0.1', jumpIds: ['b']),
    );
    const db = LegacySpiData(
      base: Spi(name: 'db', id: 'd'),
      ssh: SshCredential(ip: '10.0.0.2', jumpIds: ['e']),
    );
    final hosts = SshConfigDiscovery.hostsOf([bastion, edge, db]);
    expect(hosts.map((e) => e.via.map((v) => v.base.id).toList()), [
      <String>[],
      ['b'],
      ['b', 'e'],
    ]);
    expect(hosts.last.detail, 'ProxyJump edge');
  });

  test('SshConfigDiscovery.isPermissionDeniedError uses PathAccessException and OS error codes', () {
    expect(
      SshConfigDiscovery.isPermissionDeniedError(
        const PathAccessException('/Users/u/.ssh/config', OSError('denied', 13)),
        isWindows: false,
      ),
      isTrue,
    );
    expect(
      SshConfigDiscovery.isPermissionDeniedError(
        const FileSystemException('localized error', '/Users/u/.ssh/config', OSError('操作不被允许', 1)),
        isWindows: false,
      ),
      isTrue,
    );
    expect(
      SshConfigDiscovery.isPermissionDeniedError(
        const FileSystemException('denied', r'C:\.ssh\config', OSError('拒绝访问', 5)),
        isWindows: true,
      ),
      isTrue,
    );
    expect(
      SshConfigDiscovery.isPermissionDeniedError(
        const FileSystemException('not found', '/Users/u/.ssh/config', OSError('No such file', 2)),
        isWindows: false,
      ),
      isFalse,
    );
  });
}

final class _FakeStatusEngine implements TailscaleEngine {
  _FakeStatusEngine(this.rawStatus);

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
      const TailscaleNodeState(state: TailscaleBackendState.running);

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

  @override
  Future<void> logoutNode(int handle, Duration timeout) async {}

  @override
  Future<void> closeNode(int handle) async {}

  @override
  void setAccountDeleted(String accountId, {required bool deleted}) {}
}
