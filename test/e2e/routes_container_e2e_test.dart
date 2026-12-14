/// Tier 2 containerized headless E2E test suite for #2107 routes (#2146).
///
/// Driven by `scripts/routes-e2e.sh` (which sets `SBM_ROUTES_E2E_ENV` to the
/// generated `env.json` path). Skips cleanly when the container harness is not
/// running.
///
/// Exercises real L3 network isolation (`private_net` with `internal: true`),
/// real `libserverbox_tsnet` FFI against a local Headscale control server and
/// self-hosted DERP, dual concurrent `TailscaleAccount`s, and native `Tailcat`
/// with host-certificate trust enforcement.
library;

import 'dart:convert';
import 'dart:io';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/route/failures.dart';
import 'package:server_box/core/route/route_dial_service.dart';
import 'package:server_box/core/route/route_dialer.dart';
import 'package:server_box/core/ssh/host_keys.dart';
import 'package:server_box/core/tailscale/bindings.dart';
import 'package:server_box/core/tailscale/manager.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/host_cert_authority.dart';
import 'package:server_box/data/model/server/private_key_info.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/store/stores.dart';

import '../helpers/route_e2e_harness.dart';
import '../helpers/route_fixture.dart';
import '../helpers/rust_lib_helper.dart';
import '../helpers/test_db.dart';

final class _ContainerEnv {
  _ContainerEnv(Map<String, dynamic> j)
    : clientPrivateKeyPath = j['clientPrivateKeyPath'] as String,
      hostCaPublicKey = j['hostCaPublicKey'] as String,
      sshUser = j['sshUser'] as String,
      bastionHost = j['bastionHost'] as String,
      bastionPort = j['bastionPort'] as int,
      bastionFp = j['bastionFp'] as String,
      proxyHost = j['proxyHost'] as String,
      socks5Port = j['socks5Port'] as int,
      httpProxyPort = j['httpProxyPort'] as int,
      proxyUser = j['proxyUser'] as String,
      proxyPass = j['proxyPass'] as String,
      privateTargetIp = j['privateTargetIp'] as String,
      privateTargetFp = j['privateTargetFp'] as String,
      privateTargetMonitorCertSha256 =
          j['privateTargetMonitorCertSha256'] as String,
      monitorPassword = j['monitorPassword'] as String,
      headscaleUrl = j['headscaleUrl'] as String,
      derpMapUrl = j['derpMapUrl'] as String,
      tsAuthKeyA = j['tsAuthKeyA'] as String,
      tsAuthKeyB = j['tsAuthKeyB'] as String,
      tsPeerAIp = j['tsPeerAIp'] as String,
      tsPeerAFp = j['tsPeerAFp'] as String,
      tsPeerAMonitorCertSha256 = j['tsPeerAMonitorCertSha256'] as String,
      tsPeerBIp = j['tsPeerBIp'] as String,
      tsPeerBFp = j['tsPeerBFp'] as String,
      tailcatAddr = j['tailcatAddr'] as String,
      tailcatDirectPort = j['tailcatDirectPort'] as int,
      tailcatPeerFp = j['tailcatPeerFp'] as String;

  final String clientPrivateKeyPath;
  final String hostCaPublicKey;
  final String sshUser;
  final String bastionHost;
  final int bastionPort;
  final String bastionFp;
  final String proxyHost;
  final int socks5Port;
  final int httpProxyPort;
  final String proxyUser;
  final String proxyPass;
  final String privateTargetIp;
  final String privateTargetFp;
  final String privateTargetMonitorCertSha256;
  final String monitorPassword;
  final String headscaleUrl;
  final String derpMapUrl;
  final String tsAuthKeyA;
  final String tsAuthKeyB;
  final String tsPeerAIp;
  final String tsPeerAFp;
  final String tsPeerAMonitorCertSha256;
  final String tsPeerBIp;
  final String tsPeerBFp;
  final String tailcatAddr;
  final int tailcatDirectPort;
  final String tailcatPeerFp;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  final envPath = Platform.environment['SBM_ROUTES_E2E_ENV'];
  final hasEnv = envPath != null && envPath.isNotEmpty && File(envPath).existsSync();
  final skipReason = hasEnv
      ? null
      : 'Tier 2 container harness not running (run `scripts/routes-e2e.sh`)';

  group('Tier 2 containerized routes E2E (#2146)', skip: skipReason, () {
    late _ContainerEnv env;
    late String clientPrivateKeyPem;
    Directory? tsStateRoot;
    final usedAccountIds = <String>{};

    setUpAll(() async {
      await initRustLibForTest();
      final tsLoaded = TailscaleNativeBindings.tryLoad();
      if (tsLoaded == null) {
        fail('serverbox_tsnet native library not loaded in test VM');
      }
      final raw = jsonDecode(await File(envPath!).readAsString())
          as Map<String, dynamic>;
      env = _ContainerEnv(raw);
      clientPrivateKeyPem = await File(env.clientPrivateKeyPath).readAsString();
      tsStateRoot = await Directory.systemTemp.createTemp('sbox-ts-e2e-');
    });

    tearDownAll(() async {
      for (final id in usedAccountIds) {
        try {
          await TailscaleManager.shared.disconnect(id);
        } catch (_) {}
      }
      final root = tsStateRoot;
      if (root != null && root.existsSync()) {
        await root.delete(recursive: true);
      }
    });

    setUp(() async {
      await openTestDb();
      await Stores.setting.init();
      Stores.server.dropCache();
      Stores.key.dropCache();
      Stores.node.dropCache();
      Stores.credential.dropCache();
      Stores.tailscaleAccount.dropCache();
      Stores.setting.sshKnownHostFingerprints.put(const <String, String>{});
      Stores.setting.sshHostCertAuthorities.put(const <HostCertAuthority>[]);
      Stores.setting.dialMode.put(DialMode.sequential);
      await RouteDialService.resetPoolsForTesting();

      Stores.key.put(
        PrivateKeyInfo(
          id: 'k-e2e',
          name: 'container-e2e-ed25519',
          key: clientPrivateKeyPem,
        ),
      );
    });

    tearDown(() async {
      await RouteDialService.resetPoolsForTesting();
      await closeTestDb();
    });

    void pinKey(String nodeId, String fingerprint) {
      final known = Map<String, String>.from(
        Stores.setting.sshKnownHostFingerprints.get(),
      );
      known[hostKeyStorageKeyForNode(nodeId, 'ssh-ed25519')] = fingerprint;
      Stores.setting.sshKnownHostFingerprints.put(known);
    }

    TailscaleAccount registerAccount({
      required String id,
      required String name,
      required String? authKey,
      TailscaleAuthMode authMode = TailscaleAuthMode.authKey,
    }) {
      usedAccountIds.add(id);
      final acc = TailscaleAccount(
        id: id,
        name: name,
        controlUrl: env.headscaleUrl,
        hostname: 'sb-host-$id',
        authMode: authMode,
        authKey: authKey,
        ephemeral: true,
      );
      Stores.tailscaleAccount.put(acc);
      return acc;
    }

    Future<String> sshHostname(
      Spi spi, {
      DialMode? mode,
      List<HostCertAuthority>? hostCertAuthorities,
      Future<bool> Function(HostKeyPromptInfo)? onHostKeyPrompt,
      Duration timeout = const Duration(seconds: 25),
      RouteDialer dialer = RouteDialService.defaultDialer,
    }) async {
      final conn = await RouteDialService.dialSsh(
        spi,
        mode: mode,
        timeout: timeout,
        tailscaleStateRoot: tsStateRoot!.path,
        hostCertAuthorities: hostCertAuthorities,
        onHostKeyPrompt: onHostKeyPrompt ?? (_) async => true,
        onHostKeyAccepted: (_, _) {},
        dialer: dialer,
      );
      try {
        final out = await conn.client.run('hostname');
        return utf8.decode(out).trim();
      } finally {
        conn.client.close();
      }
    }

    // =========================================================================
    // 1. True L3 network isolation (private_net internal: true)
    // =========================================================================
    group('1. Isolated bastion & private target networks', () {
      test('private-target is unreachable directly from host, but reachable via bastion and proxy (SSH & Monitor)', () async {
        // Confirm true L3 isolation: direct TCP to privateTargetIp fails fast.
        var directReachable = false;
        try {
          final s = await Socket.connect(
            env.privateTargetIp,
            22,
            timeout: const Duration(seconds: 2),
          );
          s.destroy();
          directReachable = true;
        } catch (_) {}
        expect(
          directReachable,
          isFalse,
          reason:
              'private-target (${env.privateTargetIp}) must be isolated from host',
        );

        // Bastion -> Private Target (SSH)
        final bastion = seedSshServer(
          id: 'c-bastion',
          name: 'bastion',
          host: env.bastionHost,
          port: env.bastionPort,
          user: env.sshUser,
          keyId: 'k-e2e',
        );
        final bastionNodeId = bastion.routes.first.nodeId;
        pinKey(bastionNodeId, env.bastionFp);

        final privateSshViaBastion = seedSshServer(
          id: 'c-priv-ssh-bastion',
          name: 'private-ssh-bastion',
          host: env.privateTargetIp,
          port: 22,
          user: env.sshUser,
          keyId: 'k-e2e',
          via: bastionNodeId,
        );
        pinKey(privateSshViaBastion.routes.first.nodeId, env.privateTargetFp);
        expect(await sshHostname(privateSshViaBastion), 'private-target-e2e');

        // Bastion -> Private Target (Monitor HTTPS + certSha256)
        final privateMonViaBastion = seedMonitorServer(
          id: 'c-priv-mon-bastion',
          name: 'private-mon-bastion',
          url: 'https://${env.privateTargetIp}:3770',
          pwd: env.monitorPassword,
          certSha256: env.privateTargetMonitorCertSha256,
          via: bastionNodeId,
        );
        final monLease = await RouteDialService.acquireMonitor(
          privateMonViaBastion,
          timeout: const Duration(seconds: 15),
        );
        try {
          expect((await monLease.client.metrics()).serverName, 'private-target');
        } finally {
          monLease.release();
        }

        // Proxy (SOCKS5 + HTTP CONNECT) -> Private Target (SSH & Monitor)
        Stores.credential.put(
          route.ProxyCredential(
            id: 'c-proxy-cred',
            name: 'proxy-cred',
            user: env.proxyUser,
            pwd: env.proxyPass,
          ),
        );
        final s5Node = ProxyNode(
          id: 'c-s5',
          name: 's5',
          type: ProxyType.socks5,
          host: env.proxyHost,
          port: env.socks5Port,
          credentialId: 'c-proxy-cred',
        );
        final httpNode = ProxyNode(
          id: 'c-http',
          name: 'http-proxy',
          type: ProxyType.http,
          host: env.proxyHost,
          port: env.httpProxyPort,
          credentialId: 'c-proxy-cred',
        );
        Stores.node.put(s5Node);
        Stores.node.put(httpNode);

        final privSshViaS5 = seedSshServer(
          id: 'c-priv-ssh-s5',
          name: 'priv-ssh-s5',
          host: env.privateTargetIp,
          port: 22,
          user: env.sshUser,
          keyId: 'k-e2e',
          via: s5Node.id,
        );
        pinKey(privSshViaS5.routes.first.nodeId, env.privateTargetFp);
        expect(await sshHostname(privSshViaS5), 'private-target-e2e');

        final privMonViaHttp = seedMonitorServer(
          id: 'c-priv-mon-http',
          name: 'priv-mon-http',
          url: 'https://${env.privateTargetIp}:3770',
          pwd: env.monitorPassword,
          certSha256: env.privateTargetMonitorCertSha256,
          via: httpNode.id,
        );
        final httpMonLease = await RouteDialService.acquireMonitor(
          privMonViaHttp,
          timeout: const Duration(seconds: 15),
        );
        try {
          expect(
            (await httpMonLease.client.metrics()).serverName,
            'private-target',
          );
        } finally {
          httpMonLease.release();
        }
      });
    });

    // =========================================================================
    // 2. TailscaleNode against Headscale (real libserverbox_tsnet FFI)
    // =========================================================================
    group('2. TailscaleNode against Headscale', () {
      test('direct Tailscale SSH & Monitor, Tailscale->Bastion->PrivateTarget chain, and two concurrent TailscaleAccounts with isolated state dirs', () async {
        final accA = registerAccount(
          id: 'ts-acct-a',
          name: 'net-a',
          authKey: env.tsAuthKeyA,
        );
        final accB = registerAccount(
          id: 'ts-acct-b',
          name: 'net-b',
          authKey: env.tsAuthKeyB,
        );
        final tsNodeA = TailscaleNode(
          id: 'ts-node-a',
          name: 'ts-a',
          accountId: accA.id,
        );
        final tsNodeB = TailscaleNode(
          id: 'ts-node-b',
          name: 'ts-b',
          accountId: accB.id,
        );
        Stores.node.put(tsNodeA);
        Stores.node.put(tsNodeB);

        // Direct SSH over Tailscale Account A -> ts-peer-a
        final peerASsh = seedSshServer(
          id: 'c-ts-peer-a-ssh',
          name: 'ts-peer-a-ssh',
          host: env.tsPeerAIp,
          port: 22,
          user: env.sshUser,
          keyId: 'k-e2e',
          via: tsNodeA.id,
        );
        pinKey(peerASsh.routes.first.nodeId, env.tsPeerAFp);
        expect(await sshHostname(peerASsh), 'ts-peer-a');

        // Direct Monitor over Tailscale Account A -> ts-peer-a
        final peerAMon = seedMonitorServer(
          id: 'c-ts-peer-a-mon',
          name: 'ts-peer-a-mon',
          url: 'https://${env.tsPeerAIp}:3770',
          pwd: env.monitorPassword,
          certSha256: env.tsPeerAMonitorCertSha256,
          via: tsNodeA.id,
        );
        final tsMonLease = await RouteDialService.acquireMonitor(
          peerAMon,
          timeout: const Duration(seconds: 25),
          tailscaleStateRoot: tsStateRoot!.path,
        );
        try {
          expect((await tsMonLease.client.metrics()).serverName, 'ts-peer-a');
        } finally {
          tsMonLease.release();
        }

        // Chain: Tailscale (acct-a) -> ts-peer-a (SSH bastion) -> private-target (172.31.20.10)
        final privViaTsBastion = seedSshServer(
          id: 'c-ts-bastion-priv',
          name: 'priv-via-ts-bastion',
          host: env.privateTargetIp,
          port: 22,
          user: env.sshUser,
          keyId: 'k-e2e',
          via: peerASsh.routes.first.nodeId,
        );
        pinKey(privViaTsBastion.routes.first.nodeId, env.privateTargetFp);
        expect(await sshHostname(privViaTsBastion), 'private-target-e2e');

        // Containerized Monitor as a relay hop across isolated private_net:
        // Tailscale -> Monitor(ts-peer-a:3770) -> SSH(private-target:22)
        final privSshViaTsMon = seedSshServer(
          id: 'c-ts-mon-ssh-priv',
          name: 'priv-ssh-via-ts-mon',
          host: env.privateTargetIp,
          port: 22,
          user: env.sshUser,
          keyId: 'k-e2e',
          via: peerAMon.routes.first.nodeId,
        );
        pinKey(privSshViaTsMon.routes.first.nodeId, env.privateTargetFp);
        expect(await sshHostname(privSshViaTsMon), 'private-target-e2e');

        // Tailscale -> Monitor(ts-peer-a:3770) -> Monitor(private-target:3770)
        final privMonViaTsMon = seedMonitorServer(
          id: 'c-ts-mon-mon-priv',
          name: 'priv-mon-via-ts-mon',
          url: 'https://${env.privateTargetIp}:3770',
          pwd: env.monitorPassword,
          certSha256: env.privateTargetMonitorCertSha256,
          via: peerAMon.routes.first.nodeId,
        );
        final monMonLease = await RouteDialService.acquireMonitor(
          privMonViaTsMon,
          timeout: const Duration(seconds: 25),
          tailscaleStateRoot: tsStateRoot!.path,
        );
        try {
          expect((await monMonLease.client.metrics()).serverName, 'private-target');
        } finally {
          monMonLease.release();
        }

        // S6: Private target reachable via two independent bastion entries
        // (mismatched/failing edge bastion -> falls over to Tailscale bastion entry).
        final badEdgeBastion = seedSshServer(
          id: 'c-s6-bad-edge',
          name: 's6-bad-edge',
          host: env.bastionHost,
          port: env.bastionPort,
          user: env.sshUser,
          keyId: 'k-e2e',
        );
        // Deliberately pin a mismatched fingerprint on badEdgeBastion.
        pinKey(badEdgeBastion.routes.first.nodeId, env.privateTargetFp);
        const sidS6 = 'c-s6-dual-bastion';
        final credS6 = route.SshCredential(
          id: '$sidS6:c',
          ownerServerId: sidS6,
          user: env.sshUser,
          keyIds: const ['k-e2e'],
        );
        final rEdge = SshNode(
          id: '$sidS6:via-edge',
          ownerServerId: sidS6,
          host: env.privateTargetIp,
          port: 22,
          credentialId: credS6.id,
          via: badEdgeBastion.routes.first.nodeId,
        );
        final rTs = SshNode(
          id: '$sidS6:via-ts',
          ownerServerId: sidS6,
          host: env.privateTargetIp,
          port: 22,
          credentialId: credS6.id,
          via: peerASsh.routes.first.nodeId,
        );
        final spiS6 = Spi(
          id: sidS6,
          name: 's6-container-dual-entry',
          routes: [ServerRoute(nodeId: rEdge.id), ServerRoute(nodeId: rTs.id)],
        );
        Stores.server.saveWithOwned(
          spiS6,
          credentials: [credS6],
          nodes: [rEdge, rTs],
        );
        pinKey(rEdge.id, env.privateTargetFp);
        pinKey(rTs.id, env.privateTargetFp);
        final s6Conn = await RouteDialService.dialSsh(
          spiS6,
          mode: DialMode.sequential,
          tailscaleStateRoot: tsStateRoot!.path,
          timeout: const Duration(seconds: 25),
        );
        try {
          expect(s6Conn.destination.id, rTs.id);
          expect(
            utf8.decode(await s6Conn.client.run('hostname')).trim(),
            'private-target-e2e',
          );
        } finally {
          s6Conn.client.close();
        }

        // ControlMaster: direct bastion hop reuses external ControlMaster
        // without hop credentials, whereas an SshNode with via: TailscaleNode
        // MUST NEVER reuse ControlMaster even with the exact same literal socket.
        final master = await EphemeralControlMaster.startForEndpoint(
          host: env.bastionHost,
          port: env.bastionPort,
          user: env.sshUser,
          privateKeyPath: env.clientPrivateKeyPath,
          literalSocketName: true,
        );
        addTearDown(master.stop);

        final directCmJump = seedSshServer(
          id: 'c-cm-direct-bastion',
          name: 'cm-direct-bastion',
          host: env.bastionHost,
          port: env.bastionPort,
          user: env.sshUser,
          controlPath: master.controlPathTemplate,
        );
        final privViaDirectCm = seedSshServer(
          id: 'c-cm-priv-ok',
          name: 'cm-priv-ok',
          host: env.privateTargetIp,
          port: 22,
          user: env.sshUser,
          keyId: 'k-e2e',
          via: directCmJump.routes.first.nodeId,
        );
        pinKey(privViaDirectCm.routes.first.nodeId, env.privateTargetFp);
        expect(await sshHostname(privViaDirectCm), 'private-target-e2e');

        final tsCmJump = seedSshServer(
          id: 'c-cm-ts-jump',
          name: 'cm-ts-jump',
          host: env.tsPeerAIp,
          port: 22,
          user: env.sshUser,
          controlPath: master.controlPathTemplate,
          via: tsNodeA.id,
        );
        pinKey(tsCmJump.routes.first.nodeId, env.tsPeerAFp);
        final privViaTsCm = seedSshServer(
          id: 'c-cm-priv-blocked',
          name: 'cm-priv-blocked',
          host: env.privateTargetIp,
          port: 22,
          user: env.sshUser,
          keyId: 'k-e2e',
          via: tsCmJump.routes.first.nodeId,
        );
        pinKey(privViaTsCm.routes.first.nodeId, env.privateTargetFp);
        await expectLater(
          sshHostname(privViaTsCm),
          throwsA(
            anyOf(
              isA<SSHAuthFailError>(),
              isA<SSHErr>().having((e) => e.type, 'type', SSHErrType.auth),
            ),
          ),
        );

        // Concurrent second TailscaleAccount (acct-b) -> ts-peer-b
        final peerBSsh = seedSshServer(
          id: 'c-ts-peer-b-ssh',
          name: 'ts-peer-b-ssh',
          host: env.tsPeerBIp,
          port: 22,
          user: env.sshUser,
          keyId: 'k-e2e',
          via: tsNodeB.id,
        );
        pinKey(peerBSsh.routes.first.nodeId, env.tsPeerBFp);

        final results = await Future.wait([
          sshHostname(peerASsh),
          sshHostname(peerBSsh),
        ]);
        expect(results, ['ts-peer-a', 'ts-peer-b']);

        // Cross-user ACL isolation: net-a (accA) cannot reach net-b's peer (ts-peer-b).
        final crossUserSsh = seedSshServer(
          id: 'c-ts-cross-user-denied',
          name: 'ts-cross-user-denied',
          host: env.tsPeerBIp,
          port: 22,
          user: env.sshUser,
          keyId: 'k-e2e',
          via: tsNodeA.id,
        );
        pinKey(crossUserSsh.routes.first.nodeId, env.tsPeerBFp);
        await expectLater(
          sshHostname(crossUserSsh, timeout: const Duration(seconds: 5)),
          throwsA(
            predicate<Object>(
              (e) => classifyDialFailure(e) == DialFailureClass.unreachable,
              'unreachable dial failure due to cross-user ACL isolation',
            ),
          ),
        );

        // Verify state directories are distinct and both materialized.
        final dirA = await TailscaleManager.shared.stateDirFor(
          accA.id,
          stateRoot: tsStateRoot!.path,
        );
        final dirB = await TailscaleManager.shared.stateDirFor(
          accB.id,
          stateRoot: tsStateRoot!.path,
        );
        expect(dirA, isNot(dirB));
        expect(Directory(dirA).existsSync(), isTrue);
        expect(Directory(dirB).existsSync(), isTrue);
      });

      test('cold-start slow-slot racing prefers direct route, and signed-out Tailscale fails over cleanly', () async {
        // Cold (unstarted) Tailscale account vs fast direct bastion in race mode.
        final coldAcc = registerAccount(
          id: 'ts-acct-cold',
          name: 'net-cold',
          authKey: env.tsAuthKeyA,
        );
        final coldTsNode = TailscaleNode(
          id: 'ts-node-cold',
          name: 'ts-cold',
          accountId: coldAcc.id,
        );
        Stores.node.put(coldTsNode);

        final sid = 'c-ts-race';
        final cred = route.SshCredential(
          id: '$sid:c',
          ownerServerId: sid,
          user: env.sshUser,
          keyIds: const ['k-e2e'],
        );
        final slowTsRoute = SshNode(
          id: '$sid:ts',
          ownerServerId: sid,
          host: env.tsPeerAIp,
          port: 22,
          credentialId: cred.id,
          via: coldTsNode.id,
        );
        final fastDirectRoute = SshNode(
          id: '$sid:direct',
          ownerServerId: sid,
          host: env.bastionHost,
          port: env.bastionPort,
          credentialId: cred.id,
        );
        final raceSpi = Spi(
          id: sid,
          name: 'ts-cold-race',
          dialMode: DialMode.race,
          routes: [
            ServerRoute(nodeId: slowTsRoute.id),
            ServerRoute(nodeId: fastDirectRoute.id),
          ],
        );
        Stores.server.saveWithOwned(
          raceSpi,
          credentials: [cred],
          nodes: [slowTsRoute, fastDirectRoute],
        );
        pinKey(slowTsRoute.id, env.tsPeerAFp);
        pinKey(fastDirectRoute.id, env.bastionFp);

        final winConn = await RouteDialService.dialSsh(
          raceSpi,
          mode: DialMode.race,
          tailscaleStateRoot: tsStateRoot!.path,
          dialer: const RouteDialer(raceStagger: Duration(seconds: 2)),
        );
        try {
          expect(winConn.destination.id, fastDirectRoute.id);
          expect(
            utf8.decode(await winConn.client.run('hostname')).trim(),
            'bastion-e2e',
          );
          // Cold account was never even started because fast direct route won in slot 0.
          expect(TailscaleManager.shared.stateOf(coldAcc.id).isRunning, isFalse);
          final coldStateDir = await TailscaleManager.shared.stateDirFor(
            coldAcc.id,
            stateRoot: tsStateRoot!.path,
          );
          expect(Directory(coldStateDir).existsSync(), isFalse);
        } finally {
          winConn.client.close();
        }

        // Signed-out interactive Tailscale account fails as unreachable and falls over to direct route.
        final signedOutAcc = registerAccount(
          id: 'ts-acct-signedout',
          name: 'signed-out',
          authKey: null,
          authMode: TailscaleAuthMode.interactive,
        );
        final signedOutNode = TailscaleNode(
          id: 'ts-node-signedout',
          name: 'ts-signedout',
          accountId: signedOutAcc.id,
        );
        Stores.node.put(signedOutNode);

        final sidSo = 'c-ts-signedout';
        final credSo = route.SshCredential(
          id: '$sidSo:c',
          ownerServerId: sidSo,
          user: env.sshUser,
          keyIds: const ['k-e2e'],
        );
        final tsSoRoute = SshNode(
          id: '$sidSo:ts',
          ownerServerId: sidSo,
          host: env.tsPeerAIp,
          port: 22,
          credentialId: credSo.id,
          via: signedOutNode.id,
        );
        final fallbackDirect = SshNode(
          id: '$sidSo:direct',
          ownerServerId: sidSo,
          host: env.bastionHost,
          port: env.bastionPort,
          credentialId: credSo.id,
        );
        final soSpi = Spi(
          id: sidSo,
          name: 'ts-signedout-failover',
          routes: [
            ServerRoute(nodeId: tsSoRoute.id),
            ServerRoute(nodeId: fallbackDirect.id),
          ],
        );
        Stores.server.saveWithOwned(
          soSpi,
          credentials: [credSo],
          nodes: [tsSoRoute, fallbackDirect],
        );
        pinKey(fallbackDirect.id, env.bastionFp);

        expect(
          await sshHostname(
            soSpi,
            mode: DialMode.sequential,
            timeout: const Duration(seconds: 6),
          ),
          'bastion-e2e',
        );

        // Peer-offline failover: verify a real registered peer (ts-peer-b) is
        // reachable, stop its container so the peer actually goes offline, and
        // confirm dialing it fails over cleanly to the direct bastion route.
        final onlineAcc = registerAccount(
          id: 'ts-acct-offline-peer',
          name: 'offline-peer-check',
          authKey: env.tsAuthKeyB,
        );
        final onlineNode = TailscaleNode(
          id: 'ts-node-offline-peer',
          name: 'ts-offline-peer',
          accountId: onlineAcc.id,
        );
        Stores.node.put(onlineNode);
        // Warm up the Tailscale engine and confirm ts-peer-b is online first.
        final sidWarm = 'c-ts-warm-offline';
        final warmCred = route.SshCredential(
          id: '$sidWarm:c',
          ownerServerId: sidWarm,
          user: env.sshUser,
          keyIds: const ['k-e2e'],
        );
        final warmRoute = SshNode(
          id: '$sidWarm:ts',
          ownerServerId: sidWarm,
          host: env.tsPeerBIp,
          port: 22,
          credentialId: warmCred.id,
          via: onlineNode.id,
        );
        final warmSpi = Spi(
          id: sidWarm,
          name: 'ts-warm',
          routes: [ServerRoute(nodeId: warmRoute.id)],
        );
        Stores.server.saveWithOwned(
          warmSpi,
          credentials: [warmCred],
          nodes: [warmRoute],
        );
        pinKey(warmRoute.id, env.tsPeerBFp);
        expect(await sshHostname(warmSpi), 'ts-peer-b');

        final idRes = await Process.run('docker', [
          'ps',
          '-aq',
          '--filter',
          'label=com.docker.compose.project=sbox-routes-e2e',
          '--filter',
          'label=com.docker.compose.service=ts-peer-b',
        ]);
        expect(idRes.exitCode, 0, reason: 'docker ps failed: ${idRes.stderr}');
        final peerBContainer = (idRes.stdout as String).trim().split('\n').first;
        expect(peerBContainer, isNotEmpty, reason: 'ts-peer-b container not found');
        addTearDown(() async {
          await Process.run('docker', ['start', peerBContainer]);
        });
        final stopRes = await Process.run(
          'docker',
          ['stop', '-t', '1', peerBContainer],
        );
        expect(
          stopRes.exitCode,
          0,
          reason: 'failed to stop $peerBContainer: ${stopRes.stderr}',
        );

        final sidOff = 'c-ts-peer-offline';
        final credOff = route.SshCredential(
          id: '$sidOff:c',
          ownerServerId: sidOff,
          user: env.sshUser,
          keyIds: const ['k-e2e'],
        );
        final offlineTsRoute = SshNode(
          id: '$sidOff:ts-offline',
          ownerServerId: sidOff,
          host: env.tsPeerBIp,
          port: 22,
          credentialId: credOff.id,
          via: onlineNode.id,
        );
        final offlineFallback = SshNode(
          id: '$sidOff:direct',
          ownerServerId: sidOff,
          host: env.bastionHost,
          port: env.bastionPort,
          credentialId: credOff.id,
        );
        final offSpi = Spi(
          id: sidOff,
          name: 'ts-peer-offline-failover',
          routes: [
            ServerRoute(nodeId: offlineTsRoute.id),
            ServerRoute(nodeId: offlineFallback.id),
          ],
        );
        Stores.server.saveWithOwned(
          offSpi,
          credentials: [credOff],
          nodes: [offlineTsRoute, offlineFallback],
        );
        pinKey(offlineTsRoute.id, env.tsPeerBFp);
        pinKey(offlineFallback.id, env.bastionFp);

        final offConn = await RouteDialService.dialSsh(
          offSpi,
          mode: DialMode.sequential,
          tailscaleStateRoot: tsStateRoot!.path,
          timeout: const Duration(seconds: 5),
        );
        try {
          expect(offConn.destination.id, offlineFallback.id);
          expect(
            utf8.decode(await offConn.client.run('hostname')).trim(),
            'bastion-e2e',
          );
        } finally {
          offConn.client.close();
        }
      });
    });

    // =========================================================================
    // 3. TailcatNode against self-hosted DERP + Tailcat peer
    // =========================================================================
    group('3. TailcatNode against self-hosted DERP + Tailcat peer', () {
      test('dials via custom derpMapUrl, disables host-cert trust over Tailcat while enabling it on direct fallback, and handles race/failover', () async {
        final ca = HostCertAuthority(
          publicKey: env.hostCaPublicKey,
          hosts: '*',
        );

        final tcNode = TailcatNode(
          id: 'c-tc-hop',
          ownerServerId: 'c-tc-srv',
          address: env.tailcatAddr,
          derpMapUrl: env.derpMapUrl,
        );
        final cred = route.SshCredential(
          id: 'c-tc-srv:c',
          ownerServerId: 'c-tc-srv',
          user: env.sshUser,
          keyIds: const ['k-e2e'],
        );
        final tcSshNode = SshNode(
          id: 'c-tc-srv:tc',
          ownerServerId: 'c-tc-srv',
          host: TailcatNode.displayHost,
          port: 22,
          credentialId: cred.id,
          via: tcNode.id,
        );
        final tcOnlySpi = Spi(
          id: 'c-tc-srv',
          name: 'tailcat-peer',
          routes: [ServerRoute(nodeId: tcSshNode.id)],
        );
        Stores.server.saveWithOwned(
          tcOnlySpi,
          credentials: [cred],
          nodes: [tcNode, tcSshNode],
        );

        // 1. Host certificates MUST NOT be trusted over Tailcat:
        //    with only CA configured (no host-key pin), prompt is required.
        var tcPrompts = 0;
        await expectLater(
          sshHostname(
            tcOnlySpi,
            hostCertAuthorities: [ca],
            onHostKeyPrompt: (_) async {
              tcPrompts++;
              return false;
            },
          ),
          throwsA(isA<SSHHostkeyRejected>()),
        );
        expect(tcPrompts, 1);

        // 2. With host key pinned, Tailcat connects cleanly over self-hosted DERP
        //    with zero host-key prompts.
        var pinnedTcPrompts = 0;
        pinKey(tcSshNode.id, env.tailcatPeerFp);
        expect(
          await sshHostname(
            tcOnlySpi,
            hostCertAuthorities: [ca],
            onHostKeyPrompt: (_) async {
              pinnedTcPrompts++;
              return false;
            },
          ),
          'tailcat-peer-e2e',
        );
        expect(pinnedTcPrompts, 0);

        // 3. Direct fallback route to the SAME tailcat-peer trusts the HostCertificate
        //    silently (0 prompts) and wins slot 0 in DialMode.race ahead of slow Tailcat.
        final sidDual = 'c-tc-dual';
        final dualCred = route.SshCredential(
          id: '$sidDual:c',
          ownerServerId: sidDual,
          user: env.sshUser,
          keyIds: const ['k-e2e'],
        );
        final dualTcHop = TailcatNode(
          id: '$sidDual:tc-hop',
          ownerServerId: sidDual,
          address: env.tailcatAddr,
          derpMapUrl: env.derpMapUrl,
        );
        final dualTcSsh = SshNode(
          id: '$sidDual:tc',
          ownerServerId: sidDual,
          host: TailcatNode.displayHost,
          port: 22,
          credentialId: dualCred.id,
          via: dualTcHop.id,
        );
        final dualDirectSsh = SshNode(
          id: '$sidDual:direct',
          ownerServerId: sidDual,
          host: '127.0.0.1',
          port: env.tailcatDirectPort,
          credentialId: dualCred.id,
        );
        final dualSpi = Spi(
          id: sidDual,
          name: 'tailcat-dual',
          dialMode: DialMode.race,
          routes: [
            ServerRoute(nodeId: dualTcSsh.id),
            ServerRoute(nodeId: dualDirectSsh.id),
          ],
        );
        Stores.server.saveWithOwned(
          dualSpi,
          credentials: [dualCred],
          nodes: [dualTcHop, dualTcSsh, dualDirectSsh],
        );
        // Intentionally do NOT pin any node on dualSpi: dualDirectSsh must be
        // trusted solely via HostCertAuthority (not via sibling pin).

        var directCertPrompts = 0;
        final raceConn = await RouteDialService.dialSsh(
          dualSpi,
          mode: DialMode.race,
          hostCertAuthorities: [ca],
          onHostKeyPrompt: (_) async {
            directCertPrompts++;
            return false;
          },
          dialer: const RouteDialer(raceStagger: Duration(milliseconds: 250)),
        );
        try {
          expect(raceConn.destination.id, dualDirectSsh.id);
          expect(directCertPrompts, 0);
          expect(
            utf8.decode(await raceConn.client.run('hostname')).trim(),
            'tailcat-peer-e2e',
          );
        } finally {
          raceConn.client.close();
        }

        // 4. Unreachable Tailcat (broken DERP map URL) fails over cleanly to direct route.
        final sidFb = 'c-tc-fallback';
        final fbCred = route.SshCredential(
          id: '$sidFb:c',
          ownerServerId: sidFb,
          user: env.sshUser,
          keyIds: const ['k-e2e'],
        );
        final brokenTcHop = TailcatNode(
          id: '$sidFb:tc-bad',
          ownerServerId: sidFb,
          address: env.tailcatAddr,
          derpMapUrl: 'http://127.0.0.1:1/nonexistent-derpmap.json',
        );
        final brokenTcSsh = SshNode(
          id: '$sidFb:tc',
          ownerServerId: sidFb,
          host: TailcatNode.displayHost,
          port: 22,
          credentialId: fbCred.id,
          via: brokenTcHop.id,
        );
        final okDirectSsh = SshNode(
          id: '$sidFb:direct',
          ownerServerId: sidFb,
          host: '127.0.0.1',
          port: env.tailcatDirectPort,
          credentialId: fbCred.id,
        );
        final fbSpi = Spi(
          id: sidFb,
          name: 'tailcat-fallback',
          routes: [
            ServerRoute(nodeId: brokenTcSsh.id),
            ServerRoute(nodeId: okDirectSsh.id),
          ],
        );
        Stores.server.saveWithOwned(
          fbSpi,
          credentials: [fbCred],
          nodes: [brokenTcHop, brokenTcSsh, okDirectSsh],
        );

        var fallbackPrompts = 0;
        final fbConn = await RouteDialService.dialSsh(
          fbSpi,
          mode: DialMode.sequential,
          hostCertAuthorities: [ca],
          onHostKeyPrompt: (_) async {
            fallbackPrompts++;
            return false;
          },
          timeout: const Duration(seconds: 6),
        );
        try {
          expect(fbConn.destination.id, okDirectSsh.id);
          expect(fallbackPrompts, 0);
          expect(
            utf8.decode(await fbConn.client.run('hostname')).trim(),
            'tailcat-peer-e2e',
          );
        } finally {
          fbConn.client.close();
        }
      });
    });
  });
}
