import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/store/migrations/all.dart';
import 'package:server_box/data/store/migrations/m046_ssh_proxy.dart';
import 'package:server_box/data/store/migrations/m050_tailscale_account.dart';
import 'package:server_box/data/store/migrations/m051_ssh_tailcat.dart';
import 'package:server_box/data/store/migrations/m052_server_routes.dart';
import 'package:server_box/data/store/node.dart';
import 'package:server_box/data/store/schema.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/data/store/tables.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/route_fixture.dart';
import '../helpers/server_ddl.dart';

String _proxyTableShape() => '${(
  [
    for (final r in SqliteDb.instance.select('PRAGMA table_info(ssh_proxy);'))
      (r['name'], r['type'], r['notnull'], r['pk']),
  ],
  [
    for (final r in SqliteDb.instance.select('PRAGMA table_info(server);'))
      if (r['name'] == 'ssh_proxy_id') (r['name'], r['type'], r['notnull']),
  ],
  [
    for (final r in SqliteDb.instance.select('PRAGMA foreign_key_list(server);'))
      if (r['from'] == 'ssh_proxy_id')
        (r['table'], r['from'], r['to'], r['on_delete']),
  ],
)}';

Future<void> _v46() async {
  await createTables(SqliteDb.instance);
  createV52LegacyTables();
  replaceServerTable(v52ServerDdl);
  final db = SqliteDb.instance;
  db.execute('PRAGMA foreign_keys = OFF;');
  db.execute('DROP INDEX IF EXISTS idx_server_ssh_tailscale;');
  db.execute('DROP INDEX IF EXISTS idx_server_monitor_tailscale;');
  db.execute('ALTER TABLE server DROP COLUMN ssh_tailscale_account_id;');
  db.execute('ALTER TABLE server DROP COLUMN monitor_tailscale_account_id;');
  db.execute('DROP TABLE tailscale_account;');
  db.execute('DROP INDEX IF EXISTS idx_server_ssh_proxy;');
  db.execute('ALTER TABLE server DROP COLUMN ssh_proxy_id;');
  db.execute('DROP TABLE ssh_proxy;');
  db.execute('PRAGMA foreign_keys = ON;');
}

void main() {
  setUp(() => SqliteDb.openInMemory());

  tearDown(() async {
    await closeTables();
    await SqliteDb.close();
  });

  test('is registered once, from 46', () {
    expect(const SshProxyMigration().from, 46);
    expect(const SshProxyMigration().olderBuildsRead, isFalse);
    expect(kSchemaMigrations.whereType<SshProxyMigration>(), hasLength(1));
  });

  test('creates the same table and server column shape as a fresh database', () async {
    await createTables(SqliteDb.instance);
    createV52LegacyTables();
    replaceServerTable(v52ServerDdl);
    final fresh = _proxyTableShape();
    await closeTables();
    await SqliteDb.close();
    SqliteDb.openInMemory();
    await _v46();

    await const SshProxyMigration().apply();
    // Idempotent re-run.
    await const SshProxyMigration().apply();

    expect(_proxyTableShape(), fresh);
    final indexes = SqliteDb.instance
        .select("SELECT name FROM sqlite_master WHERE type = 'index';")
        .map((r) => r['name'])
        .toSet();
    expect(indexes, contains('idx_server_ssh_proxy'));
  });

  test('allows storing proxies and linking servers after migration', () async {
    await _v46();
    await const SshProxyMigration().apply();
    await const TailscaleAccountMigration().apply();
    await const SshTailcatMigration().apply();
    await const ServerRoutesMigration().apply();

    final nodeStore = NodeStore();
    const proxyNode = ProxyNode(
      id: 'p1',
      name: 'socks',
      type: ProxyType.socks5,
      host: '127.0.0.1',
      port: 1080,
    );
    nodeStore.put(proxyNode);
    final serverStore = ServerStore();
    final linked = sshServerFixture(
      id: 's1',
      name: 'host',
      host: '10.0.0.1',
      via: 'p1',
    );
    serverStore.saveWithOwned(
      linked.spi,
      credentials: linked.credentials,
      nodes: linked.nodes,
    );

    expect(
      SpiRouteQuery.primarySshNodeOf(
        serverStore.fetchOneRaw('s1')!,
        nodesById: {for (final n in NodeStore().fetch()) n.id: n},
      )!.via,
      'p1',
    );
    expect(nodeStore.dependantsOf('p1'), {'s1'});

    // Unlinking the server allows deleting the shared proxy node cleanly.
    final unlinked = sshServerFixture(
      id: 's1',
      name: 'host',
      host: '10.0.0.1',
    );
    serverStore.saveWithOwned(
      unlinked.spi,
      credentials: unlinked.credentials,
      nodes: unlinked.nodes,
    );
    expect(nodeStore.dependantsOf('p1'), isEmpty);
    nodeStore.deleteById('p1');
    expect(nodeStore.fetchOneRaw('p1'), isNull);
  });

  test(
    'upgrades a real v46 database file and preserves existing records',
    () async {
      await closeTables();
      await SqliteDb.close();

      TestWidgetsFlutterBinding.ensureInitialized();
      final rng = Random(46);
      FlutterSecureStorage.setMockInitialValues({
        'hivePwd': base64UrlEncode(
          Uint8List.fromList(List<int>.generate(32, (_) => rng.nextInt(256))),
        ),
      });
      SharedPreferences.setMockInitialValues({});
      await PrefStore.shared.init();

      final tmp = await Directory.systemTemp.createTemp('sb-m046-real-');
      addTearDown(() async {
        await getIt.reset();
        await closeTables();
        await SqliteDb.close();
        if (tmp.existsSync()) await tmp.delete(recursive: true);
      });
      Paths.doc = tmp.path;
      final dbDir = Directory('${tmp.path}/store')..createSync();
      await File(
        'test/fixtures/schema/v46_store.db',
      ).copy('${dbDir.path}/${SqliteDb.fileName}');

      await SqliteDb.open(dbDir.path);
      expect(SchemaVersion.stored, 46);

      await Stores.init();
      await SchemaVersion.migrate(kSchemaMigrations);
      expect(SchemaVersion.stored, SchemaVersion.current);

      // Every pre-existing v46 record survives the upgrade intact.
      expect(Stores.key.fetchOneRaw('k-v46')?.name, 'prod-ed25519');
      expect(Stores.bmcCredential.fetchOneRaw('bmc-cred-v46')?.user, 'admin');
      final jump = Stores.server.fetchOneRaw('jump-v46');
      expect(jump?.name, 'bastion');
      final jumpNode = SpiRouteQuery.primarySshNodeOf(jump!);
      expect(jumpNode?.host, '10.0.0.1');
      expect(jumpNode?.via, isNull);

      final app = Stores.server.fetchOneRaw('srv-v46');
      expect(app, isNotNull);
      expect(app!.name, 'app-01');
      final appNode = SpiRouteQuery.primarySshNodeOf(app)!;
      final appCred = SpiRouteQuery.primarySshCredentialOf(app)!;
      expect(appNode.host, '10.0.1.10');
      expect(appNode.port, 2222);
      expect(appCred.user, 'deploy');
      expect(appCred.keyIds, ['k-v46']);
      expect(appNode.via, jumpNode!.id);
      expect(app.sshUsage?.moshEnabled, isTrue);
      expect(app.sshUsage?.moshPort, '60000:60010');
      expect(app.sshUsage?.moshServerPath, '/usr/bin/mosh-server');
      expect(app.sshUsage?.moshPrediction, MoshPrediction.always);
      expect(
        SpiRouteQuery.enabledMonitorNodesOf(app).single.url.toString(),
        'https://10.0.1.10:3770',
      );
      expect(app.tags, unorderedEquals(['prod', 'web']));
      expect(app.envs, {'ENV': 'prod'});
      expect(app.custom?.preferTempDev, 'k10temp');
      expect(app.custom?.tempIsCelsius, isFalse);

      final bmc = Stores.bmcTarget.fetchOneRaw('bmc-v46');
      expect(bmc?.serverId, 'srv-v46');
      expect(bmc?.credId, 'bmc-cred-v46');
      expect(Stores.snippet.fetchOneRaw('snip-v46')?.script, 'uptime');
      expect(Stores.setting.timeout.fetch(), 12);

      // Migrated database accepts new proxies and links existing servers.
      const proxy = ProxyNode(
        id: 'p-new',
        name: 'corp-socks',
        type: ProxyType.socks5,
        host: '127.0.0.1',
        port: 1080,
      );
      Stores.node.put(proxy);
      Stores.node.put(jumpNode.copyWith(via: () => proxy.id));
      expect(
        SpiRouteQuery.primarySshNodeOf(
          Stores.server.fetchOneRaw('jump-v46')!,
        )!.via,
        'p-new',
      );
      // Both `jump-v46` and `srv-v46` (which jumps via `jump-v46`) now
      // transitively depend on `p-new`.
      expect(Stores.node.dependantsOf('p-new'), {'jump-v46', 'srv-v46'});
    },
  );
}
