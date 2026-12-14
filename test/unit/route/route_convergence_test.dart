import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/route/route_planner.dart';
import 'package:server_box/core/sync/backup_restore.dart';
import 'package:server_box/core/utils/server_share_codec.dart';
import 'package:server_box/data/model/app/bak/backup2.dart';
import 'package:server_box/data/model/app/share/server_share.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/legacy_spi.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/route_graph.dart';
import 'package:server_box/data/model/route/route_ids.dart';
import 'package:server_box/data/model/server/monitor/monitor_http_credential.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart' as legacy;
import 'package:server_box/data/model/server/ssh_proxy.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/store/pending_ref.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/data/store/sync_recorder.dart';
import 'package:server_box/data/store/sync_records.dart';

import '../../helpers/test_db.dart';

void main() {
  final baseMs = 1700000000000;
  String h(int offset, {int device = 1}) =>
      syncStampOf(ms: BigInt.from(baseMs + offset), device: BigInt.from(device));

  late Directory tmpDir;

  setUpAll(() async {
    tmpDir = await Directory.systemTemp.createTemp('sb-route-conv-');
    Paths.doc = tmpDir.path;
  });

  tearDownAll(() async {
    if (tmpDir.existsSync()) await tmpDir.delete(recursive: true);
  });

  setUp(() async {
    await openTestDb();
    await Stores.setting.init();
    await Stores.history.init();
    ServerSyncRecords.install();
  });

  tearDown(() async {
    await closeTestDb();
  });

  group('Sync convergence, held rows, pending refs, and legacy op replay', () {
    test('out-of-order ops (server -> node -> credential -> tailscale) resolve cleanly', () {
      const tsAcc = TailscaleAccount(id: 't1', name: 'homelab');
      const tsNode = TailscaleNode(id: 'n-ts', name: 'homelab', accountId: 't1');
      const cred = route.SshCredential(
        id: 'c1',
        ownerServerId: 's1',
        user: 'root',
      );
      const sshNode = SshNode(
        id: 'n1',
        ownerServerId: 's1',
        host: '100.64.0.5',
        credentialId: 'c1',
        via: 'n-ts',
      );
      const spi = Spi(
        id: 's1',
        name: 'box',
        routes: [ServerRoute(nodeId: 'n1')],
      );

      // Step 1: server arrives first -> route is pending.
      EntityRecords.instance.write([
        (
          c: 'server',
          id: 's1',
          h: h(100),
          d: {'spi': spi.toJson(), 'container': const <String, Object?>{}, 'pve': null},
        ),
      ]);
      expect(Stores.server.fetchOneRaw('s1')?.routes, [const ServerRoute(nodeId: 'n1')]);
      expect(PendingRefs.serverRoutesOf(SqliteDb.instance, 's1'), hasLength(1));

      // Step 2: sshNode arrives before its credential and before n-ts -> buffered.
      EntityRecords.instance.write([
        (c: 'node', id: 'n1', h: h(200), d: sshNode.toJson()),
        (c: 'node', id: 'n-ts', h: h(201), d: tsNode.toJson()),
      ]);
      expect(Stores.node.fetchOneRaw('n1'), isNull);
      expect(Stores.node.fetchOneRaw('n-ts'), isNull);

      // Step 3: credential and tailscale_account arrive -> full graph materializes.
      EntityRecords.instance.write([
        (c: 'credential', id: 'c1', h: h(300), d: cred.toJson()),
        (
          c: 'tailscale_account',
          id: 't1',
          h: h(301),
          d: tsAcc.toJson(),
        ),
      ]);
      expect(PendingRefs.allPendingNodes(SqliteDb.instance), isEmpty);
      expect(PendingRefs.allNodeVias(SqliteDb.instance), isEmpty);
      expect(PendingRefs.allServerRoutes(SqliteDb.instance), isEmpty);

      final loadedNode = Stores.node.fetchOneRaw('n1') as SshNode?;
      expect(loadedNode?.via, 'n-ts');
      expect(loadedNode?.credentialId, 'c1');
      final loadedTs = Stores.node.fetchOneRaw('n-ts') as TailscaleNode?;
      expect(loadedTs?.accountId, 't1');
    });

    test('tombstone for referenced server/node holds rows and purges once references clear in both arrival orders', () {
      void seedInitial() {
        Stores.server.saveWithOwned(
          const Spi(id: 'A', name: 'Bastion', routes: [ServerRoute(nodeId: 'N_A')]),
          credentials: const [
            route.SshCredential(id: 'C_A', ownerServerId: 'A', user: 'root'),
          ],
          nodes: const [
            SshNode(
              id: 'N_A',
              ownerServerId: 'A',
              host: '10.0.0.1',
              credentialId: 'C_A',
            ),
          ],
        );
        Stores.server.saveWithOwned(
          const Spi(id: 'B', name: 'Target', routes: [ServerRoute(nodeId: 'N_B')]),
          credentials: const [
            route.SshCredential(id: 'C_B', ownerServerId: 'B', user: 'root'),
          ],
          nodes: const [
            SshNode(
              id: 'N_B',
              ownerServerId: 'B',
              host: '10.0.0.2',
              credentialId: 'C_B',
              via: 'N_A',
            ),
          ],
        );
      }

      // Offline edit on Device 1: deletes A (stamps tombstones for A, N_A, C_A, N_B and updates B).
      // Offline edit on Device 2: makes N_B direct (newer stamp than Device 1's tombstone for N_B).
      const directNB = SshNode(
        id: 'N_B',
        ownerServerId: 'B',
        host: '10.0.0.2',
        credentialId: 'C_B',
        via: null,
      );

      // Order 1: A's tombstones arrive while N_B still points to N_A -> A and N_A become held,
      // then Device 2's direct N_B update arrives -> held rows are purged cleanly.
      seedInitial();
      final hDel = h(2000, device: 1);
      final hDirect = h(3000, device: 2);
      EntityRecords.instance.write([
        (c: 'server', id: 'A', h: hDel, d: null),
        (c: 'node', id: 'N_A', h: hDel, d: null),
        (c: 'credential', id: 'C_A', h: hDel, d: null),
      ]);
      expect(Stores.server.fetchOneRaw('A'), isNull);
      expect(HeldRows.heldIds(SqliteDb.instance, 'server'), contains('A'));
      expect(HeldRows.heldIds(SqliteDb.instance, 'node'), contains('N_A'));

      // While N_A is held, planning B fails closed with pendingReference.
      final plannerMid = RoutePlanner(
        nodesById: {for (final n in Stores.node.fetch()) n.id: n},
        credentialsById: {for (final c in Stores.credential.fetch()) c.id: c},
        tailscaleAccountsById: const {},
        heldNodeIds: HeldRows.heldIds(SqliteDb.instance, 'node'),
      );
      expect(
        plannerMid.validate(Stores.server.fetchOneRaw('B')!).hasPendingReference,
        isTrue,
      );

      // Now Device 2's edit making N_B direct arrives -> purges held A, N_A, C_A.
      EntityRecords.instance.write([
        (c: 'node', id: 'N_B', h: hDirect, d: directNB.toJson()),
      ]);
      expect(HeldRows.heldIds(SqliteDb.instance, 'server'), isEmpty);
      expect(HeldRows.heldIds(SqliteDb.instance, 'node'), isEmpty);
      expect(HeldRows.heldIds(SqliteDb.instance, 'credential'), isEmpty);
      expect((Stores.node.fetchOneRaw('N_B') as SshNode).via, isNull);
      final order1Nodes = Stores.node.fetch();
      final order1Servers = Stores.server.fetch();

      // Order 2 (fresh DB): Device 2's direct N_B arrives first, then Device 1's tombstones.
      SqliteDb.instance.execute('DELETE FROM server;');
      SqliteDb.instance.execute('DELETE FROM tombstone;');
      SqliteDb.instance.execute('DELETE FROM sync_record;');
      Stores.server.dropCache();
      Stores.node.dropCache();
      Stores.credential.dropCache();

      seedInitial();
      EntityRecords.instance.write([
        (c: 'node', id: 'N_B', h: hDirect, d: directNB.toJson()),
      ]);
      EntityRecords.instance.write([
        (c: 'server', id: 'A', h: hDel, d: null),
        (c: 'node', id: 'N_A', h: hDel, d: null),
        (c: 'credential', id: 'C_A', h: hDel, d: null),
      ]);
      expect(HeldRows.heldIds(SqliteDb.instance, 'server'), isEmpty);
      expect(HeldRows.heldIds(SqliteDb.instance, 'node'), isEmpty);
      expect(Stores.node.fetch(), order1Nodes);
      expect(Stores.server.fetch(), order1Servers);
    });

    test('a pre-v53 server op arriving before its jump server is lifted again once it arrives', () {
      Map<String, Object?> envelope(LegacySpiData data) => {
        'spi': BackupV2.toJsonValue(data.toJson()),
        'container': const <String, Object?>{},
        'pve': null,
      };
      const target = LegacySpiData(
        base: Spi(id: 's-target', name: 'target'),
        ssh: legacy.SshCredential(ip: '10.0.0.5', user: 'root', pwd: 'pw', jumpIds: ['s-jump']),
      );
      EntityRecords.instance.write([
        (c: 'server', id: target.base.id, h: h(1), d: envelope(target)),
      ]);
      final db = Stores.server.db;
      expect(PendingRefs.allLegacyJumpServers(db), contains(target.base.id));
      Stores.server.dropCache();
      final pending = Stores.server.routePlanner().candidates(
        Stores.server.fetchOne(target.base.id)!,
      );
      expect(pending, isNotEmpty);
      expect(pending.every((c) => c.isPending), isTrue);

      // The jump server itself goes through a proxy: its SSH node is not
      // `RouteIds.sshNode('s-jump')`.
      const proxy = SshProxy(
        id: 'p-jump',
        name: 'jump-proxy',
        type: SshProxyType.socks5,
        host: '127.0.0.1',
        port: 1080,
      );
      const jump = LegacySpiData(
        base: Spi(id: 's-jump', name: 'jump'),
        ssh: legacy.SshCredential(ip: '10.0.0.1', user: 'ops', pwd: 'jp', proxyId: 'p-jump'),
      );
      EntityRecords.instance.write([
        (c: 'ssh_proxy', id: proxy.id, h: h(2), d: proxy.toJson()),
        (c: 'server', id: jump.base.id, h: h(3), d: envelope(jump)),
      ]);

      expect(PendingRefs.allLegacyJumpServers(db), isEmpty);
      Stores.server.dropCache();
      Stores.node.dropCache();
      final planner = Stores.server.routePlanner();
      final candidates = planner.candidates(Stores.server.fetchOne(target.base.id)!);
      expect(candidates, isNotEmpty);
      expect(candidates.any((c) => c.isPending), isFalse);
      final jumpNodes = Stores.server.dialableSshNodeIdsOf(jump.base.id);
      expect(
        candidates.map((c) => c.chain[1].id).toSet(),
        jumpNodes.toSet(),
      );
      expect(candidates.first.chain.last.id, proxy.id);
      // What the first lift left pending is gone with its pending links.
      final ownedSsh = Stores.node.fetchOwnedBy(target.base.id).whereType<SshNode>();
      expect(ownedSsh.every((n) => n.via != null), isTrue);
      expect(
        PendingRefs.allNodeVias(db).keys.where(
          (id) => ownedSsh.every((n) => n.id != id),
        ),
        isEmpty,
      );
    });

    test('replaying a pre-v53 legacy server op never overwrites an object promoted to shared', () {
      // Seed server via legacy save -> deterministic derived IDs.
      Stores.server.saveLegacy(
        const LegacySpiData(
          base: Spi(id: 's-prom', name: 'app'),
          ssh: legacy.SshCredential(ip: '10.0.0.5', user: 'root', pwd: 'old'),
        ),
      );
      final credId = RouteIds.sshCredential('s-prom');
      // Promote credential to shared and edit its password.
      final promoted = Stores.credential.promoteToShared(credId, name: 'Shared Root')
          as route.SshCredential;
      Stores.credential.put(promoted.copyWith(pwd: () => 'new-rotated'));

      // Replay an older pre-v53 op with an even higher HLC carrying the old password.
      EntityRecords.instance.write([
        (
          c: 'server',
          id: 's-prom',
          h: syncStampOf(
            ms: BigInt.from(SyncClock.now() + 60000),
            device: BigInt.from(9),
          ),
          d: {
            'spi': BackupV2.toJsonValue(
              const LegacySpiData(
                base: Spi(id: 's-prom', name: 'app'),
                ssh: legacy.SshCredential(
                  ip: '10.0.0.5',
                  user: 'root',
                  pwd: 'stale-legacy-pw',
                ),
              ).toJson(),
            ),
            'container': const <String, Object?>{},
            'pve': null,
          },
        ),
      ]);

      final after = Stores.credential.fetchOneRaw(credId) as route.SshCredential;
      expect(after.isShared, isTrue);
      expect(after.name, 'Shared Root');
      expect(after.pwd, 'new-rotated');
    });
  });

  group('BackupV2 and ServerShare v5', () {
    test('BackupV2 v53 round-trips servers, credentials, and nodes cleanly', () async {
      Stores.server.saveWithOwned(
        const Spi(
          id: 's1',
          name: 'prod',
          dialMode: DialMode.race,
          routes: [ServerRoute(nodeId: 'n1')],
        ),
        credentials: const [
          route.SshCredential(id: 'c1', ownerServerId: 's1', user: 'admin'),
        ],
        nodes: const [
          SshNode(
            id: 'n1',
            ownerServerId: 's1',
            host: '198.51.100.1',
            port: 2222,
            credentialId: 'c1',
          ),
        ],
      );

      final bak = await BackupArchive.loadFromStore();
      expect(bak.version, BackupV2.formatVer);
      expect(bak.credentials.containsKey('c1'), isTrue);
      expect(bak.nodes.containsKey('n1'), isTrue);
      expect(bak.sshProxies, isEmpty);

      final roundTripped = BackupV2.fromJsonString(bak.toJsonString());
      await closeTestDb();
      await openTestDb();
      await Stores.setting.init();
      await Stores.history.init();

      await roundTripped.restoreStores(force: true);
      final restored = Stores.server.fetchOneRaw('s1')!;
      expect(restored.dialMode, DialMode.race);
      expect(restored.routes, [const ServerRoute(nodeId: 'n1')]);
      expect((Stores.node.fetchOneRaw('n1') as SshNode).port, 2222);
      expect((Stores.credential.fetchOneRaw('c1') as route.SshCredential).user, 'admin');
    });

    test('restoring a legacy v52 BackupV2 lifts proxies/servers and remaps sshKnownHostFingerprints', () async {
      final rawLegacyBak = BackupV2(
        version: 52,
        date: 1700000000000,
        sshProxies: {
          'p1': const SshProxy(
            id: 'p1',
            name: 'Corp SOCKS',
            host: '192.0.2.10',
            port: 1080,
            user: 'u',
            pwd: 'p',
          ),
        },
        spis: {
          's-old': const LegacySpiData(
            base: Spi(id: 's-old', name: 'legacy-srv'),
            ssh: legacy.SshCredential(
              ip: '10.0.0.7',
              user: 'root',
              proxyId: 'p1',
            ),
          ).toJson(),
        },
        snippets: const {},
        keys: const {},
        container: const {},
        history: const {},
        settings: const {
          'sshKnownHostFingerprints': {
            's-old::ssh-ed25519': 'SHA256:legacy-fp',
          },
        },
      );
      final legacyBak = BackupV2.fromJsonString(rawLegacyBak.toJsonString());

      await legacyBak.restoreStores(force: true);

      final srv = Stores.server.fetchOneRaw('s-old')!;
      expect(srv.routes, hasLength(1));
      final nodeId = srv.routes.single.nodeId;
      expect(nodeId, RouteIds.sshNode('s-old', via: 'p1'));
      final node = Stores.node.fetchOneRaw(nodeId) as SshNode;
      expect(node.via, 'p1');
      expect(Stores.node.fetchOneRaw('p1'), isA<ProxyNode>());

      // Known host fingerprint was remapped onto the derived node id.
      final fps = Stores.setting.sshKnownHostFingerprints.get();
      expect(fps['$nodeId::ssh-ed25519'], 'SHA256:legacy-fp');
      expect(fps.containsKey('s-old::ssh-ed25519'), isFalse);
    });

    test('ServerShare v5 inlines shared nodes/credentials, omits jump/tailscale routes, and installs cleanly', () {
      Stores.tailscaleAccount.put(const TailscaleAccount(id: 't1', name: 'ts'));
      Stores.node.put(const TailscaleNode(id: 'n-ts', name: 'ts', accountId: 't1'));
      Stores.credential.put(
        const route.ProxyCredential(
          id: 'c-proxy',
          name: 'Corp Proxy Auth',
          user: 'pu',
          pwd: 'pp',
        ),
      );
      Stores.node.put(
        const ProxyNode(
          id: 'n-proxy',
          name: 'Corp Proxy',
          type: ProxyType.socks5,
          host: '192.0.2.50',
          port: 1080,
          credentialId: 'c-proxy',
        ),
      );
      Stores.server.saveWithOwned(
        const Spi(id: 'bastion', name: 'Bastion', routes: [ServerRoute(nodeId: 'n-bastion')]),
        credentials: const [
          route.SshCredential(id: 'c-bastion', ownerServerId: 'bastion', user: 'root'),
        ],
        nodes: const [
          SshNode(
            id: 'n-bastion',
            ownerServerId: 'bastion',
            host: '10.1.0.1',
            credentialId: 'c-bastion',
          ),
        ],
      );

      // Server with 3 routes: via shared proxy (kept & inlined), via bastion (omitted), via tailscale (omitted).
      Stores.server.saveWithOwned(
        const Spi(
          id: 'app',
          name: 'App',
          routes: [
            ServerRoute(nodeId: 'n-via-proxy'),
            ServerRoute(nodeId: 'n-via-bastion'),
            ServerRoute(nodeId: 'n-via-ts'),
          ],
        ),
        credentials: const [
          route.SshCredential(id: 'c-app', ownerServerId: 'app', user: 'deploy', pwd: 'secret'),
        ],
        nodes: const [
          SshNode(
            id: 'n-via-proxy',
            ownerServerId: 'app',
            host: '10.0.0.5',
            credentialId: 'c-app',
            via: 'n-proxy',
          ),
          SshNode(
            id: 'n-via-bastion',
            ownerServerId: 'app',
            host: '10.0.0.5',
            credentialId: 'c-app',
            via: 'n-bastion',
          ),
          SshNode(
            id: 'n-via-ts',
            ownerServerId: 'app',
            host: '100.64.0.5',
            credentialId: 'c-app',
            via: 'n-ts',
          ),
        ],
      );

      final app = Stores.server.fetchOneRaw('app')!;
      expect(
        ServerShare.omissionsOf(app),
        unorderedEquals([ServerShareOmission.jumpServer, ServerShareOmission.tailscale]),
      );
      expect(ServerShare.canShare(app), isTrue);

      final share = ServerShare.of(app);
      expect(share.version, ServerShare.formatVer);
      expect(share.spi.routes, hasLength(1));
      expect(share.carriesSecret, isTrue);
      // Shared proxy + proxy credential were inlined as owned copies.
      expect(
        share.decodedNodes.every((n) => n.isOwned && n.name == null),
        isTrue,
      );
      expect(
        share.decodedCredentials.every((c) => c.isOwned && c.name == null),
        isTrue,
      );

      // Encode -> decode -> install onto the same DB (tests ID collision rewriting).
      final encoded = ServerShareCodec.encode(share, '123456', ShareCarrier.file);
      final decoded = ServerShareCodec.decode(encoded, password: '123456');
      final result = ServerShareInstaller.install(decoded);
      expect(result.spi.id, isNot('app'));
      expect(result.spi.routes, hasLength(1));
      final installedDest =
          Stores.node.fetchOneRaw(result.spi.routes.single.nodeId) as SshNode;
      expect(installedDest.ownerServerId, result.spi.id);
      expect(installedDest.host, '10.0.0.5');
      final installedProxy = Stores.node.fetchOneRaw(installedDest.via!) as ProxyNode;
      expect(installedProxy.ownerServerId, result.spi.id);
      expect(installedProxy.host, '192.0.2.50');

      // A server with ONLY a jump route cannot be shared (no remaining routes).
      Stores.server.saveWithOwned(
        const Spi(id: 'jump-only', name: 'JumpOnly', routes: [ServerRoute(nodeId: 'n-jo')]),
        credentials: const [
          route.SshCredential(id: 'c-jo', ownerServerId: 'jump-only', user: 'root'),
        ],
        nodes: const [
          SshNode(
            id: 'n-jo',
            ownerServerId: 'jump-only',
            host: '10.0.0.99',
            credentialId: 'c-jo',
            via: 'n-bastion',
          ),
        ],
      );
      final jumpOnly = Stores.server.fetchOneRaw('jump-only')!;
      expect(ServerShare.canShare(jumpOnly), isFalse);
      expect(
        () => ServerShareInstaller.install(ServerShare.of(jumpOnly)),
        throwsA(isA<RouteValidationException>()),
      );

      // findExistingShare matches v5 route-based shares by endpoint even when
      // ID differs.
      final diffIdShare = share.copyWith(spi: share.spi.copyWith(id: 'other-id'));
      expect(ServerShareInstaller.findExistingShare(diffIdShare)?.id, 'app');

      // A malformed v5 share whose node references a missing `via` must fail
      // validation instead of silently downgrading to direct.
      final badShare = ServerShare(
        version: ServerShare.formatVer,
        spi: const Spi(
          id: 'bad-share',
          name: 'BadShare',
          routes: [ServerRoute(nodeId: 'n-bad')],
        ),
        credentials: [
          const route.SshCredential(
            id: 'c-bad',
            ownerServerId: 'bad-share',
            user: 'root',
          ).toJson(),
        ],
        nodes: [
          const SshNode(
            id: 'n-bad',
            ownerServerId: 'bad-share',
            host: '10.0.0.50',
            credentialId: 'c-bad',
            via: 'missing-hop',
          ).toJson(),
        ],
      );
      expect(
        () => ServerShareInstaller.install(badShare),
        throwsA(isA<RouteValidationException>()),
      );
    });

    test('v53 node tombstone arriving before dependent node stays fail-closed and never downgrades to direct', () {
      String stamp(int offset) =>
          syncStampOf(ms: BigInt.from(1700000000000 + offset), device: BigInt.one);
      EntityRecords.instance.write([
        (c: 'node', id: 'n-hop-deleted', h: stamp(1), d: null),
      ]);
      EntityRecords.instance.write([
        (
          c: 'server',
          id: 's-dep',
          h: stamp(2),
          d: {
            'spi': const Spi(
              id: 's-dep',
              name: 'Dep',
              routes: [ServerRoute(nodeId: 'n-dep')],
            ).toJson(),
            'container': const <String, Object?>{},
            'pve': null,
          },
        ),
        (
          c: 'credential',
          id: 'c-dep',
          h: stamp(3),
          d: const route.SshCredential(
            id: 'c-dep',
            ownerServerId: 's-dep',
            user: 'root',
          ).toJson(),
        ),
        (
          c: 'node',
          id: 'n-dep',
          h: stamp(4),
          d: const SshNode(
            id: 'n-dep',
            ownerServerId: 's-dep',
            host: '10.0.0.80',
            credentialId: 'c-dep',
            via: 'n-hop-deleted',
          ).toJson(),
        ),
      ]);

      // Pending via must remain intact so RoutePlanner fails closed.
      final db = SqliteDb.instance;
      expect(PendingRefs.nodeViaOf(db, 'n-dep'), 'n-hop-deleted');
      final planner = RoutePlanner(
        nodesById: {for (final n in Stores.node.fetch()) n.id: n},
        credentialsById: {for (final c in Stores.credential.fetch()) c.id: c},
        tailscaleAccountsById: const {},
        heldNodeIds: HeldRows.heldIds(db, 'node'),
        pendingNodeVias: PendingRefs.allNodeVias(db),
      );
      final res = planner.validate(Stores.server.fetchOneRaw('s-dep')!);
      expect(res.hasPendingReference, isTrue);
    });

    test('v53 BackupV2 restore handles swapped shared node names cleanly', () async {
      Stores.node.put(
        const ProxyNode(
          id: 'p-a',
          name: 'Alpha',
          type: ProxyType.socks5,
          host: '10.0.0.1',
          port: 1080,
        ),
      );
      Stores.node.put(
        const ProxyNode(
          id: 'p-b',
          name: 'Beta',
          type: ProxyType.socks5,
          host: '10.0.0.2',
          port: 1080,
        ),
      );

      final swapped = BackupV2(
        version: BackupV2.formatVer,
        date: DateTime.now().millisecondsSinceEpoch,
        spis: const {},
        snippets: const {},
        keys: const {},
        container: const {},
        history: const {},
        settings: const {},
        nodes: {
          'p-a': const ProxyNode(
            id: 'p-a',
            name: 'Beta',
            type: ProxyType.socks5,
            host: '10.0.0.1',
            port: 1080,
          ).toJson(),
          'p-b': const ProxyNode(
            id: 'p-b',
            name: 'Alpha',
            type: ProxyType.socks5,
            host: '10.0.0.2',
            port: 1080,
          ).toJson(),
        },
      );

      await swapped.restoreStores(force: true);
      expect(Stores.node.fetchOneRaw('p-a')?.name, 'Beta');
      expect(Stores.node.fetchOneRaw('p-b')?.name, 'Alpha');
    });

    test('legacy server sync op rehomes host keys unstamped and drops caches on orphan cleanup', () {
      SyncedStores.install();
      Stores.server.saveLegacy(
        const LegacySpiData(
          base: Spi(id: 's-leg', name: 'Legacy'),
          ssh: legacy.SshCredential(
            ip: '10.0.0.10',
            alterUrl: 'root@alt.example.com:22',
          ),
        ),
      );
      final primaryId = RouteIds.sshNode('s-leg');
      final altId = RouteIds.sshNodeAlt('s-leg');
      Stores.setting.sshKnownHostFingerprints.put({
        '$primaryId::ssh-ed25519': 'SHA256:cHJpbWFyeQ',
        '$altId::ssh-ed25519': 'SHA256:YWx0',
      });
      final settingStampBefore =
          SyncRecorder.stampsOf([('kv:setting', 'sshKnownHostFingerprints')])[(
            'kv:setting',
            'sshKnownHostFingerprints',
          )];
      // Warm caches before sync op arrives.
      expect(Stores.node.fetchOneRaw(altId), isNotNull);

      final opHlc = syncStampOf(
        ms: BigInt.from(DateTime.now().millisecondsSinceEpoch + 60000),
        device: BigInt.from(99),
      );
      final legacySpi = const LegacySpiData(
        base: Spi(id: 's-leg', name: 'Legacy'),
        ssh: legacy.SshCredential(ip: '10.0.0.10'),
      ).toJson();
      final touched = EntityRecords.instance.write([
        (
          h: opHlc,
          c: 'server',
          id: 's-leg',
          d: {'spi': legacySpi, 'container': const <String, Object?>{}, 'pve': null},
        ),
      ]);

      // Orphaned alt node was cleaned up and node cache reflects its removal.
      expect(touched, contains('node'));
      expect(Stores.node.fetchOneRaw(altId), isNull);
      // Host keys rehomed without advancing kv:setting:sshKnownHostFingerprints HLC.
      final known = Stores.setting.sshKnownHostFingerprints.get();
      expect(known, {'$primaryId::ssh-ed25519': 'SHA256:cHJpbWFyeQ'});
      final settingStampAfter =
          SyncRecorder.stampsOf([('kv:setting', 'sshKnownHostFingerprints')])[(
            'kv:setting',
            'sshKnownHostFingerprints',
          )];
      expect(settingStampAfter, settingStampBefore);
    });

    test('multi-jump pre-v53 server converges across arrival orders and clearForServer/clearAll purge kept ops', () {
      SyncedStores.install();
      final db = SqliteDb.instance;

      final targetLegacy = const LegacySpiData(
        base: Spi(id: 's-multi-jump', name: 'MultiJump'),
        ssh: legacy.SshCredential(
          ip: '10.0.0.99',
          jumpIds: ['j-1', 'j-2'],
        ),
      ).toJson();
      final j1Legacy = const LegacySpiData(
        base: Spi(id: 'j-1', name: 'Jump1'),
        ssh: legacy.SshCredential(ip: '10.0.0.1'),
      ).toJson();
      final j2Legacy = const LegacySpiData(
        base: Spi(id: 'j-2', name: 'Jump2'),
        ssh: legacy.SshCredential(ip: '10.0.0.2'),
      ).toJson();

      // Target arrives first, then secondary jump j-2, then primary jump j-1.
      EntityRecords.instance.write([
        (
          h: h(10),
          c: 'server',
          id: 's-multi-jump',
          d: {'spi': targetLegacy, 'container': const <String, Object?>{}, 'pve': null},
        ),
      ]);
      expect(PendingRefs.allLegacyJumpServers(db).containsKey('s-multi-jump'), isTrue);

      EntityRecords.instance.write([
        (
          h: h(20),
          c: 'server',
          id: 'j-2',
          d: {'spi': j2Legacy, 'container': const <String, Object?>{}, 'pve': null},
        ),
      ]);
      // Still waiting for j-1 so multi-jump target will converge once j-1 arrives.
      expect(PendingRefs.allLegacyJumpServers(db).containsKey('s-multi-jump'), isTrue);
      final afterJ2 = Stores.server.fetchOne('s-multi-jump')!;
      expect(afterJ2.routes, hasLength(1));

      EntityRecords.instance.write([
        (
          h: h(30),
          c: 'server',
          id: 'j-1',
          d: {'spi': j1Legacy, 'container': const <String, Object?>{}, 'pve': null},
        ),
      ]);
      // Both jump servers arrived: target replayed to 2 jump routes and cleared.
      expect(PendingRefs.allLegacyJumpServers(db).containsKey('s-multi-jump'), isFalse);
      final afterBoth = Stores.server.fetchOne('s-multi-jump')!;
      expect(afterBoth.routes, hasLength(2));

      // Verify clearForServer and clearAll both remove legacyJumpServer records.
      PendingRefs.setLegacyJumpServer(db, 's-clear-a', {'h': h(40), 'spi': targetLegacy});
      PendingRefs.setLegacyJumpServer(db, 's-clear-b', {'h': h(41), 'spi': targetLegacy});
      PendingRefs.clearForServer(db, 's-clear-a');
      expect(PendingRefs.allLegacyJumpServers(db).containsKey('s-clear-a'), isFalse);
      expect(PendingRefs.allLegacyJumpServers(db).containsKey('s-clear-b'), isTrue);
      PendingRefs.clearAll(db);
      expect(PendingRefs.allLegacyJumpServers(db), isEmpty);
    });

    test('chained legacy jumps T -> J -> K(via proxy P) converge across (T, J, K) order', () {
      SyncedStores.install();
      final db = SqliteDb.instance;

      const proxy = SshProxy(
        id: 'p-chain',
        name: 'ChainProxy',
        host: '10.9.0.1',
        port: 1080,
      );
      final kLegacy = const LegacySpiData(
        base: Spi(id: 'k-chain', name: 'K'),
        ssh: legacy.SshCredential(ip: '10.0.0.3', proxyId: 'p-chain'),
      ).toJson();
      final jLegacy = const LegacySpiData(
        base: Spi(id: 'j-chain', name: 'J'),
        ssh: legacy.SshCredential(ip: '10.0.0.2', jumpIds: ['k-chain']),
      ).toJson();
      final tLegacy = const LegacySpiData(
        base: Spi(id: 't-chain', name: 'T'),
        ssh: legacy.SshCredential(ip: '10.0.0.1', jumpIds: ['j-chain']),
      ).toJson();

      // Arrive out of order: T, then J, then K, then proxy P.
      EntityRecords.instance.write([
        (
          h: h(10),
          c: 'server',
          id: 't-chain',
          d: {'spi': tLegacy, 'container': const <String, Object?>{}, 'pve': null},
        ),
      ]);
      expect(PendingRefs.allLegacyJumpServers(db), contains('t-chain'));

      EntityRecords.instance.write([
        (
          h: h(20),
          c: 'server',
          id: 'j-chain',
          d: {'spi': jLegacy, 'container': const <String, Object?>{}, 'pve': null},
        ),
      ]);
      // J is still pending K, so T must stay retained and NOT complete against J's provisional node.
      expect(PendingRefs.allLegacyJumpServers(db), contains('j-chain'));
      expect(PendingRefs.allLegacyJumpServers(db), contains('t-chain'));

      EntityRecords.instance.write([
        (
          h: h(30),
          c: 'server',
          id: 'k-chain',
          d: {'spi': kLegacy, 'container': const <String, Object?>{}, 'pve': null},
        ),
      ]);
      EntityRecords.instance.write([
        (
          h: h(40),
          c: 'ssh_proxy',
          id: 'p-chain',
          d: proxy.toJson(),
        ),
      ]);

      expect(PendingRefs.allLegacyJumpServers(db), isEmpty);
      expect(PendingRefs.allNodeVias(db), isEmpty);
      final tServer = Stores.server.fetchOne('t-chain')!;
      final planner = RoutePlanner(
        nodesById: {for (final n in Stores.node.fetch()) n.id: n},
        credentialsById: {for (final c in Stores.credential.fetch()) c.id: c},
        tailscaleAccountsById: const {},
        pendingNodeVias: PendingRefs.allNodeVias(db),
      );
      final candidates = planner.candidates(tServer, allowed: const {NodeKind.ssh});
      expect(candidates, hasLength(1));
      expect(candidates.first.isPending, isFalse);
      // Full hop chain from target outward: J -> K -> P.
      expect(candidates.first.hops.map((n) => n.kind).toList(), [
        NodeKind.ssh,
        NodeKind.ssh,
        NodeKind.proxy,
      ]);
    });

    test('legacy server replay does not restore pending via on a monitor node edited direct by newer v53 op', () {
      SyncedStores.install();
      final db = SqliteDb.instance;

      final targetLegacy = const LegacySpiData(
        base: Spi(id: 's-lww-mon', name: 'LwwMon'),
        ssh: legacy.SshCredential(ip: '10.0.0.50', jumpIds: ['j-lww']),
        monitorHttp: MonitorHttpCredential(
          addr: 'https://10.0.0.50:3770',
          tailscaleAccountId: 'ts-missing',
        ),
      ).toJson();
      final jumpLegacy = const LegacySpiData(
        base: Spi(id: 'j-lww', name: 'JumpLww'),
        ssh: legacy.SshCredential(ip: '10.0.0.51'),
      ).toJson();

      EntityRecords.instance.write([
        (
          h: h(10),
          c: 'server',
          id: 's-lww-mon',
          d: {'spi': targetLegacy, 'container': const <String, Object?>{}, 'pve': null},
        ),
      ]);
      final monNodeId = RouteIds.monitorNode(
        's-lww-mon',
        via: RouteIds.tailscaleNode('ts-missing'),
      );
      expect(PendingRefs.allNodeVias(db)[monNodeId], isNotNull);

      // A newer v53 node op updates Monitor node M to direct (clears via).
      final existingMon = Stores.node.fetchOne(monNodeId) as MonitorNode;
      final directMon = existingMon.copyWith(via: () => null);
      EntityRecords.instance.write([
        (
          h: h(20),
          c: 'node',
          id: monNodeId,
          d: directMon.toJson(),
        ),
      ]);
      expect(PendingRefs.allNodeVias(db)[monNodeId], isNull);

      // Jump server arrives, triggering replay of `s-lww-mon` at h(10).
      EntityRecords.instance.write([
        (
          h: h(30),
          c: 'server',
          id: 'j-lww',
          d: {'spi': jumpLegacy, 'container': const <String, Object?>{}, 'pve': null},
        ),
      ]);

      // Monitor node M must stay direct with no restored pending via ref.
      expect(PendingRefs.allNodeVias(db)[monNodeId], isNull);
      final monAfter = Stores.node.fetchOne(monNodeId) as MonitorNode;
      expect(monAfter.via, isNull);
      final serverAfter = Stores.server.fetchOne('s-lww-mon')!;
      final monCandidates = RoutePlanner(
        nodesById: {for (final n in Stores.node.fetch()) n.id: n},
        credentialsById: {for (final c in Stores.credential.fetch()) c.id: c},
        tailscaleAccountsById: const {},
        pendingNodeVias: PendingRefs.allNodeVias(db),
      ).candidates(
        serverAfter,
        allowed: const {NodeKind.monitor},
      );
      expect(monCandidates, hasLength(1));
      expect(monCandidates.first.isPending, isFalse);
    });
  });
}
