import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/store/migrations/all.dart';
import 'package:server_box/data/store/migrations/m053_node_alias.dart';
import 'package:server_box/data/store/migrations/m054_cloudflare_node.dart';
import 'package:server_box/data/store/node.dart';
import 'package:server_box/data/store/schema.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/tables.dart';

Map<String, (String, bool, Object?)> _nodeColumns() => {
  for (final row in SqliteDb.instance.select('PRAGMA table_info(node);'))
    row['name'] as String: (
      row['type'] as String,
      (row['notnull'] as int) == 1,
      row['dflt_value'],
    ),
};

/// `node` as v53 created it: the DDL that release's Drift wrote, kept in
/// `test/fixtures/schema/node_v53.sql` and never regenerated.
Future<void> _createV53NodeTable() async {
  await createTables(SqliteDb.instance);
  final db = SqliteDb.instance;
  db.execute('PRAGMA foreign_keys = OFF;');
  db.execute('DROP TABLE IF EXISTS node;');
  db.execute(File('test/fixtures/schema/node_v53.sql').readAsStringSync());
  db.execute('PRAGMA foreign_keys = ON;');
}

void main() {
  setUp(() => SqliteDb.openInMemory());

  tearDown(() async {
    await closeTables();
    await SqliteDb.close();
  });

  test('is registered once at step 53 with olderBuildsRead enabled', () {
    expect(const NodeAliasMigration().from, 53);
    expect(const NodeAliasMigration().olderBuildsRead, isTrue);
    expect(kSchemaMigrations.whereType<NodeAliasMigration>(), hasLength(1));
    expect(kSchemaMigrations.last.from, SchemaVersion.current - 1);
  });

  test('adds the exact same alias column a fresh database has', () async {
    await createTables(SqliteDb.instance);
    final fresh = _nodeColumns();
    expect(fresh['alias'], ('TEXT', false, null));

    await closeTables();
    await SqliteDb.close();
    SqliteDb.openInMemory();
    await _createV53NodeTable();
    final v53 = _nodeColumns();
    expect(v53.containsKey('alias'), isFalse);

    await const NodeAliasMigration().apply();
    // Only the alias column, in its place: m054 rebuilds the table, so what
    // m053 added beyond it would not show after.
    final v54 = {...v53, 'alias': fresh['alias']!};
    expect(_nodeColumns(), v54);
    expect(_nodeColumns().keys.toList(), v54.keys.toList());
    await const CloudflareNodeMigration().apply();
    expect(_nodeColumns(), fresh);
    expect(_nodeColumns().keys.toList(), fresh.keys.toList());
  });

  test('is safe to run again on an already-migrated database', () async {
    await createTables(SqliteDb.instance);
    final before = _nodeColumns();
    await const NodeAliasMigration().apply();
    expect(_nodeColumns(), before);
  });

  test('existing v53 SSH node migrates with null alias and falls back', () async {
    await _createV53NodeTable();
    final db = SqliteDb.instance;
    db.execute("INSERT INTO server (id, name) VALUES ('s1', 'bastion');");
    db.execute(
      'INSERT INTO credential (id, kind, owner_server_id, user) '
      "VALUES ('c1', 'ssh', 's1', 'ops');",
    );
    db.execute(
      'INSERT INTO node (id, kind, owner_server_id, credential_id, credential_kind, host, port) '
      "VALUES ('n1', 'ssh', 's1', 'c1', 'ssh', '10.0.0.1', 22);",
    );

    await const NodeAliasMigration().apply();
    await const CloudflareNodeMigration().apply();

    final node = NodeStore().fetchOneRaw('n1')! as SshNode;
    expect(node.alias, isNull);
    expect(node.tokenOriginalHost('bastion'), 'bastion');
  });

  test('SshNode.alias survives SQLite store and JSON round trips', () async {
    await createTables(SqliteDb.instance);
    final serverStore = ServerStore();
    final nodeStore = NodeStore();
    const cred = route.SshCredential(
      id: 'c-bastion',
      ownerServerId: 's-copy',
      user: 'ops',
    );
    const node = SshNode(
      id: 'n-bastion',
      ownerServerId: 's-copy',
      host: '10.0.0.2',
      port: 2200,
      credentialId: 'c-bastion',
      alias: 'bastion',
    );
    serverStore.saveWithOwned(
      const Spi(
        id: 's-copy',
        name: 'bastion (ops@2200)',
        routes: [ServerRoute(nodeId: 'n-bastion')],
      ),
      credentials: const [cred],
      nodes: const [node],
    );

    final fromFetch = nodeStore.fetchOneRaw('n-bastion')! as SshNode;
    final fromReadByIds = nodeStore.readByIds(['n-bastion'])['n-bastion']!
        as SshNode;
    expect(fromFetch.alias, 'bastion');
    expect(fromReadByIds.alias, 'bastion');
    expect(fromFetch.tokenOriginalHost('bastion (ops@2200)'), 'bastion');
    expect(SshNode.fromJson(fromFetch.toJson()), fromFetch);

    // Clearing alias back to null persists cleanly.
    final cleared = fromFetch.copyWith(alias: () => null);
    serverStore.saveWithOwned(
      const Spi(
        id: 's-copy',
        name: 'bastion (ops@2200)',
        routes: [ServerRoute(nodeId: 'n-bastion')],
      ),
      credentials: const [cred],
      nodes: [cleared],
    );
    final afterClear = NodeStore().fetchOneRaw('n-bastion')! as SshNode;
    final afterClearByIds = nodeStore.readByIds(['n-bastion'])['n-bastion']!
        as SshNode;
    expect(afterClear.alias, isNull);
    expect(afterClearByIds.alias, isNull);
    expect(afterClear.tokenOriginalHost('bastion (ops@2200)'), 'bastion (ops@2200)');
  });

  test('whitespace-only aliases normalize to null across JSON and SQLite', () async {
    await createTables(SqliteDb.instance);
    final serverStore = ServerStore();
    final nodeStore = NodeStore();
    const cred = route.SshCredential(
      id: 'c-ws',
      ownerServerId: 's-ws',
      user: 'ops',
    );
    const blankAliasNode = SshNode(
      id: 'n-ws',
      ownerServerId: 's-ws',
      host: '10.0.0.3',
      port: 22,
      credentialId: 'c-ws',
      alias: '   ',
    );
    expect(blankAliasNode.normalizedAlias, isNull);
    expect(blankAliasNode.tokenOriginalHost('fallback-name'), 'fallback-name');
    expect(blankAliasNode.toJson().containsKey('alias'), isFalse);

    final fromBlankJson = SshNode.fromJson({
      ...blankAliasNode.toJson(),
      'alias': '  \t  ',
    });
    expect(fromBlankJson.alias, isNull);

    final fromPaddedJson = SshNode.fromJson({
      ...blankAliasNode.toJson(),
      'alias': '  bastion  ',
    });
    expect(fromPaddedJson.alias, 'bastion');

    serverStore.saveWithOwned(
      const Spi(
        id: 's-ws',
        name: 'fallback-name',
        routes: [ServerRoute(nodeId: 'n-ws')],
      ),
      credentials: const [cred],
      nodes: const [blankAliasNode],
    );
    final stored = nodeStore.fetchOneRaw('n-ws')! as SshNode;
    expect(stored.alias, isNull);

    // Raw whitespace in SQLite (e.g. legacy sync payload) also normalizes on read.
    SqliteDb.instance.execute(
      "UPDATE node SET alias = '  ' WHERE id = 'n-ws';",
    );
    expect((nodeStore.readByIds(['n-ws'])['n-ws']! as SshNode).alias, isNull);
  });
}
