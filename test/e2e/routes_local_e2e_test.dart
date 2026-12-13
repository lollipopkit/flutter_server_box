/// Tier 1 self-contained headless E2E test suite for #2107 routes (#2146).
///
/// Spins up real ephemeral local `sshd` daemons, real local `server_box_monitor`
/// processes (HTTP, self-signed HTTPS, reverse proxy), in-process SOCKS5 / HTTP
/// CONNECT / fault-injecting TCP proxies, a half-close verification TCP server,
/// a local OpenSSH ControlMaster, and a portable Python3 ProxyCommand relay —
/// with zero external host or physical device dependencies.
///
/// Coverage matrix:
///   1. Topologies & multi-hop chains (direct SSH/Monitor/Local, SSH->SSH,
///      SSH->SSH->SSH, Proxy->SSH, Proxy->SSH->SSH, Proxy->Monitor,
///      SSH->Monitor, Monitor->SSH, Monitor->Monitor, Command->SSH, shared hop
///      pooling & live credential/address edit).
///   2. Dial strategies (`sequential` & `race` / Happy Eyeballs): same-protocol
///      runs, server-verified zero auth on losing SSH & Monitor destinations,
///      first-contact gating & sequential route-order prompts, sibling host-key
///      acceptance, non-raceable hop deferral (`CommandNode`, interactive
///      bastions), late-completing loser cancellation without harming shared
///      hops, and `alterUser` preservation.
///   3. Failure classes & fail-closed behavior: unreachable failover,
///      `SSHHostkeyMismatch` (target & bastion) and `certChanged` exclusion
///      with zero credentials sent + interactive recovery, first-contact user
///      decline, auth failure credential exclusion, proxy denial node
///      exclusion, and pending-reference fail-closed.
///   4. Transport & protocol specifics: Monitor `/api/v1/stream/ws` true
///      half-close (server replies only after client EOF) + legacy fallback,
///      `CommandNode` token expansion (`%h`, `%p`, `%r`, `%n`, `%j`, `%%`),
///      ControlMaster direct reuse vs `via` bypass, Mosh direct-only
///      eligibility, and `RouteDialService.onNetworkChanged()` stickiness drop.
///   5. End-to-end feature callers over routes: status polling, `ensureExec`,
///      interactive terminal, SFTP & SCP, worker-isolate `RouteGraph` snapshot
///      dial without `Stores`, `ServerTcpDialer` port forwarding, and
///      `probeHostKey` (fault-injecting dual-transport failover is covered in
///      `dual_transport_failover_e2e_test.dart`).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/monitor/http.dart';
import 'package:server_box/core/route/connection.dart';
import 'package:server_box/core/route/dial_cancel.dart';
import 'package:server_box/core/route/failures.dart';
import 'package:server_box/core/route/hop_pool.dart';
import 'package:server_box/core/route/node_dialers.dart';
import 'package:server_box/core/route/route_dial_service.dart';
import 'package:server_box/core/route/route_dialer.dart';
import 'package:server_box/core/route/route_planner.dart';
import 'package:server_box/core/route/route_transport.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/ssh/host_key_probe.dart';
import 'package:server_box/core/ssh/host_keys.dart';
import 'package:server_box/core/ssh/mosh.dart';
import 'package:server_box/core/ssh/noninteractive.dart';
import 'package:server_box/core/utils/server_tcp.dart';
import 'package:server_box/core/utils/transport_failover.dart';
import 'package:server_box/data/file/backend/ssh.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/route_graph.dart';
import 'package:server_box/data/model/server/host_cert_authority.dart';
import 'package:server_box/data/model/server/monitor/monitor_access.dart';
import 'package:server_box/data/model/server/private_key_info.dart';
import 'package:server_box/data/model/server/server.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/terminal/shell_backend.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/store/pending_ref.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/data/terminal/terminal_session.dart';
import 'package:server_box/data/terminal/terminal_source.dart';
import 'package:server_box/src/rust/frb_generated.dart';

import '../helpers/route_e2e_harness.dart';
import '../helpers/route_fixture.dart';
import '../helpers/rust_lib_helper.dart';
import '../helpers/test_db.dart';

/// Spy transport recording whether production cancellation called [destroy].
final class _SpyRouteTransport implements RouteTransport {
  _SpyRouteTransport(this._inner, {required this.onDestroyed});

  final RouteTransport _inner;
  final void Function() onDestroyed;

  @override
  Stream<Uint8List> get stream => _inner.stream;

  @override
  StreamSink<List<int>> get sink => _inner.sink;

  @override
  Future<void> get done => _inner.done;

  @override
  bool get halfClose => _inner.halfClose;

  @override
  Future<void> closeWrite() => _inner.closeWrite();

  @override
  Future<void> flush() => _inner.flush();

  @override
  void destroy() {
    onDestroyed();
    _inner.destroy();
  }

  @override
  String? get remoteIp => _inner.remoteIp;
}

/// Slow-completing dialer wrapper used to verify that production cancellation
/// in `RouteDialer` / `openTransportChainForNode` destroys a transport that
/// resolves after the race has already been won.
final class _LateNodeDialer implements NodeDialer {
  _LateNodeDialer(this.inner, this.gate, {required this.onLateDestroyed});

  final NodeDialer inner;
  final Completer<void> gate;
  final void Function() onLateDestroyed;

  @override
  Future<RouteTransport> open(
    Node node, {
    required DialTarget next,
    required RouteDialContext context,
    RouteTransport? via,
    required DialCancel cancel,
  }) async {
    final real = await inner.open(
      node,
      next: next,
      context: context,
      via: via,
      cancel: DialCancel(),
    );
    await gate.future;
    // Always return the wrapped transport even if cancelled so production code
    // (not this test double) must call destroy() on the late arrival.
    return _SpyRouteTransport(real, onDestroyed: onLateDestroyed);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // Allow real loopback HttpClient traffic to local Monitor & proxy processes.
  HttpOverrides.global = null;

  final requiredE2e = Platform.environment['SBM_E2E_REQUIRED'] == '1';
  final hasSshd = resolveLocalSshdPath() != null;
  final hasKeygen = resolveLocalSshKeygenPath() != null;
  final hasSsh = resolveLocalSshPath() != null;
  final hasOpenssl = resolveLocalOpensslPath() != null;
  final hasPython3 = resolveLocalPython3Path() != null;
  final hasUser = resolveLocalSshUser() != null;
  final hasMonitor = resolveLocalMonitorBinaryPath() != null;

  String? skipReason;
  if (!Platform.isMacOS && !Platform.isLinux) {
    skipReason = 'Tier 1 local routes E2E requires macOS or Linux';
  } else if (!hasSshd || !hasKeygen || !hasSsh || !hasUser) {
    skipReason = 'local OpenSSH (sshd/ssh/ssh-keygen/USER) not available';
  } else if (!hasMonitor) {
    skipReason =
        'server_box_monitor binary not found (run `cargo build -p server_box_monitor`)';
  } else if (!hasOpenssl || !hasPython3) {
    skipReason = 'openssl or python3 not available';
  }
  if (requiredE2e && skipReason != null) {
    throw StateError('SBM_E2E_REQUIRED=1 but prerequisites missing: $skipReason');
  }

  group('Tier 1 local loopback routes E2E (#2146)', skip: skipReason, () {
    late EphemeralSshd sshdA; // primary target & bastion A
    late EphemeralSshd sshdB; // second target / bastion B (distinct host key)
    late EphemeralSshd sshdCert; // host-certificate-signed target
    late EphemeralSshd sshdNoForward; // bastion with AllowTcpForwarding no
    late EphemeralMonitor monHttpA; // plain HTTP monitor A (trusted_proxies)
    late EphemeralMonitor monHttpB; // plain HTTP monitor B
    late EphemeralMonitor monTls; // self-signed HTTPS monitor
    late LocalTlsReverseProxy tlsRevProxy; // HTTPS -> monHttpA w/ XFP: https
    late LocalForwardingProxy socks5Auth;
    late LocalForwardingProxy httpBasic;
    late HalfCloseEchoServer halfCloseServer;
    late EphemeralControlMaster controlMaster;
    late ProxyCommandRelayScript proxyCmdScript;
    late int closedPort;
    final cleanups = <Future<void> Function()>[];

    setUpAll(() async {
      await initRustLibForTest();

      // Start sshdA first to derive the shared client keypair, then launch all
      // independent daemons/proxies concurrently to keep CI setUpAll fast.
      sshdA = await EphemeralSshd.start();
      cleanups.add(sshdA.stop);
      final sharedPub = await sshdA.clientPublicKeyLine;

      final fSshdB = EphemeralSshd.start(
        sharedClientPrivateKeyPem: sshdA.clientPrivateKeyPem,
        sharedClientPublicKeyLine: sharedPub,
      ).then((v) {
        cleanups.add(v.stop);
        return v;
      });
      final fSshdCert = EphemeralSshd.start(
        sharedClientPrivateKeyPem: sshdA.clientPrivateKeyPem,
        sharedClientPublicKeyLine: sharedPub,
        signHostCert: true,
      ).then((v) {
        cleanups.add(v.stop);
        return v;
      });
      final fSshdNoFwd = EphemeralSshd.start(
        sharedClientPrivateKeyPem: sshdA.clientPrivateKeyPem,
        sharedClientPublicKeyLine: sharedPub,
        allowTcpForwarding: false,
      ).then((v) {
        cleanups.add(v.stop);
        return v;
      });
      final fMonA = EphemeralMonitor.start(
        serverName: 'mon-a',
        trustedProxies: const ['127.0.0.1/32'],
      ).then((v) {
        cleanups.add(v.stop);
        return v;
      });
      final fMonB = EphemeralMonitor.start(serverName: 'mon-b').then((v) {
        cleanups.add(v.stop);
        return v;
      });
      final fMonTls = EphemeralMonitor.start(
        serverName: 'mon-tls',
        useTls: true,
      ).then((v) {
        cleanups.add(v.stop);
        return v;
      });
      final fSocks5 = LocalForwardingProxy.startSocks5(
        requiredUser: 's5u',
        requiredPwd: 's5p',
      ).then((v) {
        cleanups.add(v.close);
        return v;
      });
      final fHttpBasic = LocalForwardingProxy.startHttpConnect(
        requiredUser: 'hu',
        requiredPwd: 'hp',
      ).then((v) {
        cleanups.add(v.close);
        return v;
      });
      final fHalfClose = HalfCloseEchoServer.start().then((v) {
        cleanups.add(v.close);
        return v;
      });
      final fMaster = EphemeralControlMaster.start(sshdA).then((v) {
        cleanups.add(v.stop);
        return v;
      });
      final fProxyCmd = ProxyCommandRelayScript.create().then((v) {
        cleanups.add(v.dispose);
        return v;
      });
      final fRefuseFixture = FaultTcpProxy.start(sshdA.port).then((v) {
        v.setMode(FaultProxyMode.refuse);
        cleanups.add(v.close);
        return v;
      });

      await Future.wait<void>([
        fSshdB.then((v) => sshdB = v),
        fSshdCert.then((v) => sshdCert = v),
        fSshdNoFwd.then((v) => sshdNoForward = v),
        fMonA.then((v) => monHttpA = v),
        fMonB.then((v) => monHttpB = v),
        fMonTls.then((v) => monTls = v),
        fSocks5.then((v) => socks5Auth = v),
        fHttpBasic.then((v) => httpBasic = v),
        fHalfClose.then((v) => halfCloseServer = v),
        fMaster.then((v) => controlMaster = v),
        fProxyCmd.then((v) => proxyCmdScript = v),
        fRefuseFixture.then((v) => closedPort = v.port),
      ]);

      tlsRevProxy = await LocalTlsReverseProxy.start(
        upstreamPort: monHttpA.port,
      );
      cleanups.add(tlsRevProxy.close);
    });

    tearDownAll(() async {
      for (final fn in cleanups.reversed) {
        try {
          await fn();
        } catch (_) {}
      }
      cleanups.clear();
    });

    setUp(() async {
      await openTestDb();
      await Stores.setting.init();
      Stores.server.dropCache();
      Stores.key.dropCache();
      Stores.node.dropCache();
      Stores.credential.dropCache();
      Stores.setting.sshKnownHostFingerprints.put(const <String, String>{});
      Stores.setting.sshHostCertAuthorities.put(const <HostCertAuthority>[]);
      Stores.setting.dialMode.put(DialMode.sequential);
      await RouteDialService.resetPoolsForTesting();

      Stores.key.put(
        PrivateKeyInfo(
          id: 'k1',
          name: 'e2e-ed25519',
          key: sshdA.clientPrivateKeyPem,
        ),
      );
      sshdA.resetCounters();
      sshdB.resetCounters();
      sshdCert.resetCounters();
      sshdNoForward.resetCounters();
      socks5Auth.resetCounters();
      httpBasic.resetCounters();
      await proxyCmdScript.clearLog();
    });

    tearDown(() async {
      await RouteDialService.resetPoolsForTesting();
      await closeTestDb();
    });

    void pinHostKey(String nodeId, EphemeralSshd sshd) {
      final known = Map<String, String>.from(
        Stores.setting.sshKnownHostFingerprints.get(),
      );
      known[hostKeyStorageKeyForNode(nodeId, sshd.hostKeyType)] =
          sshd.hostFingerprint;
      Stores.setting.sshKnownHostFingerprints.put(known);
    }

    ProxyNode saveProxy({
      required String id,
      required ProxyType type,
      required int port,
      String? user,
      String? pwd,
      String? via,
    }) {
      String? credId;
      if (user != null || pwd != null) {
        credId = '$id:cred';
        Stores.credential.put(
          route.ProxyCredential(
            id: credId,
            name: '$id-cred',
            user: user,
            pwd: pwd,
          ),
        );
      }
      final node = ProxyNode(
        id: id,
        name: id,
        type: type,
        host: '127.0.0.1',
        port: port,
        credentialId: credId,
        via: via,
      );
      Stores.node.put(node);
      return node;
    }

    Future<String> runSshEcho(
      Spi spi,
      String marker, {
      DialMode? mode,
      Map<String, String>? knownHostFingerprints,
      List<HostCertAuthority>? hostCertAuthorities,
      Future<bool> Function(HostKeyPromptInfo)? onHostKeyPrompt,
      Duration timeout = const Duration(seconds: 8),
      HopPool<SSHClient>? sshHopPool,
      HopPool<MonitorHttpClient>? monitorHopPool,
      NodeDialerRegistry? dialers,
    }) async {
      final conn = await RouteDialService.dialSsh(
        spi,
        mode: mode,
        timeout: timeout,
        knownHostFingerprints: knownHostFingerprints,
        hostCertAuthorities: hostCertAuthorities,
        onHostKeyPrompt: onHostKeyPrompt ?? (_) async => true,
        onHostKeyAccepted: (_, _) {},
        sshHopPool: sshHopPool,
        monitorHopPool: monitorHopPool,
        dialers: dialers,
      );
      try {
        final out = await conn.client.run('echo $marker');
        return utf8.decode(out).trim();
      } finally {
        conn.client.close();
      }
    }

    // =========================================================================
    // 1. Topologies & multi-hop chains
    // =========================================================================
    group('1. Topologies & multi-hop chains', () {
      test('direct SshNode, MonitorNode (HTTP / HTTPS+pin / reverse proxy), and LocalNode', () async {
        // Direct SSH
        final directSsh = seedSshServer(
          id: 'srv-direct-ssh',
          name: 'direct-ssh',
          host: '127.0.0.1',
          port: sshdA.port,
          user: sshdA.user,
          keyId: 'k1',
        );
        expect(await runSshEcho(directSsh, 'direct-ok'), 'direct-ok');

        // Direct Monitor (plain HTTP on loopback)
        final directMonHttp = seedMonitorServer(
          id: 'srv-mon-http',
          name: 'mon-http',
          url: monHttpA.url,
          pwd: monHttpA.password,
        );
        final leaseHttp = await RouteDialService.acquireMonitor(directMonHttp);
        try {
          final caps = await leaseHttp.client.capabilities();
          expect(caps.access.ok, isTrue);
          expect((await leaseHttp.client.metrics()).serverName, 'mon-a');
        } finally {
          leaseHttp.release();
        }

        // Direct Monitor (self-signed HTTPS + certSha256 pin)
        final directMonTls = seedMonitorServer(
          id: 'srv-mon-tls',
          name: 'mon-tls',
          url: monTls.url,
          pwd: monTls.password,
          certSha256: monTls.certSha256,
        );
        final leaseTls = await RouteDialService.acquireMonitor(directMonTls);
        try {
          final caps = await leaseTls.client.capabilities();
          expect(caps.access.ok, isTrue);
          expect((await leaseTls.client.metrics()).serverName, 'mon-tls');
        } finally {
          leaseTls.release();
        }

        // Direct Monitor behind TLS reverse proxy + trusted_proxies
        final revProxyMon = seedMonitorServer(
          id: 'srv-mon-revproxy',
          name: 'mon-revproxy',
          url: tlsRevProxy.url,
          pwd: monHttpA.password,
          certSha256: tlsRevProxy.certSha256,
        );
        final leaseProxy = await RouteDialService.acquireMonitor(revProxyMon);
        try {
          final caps = await leaseProxy.client.capabilities();
          expect(caps.access.ok, isTrue);
          expect(tlsRevProxy.requestsForwarded, greaterThan(0));
        } finally {
          leaseProxy.release();
        }

        // LocalNode route validation & dial
        final localSpi = localServerFixture(id: 'srv-local', name: 'this-mac').save();
        expect(SpiRouteQuery.isLocalServer(localSpi), isTrue);
        final localRes = await RouteDialService.dialSpi(
          localSpi,
          allowed: const {NodeKind.local},
        );
        expect(localRes.connection, isA<LocalConnection>());
      });

      test('multi-hop chains: SSH->SSH, SSH->SSH->SSH, Proxy->SSH, Proxy->SSH->SSH, Command->SSH', () async {
        final s5 = saveProxy(
          id: 'p-s5',
          type: ProxyType.socks5,
          port: socks5Auth.port,
          user: 's5u',
          pwd: 's5p',
        );
        final httpP = saveProxy(
          id: 'p-http',
          type: ProxyType.http,
          port: httpBasic.port,
          user: 'hu',
          pwd: 'hp',
        );

        // Bastion A (direct)
        final bastionA = seedSshServer(
          id: 'b-a',
          name: 'bastion-a',
          host: '127.0.0.1',
          port: sshdA.port,
          user: sshdA.user,
          keyId: 'k1',
        );
        final bastionANodeId = bastionA.routes.first.nodeId;
        pinHostKey(bastionANodeId, sshdA);

        // Bastion B via Bastion A (2nd hop)
        final bastionB = seedSshServer(
          id: 'b-b',
          name: 'bastion-b',
          host: 'localhost',
          port: sshdB.port,
          user: sshdB.user,
          keyId: 'k1',
          via: bastionANodeId,
        );
        final bastionBNodeId = bastionB.routes.first.nodeId;
        pinHostKey(bastionBNodeId, sshdB);

        // SSH -> SSH (1 hop)
        final oneHop = seedSshServer(
          id: 't-1hop',
          name: 'target-1hop',
          host: '127.0.0.1',
          port: sshdB.port,
          user: sshdB.user,
          keyId: 'k1',
          via: bastionANodeId,
        );
        expect(await runSshEcho(oneHop, 'ssh-1hop-ok'), 'ssh-1hop-ok');

        // SSH -> SSH -> SSH (2 hops)
        final twoHops = seedSshServer(
          id: 't-2hop',
          name: 'target-2hop',
          host: '127.0.0.1',
          port: sshdA.port,
          user: sshdA.user,
          keyId: 'k1',
          via: bastionBNodeId,
        );
        expect(await runSshEcho(twoHops, 'ssh-2hop-ok'), 'ssh-2hop-ok');

        // Proxy (HTTP Basic) -> SSH
        final proxySsh = seedSshServer(
          id: 't-http-ssh',
          name: 'target-http-ssh',
          host: '127.0.0.1',
          port: sshdA.port,
          user: sshdA.user,
          keyId: 'k1',
          via: httpP.id,
        );
        expect(await runSshEcho(proxySsh, 'http-proxy-ssh-ok'), 'http-proxy-ssh-ok');
        expect(httpBasic.connectionsHandled, 1);

        // Proxy (SOCKS5 auth) -> Bastion -> Target
        final bastionViaS5 = seedSshServer(
          id: 'b-s5',
          name: 'bastion-s5',
          host: '127.0.0.1',
          port: sshdA.port,
          user: sshdA.user,
          keyId: 'k1',
          via: s5.id,
        );
        final bS5NodeId = bastionViaS5.routes.first.nodeId;
        pinHostKey(bS5NodeId, sshdA);
        final proxyJumpTarget = seedSshServer(
          id: 't-s5-jump',
          name: 'target-s5-jump',
          host: 'localhost',
          port: sshdB.port,
          user: sshdB.user,
          keyId: 'k1',
          via: bS5NodeId,
        );
        expect(
          await runSshEcho(proxyJumpTarget, 's5-jump-ssh-ok'),
          's5-jump-ssh-ok',
        );
        expect(socks5Auth.connectionsHandled, 1);

        // Command -> SSH
        final cmdTarget = seedSshServer(
          id: 't-cmd',
          name: 'target-cmd',
          host: '127.0.0.1',
          port: sshdA.port,
          user: sshdA.user,
          keyId: 'k1',
          proxyCommand: proxyCmdScript.commandTemplate(),
        );
        expect(await runSshEcho(cmdTarget, 'cmd-ssh-ok'), 'cmd-ssh-ok');
      });

      test('Monitor-involved chains: Proxy->Monitor, SSH->Monitor, Monitor->SSH, Monitor->Monitor', () async {
        final s5 = saveProxy(
          id: 'p-mon-s5',
          type: ProxyType.socks5,
          port: socks5Auth.port,
          user: 's5u',
          pwd: 's5p',
        );

        // Proxy -> Monitor
        final proxyMon = seedMonitorServer(
          id: 't-proxy-mon',
          name: 'proxy-mon',
          url: monTls.url,
          pwd: monTls.password,
          certSha256: monTls.certSha256,
          via: s5.id,
        );
        final l1 = await RouteDialService.acquireMonitor(proxyMon);
        try {
          expect((await l1.client.metrics()).serverName, 'mon-tls');
        } finally {
          l1.release();
        }
        expect(socks5Auth.connectionsHandled, greaterThan(0));

        // SSH -> Monitor (Monitor reached through SSH direct-tcpip + LoopbackSocketBridge)
        final bastion = seedSshServer(
          id: 'b-mon',
          name: 'bastion-for-mon',
          host: '127.0.0.1',
          port: sshdA.port,
          user: sshdA.user,
          keyId: 'k1',
        );
        pinHostKey(bastion.routes.first.nodeId, sshdA);
        final sshMon = seedMonitorServer(
          id: 't-ssh-mon',
          name: 'ssh-mon',
          url: monHttpB.url,
          pwd: monHttpB.password,
          via: bastion.routes.first.nodeId,
        );
        final l2 = await RouteDialService.acquireMonitor(sshMon);
        try {
          expect((await l2.client.metrics()).serverName, 'mon-b');
        } finally {
          l2.release();
        }

        // Monitor -> SSH (SSH tunneled through Monitor A `/api/v1/stream/ws`)
        final relayMon = seedMonitorServer(
          id: 'hop-mon-a',
          name: 'relay-mon-a',
          url: monHttpA.url,
          pwd: monHttpA.password,
        );
        final relayMonNodeId = relayMon.routes.first.nodeId;
        final monSsh = seedSshServer(
          id: 't-mon-ssh',
          name: 'mon-ssh',
          host: '127.0.0.1',
          port: sshdB.port,
          user: sshdB.user,
          keyId: 'k1',
          via: relayMonNodeId,
        );
        expect(await runSshEcho(monSsh, 'mon-relay-ssh-ok'), 'mon-relay-ssh-ok');

        // Monitor -> Monitor (Monitor B reached through Monitor A `/api/v1/stream/ws`)
        final monMon = seedMonitorServer(
          id: 't-mon-mon',
          name: 'mon-via-mon',
          url: monTls.url,
          pwd: monTls.password,
          certSha256: monTls.certSha256,
          via: relayMonNodeId,
        );
        final l3 = await RouteDialService.acquireMonitor(monMon);
        try {
          expect((await l3.client.metrics()).serverName, 'mon-tls');
        } finally {
          l3.release();
        }
      });

      test('shared hop pooling keeps active session alive during live hop edit while new dials use updated config', () async {
        final hopPool = HopPool<SSHClient>(idleTimeout: const Duration(seconds: 30));
        try {
          final bastion = sshServerFixture(
            id: 'b-pool',
            name: 'bastion-pool',
            host: '127.0.0.1',
            port: sshdA.port,
            user: sshdA.user,
            keyId: 'k1',
          ).save();
          final bastionNodeId = bastion.routes.first.nodeId;
          pinHostKey(bastionNodeId, sshdA);

          final target = seedSshServer(
            id: 't-pool',
            name: 'target-pool',
            host: '127.0.0.1',
            port: sshdB.port,
            user: sshdB.user,
            keyId: 'k1',
            via: bastionNodeId,
          );
          pinHostKey(target.routes.first.nodeId, sshdB);

          // Session 1 acquires bastion lease (port = sshdA).
          final conn1 = await RouteDialService.dialSsh(
            target,
            sshHopPool: hopPool,
            onHostKeyPrompt: (_) async => true,
            onHostKeyAccepted: (_, _) {},
          );
          try {
            expect(
              utf8.decode(await conn1.client.run('echo before-edit')).trim(),
              'before-edit',
            );

            // Edit bastion address in Stores to point at sshdB while session 1 is active.
            final oldBastionNode =
                Stores.node.fetchOne(bastionNodeId)! as SshNode;
            Stores.node.put(oldBastionNode.copyWith(port: sshdB.port));
            pinHostKey(bastionNodeId, sshdB);

            // Session 1 must keep transferring over its existing hop lease!
            expect(
              utf8.decode(await conn1.client.run('echo during-edit')).trim(),
              'during-edit',
            );

            // Session 2 dials fresh against the updated bastion config (sshdB).
            sshdB.resetCounters();
            final conn2 = await RouteDialService.dialSsh(
              target,
              sshHopPool: hopPool,
              onHostKeyPrompt: (_) async => true,
              onHostKeyAccepted: (_, _) {},
            );
            try {
              expect(
                utf8.decode(await conn2.client.run('echo after-edit')).trim(),
                'after-edit',
              );
              // sshdB served both the updated bastion hop and the target.
              await waitUntilCondition(
                () => sshdB.authAttemptCount >= 2,
                timeout: const Duration(seconds: 3),
              );
              expect(sshdB.authAttemptCount, greaterThanOrEqualTo(2));

              // Session 1 still works until closed.
              expect(
                utf8.decode(await conn1.client.run('echo still-alive')).trim(),
                'still-alive',
              );
            } finally {
              conn2.client.close();
            }
          } finally {
            conn1.client.close();
          }
        } finally {
          await hopPool.closeAll();
        }
      });

      test('S5 4-hop chain (Proxy->SSH->SSH->SSH) and S6 bastion with two entry routes failover', () async {
        // S5: 4-node chain Proxy(SOCKS5) -> Bastion A (sshdA) -> Bastion B (sshdB) -> Target (sshdA).
        final s5 = saveProxy(
          id: 'p-s5-4hop',
          type: ProxyType.socks5,
          port: socks5Auth.port,
          user: 's5u',
          pwd: 's5p',
        );
        final hopA = seedSshServer(
          id: 's5-hop-a',
          name: 's5-hop-a',
          host: '127.0.0.1',
          port: sshdA.port,
          user: sshdA.user,
          keyId: 'k1',
          via: s5.id,
        );
        final hopB = seedSshServer(
          id: 's5-hop-b',
          name: 's5-hop-b',
          host: '127.0.0.1',
          port: sshdB.port,
          user: sshdB.user,
          keyId: 'k1',
          via: hopA.routes.first.nodeId,
        );
        final target4Hop = seedSshServer(
          id: 's5-target-4hop',
          name: 's5-target-4hop',
          host: '127.0.0.1',
          port: sshdA.port,
          user: sshdA.user,
          keyId: 'k1',
          via: hopB.routes.first.nodeId,
        );
        expect(await runSshEcho(target4Hop, 'four-hop-ok'), 'four-hop-ok');
        expect(socks5Auth.connectionsHandled, 1);

        // S6: One bastion reachable via two distinct entry nodes (entry1 down ->
        // fails over to entry2; entry1 impostor mismatch -> fails over to entry2).
        final entry1Proxy = await FaultTcpProxy.start(sshdB.port);
        addTearDown(entry1Proxy.close);
        entry1Proxy.setMode(FaultProxyMode.refuse);

        final bastionEntry1 = seedSshServer(
          id: 's6-b-lan',
          name: 'bastion-lan',
          host: '127.0.0.1',
          port: entry1Proxy.port,
          user: sshdA.user,
          keyId: 'k1',
        );
        final bastionEntry2 = seedSshServer(
          id: 's6-b-alt',
          name: 'bastion-alt',
          host: '127.0.0.1',
          port: sshdA.port,
          user: sshdA.user,
          keyId: 'k1',
        );
        final b1Id = bastionEntry1.routes.first.nodeId;
        final b2Id = bastionEntry2.routes.first.nodeId;
        pinHostKey(b1Id, sshdA); // expects sshdA (will mismatch when pointing to sshdB!)
        pinHostKey(b2Id, sshdA);

        const sid = 's6-target';
        final cred = route.SshCredential(
          id: '$sid:c',
          ownerServerId: sid,
          user: sshdB.user,
          keyIds: const ['k1'],
        );
        final rViaEntry1 = SshNode(
          id: '$sid:via-lan',
          ownerServerId: sid,
          host: '127.0.0.1',
          port: sshdB.port,
          credentialId: cred.id,
          via: b1Id,
        );
        final rViaEntry1b = SshNode(
          id: '$sid:via-lan-2',
          ownerServerId: sid,
          host: 'localhost',
          port: sshdB.port,
          credentialId: cred.id,
          via: b1Id,
        );
        final rViaEntry2 = SshNode(
          id: '$sid:via-alt',
          ownerServerId: sid,
          host: '127.0.0.1',
          port: sshdB.port,
          credentialId: cred.id,
          via: b2Id,
        );
        final s6Spi = Spi(
          id: sid,
          name: 's6-dual-entry-bastion',
          dialMode: DialMode.race,
          routes: [
            ServerRoute(nodeId: rViaEntry1.id),
            ServerRoute(nodeId: rViaEntry1b.id),
            ServerRoute(nodeId: rViaEntry2.id),
          ],
        );
        Stores.server.saveWithOwned(
          s6Spi,
          credentials: [cred],
          nodes: [rViaEntry1, rViaEntry1b, rViaEntry2],
        );
        pinHostKey(rViaEntry1.id, sshdB);
        pinHostKey(rViaEntry1b.id, sshdB);
        pinHostKey(rViaEntry2.id, sshdB);

        // Case 1: entry1 refused -> fails over cleanly to entry2.
        final c1 = await RouteDialService.dialSsh(
          s6Spi,
          mode: DialMode.sequential,
        );
        try {
          expect(c1.destination.id, rViaEntry2.id);
          expect(utf8.decode(await c1.client.run('echo s6-refuse')).trim(), 's6-refuse');
        } finally {
          c1.client.close();
        }

        // Case 2: entry1 now answers with wrong sshd (impostor mismatch) ->
        // excludes b1Id after 1 TCP attempt (skipping rViaEntry1b), sends 0 auth
        // to sshdB via entry1, and succeeds via entry2 (1 auth total on sshdB).
        entry1Proxy.resetCounters();
        sshdB.resetCounters();
        entry1Proxy.setMode(FaultProxyMode.pass);
        final c2 = await RouteDialService.dialSsh(
          s6Spi,
          mode: DialMode.sequential,
        );
        try {
          expect(c2.destination.id, rViaEntry2.id);
          expect(utf8.decode(await c2.client.run('echo s6-mismatch')).trim(), 's6-mismatch');
        } finally {
          c2.client.close();
        }
        await waitUntilCondition(
          () => sshdB.acceptedLoginCount >= 1,
          timeout: const Duration(seconds: 3),
        );
        expect(entry1Proxy.accepted, 1);
        expect(sshdB.acceptedLoginCount, 1);
        expect(sshdB.authAttemptCount, 1);
      });
    });

    // =========================================================================
    // 2. Dial strategies (sequential & race / Happy Eyeballs)
    // =========================================================================
    group('2. Dial strategies (sequential & race)', () {
      test('same-protocol runs: [Monitor_slow, Monitor_fast, Ssh_instant] races Monitors first and never lets SSH beat Monitor', () async {
        final slowMonProxy = await FaultTcpProxy.start(
          monHttpA.port,
          inspectHttp: true,
        );
        addTearDown(slowMonProxy.close);
        final fastMonProxy = await FaultTcpProxy.start(
          monHttpB.port,
          inspectHttp: true,
        );
        addTearDown(fastMonProxy.close);
        slowMonProxy.connectDelay = const Duration(milliseconds: 500);
        fastMonProxy.connectDelay = const Duration(milliseconds: 20);

        final sid = 'srv-proto-run';
        final monCred = route.MonitorCredential(
          id: '$sid:mc',
          ownerServerId: sid,
          pwd: monHttpA.password,
        );
        final sshCred = route.SshCredential(
          id: '$sid:sc',
          ownerServerId: sid,
          user: sshdA.user,
          keyIds: const ['k1'],
        );
        final monSlow = MonitorNode(
          id: '$sid:m-slow',
          ownerServerId: sid,
          url: Uri.parse('http://127.0.0.1:${slowMonProxy.port}'),
          credentialId: monCred.id,
        );
        final monFast = MonitorNode(
          id: '$sid:m-fast',
          ownerServerId: sid,
          url: Uri.parse('http://127.0.0.1:${fastMonProxy.port}'),
          credentialId: monCred.id,
        );
        final sshDirect = SshNode(
          id: '$sid:ssh',
          ownerServerId: sid,
          host: '127.0.0.1',
          port: sshdA.port,
          credentialId: sshCred.id,
        );
        final spi = Spi(
          id: sid,
          name: 'proto-run',
          dialMode: DialMode.race,
          routes: [
            ServerRoute(nodeId: monSlow.id),
            ServerRoute(nodeId: monFast.id),
            ServerRoute(nodeId: sshDirect.id),
          ],
        );
        Stores.server.saveWithOwned(
          spi,
          credentials: [monCred, sshCred],
          nodes: [monSlow, monFast, sshDirect],
        );
        pinHostKey(sshDirect.id, sshdA);

        // Race completes with fast Monitor; slow Monitor gets 0 /login; SSH is untouched.
        final res = await RouteDialService.dialSpi(
          spi,
          mode: DialMode.race,
          dialer: const RouteDialer(raceStagger: Duration(milliseconds: 80)),
        );
        expect(res.connection, isA<MonitorConnection>());
        final winMon = res.connection as MonitorConnection;
        try {
          expect(winMon.destination.id, monFast.id);
        } finally {
          winMon.release();
        }

        // Wait past slowMonProxy.connectDelay (500ms) so an uncancelled loser
        // would have reached /api/v1/login, then assert zero /login & zero SSH auth.
        await Future<void>.delayed(const Duration(milliseconds: 650));
        expect(fastMonProxy.countHttpPath('/api/v1/login'), 1);
        expect(slowMonProxy.countHttpPath('/api/v1/login'), 0);
        expect(sshdA.authEntryCount, 0);
        expect(sshdA.authAttemptCount, 0);

        // Now fail both Monitors -> falls over to the next protocol run (SSH).
        slowMonProxy.setMode(FaultProxyMode.refuse);
        fastMonProxy.setMode(FaultProxyMode.refuse);
        final res2 = await RouteDialService.dialSpi(
          spi,
          mode: DialMode.race,
          dialer: const RouteDialer(raceStagger: Duration(milliseconds: 50)),
        );
        expect(res2.connection, isA<SshConnection>());
        (res2.connection as SshConnection).client.close();
        await waitUntilCondition(
          () => sshdA.acceptedLoginCount >= 1,
          timeout: const Duration(seconds: 3),
        );
        expect(sshdA.acceptedLoginCount, 1);
      });

      test('server-verified SSH race auth counting: losing destination never enters authentication', () async {
        final slowSshProxy = await FaultTcpProxy.start(sshdB.port);
        addTearDown(slowSshProxy.close);
        slowSshProxy.connectDelay = const Duration(milliseconds: 450);

        final sid = 'srv-ssh-race';
        final cred = route.SshCredential(
          id: '$sid:c',
          ownerServerId: sid,
          user: sshdA.user,
          keyIds: const ['k1'],
        );
        final slowNode = SshNode(
          id: '$sid:slow',
          ownerServerId: sid,
          host: '127.0.0.1',
          port: slowSshProxy.port,
          credentialId: cred.id,
        );
        final fastNode = SshNode(
          id: '$sid:fast',
          ownerServerId: sid,
          host: '127.0.0.1',
          port: sshdA.port,
          credentialId: cred.id,
        );
        final spi = Spi(
          id: sid,
          name: 'ssh-race',
          dialMode: DialMode.race,
          routes: [
            ServerRoute(nodeId: slowNode.id),
            ServerRoute(nodeId: fastNode.id),
          ],
        );
        Stores.server.saveWithOwned(
          spi,
          credentials: [cred],
          nodes: [slowNode, fastNode],
        );
        pinHostKey(slowNode.id, sshdB);
        pinHostKey(fastNode.id, sshdA);

        final conn = await RouteDialService.dialSsh(
          spi,
          mode: DialMode.race,
          dialer: const RouteDialer(raceStagger: Duration(milliseconds: 60)),
        );
        try {
          expect(conn.destination.id, fastNode.id);
          expect(
            utf8.decode(await conn.client.run('echo fast-won')).trim(),
            'fast-won',
          );
        } finally {
          conn.client.close();
        }

        await Future<void>.delayed(const Duration(milliseconds: 600));
        await waitUntilCondition(
          () => sshdA.acceptedLoginCount >= 1,
          timeout: const Duration(seconds: 3),
        );
        expect(sshdA.acceptedLoginCount, 1);
        expect(sshdB.authEntryCount, 0);
        expect(sshdB.authAttemptCount, 0);
      });

      test('first-contact gating waits for recorded route, prompts sequentially in route order, and accepts sibling host key silently', () async {
        final sid = 'srv-fc';
        final cred = route.SshCredential(
          id: '$sid:c',
          ownerServerId: sid,
          user: sshdA.user,
          keyIds: const ['k1'],
        );
        // Case A: unrecorded fast route waits while recorded slow route finishes -> 0 prompts.
        final slowRecordedProxy = await FaultTcpProxy.start(sshdA.port);
        addTearDown(slowRecordedProxy.close);
        slowRecordedProxy.connectDelay = const Duration(milliseconds: 200);

        final unrecordedNode = SshNode(
          id: '$sid:unrec',
          ownerServerId: sid,
          host: '127.0.0.1',
          port: sshdB.port,
          credentialId: cred.id,
        );
        final recordedNode = SshNode(
          id: '$sid:rec',
          ownerServerId: sid,
          host: '127.0.0.1',
          port: slowRecordedProxy.port,
          credentialId: cred.id,
        );
        final spiA = Spi(
          id: sid,
          name: 'fc-wait',
          dialMode: DialMode.race,
          routes: [
            ServerRoute(nodeId: unrecordedNode.id),
            ServerRoute(nodeId: recordedNode.id),
          ],
        );
        Stores.server.saveWithOwned(
          spiA,
          credentials: [cred],
          nodes: [unrecordedNode, recordedNode],
        );
        pinHostKey(recordedNode.id, sshdA);

        var promptCount = 0;
        final connA = await RouteDialService.dialSsh(
          spiA,
          mode: DialMode.race,
          dialer: const RouteDialer(raceStagger: Duration(milliseconds: 40)),
          onHostKeyPrompt: (_) async {
            promptCount++;
            return true;
          },
        );
        try {
          expect(connA.destination.id, recordedNode.id);
          expect(promptCount, 0);
        } finally {
          connA.client.close();
        }

        // Case B: two unrecorded routes (route 0 slower than route 1) -> route 0 prompts FIRST, never concurrently.
        final slowFirstProxy = await FaultTcpProxy.start(sshdA.port);
        addTearDown(slowFirstProxy.close);
        slowFirstProxy.connectDelay = const Duration(milliseconds: 180);

        final sidB = 'srv-fc-order';
        final credB = route.SshCredential(
          id: '$sidB:c',
          ownerServerId: sidB,
          user: sshdA.user,
          keyIds: const ['k1'],
        );
        final n0 = SshNode(
          id: '$sidB:n0',
          ownerServerId: sidB,
          host: '127.0.0.1',
          port: slowFirstProxy.port,
          credentialId: credB.id,
        );
        final n1 = SshNode(
          id: '$sidB:n1',
          ownerServerId: sidB,
          host: '127.0.0.1',
          port: sshdB.port,
          credentialId: credB.id,
        );
        final spiB = Spi(
          id: sidB,
          name: 'fc-order',
          dialMode: DialMode.race,
          routes: [ServerRoute(nodeId: n0.id), ServerRoute(nodeId: n1.id)],
        );
        Stores.server.saveWithOwned(
          spiB,
          credentials: [credB],
          nodes: [n0, n1],
        );

        final promptedEndpoints = <String?>[];
        var concurrentPrompts = 0;
        var maxConcurrentPrompts = 0;
        final connB = await RouteDialService.dialSsh(
          spiB,
          mode: DialMode.race,
          dialer: const RouteDialer(raceStagger: Duration(milliseconds: 30)),
          onHostKeyPrompt: (info) async {
            concurrentPrompts++;
            if (concurrentPrompts > maxConcurrentPrompts) {
              maxConcurrentPrompts = concurrentPrompts;
            }
            promptedEndpoints.add(info.endpoint);
            await Future<void>.delayed(const Duration(milliseconds: 60));
            concurrentPrompts--;
            return true;
          },
        );
        try {
          expect(connB.destination.id, n0.id);
          expect(promptedEndpoints, ['127.0.0.1:${slowFirstProxy.port}']);
          expect(maxConcurrentPrompts, 1);
        } finally {
          connB.client.close();
        }

        // Case C: sibling host key acceptance — pin on sibling nA (unreachable)
        // allows nB pointing to the SAME sshdA to authenticate silently with 0 prompts.
        final sidC = 'srv-sibling';
        final credC = route.SshCredential(
          id: '$sidC:c',
          ownerServerId: sidC,
          user: sshdA.user,
          keyIds: const ['k1'],
        );
        final sibA = SshNode(
          id: '$sidC:sib-a',
          ownerServerId: sidC,
          host: '127.0.0.1',
          port: closedPort,
          credentialId: credC.id,
        );
        final sibB = SshNode(
          id: '$sidC:sib-b',
          ownerServerId: sidC,
          host: '127.0.0.1',
          port: sshdA.port,
          credentialId: credC.id,
        );
        final spiC = Spi(
          id: sidC,
          name: 'sibling-key',
          routes: [ServerRoute(nodeId: sibA.id), ServerRoute(nodeId: sibB.id)],
        );
        Stores.server.saveWithOwned(
          spiC,
          credentials: [credC],
          nodes: [sibA, sibB],
        );
        pinHostKey(sibA.id, sshdA);

        var sibPrompts = 0;
        final connC = await RouteDialService.dialSsh(
          spiC,
          mode: DialMode.race,
          onHostKeyPrompt: (_) async {
            sibPrompts++;
            return true;
          },
        );
        try {
          expect(connC.destination.id, sibB.id);
          expect(sibPrompts, 0);
        } finally {
          connC.client.close();
        }
      });

      test('CommandNode and interactive bastions never race; interactive bastions prompt sequentially', () async {
        // CommandNode is deferred until direct raceable candidate fails.
        final sid = 'srv-cmd-defer';
        final cred = route.SshCredential(
          id: '$sid:c',
          ownerServerId: sid,
          user: sshdA.user,
          keyIds: const ['k1'],
        );
        final cmdNode = CommandNode(
          id: '$sid:cmd',
          ownerServerId: sid,
          command: proxyCmdScript.commandTemplate(),
        );
        final viaCmd = SshNode(
          id: '$sid:via-cmd',
          ownerServerId: sid,
          host: '127.0.0.1',
          port: sshdA.port,
          credentialId: cred.id,
          via: cmdNode.id,
        );
        final directProxy = await FaultTcpProxy.start(sshdA.port);
        addTearDown(directProxy.close);
        final directNode = SshNode(
          id: '$sid:direct',
          ownerServerId: sid,
          host: '127.0.0.1',
          port: directProxy.port,
          credentialId: cred.id,
        );
        final spi = Spi(
          id: sid,
          name: 'cmd-defer',
          dialMode: DialMode.race,
          routes: [
            ServerRoute(nodeId: viaCmd.id),
            ServerRoute(nodeId: directNode.id),
          ],
        );
        Stores.server.saveWithOwned(
          spi,
          credentials: [cred],
          nodes: [cmdNode, viaCmd, directNode],
        );
        pinHostKey(directNode.id, sshdA);
        pinHostKey(viaCmd.id, sshdA);

        final conn = await RouteDialService.dialSsh(
          spi,
          mode: DialMode.race,
          dialer: const RouteDialer(raceStagger: Duration(milliseconds: 40)),
        );
        try {
          expect(conn.destination.id, directNode.id);
        } finally {
          conn.client.close();
        }
        expect(await proxyCmdScript.readLoggedInvocations(), isEmpty);

        // When the direct raceable route fails, RouteDialer falls back
        // sequentially to the deferred CommandNode and succeeds.
        directProxy.setMode(FaultProxyMode.refuse);
        final cmdConn = await RouteDialService.dialSsh(
          spi,
          mode: DialMode.race,
          dialer: const RouteDialer(raceStagger: Duration(milliseconds: 40)),
        );
        try {
          expect(cmdConn.destination.id, viaCmd.id);
          expect(
            utf8.decode(await cmdConn.client.run('echo cmd-fallback-ok')).trim(),
            'cmd-fallback-ok',
          );
        } finally {
          cmdConn.client.close();
        }
        expect(await proxyCmdScript.readLoggedInvocations(), hasLength(1));

        // Two unpinned bastions (requiring interactive host-key prompt) prompt
        // sequentially one at a time, never racing in parallel: b2Proxy MUST
        // stay at 0 connections even after b1's prompt has been open far longer
        // than raceStagger.
        final b2Proxy = await FaultTcpProxy.start(sshdB.port);
        addTearDown(b2Proxy.close);
        final b1 = seedSshServer(
          id: 'ib-1',
          name: 'ib1',
          host: '127.0.0.1',
          port: sshdA.port,
          user: sshdA.user,
          keyId: 'k1',
        );
        final b2 = seedSshServer(
          id: 'ib-2',
          name: 'ib2',
          host: '127.0.0.1',
          port: b2Proxy.port,
          user: sshdB.user,
          keyId: 'k1',
        );
        final sidI = 'srv-ib';
        final credI = route.SshCredential(
          id: '$sidI:c',
          ownerServerId: sidI,
          user: sshdA.user,
          keyIds: const ['k1'],
        );
        // Route 1 through b1 targets closedPort (fails after b1 prompt);
        // Route 2 through b2 reaches sshdA.
        final r1 = SshNode(
          id: '$sidI:r1',
          ownerServerId: sidI,
          host: '127.0.0.1',
          port: closedPort,
          credentialId: credI.id,
          via: b1.routes.first.nodeId,
        );
        final r2 = SshNode(
          id: '$sidI:r2',
          ownerServerId: sidI,
          host: '127.0.0.1',
          port: sshdA.port,
          credentialId: credI.id,
          via: b2.routes.first.nodeId,
        );
        final spiI = Spi(
          id: sidI,
          name: 'ib-target',
          dialMode: DialMode.race,
          routes: [ServerRoute(nodeId: r1.id), ServerRoute(nodeId: r2.id)],
        );
        Stores.server.saveWithOwned(
          spiI,
          credentials: [credI],
          nodes: [r1, r2],
        );
        pinHostKey(r2.id, sshdA);

        var activePrompts = 0;
        var maxActive = 0;
        int? b2AcceptedDuringB1Prompt;
        final prompted = <String?>[];
        final connI = await RouteDialService.dialSsh(
          spiI,
          mode: DialMode.race,
          dialer: const RouteDialer(raceStagger: Duration(milliseconds: 20)),
          onHostKeyPrompt: (info) async {
            activePrompts++;
            if (activePrompts > maxActive) maxActive = activePrompts;
            prompted.add(info.endpoint);
            // Hold prompt 6x longer than raceStagger to prove b2 is not dialled concurrently.
            await Future<void>.delayed(const Duration(milliseconds: 120));
            if (info.endpoint == '127.0.0.1:${sshdA.port}') {
              b2AcceptedDuringB1Prompt = b2Proxy.accepted;
            }
            activePrompts--;
            return true;
          },
        );
        try {
          expect(connI.destination.id, r2.id);
          expect(maxActive, 1);
          expect(b2AcceptedDuringB1Prompt, 0);
          expect(b2Proxy.accepted, 1);
          expect(prompted, [
            '127.0.0.1:${sshdA.port}',
            '127.0.0.1:${b2Proxy.port}',
          ]);
        } finally {
          connI.client.close();
        }
      });

      test('late-completing loser destroys its socket without disturbing a shared hop carrying the winner', () async {
        final bastion = seedSshServer(
          id: 'b-shared-late',
          name: 'shared-bastion',
          host: '127.0.0.1',
          port: sshdA.port,
          user: sshdA.user,
          keyId: 'k1',
        );
        final bastionNodeId = bastion.routes.first.nodeId;
        pinHostKey(bastionNodeId, sshdA);

        final sid = 'srv-late';
        final cred = route.SshCredential(
          id: '$sid:c',
          ownerServerId: sid,
          user: sshdB.user,
          keyIds: const ['k1'],
        );
        final loserNode = SshNode(
          id: '$sid:loser',
          ownerServerId: sid,
          host: 'localhost',
          port: sshdB.port,
          credentialId: cred.id,
          via: bastionNodeId,
        );
        final winnerNode = SshNode(
          id: '$sid:winner',
          ownerServerId: sid,
          host: '127.0.0.1',
          port: sshdB.port,
          credentialId: cred.id,
          via: bastionNodeId,
        );
        final spi = Spi(
          id: sid,
          name: 'late-cleanup',
          dialMode: DialMode.race,
          routes: [
            ServerRoute(nodeId: loserNode.id),
            ServerRoute(nodeId: winnerNode.id),
          ],
        );
        Stores.server.saveWithOwned(
          spi,
          credentials: [cred],
          nodes: [loserNode, winnerNode],
        );
        pinHostKey(loserNode.id, sshdB);
        pinHostKey(winnerNode.id, sshdB);

        final loserGate = Completer<void>();
        final dialCancel = DialCancel();
        addTearDown(() {
          dialCancel.cancel();
          if (!loserGate.isCompleted) loserGate.complete();
        });
        var loserDestroyed = false;
        final baseSshHop = const SshHopDialer();
        final customRegistry = NodeDialerRegistry(
          sshHop: _SelectiveSshHopDialer(
            baseSshHop,
            interceptTargetHost: 'localhost',
            lateDialer: _LateNodeDialer(
              baseSshHop,
              loserGate,
              onLateDestroyed: () => loserDestroyed = true,
            ),
          ),
        );

        final conn = await RouteDialService.dialSsh(
          spi,
          mode: DialMode.race,
          dialers: customRegistry,
          dialer: const RouteDialer(raceStagger: Duration(milliseconds: 50)),
          cancel: dialCancel,
        );
        try {
          expect(conn.destination.id, winnerNode.id);

          // Release the late-completing loser after winner already succeeded.
          loserGate.complete();
          await waitUntilCondition(
            () => loserDestroyed,
            timeout: const Duration(seconds: 3),
          );
          expect(loserDestroyed, isTrue);

          // Winner's channel over the shared bastion hop still works cleanly.
          expect(
            utf8.decode(await conn.client.run('echo shared-hop-intact')).trim(),
            'shared-hop-intact',
          );
        } finally {
          conn.client.close();
        }
      });

      test('alternate address route sends its own alternate username to the alternate sshd', () async {
        const altUser = 'route_alt_e2e_user';
        final spi = seedSshServer(
          id: 'srv-alt-user',
          name: 'alt-user',
          host: '127.0.0.1',
          port: closedPort,
          user: sshdA.user,
          keyId: 'k1',
          alterHost: '127.0.0.1',
          alterPort: sshdB.port,
          alterUser: altUser,
          dialMode: DialMode.sequential,
        );
        pinHostKey('${spi.id}:ssh-alt', sshdB);

        // Primary route fails (closedPort); alternate route connects to sshdB
        // presenting `altUser` (rejected by sshdB because altUser is not a
        // local OS user, proving the alternate sshd received the alternate username).
        await expectLater(
          RouteDialService.dialSsh(spi, mode: DialMode.sequential),
          throwsA(anything),
        );
        await waitUntilCondition(
          () => sshdB.attemptedUsers.contains(altUser),
          timeout: const Duration(seconds: 3),
          reason: 'sshdB logs did not record $altUser: ${sshdB.recentLogs}',
        );
        expect(sshdB.attemptedUsers, contains(altUser));
      });
    });

    // =========================================================================
    // 3. Failure classes & fail-closed behavior
    // =========================================================================
    group('3. Failure classes & fail-closed behavior', () {
      test('unreachable routes (refuse, blackhole timeout, bastion AllowTcpForwarding no) fail over cleanly', () async {
        final blackholeProxy = await FaultTcpProxy.start(sshdA.port);
        addTearDown(blackholeProxy.close);
        blackholeProxy.setMode(FaultProxyMode.blackhole);

        final noFwdBastion = seedSshServer(
          id: 'b-no-fwd',
          name: 'no-fwd-bastion',
          host: '127.0.0.1',
          port: sshdNoForward.port,
          user: sshdNoForward.user,
          keyId: 'k1',
        );
        pinHostKey(noFwdBastion.routes.first.nodeId, sshdNoForward);

        final sid = 'srv-unreach';
        final cred = route.SshCredential(
          id: '$sid:c',
          ownerServerId: sid,
          user: sshdA.user,
          keyIds: const ['k1'],
        );
        final rRefuse = SshNode(
          id: '$sid:refuse',
          ownerServerId: sid,
          host: '127.0.0.1',
          port: closedPort,
          credentialId: cred.id,
        );
        final rBlackhole = SshNode(
          id: '$sid:blackhole',
          ownerServerId: sid,
          host: '127.0.0.1',
          port: blackholeProxy.port,
          credentialId: cred.id,
        );
        final rRelayDenied = SshNode(
          id: '$sid:relay-denied',
          ownerServerId: sid,
          host: '127.0.0.1',
          port: sshdA.port,
          credentialId: cred.id,
          via: noFwdBastion.routes.first.nodeId,
        );
        final rHealthy = SshNode(
          id: '$sid:ok',
          ownerServerId: sid,
          host: '127.0.0.1',
          port: sshdA.port,
          credentialId: cred.id,
        );
        final spi = Spi(
          id: sid,
          name: 'unreachable-failover',
          routes: [
            ServerRoute(nodeId: rRefuse.id),
            ServerRoute(nodeId: rBlackhole.id),
            ServerRoute(nodeId: rRelayDenied.id),
            ServerRoute(nodeId: rHealthy.id),
          ],
        );
        Stores.server.saveWithOwned(
          spi,
          credentials: [cred],
          nodes: [rRefuse, rBlackhole, rRelayDenied, rHealthy],
        );
        pinHostKey(rBlackhole.id, sshdA);
        pinHostKey(rRelayDenied.id, sshdA);
        pinHostKey(rHealthy.id, sshdA);

        final conn = await RouteDialService.dialSsh(
          spi,
          mode: DialMode.sequential,
          timeout: const Duration(milliseconds: 900),
        );
        try {
          expect(conn.destination.id, rHealthy.id);
          expect(
            utf8.decode(await conn.client.run('echo unreach-ok')).trim(),
            'unreach-ok',
          );
        } finally {
          conn.client.close();
        }
        expect(blackholeProxy.accepted, 1);
        await waitUntilCondition(
          () => sshdNoForward.authAttemptCount >= 1,
          timeout: const Duration(seconds: 3),
        );
      });

      test('host key mismatch on LAN impostor excludes impostor with 0 auth attempts and fails over to real sshd', () async {
        final sid = 'srv-hk-mismatch';
        final cred = route.SshCredential(
          id: '$sid:c',
          ownerServerId: sid,
          user: sshdA.user,
          keyIds: const ['k1'],
        );
        // Route 1 points to sshdB (impostor), but pinned with sshdA's fingerprint!
        final impostor = SshNode(
          id: '$sid:impostor',
          ownerServerId: sid,
          host: '127.0.0.1',
          port: sshdB.port,
          credentialId: cred.id,
        );
        final realNode = SshNode(
          id: '$sid:real',
          ownerServerId: sid,
          host: '127.0.0.1',
          port: sshdA.port,
          credentialId: cred.id,
        );
        final spi = Spi(
          id: sid,
          name: 'hk-failover',
          routes: [
            ServerRoute(nodeId: impostor.id),
            ServerRoute(nodeId: realNode.id),
          ],
        );
        Stores.server.saveWithOwned(
          spi,
          credentials: [cred],
          nodes: [impostor, realNode],
        );
        pinHostKey(impostor.id, sshdA); // mismatched pin for sshdB!
        pinHostKey(realNode.id, sshdA);

        final conn = await RouteDialService.dialSsh(spi, mode: DialMode.sequential);
        try {
          expect(conn.destination.id, realNode.id);
          expect(
            utf8.decode(await conn.client.run('echo real-ok')).trim(),
            'real-ok',
          );
        } finally {
          conn.client.close();
        }
        // Impostor received ZERO authentication attempts.
        await waitUntilCondition(
          () => sshdA.acceptedLoginCount >= 1,
          timeout: const Duration(seconds: 3),
        );
        expect(sshdB.authEntryCount, 0);
        expect(sshdB.authAttemptCount, 0);
        expect(sshdA.acceptedLoginCount, 1);
      });

      test('host key mismatch on bastion excludes all routes through that bastion; interactive recovery prompts once if all fail', () async {
        final bastionProxy = await FaultTcpProxy.start(sshdB.port);
        addTearDown(bastionProxy.close);
        final badBastion = seedSshServer(
          id: 'b-bad-hk',
          name: 'bad-bastion',
          host: '127.0.0.1',
          port: bastionProxy.port,
          user: sshdB.user,
          keyId: 'k1',
        );
        pinHostKey(badBastion.routes.first.nodeId, sshdA); // wrong pin for sshdB

        final sid = 'srv-bastion-hk';
        final cred = route.SshCredential(
          id: '$sid:c',
          ownerServerId: sid,
          user: sshdA.user,
          keyIds: const ['k1'],
        );
        final r1 = SshNode(
          id: '$sid:r1',
          ownerServerId: sid,
          host: '127.0.0.1',
          port: sshdA.port,
          credentialId: cred.id,
          via: badBastion.routes.first.nodeId,
        );
        final r2 = SshNode(
          id: '$sid:r2',
          ownerServerId: sid,
          host: 'localhost',
          port: sshdA.port,
          credentialId: cred.id,
          via: badBastion.routes.first.nodeId,
        );
        final spi = Spi(
          id: sid,
          name: 'bastion-hk-recovery',
          routes: [ServerRoute(nodeId: r1.id), ServerRoute(nodeId: r2.id)],
        );
        Stores.server.saveWithOwned(
          spi,
          credentials: [cred],
          nodes: [r1, r2],
        );
        pinHostKey(r1.id, sshdA);
        pinHostKey(r2.id, sshdA);

        // Every route fails with mismatch -> interactive recovery prompts ONCE
        // for the bastion key replacement and succeeds.
        var prompts = 0;
        final conn = await RouteDialService.dialSsh(
          spi,
          mode: DialMode.sequential,
          onHostKeyPrompt: (info) async {
            prompts++;
            expect(info.isMismatch, isTrue);
            return true;
          },
          onHostKeyAccepted: persistHostKeyFingerprint,
        );
        try {
          expect(prompts, 1);
          expect(conn.destination.id, r1.id);
          // 1 initial mismatch (excluding r2 without redialling badBastion) +
          // 1 interactive recovery dial = exactly 2 TCP connections (never 3).
          expect(bastionProxy.accepted, 2);
        } finally {
          conn.client.close();
        }
      });

      test('Monitor certChanged excludes mismatched node without sending /login and fails over to valid pinned node', () async {
        // Dedicated instrumented TLS endpoint for the mismatched pin so we can
        // prove zero HTTP requests (/health or /login) are sent after certChanged.
        final badPinTlsProxy = await LocalTlsReverseProxy.start(
          upstreamPort: monHttpB.port,
        );
        addTearDown(badPinTlsProxy.close);

        final sid = 'srv-cert-change';
        final cred = route.MonitorCredential(
          id: '$sid:mc',
          ownerServerId: sid,
          pwd: monTls.password,
        );
        final badPin = MonitorNode(
          id: '$sid:bad-pin',
          ownerServerId: sid,
          url: Uri.parse(badPinTlsProxy.url),
          credentialId: cred.id,
          certSha256: '0' * 64,
        );
        final goodPin = MonitorNode(
          id: '$sid:good-pin',
          ownerServerId: sid,
          url: Uri.parse(monTls.url),
          credentialId: cred.id,
          certSha256: monTls.certSha256,
        );
        // Single-route bad pin throws MonitorHttpErrType.certChanged explicitly
        // and aborts during TLS verification before sending any HTTP request.
        const onlySid = 'srv-cert-change-only';
        final onlyCred = route.MonitorCredential(
          id: '$onlySid:mc',
          ownerServerId: onlySid,
          pwd: monHttpB.password,
        );
        final onlyBadPin = MonitorNode(
          id: '$onlySid:bad-pin',
          ownerServerId: onlySid,
          url: Uri.parse(badPinTlsProxy.url),
          credentialId: onlyCred.id,
          certSha256: '0' * 64,
        );
        final badOnlySpi = Spi(
          id: onlySid,
          name: 'cert-only-bad',
          routes: [ServerRoute(nodeId: onlyBadPin.id)],
        );
        Stores.server.saveWithOwned(
          badOnlySpi,
          credentials: [onlyCred],
          nodes: [onlyBadPin],
        );
        await expectLater(
          RouteDialService.acquireMonitor(badOnlySpi),
          throwsA(
            isA<MonitorHttpErr>().having(
              (e) => e.type,
              'type',
              MonitorHttpErrType.certChanged,
            ),
          ),
        );
        expect(badPinTlsProxy.requestsForwarded, 0);

        final spi = Spi(
          id: sid,
          name: 'cert-failover',
          routes: [
            ServerRoute(nodeId: badPin.id),
            ServerRoute(nodeId: goodPin.id),
          ],
        );
        Stores.server.saveWithOwned(
          spi,
          credentials: [cred],
          nodes: [badPin, goodPin],
        );

        final lease = await RouteDialService.acquireMonitor(spi);
        try {
          expect(lease.destination.id, goodPin.id);
          expect((await lease.client.metrics()).serverName, 'mon-tls');
        } finally {
          lease.release();
        }
        expect(badPinTlsProxy.requestsForwarded, 0);
      });

      test('first-contact user decline stops immediately without trying later routes', () async {
        final sid = 'srv-fc-decline';
        final cred = route.SshCredential(
          id: '$sid:c',
          ownerServerId: sid,
          user: sshdA.user,
          keyIds: const ['k1'],
        );
        final n1 = SshNode(
          id: '$sid:n1',
          ownerServerId: sid,
          host: '127.0.0.1',
          port: sshdA.port,
          credentialId: cred.id,
        );
        final n2 = SshNode(
          id: '$sid:n2',
          ownerServerId: sid,
          host: '127.0.0.1',
          port: sshdB.port,
          credentialId: cred.id,
        );
        final spi = Spi(
          id: sid,
          name: 'fc-decline',
          routes: [ServerRoute(nodeId: n1.id), ServerRoute(nodeId: n2.id)],
        );
        Stores.server.saveWithOwned(spi, credentials: [cred], nodes: [n1, n2]);

        var prompts = 0;
        await expectLater(
          RouteDialService.dialSsh(
            spi,
            mode: DialMode.sequential,
            onHostKeyPrompt: (_) async {
              prompts++;
              return false;
            },
          ),
          throwsA(isA<SSHHostkeyRejected>()),
        );
        expect(prompts, 1);
        expect(sshdB.authEntryCount, 0);
        expect(sshdB.authAttemptCount, 0);
      });

      test('auth failure excludes remaining routes sharing the same credential (SSH and Monitor)', () async {
        // SSH: wrong key -> route 1 fails auth, route 2 sharing cred is excluded (0 auth attempts on sshdB).
        final wrongSshd = await EphemeralSshd.start();
        addTearDown(wrongSshd.stop);
        Stores.key.put(
          PrivateKeyInfo(
            id: 'k-wrong',
            name: 'wrong-key',
            key: wrongSshd.clientPrivateKeyPem,
          ),
        );

        final sid = 'srv-ssh-auth-excl';
        final sharedCred = route.SshCredential(
          id: '$sid:c',
          ownerServerId: sid,
          user: sshdA.user,
          keyIds: const ['k-wrong'],
        );
        final n1 = SshNode(
          id: '$sid:n1',
          ownerServerId: sid,
          host: '127.0.0.1',
          port: sshdA.port,
          credentialId: sharedCred.id,
        );
        final n2 = SshNode(
          id: '$sid:n2',
          ownerServerId: sid,
          host: '127.0.0.1',
          port: sshdB.port,
          credentialId: sharedCred.id,
        );
        final spi = Spi(
          id: sid,
          name: 'ssh-auth-excl',
          routes: [ServerRoute(nodeId: n1.id), ServerRoute(nodeId: n2.id)],
        );
        Stores.server.saveWithOwned(
          spi,
          credentials: [sharedCred],
          nodes: [n1, n2],
        );
        pinHostKey(n1.id, sshdA);
        pinHostKey(n2.id, sshdB);

        await expectLater(
          RouteDialService.dialSsh(spi, mode: DialMode.sequential),
          throwsA(anyOf(isA<SSHAuthFailError>(), isA<SSHErr>())),
        );
        await waitUntilCondition(
          () => sshdA.authAttemptCount > 0,
          timeout: const Duration(seconds: 3),
        );
        expect(sshdA.authAttemptCount, greaterThan(0));
        expect(sshdB.authEntryCount, 0);
        expect(sshdB.authAttemptCount, 0);

        // Monitor: wrong password on route 1 excludes route 2 sharing the same MonitorCredential.
        final monProxy2 = await FaultTcpProxy.start(
          monHttpB.port,
          inspectHttp: true,
        );
        addTearDown(monProxy2.close);
        final mSid = 'srv-mon-auth-excl';
        final mCred = route.MonitorCredential(
          id: '$mSid:mc',
          ownerServerId: mSid,
          pwd: 'definitely-wrong-password',
        );
        final m1 = MonitorNode(
          id: '$mSid:m1',
          ownerServerId: mSid,
          url: Uri.parse(monHttpA.url),
          credentialId: mCred.id,
        );
        final m2 = MonitorNode(
          id: '$mSid:m2',
          ownerServerId: mSid,
          url: Uri.parse('http://127.0.0.1:${monProxy2.port}'),
          credentialId: mCred.id,
        );
        final mSpi = Spi(
          id: mSid,
          name: 'mon-auth-excl',
          routes: [ServerRoute(nodeId: m1.id), ServerRoute(nodeId: m2.id)],
        );
        Stores.server.saveWithOwned(
          mSpi,
          credentials: [mCred],
          nodes: [m1, m2],
        );

        await expectLater(
          RouteDialService.acquireMonitor(mSpi, mode: DialMode.sequential),
          throwsA(
            isA<MonitorHttpErr>().having(
              (e) => e.type,
              'type',
              anyOf(MonitorHttpErrType.auth, MonitorHttpErrType.loginFailed),
            ),
          ),
        );
        expect(monProxy2.countHttpPath('/api/v1/login'), 0);
      });

      test('proxy denial (SOCKS5 auth failure and HTTP 407) excludes candidates through bad proxy and fails over', () async {
        final badS5 = saveProxy(
          id: 'p-bad-s5',
          type: ProxyType.socks5,
          port: socks5Auth.port,
          user: 's5u',
          pwd: 'wrong-password',
        );
        final goodHttp = saveProxy(
          id: 'p-good-http',
          type: ProxyType.http,
          port: httpBasic.port,
          user: 'hu',
          pwd: 'hp',
        );

        final sid = 'srv-proxy-failover';
        final cred = route.SshCredential(
          id: '$sid:c',
          ownerServerId: sid,
          user: sshdA.user,
          keyIds: const ['k1'],
        );
        final r1 = SshNode(
          id: '$sid:r1',
          ownerServerId: sid,
          host: '127.0.0.1',
          port: sshdA.port,
          credentialId: cred.id,
          via: badS5.id,
        );
        final r2 = SshNode(
          id: '$sid:r2',
          ownerServerId: sid,
          host: 'localhost',
          port: sshdB.port,
          credentialId: cred.id,
          via: badS5.id,
        );
        final r3 = SshNode(
          id: '$sid:r3',
          ownerServerId: sid,
          host: '127.0.0.1',
          port: sshdA.port,
          credentialId: cred.id,
          via: goodHttp.id,
        );
        final spi = Spi(
          id: sid,
          name: 'proxy-denial',
          routes: [
            ServerRoute(nodeId: r1.id),
            ServerRoute(nodeId: r2.id),
            ServerRoute(nodeId: r3.id),
          ],
        );
        Stores.server.saveWithOwned(
          spi,
          credentials: [cred],
          nodes: [r1, r2, r3],
        );
        pinHostKey(r1.id, sshdA);
        pinHostKey(r2.id, sshdB);
        pinHostKey(r3.id, sshdA);

        final conn = await RouteDialService.dialSsh(spi, mode: DialMode.sequential);
        try {
          expect(conn.destination.id, r3.id);
        } finally {
          conn.client.close();
        }
        // badS5 was tried ONCE (r1), then excluded so r2 was skipped completely.
        expect(socks5Auth.authFailures, 1);
        expect(httpBasic.connectionsHandled, 1);

        // HTTP CONNECT 407 proxy denial excludes remaining candidates through badHttp.
        socks5Auth.resetCounters();
        httpBasic.resetCounters();
        final badHttp = saveProxy(
          id: 'p-bad-http',
          type: ProxyType.http,
          port: httpBasic.port,
          user: 'hu',
          pwd: 'wrong-http-pass',
        );
        final goodS5 = saveProxy(
          id: 'p-good-s5',
          type: ProxyType.socks5,
          port: socks5Auth.port,
          user: 's5u',
          pwd: 's5p',
        );
        final sidH = 'srv-http-proxy-failover';
        final credH = route.SshCredential(
          id: '$sidH:c',
          ownerServerId: sidH,
          user: sshdA.user,
          keyIds: const ['k1'],
        );
        final h1 = SshNode(
          id: '$sidH:h1',
          ownerServerId: sidH,
          host: '127.0.0.1',
          port: sshdA.port,
          credentialId: credH.id,
          via: badHttp.id,
        );
        final h2 = SshNode(
          id: '$sidH:h2',
          ownerServerId: sidH,
          host: 'localhost',
          port: sshdB.port,
          credentialId: credH.id,
          via: badHttp.id,
        );
        final h3 = SshNode(
          id: '$sidH:h3',
          ownerServerId: sidH,
          host: '127.0.0.1',
          port: sshdA.port,
          credentialId: credH.id,
          via: goodS5.id,
        );
        final spiH = Spi(
          id: sidH,
          name: 'http-proxy-denial',
          routes: [
            ServerRoute(nodeId: h1.id),
            ServerRoute(nodeId: h2.id),
            ServerRoute(nodeId: h3.id),
          ],
        );
        Stores.server.saveWithOwned(
          spiH,
          credentials: [credH],
          nodes: [h1, h2, h3],
        );
        pinHostKey(h1.id, sshdA);
        pinHostKey(h2.id, sshdB);
        pinHostKey(h3.id, sshdA);

        final connH = await RouteDialService.dialSsh(
          spiH,
          mode: DialMode.sequential,
        );
        try {
          expect(connH.destination.id, h3.id);
        } finally {
          connH.client.close();
        }
        // badHttp was tried ONCE (h1 -> 407), then excluded so h2 was skipped.
        expect(httpBasic.authFailures, 1);
        expect(socks5Auth.connectionsHandled, 1);

        // HTTP CONNECT 403 Forbidden proxy denial also excludes remaining candidates through badHttp403.
        socks5Auth.resetCounters();
        final forbiddenProxy = await LocalForwardingProxy.startHttpConnect(
          rejectAllWithStatus: 403,
        );
        addTearDown(forbiddenProxy.close);
        final badHttp403 = saveProxy(
          id: 'p-bad-http-403',
          type: ProxyType.http,
          port: forbiddenProxy.port,
        );
        const sid403 = 'srv-http-403-failover';
        final cred403 = route.SshCredential(
          id: '$sid403:c',
          ownerServerId: sid403,
          user: sshdA.user,
          keyIds: const ['k1'],
        );
        final f1 = SshNode(
          id: '$sid403:f1',
          ownerServerId: sid403,
          host: '127.0.0.1',
          port: sshdA.port,
          credentialId: cred403.id,
          via: badHttp403.id,
        );
        final f2 = SshNode(
          id: '$sid403:f2',
          ownerServerId: sid403,
          host: 'localhost',
          port: sshdB.port,
          credentialId: cred403.id,
          via: badHttp403.id,
        );
        final f3 = SshNode(
          id: '$sid403:f3',
          ownerServerId: sid403,
          host: '127.0.0.1',
          port: sshdA.port,
          credentialId: cred403.id,
          via: goodS5.id,
        );
        final spi403 = Spi(
          id: sid403,
          name: 'http-403-denial',
          routes: [
            ServerRoute(nodeId: f1.id),
            ServerRoute(nodeId: f2.id),
            ServerRoute(nodeId: f3.id),
          ],
        );
        Stores.server.saveWithOwned(
          spi403,
          credentials: [cred403],
          nodes: [f1, f2, f3],
        );
        pinHostKey(f1.id, sshdA);
        pinHostKey(f2.id, sshdB);
        pinHostKey(f3.id, sshdA);

        final conn403 = await RouteDialService.dialSsh(
          spi403,
          mode: DialMode.sequential,
        );
        try {
          expect(conn403.destination.id, f3.id);
        } finally {
          conn403.client.close();
        }
        expect(forbiddenProxy.authFailures, 1);
        expect(socks5Auth.connectionsHandled, 1);
      });

      test('disabled routes are skipped, and all-candidates-failed returns typed per-candidate RouteDialException', () async {
        // 1. ServerRoute(enabled: false) is completely skipped during dialing.
        final disabledProxy = await FaultTcpProxy.start(sshdB.port);
        addTearDown(disabledProxy.close);
        const sidDis = 'srv-disabled-route';
        final credDis = route.SshCredential(
          id: '$sidDis:c',
          ownerServerId: sidDis,
          user: sshdA.user,
          keyIds: const ['k1'],
        );
        final nDisabled = SshNode(
          id: '$sidDis:dis',
          ownerServerId: sidDis,
          host: '127.0.0.1',
          port: disabledProxy.port,
          credentialId: credDis.id,
        );
        final nEnabled = SshNode(
          id: '$sidDis:en',
          ownerServerId: sidDis,
          host: '127.0.0.1',
          port: sshdA.port,
          credentialId: credDis.id,
        );
        final spiDis = Spi(
          id: sidDis,
          name: 'disabled-route',
          routes: [
            ServerRoute(nodeId: nDisabled.id, enabled: false),
            ServerRoute(nodeId: nEnabled.id, enabled: true),
          ],
        );
        Stores.server.saveWithOwned(
          spiDis,
          credentials: [credDis],
          nodes: [nDisabled, nEnabled],
        );
        pinHostKey(nDisabled.id, sshdB);
        pinHostKey(nEnabled.id, sshdA);

        final connDis = await RouteDialService.dialSsh(
          spiDis,
          mode: DialMode.sequential,
        );
        try {
          expect(connDis.destination.id, nEnabled.id);
        } finally {
          connDis.client.close();
        }
        expect(disabledProxy.accepted, 0);

        // 2. All candidates failing returns RouteDialException with typed per-candidate failures.
        final badS5 = saveProxy(
          id: 'p-allfail-s5',
          type: ProxyType.socks5,
          port: socks5Auth.port,
          user: 's5u',
          pwd: 'bad-password',
        );
        const sidFail = 'srv-all-fail';
        final credFail = route.SshCredential(
          id: '$sidFail:c',
          ownerServerId: sidFail,
          user: sshdA.user,
          keyIds: const ['k1'],
        );
        final rUnreach = SshNode(
          id: '$sidFail:unreach',
          ownerServerId: sidFail,
          host: '127.0.0.1',
          port: closedPort,
          credentialId: credFail.id,
        );
        final rMismatch = SshNode(
          id: '$sidFail:mismatch',
          ownerServerId: sidFail,
          host: '127.0.0.1',
          port: sshdB.port,
          credentialId: credFail.id,
        );
        final rProxyDeny = SshNode(
          id: '$sidFail:proxy',
          ownerServerId: sidFail,
          host: '127.0.0.1',
          port: sshdA.port,
          credentialId: credFail.id,
          via: badS5.id,
        );
        final spiFail = Spi(
          id: sidFail,
          name: 'all-fail-typed',
          routes: [
            ServerRoute(nodeId: rUnreach.id),
            ServerRoute(nodeId: rMismatch.id),
            ServerRoute(nodeId: rProxyDeny.id),
          ],
        );
        Stores.server.saveWithOwned(
          spiFail,
          credentials: [credFail],
          nodes: [rUnreach, rMismatch, rProxyDeny],
        );
        pinHostKey(rMismatch.id, sshdA); // mismatched pin for sshdB
        pinHostKey(rProxyDeny.id, sshdA);

        RouteDialException? dialEx;
        try {
          await RouteDialService.dialSpi(
            spiFail,
            mode: DialMode.sequential,
            unattended: NonInteractiveSsh(),
            returnHostKeyMismatchDirectly: true,
          );
        } on RouteDialException catch (e) {
          dialEx = e;
        }
        expect(dialEx, isNotNull);
        expect(dialEx!.failures, hasLength(3));
        expect(dialEx.failures[0].route.nodeId, rUnreach.id);
        expect(dialEx.failures[0].failureClass, DialFailureClass.unreachable);
        expect(dialEx.failures[1].route.nodeId, rMismatch.id);
        expect(
          dialEx.failures[1].failureClass,
          DialFailureClass.verificationMismatch,
        );
        expect(dialEx.failures[2].route.nodeId, rProxyDeny.id);
        expect(dialEx.failures[2].failingNodeId, badS5.id);
        expect(dialEx.failures[2].failureClass, DialFailureClass.proxyDenial);
      });

      test('Monitor TLS unpinned cert raises certUnconfirmed; remote plain HTTP requires allowInsecure', () async {
        // 1. Self-signed HTTPS Monitor with no certSha256 and allowInsecure=false -> certUnconfirmed.
        final unpinned = seedMonitorServer(
          id: 'mon-tls-unpinned',
          name: 'mon-tls-unpinned',
          url: monTls.url,
          pwd: monTls.password,
          allowInsecure: false,
        );
        MonitorHttpErr? certErr;
        try {
          await RouteDialService.acquireMonitor(unpinned);
        } on MonitorHttpErr catch (e) {
          certErr = e;
        }
        expect(certErr, isNotNull);
        expect(certErr!.type, MonitorHttpErrType.certUnconfirmed);
        expect(certErr.cert, isNotNull);
        expect(certErr.cert!.fingerprint, monTls.certSha256);

        // 2. Even with allowInsecure=true, self-signed HTTPS still enforces cert pinning
        //    (allowInsecure only permits plaintext HTTP to non-loopback remotes).
        final tlsWithAllowInsecure = seedMonitorServer(
          id: 'mon-tls-allow-insecure',
          name: 'mon-tls-allow-insecure',
          url: monTls.url,
          pwd: monTls.password,
          allowInsecure: true,
        );
        await expectLater(
          RouteDialService.acquireMonitor(tlsWithAllowInsecure),
          throwsA(
            isA<MonitorHttpErr>().having(
              (e) => e.type,
              'type',
              MonitorHttpErrType.certUnconfirmed,
            ),
          ),
        );

        // 3. Plain HTTP to a non-loopback endpoint is refused client-side when
        //    allowInsecure=false (zero traffic forwarded through proxy), whereas
        //    allowInsecure=true dials over plain HTTP through a local rewriting
        //    SOCKS5 proxy to monHttpA (no external network traffic).
        final rewriteSocks = await LocalForwardingProxy.startSocks5(
          requiredUser: 's5u',
          requiredPwd: 's5p',
          targetRewrites: {
            '192.0.2.1:3770': (host: '127.0.0.1', port: monHttpA.port),
          },
        );
        addTearDown(rewriteSocks.close);
        final s5 = saveProxy(
          id: 'p-http-allow-insec',
          type: ProxyType.socks5,
          port: rewriteSocks.port,
          user: 's5u',
          pwd: 's5p',
        );
        final remotePlainBlocked = seedMonitorServer(
          id: 'mon-remote-plain-blocked',
          name: 'mon-remote-plain-blocked',
          url: 'http://192.0.2.1:3770',
          pwd: monHttpA.password,
          allowInsecure: false,
          via: s5.id,
        );
        await expectLater(
          RouteDialService.acquireMonitor(
            remotePlainBlocked,
            timeout: const Duration(seconds: 2),
          ),
          throwsA(
            isA<MonitorHttpErr>().having(
              (e) => e.type,
              'type',
              MonitorHttpErrType.net,
            ),
          ),
        );
        expect(rewriteSocks.connectionsHandled, 0);

        final remotePlainAllowed = seedMonitorServer(
          id: 'mon-remote-plain-allowed',
          name: 'mon-remote-plain-allowed',
          url: 'http://192.0.2.1:3770',
          pwd: monHttpA.password,
          allowInsecure: true,
          via: s5.id,
        );
        final plainLease = await RouteDialService.acquireMonitor(
          remotePlainAllowed,
          timeout: const Duration(seconds: 5),
        );
        try {
          expect((await plainLease.client.metrics()).serverName, 'mon-a');
        } finally {
          plainLease.release();
        }
        expect(rewriteSocks.connectionsHandled, greaterThan(0));
      });

      test('user decisions (unattended locked key SshInteractionRequired & in-flight DialCancel) stop without fallback', () async {
        // 1. Unattended dial hitting a passphrase-protected key triggers SshInteractionRequired
        //    and stops immediately without falling back to a healthy second route.
        final encPem = await generateEncryptedEd25519KeyPem('e2e-locked-pass');
        Stores.key.put(
          PrivateKeyInfo(id: 'k-locked', name: 'locked-key', key: encPem),
        );

        const sidLock = 'srv-locked-key';
        final lockedCred = route.SshCredential(
          id: '$sidLock:c-lock',
          ownerServerId: sidLock,
          user: sshdA.user,
          keyIds: const ['k-locked'],
        );
        final okCred = route.SshCredential(
          id: '$sidLock:c-ok',
          ownerServerId: sidLock,
          user: sshdB.user,
          keyIds: const ['k1'],
        );
        final rLocked = SshNode(
          id: '$sidLock:r1',
          ownerServerId: sidLock,
          host: '127.0.0.1',
          port: sshdA.port,
          credentialId: lockedCred.id,
        );
        final rFallback = SshNode(
          id: '$sidLock:r2',
          ownerServerId: sidLock,
          host: '127.0.0.1',
          port: sshdB.port,
          credentialId: okCred.id,
        );
        final spiLock = Spi(
          id: sidLock,
          name: 'locked-key',
          routes: [
            ServerRoute(nodeId: rLocked.id),
            ServerRoute(nodeId: rFallback.id),
          ],
        );
        Stores.server.saveWithOwned(
          spiLock,
          credentials: [lockedCred, okCred],
          nodes: [rLocked, rFallback],
        );
        pinHostKey(rLocked.id, sshdA);
        pinHostKey(rFallback.id, sshdB);

        final gate = NonInteractiveSsh();
        await expectLater(
          RouteDialService.dialSsh(
            spiLock,
            mode: DialMode.sequential,
            unattended: gate,
          ),
          throwsA(isA<SshInteractionRequired>()),
        );
        expect(gate.needsUser, isTrue);
        expect(sshdB.authEntryCount, 0);
        expect(sshdB.authAttemptCount, 0);

        // 2. Cancelling an in-flight dial via DialCancel stops immediately without trying route 2.
        final blackholeCancelProxy = await FaultTcpProxy.start(sshdA.port);
        addTearDown(blackholeCancelProxy.close);
        blackholeCancelProxy.setMode(FaultProxyMode.blackhole);

        const sidCancel = 'srv-dial-cancel';
        final cancelCred = route.SshCredential(
          id: '$sidCancel:c',
          ownerServerId: sidCancel,
          user: sshdA.user,
          keyIds: const ['k1'],
        );
        final c1 = SshNode(
          id: '$sidCancel:c1',
          ownerServerId: sidCancel,
          host: '127.0.0.1',
          port: blackholeCancelProxy.port,
          credentialId: cancelCred.id,
        );
        final c2 = SshNode(
          id: '$sidCancel:c2',
          ownerServerId: sidCancel,
          host: '127.0.0.1',
          port: sshdB.port,
          credentialId: cancelCred.id,
        );
        final spiCancel = Spi(
          id: sidCancel,
          name: 'dial-cancel',
          routes: [ServerRoute(nodeId: c1.id), ServerRoute(nodeId: c2.id)],
        );
        Stores.server.saveWithOwned(
          spiCancel,
          credentials: [cancelCred],
          nodes: [c1, c2],
        );
        pinHostKey(c1.id, sshdA);
        pinHostKey(c2.id, sshdB);

        final cancelToken = DialCancel();
        var dialCompletedEarly = false;
        final dialFuture = RouteDialService.dialSpi(
          spiCancel,
          mode: DialMode.sequential,
          cancel: cancelToken,
        );
        final expectDialCancelled = expectLater(
          dialFuture,
          throwsA(
            isA<RouteDialException>()
                .having((e) => e.failures, 'failures', hasLength(1))
                .having(
                  (e) => e.failures.single.failureClass,
                  'failureClass',
                  DialFailureClass.userDecision,
                )
                .having(
                  (e) => e.primaryError,
                  'primaryError',
                  isA<DialCancelledException>(),
                ),
          ),
        );
        unawaited(
          dialFuture.then(
            (_) => dialCompletedEarly = true,
            onError: (_) => dialCompletedEarly = true,
          ),
        );
        await waitUntilCondition(
          () => blackholeCancelProxy.accepted > 0 || dialCompletedEarly,
          timeout: const Duration(seconds: 3),
        );
        expect(
          dialCompletedEarly,
          isFalse,
          reason: 'dial completed unexpectedly before cancel',
        );
        cancelToken.cancel();
        await expectDialCancelled;
        expect(sshdB.authEntryCount, 0);
        expect(sshdB.authAttemptCount, 0);
      });

      test('post-login Monitor 401 re-authenticates in place and 403 insecure_transport stays with operation without route failover', () async {
        var loginCalls = 0;
        var execCalls = 0;
        final execAuthHeaders = <String?>[];
        final stubMonitor = await HttpServer.bind(
          InternetAddress.loopbackIPv4,
          0,
        );
        stubMonitor.listen((req) async {
          if (req.uri.path == '/api/v1/health') {
            req.response
              ..headers.contentType = ContentType.json
              ..write(
                jsonEncode({
                  'status': 'ok',
                  'protocol': 2,
                  'min_client_protocol': 1,
                }),
              );
            await req.response.close();
          } else if (req.uri.path == '/api/v1/login') {
            loginCalls++;
            req.response
              ..headers.contentType = ContentType.json
              ..write(jsonEncode({'token': 'tok-$loginCalls'}));
            await req.response.close();
          } else if (req.uri.path == '/api/v1/exec') {
            execCalls++;
            execAuthHeaders.add(req.headers.value(HttpHeaders.authorizationHeader));
            if (execCalls == 1) {
              // Expired token -> MonitorHttpClient must re-login and retry in place.
              req.response.statusCode = 401;
              req.response.headers.contentType = ContentType.json;
              req.response.write(jsonEncode({'error': 'unauthorized'}));
            } else if (execCalls == 2) {
              req.response.statusCode = 200;
              req.response.headers.contentType = ContentType.json;
              req.response.write(
                jsonEncode({
                  'exit_code': 0,
                  'stdout': 'reauthed-ok\n',
                  'stderr': '',
                }),
              );
            } else {
              // Post-login 403 insecure_transport must stay with the operation,
              // never invalidating the lease or failing over to the backup SSH route.
              req.response.statusCode = 403;
              req.response.headers.contentType = ContentType.json;
              req.response.write(
                jsonEncode({
                  'error': 'forbidden',
                  'message': 'insecure_transport',
                }),
              );
            }
            await req.response.close();
          } else {
            req.response.statusCode = 404;
            await req.response.close();
          }
        });
        addTearDown(() => stubMonitor.close(force: true));

        const sid = 'srv-mon-postlogin';
        final monCred = route.MonitorCredential(
          id: '$sid:mc',
          ownerServerId: sid,
          pwd: 'stub-pass',
        );
        final sshCred = route.SshCredential(
          id: '$sid:sc',
          ownerServerId: sid,
          user: sshdA.user,
          keyIds: const ['k1'],
        );
        final monNode = MonitorNode(
          id: '$sid:mon',
          ownerServerId: sid,
          url: Uri.parse('http://127.0.0.1:${stubMonitor.port}'),
          credentialId: monCred.id,
        );
        final sshBackup = SshNode(
          id: '$sid:ssh',
          ownerServerId: sid,
          host: '127.0.0.1',
          port: sshdA.port,
          credentialId: sshCred.id,
        );
        final spi = Spi(
          id: sid,
          name: 'mon-postlogin',
          routes: [
            ServerRoute(nodeId: monNode.id),
            ServerRoute(nodeId: sshBackup.id),
          ],
        );
        Stores.server.saveWithOwned(
          spi,
          credentials: [monCred, sshCred],
          nodes: [monNode, sshBackup],
        );
        pinHostKey(sshBackup.id, sshdA);

        final holder = RouteMonitorHolder(
          (c) => RouteDialService.acquireMonitor(spi, cancel: c),
        );
        addTearDown(holder.release);

        Future<String> runViaTransportFailover(String cmd) async {
          final outcome = await tryServerTransports<String>(
            const [ServerTransport.monitorHttp, ServerTransport.ssh],
            logContext: 'post-login-test',
            shouldFallback: (err) =>
                !isTransportFailoverBlocked(err) &&
                RouteDialService.isMonitorTransportError(err),
            run: (transport, {required hasNext}) async {
              if (transport == ServerTransport.monitorHttp) {
                return holder.run((c) async => (await c.exec(cmd)).stdout.trim());
              }
              return runSshEcho(spi, 'ssh-fallback');
            },
          );
          return outcome.value;
        }

        // 1. 401 triggers transparent re-login (tok-1 -> tok-2) and succeeds on Monitor.
        expect(await runViaTransportFailover('echo reauthed-ok'), 'reauthed-ok');
        expect(loginCalls, 2);
        expect(execAuthHeaders, ['Bearer tok-1', 'Bearer tok-2']);
        expect(holder.currentLease?.isAlive, isTrue);
        expect(sshdA.authEntryCount, 0);
        expect(sshdA.authAttemptCount, 0);

        // 2. 403 insecure_transport stays with the operation: lease stays alive,
        //    tryServerTransports does NOT fail over to SSH.
        await expectLater(
          runViaTransportFailover('echo blocked'),
          throwsA(
            isA<MonitorHttpErr>().having(
              (e) => e.type,
              'type',
              MonitorHttpErrType.notGranted,
            ),
          ),
        );
        expect(holder.currentLease?.isAlive, isTrue);
        expect(sshdA.authEntryCount, 0);
        expect(sshdA.authAttemptCount, 0);
      });

      test('concurrent server invalidation during in-flight dial throws ServerChangedConcurrently without fallback', () async {
        final blackholeSshProxy = await FaultTcpProxy.start(sshdA.port);
        addTearDown(blackholeSshProxy.close);
        final monProxy = await FaultTcpProxy.start(
          monHttpA.port,
          inspectHttp: true,
        );
        addTearDown(monProxy.close);
        blackholeSshProxy.setMode(FaultProxyMode.blackhole);

        const sid = 'srv-concurrent-edit';
        final sshCred = route.SshCredential(
          id: '$sid:sc',
          ownerServerId: sid,
          user: sshdA.user,
          keyIds: const ['k1'],
        );
        final monCred = route.MonitorCredential(
          id: '$sid:mc',
          ownerServerId: sid,
          pwd: monHttpA.password,
        );
        final sshNode = SshNode(
          id: '$sid:ssh',
          ownerServerId: sid,
          host: '127.0.0.1',
          port: blackholeSshProxy.port,
          credentialId: sshCred.id,
        );
        final monNode = MonitorNode(
          id: '$sid:mon',
          ownerServerId: sid,
          url: Uri.parse('http://127.0.0.1:${monProxy.port}'),
          credentialId: monCred.id,
        );
        final spi = Spi(
          id: sid,
          name: 'concurrent-edit',
          routes: [
            ServerRoute(nodeId: sshNode.id),
            ServerRoute(nodeId: monNode.id),
          ],
        );
        Stores.server.saveWithOwned(
          spi,
          credentials: [sshCred, monCred],
          nodes: [sshNode, monNode],
        );
        pinHostKey(sshNode.id, sshdA);

        final container = ProviderContainer();
        addTearDown(container.dispose);
        container.read(serversProvider);
        final notifier = container.read(serverProvider(sid).notifier);

        var pendingCompletedEarly = false;
        final pending = notifier.ensureExec();
        final expectConcurrentChange = expectLater(
          pending,
          throwsA(isA<ServerChangedConcurrently>()),
        );
        unawaited(
          pending.then(
            (_) => pendingCompletedEarly = true,
            onError: (_) => pendingCompletedEarly = true,
          ),
        );
        await waitUntilCondition(
          () => blackholeSshProxy.accepted > 0 || pendingCompletedEarly,
          timeout: const Duration(seconds: 3),
        );
        expect(
          pendingCompletedEarly,
          isFalse,
          reason: 'ensureExec completed unexpectedly before closeConnection',
        );
        // Supersede the in-flight dial deterministically, then unblock the blackholed socket.
        notifier.closeConnection();
        blackholeSshProxy.setMode(FaultProxyMode.refuse);

        await expectConcurrentChange;
        expect(monProxy.countHttpPath('/api/v1/login'), 0);
      });

      test('pending reference fails closed and never falls back past the pending route', () async {
        final sid = 'srv-pending';
        final cred = route.SshCredential(
          id: '$sid:c',
          ownerServerId: sid,
          user: sshdA.user,
          keyIds: const ['k1'],
        );
        final pendingNode = SshNode(
          id: '$sid:pending',
          ownerServerId: sid,
          host: '127.0.0.1',
          port: sshdA.port,
          credentialId: cred.id,
        );
        final fallbackNode = SshNode(
          id: '$sid:fallback',
          ownerServerId: sid,
          host: '127.0.0.1',
          port: sshdB.port,
          credentialId: cred.id,
        );
        final spi = Spi(
          id: sid,
          name: 'pending-fail-closed',
          routes: [
            ServerRoute(nodeId: pendingNode.id),
            ServerRoute(nodeId: fallbackNode.id),
          ],
        );
        Stores.server.saveWithOwned(
          spi,
          credentials: [cred],
          nodes: [pendingNode, fallbackNode],
        );
        PendingRefs.setNodeVia(Stores.node.db, pendingNode.id, 'missing-hop');
        pinHostKey(fallbackNode.id, sshdB);

        await expectLater(
          RouteDialService.dialSsh(spi, mode: DialMode.sequential),
          throwsA(
            isA<SSHErr>().having((e) => e.retryable, 'retryable', isFalse),
          ),
        );
        expect(sshdA.authEntryCount, 0);
        expect(sshdA.authAttemptCount, 0);
        expect(sshdB.authEntryCount, 0);
        expect(sshdB.authAttemptCount, 0);
      });
    });

    // =========================================================================
    // 4. Transport & protocol specifics
    // =========================================================================
    group('4. Transport & protocol specifics', () {
      test('Monitor /api/v1/stream/ws true half-close delivers response written AFTER client EOF', () async {
        final relayMon = seedMonitorServer(
          id: 'mon-hc',
          name: 'mon-hc',
          url: monHttpA.url,
          pwd: monHttpA.password,
        );
        final monNode = Stores.node.fetchOne(relayMon.routes.first.nodeId)!;
        final ctx = RouteDialContext(
          spi: relayMon,
          nodesById: {monNode.id: monNode},
          credentialsById: {
            for (final c in Stores.credential.fetch()) c.id: c,
          },
          timeout: const Duration(seconds: 8),
        );
        final cancel = DialCancel();
        final transport = await const MonitorHopDialer().open(
          monNode,
          next: DialTarget(host: '127.0.0.1', port: halfCloseServer.port),
          context: ctx,
          cancel: cancel,
        );
        try {
          expect(transport.halfClose, isTrue);
          const payload = 'hello-before-eof-2146';
          transport.sink.add(utf8.encode(payload));
          await transport.flush();
          // Send half-close (EOF) while keeping read side open.
          await transport.closeWrite();

          final replyBytes = BytesBuilder(copy: false);
          await for (final chunk in transport.stream.timeout(
            const Duration(seconds: 5),
          )) {
            replyBytes.add(chunk);
          }
          expect(utf8.decode(replyBytes.takeBytes()), 'AFTER-EOF:$payload');
          expect(halfCloseServer.completedRequests, greaterThan(0));
        } finally {
          transport.destroy();
        }
      });

      test('Monitor legacy relay without stream_half_close closes cleanly without sending eof frame', () async {
        final receivedTextFrames = <String>[];
        final wsClosed = Completer<void>();
        final legacyServer = await HttpServer.bind(
          InternetAddress.loopbackIPv4,
          0,
        );
        legacyServer.listen((req) async {
          if (req.uri.path == '/api/v1/health') {
            req.response
              ..headers.contentType = ContentType.json
              ..write(
                jsonEncode({
                  'status': 'ok',
                  'protocol': 2,
                  'min_client_protocol': 1,
                }),
              );
            await req.response.close();
          } else if (req.uri.path == '/api/v1/login') {
            req.response
              ..headers.contentType = ContentType.json
              ..write(jsonEncode({'token': 'legacy-e2e-token'}));
            await req.response.close();
          } else if (req.uri.path == '/api/v1/capabilities') {
            req.response
              ..headers.contentType = ContentType.json
              ..write(jsonEncode({'features': <String>[], 'access': <String, Object?>{}}));
            await req.response.close();
          } else if (req.uri.path == '/api/v1/ws-ticket') {
            req.response
              ..headers.contentType = ContentType.json
              ..write(jsonEncode({'ticket': 'legacy-ws-ticket'}));
            await req.response.close();
          } else if (req.uri.path == '/api/v1/stream/ws') {
            final ws = await WebSocketTransformer.upgrade(
              req,
              protocolSelector: (protos) => protos.first,
            );
            ws.listen(
              (msg) {
                if (msg is String) {
                  receivedTextFrames.add(msg);
                  final parsed = jsonDecode(msg) as Map<String, dynamic>;
                  if (parsed['type'] == 'open') {
                    ws.add(jsonEncode({'type': 'ready'}));
                  }
                } else if (msg is List<int>) {
                  // Echo binary payload back to prove stream works before close.
                  ws.add(msg);
                }
              },
              onDone: () {
                if (!wsClosed.isCompleted) wsClosed.complete();
              },
            );
          } else {
            req.response.statusCode = 404;
            await req.response.close();
          }
        });
        addTearDown(() => legacyServer.close(force: true));

        final legacyMon = seedMonitorServer(
          id: 'mon-legacy-hc',
          name: 'mon-legacy-hc',
          url: 'http://127.0.0.1:${legacyServer.port}',
          pwd: 'legacy-password',
        );
        final monNode = Stores.node.fetchOne(legacyMon.routes.first.nodeId)!;
        final ctx = RouteDialContext(
          spi: legacyMon,
          nodesById: {monNode.id: monNode},
          credentialsById: {
            for (final c in Stores.credential.fetch()) c.id: c,
          },
          timeout: const Duration(seconds: 8),
        );
        final transport = await const MonitorHopDialer().open(
          monNode,
          next: const DialTarget(host: '127.0.0.1', port: 22),
          context: ctx,
          cancel: DialCancel(),
        );
        try {
          expect(transport.halfClose, isFalse);
          transport.sink.add(utf8.encode('legacy-ping'));
          await transport.flush();
          final echoed = await transport.stream.first.timeout(
            const Duration(seconds: 5),
          );
          expect(utf8.decode(echoed), 'legacy-ping');

          // Legacy closeWrite closes both directions without emitting `eof`.
          await transport.closeWrite();
          await wsClosed.future.timeout(const Duration(seconds: 5));
          expect(receivedTextFrames, hasLength(1));
          final openFrame =
              jsonDecode(receivedTextFrames.single) as Map<String, dynamic>;
          expect(openFrame['type'], 'open');
          expect(openFrame.containsKey('halfClose'), isFalse);
        } finally {
          transport.destroy();
        }
      });

      test('CommandNode expands %h, %p, %r, %n, %j (empty), and %% tokens accurately', () async {
        final spi = seedSshServer(
          id: 'srv-tokens',
          name: 'MyServerName',
          host: '127.0.0.1',
          port: sshdA.port,
          user: sshdA.user,
          keyId: 'k1',
          proxyCommand: proxyCmdScript.commandTemplate(
            extraArgs: 'u=%r n=%n j=%j pct=%%',
          ),
        );
        expect(await runSshEcho(spi, 'tokens-ok'), 'tokens-ok');

        final calls = await proxyCmdScript.readLoggedInvocations();
        expect(calls, hasLength(1));
        expect(calls.single, [
          '127.0.0.1',
          '${sshdA.port}',
          'u=${sshdA.user}',
          'n=MyServerName',
          'j=',
          'pct=%',
        ]);
      });

      test('ControlMaster: direct jump reuses master without jump credentials; jump with via never uses ControlMaster', () async {
        // Direct jump node with NO credentials, only controlPath.
        final directMasterJump = seedSshServer(
          id: 'cm-jump-direct',
          name: 'cm-jump',
          host: '127.0.0.1',
          port: sshdA.port,
          user: sshdA.user,
          controlPath: controlMaster.controlPathTemplate,
        );
        final targetViaDirectMaster = seedSshServer(
          id: 'cm-target-1',
          name: 'cm-target-1',
          host: '127.0.0.1',
          port: sshdB.port,
          user: sshdB.user,
          keyId: 'k1',
          via: directMasterJump.routes.first.nodeId,
        );
        expect(
          await runSshEcho(targetViaDirectMaster, 'cm-reused-ok'),
          'cm-reused-ok',
        );

        // Jump node WITH a `via` proxy and the SAME controlPath (still no jump credentials):
        // must NOT use ControlMaster and therefore must fail to authenticate to jump.
        final s5 = saveProxy(
          id: 'p-cm-s5',
          type: ProxyType.socks5,
          port: socks5Auth.port,
          user: 's5u',
          pwd: 's5p',
        );
        final proxiedMasterJump = seedSshServer(
          id: 'cm-jump-proxied',
          name: 'cm-jump-proxied',
          host: '127.0.0.1',
          port: sshdA.port,
          user: sshdA.user,
          controlPath: controlMaster.controlPathTemplate,
          via: s5.id,
        );
        pinHostKey(proxiedMasterJump.routes.first.nodeId, sshdA);
        final targetViaProxiedMaster = seedSshServer(
          id: 'cm-target-2',
          name: 'cm-target-2',
          host: '127.0.0.1',
          port: sshdB.port,
          user: sshdB.user,
          keyId: 'k1',
          via: proxiedMasterJump.routes.first.nodeId,
        );
        await expectLater(
          runSshEcho(targetViaProxiedMaster, 'should-not-pass'),
          throwsA(anyOf(isA<SSHAuthFailError>(), isA<SSHErr>())),
        );
        expect(socks5Auth.connectionsHandled, greaterThan(0));
      });

      test('Mosh eligibility is allowed only on direct SshNode without via', () async {
        final directSsh = seedSshServer(
          id: 'srv-mosh-direct',
          name: 'mosh-direct',
          host: '127.0.0.1',
          port: sshdA.port,
          user: sshdA.user,
          keyId: 'k1',
        );
        final directConn = await RouteDialService.dialSsh(
          directSsh,
          onHostKeyPrompt: (_) async => true,
          onHostKeyAccepted: (_, _) {},
        );
        try {
          expect(directConn.canUseMosh, isTrue);
          expect(MoshShellBackend.forConnection(directConn).canUseMosh, isTrue);
        } finally {
          directConn.client.close();
        }

        final s5 = saveProxy(
          id: 'p-mosh-s5',
          type: ProxyType.socks5,
          port: socks5Auth.port,
          user: 's5u',
          pwd: 's5p',
        );
        final proxiedSsh = seedSshServer(
          id: 'srv-mosh-proxy',
          name: 'mosh-proxy',
          host: '127.0.0.1',
          port: sshdA.port,
          user: sshdA.user,
          keyId: 'k1',
          via: s5.id,
        );
        final proxiedConn = await RouteDialService.dialSsh(
          proxiedSsh,
          onHostKeyPrompt: (_) async => true,
          onHostKeyAccepted: (_, _) {},
        );
        try {
          expect(proxiedConn.canUseMosh, isFalse);
          expect(
            MoshShellBackend.forConnection(proxiedConn).canUseMosh,
            isFalse,
          );
        } finally {
          proxiedConn.client.close();
        }
      });

      test('HostCertificate trust works on direct SSH routes', () async {
        final ca = HostCertAuthority(
          publicKey: sshdCert.hostCertCaPublicLine!,
          hosts: '[127.0.0.1]:${sshdCert.port}',
        );
        final certSpi = seedSshServer(
          id: 'srv-host-cert',
          name: 'host-cert',
          host: '127.0.0.1',
          port: sshdCert.port,
          user: sshdCert.user,
          keyId: 'k1',
        );
        var prompts = 0;
        final out = await runSshEcho(
          certSpi,
          'host-cert-ok',
          hostCertAuthorities: [ca],
          onHostKeyPrompt: (_) async {
            prompts++;
            return false;
          },
        );
        expect(out, 'host-cert-ok');
        expect(prompts, 0);
      });

      test('RouteDialService.onNetworkChanged drops pooled Monitor lease and replans from top of Spi.routes', () async {
        final primaryProxy = await FaultTcpProxy.start(monHttpA.port);
        addTearDown(primaryProxy.close);
        primaryProxy.setMode(FaultProxyMode.refuse);

        final sid = 'srv-net-change';
        final cred = route.MonitorCredential(
          id: '$sid:mc',
          ownerServerId: sid,
          pwd: monHttpA.password,
        );
        final mPrimary = MonitorNode(
          id: '$sid:m-pri',
          ownerServerId: sid,
          url: Uri.parse('http://127.0.0.1:${primaryProxy.port}'),
          credentialId: cred.id,
        );
        final mBackup = MonitorNode(
          id: '$sid:m-bak',
          ownerServerId: sid,
          url: Uri.parse(monHttpB.url),
          credentialId: cred.id,
        );
        final spi = Spi(
          id: sid,
          name: 'net-change',
          routes: [
            ServerRoute(nodeId: mPrimary.id),
            ServerRoute(nodeId: mBackup.id),
          ],
        );
        Stores.server.saveWithOwned(
          spi,
          credentials: [cred],
          nodes: [mPrimary, mBackup],
        );

        // Initial acquire falls back to backup.
        final lease1 = await RouteDialService.acquireMonitor(spi);
        try {
          expect(lease1.destination.id, mBackup.id);
        } finally {
          lease1.release();
        }

        // Primary recovers, then network changes -> next acquire replans from top!
        primaryProxy.setMode(FaultProxyMode.pass);
        RouteDialService.onNetworkChanged();
        final lease2 = await RouteDialService.acquireMonitor(spi);
        try {
          expect(lease2.destination.id, mPrimary.id);
        } finally {
          lease2.release();
        }
      });
    });

    // =========================================================================
    // 5. End-to-end feature callers over routes
    // =========================================================================
    group('5. Feature callers over routes', () {
      test('ServerNotifier refresh & ensureExec + TerminalSession over multi-hop routes', () async {
        final s5 = saveProxy(
          id: 'p-caller-s5',
          type: ProxyType.socks5,
          port: socks5Auth.port,
          user: 's5u',
          pwd: 's5p',
        );
        final spi = seedSshServer(
          id: 'srv-caller',
          name: 'caller-proxy-ssh',
          host: '127.0.0.1',
          port: sshdA.port,
          user: sshdA.user,
          keyId: 'k1',
          via: s5.id,
        );
        pinHostKey(spi.routes.first.nodeId, sshdA);

        final container = ProviderContainer(
          overrides: [
            serversProvider.overrideWith(() => _FixedServersNotifier(spi)),
          ],
        );
        addTearDown(container.dispose);
        final notifier = container.read(serverProvider(spi.id).notifier);
        await notifier.refresh();
        final refreshed = container.read(serverProvider(spi.id));
        expect(refreshed.status.err, isNull);
        expect(refreshed.conn, ServerConn.finished);

        final exec = await notifier.ensureExec();
        final out = await exec.run('echo caller-exec-ok');
        expect(out.succeeded, isTrue);
        expect(out.stdout.trim(), 'caller-exec-ok');

        // Interactive TerminalSession over the proxied SSH route.
        final session = TerminalSession(source: ServerSource(spi));
        addTearDown(session.close);
        final backend = await session.connect();
        expect(backend, isA<SshShellBackend>());
        final shell = await backend.openShell(width: 80, height: 24);
        final output = StringBuffer();
        final sub = shell.stdout?.listen(
          (chunk) => output.write(utf8.decode(chunk, allowMalformed: true)),
        );
        try {
          // Wait briefly for the login shell to settle, then send command
          // (re-sending once if shell startup was still initializing).
          shell.write(utf8.encode("printf '%s_%s\\n' TERM ROUTE_E2E_OK\n"));
          final deadline = DateTime.now().add(const Duration(seconds: 15));
          var resent = false;
          while (DateTime.now().isBefore(deadline)) {
            if (output.toString().contains('TERM_ROUTE_E2E_OK')) break;
            await Future<void>.delayed(const Duration(milliseconds: 150));
            if (!resent &&
                DateTime.now().isAfter(
                  deadline.subtract(const Duration(seconds: 11)),
                )) {
              resent = true;
              shell.write(
                utf8.encode("printf '%s_%s\\n' TERM ROUTE_E2E_OK\n"),
              );
            }
          }
          expect(
            output.toString(),
            contains('TERM_ROUTE_E2E_OK'),
            reason: 'terminal did not echo marker:\n$output',
          );
        } finally {
          await sub?.cancel();
          shell.close();
        }
      });

      test('SFTP, SCP, and worker-isolate RouteGraph snapshot dial without Stores', () async {
        final bastion = seedSshServer(
          id: 'b-file',
          name: 'file-bastion',
          host: '127.0.0.1',
          port: sshdA.port,
          user: sshdA.user,
          keyId: 'k1',
        );
        pinHostKey(bastion.routes.first.nodeId, sshdA);

        final target = seedSshServer(
          id: 't-file',
          name: 'file-target',
          host: '127.0.0.1',
          port: sshdB.port,
          user: sshdB.user,
          keyId: 'k1',
          via: bastion.routes.first.nodeId,
          sshUsage: const SshUsage(fileTransport: SshFileTransport.scp),
        );
        pinHostKey(target.routes.first.nodeId, sshdB);

        // SCP backend over multi-hop SSH
        final conn = await RouteDialService.dialSsh(target);
        try {
          final scp = await openSshFileBackend(
            conn.client,
            transport: SshFileTransport.scp,
          );
          final remotePath = '${sshdB.dir.path}/scp_route_test.txt';
          final payloadBytes = utf8.encode('scp-over-jump-ok');
          await scp.write(
            remotePath,
            () => Stream.value(payloadBytes),
            size: payloadBytes.length,
          );
          final readBuf = BytesBuilder(copy: false);
          await for (final chunk in scp.read(remotePath)) {
            readBuf.add(chunk);
          }
          expect(utf8.decode(readBuf.takeBytes()), 'scp-over-jump-ok');
          await scp.close();
        } finally {
          conn.client.close();
        }

        // Real worker Isolate dialing strictly from serialized RouteGraph
        // snapshot (zero `Stores` registered in the worker isolate!).
        final planner = RoutePlanner(
          nodesById: {for (final n in Stores.node.fetch()) n.id: n},
          credentialsById: {for (final c in Stores.credential.fetch()) c.id: c},
          tailscaleAccountsById: const {},
        );
        final snapshot = planner.snapshot(
          target,
          privateKeysById: {for (final k in Stores.key.fetch()) k.id: k},
          knownHostFingerprints: loadKnownHostFingerprints(),
        );
        final rustLibPath = rustLibPathForTest();
        final sftpFilePath = '${sshdB.dir.path}/worker_isolate_sftp.txt';

        final isolateResult = await _runInWorkerIsolate(
          snapshot,
          rustLibPath,
          sftpFilePath,
        );
        expect(isolateResult, 'isolate-ok');
        expect(await File(sftpFilePath).readAsString(), 'worker-isolate-ok');
      });

      test('ServerTcpDialer port forwarding over SSH->SSH and Monitor->Monitor', () async {
        // Echo TCP target
        final echoServer = await ServerSocket.bind(
          InternetAddress.loopbackIPv4,
          0,
        );
        addTearDown(echoServer.close);
        echoServer.listen((s) {
          s.listen(s.add, onDone: s.close, onError: (_) => s.destroy());
        });

        // Via Monitor -> Monitor
        final relayMon = seedMonitorServer(
          id: 'pf-hop-mon',
          name: 'pf-hop-mon',
          url: monHttpA.url,
          pwd: monHttpA.password,
        );
        final targetMon = seedMonitorServer(
          id: 'pf-target-mon',
          name: 'pf-target-mon',
          url: monHttpB.url,
          pwd: monHttpB.password,
          via: relayMon.routes.first.nodeId,
        );
        final monDialer = ServerTcpDialer(
          spi: targetMon,
          ssh: () async => throw StateError('no ssh'),
          relayGrant: () => MonitorAccess.granted,
          transports: const {ServerTransport.monitorHttp},
        );
        addTearDown(monDialer.close);
        final monCh = await monDialer.open('127.0.0.1', echoServer.port);
        try {
          const payload = 'pf-mon-chain';
          monCh.sink.add(utf8.encode(payload));
          final echoed = await _readExactBytes(
            monCh.stream,
            payload.length,
            const Duration(seconds: 5),
          );
          expect(utf8.decode(echoed), payload);
        } finally {
          await monCh.close();
        }

        // Via SSH -> SSH
        final bastion = seedSshServer(
          id: 'pf-bastion',
          name: 'pf-bastion',
          host: '127.0.0.1',
          port: sshdA.port,
          user: sshdA.user,
          keyId: 'k1',
        );
        pinHostKey(bastion.routes.first.nodeId, sshdA);
        final targetSsh = seedSshServer(
          id: 'pf-target-ssh',
          name: 'pf-target-ssh',
          host: '127.0.0.1',
          port: sshdB.port,
          user: sshdB.user,
          keyId: 'k1',
          via: bastion.routes.first.nodeId,
        );
        pinHostKey(targetSsh.routes.first.nodeId, sshdB);
        final sshConn = await RouteDialService.dialSsh(targetSsh);
        addTearDown(sshConn.client.close);
        final sshDialer = ServerTcpDialer(
          spi: targetSsh,
          ssh: () async => ServerTcpSsh.client(sshConn.client),
          transports: const {ServerTransport.ssh},
        );
        addTearDown(sshDialer.close);
        final sshCh = await sshDialer.open('127.0.0.1', echoServer.port);
        try {
          const payload = 'pf-ssh-chain';
          sshCh.sink.add(utf8.encode(payload));
          final echoed = await _readExactBytes(
            sshCh.stream,
            payload.length,
            const Duration(seconds: 5),
          );
          expect(utf8.decode(echoed), payload);
        } finally {
          await sshCh.close();
        }
      });

      test('probeHostKey over direct, proxy, jump, and pending-hop fail-closed', () async {
        // Direct probe
        final directSsh = seedSshServer(
          id: 'probe-direct',
          name: 'probe-direct',
          host: '127.0.0.1',
          port: sshdA.port,
          user: sshdA.user,
          keyId: 'k1',
        );
        final directNode =
            Stores.node.fetchOne(directSsh.routes.first.nodeId)! as SshNode;
        final directKey = await probeHostKey(directNode);
        expect(directKey?.fingerprint, sshdA.hostFingerprint);

        // Probe through proxy
        final s5 = saveProxy(
          id: 'p-probe-s5',
          type: ProxyType.socks5,
          port: socks5Auth.port,
          user: 's5u',
          pwd: 's5p',
        );
        final proxiedSsh = seedSshServer(
          id: 'probe-proxy',
          name: 'probe-proxy',
          host: '127.0.0.1',
          port: sshdB.port,
          user: sshdB.user,
          keyId: 'k1',
          via: s5.id,
        );
        final proxiedNode =
            Stores.node.fetchOne(proxiedSsh.routes.first.nodeId)! as SshNode;
        final proxiedKey = await probeHostKey(proxiedNode);
        expect(proxiedKey?.fingerprint, sshdB.hostFingerprint);
        expect(socks5Auth.connectionsHandled, 1);

        // Probe through jump (pinned)
        pinHostKey(directNode.id, sshdA);
        final jumpedSsh = seedSshServer(
          id: 'probe-jump',
          name: 'probe-jump',
          host: '127.0.0.1',
          port: sshdB.port,
          user: sshdB.user,
          keyId: 'k1',
          via: directNode.id,
        );
        final jumpedNode =
            Stores.node.fetchOne(jumpedSsh.routes.first.nodeId)! as SshNode;
        final jumpedKey = await probeHostKey(jumpedNode);
        expect(jumpedKey?.fingerprint, sshdB.hostFingerprint);

        // Pending hop fails closed (returns null, never bypasses hop)
        PendingRefs.setNodeVia(Stores.node.db, directNode.id, 'missing-upstream');
        expect(await probeHostKey(directNode), isNull);
      });
    });
  });
}

final class _FixedServersNotifier extends ServersNotifier {
  _FixedServersNotifier(this._spi);

  final Spi _spi;

  @override
  ServersState build() =>
      ServersState(servers: {_spi.id: _spi}, serverOrder: [_spi.id]);
}

/// Reads at least [expectedLength] bytes from [stream] within a single
/// [timeout] without waiting for EOF (handles fragmented TCP / WS chunks).
Future<Uint8List> _readExactBytes(
  Stream<List<int>> stream,
  int expectedLength,
  Duration timeout,
) async {
  final buf = BytesBuilder(copy: false);
  final done = Completer<Uint8List>();
  late final StreamSubscription<List<int>> sub;
  sub = stream.listen(
    (chunk) {
      buf.add(chunk);
      if (buf.length >= expectedLength && !done.isCompleted) {
        done.complete(buf.takeBytes());
      }
    },
    onError: (Object err, StackTrace st) {
      if (!done.isCompleted) done.completeError(err, st);
    },
    onDone: () {
      if (!done.isCompleted) {
        done.completeError(
          StateError(
            'stream closed after ${buf.length} bytes (expected $expectedLength)',
          ),
        );
      }
    },
  );
  try {
    return await done.future.timeout(timeout);
  } finally {
    await sub.cancel();
  }
}

/// Top-level worker isolate entry point (captures no test-suite processes).
Future<String> _runInWorkerIsolate(
  RouteGraph snapshot,
  String rustLibPath,
  String sftpFilePath,
) => Isolate.run(
  () => _runIsolateGraphDial(snapshot, rustLibPath, sftpFilePath),
);

Future<String> _runIsolateGraphDial(
  RouteGraph snapshot,
  String rustLibPath,
  String sftpFilePath,
) async {
  await RustLib.init(externalLibrary: ExternalLibrary.open(rustLibPath));
  final res = await RouteDialService.dialGraph(
    snapshot,
    allowed: const {NodeKind.ssh},
    timeout: const Duration(seconds: 8),
  );
  final sshConn = res.connection as SshConnection;
  try {
    final sftp = await sshConn.client.sftp();
    final handle = await sftp.open(
      sftpFilePath,
      mode: SftpFileOpenMode.create |
          SftpFileOpenMode.write |
          SftpFileOpenMode.truncate,
    );
    await handle.writeBytes(
      Uint8List.fromList(utf8.encode('worker-isolate-ok')),
    );
    await handle.close();
    await sftp.close();
    return utf8.decode(await sshConn.client.run('echo isolate-ok')).trim();
  } finally {
    sshConn.client.close();
    sshConn.release();
  }
}

/// Intercepts a specific target host on `SshHopDialer` to inject a late
/// completion without affecting sibling race candidates sharing the same hop.
final class _SelectiveSshHopDialer implements NodeDialer {
  _SelectiveSshHopDialer(
    this.base, {
    required this.interceptTargetHost,
    required this.lateDialer,
  });

  final NodeDialer base;
  final String interceptTargetHost;
  final NodeDialer lateDialer;

  @override
  Future<RouteTransport> open(
    Node node, {
    required DialTarget next,
    required RouteDialContext context,
    RouteTransport? via,
    required DialCancel cancel,
  }) {
    if (next.host == interceptTargetHost) {
      return lateDialer.open(
        node,
        next: next,
        context: context,
        via: via,
        cancel: cancel,
      );
    }
    return base.open(
      node,
      next: next,
      context: context,
      via: via,
      cancel: cancel,
    );
  }
}
