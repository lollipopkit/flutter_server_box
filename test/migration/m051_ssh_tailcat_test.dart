import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/data/model/route/legacy_spi.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/store/credential.dart';
import 'package:server_box/data/store/migrations/all.dart';
import 'package:server_box/data/store/migrations/m051_ssh_tailcat.dart';
import 'package:server_box/data/store/migrations/m052_server_routes.dart';
import 'package:server_box/data/store/node.dart';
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

    final spi = ServerStore().fetchOneRaw('s1')!;
    final nodes = {for (final n in NodeStore().fetch()) n.id: n};
    final sshNode = SpiRouteQuery.primarySshNodeOf(spi, nodesById: nodes)!;
    expect(sshNode.host, '10.0.0.1');
    expect(sshNode.via, isNull);
    expect(nodes.values.whereType<TailcatNode>(), isEmpty);
  });

  test('Tailcat fields survive SQLite and JSON round trips', () async {
    await createTables(SqliteDb.instance);
    final store = ServerStore();
    const addr = 'tcAQIDBAUGBwgJCgsMDQ4PEA';
    const derp = 'https://derp.example.com/derpmap.json';
    store.saveLegacy(
      const LegacySpiData(
        base: Spi(name: 'tailcat-host', id: 's-tc'),
        ssh: SshCredential(
          ip: '',
          port: 2222,
          user: 'ops',
          tailcatAddress: addr,
          tailcatDerpMapUrl: derp,
        ),
      ),
    );

    final loaded = store.fetchOneRaw('s-tc')!;
    final nodes = {for (final n in NodeStore().fetch()) n.id: n};
    final creds = {for (final c in CredentialStore().fetch()) c.id: c};
    final sshNode = SpiRouteQuery.primarySshNodeOf(loaded, nodesById: nodes)!;
    final tcNode = nodes[sshNode.via];
    expect(tcNode, isA<TailcatNode>());
    final tailcat = tcNode! as TailcatNode;
    expect(tailcat.address, addr);
    expect(tailcat.derpMapUrl, derp);
    expect(sshNode.port, 2222);
    final display = SpiRouteQuery.displayAddrOf(
      loaded,
      nodesById: nodes,
      credentialsById: creds,
    );
    expect(display, 'ops@tailcat:2222');
    expect(display, isNot(contains(addr)));

    final fromJson = Node.fromJson(
      json.decode(json.encode(tcNode.toJson())) as Map<String, dynamic>,
    );
    expect(fromJson, equals(tcNode));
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
      final srvNode = SpiRouteQuery.primarySshNodeOf(srv)!;
      expect(
        srvNode.via == null ? null : Stores.node.fetchOne(srvNode.via!),
        isNot(isA<TailcatNode>()),
      );
      expect(Stores.node.fetch().whereType<TailcatNode>(), isEmpty);

      final tsSrv = Stores.server.fetchOneRaw('ts-srv-v51')!;
      expect(tsSrv.name, 'ts-node');
      final tsSshNode = SpiRouteQuery.primarySshNodeOf(tsSrv)!;
      expect(tsSshNode.host, '100.64.0.9');
      final tsSshVia = Stores.node.fetchOne(tsSshNode.via!);
      expect(tsSshVia, isA<TailscaleNode>());
      expect((tsSshVia! as TailscaleNode).accountId, 'ts-v51');
      final tsMonNode = SpiRouteQuery.enabledMonitorNodesOf(tsSrv).single;
      final tsMonVia = Stores.node.fetchOne(tsMonNode.via!);
      expect(tsMonVia, isA<TailscaleNode>());
      expect((tsMonVia! as TailscaleNode).accountId, 'ts-v51');

      // Migrated database persists new Tailcat servers cleanly.
      const addr = 'tcAQIDBAUGBwgJCgsMDQ4PEA';
      Stores.server.saveLegacy(
        const LegacySpiData(
          base: Spi(id: 'srv-tc-new', name: 'tailcat-new'),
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
      final savedSsh = SpiRouteQuery.primarySshNodeOf(saved)!;
      final savedTc = Stores.node.fetchOne(savedSsh.via!);
      expect(savedTc, isA<TailcatNode>());
      final savedTailcat = savedTc! as TailcatNode;
      expect(savedTailcat.address, addr);
      expect(savedTailcat.derpMapUrl, 'https://derp.example.com/derpmap.json');
    },
  );
}
