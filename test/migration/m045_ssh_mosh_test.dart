import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/store/migrations/all.dart';
import 'package:server_box/data/store/migrations/m045_ssh_mosh.dart';
import 'package:server_box/data/store/migrations/m046_ssh_proxy.dart';
import 'package:server_box/data/store/migrations/m047_drop_ssh_key_path.dart';
import 'package:server_box/data/store/migrations/m050_tailscale_account.dart';
import 'package:server_box/data/store/migrations/m051_ssh_tailcat.dart';
import 'package:server_box/data/store/migrations/m052_server_routes.dart';
import 'package:server_box/data/store/schema.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/tables.dart';

import '../helpers/route_fixture.dart';
import '../helpers/server_ddl.dart';

Map<String, (String, bool, Object?)> _serverColumns() => {
  for (final row in SqliteDb.instance.select('PRAGMA table_info(server);'))
    row['name'] as String: (
      row['type'] as String,
      (row['notnull'] as int) == 1,
      row['dflt_value'],
    ),
};

Future<void> createV45Server() async {
  await createTables(SqliteDb.instance);
  replaceServerTable(
    File('test/fixtures/schema/server_v45.sql').readAsStringSync(),
  );
}

void main() {
  setUp(() => SqliteDb.openInMemory());

  tearDown(() async {
    await closeTables();
    await SqliteDb.close();
  });

  test('is registered at its own step', () {
    expect(const SshMoshMigration().from, 45);
    expect(
      kSchemaMigrations.whereType<SshMoshMigration>(),
      hasLength(1),
    );
    expect(kSchemaMigrations.last.from, SchemaVersion.current - 1);
  });

  test('adds the same columns a fresh database has', () async {
    await createTables(SqliteDb.instance);
    final fresh = _serverColumns();

    await closeTables();
    await SqliteDb.close();
    SqliteDb.openInMemory();
    await createV45Server();
    await const SshMoshMigration().apply();
    await const SshProxyMigration().apply();
    await const DropSshKeyPathMigration().apply();
    await const TailscaleAccountMigration().apply();
    await const SshTailcatMigration().apply();
    await const ServerRoutesMigration().apply();

    expect(_serverColumns(), fresh);
  });

  test('is safe to run again', () async {
    await createTables(SqliteDb.instance);
    final before = _serverColumns();
    await const SshMoshMigration().apply();
    expect(_serverColumns(), before);
  });

  test('a server written before the columns defaults Mosh off', () async {
    await createV45Server();
    SqliteDb.instance.execute(
      'INSERT INTO server (id, name, ssh_ip, ssh_port, ssh_user) '
      "VALUES ('s1', 'old', '10.0.0.1', 22, 'root');",
    );

    await const SshMoshMigration().apply();
    await const SshProxyMigration().apply();
    await const DropSshKeyPathMigration().apply();
    await const TailscaleAccountMigration().apply();
    await const SshTailcatMigration().apply();
    await const ServerRoutesMigration().apply();

    final usage = ServerStore().fetchOneRaw('s1')!.sshUsage;
    expect(usage?.moshEnabled ?? false, isFalse);
    expect(usage?.moshPort, isNull);
    expect(usage?.moshServerPath, isNull);
    expect(
      usage?.moshPrediction ?? MoshPrediction.adaptive,
      MoshPrediction.adaptive,
    );
  });

  test('Mosh settings survive SQLite and JSON round trips', () async {
    await createTables(SqliteDb.instance);
    final store = ServerStore();
    const expectedUsage = SshUsage(
      moshEnabled: true,
      moshPort: '60000:60100',
      moshServerPath: '/opt/homebrew/bin/mosh-server',
      moshPrediction: MoshPrediction.always,
    );
    final fixture = sshServerFixture(
      name: 'mosh-host',
      id: 's2',
      host: '10.0.0.2',
      sshUsage: expectedUsage,
    );
    store.saveWithOwned(
      fixture.spi,
      credentials: fixture.credentials,
      nodes: fixture.nodes,
    );

    final loaded = store.fetchOneRaw('s2')!.sshUsage!;
    expect(loaded.moshEnabled, isTrue);
    expect(loaded.moshPort, '60000:60100');
    expect(loaded.moshServerPath, '/opt/homebrew/bin/mosh-server');
    expect(loaded.moshPrediction, MoshPrediction.always);
    expect(loaded, equals(expectedUsage));
    expect(SshUsage.fromJson(loaded.toJson()), equals(expectedUsage));
  });
}
