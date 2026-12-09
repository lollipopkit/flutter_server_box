import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/store/migrations/all.dart';
import 'package:server_box/data/store/migrations/m051_ssh_tailcat.dart';
import 'package:server_box/data/store/migrations/m052_server_routes.dart';
import 'package:server_box/data/store/schema.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/data/store/tables.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/server_ddl.dart';

Map<String, (String, bool, Object?)> _serverColumns() => {
  for (final row in SqliteDb.instance.select('PRAGMA table_info(server);'))
    row['name'] as String: (
      row['type'] as String,
      (row['notnull'] as int) == 1,
      row['dflt_value'],
    ),
};

Future<void> _v51() async {
  await createTables(SqliteDb.instance);
  createV52LegacyTables();
  replaceServerTable(v52ServerDdl);
  final db = SqliteDb.instance;
  db.execute('ALTER TABLE server DROP COLUMN ssh_tailcat_address;');
  db.execute('ALTER TABLE server DROP COLUMN ssh_tailcat_derp_map_url;');
}

void main() {
  setUp(() => SqliteDb.openInMemory());

  tearDown(() async {
    await closeTables();
    await SqliteDb.close();
  });

  test('is registered once, from 51, and olderBuildsRead is false', () {
    expect(const SshTailcatMigration().from, 51);
    expect(const SshTailcatMigration().olderBuildsRead, isFalse);
    expect(kSchemaMigrations.whereType<SshTailcatMigration>(), hasLength(1));
    expect(kSchemaMigrations.last.from, SchemaVersion.current - 1);
  });

  test('adds the same columns a fresh database has', () async {
    await createTables(SqliteDb.instance);
    final fresh = _serverColumns();

    await closeTables();
    await SqliteDb.close();
    SqliteDb.openInMemory();
    await _v51();

    await const SshTailcatMigration().apply();
    // Idempotent re-run.
    await const SshTailcatMigration().apply();
    await const ServerRoutesMigration().apply();

    expect(_serverColumns(), fresh);
  });

  test('a server written before v52 defaults Tailcat fields to null', () async {
    await _v51();
    SqliteDb.instance.execute(
      'INSERT INTO server (id, name, ssh_ip, ssh_port, ssh_user) '
      "VALUES ('s1', 'legacy', '10.0.0.1', 22, 'root');",
    );

    await const SshTailcatMigration().apply();
    await const ServerRoutesMigration().apply();

    final ssh = ServerStore().fetchOneRaw('s1')!.ssh!;
    expect(ssh.hasTailcat, isFalse);
    expect(ssh.tailcatAddress, isNull);
    expect(ssh.tailcatDerpMapUrl, isNull);
  });

  test('Tailcat fields survive SQLite and JSON round trips', () async {
    await createTables(SqliteDb.instance);
    final store = ServerStore();
    const addr = 'tcAQIDBAUGBwgJCgsMDQ4PEA';
    const derp = 'https://derp.example.com/derpmap.json';
    const spi = Spi(
      name: 'tailcat-host',
      id: 's-tc',
      ssh: SshCredential(
        ip: '',
        port: 2222,
        user: 'ops',
        tailcatAddress: addr,
        tailcatDerpMapUrl: derp,
      ),
    );
    store.put(spi);

    final loaded = store.fetchOneRaw('s-tc')!;
    expect(loaded.ssh!.hasTailcat, isTrue);
    expect(loaded.ssh!.tailcatAddress, addr);
    expect(loaded.ssh!.tailcatDerpMapUrl, derp);
    expect(loaded.ssh!.port, 2222);
    expect(loaded.ssh, equals(spi.ssh));
    expect(loaded.displayAddr, 'ops@tailcat:2222');
    expect(loaded.displayAddr, isNot(contains(addr)));

    final fromJson = Spi.fromJson(
      json.decode(loaded.toJsonString()) as Map<String, dynamic>,
    );
    expect(fromJson.ssh, equals(spi.ssh));
  });

  test(
    'upgrades a real frozen v51 database written before Tailcat columns existed',
    () async {
      await closeTables();
      await SqliteDb.close();

      TestWidgetsFlutterBinding.ensureInitialized();
      final rng = Random(51);
      FlutterSecureStorage.setMockInitialValues({
        'hivePwd': base64UrlEncode(
          Uint8List.fromList(List<int>.generate(32, (_) => rng.nextInt(256))),
        ),
      });
      SharedPreferences.setMockInitialValues({});
      await PrefStore.shared.init();

      final tmp = await Directory.systemTemp.createTemp('sb-m051-real-');
      addTearDown(() async {
        await getIt.reset();
        await closeTables();
        await SqliteDb.close();
        if (tmp.existsSync()) await tmp.delete(recursive: true);
      });
      Paths.doc = tmp.path;
      final dbDir = Directory('${tmp.path}/store')..createSync();
      await File(
        'test/fixtures/schema/v51_store.db',
      ).copy('${dbDir.path}/${SqliteDb.fileName}');

      await SqliteDb.open(dbDir.path);
      expect(SchemaVersion.stored, 51);

      await Stores.init();
      await SchemaVersion.migrate(kSchemaMigrations);
      expect(SchemaVersion.stored, SchemaVersion.current);

      // Pre-existing v51 Tailscale account and servers survive intact.
      expect(Stores.tailscaleAccount.fetchOneRaw('ts-v51')?.name, 'homelab');
      final srv = Stores.server.fetchOneRaw('srv-v51')!;
      expect(srv.ssh?.hasTailcat, isFalse);
      expect(srv.ssh?.tailcatAddress, isNull);
      expect(srv.ssh?.tailcatDerpMapUrl, isNull);
      final tsSrv = Stores.server.fetchOneRaw('ts-srv-v51')!;
      expect(tsSrv.name, 'ts-node');
      expect(tsSrv.ssh?.ip, '100.64.0.9');
      expect(tsSrv.ssh?.tailscaleAccountId, 'ts-v51');
      expect(tsSrv.monitorHttp?.tailscaleAccountId, 'ts-v51');
      expect(tsSrv.ssh?.hasTailcat, isFalse);
      expect(tsSrv.ssh?.tailcatAddress, isNull);
      expect(tsSrv.ssh?.tailcatDerpMapUrl, isNull);

      // Migrated database persists new Tailcat servers cleanly.
      const addr = 'tcAQIDBAUGBwgJCgsMDQ4PEA';
      Stores.server.put(
        const Spi(
          id: 'srv-tc-new',
          name: 'tailcat-new',
          ssh: SshCredential(
            ip: '',
            port: 2222,
            user: 'ops',
            tailcatAddress: addr,
            tailcatDerpMapUrl: 'https://derp.example.com/derpmap.json',
          ),
        ),
      );
      final saved = Stores.server.fetchOneRaw('srv-tc-new')!;
      expect(saved.ssh?.hasTailcat, isTrue);
      expect(saved.ssh?.tailcatAddress, addr);
      expect(
        saved.ssh?.tailcatDerpMapUrl,
        'https://derp.example.com/derpmap.json',
      );
    },
  );
}
