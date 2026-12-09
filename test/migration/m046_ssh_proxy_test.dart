import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/model/server/ssh_proxy.dart';
import 'package:server_box/data/store/migrations/all.dart';
import 'package:server_box/data/store/migrations/m046_ssh_proxy.dart';
import 'package:server_box/data/store/migrations/m050_tailscale_account.dart';
import 'package:server_box/data/store/migrations/m051_ssh_tailcat.dart';
import 'package:server_box/data/store/migrations/m052_server_routes.dart';
import 'package:server_box/data/store/schema.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/ssh_proxy.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/data/store/tables.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

    final proxyStore = SshProxyStore();
    const proxy = SshProxy(
      id: 'p1',
      name: 'socks',
      type: SshProxyType.socks5,
      host: '127.0.0.1',
      port: 1080,
    );
    proxyStore.put(proxy);
    final serverStore = ServerStore();
    serverStore.put(
      const Spi(
        id: 's1',
        name: 'host',
        ssh: SshCredential(ip: '10.0.0.1', proxyId: 'p1'),
      ),
    );

    expect(serverStore.fetchOneRaw('s1')!.ssh!.proxyId, 'p1');
    expect(proxyStore.serversUsing('p1'), 1);

    // Deleting the proxy detaches dependent nodes so the server falls back to direct.
    proxyStore.delete(proxy);
    final rawVia = SqliteDb.instance
        .select(
          'SELECT n.via FROM server_route sr '
          'JOIN node n ON n.id = sr.node_id '
          "WHERE sr.server_id = 's1' LIMIT 1;",
        )
        .single['via'];
    expect(rawVia, isNull);
    expect(ServerStore().fetchOneRaw('s1')!.ssh!.proxyId, isNull);
    expect(proxyStore.serversUsing('p1'), 0);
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
      expect(jump?.ssh?.ip, '10.0.0.1');
      expect(jump?.ssh?.proxyId, isNull);

      final app = Stores.server.fetchOneRaw('srv-v46');
      expect(app, isNotNull);
      expect(app!.name, 'app-01');
      expect(app.ssh!.ip, '10.0.1.10');
      expect(app.ssh!.port, 2222);
      expect(app.ssh!.user, 'deploy');
      expect(app.ssh!.resolvedKeyIds, ['k-v46']);
      expect(app.ssh!.resolvedJumpIds, ['jump-v46']);
      expect(app.ssh!.moshEnabled, isTrue);
      expect(app.ssh!.moshPort, '60000:60010');
      expect(app.ssh!.moshServerPath, '/usr/bin/mosh-server');
      expect(app.ssh!.moshPrediction, MoshPrediction.always);
      expect(app.ssh!.proxyId, isNull);
      expect(app.monitorHttp?.addr, 'https://10.0.1.10:3770');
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
      const proxy = SshProxy(
        id: 'p-new',
        name: 'corp-socks',
        type: SshProxyType.socks5,
        host: '127.0.0.1',
        port: 1080,
      );
      Stores.sshProxy.put(proxy);
      Stores.server.put(
        jump!.copyWith(ssh: jump.ssh!.copyWith(proxyId: () => proxy.id)),
      );
      expect(Stores.server.fetchOneRaw('jump-v46')!.ssh!.proxyId, 'p-new');
      expect(Stores.sshProxy.serversUsing('p-new'), 1);
    },
  );
}
