import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dartssh2/dartssh2.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/route/connection.dart';
import 'package:server_box/core/route/dial_cancel.dart';
import 'package:server_box/core/route/dial_trace.dart';
import 'package:server_box/core/route/dial_trace_exporter.dart';
import 'package:server_box/core/route/failures.dart';
import 'package:server_box/core/route/node_dialers.dart';
import 'package:server_box/core/route/route_dialer.dart';
import 'package:server_box/core/route/route_transport.dart';
import 'package:server_box/core/ssh/dial_hooks.dart';
import 'package:server_box/core/tailscale/errors.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/route_graph.dart';
import 'package:server_box/data/model/server/private_key_info.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/store/cloudflare_token.dart';
import 'package:server_box/src/rust/api/protocol.dart';

import '../../helpers/rust_lib_helper.dart';

DialTrace _sampleTrace(
  String serverId, {
  required DateTime at,
  bool succeeded = false,
  List<DialAttemptTrace> attempts = const [],
}) => DialTrace(
  serverId: serverId,
  timestamp: at,
  mode: DialMode.sequential,
  totalDurationMs: 42,
  succeeded: succeeded,
  networks: const [DialNetworkKind.wifi, DialNetworkKind.vpn],
  appVersion: '1.0.2129',
  platform: 'android',
  osVersion: 'Android 16 (2026-12-18 01:45:12)',
  attempts: attempts,
);

Spi _testSpi(String id) => Spi(
  id: id,
  name: 'prod-web-01',
);

final class _FakeNetworkInterface implements NetworkInterface {
  _FakeNetworkInterface(this.name);

  @override
  final String name;

  @override
  int get index => 0;

  @override
  List<InterfaceAddress> get addresses => const [];
}

final class _NoopTransport implements RouteTransport {
  @override
  String? get remoteIp => null;

  @override
  void destroy() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _FakeSshClient implements SSHClient {
  @override
  void close() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _ThrowingError {
  @override
  String toString() => throw StateError('toString exploded');
}

final class _ThrowingSshDialHooks implements SshDialHooks {
  _ThrowingSshDialHooks(this.error);

  final Object error;

  @override
  Future<SSHSocket> open(SshDialAttempt attempt) => Future.error(error);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _SequencedProxyDialer implements NodeDialer {
  _SequencedProxyDialer(this.handlers);

  final List<Future<RouteTransport> Function(DialTarget next)> handlers;
  var _index = 0;

  @override
  Future<RouteTransport> open(
    Node node, {
    required DialTarget next,
    required RouteDialContext context,
    RouteTransport? via,
    required DialCancel cancel,
  }) {
    final handler =
        handlers[_index < handlers.length ? _index : handlers.length - 1];
    _index++;
    return handler(next);
  }
}

void main() {
  setUpAll(initRustLibForTest);
  tearDown(() {
    DialNetworkProbe.checkConnectivityOverride = null;
    DialNetworkProbe.listInterfacesOverride = null;
    DialNetworkProbe.operatingSystemOverride = null;
    DialNetworkProbe.resetCacheForTesting();
  });

  group('DialTraceBuffer', () {
    test('bounds entries per server and returns newest first', () {
      final buf = DialTraceBuffer(maxPerServer: 2, maxTotal: 10);
      final t1 = _sampleTrace('s1', at: DateTime.utc(2026, 12, 18, 1, 0, 1));
      final t2 = _sampleTrace('s1', at: DateTime.utc(2026, 12, 18, 1, 0, 2));
      final t3 = _sampleTrace('s1', at: DateTime.utc(2026, 12, 18, 1, 0, 3));

      buf
        ..record(t1)
        ..record(t2)
        ..record(t3);

      expect(buf.length, 2);
      expect(buf.latestForServer('s1'), same(t3));
      expect(buf.forServer('s1'), [t3, t2]);
      expect(buf.forServer('s1', limit: 1), [t3]);
      expect(buf.forServer('s1', limit: 0), isEmpty);
      expect(buf.forServer('s1', limit: -1), isEmpty);
    });

    test('bounds total entries across servers and supports removeServer', () {
      final buf = DialTraceBuffer(maxPerServer: 5, maxTotal: 3);
      final a1 = _sampleTrace('a', at: DateTime.utc(2026, 12, 18, 1, 0, 1));
      final b1 = _sampleTrace('b', at: DateTime.utc(2026, 12, 18, 1, 0, 2));
      final a2 = _sampleTrace('a', at: DateTime.utc(2026, 12, 18, 1, 0, 3));
      final c1 = _sampleTrace('c', at: DateTime.utc(2026, 12, 18, 1, 0, 4));

      buf
        ..record(a1)
        ..record(b1)
        ..record(a2)
        ..record(c1);

      expect(buf.length, 3);
      expect(buf.forServer('a'), [a2]);
      expect(buf.forServer('b'), [b1]);
      expect(buf.forServer('c'), [c1]);

      buf.removeServer('b');
      expect(buf.length, 2);
      expect(buf.forServer('b'), isEmpty);
      expect(buf.forServer('a'), [a2]);
      expect(buf.forServer('c'), [c1]);
    });

    test('drops stale writes whose generation was invalidated by removeServer', () {
      final buf = DialTraceBuffer();
      final genBeforeDelete = buf.generationOf('srv-1');
      final stale = _sampleTrace('srv-1', at: DateTime.utc(2026, 12, 18, 1, 0, 1));
      buf.removeServer('srv-1');

      // Late completion from before deletion is discarded.
      buf.record(stale, expectedGeneration: genBeforeDelete);
      expect(buf.forServer('srv-1'), isEmpty);

      // A fresh dial for a replacement server reusing the ID records normally.
      final freshGen = buf.generationOf('srv-1');
      final fresh = _sampleTrace('srv-1', at: DateTime.utc(2026, 12, 18, 1, 0, 2));
      buf.record(fresh, expectedGeneration: freshGen);
      expect(buf.forServer('srv-1'), [fresh]);
    });
  });

  group('DialNetworkProbe', () {
    test('maps connectivity_plus multi-result combinations', () async {
      DialNetworkProbe.checkConnectivityOverride = () async => const [
        ConnectivityResult.wifi,
        ConnectivityResult.vpn,
        ConnectivityResult.wifi,
      ];

      final kinds = await DialNetworkProbe.detect();
      expect(kinds, [DialNetworkKind.wifi, DialNetworkKind.vpn]);
    });

    test('falls back to NetworkInterface.list on plugin failure or other', () async {
      DialNetworkProbe.checkConnectivityOverride = () async =>
          throw MissingPluginException('no plugin');
      DialNetworkProbe.listInterfacesOverride = () async => [
        _FakeNetworkInterface('wlan0'),
        _FakeNetworkInterface('tun0'),
        _FakeNetworkInterface('rmnet_data0'),
      ];
      DialNetworkProbe.operatingSystemOverride = 'android';

      expect(
        await DialNetworkProbe.detect(),
        [DialNetworkKind.wifi, DialNetworkKind.vpn, DialNetworkKind.cellular],
      );

      DialNetworkProbe.checkConnectivityOverride = () async => const [
        ConnectivityResult.other,
      ];
      DialNetworkProbe.listInterfacesOverride = () async => [
        _FakeNetworkInterface('enp3s0'),
        _FakeNetworkInterface('tailscale0'),
      ];
      DialNetworkProbe.operatingSystemOverride = 'linux';

      expect(
        await DialNetworkProbe.detect(),
        [DialNetworkKind.ethernet, DialNetworkKind.vpn],
      );
    });

    test('distinguishes iOS en0 from macOS en0 and returns unknown on failure', () async {
      expect(
        DialNetworkProbe.inferFromInterfaceNames(
          const ['en0', 'utun3'],
          operatingSystem: 'ios',
        ),
        [DialNetworkKind.wifi, DialNetworkKind.vpn],
      );
      expect(
        DialNetworkProbe.inferFromInterfaceNames(
          const ['en0', 'utun3'],
          operatingSystem: 'macos',
        ),
        [DialNetworkKind.vpn],
      );

      DialNetworkProbe.checkConnectivityOverride = () async =>
          throw StateError('unavailable');
      DialNetworkProbe.listInterfacesOverride = () async =>
          throw const SocketException('no interfaces');

      expect(await DialNetworkProbe.detect(), [DialNetworkKind.unknown]);
    });

    test('cachedOrUnknown returns fresh cache and returns unknown once expired', () async {
      var now = DateTime.utc(2026, 12, 18, 1, 0, 0);
      DialNetworkProbe.nowOverride = () => now;
      DialNetworkProbe.seedCacheForTesting(
        const [DialNetworkKind.wifi],
        at: now,
      );
      expect(DialNetworkProbe.cachedOrUnknown, [DialNetworkKind.wifi]);

      now = now.add(const Duration(seconds: 6));
      expect(DialNetworkProbe.cachedOrUnknown, [DialNetworkKind.unknown]);

      // Clock moving backwards invalidates cached sample.
      DialNetworkProbe.seedCacheForTesting(
        const [DialNetworkKind.wifi],
        at: now,
      );
      now = now.subtract(const Duration(seconds: 1));
      expect(DialNetworkProbe.cachedOrUnknown, [DialNetworkKind.unknown]);
    });

    test('updates cachedOrUnknown immediately on connectivity change and probes fresh per dial', () async {
      final changes = StreamController<List<ConnectivityResult>>.broadcast();
      addTearDown(changes.close);
      var current = const [ConnectivityResult.wifi];
      DialNetworkProbe.checkConnectivityOverride = () async => current;
      DialNetworkProbe.onConnectivityChangedOverride = () => changes.stream;

      expect(await DialNetworkProbe.detect(), [DialNetworkKind.wifi]);

      // Simulate switching from Wi-Fi to cellular within the TTL window.
      current = const [ConnectivityResult.mobile];
      changes.add(const [ConnectivityResult.mobile]);
      await Future<void>.microtask(() {});

      expect(DialNetworkProbe.cachedOrUnknown, [DialNetworkKind.cellular]);
      expect(await DialNetworkProbe.detect(), [DialNetworkKind.cellular]);

      // An `other` event invalidates the stale cache rather than keeping `cellular`.
      changes.add(const [ConnectivityResult.other]);
      await Future<void>.microtask(() {});
      expect(DialNetworkProbe.cachedOrUnknown, [DialNetworkKind.unknown]);
    });
  });

  group('DialTraceExporter redaction', () {
    test('strips all secrets, credentials, Cloudflare tokens, hosts, and IPs', () {
      const sshPwd = 'SuperSecretSshPwd#42';
      const proxyPwd = 'ProxySecretPwd#88';
      const monitorPwd = 'MonitorSecretPwd#77';
      const cfClientId = 'cf-client-id-abc123.access';
      const cfClientSecret = 'cf-client-secret-xyz987654321';
      const cfAppToken = 'eyJhbGciOiJSUzI1NiIsInR5cCI6IkpXVCJ9.cf-secret-payload.sig';
      const cfAud = 'aud-deadbeef1234567890';
      const cfAuthDomain = 'team-secret.cloudflareaccess.com';
      const cfHost = 'ssh-prod.corp-internal.example';
      const tsAuthKey = 'tskey-auth-kSecretTailscale999';
      const pemBody = 'MIIEvgIBADANBgkqhkiG9w0BAQEFAASCBKgwggSkAgEAAoIBAQC';
      const pemKey =
          '-----BEGIN OPENSSH PRIVATE KEY-----\n'
          '$pemBody\n'
          '-----END OPENSSH PRIVATE KEY-----';

      final spi = _testSpi('srv-1');
      final sshNode = SshNode(
        id: 'node-ssh-1',
        ownerServerId: spi.id,
        name: 'my-prod-ssh',
        host: 'Bastion.Corp-Internal.Example',
        port: 2222,
        credentialId: 'cred-ssh-1',
      );
      final proxyNode = ProxyNode(
        id: 'node-proxy-1',
        name: 'corp-socks',
        host: 'socks.corp-internal.example',
        port: 1080,
        type: ProxyType.socks5,
        credentialId: 'cred-proxy-1',
      );
      final monitorNode = MonitorNode(
        id: 'node-mon-1',
        ownerServerId: spi.id,
        name: 'prod-monitor',
        url: Uri.parse('https://mon.corp-internal.example:3770'),
        credentialId: 'cred-mon-1',
      );
      final cfNode = CloudflareNode(
        id: 'node-cf-1',
        name: 'corp-cf-access',
        hostname: cfHost,
        credentialId: 'cred-cf-1',
      );

      final credentials = <route.Credential>[
        const route.SshCredential(
          id: 'cred-ssh-1',
          ownerServerId: 'srv-1',
          user: 'alice-admin',
          pwd: sshPwd,
        ),
        const route.ProxyCredential(
          id: 'cred-proxy-1',
          name: 'corp-proxy-cred',
          user: 'proxy-bob',
          pwd: proxyPwd,
        ),
        const route.MonitorCredential(
          id: 'cred-mon-1',
          ownerServerId: 'srv-1',
          pwd: monitorPwd,
        ),
        const route.CloudflareCredential(
          id: 'cred-cf-1',
          name: 'corp-cf-svc',
          clientId: cfClientId,
          clientSecret: cfClientSecret,
        ),
      ];
      final tsAccount = TailscaleAccount(
        id: 'ts-1',
        name: 'work-ts',
        hostname: 'phone-work',
        controlUrl: 'https://headscale.corp-internal.example',
        authKey: tsAuthKey,
      );
      final pk = PrivateKeyInfo(id: 'pk-1', name: 'prod-key', key: pemKey);
      const cfToken = CloudflareAccessTokenRecord(
        appHostname: cfHost,
        authDomain: cfAuthDomain,
        aud: cfAud,
        appToken: cfAppToken,
        savedAtMs: 1700000000000,
      );

      final identifiers = DialTraceExporter.collectIdentifiers(
        servers: [spi],
        nodes: [sshNode, proxyNode, monitorNode, cfNode],
        credentials: credentials,
        tailscaleAccounts: [tsAccount],
        privateKeys: [pk],
      );
      final secrets = DialTraceExporter.collectSecrets(
        credentials: credentials,
        privateKeys: [pk],
        tailscaleAccounts: [tsAccount],
        cloudflareTokens: const [cfToken],
        keyPassphrases: const ['KeyPassphrase!99'],
        sudoPasswords: const ['SudoSecret!77'],
      );

      final leakedError =
          'Dial failed on bastion.corp-internal.example (192.168.1.15 / fe80::1234:abcd%en0 / '
          '2001:db8::1: connection refused / [fe80::1]:22 / fe80::1:22) in std::io::Error / tokio::time::error '
          'for alice-admin / proxy-bob via $cfHost ($cfAuthDomain, aud=$cfAud) '
          'node=node-cf-1 dest=node-ssh-1 cred=cred-ssh-1 srv=srv-1 keyName=prod-key '
          'path=/Users/localalice/.ssh/id_ed25519 '
          'pwd="$sshPwd" access_token="rawAccessTok99" "clientSecret": "$proxyPwd" '
          'mon=$monitorPwd pass=KeyPassphrase!99 sudo=SudoSecret!77 '
          'CF-Access-Client-Id: $cfClientId CF-Access-Client-Secret: $cfClientSecret '
          'CF-Access-Jwt-Assertion: $cfAppToken '
          'Cookie: theme=dark; CF_Authorization=eyJhbGciOiJIUzI1NiJ9.cookiepayload123.sig\n'
          'Authorization: Bearer $cfAppToken authKey=$tsAuthKey '
          'bareJwt=eyJhbGciOiJSUzI1NiIsInR5cCI6IkpXVCJ9.barepayload987654.baresig '
          'url=https://rawuser:rawpass123@unlisted.example:8443/x ssh://onlyuser@host.local '
          "dns=Failed host lookup: 'unlisted-dns.lan' "
          'key=-----BEGIN OPENSSH PRIVATE KEY-----\n$pemBody';

      final trace = _sampleTrace(
        spi.id,
        at: DateTime.utc(2026, 12, 18, 1, 45, 12),
        attempts: [
          DialAttemptTrace(
            routeIndex: 0,
            destinationKind: NodeKind.ssh,
            durationMs: 312,
            succeeded: false,
            failureClass: DialFailureClass.unreachable,
            failingHopPosition: 0,
            failingStage: DialStage.transport,
            error: leakedError,
            hops: [
              DialHopTrace(
                position: 0,
                nodeId: cfNode.id,
                kind: NodeKind.cloudflare,
                outcome: DialHopOutcome.failed,
                transportMs: 312,
                failedStage: DialStage.transport,
                failureClass: DialFailureClass.unreachable,
                error: leakedError,
              ),
              DialHopTrace(
                position: 1,
                nodeId: sshNode.id,
                kind: NodeKind.ssh,
                outcome: DialHopOutcome.notReached,
              ),
            ],
          ),
        ],
      );

      final redactedSingle = DialTraceExporter.redactText(
        leakedError,
        identifiers: identifiers,
        secrets: secrets,
      );
      final exported = DialTraceExporter.format(
        [trace],
        identifiers: identifiers,
        secrets: secrets,
      );

      const forbidden = [
        sshPwd,
        proxyPwd,
        monitorPwd,
        'KeyPassphrase!99',
        'SudoSecret!77',
        'rawAccessTok99',
        'cookiepayload123',
        'barepayload987654',
        cfClientId,
        cfClientSecret,
        cfAppToken,
        cfAud,
        cfAuthDomain,
        cfHost,
        tsAuthKey,
        pemBody,
        'BEGIN OPENSSH PRIVATE KEY',
        'bastion.corp-internal.example',
        'Bastion.Corp-Internal.Example',
        'socks.corp-internal.example',
        'mon.corp-internal.example',
        'unlisted.example',
        'host.local',
        'unlisted-dns.lan',
        'alice-admin',
        'proxy-bob',
        'localalice',
        'onlyuser',
        'rawpass123',
        '192.168.1.15',
        'fe80::1234:abcd',
        '2001:db8::1',
        'fe80::1',
        'node-cf-1',
        'node-ssh-1',
        'cred-ssh-1',
        'srv-1',
        'prod-key',
      ];
      for (final secret in forbidden) {
        expect(redactedSingle, isNot(contains(secret)), reason: 'leaked $secret in redactText');
        expect(exported, isNot(contains(secret)), reason: 'leaked $secret in exported bundle');
      }

      // Timestamps and Rust/C++ qualified names must not be corrupted as IPv6.
      expect(redactedSingle, contains('std::io::Error'));
      expect(redactedSingle, contains('tokio::time::error'));
      expect(redactedSingle, contains('<ip>: connection refused'));
      expect(redactedSingle, contains('[<ip>]:22'));
      expect(redactedSingle, contains('https://<user>:<secret>@<host>:8443/x'));
      expect(redactedSingle, contains('ssh://<user>@<host>'));
      expect(redactedSingle, contains("Failed host lookup: '<host>'"));
      expect(exported, contains('2026-12-18T01:45:12.000Z'));
      expect(exported, contains('01:45:12'));
      expect(exported, contains('attempt 1 (cloudflare -> ssh): FAILED at hop 0 (transport) [unreachable] 312ms'));
      expect(exported, contains('hop 0: cloudflare failed [transport] (transport=312ms)'));
      expect(exported, contains('hop 1: ssh notReached'));
    });

    test('redacts tricky URL authorities, sandwiched placeholders, and bracketed host lookups', () {
      final identifiers = {
        'prod': '<server-1>',
        'lan': '<server-2>',
      };
      const raw =
          'a=https://prod.corp-secret.internal:8443/api '
          'b=https://:onlyPass99@hidden.corp:8443/x '
          'c=https://alice@corp.com:mailPass99@hidden2.corp:8443/x '
          'd=<https://wrapped.example:443/a> '
          "e=Failed host lookup: 'prod.secret-corp.lan' "
          "f=Failed host lookup: '[2001:db8::1]' "
          'g=https://[<server-1>.secret.<server-2>]:8443/z '
          'h=https://user:pass;sampleWord@hidden3.example/x '
          "i=https://user:a,b(c)'d@hidden4.example:8443/y "
          'j=(https://paren.example:8443) '
          "k=Failed host lookup: '<unlisted-dns.lan>' "
          'l=https://<unlisted-angle.lan>/p '
          'm=https://ambig.example;extra=1 '
          "n=['https://first.corp','https://u:sec99@second.corp'] "
          'o=https://third.corp,https://fourth.corp '
          "p=Failed host lookup: 'unclosed-host.example";

      final out = DialTraceExporter.redactText(raw, identifiers: identifiers);
      for (final leak in const [
        'corp-secret.internal',
        'onlyPass99',
        'hidden.corp',
        'alice',
        'corp.com',
        'mailPass99',
        'hidden2.corp',
        'wrapped.example',
        'secret-corp',
        '2001:db8::1',
        '.secret.',
        'sampleWord',
        'hidden3.example',
        'hidden4.example',
        'paren.example',
        'unlisted-dns.lan',
        'unlisted-angle.lan',
        'unlisted-angle',
        'ambig.example',
        'first.corp',
        'sec99',
        'second.corp',
        'third.corp',
        'fourth.corp',
        'unclosed-host.example',
      ]) {
        expect(out, isNot(contains(leak)), reason: 'leaked $leak in $out');
      }
      expect(out, contains('a=https://<host>:8443/api'));
      expect(out, contains('b=https://<user>:<secret>@<host>:8443/x'));
      expect(out, contains('c=https://<user>:<secret>@<host>:8443/x'));
      expect(out, contains('d=<https://<host>:443/a>'));
      expect(out, contains("e=Failed host lookup: '<host>'"));
      expect(out, contains("f=Failed host lookup: '[<ip>]'"));
      expect(out, contains('g=https://[<ip>]:8443/z'));
      expect(out, contains('h=https://<user>:<secret>@<host>/x'));
      expect(out, contains('i=https://<user>:<secret>@<host>:8443/y'));
      expect(out, contains('j=(https://<host>:8443)'));
      expect(out, contains("k=Failed host lookup: '<host>'"));
      expect(out, contains('l=https://<host>/p'));
      expect(out, contains('m=https://<host>;extra=1'));
      expect(
        out,
        contains("n=['https://<host>','https://<user>:<secret>@<host>']"),
      );
      expect(out, contains('o=https://<host>,https://<host>'));
      expect(out, contains("p=Failed host lookup: '<host>"));
    });

    test('protects short configured secrets by omitting matching free-form errors', () {
      final secrets = DialTraceExporter.collectSecrets(
        credentials: [
          route.MonitorCredential(id: 'mc-short', pwd: 'pw'),
        ],
      );
      expect(secrets, contains('pw'));

      final leaked = DialTraceExporter.redactText(
        'rejected value [pw]',
        secrets: secrets,
      );
      expect(leaked, isNot(contains('pw')));
      expect(leaked, contains('<error omitted: protected secret>'));

      final unrelated = DialTraceExporter.redactText(
        'Connection refused',
        secrets: secrets,
      );
      expect(unrelated, 'Connection refused');
    });

    test('fails closed when core store redaction fails', () {
      final trace = _sampleTrace(
        'srv-1',
        at: DateTime.utc(2026, 12, 18, 1, 45, 12),
        attempts: [
          const DialAttemptTrace(
            routeIndex: 0,
            destinationKind: NodeKind.ssh,
            durationMs: 12,
            succeeded: false,
            failureClass: DialFailureClass.unreachable,
            failingHopPosition: 0,
            failingStage: DialStage.transport,
            error: 'connect secret-host.internal failed',
            hops: [
              DialHopTrace(
                position: 0,
                nodeId: 'n1',
                kind: NodeKind.ssh,
                outcome: DialHopOutcome.failed,
                failedStage: DialStage.transport,
                failureClass: DialFailureClass.unreachable,
                error: 'connect secret-host.internal failed',
              ),
            ],
          ),
        ],
      );

      final out = DialTraceExporter.format([trace], scrubFailed: true);
      expect(out, isNot(contains('secret-host.internal')));
      expect(out, contains('<error omitted: redaction unavailable>'));
    });

    test('redacts quoted secrets with spaces, escapes, unclosed quotes, and sentence-ending IPv4', () {
      const sample =
          'auth failed: password="my secret \\"pass\\" value" '
          "secret='two word secret' "
          'reachable 192.168.1.15. version 1.2.3.4.5 '
          'token="unclosed secret with trailing words';

      final redacted = DialTraceExporter.redactText(sample);

      expect(redacted, isNot(contains('my secret')));
      expect(redacted, isNot(contains('value')));
      expect(redacted, isNot(contains('two word secret')));
      expect(redacted, isNot(contains('192.168.1.15')));
      expect(redacted, isNot(contains('unclosed secret')));
      expect(redacted, isNot(contains('trailing words')));
      expect(redacted, contains('password="<secret>"'));
      expect(redacted, contains("secret='<secret>'"));
      expect(redacted, contains('reachable <ip>.'));
      expect(redacted, contains('version 1.2.3.4.5'));
    });

    test('renders fallback error safely when no traces exist', () {
      final out = DialTraceExporter.format(
        const [],
        fallbackError: const SSHErr(
          type: SSHErrType.connect,
          message: 'SocketException: No route to host, address = 192.168.1.15, port = 22',
        ),
        appVersion: '1.0.2129',
        platform: 'android',
        osVersion: 'Android 16',
      );

      expect(out, contains('No dial attempts recorded in this session.'));
      expect(out, contains('address = <ip>, port = 22'));
      expect(out, isNot(contains('192.168.1.15')));
    });
  });

  group('RouteDialer trace instrumentation', () {
    test('records failed candidate and winning fallback candidate stages', () async {
      DialNetworkProbe.checkConnectivityOverride = () async => const [
        ConnectivityResult.wifi,
      ];
      final buffer = DialTraceBuffer();
      final spi = _testSpi('srv-trace');
      final n1 = SshNode(
        id: 'ssh-primary',
        ownerServerId: spi.id,
        host: '192.168.1.15',
        port: 22,
        credentialId: 'c1',
      );
      final n2 = SshNode(
        id: 'ssh-fallback',
        ownerServerId: spi.id,
        host: '100.64.0.10',
        port: 22,
        credentialId: 'c1',
      );
      final c1 = RouteCandidate(
        route: ServerRoute(nodeId: n1.id),
        chain: [n1],
        credentialsById: const {},
        tailscaleAccountsById: const {},
      );
      final c2 = RouteCandidate(
        route: ServerRoute(nodeId: n2.id),
        chain: [n2],
        credentialsById: const {},
        tailscaleAccountsById: const {},
      );
      final ctx = RouteDialContext(
        spi: spi,
        nodesById: {n1.id: n1, n2.id: n2},
        credentialsById: const {},
        tailscaleAccountsById: const {},
      );

      final dialer = RouteDialer(
        verifySsh: (
          candidate, {
          required context,
          required siblingNodeIds,
          required cancel,
          beforeFirstContactPrompt,
        }) async {
          if (candidate.destination.id == n1.id) {
            throw SocketException(
              'No route to host',
              osError: const OSError('No route to host', 113),
              address: InternetAddress('192.168.1.15'),
              port: 22,
            );
          }
          return VerifiedSshHandle(
            client: _FakeSshClient(),
            transport: _NoopTransport(),
            deferredIdentity: false,
          );
        },
        authenticateSsh: (candidate, verified, {required cancel}) async =>
            SshConnection(
              route: candidate.route,
              destination: candidate.destination as SshNode,
              client: verified.client,
            ),
      );

      final res = await dialer.dial(
        [c1, c2],
        context: ctx,
        mode: DialMode.sequential,
        traceBuffer: buffer,
      );
      expect(res.connection.destination.id, n2.id);

      final trace = buffer.latestForServer(spi.id);
      expect(trace, isNotNull);
      expect(trace!.succeeded, isTrue);
      expect(trace.networks, [DialNetworkKind.wifi]);
      expect(trace.attempts, hasLength(2));

      final a1 = trace.attempts[0];
      expect(a1.routeIndex, 0);
      expect(a1.succeeded, isFalse);
      expect(a1.failureClass, DialFailureClass.unreachable);
      expect(a1.failingHopPosition, 0);
      expect(a1.failingStage, DialStage.verify);
      expect(a1.hops.single.verifyMs, isNotNull);

      final a2 = trace.attempts[1];
      expect(a2.routeIndex, 1);
      expect(a2.succeeded, isTrue);
      expect(a2.hops.single.verifyMs, isNotNull);
      expect(a2.hops.single.authMs, isNotNull);
    });

    test('records failing upstream hop and marks downstream hop notReached', () async {
      DialNetworkProbe.checkConnectivityOverride = () async => const [
        ConnectivityResult.mobile,
      ];
      final buffer = DialTraceBuffer();
      final spi = _testSpi('srv-hop-fail');
      final proxy = ProxyNode(
        id: 'hop-proxy',
        name: 'corp-proxy',
        host: '10.0.0.2',
        port: 1080,
        type: ProxyType.socks5,
      );
      final dest = SshNode(
        id: 'dest-ssh',
        ownerServerId: spi.id,
        host: '10.0.0.9',
        port: 22,
        credentialId: 'c1',
        via: proxy.id,
      );
      final candidate = RouteCandidate(
        route: ServerRoute(nodeId: dest.id),
        chain: [dest, proxy],
        credentialsById: const {},
        tailscaleAccountsById: const {},
      );
      final ctx = RouteDialContext(
        spi: spi,
        nodesById: {proxy.id: proxy, dest.id: dest},
        credentialsById: const {},
        tailscaleAccountsById: const {},
      );

      final dialer = RouteDialer(
        verifySsh: (
          candidate, {
          required context,
          required siblingNodeIds,
          required cancel,
          beforeFirstContactPrompt,
        }) async {
          throw NodeDialFailure(
            nodeId: proxy.id,
            failureClass: DialFailureClass.proxyDenial,
            error: const ProxyDenialException('SOCKS5 auth refused'),
            stackTrace: StackTrace.current,
          );
        },
      );

      await expectLater(
        dialer.dial(
          [candidate],
          context: ctx,
          mode: DialMode.sequential,
          traceBuffer: buffer,
        ),
        throwsA(isA<RouteDialException>()),
      );

      final trace = buffer.latestForServer(spi.id);
      expect(trace, isNotNull);
      expect(trace!.succeeded, isFalse);
      expect(trace.networks, [DialNetworkKind.cellular]);
      expect(trace.attempts, hasLength(1));

      final attempt = trace.attempts.single;
      expect(attempt.failureClass, DialFailureClass.proxyDenial);
      expect(attempt.failingHopPosition, 0);
      expect(attempt.hops, hasLength(2));
      expect(attempt.hops[0].kind, NodeKind.proxy);
      expect(attempt.hops[0].outcome, DialHopOutcome.failed);
      expect(attempt.hops[1].kind, NodeKind.ssh);
      expect(attempt.hops[1].outcome, DialHopOutcome.notReached);
    });

    test('records race mode winner trace cleanly', () async {
      DialNetworkProbe.checkConnectivityOverride = () async => const [
        ConnectivityResult.wifi,
      ];
      final buffer = DialTraceBuffer();
      final spi = _testSpi('srv-race');
      final n1 = SshNode(
        id: 'r1',
        ownerServerId: spi.id,
        host: '10.0.0.1',
        port: 22,
        credentialId: 'c1',
      );
      final n2 = SshNode(
        id: 'r2',
        ownerServerId: spi.id,
        host: '10.0.0.2',
        port: 22,
        credentialId: 'c1',
      );
      final c1 = RouteCandidate(
        route: ServerRoute(nodeId: n1.id),
        chain: [n1],
        credentialsById: const {},
        tailscaleAccountsById: const {},
      );
      final c2 = RouteCandidate(
        route: ServerRoute(nodeId: n2.id),
        chain: [n2],
        credentialsById: const {},
        tailscaleAccountsById: const {},
      );
      final ctx = RouteDialContext(
        spi: spi,
        nodesById: {n1.id: n1, n2.id: n2},
        credentialsById: const {},
        tailscaleAccountsById: const {},
      );

      final dialer = RouteDialer(
        raceStagger: const Duration(milliseconds: 5),
        verifySsh: (
          candidate, {
          required context,
          required siblingNodeIds,
          required cancel,
          beforeFirstContactPrompt,
        }) async {
          if (candidate.destination.id == n1.id) {
            throw const SocketException('Connection refused');
          }
          return VerifiedSshHandle(
            client: _FakeSshClient(),
            transport: _NoopTransport(),
            deferredIdentity: false,
          );
        },
        authenticateSsh: (candidate, verified, {required cancel}) async =>
            SshConnection(
              route: candidate.route,
              destination: candidate.destination as SshNode,
              client: verified.client,
            ),
      );

      final res = await dialer.dial(
        [c1, c2],
        context: ctx,
        mode: DialMode.race,
        traceBuffer: buffer,
      );
      expect(res.connection.destination.id, n2.id);

      final trace = buffer.latestForServer(spi.id);
      expect(trace, isNotNull);
      expect(trace!.succeeded, isTrue);
      expect(trace.mode, DialMode.race);
      expect(trace.attempts.any((a) => a.succeeded && a.routeIndex == 1), isTrue);
      expect(trace.attempts.any((a) => !a.succeeded && a.routeIndex == 0), isTrue);
    });

    test('skips recording when pre-cancelled and marks upstream hops ok on downstream failure', () async {
      DialNetworkProbe.checkConnectivityOverride = () async => const [
        ConnectivityResult.wifi,
      ];
      final buffer = DialTraceBuffer();
      final spi = _testSpi('srv-cancel-and-hop');
      final proxy = ProxyNode(
        id: 'hop-p',
        name: 'proxy',
        host: '10.0.0.2',
        port: 1080,
        type: ProxyType.socks5,
      );
      final dest = SshNode(
        id: 'dest-s',
        ownerServerId: spi.id,
        host: '10.0.0.9',
        port: 22,
        credentialId: 'c1',
        via: proxy.id,
      );
      final candidate = RouteCandidate(
        route: ServerRoute(nodeId: dest.id),
        chain: [dest, proxy],
        credentialsById: const {},
        tailscaleAccountsById: const {},
      );
      final ctx = RouteDialContext(
        spi: spi,
        nodesById: {proxy.id: proxy, dest.id: dest},
        credentialsById: const {},
        tailscaleAccountsById: const {},
      );

      // Pre-cancelled dial should not pollute the trace buffer.
      final preCancelled = DialCancel()..cancel();
      await expectLater(
        const RouteDialer().dial(
          [candidate],
          context: ctx,
          cancel: preCancelled,
          traceBuffer: buffer,
        ),
        throwsA(isA<DialCancelledException>()),
      );
      expect(buffer.forServer(spi.id), isEmpty);

      // Downstream failure implies upstream hop succeeded.
      final dialer = RouteDialer(
        verifySsh: (
          candidate, {
          required context,
          required siblingNodeIds,
          required cancel,
          beforeFirstContactPrompt,
        }) async {
          throw NodeDialFailure(
            nodeId: dest.id,
            failureClass: DialFailureClass.unreachable,
            error: const SocketException('Connection refused'),
            stackTrace: StackTrace.current,
          );
        },
      );
      await expectLater(
        dialer.dial([candidate], context: ctx, traceBuffer: buffer),
        throwsA(isA<RouteDialException>()),
      );
      final trace = buffer.latestForServer(spi.id)!;
      expect(trace.attempts.single.hops[0].outcome, DialHopOutcome.ok);
      expect(trace.attempts.single.hops[1].outcome, DialHopOutcome.failed);
    });

    test('redacts dial-time server name at capture, survives unprintable errors, and keeps pending hops unreached', () async {
      DialNetworkProbe.checkConnectivityOverride = () async => const [
        ConnectivityResult.wifi,
      ];
      final buffer = DialTraceBuffer();
      final spi = Spi(id: 'srv-rename', name: 'accounts-west');

      // 1. Empty candidates: server name redacted at capture time even if renamed later.
      final emptyCtx = RouteDialContext(
        spi: spi,
        nodesById: const {},
        credentialsById: const {},
        tailscaleAccountsById: const {},
      );
      await expectLater(
        const RouteDialer().dial(
          const [],
          context: emptyCtx,
          traceBuffer: buffer,
        ),
        throwsA(isA<RouteDialException>()),
      );
      final emptyTrace = buffer.latestForServer(spi.id)!;
      expect(emptyTrace.attempts.single.error, isNot(contains('accounts-west')));
      final emptyExport = DialTraceExporter.format([emptyTrace]);
      expect(
        emptyExport,
        contains('attempt 1 (unknown): FAILED (config) [configuration]'),
      );

      // 2. Pending route with missing credential marks no hop as ok.
      final proxy = ProxyNode(
        id: 'p1',
        name: 'proxy',
        host: '10.0.0.2',
        port: 1080,
        type: ProxyType.socks5,
      );
      final dest = SshNode(
        id: 's1',
        ownerServerId: spi.id,
        host: '10.0.0.9',
        port: 22,
        credentialId: 'missing-cred',
        via: proxy.id,
      );
      final pending = RouteCandidate(
        route: ServerRoute(nodeId: dest.id),
        chain: [dest, proxy],
        credentialsById: const {},
        tailscaleAccountsById: const {},
        pendingRefNodeId: 'missing-cred',
      );
      await expectLater(
        const RouteDialer().dial(
          [pending],
          context: RouteDialContext(
            spi: spi,
            nodesById: {proxy.id: proxy, dest.id: dest},
            credentialsById: const {},
            tailscaleAccountsById: const {},
          ),
          traceBuffer: buffer,
        ),
        throwsA(isA<RouteDialException>()),
      );
      final pendingTrace = buffer.latestForServer(spi.id)!;
      expect(pendingTrace.attempts.single.failingHopPosition, isNull);
      expect(
        pendingTrace.attempts.single.hops.every(
          (h) => h.outcome == DialHopOutcome.notReached,
        ),
        isTrue,
      );

      // 3. Unprintable inner error does not disrupt failover to candidate 2.
      final n1 = SshNode(
        id: 'bad-err-1',
        ownerServerId: spi.id,
        host: '10.0.0.1',
        port: 22,
        credentialId: 'c1',
      );
      final n2 = SshNode(
        id: 'ok-2',
        ownerServerId: spi.id,
        host: '10.0.0.2',
        port: 22,
        credentialId: 'c1',
      );
      final dialer = RouteDialer(
        verifySsh: (
          candidate, {
          required context,
          required siblingNodeIds,
          required cancel,
          beforeFirstContactPrompt,
        }) async {
          if (candidate.destination.id == n1.id) {
            throw NodeDialFailure(
              nodeId: n1.id,
              failureClass: DialFailureClass.unreachable,
              error: _ThrowingError(),
              stackTrace: StackTrace.current,
            );
          }
          return VerifiedSshHandle(
            client: _FakeSshClient(),
            transport: _NoopTransport(),
            deferredIdentity: false,
          );
        },
        authenticateSsh: (candidate, verified, {required cancel}) async =>
            SshConnection(
              route: candidate.route,
              destination: candidate.destination as SshNode,
              client: verified.client,
            ),
      );
      final res = await dialer.dial(
        [
          RouteCandidate(
            route: ServerRoute(nodeId: n1.id),
            chain: [n1],
            credentialsById: const {},
            tailscaleAccountsById: const {},
          ),
          RouteCandidate(
            route: ServerRoute(nodeId: n2.id),
            chain: [n2],
            credentialsById: const {},
            tailscaleAccountsById: const {},
          ),
        ],
        context: RouteDialContext(
          spi: spi,
          nodesById: {n1.id: n1, n2.id: n2},
          credentialsById: const {},
          tailscaleAccountsById: const {},
        ),
        traceBuffer: buffer,
      );
      expect(res.connection.destination.id, n2.id);
      final failoverTrace = buffer.latestForServer(spi.id)!;
      expect(failoverTrace.succeeded, isTrue);
      expect(failoverTrace.attempts[0].error, contains('<unprintable _ThrowingError>'));
    });

    test('attributes local TailscaleErrType.unavailable to the Tailscale hop', () async {
      final spi = _testSpi('srv-ts-unavail');
      final acc = TailscaleAccount(id: 'ts-acc-1', name: 'work');
      final tsHop = TailscaleNode(
        id: 'hop-ts',
        name: 'ts',
        accountId: acc.id,
      );
      final dest = SshNode(
        id: 'dest-ts',
        ownerServerId: spi.id,
        host: '100.64.0.5',
        port: 22,
        credentialId: 'c1',
        via: tsHop.id,
      );
      final candidate = RouteCandidate(
        route: ServerRoute(nodeId: dest.id),
        chain: [dest, tsHop],
        credentialsById: const {},
        tailscaleAccountsById: {acc.id: acc},
      );
      final ctx = RouteDialContext(
        spi: spi,
        nodesById: {tsHop.id: tsHop, dest.id: dest},
        credentialsById: const {},
        tailscaleAccountsById: {acc.id: acc},
      );
      final tracker = CandidateTraceTracker(routeIndex: 0, candidate: candidate);
      SshDialHooks.current = _ThrowingSshDialHooks(
        const TailscaleErr(
          type: TailscaleErrType.unavailable,
          message: 'libtailscale unavailable',
        ),
      );
      addTearDown(() => SshDialHooks.current = null);

      NodeDialFailure? caught;
      try {
        await openTransportChainForNode(
          dest,
          context: ctx,
          cancel: DialCancel(),
          onHopTrace: tracker.recordStage,
        );
      } on NodeDialFailure catch (e) {
        caught = e;
      }

      expect(caught, isNotNull);
      expect(caught!.nodeId, tsHop.id);
      final attempt = tracker.finishFailure(
        failingNodeId: caught.nodeId,
        failureClass: caught.failureClass,
        error: caught.error,
      );
      expect(attempt.failingHopPosition, 0);
      expect(attempt.hops[0].kind, NodeKind.tailscale);
      expect(attempt.hops[0].outcome, DialHopOutcome.failed);
      expect(attempt.hops[1].kind, NodeKind.ssh);
      expect(attempt.hops[1].outcome, DialHopOutcome.notReached);
    });

    test('never splits a secret across error length bounds and omits oversized errors', () {
      const secret = 'SuperSecretCrossingBoundary#987654321';
      final spi = _testSpi('srv-boundary');
      final cred = route.SshCredential(id: 'c1', user: 'alice', pwd: secret);
      final dest = SshNode(
        id: 's1',
        ownerServerId: spi.id,
        host: '10.0.0.9',
        port: 22,
        credentialId: cred.id,
      );
      final candidate = RouteCandidate(
        route: ServerRoute(nodeId: dest.id),
        chain: [dest],
        credentialsById: {cred.id: cred},
        tailscaleAccountsById: const {},
      );

      // Secret crosses the 4096-character mark with whitespace padding before it.
      final crossingMsg = '${' ' * 4088}$secret tail';
      final tracker = CandidateTraceTracker(routeIndex: 0, candidate: candidate);
      final attempt = tracker.finishFailure(
        failingNodeId: dest.id,
        failureClass: DialFailureClass.authentication,
        error: Exception(crossingMsg),
        stage: DialStage.auth,
      );
      final trace = DialTraceExporter.redactTraceForContext(
        _sampleTrace(
          spi.id,
          at: DateTime.utc(2026, 12, 18, 1, 0, 0),
          attempts: [attempt],
        ),
        spi: spi,
        nodes: [dest],
        credentials: [cred],
      );
      expect(trace.attempts.single.error, isNot(contains('SuperSecret')));
      expect(trace.attempts.single.error, isNot(contains(secret)));
      expect(trace.attempts.single.error, contains('<secret>'));

      // Oversized (>64 KiB) error is replaced with a fixed marker without slicing.
      final hugeMsg = '${'a' * 70000}$secret';
      final hugeAttempt = CandidateTraceTracker(
        routeIndex: 0,
        candidate: candidate,
      ).finishFailure(
        failingNodeId: dest.id,
        failureClass: DialFailureClass.unreachable,
        error: Exception(hugeMsg),
      );
      expect(hugeAttempt.error, contains('<error omitted: oversized'));
      expect(hugeAttempt.error, isNot(contains(secret)));
    });

    test('records launched race losers as cancelled and keeps unlaunched routes absent', () async {
      DialNetworkProbe.checkConnectivityOverride = () async => const [
        ConnectivityResult.wifi,
      ];
      final buffer = DialTraceBuffer();
      final spi = _testSpi('srv-race-losers');
      final n1 = SshNode(
        id: 'slow-loser',
        ownerServerId: spi.id,
        host: '10.0.0.1',
        port: 22,
        credentialId: 'c1',
      );
      final n2 = SshNode(
        id: 'fast-winner',
        ownerServerId: spi.id,
        host: '10.0.0.2',
        port: 22,
        credentialId: 'c1',
      );
      final n3 = SshNode(
        id: 'never-launched',
        ownerServerId: spi.id,
        host: '10.0.0.3',
        port: 22,
        credentialId: 'c1',
      );
      RouteCandidate cand(SshNode n) => RouteCandidate(
        route: ServerRoute(nodeId: n.id),
        chain: [n],
        credentialsById: const {},
        tailscaleAccountsById: const {},
      );
      final ctx = RouteDialContext(
        spi: spi,
        nodesById: {n1.id: n1, n2.id: n2, n3.id: n3},
        credentialsById: const {},
        tailscaleAccountsById: const {},
      );

      final slowBlocker = Completer<void>();
      final dialer = RouteDialer(
        raceStagger: const Duration(milliseconds: 20),
        verifySsh: (
          candidate, {
          required context,
          required siblingNodeIds,
          required cancel,
          beforeFirstContactPrompt,
        }) async {
          if (candidate.destination.id == n1.id) {
            await Future.any([slowBlocker.future, cancel.onCancel]);
            cancel.throwIfCancelled();
          }
          if (candidate.destination.id == n2.id) {
            return VerifiedSshHandle(
              client: _FakeSshClient(),
              transport: _NoopTransport(),
              deferredIdentity: false,
            );
          }
          fail('candidate 3 should never have launched');
        },
        authenticateSsh: (candidate, verified, {required cancel}) async =>
            SshConnection(
              route: candidate.route,
              destination: candidate.destination as SshNode,
              client: verified.client,
            ),
      );

      final res = await dialer.dial(
        [cand(n1), cand(n2), cand(n3)],
        context: ctx,
        mode: DialMode.race,
        traceBuffer: buffer,
      );
      expect(res.connection.destination.id, n2.id);

      final trace = buffer.latestForServer(spi.id)!;
      expect(trace.succeeded, isTrue);
      expect(trace.attempts, hasLength(2));
      final loser = trace.attempts.firstWhere((a) => a.routeIndex == 0);
      final winner = trace.attempts.firstWhere((a) => a.routeIndex == 1);
      expect(loser.cancelled, isTrue);
      expect(loser.succeeded, isFalse);
      expect(winner.succeeded, isTrue);
      expect(winner.cancelled, isFalse);
      expect(trace.attempts.any((a) => a.routeIndex == 2), isFalse);

      final exported = DialTraceExporter.format([trace]);
      expect(exported, contains('attempt 1 (ssh): CANCELLED'));
      expect(exported, contains('attempt 2 (ssh): OK'));
    });

    test('preserves first verification pass when race winner needs key unlock', () async {
      DialNetworkProbe.checkConnectivityOverride = () async => const [
        ConnectivityResult.wifi,
      ];
      final buffer = DialTraceBuffer();
      final spi = _testSpi('srv-race-unlock');
      final n1 = SshNode(
        id: 'unlock-winner',
        ownerServerId: spi.id,
        host: '10.0.0.1',
        port: 22,
        credentialId: 'c1',
      );
      final n2 = SshNode(
        id: 'slow-other',
        ownerServerId: spi.id,
        host: '10.0.0.2',
        port: 22,
        credentialId: 'c1',
      );
      RouteCandidate cand(SshNode n) => RouteCandidate(
        route: ServerRoute(nodeId: n.id),
        chain: [n],
        credentialsById: const {},
        tailscaleAccountsById: const {},
      );
      final ctx = RouteDialContext(
        spi: spi,
        nodesById: {n1.id: n1, n2.id: n2},
        credentialsById: const {},
        tailscaleAccountsById: const {},
      );

      var n1VerifyCalls = 0;
      final dialer = RouteDialer(
        raceStagger: const Duration(milliseconds: 50),
        verifySsh: (
          candidate, {
          required context,
          required siblingNodeIds,
          required cancel,
          beforeFirstContactPrompt,
        }) async {
          if (candidate.destination.id == n2.id) {
            await cancel.onCancel;
            cancel.throwIfCancelled();
          }
          n1VerifyCalls++;
          if (n1VerifyCalls == 1) {
            return VerifiedSshHandle(
              client: _FakeSshClient(),
              transport: _NoopTransport(),
              deferredIdentity: false,
              needsUnlock: true,
            );
          }
          throw NodeDialFailure(
            nodeId: n1.id,
            failureClass: DialFailureClass.authentication,
            error: SSHAuthFailError('auth failed after unlock'),
            stackTrace: StackTrace.current,
            credentialId: 'c1',
            stage: DialStage.auth,
          );
        },
      );

      await expectLater(
        dialer.dial(
          [cand(n1), cand(n2)],
          context: ctx,
          mode: DialMode.race,
          traceBuffer: buffer,
        ),
        throwsA(isA<RouteDialException>()),
      );

      final trace = buffer.latestForServer(spi.id)!;
      final n1Attempts = trace.attempts.where((a) => a.routeIndex == 0).toList();
      expect(n1Attempts, hasLength(2));
      // First pass preserved as a verification-only record (not OK).
      expect(n1Attempts[0].succeeded, isFalse);
      expect(n1Attempts[0].verifiedOnly, isTrue);
      expect(n1Attempts[0].hops.single.verifyMs, isNotNull);
      expect(n1Attempts[0].hops.single.authMs, isNull);
      // Retry recorded separately with consistent auth stage on attempt and hop.
      expect(n1Attempts[1].succeeded, isFalse);
      expect(n1Attempts[1].failureClass, DialFailureClass.authentication);
      expect(n1Attempts[1].failingStage, DialStage.auth);
      expect(n1Attempts[1].hops.single.failedStage, DialStage.auth);

      final exported = DialTraceExporter.format([trace]);
      expect(exported, contains('attempt 1 (ssh): VERIFIED'));
      expect(exported, isNot(contains('attempt 1 (ssh): OK')));
    });

    test('marks interrupted destination hop as cancelled while keeping completed upstream hops ok', () {
      final spi = _testSpi('srv-interrupted-hop');
      final proxy = ProxyNode(
        id: 'hop-p',
        name: 'proxy',
        host: '10.0.0.2',
        port: 1080,
        type: ProxyType.socks5,
      );
      final dest = SshNode(
        id: 'dest-s',
        ownerServerId: spi.id,
        host: '10.0.0.9',
        port: 22,
        credentialId: 'c1',
        via: proxy.id,
      );
      final candidate = RouteCandidate(
        route: ServerRoute(nodeId: dest.id),
        chain: [dest, proxy],
        credentialsById: const {},
        tailscaleAccountsById: const {},
      );
      final tracker = CandidateTraceTracker(routeIndex: 0, candidate: candidate)
        ..recordStage(
          nodeId: proxy.id,
          kind: proxy.kind,
          stage: DialStage.transport,
          durationMs: 7,
          succeeded: true,
        )
        ..recordStage(
          nodeId: dest.id,
          kind: dest.kind,
          stage: DialStage.transport,
          durationMs: 12,
          succeeded: true,
        );
      final attempt = tracker.finishCancelled();
      expect(attempt.cancelled, isTrue);
      expect(attempt.hops[0].outcome, DialHopOutcome.ok);
      expect(attempt.hops[0].transportMs, 7);
      expect(attempt.hops[1].outcome, DialHopOutcome.cancelled);
      expect(attempt.hops[1].transportMs, 12);
    });

    test('discards stale network probe reply when a newer connectivity event arrives before trace emission', () async {
      final changes = StreamController<List<ConnectivityResult>>.broadcast();
      addTearDown(changes.close);
      final staleProbe = Completer<List<ConnectivityResult>>();
      DialNetworkProbe.checkConnectivityOverride = () => staleProbe.future;
      DialNetworkProbe.onConnectivityChangedOverride = () => changes.stream;

      final buffer = DialTraceBuffer();
      final spi = _testSpi('srv-stale-probe');
      final dest = SshNode(
        id: 's1',
        ownerServerId: spi.id,
        host: '10.0.0.1',
        port: 22,
        credentialId: 'c1',
      );
      final candidate = RouteCandidate(
        route: ServerRoute(nodeId: dest.id),
        chain: [dest],
        credentialsById: const {},
        tailscaleAccountsById: const {},
      );
      final ctx = RouteDialContext(
        spi: spi,
        nodesById: {dest.id: dest},
        credentialsById: const {},
        tailscaleAccountsById: const {},
      );

      final dialer = RouteDialer(
        verifySsh: (
          candidate, {
          required context,
          required siblingNodeIds,
          required cancel,
          beforeFirstContactPrompt,
        }) async {
          // Newer connectivity change arrives while initial probe is still pending.
          changes.add(const [ConnectivityResult.mobile]);
          await Future<void>.microtask(() {});
          // Stale Wi-Fi probe reply completes after the cellular switch.
          staleProbe.complete(const [ConnectivityResult.wifi]);
          await Future<void>.microtask(() {});
          throw const SocketException('Connection refused');
        },
      );

      await expectLater(
        dialer.dial([candidate], context: ctx, traceBuffer: buffer),
        throwsA(isA<RouteDialException>()),
      );

      final trace = buffer.latestForServer(spi.id)!;
      expect(trace.networks, [DialNetworkKind.cellular]);
    });

    test('records cold Monitor bastion auth failure under auth stage instead of transport', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      server.listen((req) async {
        await req.drain<void>();
        if (req.uri.path == '/api/v1/health') {
          req.response
            ..statusCode = 200
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({'protocol': monitorProtocol(), 'min_client_protocol': 1}));
        } else {
          req.response
            ..statusCode = 401
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({'error': 'unauthorized'}));
        }
        await req.response.close();
      });

      final spi = _testSpi('srv-cold-mon-hop');
      final cred = route.MonitorCredential(id: 'mc1', pwd: 'wrong-password');
      final monHop = MonitorNode(
        id: 'hop-mon',
        name: 'bastion-mon',
        url: Uri.parse('http://127.0.0.1:${server.port}'),
        credentialId: cred.id,
      );
      final dest = SshNode(
        id: 'dest-ssh',
        ownerServerId: spi.id,
        host: '10.0.0.9',
        port: 22,
        credentialId: 'c1',
        via: monHop.id,
      );
      final candidate = RouteCandidate(
        route: ServerRoute(nodeId: dest.id),
        chain: [dest, monHop],
        credentialsById: {cred.id: cred},
        tailscaleAccountsById: const {},
      );
      final ctx = RouteDialContext(
        spi: spi,
        nodesById: {monHop.id: monHop, dest.id: dest},
        credentialsById: {cred.id: cred},
        tailscaleAccountsById: const {},
      );
      final tracker = CandidateTraceTracker(routeIndex: 0, candidate: candidate);

      NodeDialFailure? caught;
      try {
        await openTransportChainForNode(
          dest,
          context: ctx,
          cancel: DialCancel(),
          onHopTrace: tracker.recordStage,
        );
      } on NodeDialFailure catch (e) {
        caught = e;
      }

      expect(caught, isNotNull);
      expect(caught!.nodeId, monHop.id);
      expect(caught.stage, DialStage.auth);

      final attempt = tracker.finishFailure(
        failingNodeId: caught.nodeId,
        failureClass: caught.failureClass,
        error: caught.error,
        stage: caught.stage,
      );
      expect(attempt.failingHopPosition, 0);
      expect(attempt.failingStage, DialStage.auth);
      expect(attempt.hops[0].failedStage, DialStage.auth);
      expect(attempt.hops[1].outcome, DialHopOutcome.notReached);
    });

    test('records direct Monitor bastion HTTP 500 on /login under auth stage rather than transport', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      server.listen((req) async {
        await req.drain<void>();
        if (req.uri.path == '/api/v1/health') {
          req.response
            ..statusCode = 200
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({'protocol': monitorProtocol(), 'min_client_protocol': 1}));
        } else {
          req.response
            ..statusCode = 500
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({'error': 'internal error'}));
        }
        await req.response.close();
      });

      final spi = _testSpi('srv-cold-mon-500');
      final cred = route.MonitorCredential(id: 'mc-500', pwd: 'pw');
      final monHop = MonitorNode(
        id: 'hop-mon-500',
        name: 'bastion-mon-500',
        url: Uri.parse('http://127.0.0.1:${server.port}'),
        credentialId: cred.id,
      );
      final dest = SshNode(
        id: 'dest-ssh-500',
        ownerServerId: spi.id,
        host: '10.0.0.9',
        port: 22,
        credentialId: 'c1',
        via: monHop.id,
      );
      final ctx = RouteDialContext(
        spi: spi,
        nodesById: {monHop.id: monHop, dest.id: dest},
        credentialsById: {cred.id: cred},
        tailscaleAccountsById: const {},
      );
      final candidate = RouteCandidate(
        route: ServerRoute(nodeId: dest.id),
        chain: [dest, monHop],
        credentialsById: {cred.id: cred},
        tailscaleAccountsById: const {},
      );
      final tracker = CandidateTraceTracker(routeIndex: 0, candidate: candidate);

      NodeDialFailure? caught;
      try {
        await openTransportChainForNode(
          dest,
          context: ctx,
          cancel: DialCancel(),
          onHopTrace: tracker.recordStage,
        );
      } on NodeDialFailure catch (e) {
        caught = e;
      }

      expect(caught, isNotNull);
      expect(caught!.nodeId, monHop.id);
      expect(caught.stage, DialStage.auth);
      final attempt = tracker.finishFailure(
        failingNodeId: caught.nodeId,
        failureClass: caught.failureClass,
        error: caught.error,
        stage: caught.stage,
      );
      expect(attempt.failingStage, DialStage.auth);
    });

    test('keeps Monitor hop trace attached through /login so upstream proxy failure records under transport', () async {
      DialNetworkProbe.checkConnectivityOverride = () async => const [
        ConnectivityResult.wifi,
      ];
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      server.listen((req) async {
        await req.drain<void>();
        // Force the client to open a fresh transport for `/api/v1/login`.
        req.response.headers.set(HttpHeaders.connectionHeader, 'close');
        req.response
          ..statusCode = 200
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({'protocol': monitorProtocol(), 'min_client_protocol': 1}));
        await req.response.close();
      });

      final buffer = DialTraceBuffer();
      final spi = _testSpi('srv-mon-login-proxy-fail');
      final proxy = ProxyNode(
        id: 'hop-proxy',
        name: 'corp-proxy',
        host: '10.0.0.2',
        port: 1080,
        type: ProxyType.socks5,
      );
      final cred = route.MonitorCredential(id: 'mc2', pwd: 'good-password');
      final monDest = MonitorNode(
        id: 'dest-mon',
        ownerServerId: spi.id,
        url: Uri.parse('http://127.0.0.1:${server.port}'),
        credentialId: cred.id,
        via: proxy.id,
      );
      final candidate = RouteCandidate(
        route: ServerRoute(nodeId: monDest.id),
        chain: [monDest, proxy],
        credentialsById: {cred.id: cred},
        tailscaleAccountsById: const {},
      );

      final proxyDialer = _SequencedProxyDialer([
        (next) async {
          final sock = await Socket.connect(next.host, next.port);
          return SocketRouteTransport(sock);
        },
        (_) async => throw const ProxyDenialException('407 Proxy Auth Required'),
      ]);
      final ctx = RouteDialContext(
        spi: spi,
        nodesById: {proxy.id: proxy, monDest.id: monDest},
        credentialsById: {cred.id: cred},
        tailscaleAccountsById: const {},
        dialers: NodeDialerRegistry(proxy: proxyDialer),
      );

      await expectLater(
        const RouteDialer().dial(
          [candidate],
          context: ctx,
          traceBuffer: buffer,
        ),
        throwsA(isA<RouteDialException>()),
      );

      final trace = buffer.latestForServer(spi.id)!;
      final attempt = trace.attempts.single;
      expect(attempt.failureClass, DialFailureClass.proxyDenial);
      expect(attempt.failingHopPosition, 0);
      expect(attempt.failingStage, DialStage.transport);
      expect(attempt.hops[0].kind, NodeKind.proxy);
      expect(attempt.hops[0].outcome, DialHopOutcome.failed);
      expect(attempt.hops[0].failedStage, DialStage.transport);
      expect(attempt.hops[1].kind, NodeKind.monitor);
      expect(attempt.hops[1].outcome, DialHopOutcome.notReached);
    });

    test('exports redacted fallbackMessage when buffer is empty', () {
      final buffer = DialTraceBuffer();
      addTearDown(buffer.dispose);

      final exported = DialTraceExporter.exportForServer(
        'srv-empty',
        buffer: buffer,
        fallbackMessage: 'connect to 10.9.8.7 failed',
        fallbackError: const SSHErr(
          type: SSHErrType.unknown,
          message: 'secondary fallback',
        ),
      );

      expect(exported, contains('No dial attempts recorded in this session.'));
      expect(exported, contains('Error: connect to <ip> failed'));
      expect(exported, isNot(contains('10.9.8.7')));
      expect(exported, isNot(contains('secondary fallback')));
    });

    test('preserves startOffsetMs through CandidateTraceTracker and mapErrors', () {
      final monDest = MonitorNode(
        id: 'mon-1',
        ownerServerId: 's1',
        url: Uri.parse('http://127.0.0.1:1'),
        credentialId: 'c1',
      );
      final candidate = RouteCandidate(
        route: ServerRoute(nodeId: monDest.id),
        chain: [monDest],
        credentialsById: const {},
        tailscaleAccountsById: const {},
      );
      final attempt = CandidateTraceTracker(
        routeIndex: 1,
        candidate: candidate,
        startOffsetMs: 250,
      ).finishFailure(
        failingNodeId: monDest.id,
        failureClass: DialFailureClass.unreachable,
        error: 'timeout',
      );
      expect(attempt.startOffsetMs, 250);
      expect(attempt.mapErrors((s) => s).startOffsetMs, 250);
    });
  });
}
