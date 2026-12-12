import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/store/migrations/all.dart';
import 'package:server_box/data/store/migrations/m025_transport_switches.dart';
import 'package:server_box/data/store/migrations/m052_server_routes.dart';
import 'package:server_box/data/store/node.dart';
import 'package:server_box/data/store/schema.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/tables.dart';

import '../helpers/route_fixture.dart';
import '../helpers/server_ddl.dart';

/// By name, not in order: `ADD COLUMN` appends, and a fresh table declares
/// these two in the middle. Nothing reads this table by position — the store
/// names every column it writes — so the order is not what has to match.
Map<String, (String, bool, Object?)> _serverColumns() => {
  for (final row in SqliteDb.instance.select('PRAGMA table_info(server);'))
    row['name'] as String: (
      row['type'] as String,
      (row['notnull'] as int) == 1,
      row['dflt_value'],
    ),
};

void main() {
  setUp(() => SqliteDb.openInMemory());

  tearDown(() async {
    await closeTables();
    await SqliteDb.close();
  });

  test('is registered at its own step', () {
    // The chain's last step is asserted where that step lives; what matters
    // here is that this one is in the list at the version it claims, since a
    // step missing from `kSchemaMigrations` is a launch that throws on a real
    // install and nothing in this file's other tests would notice.
    expect(const TransportSwitchesMigration().from, 25);
    expect(
      kSchemaMigrations.whereType<TransportSwitchesMigration>(),
      hasLength(1),
    );
    expect(SchemaVersion.current, greaterThan(25));
  });

  test('adds the same columns a fresh database has', () async {
    await createTables(SqliteDb.instance);
    final fresh = _serverColumns();

    await closeTables();
    await SqliteDb.close();
    SqliteDb.openInMemory();
    await createTables(SqliteDb.instance);
    createV52LegacyTables();
    replaceServerTable(v52ServerDdl);
    // What a v25 database looks like: the table without the two switches.
    SqliteDb.instance.execute('ALTER TABLE server DROP COLUMN ssh_enabled;');
    SqliteDb.instance.execute(
      'ALTER TABLE server DROP COLUMN monitor_enabled;',
    );
    await const TransportSwitchesMigration().apply();
    await const ServerRoutesMigration().apply();

    expect(_serverColumns(), fresh);
  });

  test('is safe to run again', () async {
    await createTables(SqliteDb.instance);
    createV52LegacyTables();
    replaceServerTable(v52ServerDdl);
    final before = _serverColumns();
    await const TransportSwitchesMigration().apply();
    expect(_serverColumns(), before);
  });

  /// The migration's whole purpose: a server that predates the switches is one
  /// that dialled everything it had configured, and it has to go on doing that.
  test('a server written before the switches keeps both ways in', () async {
    await createTables(SqliteDb.instance);
    createV52LegacyTables();
    replaceServerTable(v52ServerDdl);
    SqliteDb.instance.execute('ALTER TABLE server DROP COLUMN ssh_enabled;');
    SqliteDb.instance.execute(
      'ALTER TABLE server DROP COLUMN monitor_enabled;',
    );
    SqliteDb.instance.execute(
      'INSERT INTO server (id, name, ssh_ip, ssh_port, ssh_user, monitor_addr) '
      "VALUES ('s1', 'old', '10.0.0.1', 22, 'root', 'https://agent:3770');",
    );

    await const TransportSwitchesMigration().apply();
    await const ServerRoutesMigration().apply();

    final spi = ServerStore().fetchOneRaw('s1');
    expect(spi, isNotNull);
    final nodes = {for (final n in NodeStore().fetch()) n.id: n};
    expect(spi!.routes, hasLength(2));
    expect(spi.routes.every((r) => r.enabled), isTrue);
    expect(SpiRouteQuery.primarySshNodeOf(spi, nodesById: nodes), isNotNull);
    expect(
      SpiRouteQuery.enabledMonitorNodesOf(spi, nodesById: nodes),
      hasLength(1),
    );
  });

  test('a switched-off method survives the round trip', () async {
    await createTables(SqliteDb.instance);
    final store = ServerStore();
    final fixture = dualServerFixture(
      name: 'both',
      id: 's2',
      host: '10.0.0.2',
      port: 22,
      user: 'root',
      monitorUrl: 'https://agent:3770',
      monitorEnabled: false,
    );
    store.saveWithOwned(
      fixture.spi,
      credentials: fixture.credentials,
      nodes: fixture.nodes,
    );

    final read = store.fetchOneRaw('s2')!;
    final nodes = {for (final n in NodeStore().fetch()) n.id: n};
    // The configuration is still there — that is what "off" means — and
    // nothing reaching the machine is allowed to see it.
    final monRoute = read.routes.singleWhere((r) => nodes[r.nodeId] is MonitorNode);
    expect(
      (nodes[monRoute.nodeId]! as MonitorNode).url.toString(),
      'https://agent:3770',
    );
    expect(monRoute.enabled, isFalse);
    expect(SpiRouteQuery.enabledMonitorNodesOf(read, nodesById: nodes), isEmpty);
    expect(SpiRouteQuery.primarySshNodeOf(read, nodesById: nodes), isNotNull);
  });
}
