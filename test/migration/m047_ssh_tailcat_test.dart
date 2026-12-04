import 'dart:convert';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/store/migrations/all.dart';
import 'package:server_box/data/store/migrations/m047_ssh_tailcat.dart';
import 'package:server_box/data/store/schema.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/tables.dart';

Map<String, (String, bool, Object?)> _serverColumns() => {
  for (final row in SqliteDb.instance.select('PRAGMA table_info(server);'))
    row['name'] as String: (
      row['type'] as String,
      (row['notnull'] as int) == 1,
      row['dflt_value'],
    ),
};

Future<void> _v47() async {
  await createTables(SqliteDb.instance);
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

  test('is registered once, from 47, as olderBuildsRead', () {
    expect(const SshTailcatMigration().from, 47);
    expect(const SshTailcatMigration().olderBuildsRead, isTrue);
    expect(kSchemaMigrations.whereType<SshTailcatMigration>(), hasLength(1));
    expect(kSchemaMigrations.last.from, SchemaVersion.current - 1);
  });

  test('adds the same columns a fresh database has', () async {
    await createTables(SqliteDb.instance);
    final fresh = _serverColumns();

    await closeTables();
    await SqliteDb.close();
    SqliteDb.openInMemory();
    await _v47();

    await const SshTailcatMigration().apply();
    // Idempotent re-run.
    await const SshTailcatMigration().apply();

    expect(_serverColumns(), fresh);
  });

  test('a server written before v48 defaults Tailcat fields to null', () async {
    await _v47();
    SqliteDb.instance.execute(
      'INSERT INTO server (id, name, ssh_ip, ssh_port, ssh_user) '
      "VALUES ('s1', 'legacy', '10.0.0.1', 22, 'root');",
    );

    await const SshTailcatMigration().apply();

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
        ip: SshCredential.tailcatPlaceholderHost,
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
}
