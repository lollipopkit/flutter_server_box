import 'dart:convert';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/route/route_dial_service.dart';
import 'package:server_box/core/route/route_planner.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/sync/backup_restore.dart';
import 'package:server_box/core/utils/server_share_codec.dart';
import 'package:server_box/data/model/app/bak/backup2.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/app/share/server_share.dart';
import 'package:server_box/data/model/file/file_ref.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/legacy_spi.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/route_graph.dart';
import 'package:server_box/data/model/route/route_ids.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/model/server/ssh_proxy.dart';
import 'package:server_box/data/store/entity_store.dart';
import 'package:server_box/data/store/pending_ref.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/data/store/sync_records.dart';

import '../../helpers/route_fixture.dart';
import '../../helpers/rust_lib_helper.dart';
import '../../helpers/test_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initRustLibForTest();
  });

  setUp(() async {
    await openTestDb();
    await Stores.setting.init();
    await Stores.history.init();
    Stores.server.dropCache();
    Stores.key.dropCache();
    _proxyStore.dropCache();
    Stores.bmcCredential.dropCache();
    Stores.bmcTarget.dropCache();
  });

  tearDown(closeTestDb);

  test('RoutePlanner validates proxy hop nodes and rejects missing proxy targets', () {
    const proxy = ProxyNode(
      id: 'p1',
      name: 'gw',
      type: ProxyType.socks5,
      host: '127.0.0.1',
      port: 1080,
    );
    final valid = sshServerFixture(id: 's1', name: 'app', host: '10.0.0.1', via: 'p1');
    final validPlanner = RoutePlanner(
      nodesById: {...valid.nodesById, proxy.id: proxy},
      credentialsById: valid.credentialsById,
      tailscaleAccountsById: const {},
    );
    expect(validPlanner.validate(valid.spi).isValid, isTrue);

    final missingProxyPlanner = RoutePlanner(
      nodesById: valid.nodesById,
      credentialsById: valid.credentialsById,
      tailscaleAccountsById: const {},
    );
    expect(
      missingProxyPlanner.validate(valid.spi).errors.map((e) => e.kind),
      contains(RouteValidationErrorKind.missingNode),
    );
  });

  test('BackupV2 restores proxies and remaps server ssh.proxyId on name reconcile', () async {
    const localProxy = SshProxy(
      id: 'local-p',
      name: 'shared-gw',
      type: SshProxyType.http,
      host: 'proxy.local',
      port: 8080,
    );
    _proxyStore.put(localProxy);

    const backupProxy = SshProxy(
      id: 'remote-p',
      name: 'shared-gw',
      type: SshProxyType.http,
      host: 'proxy.local',
      port: 8080,
      user: 'ops',
      pwd: 'pw',
    );
    const backupServer = LegacySpiData(
      base: Spi(id: 'srv-1', name: 'db'),
      ssh: SshCredential(ip: '10.0.0.9', proxyId: 'remote-p'),
    );

    final encoded = BackupV2(
      version: BackupV2.formatVer,
      date: DateTime.now().millisecondsSinceEpoch,
      spis: {backupServer.base.id: backupServer.toJson()},
      snippets: const {},
      keys: const {},
      sshProxies: {backupProxy.id: backupProxy.toJson()},
      container: const {},
      history: const {},
      settings: const {},
    );
    final backup = BackupV2.fromJson(
      jsonDecode(jsonEncode(encoded.toJson())) as Map<String, dynamic>,
    );

    await backup.restoreStores(force: true);

    final restoredProxy = _proxyStore.fetchOne('local-p');
    expect(restoredProxy, isNotNull);
    expect(restoredProxy!.user, 'ops');
    expect(_proxyStore.fetch(), hasLength(1));

    final restoredServer = Stores.server.fetchOneRaw('srv-1');
    expect(restoredServer, isNotNull);
    expect(_proxyViaOf('srv-1'), 'local-p');
  });

  test('ServerShare bundles proxy without stripping and deduplicates/renames on install', () {
    const proxy = SshProxy(
      id: 'p-share',
      name: 'corp-s5',
      type: SshProxyType.socks5,
      host: '10.10.0.1',
      port: 1080,
      user: 'alice',
      pwd: 'secret',
    );
    _proxyStore.put(proxy);
    final server = seedSshServer(
      id: 's-share',
      name: 'prod',
      host: '192.168.1.5',
      via: 'p-share',
    );

    final share = ServerShare.of(server);
    expect(share.version, ServerShare.formatVer);
    expect(share.carriesSecret, isTrue);
    expect(ServerShare.omissionsOf(server), isEmpty);
    final bundledProxy = share.decodedNodes.whereType<ProxyNode>().single;
    expect(bundledProxy.host, '10.10.0.1');
    expect(bundledProxy.port, 1080);
    expect(bundledProxy.type, ProxyType.socks5);
    final bundledCred = share.decodedCredentials
        .whereType<route.ProxyCredential>()
        .single;
    expect(bundledCred.user, 'alice');
    expect(bundledCred.pwd, 'secret');

    // Legacy v3 share re-importing on a device with the identical proxy reuses it.
    const legacyShare = ServerShare(
      version: 3,
      proxy: proxy,
      spi: Spi(id: 's-legacy-same', name: 'legacy-prod'),
      legacySpi: LegacySpiData(
        base: Spi(id: 's-legacy-same', name: 'legacy-prod'),
        ssh: SshCredential(ip: '192.168.1.6', proxyId: 'p-share'),
      ),
    );
    final sameResult = ServerShareInstaller.install(legacyShare);
    expect(sameResult.addedProxy, isNull);
    expect(_proxyViaOf(sameResult.spi.id), 'p-share');
    expect(_proxyStore.fetch(), hasLength(1));

    // Importing a legacy v3 share whose proxy has a colliding name but different
    // target creates a renamed copy rather than overwriting the local proxy.
    final otherShare = ServerShare(
      version: 3,
      proxy: proxy.copyWith(id: 'p-other', host: '10.10.0.2'),
      spi: const Spi(id: 's-other', name: 'other-prod'),
      legacySpi: const LegacySpiData(
        base: Spi(id: 's-other', name: 'other-prod'),
        ssh: SshCredential(ip: '192.168.1.7', proxyId: 'p-other'),
      ),
    );
    final renamedResult = ServerShareInstaller.install(otherShare);
    expect(renamedResult.addedProxy, isNotNull);
    expect(renamedResult.addedProxy!.name, isNot('corp-s5'));
    expect(_proxyViaOf(renamedResult.spi.id), renamedResult.addedProxy!.id);
    expect(_proxyStore.fetch(), hasLength(2));
    expect(_proxyStore.fetchOne('p-share')!.host, '10.10.0.1');
  });

  test('ServerShare reports missingProxy omission and rolls back cache on install failure', () {
    Stores.server.saveLegacy(
      const LegacySpiData(
        base: Spi(id: 's-dangling', name: 'broken'),
        ssh: SshCredential(ip: '10.0.0.1', proxyId: 'nonexistent'),
      ),
      strict: false,
    );
    final dangling = Stores.server.fetchOneRaw('s-dangling')!;
    expect(
      ServerShare.omissionsOf(dangling),
      contains(ServerShareOmission.missingProxy),
    );
    final packed = ServerShare.of(dangling);
    expect(packed.spi.routes, isEmpty);

    // Invalid share (dangling route node reference) must roll back DB and cache.
    const invalidShare = ServerShare(
      version: 3,
      proxy: SshProxy(
        id: 'p-rollback',
        name: 'rollback-proxy',
        host: '127.0.0.1',
        port: 1080,
      ),
      spi: Spi(
        id: 's-invalid',
        name: 'conflict',
        routes: [ServerRoute(nodeId: 'missing-route-node')],
      ),
    );
    expect(
      () => ServerShareInstaller.install(invalidShare),
      throwsA(isA<RouteValidationException>()),
    );
    expect(_proxyStore.fetch(), isEmpty);
    expect(_proxyStore.fetchOne('p-rollback'), isNull);
  });

  test('EntityRecords syncs out-of-order server + ssh_proxy batch and tombstones cleanly', () {
    const proxy = SshProxy(
      id: 'p-sync',
      name: 'sync-s5',
      type: SshProxyType.socks5,
      host: '10.0.0.2',
      port: 1080,
    );
    const server = LegacySpiData(
      base: Spi(id: 's-sync', name: 'web'),
      ssh: SshCredential(ip: '10.0.0.8', proxyId: 'p-sync'),
    );
    final srvJson = jsonDecode(jsonEncode(server.toJson()));

    final baseMs = SyncClock.now();
    String h(int offset) =>
        syncStampOf(ms: BigInt.from(baseMs + offset), device: BigInt.one);

    // Server arrives before its referenced proxy in the same op batch.
    final written = EntityRecords.instance.write([
      (
        c: 'server',
        id: server.base.id,
        h: h(1),
        d: {'spi': srvJson, 'container': const <String, Object?>{}, 'pve': null},
      ),
      (
        c: 'ssh_proxy',
        id: proxy.id,
        h: h(2),
        d: proxy.toJson(),
      ),
    ]);
    expect(written, containsAll(['server', 'node']));
    Stores.server.dropCache();
    _proxyStore.dropCache();
    expect(_proxyStore.fetchOne('p-sync'), proxy);
    expect(_proxyViaOf('s-sync'), 'p-sync');

    // Tombstone marks the referenced proxy held so it disappears from live
    // proxy queries and the server route fails closed instead of dialing direct.
    EntityRecords.instance.write([
      (
        c: 'ssh_proxy',
        id: 'p-sync',
        h: h(10),
        d: null,
      ),
    ]);
    Stores.server.dropCache();
    _proxyStore.dropCache();
    expect(_proxyStore.fetchOne('p-sync'), isNull);
    expect(HeldRows.heldIds(Stores.node.db, 'node'), contains('p-sync'));
    final syncAfter = Stores.server.fetchOneRaw('s-sync')!;
    expect(Stores.server.routePlanner().candidates(syncAfter).single.isPending, isTrue);
  });

  test('SshTransferCreds collects proxies for target and jump chain, and a dial refuses missing proxy', () async {
    const jumpProxy = SshProxy(
      id: 'p-jump',
      name: 'jump-gw',
      host: '127.0.0.1',
      port: 1080,
    );
    _proxyStore.put(jumpProxy);

    final jump = seedSshServer(
      id: 'srv-jump',
      name: 'bastion',
      host: '10.0.0.1',
      via: 'p-jump',
    );
    final target = seedSshServer(
      id: 'srv-target',
      name: 'app',
      host: '10.0.0.2',
      via: jump.routes.single.nodeId,
    );

    final creds = SshTransferCreds.forServer(target);
    expect(
      creds.routeGraph.nodes['p-jump'],
      isA<ProxyNode>()
          .having((p) => p.host, 'host', '127.0.0.1')
          .having((p) => p.port, 'port', 1080),
    );

    // Missing proxy fails fast with SSHErr rather than dialing directly.
    Stores.server.saveLegacy(
      const LegacySpiData(
        base: Spi(id: 'srv-missing', name: 'missing-proxy'),
        ssh: SshCredential(ip: '127.0.0.1', port: 1, proxyId: 'gone'),
      ),
      strict: false,
    );
    final broken = Stores.server.fetchOneRaw('srv-missing')!;
    await expectLater(
      RouteDialService.dialSsh(broken),
      throwsA(
        isA<SSHErr>().having(
          (e) => e.message,
          'message',
          contains('unresolved reference gone'),
        ),
      ),
    );
  });

  test(
    'BackupV2 rejects ambiguous proxy mappings before transaction and keeps rename/insert consistent',
    () async {
      const localProxy = SshProxy(
        id: 'local-p',
        name: 'office',
        type: SshProxyType.socks5,
        host: '127.0.0.1',
        port: 1080,
      );
      _proxyStore.put(localProxy);

      // Two distinct backup proxies both matching local 'office' by name on force restore.
      final ambiguous = BackupV2(
        version: BackupV2.formatVer,
        date: DateTime.now().millisecondsSinceEpoch,
        spis: const {},
        snippets: const {},
        keys: const {},
        container: const {},
        history: const {},
        settings: const {},
        sshProxies: {
          'bak-1': const SshProxy(
            id: 'bak-1',
            name: 'office',
            host: '10.0.0.1',
            port: 1080,
          ).toJson(),
          'bak-2': const SshProxy(
            id: 'bak-2',
            name: 'office',
            host: '10.0.0.2',
            port: 1080,
          ).toJson(),
        },
      );
      await expectLater(
        ambiguous.restoreStores(force: true),
        throwsA(isA<FormatException>()),
      );
      // Local store untouched because rejection happened before transaction.
      expect(_proxyStore.fetch(), [localProxy]);

      // One backup proxy renames 'local-p' to 'office-old' while a second proxy
      // takes the freed name 'office' under its own id 'bak-new' (even if listed first).
      final swap = BackupV2(
        version: BackupV2.formatVer,
        date: DateTime.now().millisecondsSinceEpoch,
        spis: {
          's-swap': jsonDecode(
            jsonEncode(
              const LegacySpiData(
                base: Spi(id: 's-swap', name: 'app'),
                ssh: SshCredential(ip: '10.0.0.9', proxyId: 'bak-new'),
              ).toJson(),
            ),
          ),
        },
        snippets: const {},
        keys: const {},
        container: const {},
        history: const {},
        settings: const {},
        sshProxies: {
          'bak-new': const SshProxy(
            id: 'bak-new',
            name: 'office',
            host: '10.0.0.20',
            port: 1080,
          ).toJson(),
          'local-p': const SshProxy(
            id: 'local-p',
            name: 'office-old',
            host: '127.0.0.1',
            port: 1080,
          ).toJson(),
        },
      );
      await swap.restoreStores(force: true);
      expect(_proxyStore.fetchOne('local-p')?.name, 'office-old');
      expect(_proxyStore.fetchOne('bak-new')?.name, 'office');
      expect(_proxyViaOf('s-swap'), 'bak-new');

      // Interdependent forced renames (A: alpha->beta, B: beta->gamma) must
      // succeed in BOTH backup iteration orders without skipping either row.
      for (final aFirst in [true, false]) {
        await _proxyStore.clear();
        _proxyStore.put(
          const SshProxy(id: 'pA', name: 'alpha', host: '10.0.0.1', port: 1080),
        );
        _proxyStore.put(
          const SshProxy(id: 'pB', name: 'beta', host: '10.0.0.2', port: 1080),
        );
        final aUpdated = const SshProxy(
          id: 'pA',
          name: 'beta',
          host: '10.0.0.11',
          port: 1080,
        ).toJson();
        final bUpdated = const SshProxy(
          id: 'pB',
          name: 'gamma',
          host: '10.0.0.22',
          port: 1080,
        ).toJson();
        final depBackup = BackupV2(
          version: BackupV2.formatVer,
          date: DateTime.now().millisecondsSinceEpoch,
          spis: const {},
          snippets: const {},
          keys: const {},
          container: const {},
          history: const {},
          settings: const {},
          sshProxies: aFirst
              ? {'pA': aUpdated, 'pB': bUpdated}
              : {'pB': bUpdated, 'pA': aUpdated},
        );
        await depBackup.restoreStores(force: true);
        expect(_proxyStore.fetchOne('pA')?.name, 'beta');
        expect(_proxyStore.fetchOne('pA')?.host, '10.0.0.11');
        expect(_proxyStore.fetchOne('pB')?.name, 'gamma');
        expect(_proxyStore.fetchOne('pB')?.host, '10.0.0.22');
      }

      // Non-forced same-name proxy collision resolves the incoming name
      // explicitly so dependent servers keep their proxy reference intact.
      await _proxyStore.clear();
      await Stores.server.clear();
      _proxyStore.put(
        const SshProxy(
          id: 'local-office',
          name: 'office',
          host: '10.0.0.1',
          port: 1080,
        ),
      );
      final nonForcedCollision = BackupV2(
        version: BackupV2.formatVer,
        date: DateTime.now().millisecondsSinceEpoch,
        spis: {
          's-dep': jsonDecode(
            jsonEncode(
              const LegacySpiData(
                base: Spi(id: 's-dep', name: 'dep-srv'),
                ssh: SshCredential(ip: '10.0.1.9', proxyId: 'remote-office'),
              ).toJson(),
            ),
          ),
        },
        snippets: const {},
        keys: const {},
        container: const {},
        history: const {},
        settings: const {},
        sshProxies: {
          'remote-office': const SshProxy(
            id: 'remote-office',
            name: 'office',
            host: '10.0.0.99',
            port: 1080,
          ).toJson(),
        },
      );
      await nonForcedCollision.restoreStores(force: false);
      expect(_proxyStore.fetchOne('local-office')?.name, 'office');
      expect(_proxyStore.fetchOne('local-office')?.host, '10.0.0.1');
      final remoteRestored = _proxyStore.fetchOne('remote-office');
      expect(remoteRestored, isNotNull);
      expect(remoteRestored!.name, 'office (remote)');
      expect(remoteRestored.host, '10.0.0.99');
      expect(_proxyViaOf('s-dep'), 'remote-office');

      // Tombstone deleting a local proxy whose name is reused by a new proxy
      // succeeds without UNIQUE(name) conflict.
      await _proxyStore.clear();
      _proxyStore.put(
        const SshProxy(
          id: 'old-del',
          name: 'reused-name',
          host: '10.0.0.1',
          port: 1080,
        ),
      );
      final tsFuture = SyncClock.now() + 5000;
      final tombstoneReuse = BackupV2(
        version: BackupV2.formatVer,
        date: tsFuture,
        spis: const {},
        snippets: const {},
        keys: const {},
        container: const {},
        history: const {},
        settings: const {},
        sshProxies: {
          'new-reuser': const SshProxy(
            id: 'new-reuser',
            name: 'reused-name',
            host: '10.0.0.55',
            port: 1080,
          ).toJson(),
          EntityStore.lastModKey: {
            'old-del': tsFuture,
            'new-reuser': tsFuture,
          },
        },
      );
      await tombstoneReuse.restoreStores(force: true);
      expect(_proxyStore.fetchOne('old-del'), isNull);
      expect(_proxyStore.fetchOne('new-reuser')?.name, 'reused-name');

      // 3-hop chain blocked by an untouched local proxy never leaves a temp name.
      await _proxyStore.clear();
      _proxyStore.put(
        const SshProxy(id: 'pA', name: 'alpha', host: '10.0.0.1', port: 1080),
      );
      _proxyStore.put(
        const SshProxy(id: 'pB', name: 'beta', host: '10.0.0.2', port: 1080),
      );
      _proxyStore.put(
        const SshProxy(id: 'pC', name: 'gamma', host: '10.0.0.3', port: 1080),
      );
      _proxyStore.put(
        const SshProxy(id: 'pD', name: 'delta', host: '10.0.0.4', port: 1080),
      );
      final blockedChain = BackupV2(
        version: BackupV2.formatVer,
        date: DateTime.now().millisecondsSinceEpoch,
        spis: const {},
        snippets: const {},
        keys: const {},
        container: const {},
        history: const {},
        settings: const {},
        sshProxies: {
          'pA': const SshProxy(id: 'pA', name: 'beta', host: '10.0.0.1', port: 1080).toJson(),
          'pB': const SshProxy(id: 'pB', name: 'gamma', host: '10.0.0.2', port: 1080).toJson(),
          'pC': const SshProxy(id: 'pC', name: 'delta', host: '10.0.0.3', port: 1080).toJson(),
        },
      );
      await blockedChain.restoreStores(force: true);
      for (final p in _proxyStore.fetch()) {
        expect(p.name, isNot(startsWith('__sb_restore_tmp_')));
      }
    },
  );

  test(
    'SyncRecords resolves aliased ssh_proxy references in both arrival orders and avoids occupied conflict names',
    () async {
      const localProxy = SshProxy(
        id: 'local-p',
        name: 'corp',
        type: SshProxyType.socks5,
        host: '10.0.0.2',
        port: 1080,
      );
      _proxyStore.put(localProxy);

      final baseMs = SyncClock.now();
      String h(int offset) =>
          syncStampOf(ms: BigInt.from(baseMs + offset), device: BigInt.one);

      // Order 1: Proxy arrives first (aliases remote-p1 -> local-p), then server arrives.
      const remoteProxy1 = SshProxy(
        id: 'remote-p1',
        name: 'corp',
        type: SshProxyType.socks5,
        host: '10.0.0.2',
        port: 1080,
      );
      const server1 = LegacySpiData(
        base: Spi(id: 's-order-1', name: 'web-1'),
        ssh: SshCredential(ip: '10.0.1.1', proxyId: 'remote-p1'),
      );
      EntityRecords.instance.write([
        (c: 'ssh_proxy', id: remoteProxy1.id, h: h(1), d: remoteProxy1.toJson()),
      ]);
      EntityRecords.instance.write([
        (
          c: 'server',
          id: server1.base.id,
          h: h(2),
          d: {
            'spi': jsonDecode(jsonEncode(server1.toJson())),
            'container': const <String, Object?>{},
            'pve': null,
          },
        ),
      ]);
      Stores.server.dropCache();
      expect(_proxyViaOf('s-order-1'), 'local-p');

      // Order 2: Server arrives first in an earlier batch, then aliased proxy arrives later.
      const remoteProxy2 = SshProxy(
        id: 'remote-p2',
        name: 'corp',
        type: SshProxyType.socks5,
        host: '10.0.0.2',
        port: 1080,
      );
      const server2 = LegacySpiData(
        base: Spi(id: 's-order-2', name: 'web-2'),
        ssh: SshCredential(ip: '10.0.1.2', proxyId: 'remote-p2'),
      );
      EntityRecords.instance.write([
        (
          c: 'server',
          id: server2.base.id,
          h: h(3),
          d: {
            'spi': jsonDecode(jsonEncode(server2.toJson())),
            'container': const <String, Object?>{},
            'pve': null,
          },
        ),
      ]);
      Stores.server.dropCache();
      // Pending proxy remains visible on the route and fails closed instead of dialing direct.
      final pendingServer2 = Stores.server.fetchOneRaw('s-order-2')!;
      expect(_proxyViaOf('s-order-2'), 'remote-p2');
      await expectLater(
        RouteDialService.dialSsh(pendingServer2),
        throwsA(
          isA<SSHErr>().having(
            (e) => e.message,
            'message',
            contains('unresolved reference remote-p2'),
          ),
        ),
      );

      final touched = EntityRecords.instance.write([
        (c: 'ssh_proxy', id: remoteProxy2.id, h: h(4), d: remoteProxy2.toJson()),
      ]);
      expect(touched, contains('server'));
      expect(_proxyViaOf('s-order-2'), 'local-p');

      // A server explicitly configured without a proxy keeps direct SSH behavior.
      const directServer = LegacySpiData(
        base: Spi(id: 's-direct-sync', name: 'direct-web'),
        ssh: SshCredential(ip: '10.0.1.99'),
      );
      EntityRecords.instance.write([
        (
          c: 'server',
          id: directServer.base.id,
          h: h(4),
          d: {
            'spi': jsonDecode(jsonEncode(directServer.toJson())),
            'container': const <String, Object?>{},
            'pve': null,
          },
        ),
      ]);
      Stores.server.dropCache();
      expect(_proxyViaOf('s-direct-sync'), isNull);

      // Order 3: Same batch with server arriving BEFORE its aliased proxy.
      const remoteProxy3 = SshProxy(
        id: 'remote-p3',
        name: 'corp',
        type: SshProxyType.socks5,
        host: '10.0.0.2',
        port: 1080,
      );
      const server3 = LegacySpiData(
        base: Spi(id: 's-order-3', name: 'web-3'),
        ssh: SshCredential(ip: '10.0.1.3', proxyId: 'remote-p3'),
      );
      EntityRecords.instance.write([
        (
          c: 'server',
          id: server3.base.id,
          h: h(5),
          d: {
            'spi': jsonDecode(jsonEncode(server3.toJson())),
            'container': const <String, Object?>{},
            'pve': null,
          },
        ),
        (c: 'ssh_proxy', id: remoteProxy3.id, h: h(6), d: remoteProxy3.toJson()),
      ]);
      Stores.server.dropCache();
      expect(_proxyViaOf('s-order-3'), 'local-p');

      // Local edit while pending prevents a stale proxy arrival from clobbering it.
      const remoteProxy4 = SshProxy(
        id: 'remote-p4',
        name: 'corp',
        type: SshProxyType.socks5,
        host: '10.0.0.2',
        port: 1080,
      );
      const server4 = LegacySpiData(
        base: Spi(id: 's-order-4', name: 'web-4'),
        ssh: SshCredential(ip: '10.0.1.4', proxyId: 'remote-p4'),
      );
      EntityRecords.instance.write([
        (
          c: 'server',
          id: server4.base.id,
          h: h(7),
          d: {
            'spi': jsonDecode(jsonEncode(server4.toJson())),
            'container': const <String, Object?>{},
            'pve': null,
          },
        ),
      ]);
      Stores.server.dropCache();
      // User switches pending server4 to direct locally (clearing pending via).
      final fetched4 = Stores.server.fetchOneRaw('s-order-4')!;
      final node4 = _primarySshNodeOf('s-order-4')!;
      Stores.server.saveWithOwned(
        fetched4.copyWith(name: 'web-4-direct'),
        credentials: Stores.credential.fetchOwnedBy('s-order-4'),
        nodes: Stores.node.fetchOwnedBy('s-order-4'),
        clearedPendingViaNodeIds: {node4.id},
      );
      EntityRecords.instance.write([
        (c: 'ssh_proxy', id: remoteProxy4.id, h: h(8), d: remoteProxy4.toJson()),
      ]);
      Stores.server.dropCache();
      expect(Stores.server.fetchOneRaw('s-order-4')!.name, 'web-4-direct');
      expect(_proxyViaOf('s-order-4'), isNull);

      // Unrelated local edit (e.g. adding a tag) on a pending-proxy server
      // succeeds without FK failure and still relinks once its proxy arrives.
      const remoteProxy5 = SshProxy(
        id: 'remote-p5',
        name: 'corp',
        type: SshProxyType.socks5,
        host: '10.0.0.2',
        port: 1080,
      );
      const server5 = LegacySpiData(
        base: Spi(id: 's-order-5', name: 'web-5'),
        ssh: SshCredential(ip: '10.0.1.5', proxyId: 'remote-p5'),
      );
      EntityRecords.instance.write([
        (
          c: 'server',
          id: server5.base.id,
          h: h(9),
          d: {
            'spi': jsonDecode(jsonEncode(server5.toJson())),
            'container': const <String, Object?>{},
            'pve': null,
          },
        ),
      ]);
      Stores.server.dropCache();
      final fetched5 = Stores.server.fetchOneRaw('s-order-5')!;
      expect(_proxyViaOf('s-order-5'), 'remote-p5');
      // Preserves pending proxy while editing tags locally.
      Stores.server.put(fetched5.copyWith(tags: const ['prod']));
      expect(Stores.server.fetchOneRaw('s-order-5')!.tags, ['prod']);
      expect(_proxyViaOf('s-order-5'), 'remote-p5');
      EntityRecords.instance.write([
        (c: 'ssh_proxy', id: remoteProxy5.id, h: h(10), d: remoteProxy5.toJson()),
      ]);
      expect(_proxyViaOf('s-order-5'), 'local-p');

      // Conflict-name generation skips occupied short and full-ID candidates.
      _proxyStore.put(
        const SshProxy(
          id: 'occ-short',
          name: 'corp (remcon)',
          host: '10.0.0.3',
          port: 1080,
        ),
      );
      _proxyStore.put(
        const SshProxy(
          id: 'occ-full',
          name: 'corp (remconflict1)',
          host: '10.0.0.4',
          port: 1080,
        ),
      );
      const conflicting = SshProxy(
        id: 'remconflict1',
        name: 'corp',
        host: '10.0.0.99',
        port: 1080,
      );
      // Stamp localProxy newer than conflicting so incoming yields its name.
      SyncRecorder.receiving(
        h(20),
        () {
          SyncRecorder.record('ssh_proxy', localProxy.id);
          SyncRecorder.record('node', localProxy.id);
        },
      );
      EntityRecords.instance.write([
        (
          c: 'ssh_proxy',
          id: conflicting.id,
          h: h(0),
          d: conflicting.toJson(),
        ),
      ]);
      _proxyStore.dropCache();
      expect(
        _proxyStore.fetchOne('remconflict1')?.name,
        'corp (remconflict1) 2',
      );
    },
  );

  test(
    'SyncRecords clears pending server proxy links on winning proxy tombstone (direct and aliased) while keeping merely absent proxies pending',
    () {
      final baseMs = SyncClock.now();
      String h(int offset) =>
          syncStampOf(ms: BigInt.from(baseMs + offset), device: BigInt.one);

      Map<String, Object?> serverDoc(LegacySpiData spi) => {
        'spi': jsonDecode(jsonEncode(spi.toJson())),
        'container': const <String, Object?>{},
        'pve': null,
      };

      // Server referencing a proxy that does not exist locally yet.
      const sDirect = LegacySpiData(
        base: Spi(id: 's-tomb-direct', name: 'tomb-direct'),
        ssh: SshCredential(ip: '10.0.2.1', proxyId: 'p-missing-tomb'),
      );
      // Server referencing an aliased proxy ID whose alias target has no row.
      SqliteDb.instance.execute(
        'INSERT INTO sync_state (k, v) VALUES (?, ?);',
        ['alias:ssh_proxy:p-alias-remote', 'p-alias-local'],
      );
      const sAliased = LegacySpiData(
        base: Spi(id: 's-tomb-alias', name: 'tomb-alias'),
        ssh: SshCredential(ip: '10.0.2.2', proxyId: 'p-alias-remote'),
      );
      // Server referencing a merely absent proxy with no tombstone.
      const sAbsent = LegacySpiData(
        base: Spi(id: 's-absent-only', name: 'absent-only'),
        ssh: SshCredential(ip: '10.0.2.3', proxyId: 'p-still-absent'),
      );

      EntityRecords.instance.write([
        (c: 'server', id: sDirect.base.id, h: h(1), d: serverDoc(sDirect)),
        (c: 'server', id: sAliased.base.id, h: h(2), d: serverDoc(sAliased)),
        (c: 'server', id: sAbsent.base.id, h: h(3), d: serverDoc(sAbsent)),
      ]);
      expect(_proxyViaOf(sDirect.base.id), 'p-missing-tomb');
      expect(_proxyViaOf(sAliased.base.id), 'p-alias-local');
      expect(_proxyViaOf(sAbsent.base.id), 'p-still-absent');

      // Winning tombstones arrive for p-missing-tomb and p-alias-remote even
      // though neither has a local ssh_proxy row.
      final touched = EntityRecords.instance.write([
        (c: 'ssh_proxy', id: 'p-missing-tomb', h: h(4), d: null),
        (c: 'ssh_proxy', id: 'p-alias-remote', h: h(5), d: null),
      ]);
      expect(touched, contains('server'));
      // Cache was invalidated by EntityRecords.write without manual dropCache.
      expect(_proxyViaOf(sDirect.base.id), isNull);
      expect(_proxyViaOf(sAliased.base.id), isNull);
      // Merely absent proxy (no tombstone) keeps its pending link intact.
      expect(_proxyViaOf(sAbsent.base.id), 'p-still-absent');

      // Tombstone arriving BEFORE a server referencing the deleted proxy clears
      // the route instead of creating a dead pending link.
      EntityRecords.instance.write([
        (c: 'ssh_proxy', id: 'p-pre-deleted', h: h(6), d: null),
      ]);
      const sAfterTomb = LegacySpiData(
        base: Spi(id: 's-after-tomb', name: 'after-tomb'),
        ssh: SshCredential(ip: '10.0.2.4', proxyId: 'p-pre-deleted'),
      );
      EntityRecords.instance.write([
        (c: 'server', id: sAfterTomb.base.id, h: h(7), d: serverDoc(sAfterTomb)),
      ]);
      expect(_proxyViaOf(sAfterTomb.base.id), isNull);

      // Same-batch alias tombstone + live canonical proxy update keeps the
      // pending server relinked to the live canonical proxy instead of direct.
      SqliteDb.instance.execute(
        'INSERT INTO sync_state (k, v) VALUES (?, ?);',
        ['alias:ssh_proxy:p-live-alias', 'p-live-canon'],
      );
      const sLiveAlias = LegacySpiData(
        base: Spi(id: 's-live-alias', name: 'live-alias'),
        ssh: SshCredential(ip: '10.0.2.5', proxyId: 'p-live-alias'),
      );
      EntityRecords.instance.write([
        (c: 'server', id: sLiveAlias.base.id, h: h(8), d: serverDoc(sLiveAlias)),
      ]);
      expect(_proxyViaOf(sLiveAlias.base.id), 'p-live-canon');
      const liveCanon = SshProxy(
        id: 'p-live-canon',
        name: 'live-canon',
        host: '10.0.0.88',
        port: 1080,
      );
      EntityRecords.instance.write([
        (c: 'ssh_proxy', id: 'p-live-alias', h: h(9), d: null),
        (c: 'ssh_proxy', id: liveCanon.id, h: h(10), d: liveCanon.toJson()),
      ]);
      expect(_proxyViaOf(sLiveAlias.base.id), 'p-live-canon');
    },
  );

  test(
    'ServerStore.rename transfers pending proxy on ID change only when SSH route is unchanged',
    () {
      final baseMs = SyncClock.now();
      String h(int offset) =>
          syncStampOf(ms: BigInt.from(baseMs + offset), device: BigInt.one);

      Map<String, Object?> serverDoc(LegacySpiData spi) => {
        'spi': jsonDecode(jsonEncode(spi.toJson())),
        'container': const <String, Object?>{},
        'pve': null,
      };

      // Case 1: ID change keeping the same pending proxy route transfers pending link.
      const s1 = LegacySpiData(
        base: Spi(id: 'srv-old-1', name: 'old-1'),
        ssh: SshCredential(ip: '10.0.3.1', proxyId: 'p-pending-1'),
      );
      EntityRecords.instance.write([
        (c: 'server', id: s1.base.id, h: h(1), d: serverDoc(s1)),
      ]);
      final loaded1 = Stores.server.fetchOneRaw('srv-old-1')!;
      final node1Id = _primarySshNodeOf('srv-old-1')!.id;
      expect(_proxyViaOf('srv-old-1'), 'p-pending-1');

      final renamed1 = loaded1.copyWith(id: 'srv-new-1', name: 'new-1');
      Stores.server.rename(loaded1, renamed1);
      expect(Stores.server.fetchOneRaw('srv-old-1'), isNull);
      expect(_proxyViaOf('srv-new-1'), 'p-pending-1');

      // When p-pending-1 later arrives, srv-new-1 relinks automatically.
      const p1 = SshProxy(
        id: 'p-pending-1',
        name: 'arrived-1',
        host: '10.0.0.10',
        port: 1080,
      );
      EntityRecords.instance.write([
        (c: 'ssh_proxy', id: p1.id, h: h(2), d: p1.toJson()),
      ]);
      expect(_proxyViaOf('srv-new-1'), 'p-pending-1');
      // Pending entry in sync_state is now cleared (FK column holds the link).
      expect(PendingRefs.nodeViaOf(Stores.node.db, node1Id), isNull);

      // Case 2: ID change that explicitly clears pending via to direct does NOT transfer pending.
      const s2 = LegacySpiData(
        base: Spi(id: 'srv-old-2', name: 'old-2'),
        ssh: SshCredential(ip: '10.0.3.2', proxyId: 'p-pending-2'),
      );
      EntityRecords.instance.write([
        (c: 'server', id: s2.base.id, h: h(3), d: serverDoc(s2)),
      ]);
      final loaded2 = Stores.server.fetchOneRaw('srv-old-2')!;
      final node2 = _primarySshNodeOf('srv-old-2')!;
      final creds2 = [
        for (final c in Stores.credential.fetchOwnedBy('srv-old-2'))
          c.withOwnership(name: null, ownerServerId: 'srv-new-2'),
      ];
      final nodes2 = [
        for (final n in Stores.node.fetchOwnedBy('srv-old-2'))
          n.withOwnership(name: null, ownerServerId: 'srv-new-2'),
      ];
      Stores.server.rename(
        loaded2,
        loaded2.copyWith(id: 'srv-new-2'),
        ownedCredentials: creds2,
        ownedNodes: nodes2,
        clearedPendingViaNodeIds: {node2.id},
      );
      expect(_primarySshNodeOf('srv-new-2'), isNotNull);
      expect(_proxyViaOf('srv-new-2'), isNull);

      const p2 = SshProxy(
        id: 'p-pending-2',
        name: 'arrived-2',
        host: '10.0.0.11',
        port: 1080,
      );
      EntityRecords.instance.write([
        (c: 'ssh_proxy', id: p2.id, h: h(4), d: p2.toJson()),
      ]);
      expect(_primarySshNodeOf('srv-new-2'), isNotNull);
      expect(_proxyViaOf('srv-new-2'), isNull);

      // Case 3: ID change that switches to a CommandNode does NOT transfer pending.
      const s3 = LegacySpiData(
        base: Spi(id: 'srv-old-3', name: 'old-3'),
        ssh: SshCredential(ip: '10.0.3.3', proxyId: 'p-pending-3'),
      );
      EntityRecords.instance.write([
        (c: 'server', id: s3.base.id, h: h(5), d: serverDoc(s3)),
      ]);
      final loaded3 = Stores.server.fetchOneRaw('srv-old-3')!;
      final node3 = _primarySshNodeOf('srv-old-3')!;
      final cmdNode = const CommandNode(
        id: 'srv-new-3:cmd',
        ownerServerId: 'srv-new-3',
        command: 'nc %h %p',
      );
      final creds3 = [
        for (final c in Stores.credential.fetchOwnedBy('srv-old-3'))
          c.withOwnership(name: null, ownerServerId: 'srv-new-3'),
      ];
      final nodes3 = <Node>[
        cmdNode,
        node3.copyWith(
          ownerServerId: () => 'srv-new-3',
          via: () => cmdNode.id,
        ),
      ];
      Stores.server.rename(
        loaded3,
        loaded3.copyWith(id: 'srv-new-3'),
        ownedCredentials: creds3,
        ownedNodes: nodes3,
        clearedPendingViaNodeIds: {node3.id},
      );
      expect(_proxyViaOf('srv-new-3'), cmdNode.id);
      expect(
        Stores.node.fetchOne(cmdNode.id),
        isA<CommandNode>().having((c) => c.command, 'command', 'nc %h %p'),
      );
    },
  );

  test(
    'BackupV2 excludes out-of-range proxy ports, avoids temp-name collisions with target names, and preserves unresolved server proxyId fail-closed',
    () async {
      // 1. Out-of-range port proxy cannot release its name to another proxy,
      //    and valid swaps still commit both final names.
      _proxyStore.put(
        const SshProxy(id: 'pA', name: 'alpha', host: '10.0.0.1', port: 1080),
      );
      _proxyStore.put(
        const SshProxy(id: 'pB', name: 'beta', host: '10.0.0.2', port: 1080),
      );
      _proxyStore.put(
        const SshProxy(id: 'pX', name: 'x-name', host: '10.0.0.3', port: 1080),
      );
      _proxyStore.put(
        const SshProxy(id: 'pY', name: 'y-name', host: '10.0.0.4', port: 1080),
      );
      final badPortBackup = BackupV2(
        version: BackupV2.formatVer,
        date: DateTime.now().millisecondsSinceEpoch,
        spis: const {},
        snippets: const {},
        keys: const {},
        container: const {},
        history: const {},
        settings: const {},
        sshProxies: {
          // pA wants 'beta', currently held by pB.
          'pA': const SshProxy(id: 'pA', name: 'beta', host: '10.0.0.11', port: 1080).toJson(),
          // pB has an out-of-range port (rejected by CHECK constraint) and tries to move to 'gamma'.
          'pB': const SshProxy(id: 'pB', name: 'gamma', host: '10.0.0.22', port: 0).toJson(),
          // Valid swap between pX and pY.
          'pX': const SshProxy(id: 'pX', name: 'y-name', host: '10.0.0.33', port: 1080).toJson(),
          'pY': const SshProxy(id: 'pY', name: 'x-name', host: '10.0.0.44', port: 1080).toJson(),
        },
      );
      await badPortBackup.restoreStores(force: true);
      // pB was excluded so pB kept 'beta' and pA kept 'alpha' (no temp name).
      expect(_proxyStore.fetchOne('pB')?.name, 'beta');
      expect(_proxyStore.fetchOne('pB')?.port, 1080);
      expect(_proxyStore.fetchOne('pA')?.name, 'alpha');
      // Valid swap succeeded.
      expect(_proxyStore.fetchOne('pX')?.name, 'y-name');
      expect(_proxyStore.fetchOne('pY')?.name, 'x-name');

      // 2. Temp-name reservation avoids colliding with target names of winning
      //    backup proxies even when an existing proxy claims targetTmpName first
      //    while p1 is still parked.
      await _proxyStore.clear();
      _proxyStore.put(
        const SshProxy(id: 'p1', name: 'alpha', host: '10.0.0.1', port: 1080),
      );
      _proxyStore.put(
        const SshProxy(id: 'p2', name: 'beta', host: '10.0.0.2', port: 1080),
      );
      _proxyStore.put(
        const SshProxy(id: 'p3', name: 'gamma', host: '10.0.0.3', port: 1080),
      );
      final targetTmpName = '__sb_restore_tmp_p1_0';
      final tmpCollisionBackup = BackupV2(
        version: BackupV2.formatVer,
        date: DateTime.now().millisecondsSinceEpoch,
        spis: const {},
        snippets: const {},
        keys: const {},
        container: const {},
        history: const {},
        settings: const {},
        sshProxies: {
          'p3': SshProxy(id: 'p3', name: targetTmpName, host: '10.0.0.30', port: 1080).toJson(),
          'p1': const SshProxy(id: 'p1', name: 'beta', host: '10.0.0.10', port: 1080).toJson(),
          'p2': const SshProxy(id: 'p2', name: 'alpha', host: '10.0.0.20', port: 1080).toJson(),
        },
      );
      await tmpCollisionBackup.restoreStores(force: true);
      expect(_proxyStore.fetchOne('p1')?.name, 'beta');
      expect(_proxyStore.fetchOne('p2')?.name, 'alpha');
      expect(_proxyStore.fetchOne('p3')?.name, targetTmpName);

      // 3. Server restore retains unresolved nonempty proxyId via pending link
      //    (fail-closed), keeps direct servers direct, and relinks once proxy is restored.
      await _proxyStore.clear();
      await Stores.server.clear();
      final unresolvedBackup = BackupV2(
        version: BackupV2.formatVer,
        date: DateTime.now().millisecondsSinceEpoch,
        spis: {
          's-unresolved': jsonDecode(
            jsonEncode(
              const LegacySpiData(
                base: Spi(id: 's-unresolved', name: 'unresolved-srv'),
                ssh: SshCredential(ip: '10.0.4.1', proxyId: 'p-missing-bak'),
              ).toJson(),
            ),
          ),
          's-direct-bak': jsonDecode(
            jsonEncode(
              const LegacySpiData(
                base: Spi(id: 's-direct-bak', name: 'direct-bak-srv'),
                ssh: SshCredential(ip: '10.0.4.2'),
              ).toJson(),
            ),
          ),
        },
        snippets: const {},
        keys: const {},
        container: const {},
        history: const {},
        settings: const {},
        sshProxies: const {},
      );
      await unresolvedBackup.restoreStores(force: true);
      final restoredUnresolved = Stores.server.fetchOneRaw('s-unresolved')!;
      expect(_proxyViaOf('s-unresolved'), 'p-missing-bak');
      await expectLater(
        RouteDialService.dialSsh(restoredUnresolved),
        throwsA(
          isA<SSHErr>().having(
            (e) => e.message,
            'message',
            contains('unresolved reference p-missing-bak'),
          ),
        ),
      );
      expect(_proxyViaOf('s-direct-bak'), isNull);

      // Restoring the missing proxy later relinks the pending server.
      final proxyFollowup = BackupV2(
        version: BackupV2.formatVer,
        date: DateTime.now().millisecondsSinceEpoch,
        spis: const {},
        snippets: const {},
        keys: const {},
        container: const {},
        history: const {},
        settings: const {},
        sshProxies: {
          'p-missing-bak': const SshProxy(
            id: 'p-missing-bak',
            name: 'later-proxy',
            host: '10.0.0.50',
            port: 1080,
          ).toJson(),
        },
      );
      await proxyFollowup.restoreStores(force: false);
      expect(_proxyViaOf('s-unresolved'), 'p-missing-bak');
      expect(Stores.server.pendingProxyIdOf('s-unresolved'), isNull);
    },
  );

  test(
    'BackupV2 resolves pending server proxies through restore ID mapping, clears pending links on backup deletion stamps, handles non-int stamps uniformly, and keeps proxy creds in backups',
    () async {
      // 1. Pending server referencing remote proxy ID resolves through the
      //    restore's name-reconciled ID mapping when the mapped proxy exists.
      _proxyStore.put(
        const SshProxy(
          id: 'local-corp',
          name: 'corp',
          host: '10.0.0.1',
          port: 1080,
        ),
      );
      const pendingRemapSrv = LegacySpiData(
        base: Spi(id: 's-pend-remap', name: 'pend-remap'),
        ssh: SshCredential(ip: '10.0.6.1', proxyId: 'remote-corp'),
      );
      Stores.server.saveLegacy(pendingRemapSrv, strict: false);
      Stores.server.dropCache();
      expect(_proxyViaOf('s-pend-remap'), 'remote-corp');

      final remapBackup = BackupV2(
        version: BackupV2.formatVer,
        date: DateTime.now().millisecondsSinceEpoch,
        spis: const {},
        snippets: const {},
        keys: const {},
        container: const {},
        history: const {},
        settings: const {},
        sshProxies: {
          'remote-corp': const SshProxy(
            id: 'remote-corp',
            name: 'corp',
            host: '10.0.0.2',
            port: 1080,
          ).toJson(),
        },
      );
      await remapBackup.restoreStores(force: true);
      expect(_proxyViaOf('s-pend-remap'), 'local-corp');
      expect(Stores.server.pendingProxyIdOf('s-pend-remap'), isNull);

      // 2. Backup deletion stamp clears pending server links even when no local
      //    ssh_proxy row or tombstone exists, while preserving pending links
      //    with neither a record nor a deletion stamp.
      await _proxyStore.clear();
      await Stores.server.clear();
      const sPendDel = LegacySpiData(
        base: Spi(id: 's-pend-del', name: 'pend-del'),
        ssh: SshCredential(ip: '10.0.6.2', proxyId: 'p-bak-deleted'),
      );
      const sPendKeep = LegacySpiData(
        base: Spi(id: 's-pend-keep', name: 'pend-keep'),
        ssh: SshCredential(ip: '10.0.6.3', proxyId: 'p-bak-absent'),
      );
      Stores.server.saveLegacy(sPendDel, strict: false);
      Stores.server.saveLegacy(sPendKeep, strict: false);
      Stores.server.dropCache();

      final delStampBackup = BackupV2(
        version: BackupV2.formatVer,
        date: SyncClock.now() + 5000,
        spis: const {},
        snippets: const {},
        keys: const {},
        container: const {},
        history: const {},
        settings: const {},
        sshProxies: {
          EntityStore.lastModKey: {'p-bak-deleted': SyncClock.now() + 5000},
        },
      );
      await delStampBackup.restoreStores(force: false);
      expect(_proxyViaOf('s-pend-del'), isNull);
      expect(Stores.server.pendingProxyIdOf('s-pend-del'), isNull);
      expect(_proxyViaOf('s-pend-keep'), 'p-bak-absent');
      expect(Stores.server.pendingProxyIdOf('s-pend-keep'), 'p-bak-absent');

      // ServerStore.clear removes pending proxy entries atomically with server rows.
      await Stores.server.clear();
      expect(Stores.server.pendingProxyIdOf('s-pend-keep'), isNull);

      // 2b. Newer local proxy tombstone still clears pending server links even
      //     when the backup carries an older deletion stamp for that proxy.
      await _proxyStore.clear();
      _proxyStore.put(
        const SshProxy(
          id: 'p-local-tomb',
          name: 'local-tomb',
          host: '10.0.0.9',
          port: 1080,
        ),
      );
      _proxyStore.deleteById('p-local-tomb');
      final localTombTs = _proxyStore.timestamps['p-local-tomb']!;
      final olderTombBackup = BackupV2(
        version: BackupV2.formatVer,
        date: localTombTs - 1000,
        spis: {
          's-older-tomb': jsonDecode(
            jsonEncode(
              const LegacySpiData(
                base: Spi(id: 's-older-tomb', name: 'older-tomb-srv'),
                ssh: SshCredential(ip: '10.0.6.4', proxyId: 'p-local-tomb'),
              ).toJson(),
            ),
          ),
        },
        snippets: const {},
        keys: const {},
        container: const {},
        history: const {},
        settings: const {},
        sshProxies: {
          EntityStore.lastModKey: {'p-local-tomb': localTombTs - 1000},
        },
      );
      await olderTombBackup.restoreStores(force: false);
      expect(_proxyViaOf('s-older-tomb'), isNull);
      expect(Stores.server.pendingProxyIdOf('s-older-tomb'), isNull);

      // 3. Non-integer proxy stamps are rejected consistently by both the name
      //    planner and EntityStore.merge, preventing name collisions.
      await _proxyStore.clear();
      _proxyStore.put(
        const SshProxy(id: 'p-local', name: 'alpha', host: '10.0.0.1', port: 1080),
      );
      final localTs = _proxyStore.timestamps['p-local']!;
      final nonIntStampBackup = BackupV2(
        version: BackupV2.formatVer,
        date: localTs + 5000,
        spis: const {},
        snippets: const {},
        keys: const {},
        container: const {},
        history: const {},
        settings: const {},
        sshProxies: {
          // Double timestamp is ignored by EntityStore.merge; planner must agree
          // so 'alpha' stays occupied and p-new receives a disambiguated name.
          'p-local': const SshProxy(
            id: 'p-local',
            name: 'gamma',
            host: '10.0.0.1',
            port: 1080,
          ).toJson(),
          'p-new': const SshProxy(
            id: 'p-new',
            name: 'alpha',
            host: '10.0.0.99',
            port: 1080,
          ).toJson(),
          EntityStore.lastModKey: {
            'p-local': (localTs + 5000).toDouble(),
            'p-new': localTs + 5000,
          },
        },
      );
      await nonIntStampBackup.restoreStores(force: false);
      expect(_proxyStore.fetchOne('p-local')?.name, 'alpha');
      expect(_proxyStore.fetchOne('p-new')?.name, 'alpha (p-new)');

      // 4. A backup keeps proxy credentials and routes: it is always sealed.
      await _proxyStore.clear();
      await Stores.server.clear();
      _proxyStore.put(
        const SshProxy(
          id: 'p-secret',
          name: 'corp-auth',
          type: SshProxyType.socks5,
          host: 'proxy.corp.local',
          port: 1080,
          user: 'alice',
          pwd: 'top-secret-password',
        ),
      );
      seedSshServer(
        id: 's-secret-route',
        name: 'secret-route-srv',
        host: '10.0.7.1',
        via: 'p-secret',
      );

      final loaded = await BackupArchive.loadFromStore(only: const {});
      final encProxyNode = loaded.nodes['p-secret'] as Map<String, dynamic>;
      final encProxyCred =
          loaded.credentials[RouteIds.proxyCredential('p-secret')]
              as Map<String, dynamic>;
      expect(encProxyNode['host'], 'proxy.corp.local');
      expect(encProxyCred['user'], 'alice');
      expect(encProxyCred['pwd'], 'top-secret-password');
      final routeNodes = (loaded.spis['s-secret-route'] as Map)['routes'] as List;
      expect(routeNodes, isNotEmpty);
      final sshNodeId = (routeNodes.first as Map)['nodeId'] as String;
      expect((loaded.nodes[sshNodeId] as Map)['via'], 'p-secret');
    },
  );

  test(
    'EntityRecords.write retains and restores linked servers across same-batch alias tombstone + surviving canonical proxy, and leaves them cleared on final delete',
    () {
      Map<String, Object?> serverDoc(LegacySpiData spi) => {
        'spi': jsonDecode(jsonEncode(spi.toJson())),
        'container': const <String, Object?>{},
        'pve': null,
      };

      const canon = SshProxy(
        id: 'p-canon-keep',
        name: 'canon-keep',
        host: '10.0.0.10',
        port: 1080,
      );
      _proxyStore.put(canon);
      SqliteDb.instance.execute(
        'INSERT INTO sync_state (k, v) VALUES (?, ?);',
        ['alias:ssh_proxy:p-alias-del', 'p-canon-keep'],
      );
      const sKeep = LegacySpiData(
        base: Spi(id: 's-linked-keep', name: 'linked-keep'),
        ssh: SshCredential(ip: '10.0.8.1', proxyId: 'p-canon-keep'),
      );
      const sChanged = LegacySpiData(
        base: Spi(id: 's-linked-changed', name: 'linked-changed'),
        ssh: SshCredential(ip: '10.0.8.2', proxyId: 'p-canon-keep'),
      );
      Stores.server.saveLegacy(sKeep);
      Stores.server.saveLegacy(sChanged);

      // Use HLC stamps strictly newer than the local setup writes above.
      final opBaseMs = SyncClock.now() + 10000;
      String opH(int offset) =>
          syncStampOf(ms: BigInt.from(opBaseMs + offset), device: BigInt.one);

      // Same batch deletes the alias (triggering DELETE + ON DELETE SET NULL on
      // p-canon-keep) and re-writes p-canon-keep, while also switching
      // s-linked-changed to Direct.
      final updatedCanon = canon.copyWith(host: '10.0.0.11');
      final sChangedDirect = sChanged.copyWith(
        ssh: () => sChanged.ssh!.copyWith(proxyId: () => null),
      );
      final hAliasDel = opH(1);
      final hCanonUpdate = opH(2);
      final touched = EntityRecords.instance.write([
        (c: 'ssh_proxy', id: 'p-alias-del', h: hAliasDel, d: null),
        (c: 'ssh_proxy', id: updatedCanon.id, h: hCanonUpdate, d: updatedCanon.toJson()),
        (c: 'server', id: sChanged.base.id, h: opH(3), d: serverDoc(sChangedDirect)),
      ]);
      expect(touched, contains('server'));
      // Canonical proxy update and alias deletion both persisted in store/sync state.
      _proxyStore.dropCache();
      expect(_proxyStore.fetchOne('p-canon-keep')?.host, '10.0.0.11');
      final aliasSyncRow = SqliteDb.instance
          .select(
            "SELECT hlc FROM sync_record WHERE c = 'ssh_proxy' AND id = ?;",
            ['p-alias-del'],
          )
          .singleOrNull;
      expect(aliasSyncRow?['hlc'], hAliasDel);
      final canonSyncRow = SqliteDb.instance
          .select(
            "SELECT hlc FROM sync_record WHERE c = 'ssh_proxy' AND id = ?;",
            ['p-canon-keep'],
          )
          .singleOrNull;
      expect(canonSyncRow?['hlc'], hCanonUpdate);
      // Unchanged server keeps its canonical proxy link; batch-changed server stays Direct.
      expect(_proxyViaOf('s-linked-keep'), 'p-canon-keep');
      expect(_proxyViaOf('s-linked-changed'), isNull);

      // Final tombstone with no surviving proxy marks p-canon-keep held so it
      // disappears from live proxy queries and s-linked-keep fails closed.
      final touchedDel = EntityRecords.instance.write([
        (c: 'ssh_proxy', id: 'p-canon-keep', h: opH(4), d: null),
      ]);
      expect(touchedDel, contains('server'));
      expect(_proxyStore.fetchOne('p-canon-keep'), isNull);
      expect(HeldRows.heldIds(Stores.node.db, 'node'), contains('p-canon-keep'));
      final keepAfter = Stores.server.fetchOneRaw('s-linked-keep')!;
      expect(Stores.server.routePlanner().candidates(keepAfter).single.isPending, isTrue);
    },
  );

  test(
    'BackupV2 transitively blocked renames preserve non-colliding fields and disambiguate colliding new inserts',
    () async {
      _proxyStore.put(
        const SshProxy(id: 'p1', name: 'alpha', host: '10.0.0.1', port: 1080),
      );
      _proxyStore.put(
        const SshProxy(id: 'p2', name: 'beta', host: '10.0.0.2', port: 1080),
      );
      _proxyStore.put(
        const SshProxy(id: 'p3', name: 'gamma', host: '10.0.0.3', port: 1080),
      );
      final backup = BackupV2(
        version: BackupV2.formatVer,
        date: DateTime.now().millisecondsSinceEpoch,
        spis: const {},
        snippets: const {},
        keys: const {},
        container: const {},
        history: const {},
        settings: const {},
        sshProxies: {
          // p1 -> beta (blocked transitively by p2 -> gamma -> p3 invalid)
          'p1': const SshProxy(id: 'p1', name: 'beta', host: '10.0.0.11', port: 1081).toJson(),
          'p2': const SshProxy(id: 'p2', name: 'gamma', host: '10.0.0.22', port: 1082).toJson(),
          'p3': const SshProxy(id: 'p3', name: 'delta', host: '10.0.0.33', port: 0).toJson(),
          // New insert claiming 'alpha', which p1 still holds.
          'pNew': const SshProxy(id: 'pNew', name: 'alpha', host: '10.0.0.44', port: 1084).toJson(),
        },
      );
      await backup.restoreStores(force: true);

      // p3 was malformed so it stayed unchanged; p2 and p1 kept their existing
      // names while applying their valid host/port updates.
      expect(_proxyStore.fetchOne('p3')?.name, 'gamma');
      expect(_proxyStore.fetchOne('p3')?.port, 1080);
      expect(_proxyStore.fetchOne('p2')?.name, 'beta');
      expect(_proxyStore.fetchOne('p2')?.host, '10.0.0.22');
      expect(_proxyStore.fetchOne('p1')?.name, 'alpha');
      expect(_proxyStore.fetchOne('p1')?.host, '10.0.0.11');
      // pNew was disambiguated instead of being dropped by UNIQUE(name).
      final inserted = _proxyStore.fetchOne('pNew');
      expect(inserted, isNotNull);
      expect(inserted!.name, 'alpha (pNew)');
      expect(inserted.host, '10.0.0.44');
    },
  );
}

SshNode? _primarySshNodeOf(String serverId) {
  final spi = Stores.server.fetchOneRaw(serverId);
  if (spi == null) return null;
  return SpiRouteQuery.primarySshNodeOf(spi);
}

String? _proxyViaOf(String serverId) {
  final node = _primarySshNodeOf(serverId);
  if (node == null) return null;
  return node.via ?? PendingRefs.nodeViaOf(Stores.node.db, node.id);
}

const _proxyStore = _TestProxyStore();

/// Test-only adapter projecting shared [ProxyNode] + [ProxyCredential] rows in
/// [Stores.node]/[Stores.credential] as legacy [SshProxy] records for pre-v53
/// backup, share, and sync convergence tests.
final class _TestProxyStore {
  const _TestProxyStore();

  SshProxy? _toProxy(Node? node) {
    if (node is! ProxyNode || !node.isShared) return null;
    final cred = node.credentialId == null
        ? null
        : Stores.credential.fetchOneRaw(node.credentialId!);
    final proxyCred = cred is route.ProxyCredential ? cred : null;
    return SshProxy(
      id: node.id,
      name: node.name!,
      type: node.type.toLegacy(),
      host: node.host,
      port: node.port,
      user: proxyCred?.user,
      pwd: proxyCred?.pwd,
    );
  }

  List<SshProxy> fetch() => [
    for (final n in Stores.node.fetch()) ?_toProxy(n),
  ];

  SshProxy? fetchOne(String id) => _toProxy(Stores.node.fetchOne(id));

  void put(SshProxy proxy) {
    final lifted = LegacySpi.liftProxy(proxy);
    if (lifted.credential case final cred?) {
      Stores.credential.put(cred);
    }
    Stores.node.put(lifted.node);
  }

  void deleteById(String id) {
    Stores.node.deleteById(id);
  }

  void dropCache() {
    Stores.node.dropCache();
    Stores.credential.dropCache();
  }

  Future<void> clear() async {
    final db = Stores.node.db;
    db.execute(
      'UPDATE node SET via = NULL WHERE via IN '
      "(SELECT id FROM node WHERE kind = 'proxy' AND name IS NOT NULL);",
    );
    db.execute("DELETE FROM node WHERE kind = 'proxy' AND name IS NOT NULL;");
    db.execute(
      "DELETE FROM credential WHERE kind = 'proxy' AND name IS NOT NULL;",
    );
    db.execute("DELETE FROM tombstone WHERE tbl IN ('node', 'credential');");
    Stores.node.dropCache();
    Stores.credential.dropCache();
    Stores.server.dropCache();
  }

  Map<String, int> get timestamps => Stores.node.timestamps;
}
