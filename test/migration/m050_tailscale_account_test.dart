import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/store/entity_store.dart';
import 'package:server_box/data/store/migrations/all.dart';
import 'package:server_box/data/store/migrations/m050_tailscale_account.dart';
import 'package:server_box/data/store/migrations/m051_ssh_tailcat.dart';
import 'package:server_box/data/store/migrations/m052_server_routes.dart';
import 'package:server_box/data/store/node.dart';
import 'package:server_box/data/store/schema.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/data/store/tables.dart';
import 'package:server_box/data/store/tailscale_account.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/route_fixture.dart';
import '../helpers/server_ddl.dart';

String _tailscaleSchemaShape() => '${(
  [
    for (final r
        in SqliteDb.instance.select('PRAGMA table_info(tailscale_account);'))
      (r['name'], r['type'], r['notnull'], r['pk']),
  ],
  [
    for (final r in SqliteDb.instance.select('PRAGMA table_info(server);'))
      if (r['name'] == 'ssh_tailscale_account_id' ||
          r['name'] == 'monitor_tailscale_account_id')
        (r['name'], r['type'], r['notnull']),
  ],
  [
    for (final r in SqliteDb.instance.select('PRAGMA foreign_key_list(server);'))
      if (r['from'] == 'ssh_tailscale_account_id' ||
          r['from'] == 'monitor_tailscale_account_id')
        (r['table'], r['from'], r['to'], r['on_delete']),
  ],
)}';

Future<void> _v50() async {
  await createTables(SqliteDb.instance);
  createV52LegacyTables();
  replaceServerTable(v52ServerDdl);
  final db = SqliteDb.instance;
  db.execute('PRAGMA foreign_keys = OFF;');
  db.execute('DROP INDEX IF EXISTS idx_server_ssh_tailscale;');
  db.execute('DROP INDEX IF EXISTS idx_server_monitor_tailscale;');
  db.execute('ALTER TABLE server DROP COLUMN ssh_tailcat_address;');
  db.execute('ALTER TABLE server DROP COLUMN ssh_tailcat_derp_map_url;');
  db.execute('ALTER TABLE server DROP COLUMN ssh_tailscale_account_id;');
  db.execute('ALTER TABLE server DROP COLUMN monitor_tailscale_account_id;');
  db.execute('DROP TABLE tailscale_account;');
  db.execute('PRAGMA foreign_keys = ON;');
}

void main() {
  setUp(() => SqliteDb.openInMemory());

  tearDown(() async {
    await closeTables();
    await SqliteDb.close();
  });

  test('is registered once, from 50', () {
    expect(const TailscaleAccountMigration().from, 50);
    expect(const TailscaleAccountMigration().olderBuildsRead, isFalse);
    expect(
      kSchemaMigrations.whereType<TailscaleAccountMigration>(),
      hasLength(1),
    );
  });

  test('creates the same table and server column shape as a fresh database', () async {
    await createTables(SqliteDb.instance);
    createV52LegacyTables();
    replaceServerTable(v52ServerDdl);
    // Drop v53-only `held` column on `tailscale_account` to compare against v50->v51 output.
    SqliteDb.instance.execute('DROP INDEX IF EXISTS idx_tailscale_account_name;');
    SqliteDb.instance.execute('ALTER TABLE tailscale_account DROP COLUMN held;');
    final fresh = _tailscaleSchemaShape();
    await closeTables();
    await SqliteDb.close();
    SqliteDb.openInMemory();
    await _v50();

    await const TailscaleAccountMigration().apply();
    // Idempotent re-run.
    await const TailscaleAccountMigration().apply();

    expect(_tailscaleSchemaShape(), fresh);
    final indexes = SqliteDb.instance
        .select("SELECT name FROM sqlite_master WHERE type = 'index';")
        .map((r) => r['name'])
        .toSet();
    expect(indexes, contains('idx_server_ssh_tailscale'));
    expect(indexes, contains('idx_server_monitor_tailscale'));
  });

  test('preserves existing servers and supports SSH and Monitor Tailscale links', () async {
    await _v50();
    final db = SqliteDb.instance;
    db.execute(
      'INSERT INTO server (id, name, ssh_ip, ssh_port, ssh_user) '
      "VALUES ('legacy', 'Legacy Host', '10.0.0.10', 22, 'root');",
    );

    await const TailscaleAccountMigration().apply();
    await const SshTailcatMigration().apply();
    await const ServerRoutesMigration().apply();

    final accountStore = TailscaleAccountStore();
    const acc = TailscaleAccount(
      id: 'ts1',
      name: 'Personal',
      controlUrl: 'https://headscale.example.com',
      hostname: 'laptop',
      authMode: TailscaleAuthMode.authKey,
      authKey: 'tskey-auth-secret',
      ephemeral: true,
    );
    accountStore.put(acc);

    final nodeStore = NodeStore();
    const tsNode = TailscaleNode(
      id: 'ts-node-1',
      name: 'Personal',
      accountId: 'ts1',
    );
    nodeStore.put(tsNode);

    final serverStore = ServerStore();
    final fixture = dualServerFixture(
      id: 's1',
      name: 'Tailnet Host',
      host: '100.64.0.10',
      sshVia: tsNode.id,
      monitorUrl: 'https://100.64.0.10:3770',
      monitorVia: tsNode.id,
    );
    serverStore.saveWithOwned(
      fixture.spi,
      credentials: fixture.credentials,
      nodes: fixture.nodes,
    );

    final nodes = {for (final n in NodeStore().fetch()) n.id: n};
    final loaded = serverStore.fetchOneRaw('s1')!;
    final sshVia = nodes[SpiRouteQuery.primarySshNodeOf(loaded, nodesById: nodes)!.via];
    expect(sshVia, isA<TailscaleNode>());
    expect((sshVia! as TailscaleNode).accountId, 'ts1');
    final monVia =
        nodes[SpiRouteQuery.enabledMonitorNodesOf(loaded, nodesById: nodes).single.via];
    expect(monVia, isA<TailscaleNode>());
    expect((monVia! as TailscaleNode).accountId, 'ts1');
    expect(
      SpiRouteQuery.primarySshNodeOf(
        serverStore.fetchOneRaw('legacy')!,
        nodesById: nodes,
      )?.host,
      '10.0.0.10',
    );
    expect(accountStore.serversUsing('ts1'), 1);

    // Deleting an account still referenced by active server routes is refused
    // (#2107 Storage) until the referencing server is removed.
    expect(
      () => accountStore.deleteById('ts1'),
      throwsA(isA<SharedObjectInUseException>()),
    );
    serverStore.deleteById('s1');
    accountStore.deleteById('ts1');
    expect(accountStore.fetchOne('ts1'), isNull);
  });

  test(
    'upgrades a real frozen v50 database written before Tailscale accounts existed',
    () async {
      await closeTables();
      await SqliteDb.close();

      TestWidgetsFlutterBinding.ensureInitialized();
      final rng = Random(50);
      FlutterSecureStorage.setMockInitialValues({
        'hivePwd': base64UrlEncode(
          Uint8List.fromList(List<int>.generate(32, (_) => rng.nextInt(256))),
        ),
      });
      SharedPreferences.setMockInitialValues({});
      await PrefStore.shared.init();

      final tmp = await Directory.systemTemp.createTemp('sb-m050-real-');
      addTearDown(() async {
        await getIt.reset();
        await closeTables();
        await SqliteDb.close();
        if (tmp.existsSync()) await tmp.delete(recursive: true);
      });
      Paths.doc = tmp.path;
      final dbDir = Directory('${tmp.path}/store')..createSync();
      await File(
        'test/fixtures/schema/v50_store.db',
      ).copy('${dbDir.path}/${SqliteDb.fileName}');

      await SqliteDb.open(dbDir.path);
      expect(SchemaVersion.stored, 50);

      await Stores.init();
      await SchemaVersion.migrate(kSchemaMigrations);
      expect(SchemaVersion.stored, SchemaVersion.current);

      // Every pre-existing v50 record survives the upgrade intact.
      expect(Stores.key.fetchOneRaw('k-v50')?.name, 'prod-ed25519');
      expect(Stores.node.fetchOneRaw('proxy-v50')?.name, 'corp-socks');
      final jump = Stores.server.fetchOneRaw('jump-v50');
      expect(jump?.name, 'bastion');
      final jumpNode = SpiRouteQuery.primarySshNodeOf(jump!);
      expect(jumpNode?.via, isNull);

      final app = Stores.server.fetchOneRaw('srv-v50');
      expect(app, isNotNull);
      expect(app!.name, 'app-01');
      final appNode = SpiRouteQuery.primarySshNodeOf(app)!;
      expect(appNode.host, '10.0.1.10');
      // In v52, `jumpIds` took precedence over `proxyId` when both were set;
      // m052 lifts the route actually dialled (`via: jump-v50`), while
      // `proxy-v50` survives as a shared ProxyNode above.
      expect(appNode.via, jumpNode!.id);
      final appMonitors = SpiRouteQuery.enabledMonitorNodesOf(app);
      expect(
        appMonitors.map((m) => m.url.toString()).toList(),
        ['https://10.0.1.10:3770', 'https://10.0.1.11:3770'],
      );
      expect(appMonitors.every((m) => m.via == null), isTrue);
      expect(app.tags, unorderedEquals(['prod', 'web']));
      expect(app.envs, {'ENV': 'prod'});
      expect(Stores.snippet.fetchOneRaw('snip-v50')?.script, 'uptime');
      expect(Stores.setting.timeout.fetch(), 15);

      // Migrated database enforces ephemeral CHECK constraint and links accounts.
      expect(
        () => SqliteDb.instance.execute(
          "INSERT INTO tailscale_account (id, name, ephemeral) VALUES ('bad', 'bad', 2);",
        ),
        throwsA(isA<Exception>()),
      );
      const account = TailscaleAccount(
        id: 'ts-new',
        name: 'corp-tailnet',
        hostname: 'workstation',
        ephemeral: true,
      );
      Stores.tailscaleAccount.put(account);
      const tsNode = TailscaleNode(
        id: 'ts-node-new',
        name: 'corp-tailnet',
        accountId: 'ts-new',
      );
      Stores.node.put(tsNode);
      Stores.node.put(appNode.copyWith(via: () => tsNode.id));
      for (final mon in appMonitors) {
        Stores.node.put(mon.copyWith(via: () => tsNode.id));
      }
      final linked = Stores.server.fetchOneRaw('srv-v50')!;
      expect(SpiRouteQuery.primarySshNodeOf(linked)!.via, tsNode.id);
      expect(
        SpiRouteQuery.enabledMonitorNodesOf(linked).every((m) => m.via == tsNode.id),
        isTrue,
      );
      expect(Stores.tailscaleAccount.serversUsing('ts-new'), 1);
    },
  );
}
