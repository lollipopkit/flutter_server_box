import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/server/monitor/monitor_http_credential.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/store/entity_store.dart';
import 'package:server_box/data/store/migrations/all.dart';
import 'package:server_box/data/store/migrations/m050_tailscale_account.dart';
import 'package:server_box/data/store/migrations/m051_ssh_tailcat.dart';
import 'package:server_box/data/store/migrations/m052_server_routes.dart';
import 'package:server_box/data/store/schema.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/data/store/tables.dart';
import 'package:server_box/data/store/tailscale_account.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

    final serverStore = ServerStore();
    serverStore.put(
      const Spi(
        id: 's1',
        name: 'Tailnet Host',
        ssh: SshCredential(ip: '100.64.0.10', tailscaleAccountId: 'ts1'),
        monitorHttp: MonitorHttpCredential(
          addr: 'https://100.64.0.10:3770',
          tailscaleAccountId: 'ts1',
        ),
      ),
    );

    final loaded = serverStore.fetchOneRaw('s1')!;
    expect(loaded.ssh?.tailscaleAccountId, 'ts1');
    expect(loaded.monitorHttp?.tailscaleAccountId, 'ts1');
    expect(serverStore.fetchOneRaw('legacy')?.ssh?.ip, '10.0.0.10');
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
      expect(Stores.sshProxy.fetchOneRaw('proxy-v50')?.name, 'corp-socks');
      final jump = Stores.server.fetchOneRaw('jump-v50');
      expect(jump?.name, 'bastion');
      expect(jump?.ssh?.tailscaleAccountId, isNull);

      final app = Stores.server.fetchOneRaw('srv-v50');
      expect(app, isNotNull);
      expect(app!.name, 'app-01');
      expect(app.ssh!.ip, '10.0.1.10');
      // In v52, `jumpIds` took precedence over `proxyId` when both were set;
      // m052 lifts the route actually dialled (`via: jump-v50`), while
      // `proxy-v50` survives as a shared ProxyNode above.
      expect(app.ssh!.proxyId, isNull);
      expect(app.ssh!.resolvedJumpIds, ['jump-v50']);
      expect(app.ssh!.tailscaleAccountId, isNull);
      expect(app.monitorHttp?.addr, 'https://10.0.1.10:3770');
      expect(app.monitorHttp?.fallbackAddr, 'https://10.0.1.11:3770');
      expect(app.monitorHttp?.tailscaleAccountId, isNull);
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
      Stores.server.put(
        app.copyWith(
          ssh: app.ssh!.copyWith(
            jumpIds: () => null,
            tailscaleAccountId: () => account.id,
          ),
          monitorHttp: app.monitorHttp!.withTailscaleAccountId(account.id),
        ),
      );
      final linked = Stores.server.fetchOneRaw('srv-v50')!;
      expect(linked.ssh!.tailscaleAccountId, 'ts-new');
      expect(linked.monitorHttp!.tailscaleAccountId, 'ts-new');
      expect(Stores.tailscaleAccount.serversUsing('ts-new'), 1);
    },
  );
}
