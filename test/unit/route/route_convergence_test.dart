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
          d: {'spi': spi.toRouteJson(), 'container': const <String, Object?>{}, 'pve': null},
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

    test('replaying a pre-v53 legacy server op never overwrites an object promoted to shared', () {
      // Seed server via legacy put -> deterministic derived IDs.
      Stores.server.put(
        const Spi(
          id: 's-prom',
          name: 'app',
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
              const Spi(
                id: 's-prom',
                name: 'app',
                ssh: legacy.SshCredential(
                  ip: '10.0.0.5',
                  user: 'root',
                  pwd: 'stale-legacy-pw',
                ),
              ),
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
      expect(bak.version, 53);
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
          's-old': const Spi(
            id: 's-old',
            name: 'legacy-srv',
            ssh: legacy.SshCredential(
              ip: '10.0.0.7',
              user: 'root',
              proxyId: 'p1',
            ),
          ),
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
        throwsA(isA<SpiValidationException>()),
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
        throwsA(isA<SpiValidationException>()),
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
            ).toRouteJson(),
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
      Stores.server.put(
        const Spi(
          id: 's-leg',
          name: 'Legacy',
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
      final legacySpi = const Spi(
        id: 's-leg',
        name: 'Legacy',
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

    test('ServerShareCodec.decode rejects malformed bundled nodes and unknown proxy types before install', () {
      final badNodeShare = ServerShare(
        version: ServerShare.formatVer,
        spi: const Spi(id: 's1', name: 'Bad', routes: [ServerRoute(nodeId: 'n1')]),
        nodes: const [<String, dynamic>{}],
      );
      final encodedBad = ServerShareCodec.encode(badNodeShare, '123456', ShareCarrier.file);
      expect(
        () => ServerShareCodec.decode(encodedBad, password: '123456'),
        throwsA(isA<ServerShareUnreadableException>()),
      );

      final socks4Share = ServerShare(
        version: ServerShare.formatVer,
        spi: const Spi(id: 's1', name: 'Socks4', routes: [ServerRoute(nodeId: 'n1')]),
        nodes: const [
          {
            'id': 'p1',
            'kind': 'proxy',
            'type': 'socks4',
            'host': '10.0.0.1',
            'port': 1080,
          },
        ],
      );
      final encodedSocks4 = ServerShareCodec.encode(socks4Share, '123456', ShareCarrier.file);
      expect(
        () => ServerShareCodec.decode(encodedSocks4, password: '123456'),
        throwsA(isA<ServerShareUnreadableException>()),
      );
    });

    test('late proxy-backed bastion resolves pending legacy jump by server ID', () {
      // Target arrives before bastion; bastion itself goes via a shared proxy.
      Stores.node.put(
        const ProxyNode(
          id: 'p-corp',
          name: 'Corp',
          type: ProxyType.socks5,
          host: '10.0.0.99',
          port: 1080,
        ),
      );
      final t1 = syncStampOf(ms: BigInt.from(baseMs + 100), device: BigInt.from(2));
      final t2 = syncStampOf(ms: BigInt.from(baseMs + 200), device: BigInt.from(2));
      EntityRecords.instance.write([
        (
          h: t1,
          c: 'server',
          id: 'target',
          d: {
            'spi': const Spi(
              id: 'target',
              name: 'Target',
              ssh: legacy.SshCredential(ip: '10.0.0.5', jumpIds: ['bastion']),
            ).toJson(),
            'container': const <String, Object?>{},
            'pve': null,
          },
        ),
      ]);
      // Target is currently blocked on the missing bastion.
      final targetNodeId = Stores.server.fetchOneRaw('target')!.routes.single.nodeId;
      expect(PendingRefs.nodeViaOf(SqliteDb.instance, targetNodeId), isNotNull);

      // Now bastion arrives, routed through `p-corp` (non-direct SSH node ID!).
      EntityRecords.instance.write([
        (
          h: t2,
          c: 'server',
          id: 'bastion',
          d: {
            'spi': const Spi(
              id: 'bastion',
              name: 'Bastion',
              ssh: legacy.SshCredential(ip: '10.0.0.2', proxyId: 'p-corp'),
            ).toJson(),
            'container': const <String, Object?>{},
            'pve': null,
          },
        ),
      ]);
      final bastionNodeId = RouteIds.sshNode('bastion', via: 'p-corp');
      expect(PendingRefs.nodeViaOf(SqliteDb.instance, targetNodeId), isNull);
      expect(Stores.node.fetchOneRaw(targetNodeId)?.via, bastionNodeId);
    });

    test('BackupV2 export preserves unresolved pending node via across restore', () async {
      Stores.server.saveWithOwned(
        const Spi(id: 's-pend', name: 'Pending', routes: [ServerRoute(nodeId: 'n-ssh')]),
        credentials: const [route.SshCredential(id: 'c-ssh', ownerServerId: 's-pend', user: 'root')],
        nodes: const [
          SshNode(id: 'n-ssh', ownerServerId: 's-pend', host: '10.0.0.5', credentialId: 'c-ssh'),
        ],
      );
      PendingRefs.setNodeVia(SqliteDb.instance, 'n-ssh', 'p-missing');

      final bak = await BackupArchive.loadFromStore();
      final exportedNode = bak.nodes['n-ssh'] as Map;
      expect(exportedNode['via'], 'p-missing');

      // Restore onto a fresh DB -> pending via stays fail-closed, not direct!
      await closeTestDb();
      await openTestDb();
      await Stores.setting.init();
      await Stores.history.init();
      await bak.restoreStores(force: true);
      expect(Stores.node.fetchOneRaw('n-ssh')?.via, isNull);
      expect(PendingRefs.nodeViaOf(SqliteDb.instance, 'n-ssh'), 'p-missing');
    });

    test('BackupV2 merge reserves names of local-winning shared nodes', () async {
      Stores.node.put(
        const ProxyNode(id: 'p-a', name: 'Alpha', type: ProxyType.socks5, host: '10.0.0.1', port: 1080),
      );
      SqliteDb.instance.execute(
        "UPDATE node SET updated_at = 3000 WHERE id = 'p-a';",
      );
      Stores.node.dropCache();

      final incoming = BackupV2(
        version: BackupV2.formatVer,
        date: 2500,
        spis: const {},
        snippets: const {},
        keys: const {},
        container: const {},
        history: const {},
        settings: const {},
        nodes: {
          'p-a': const ProxyNode(
            id: 'p-a',
            name: 'Gamma',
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
          StoreDefaults.defaultLastUpdateTsKey: {'p-a': 2000, 'p-b': 2500},
        },
      );

      await incoming.restoreStores(force: false);
      expect(Stores.node.fetchOneRaw('p-a')?.name, 'Alpha');
      final b = Stores.node.fetchOneRaw('p-b');
      expect(b, isNotNull);
      expect(b!.name, isNot('Alpha'));
    });

    test('non-forced merge keeps newer owned node of a held server over older backup', () async {
      Stores.server.saveWithOwned(
        const Spi(id: 's-hs', name: 'HeldOwner', routes: [ServerRoute(nodeId: 'n-hs')]),
        credentials: const [route.SshCredential(id: 'c-hs', ownerServerId: 's-hs', user: 'newuser')],
        nodes: const [
          SshNode(id: 'n-hs', ownerServerId: 's-hs', host: '10.0.0.99', credentialId: 'c-hs'),
        ],
      );
      // Another live server depends on `n-hs` so `s-hs` remains held.
      Stores.server.saveWithOwned(
        const Spi(id: 's-dep-hs', name: 'Dep', routes: [ServerRoute(nodeId: 'n-dep-hs')]),
        credentials: const [route.SshCredential(id: 'c-dep-hs', ownerServerId: 's-dep-hs', user: 'root')],
        nodes: const [
          SshNode(id: 'n-dep-hs', ownerServerId: 's-dep-hs', host: '10.0.0.50', credentialId: 'c-dep-hs', via: 'n-hs'),
        ],
      );
      SqliteDb.instance.execute("UPDATE node SET updated_at = 2000 WHERE id = 'n-hs';");
      SqliteDb.instance.execute("UPDATE credential SET updated_at = 2000 WHERE id = 'c-hs';");
      HeldRows.markHeld(SqliteDb.instance, 'server', 's-hs');
      Stores.node.dropCache();
      Stores.credential.dropCache();

      final olderBackup = BackupV2(
        version: BackupV2.formatVer,
        date: 1000,
        spis: const {},
        snippets: const {},
        keys: const {},
        container: const {},
        history: const {},
        settings: const {},
        nodes: {
          'n-hs': const SshNode(
            id: 'n-hs',
            ownerServerId: 's-hs',
            host: '10.0.0.1',
            credentialId: 'c-hs',
          ).toJson(),
          StoreDefaults.defaultLastUpdateTsKey: {'n-hs': 1000},
        },
        credentials: {
          'c-hs': const route.SshCredential(
            id: 'c-hs',
            ownerServerId: 's-hs',
            user: 'olduser',
          ).toJson(),
          StoreDefaults.defaultLastUpdateTsKey: {'c-hs': 1000},
        },
      );
      await olderBackup.restoreStores(force: false);
      final hostRow = SqliteDb.instance
          .select("SELECT host FROM node WHERE id = 'n-hs';")
          .single;
      expect(hostRow['host'], '10.0.0.99');
    });

    test('late bastion with alterUrl rebuilds all target jump alternatives and canonical edit clears nodeJump', () async {
      final t1 = syncStampOf(ms: BigInt.from(baseMs + 100), device: BigInt.from(3));
      final t2 = syncStampOf(ms: BigInt.from(baseMs + 200), device: BigInt.from(3));
      EntityRecords.instance.write([
        (
          h: t1,
          c: 'server',
          id: 'target-alt',
          d: {
            'spi': const Spi(
              id: 'target-alt',
              name: 'TargetAlt',
              ssh: legacy.SshCredential(ip: '10.0.0.5', jumpIds: ['bastion-alt']),
            ).toJson(),
            'container': const <String, Object?>{},
            'pve': null,
          },
        ),
      ]);
      // Export + restore to verify `pendingJumpIds` survives BackupV2 round-trip.
      final bak = await BackupArchive.loadFromStore();
      await closeTestDb();
      await openTestDb();
      await Stores.setting.init();
      await Stores.history.init();
      ServerSyncRecords.install();
      await bak.restoreStores(force: true);

      final pendingNodeId = Stores.server.fetchOneRaw('target-alt')!.routes.single.nodeId;
      expect(PendingRefs.allNodeJumps(SqliteDb.instance)[pendingNodeId], ['bastion-alt']);

      // Bastion arrives with both primary IP and alterUrl -> target gets both routes!
      EntityRecords.instance.write([
        (
          h: t2,
          c: 'server',
          id: 'bastion-alt',
          d: {
            'spi': const Spi(
              id: 'bastion-alt',
              name: 'BastionAlt',
              ssh: legacy.SshCredential(
                ip: '10.0.0.2',
                alterUrl: 'root@bastion-alt.example.com:22',
              ),
            ).toJson(),
            'container': const <String, Object?>{},
            'pve': null,
          },
        ),
      ]);
      final resolvedTarget = Stores.server.fetchOneRaw('target-alt')!;
      expect(resolvedTarget.routes, hasLength(2));
      final vias = [
        for (final r in resolvedTarget.routes)
          Stores.node.fetchOneRaw(r.nodeId)?.via,
      ];
      expect(vias, [
        RouteIds.sshNode('bastion-alt'),
        RouteIds.sshNodeAlt('bastion-alt'),
      ]);

      // Canonical direct node write must clear any pending nodeJump metadata.
      PendingRefs.setNodeJump(SqliteDb.instance, pendingNodeId, ['other-bastion']);
      final currentNode = Stores.node.fetchOneRaw(pendingNodeId)! as SshNode;
      Stores.node.put(currentNode.copyWith(via: () => null));
      expect(PendingRefs.allNodeJumps(SqliteDb.instance)[pendingNodeId], isNull);
    });

    test('ServerShareInstaller rejects enabled SSH node via blank TailcatNode and deep chains validate fast', () {
      final blankTcShare = ServerShare(
        version: ServerShare.formatVer,
        spi: const Spi(
          id: 's-blank-tc',
          name: 'BlankTc',
          routes: [ServerRoute(nodeId: 'n-ssh')],
        ),
        credentials: [
          const route.SshCredential(id: 'c-ssh', ownerServerId: 's-blank-tc', user: 'root').toJson(),
        ],
        nodes: [
          const TailcatNode(id: 'n-tc', ownerServerId: 's-blank-tc', address: '').toJson(),
          const SshNode(
            id: 'n-ssh',
            ownerServerId: 's-blank-tc',
            host: '',
            credentialId: 'c-ssh',
            via: 'n-tc',
          ).toJson(),
        ],
      );
      expect(
        () => ServerShareInstaller.install(blankTcShare),
        throwsA(isA<SpiValidationException>()),
      );

      // Nonblank display host ('tailcat') with blank enabled TailcatNode must
      // also be rejected.
      final displayHostBlankTcShare = ServerShare(
        version: ServerShare.formatVer,
        spi: const Spi(
          id: 's-blank-tc-host',
          name: 'BlankTcHost',
          routes: [ServerRoute(nodeId: 'n-ssh')],
        ),
        credentials: [
          const route.SshCredential(id: 'c-ssh', ownerServerId: 's-blank-tc-host', user: 'root').toJson(),
        ],
        nodes: [
          const TailcatNode(id: 'n-tc', ownerServerId: 's-blank-tc-host', address: '').toJson(),
          const SshNode(
            id: 'n-ssh',
            ownerServerId: 's-blank-tc-host',
            host: 'tailcat',
            credentialId: 'c-ssh',
            via: 'n-tc',
          ).toJson(),
        ],
      );
      expect(
        () => ServerShareInstaller.install(displayHostBlankTcShare),
        throwsA(isA<SpiValidationException>()),
      );

      // Verify O(V+R) RoutePlanner validation on a 250-node chain with 250 routes.
      final nodes = <String, Node>{};
      final routes = <ServerRoute>[];
      for (var i = 0; i < 250; i++) {
        final id = 'n-$i';
        nodes[id] = SshNode(
          id: id,
          ownerServerId: 's-deep',
          host: '10.0.0.1',
          credentialId: 'c-deep',
          via: i == 0 ? null : 'n-${i - 1}',
        );
        routes.add(ServerRoute(nodeId: id));
      }
      final planner = RoutePlanner(
        nodesById: nodes,
        credentialsById: const {
          'c-deep': route.SshCredential(id: 'c-deep', ownerServerId: 's-deep', user: 'root'),
        },
        tailscaleAccountsById: const {},
      );
      final res = planner.validate(
        Spi(id: 's-deep', name: 'Deep', routes: routes),
      );
      expect(res.isValid, isTrue);
      expect(res.warnings, isNotEmpty);
    });

    test('restored pendingJumpIds expands alternate bastion even when guessed via already exists', () async {
      // Save target A with jumpIds=[B, C] while both are missing, then export
      // A while B and C already exist in the archive with A still carrying
      // pendingJumpIds=[B, C] and guessed via=RouteIds.sshNode(B).
      Stores.server.put(
        const Spi(
          id: 'srv-a',
          name: 'SrvA',
          ssh: legacy.SshCredential(ip: '10.0.0.10', jumpIds: ['srv-b', 'srv-c']),
        ),
      );
      final pendingAId = Stores.server.fetchOneRaw('srv-a')!.routes.single.nodeId;
      expect(PendingRefs.allNodeJumps(SqliteDb.instance)[pendingAId], ['srv-b', 'srv-c']);

      // Add B and C directly to a backup where A still has pendingJumpIds=[srv-b, srv-c].
      final bakBefore = await BackupArchive.loadFromStore();
      Stores.server.put(
        const Spi(
          id: 'srv-b',
          name: 'SrvB',
          ssh: legacy.SshCredential(ip: '10.0.0.2'),
        ),
      );
      Stores.server.put(
        const Spi(
          id: 'srv-c',
          name: 'SrvC',
          ssh: legacy.SshCredential(ip: '10.0.0.3'),
        ),
      );
      final bakFull = await BackupArchive.loadFromStore();
      // Inject A's pre-resolution node (with pendingJumpIds=[srv-b, srv-c] and
      // guessed via=RouteIds.sshNode('srv-b')) into bakFull and drop C's route
      // from A so restore has both B and C present before writeLinks runs.
      final nodeMap = Map<String, Object?>.from(bakFull.nodes);
      nodeMap[pendingAId] = bakBefore.nodes[pendingAId];
      nodeMap.remove(RouteIds.sshNode('srv-a', via: RouteIds.sshNode('srv-c')));
      final serverMap = Map<String, Object?>.from(bakFull.spis);
      serverMap['srv-a'] = bakBefore.spis['srv-a'];
      final tampered = bakFull.copyWith(nodes: nodeMap, spis: serverMap);

      await closeTestDb();
      await openTestDb();
      await Stores.setting.init();
      await Stores.history.init();
      ServerSyncRecords.install();
      await tampered.restoreStores(force: true);

      final restoredA = Stores.server.fetchOneRaw('srv-a')!;
      expect(restoredA.routes, hasLength(2));
      expect(
        [for (final r in restoredA.routes) Stores.node.fetchOneRaw(r.nodeId)?.via],
        [RouteIds.sshNode('srv-b'), RouteIds.sshNode('srv-c')],
      );
      expect(PendingRefs.allNodeJumps(SqliteDb.instance), isEmpty);
    });

    test('local edit adding SSH to Monitor-only bastion immediately resolves pending target', () {
      const monitorOnly = Spi(
        id: 'mon-bastion',
        name: 'MonBastion',
        sshEnabled: false,
        monitorEnabled: true,
        monitorHttp: MonitorHttpCredential(
          addr: 'https://10.0.0.2:8443',
          pwd: 'tok',
        ),
      );
      Stores.server.put(monitorOnly);
      Stores.server.put(
        const Spi(
          id: 'target-local',
          name: 'TargetLocal',
          ssh: legacy.SshCredential(ip: '10.0.0.9', jumpIds: ['mon-bastion']),
        ),
      );

      // Initially pending because bastion has no SSH route.
      RoutePlanner buildPlanner() => RoutePlanner(
        nodesById: {for (final n in Stores.node.fetch()) n.id: n},
        credentialsById: {for (final c in Stores.credential.fetch()) c.id: c},
        tailscaleAccountsById: const {},
        pendingNodeVias: PendingRefs.allNodeVias(SqliteDb.instance),
      );
      final beforeTarget = Stores.server.fetchOneRaw('target-local')!;
      expect(buildPlanner().candidates(beforeTarget).single.isPending, isTrue);
      expect(PendingRefs.allNodeJumps(SqliteDb.instance), isNotEmpty);

      // User edits mon-bastion locally to enable SSH (no sync involved).
      Stores.server.takeResolvedServerIds();
      final storedBastion = Stores.server.fetchOneRaw('mon-bastion')!;
      Stores.server.update(
        storedBastion,
        storedBastion.copyWith(
          sshEnabled: true,
          ssh: const legacy.SshCredential(ip: '10.0.0.2', port: 22),
        ),
      );
      expect(Stores.server.takeResolvedServerIds(), contains('target-local'));

      final afterTarget = Stores.server.fetchOneRaw('target-local')!;
      expect(PendingRefs.allNodeJumps(SqliteDb.instance), isEmpty);
      expect(PendingRefs.allNodeVias(SqliteDb.instance), isEmpty);
      final candidates = buildPlanner().candidates(afterTarget);
      expect(candidates, hasLength(1));
      expect(candidates.single.isPending, isFalse);
      expect(
        Stores.node.fetchOneRaw(afterTarget.routes.single.nodeId)?.via,
        RouteIds.sshNode('mon-bastion'),
      );
    });

    test('buffered disabled SSH route produces disabled alternate hop', () {
      // Bastion with two SSH endpoints arrives first.
      Stores.server.put(
        const Spi(
          id: 'b-dual',
          name: 'BDual',
          ssh: legacy.SshCredential(
            ip: '10.0.0.2',
            alterUrl: 'root@10.0.0.3:22',
          ),
        ),
      );

      // Target server arrives with a buffered disabled server_route and a
      // pending node whose credential has not yet arrived.
      final db = SqliteDb.instance;
      const targetId = 'target-disabled-buf';
      final nodeId = RouteIds.sshNode(targetId, via: RouteIds.sshNode('b-dual'));
      final credId = RouteIds.sshCredential(targetId);
      Stores.server.put(const Spi(id: targetId, name: 'TargetDisabledBuf'));
      PendingRefs.setServerRoutes(db, targetId, [
        PendingServerRoute(ord: 0, nodeId: nodeId, enabled: false),
      ]);
      PendingRefs.setPendingNode(db, nodeId, {
        ...SshNode(
          id: nodeId,
          ownerServerId: targetId,
          host: '10.0.0.8',
          credentialId: credId,
        ).toJson(),
        'via': RouteIds.sshNode('b-dual'),
        'pendingJumpIds': ['b-dual'],
      });
      PendingRefs.setPendingCredential(
        db,
        credId,
        route.SshCredential(
          id: credId,
          ownerServerId: targetId,
          user: 'root',
        ).toJson(),
      );

      EntityRecords.resolvePendingRefs();

      final target = Stores.server.fetchOneRaw(targetId)!;
      expect(target.routes, hasLength(2));
      expect(target.routes.every((r) => !r.enabled), isTrue);
    });

    test('cyclic jump edges stay pending across resolution and recover after direct edit', () {
      final db = SqliteDb.instance;
      final t1 = syncStampOf(ms: BigInt.from(baseMs + 100), device: BigInt.from(4));
      final t2 = syncStampOf(ms: BigInt.from(baseMs + 200), device: BigInt.from(4));
      // Sync A -> B and B -> A in the same batch.
      EntityRecords.instance.write([
        (
          h: t1,
          c: 'server',
          id: 'cyc-a',
          d: {
            'spi': const Spi(
              id: 'cyc-a',
              name: 'CycA',
              ssh: legacy.SshCredential(ip: '10.0.0.1', jumpIds: ['cyc-b']),
            ).toJson(),
            'container': const <String, Object?>{},
            'pve': null,
          },
        ),
        (
          h: t2,
          c: 'server',
          id: 'cyc-b',
          d: {
            'spi': const Spi(
              id: 'cyc-b',
              name: 'CycB',
              ssh: legacy.SshCredential(ip: '10.0.0.2', jumpIds: ['cyc-a']),
            ).toJson(),
            'container': const <String, Object?>{},
            'pve': null,
          },
        ),
      ]);

      final nodeAId = Stores.server.fetchOneRaw('cyc-a')!.routes.single.nodeId;
      final nodeBId = Stores.server.fetchOneRaw('cyc-b')!.routes.single.nodeId;
      // Neither edge should link into a physical cycle; both remain pending.
      expect(Stores.node.fetchOneRaw(nodeAId)?.via, isNull);
      expect(Stores.node.fetchOneRaw(nodeBId)?.via, isNull);
      expect(PendingRefs.allNodeJumps(db)[nodeAId], ['cyc-b']);
      expect(PendingRefs.allNodeJumps(db)[nodeBId], ['cyc-a']);

      // Re-running resolvePendingRefs must still keep both pending.
      EntityRecords.resolvePendingRefs();
      expect(Stores.node.fetchOneRaw(nodeAId)?.via, isNull);
      expect(Stores.node.fetchOneRaw(nodeBId)?.via, isNull);
      expect(PendingRefs.allNodeJumps(db)[nodeAId], ['cyc-b']);
      expect(PendingRefs.allNodeJumps(db)[nodeBId], ['cyc-a']);

      // User edits cyc-b to be direct -> cyc-b's old cyclic node is cleaned up
      // and cyc-a immediately recovers to jump through cyc-b's new direct node.
      final storedB = Stores.server.fetchOneRaw('cyc-b')!;
      Stores.server.update(
        storedB,
        storedB.copyWith(
          ssh: const legacy.SshCredential(ip: '10.0.0.2', port: 22),
        ),
      );

      expect(Stores.node.fetchOneRaw(nodeBId), isNull);
      final directBId = RouteIds.sshNode('cyc-b');
      expect(Stores.node.fetchOneRaw(nodeAId)?.via, directBId);
      expect(PendingRefs.allNodeJumps(db), isEmpty);
      expect(PendingRefs.allNodeVias(db), isEmpty);
    });

    test('multi-bastion late arrivals preserve configured order and stay before Monitor', () {
      final db = SqliteDb.instance;
      final t1 = syncStampOf(ms: BigInt.from(baseMs + 100), device: BigInt.from(5));
      final t2 = syncStampOf(ms: BigInt.from(baseMs + 200), device: BigInt.from(5));
      final t3 = syncStampOf(ms: BigInt.from(baseMs + 300), device: BigInt.from(5));

      // Order 1: target arrives first, then C arrives, then B (with alterUrl) arrives.
      EntityRecords.instance.write([
        (
          h: t1,
          c: 'server',
          id: 'multi-t',
          d: {
            'spi': const Spi(
              id: 'multi-t',
              name: 'MultiT',
              sshEnabled: true,
              monitorEnabled: true,
              preferredTransport: ServerTransport.ssh,
              ssh: legacy.SshCredential(ip: '10.0.0.9', jumpIds: ['bast-b', 'bast-c']),
              monitorHttp: MonitorHttpCredential(addr: 'https://10.0.0.9:8443', pwd: 't'),
            ).toJson(),
            'container': const <String, Object?>{},
            'pve': null,
          },
        ),
      ]);

      // C arrives first: target dials C immediately while keeping [bast-b, bast-c] pending.
      EntityRecords.instance.write([
        (
          h: t2,
          c: 'server',
          id: 'bast-c',
          d: {
            'spi': const Spi(
              id: 'bast-c',
              name: 'BastC',
              ssh: legacy.SshCredential(ip: '10.0.0.3'),
            ).toJson(),
            'container': const <String, Object?>{},
            'pve': null,
          },
        ),
      ]);
      final midTarget = Stores.server.fetchOneRaw('multi-t')!;
      expect(midTarget.routes, hasLength(2));
      expect(Stores.node.fetchOneRaw(midTarget.routes[0].nodeId)?.via, RouteIds.sshNode('bast-c'));
      expect(Stores.node.fetchOneRaw(midTarget.routes[1].nodeId), isA<MonitorNode>());
      final midCandidates = Stores.server.routePlanner().candidates(midTarget);
      expect(midCandidates.first.isPending, isFalse);
      expect(PendingRefs.allNodeJumps(db), isNotEmpty);

      // B arrives second with primary + alterUrl: target expands to
      // [via B1, via B2, via C, Monitor] and clears pending nodeJump.
      EntityRecords.instance.write([
        (
          h: t3,
          c: 'server',
          id: 'bast-b',
          d: {
            'spi': const Spi(
              id: 'bast-b',
              name: 'BastB',
              ssh: legacy.SshCredential(
                ip: '10.0.0.2',
                alterUrl: 'root@10.0.0.22:22',
              ),
            ).toJson(),
            'container': const <String, Object?>{},
            'pve': null,
          },
        ),
      ]);

      final finalTarget = Stores.server.fetchOneRaw('multi-t')!;
      expect(finalTarget.routes, hasLength(4));
      final kinds = [for (final r in finalTarget.routes) Stores.node.fetchOneRaw(r.nodeId)?.kind];
      expect(kinds, [NodeKind.ssh, NodeKind.ssh, NodeKind.ssh, NodeKind.monitor]);
      final vias = [
        for (final r in finalTarget.routes.take(3))
          Stores.node.fetchOneRaw(r.nodeId)?.via,
      ];
      expect(vias, [
        RouteIds.sshNode('bast-b'),
        RouteIds.sshNodeAlt('bast-b'),
        RouteIds.sshNode('bast-c'),
      ]);
      expect(PendingRefs.allNodeJumps(db), isEmpty);
    });

    test('newer tombstone blocks late bastion arrival from resurrecting derived clone', () {
      final db = SqliteDb.instance;
      final tOld = syncStampOf(ms: BigInt.from(baseMs + 100), device: BigInt.from(6));
      final tNew = syncStampOf(ms: BigInt.from(baseMs + 500), device: BigInt.from(7));
      final tBastion = syncStampOf(ms: BigInt.from(baseMs + 600), device: BigInt.from(6));

      // Older legacy target arrives before bastion.
      EntityRecords.instance.write([
        (
          h: tOld,
          c: 'server',
          id: 'tomb-target',
          d: {
            'spi': const Spi(
              id: 'tomb-target',
              name: 'TombTarget',
              ssh: legacy.SshCredential(ip: '10.0.0.9', jumpIds: ['tomb-bastion']),
            ).toJson(),
            'container': const <String, Object?>{},
            'pve': null,
          },
        ),
      ]);

      // A newer tombstone already exists for the alternate bastion clone.
      final altHopId = RouteIds.sshNodeAlt('tomb-bastion');
      final altCloneId = RouteIds.sshNode('tomb-target', via: altHopId);
      db.execute(
        "INSERT OR REPLACE INTO tombstone (tbl, row_id, deleted_at) VALUES ('node', ?, ?);",
        [altCloneId, SyncRecorder.msOf(tNew)],
      );

      // Bastion arrives with primary + alterUrl.
      EntityRecords.instance.write([
        (
          h: tBastion,
          c: 'server',
          id: 'tomb-bastion',
          d: {
            'spi': const Spi(
              id: 'tomb-bastion',
              name: 'TombBastion',
              ssh: legacy.SshCredential(
                ip: '10.0.0.2',
                alterUrl: 'root@10.0.0.3:22',
              ),
            ).toJson(),
            'container': const <String, Object?>{},
            'pve': null,
          },
        ),
      ]);

      // Primary hop resolves, but tombstoned alternate clone is NOT resurrected or routed.
      expect(Stores.node.fetchOneRaw(altCloneId), isNull);
      final target = Stores.server.fetchOneRaw('tomb-target')!;
      expect(target.routes, hasLength(1));
      expect(
        Stores.node.fetchOneRaw(target.routes.single.nodeId)?.via,
        RouteIds.sshNode('tomb-bastion'),
      );

      // Reverse arrival order (bastion already present before older target):
      // tombstone-suppressed alternate clone must not be enqueued as pending.
      final altClone2Id = RouteIds.sshNode('tomb-target-2', via: altHopId);
      db.execute(
        "INSERT OR REPLACE INTO tombstone (tbl, row_id, deleted_at) VALUES ('node', ?, ?);",
        [altClone2Id, SyncRecorder.msOf(tNew)],
      );
      EntityRecords.instance.write([
        (
          h: tOld,
          c: 'server',
          id: 'tomb-target-2',
          d: {
            'spi': const Spi(
              id: 'tomb-target-2',
              name: 'TombTarget2',
              ssh: legacy.SshCredential(ip: '10.0.0.9', jumpIds: ['tomb-bastion']),
            ).toJson(),
            'container': const <String, Object?>{},
            'pve': null,
          },
        ),
      ]);
      expect(Stores.node.fetchOneRaw(altClone2Id), isNull);
      expect(PendingRefs.serverRoutesOf(db, 'tomb-target-2'), isEmpty);
      expect(Stores.server.fetchOneRaw('tomb-target-2')!.routes, hasLength(1));

      // Same-millisecond tombstone with lower HLC (device 6 < device 7) must
      // NOT block a newer target op from writing the alternate clone.
      final tSameMsDel = syncStampOf(ms: BigInt.from(baseMs + 700), device: BigInt.from(6));
      final tSameMsTarget = syncStampOf(ms: BigInt.from(baseMs + 700), device: BigInt.from(7));
      final tSameMsBastion = syncStampOf(ms: BigInt.from(baseMs + 800), device: BigInt.from(7));
      final altHopSameId = RouteIds.sshNodeAlt('same-ms-bastion');
      final altCloneSameId = RouteIds.sshNode('same-ms-target', via: altHopSameId);
      db.execute(
        "INSERT OR REPLACE INTO tombstone (tbl, row_id, deleted_at) VALUES ('node', ?, ?);",
        [altCloneSameId, SyncRecorder.msOf(tSameMsDel)],
      );
      db.execute(
        "INSERT OR REPLACE INTO sync_record (c, id, hlc) VALUES ('node', ?, ?);",
        [altCloneSameId, tSameMsDel],
      );
      EntityRecords.instance.write([
        (
          h: tSameMsTarget,
          c: 'server',
          id: 'same-ms-target',
          d: {
            'spi': const Spi(
              id: 'same-ms-target',
              name: 'SameMsTarget',
              ssh: legacy.SshCredential(ip: '10.0.0.9', jumpIds: ['same-ms-bastion']),
            ).toJson(),
            'container': const <String, Object?>{},
            'pve': null,
          },
        ),
      ]);
      EntityRecords.instance.write([
        (
          h: tSameMsBastion,
          c: 'server',
          id: 'same-ms-bastion',
          d: {
            'spi': const Spi(
              id: 'same-ms-bastion',
              name: 'SameMsBastion',
              ssh: legacy.SshCredential(
                ip: '10.0.0.2',
                alterUrl: 'root@10.0.0.3:22',
              ),
            ).toJson(),
            'container': const <String, Object?>{},
            'pve': null,
          },
        ),
      ]);
      expect(Stores.node.fetchOneRaw(altCloneSameId), isNotNull);
      expect(Stores.server.fetchOneRaw('same-ms-target')!.routes, hasLength(2));
    });

    test('partially resolved jump list projects configured jumpIds and preserves intent across address edits', () {
      Stores.server.put(
        const Spi(
          id: 'proj-b',
          name: 'ProjB',
          ssh: legacy.SshCredential(ip: '10.0.0.2'),
        ),
      );
      Stores.server.put(
        const Spi(
          id: 'proj-a',
          name: 'ProjA',
          ssh: legacy.SshCredential(ip: '10.0.0.10', jumpIds: ['proj-b', 'proj-c']),
        ),
      );

      final loadedA = Stores.server.fetchOneRaw('proj-a')!;
      expect(loadedA.ssh!.jumpIds, ['proj-b', 'proj-c']);

      // User changes SSH address without touching jumpIds -> retains [proj-b, proj-c].
      Stores.server.update(
        loadedA,
        loadedA.copyWith(ssh: loadedA.ssh!.copyWith(ip: '10.0.0.11')),
      );
      expect(Stores.server.fetchOneRaw('proj-a')!.ssh!.jumpIds, ['proj-b', 'proj-c']);

      // When proj-c arrives, proj-a expands both bastions in configured order.
      Stores.server.put(
        const Spi(
          id: 'proj-c',
          name: 'ProjC',
          ssh: legacy.SshCredential(ip: '10.0.0.3'),
        ),
      );
      final afterC = Stores.server.fetchOneRaw('proj-a')!;
      expect(afterC.routes, hasLength(2));
      expect(
        [for (final r in afterC.routes) Stores.node.fetchOneRaw(r.nodeId)?.via],
        [RouteIds.sshNode('proj-b'), RouteIds.sshNode('proj-c')],
      );
      expect(PendingRefs.allNodeJumps(SqliteDb.instance), isEmpty);
    });

    test('restored guessed jump placeholder stays blocked when bastion switched to Monitor-only', () async {
      // B starts with SSH, D hops through B's direct SSH node, then B switches
      // to Monitor-only (keeping B's old SSH node alive because D references it).
      Stores.server.put(
        const Spi(
          id: 'guess-b',
          name: 'GuessB',
          ssh: legacy.SshCredential(ip: '10.0.0.2'),
        ),
      );
      Stores.server.put(
        const Spi(
          id: 'guess-d',
          name: 'GuessD',
          ssh: legacy.SshCredential(ip: '10.0.0.4', jumpIds: ['guess-b']),
        ),
      );
      final storedB = Stores.server.fetchOneRaw('guess-b')!;
      Stores.server.update(
        storedB,
        const Spi(
          id: 'guess-b',
          name: 'GuessB',
          sshEnabled: false,
          monitorEnabled: true,
          monitorHttp: MonitorHttpCredential(
            addr: 'https://10.0.0.2:8443',
            pwd: 'tok',
          ),
        ),
      );
      // B's old direct SSH node still exists physically (referenced by D).
      expect(Stores.node.fetchOneRaw(RouteIds.sshNode('guess-b')), isNotNull);

      // New legacy server A jumps through B -> stays pending.
      Stores.server.put(
        const Spi(
          id: 'guess-a',
          name: 'GuessA',
          ssh: legacy.SshCredential(ip: '10.0.0.9', jumpIds: ['guess-b']),
        ),
      );
      expect(
        Stores.server.routePlanner().candidates(Stores.server.fetchOneRaw('guess-a')!).single.isPending,
        isTrue,
      );

      // Backup & restore: A's guessed placeholder must NOT become a live link.
      final bak = await BackupArchive.loadFromStore();
      await closeTestDb();
      await openTestDb();
      await Stores.setting.init();
      await Stores.history.init();
      ServerSyncRecords.install();
      await bak.restoreStores(force: true);

      final restoredA = Stores.server.fetchOneRaw('guess-a')!;
      expect(Stores.node.fetchOneRaw(restoredA.routes.single.nodeId)?.via, isNull);
      expect(
        Stores.server.routePlanner().candidates(restoredA).single.isPending,
        isTrue,
      );
    });

    test('pending server_route materializes duplicate destinations at distinct ordinals', () {
      final db = SqliteDb.instance;
      Stores.server.put(const Spi(id: 'dup-srv', name: 'DupSrv'));
      PendingRefs.setServerRoutes(db, 'dup-srv', const [
        PendingServerRoute(ord: 0, nodeId: 'dup-node', enabled: false),
        PendingServerRoute(ord: 1, nodeId: 'dup-node', enabled: true),
      ]);
      Stores.credential.put(
        const route.SshCredential(
          id: 'dup-cred',
          ownerServerId: 'dup-srv',
          user: 'root',
        ),
      );
      Stores.node.put(
        const SshNode(
          id: 'dup-node',
          ownerServerId: 'dup-srv',
          host: '10.0.0.7',
          credentialId: 'dup-cred',
        ),
      );
      EntityRecords.resolvePendingRefs();

      final srv = Stores.server.fetchOneRaw('dup-srv')!;
      expect(srv.routes, hasLength(2));
      expect(srv.routes[0].enabled, isFalse);
      expect(srv.routes[1].enabled, isTrue);
    });

    test('node retained only as hop does not recreate route on owner server', () {
      Stores.server.put(
        const Spi(
          id: 'hop-b',
          name: 'HopB',
          ssh: legacy.SshCredential(ip: '10.0.0.2'),
        ),
      );
      Stores.server.put(
        const Spi(
          id: 'hop-a',
          name: 'HopA',
          ssh: legacy.SshCredential(ip: '10.0.0.10', jumpIds: ['hop-b', 'hop-c']),
        ),
      );
      final hopANodeId = Stores.server.fetchOneRaw('hop-a')!.routes.single.nodeId;
      // D uses hop-a's SSH node as a hop.
      Stores.server.put(
        const Spi(
          id: 'hop-d',
          name: 'HopD',
          ssh: legacy.SshCredential(ip: '10.0.0.20', jumpIds: ['hop-a']),
        ),
      );
      // A switches to Monitor-only; hopANodeId is kept because D references it.
      final storedA = Stores.server.fetchOneRaw('hop-a')!;
      Stores.server.update(
        storedA,
        const Spi(
          id: 'hop-a',
          name: 'HopA',
          sshEnabled: false,
          monitorEnabled: true,
          monitorHttp: MonitorHttpCredential(
            addr: 'https://10.0.0.10:8443',
            pwd: 'tok',
          ),
        ),
      );
      expect(Stores.node.fetchOneRaw(hopANodeId), isNotNull);
      expect(Stores.server.fetchOneRaw('hop-a')!.routes, hasLength(1));

      // C arrives: A must NOT regain SSH routes from hopANodeId.
      Stores.server.put(
        const Spi(
          id: 'hop-c',
          name: 'HopC',
          ssh: legacy.SshCredential(ip: '10.0.0.3'),
        ),
      );
      final finalA = Stores.server.fetchOneRaw('hop-a')!;
      expect(finalA.routes, hasLength(1));
      expect(Stores.node.fetchOneRaw(finalA.routes.single.nodeId), isA<MonitorNode>());
      expect(PendingRefs.allNodeJumps(SqliteDb.instance)[hopANodeId], isNull);
    });

    test('later server stamp does not revive a held deleted clone during pending jump expansion', () {
      final db = SqliteDb.instance;
      final t1 = syncStampOf(ms: BigInt.from(baseMs + 100), device: BigInt.from(8));
      final t2 = syncStampOf(ms: BigInt.from(baseMs + 200), device: BigInt.from(8));
      final t3 = syncStampOf(ms: BigInt.from(baseMs + 300), device: BigInt.from(8));
      final t4 = syncStampOf(ms: BigInt.from(baseMs + 400), device: BigInt.from(8));

      // B exists with primary + alterUrl; A arrives with jumpIds=[B, C] (C missing).
      EntityRecords.instance.write([
        (
          h: t1,
          c: 'server',
          id: 'held-b',
          d: {
            'spi': const Spi(
              id: 'held-b',
              name: 'HeldB',
              ssh: legacy.SshCredential(ip: '10.0.0.2', alterUrl: 'root@10.0.0.22:22'),
            ).toJson(),
            'container': const <String, Object?>{},
            'pve': null,
          },
        ),
        (
          h: t1,
          c: 'server',
          id: 'held-a',
          d: {
            'spi': const Spi(
              id: 'held-a',
              name: 'HeldA',
              ssh: legacy.SshCredential(ip: '10.0.0.9', jumpIds: ['held-b', 'held-c']),
            ).toJson(),
            'container': const <String, Object?>{},
            'pve': null,
          },
        ),
      ]);

      final b2Hop = RouteIds.sshNodeAlt('held-b');
      final cloneB2Id = RouteIds.sshNode('held-a', via: b2Hop);
      expect(Stores.node.fetchOneRaw(cloneB2Id), isNotNull);

      // Server D references cloneB2Id as its hop, then cloneB2Id is tombstoned
      // at t2 -> marked held = 1.
      Stores.server.put(const Spi(id: 'held-d', name: 'HeldD'));
      Stores.credential.put(
        const route.SshCredential(id: 'held-d-cred', ownerServerId: 'held-d', user: 'root'),
      );
      Stores.node.put(
        SshNode(
          id: 'held-d-node',
          ownerServerId: 'held-d',
          host: '10.0.0.50',
          credentialId: 'held-d-cred',
          via: cloneB2Id,
        ),
      );
      EntityRecords.instance.write([
        (h: t2, c: 'node', id: cloneB2Id, d: null),
      ]);
      expect(
        db.select('SELECT held FROM node WHERE id = ?;', [cloneB2Id]).single['held'],
        1,
      );

      // Later canonical edit on held-a at t3 removes cloneB2Id from held-a's
      // routes while leaving held-a's base node and t1 jump intent intact.
      final aBaseRoute = Stores.server.fetchOneRaw('held-a')!.routes.first;
      EntityRecords.instance.write([
        (
          h: t3,
          c: 'server',
          id: 'held-a',
          d: {
            'spi': Spi(
              id: 'held-a',
              name: 'HeldA-Renamed',
              routes: [aBaseRoute],
            ).toJson(),
            'container': const <String, Object?>{},
            'pve': null,
          },
        ),
      ]);

      // C arrives at t4: cloneB2Id MUST stay held (not revived by held-a's t3
      // server stamp), while C's route is added cleanly.
      EntityRecords.instance.write([
        (
          h: t4,
          c: 'server',
          id: 'held-c',
          d: {
            'spi': const Spi(
              id: 'held-c',
              name: 'HeldC',
              ssh: legacy.SshCredential(ip: '10.0.0.3'),
            ).toJson(),
            'container': const <String, Object?>{},
            'pve': null,
          },
        ),
      ]);

      expect(
        db.select('SELECT held FROM node WHERE id = ?;', [cloneB2Id]).single['held'],
        1,
      );
      final finalA = Stores.server.fetchOneRaw('held-a')!;
      expect(finalA.routes.map((r) => r.nodeId), isNot(contains(cloneB2Id)));
      expect(
        [for (final r in finalA.routes) Stores.node.fetchOneRaw(r.nodeId)?.via],
        [RouteIds.sshNode('held-b'), RouteIds.sshNode('held-c')],
      );
    });

    test('64-hop cap keeps earlier missing bastion pending and displaces tail hops on arrival', () {
      // Bastion C has 64 enabled SSH routes.
      const cap = LegacySpi.maxLiftedJumpNodes;
      final cNodes = <Node>[
        for (var i = 0; i < cap; i++)
          SshNode(
            id: 'cap-c-$i',
            ownerServerId: 'cap-c',
            host: '10.1.0.${i + 1}',
            credentialId: 'cap-c-cred',
          ),
      ];
      Stores.server.saveWithOwned(
        Spi(
          id: 'cap-c',
          name: 'CapC',
          routes: [for (final n in cNodes) ServerRoute(nodeId: n.id)],
        ),
        credentials: const [
          route.SshCredential(id: 'cap-c-cred', ownerServerId: 'cap-c', user: 'root'),
        ],
        nodes: cNodes,
      );

      // Target A lists [cap-b, cap-c] with Monitor enabled while cap-b is missing.
      Stores.server.put(
        const Spi(
          id: 'cap-a',
          name: 'CapA',
          sshEnabled: true,
          monitorEnabled: true,
          preferredTransport: ServerTransport.ssh,
          ssh: legacy.SshCredential(ip: '10.2.0.1', jumpIds: ['cap-b', 'cap-c']),
          monitorHttp: MonitorHttpCredential(addr: 'https://10.2.0.1:8443', pwd: 'p'),
        ),
      );
      final beforeB = Stores.server.fetchOneRaw('cap-a')!;
      expect(beforeB.routes, hasLength(cap + 1)); // 64 SSH + 1 Monitor
      expect(PendingRefs.allNodeJumps(SqliteDb.instance), isNotEmpty);

      // Now cap-b arrives with 2 SSH endpoints -> cap-a rebuilds to
      // [B1, B2, C0..C61, Monitor] (still 64 SSH + 1 Monitor) and clears pending.
      Stores.server.put(
        const Spi(
          id: 'cap-b',
          name: 'CapB',
          ssh: legacy.SshCredential(ip: '10.0.0.2', alterUrl: 'root@10.0.0.3:22'),
        ),
      );
      final afterB = Stores.server.fetchOneRaw('cap-a')!;
      expect(afterB.routes, hasLength(cap + 1));
      final sshRoutes = afterB.routes.take(cap).toList();
      expect(Stores.node.fetchOneRaw(sshRoutes[0].nodeId)?.via, RouteIds.sshNode('cap-b'));
      expect(Stores.node.fetchOneRaw(sshRoutes[1].nodeId)?.via, RouteIds.sshNodeAlt('cap-b'));
      expect(Stores.node.fetchOneRaw(sshRoutes[2].nodeId)?.via, 'cap-c-0');
      expect(Stores.node.fetchOneRaw(sshRoutes[cap - 1].nodeId)?.via, 'cap-c-${cap - 3}');
      expect(Stores.node.fetchOneRaw(afterB.routes.last.nodeId), isA<MonitorNode>());
      expect(PendingRefs.allNodeJumps(SqliteDb.instance), isEmpty);
    });
  });
}
