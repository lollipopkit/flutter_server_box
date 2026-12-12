import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/store/credential.dart';
import 'package:server_box/data/store/migrations/all.dart';
import 'package:server_box/data/store/migrations/m039_ssh_identity_agent.dart';
import 'package:server_box/data/store/migrations/m040_ssh_forward_agent.dart';
import 'package:server_box/data/store/migrations/m041_ssh_control_path.dart';
import 'package:server_box/data/store/migrations/m042_monitor_fallback_addr.dart';
import 'package:server_box/data/store/migrations/m043_bmc_target.dart';
import 'package:server_box/data/store/migrations/m045_ssh_mosh.dart';
import 'package:server_box/data/store/migrations/m046_ssh_proxy.dart';
import 'package:server_box/data/store/migrations/m047_drop_ssh_key_path.dart';
import 'package:server_box/data/store/migrations/m050_tailscale_account.dart';
import 'package:server_box/data/store/migrations/m051_ssh_tailcat.dart';
import 'package:server_box/data/store/migrations/m052_server_routes.dart';
import 'package:server_box/data/store/node.dart';
import 'package:server_box/data/store/schema.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/tables.dart';

import '../helpers/route_fixture.dart';
import '../helpers/server_ddl.dart';

/// Each `server` column by name.
Map<String, (String, bool, Object?)> _serverColumns() => {
  for (final row in SqliteDb.instance.select('PRAGMA table_info(server);'))
    row['name'] as String: (
      row['type'] as String,
      (row['notnull'] as int) == 1,
      row['dflt_value'],
    ),
};

/// `server` as v39 created it: the DDL that release's Drift wrote, kept in
/// `test/fixtures/schema/` and never regenerated.
Future<void> createV39Server() async {
  await createTables(SqliteDb.instance);
  replaceServerTable(
    File('test/fixtures/schema/server_v39.sql').readAsStringSync(),
  );
}

void main() {
  setUp(() => SqliteDb.openInMemory());

  tearDown(() async {
    await closeTables();
    await SqliteDb.close();
  });

  test('is registered at its own step', () {
    expect(const SshIdentityAgentMigration().from, 39);
    expect(
      kSchemaMigrations.whereType<SshIdentityAgentMigration>(),
      hasLength(1),
    );
    expect(kSchemaMigrations.last.from, SchemaVersion.current - 1);
  });

  test('adds the same column a fresh database has', () async {
    await createTables(SqliteDb.instance);
    final fresh = _serverColumns();

    await closeTables();
    await SqliteDb.close();
    SqliteDb.openInMemory();
    await createV39Server();
    await const SshIdentityAgentMigration().apply();
    // The steps since that touch `server`.
    await const SshForwardAgentMigration().apply();
    await const SshControlPathMigration().apply();
    await const MonitorFallbackAddrMigration().apply();
    await const BmcTargetMigration().apply();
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
    await const SshIdentityAgentMigration().apply();
    expect(_serverColumns(), before);
  });

  test('a server written before the column offers no agent', () async {
    await createV39Server();
    SqliteDb.instance.execute(
      'INSERT INTO server (id, name, ssh_ip, ssh_port, ssh_user) '
      "VALUES ('s1', 'old', '10.0.0.1', 22, 'root');",
    );

    await const SshIdentityAgentMigration().apply();
    await const ServerRoutesMigration().apply();

    final spi = ServerStore().fetchOneRaw('s1')!;
    final nodes = {for (final n in NodeStore().fetch()) n.id: n};
    final creds = {for (final c in CredentialStore().fetch()) c.id: c};
    final cred = SpiRouteQuery.primarySshCredentialOf(
      spi,
      nodesById: nodes,
      credentialsById: creds,
    );
    expect(cred, isNotNull);
    expect(cred!.identityAgent, isNull);
  });

  test('the agent survives the round trip', () async {
    await createTables(SqliteDb.instance);
    final store = ServerStore();
    final fixture = sshServerFixture(
      name: 'box',
      id: 's2',
      host: '10.0.0.2',
      identityAgent: '~/.1password/agent.sock',
    );
    store.saveWithOwned(
      fixture.spi,
      credentials: fixture.credentials,
      nodes: fixture.nodes,
    );

    final spi = store.fetchOneRaw('s2')!;
    final nodes = {for (final n in NodeStore().fetch()) n.id: n};
    final creds = {for (final c in CredentialStore().fetch()) c.id: c};
    final cred = SpiRouteQuery.primarySshCredentialOf(
      spi,
      nodesById: nodes,
      credentialsById: creds,
    )!;
    expect(cred.identityAgent, '~/.1password/agent.sock');
    expect(
      route.SshCredential.fromJson(cred.toJson()).identityAgent,
      '~/.1password/agent.sock',
    );
  });
}
