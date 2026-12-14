import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/store/migrations/all.dart';
import 'package:server_box/data/store/migrations/m053_node_alias.dart';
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

/// Replaces `node` with the exact v53 shape (before `alias` existed).
void _replaceWithV53NodeTable() {
  final db = SqliteDb.instance;
  db.execute('PRAGMA foreign_keys = OFF;');
  db.execute('DROP TABLE IF EXISTS node;');
  db.execute('''
CREATE TABLE "node" (
  "updated_at" INTEGER NOT NULL DEFAULT 0,
  "rev" INTEGER NOT NULL DEFAULT 0,
  "id" TEXT NOT NULL,
  "kind" TEXT NOT NULL,
  "name" TEXT NULL,
  "owner_server_id" TEXT NULL REFERENCES server (id) ON DELETE CASCADE,
  "held" INTEGER NOT NULL DEFAULT 0 CHECK ("held" IN (0, 1)),
  "via" TEXT NULL,
  "credential_id" TEXT NULL,
  "credential_kind" TEXT NULL,
  "account_id" TEXT NULL,
  "host" TEXT NULL,
  "port" INTEGER NULL,
  "legacy_algorithms" INTEGER NOT NULL DEFAULT 0 CHECK ("legacy_algorithms" IN (0, 1)),
  "control_path" TEXT NULL,
  "url" TEXT NULL,
  "cert_sha256" TEXT NULL,
  "allow_insecure" INTEGER NOT NULL DEFAULT 0 CHECK ("allow_insecure" IN (0, 1)),
  "proxy_type" TEXT NULL,
  "tailcat_address" TEXT NULL,
  "tailcat_derp_map_url" TEXT NULL,
  "command" TEXT NULL,
  PRIMARY KEY ("id"),
  FOREIGN KEY (via) REFERENCES node (id) ON DELETE NO ACTION DEFERRABLE INITIALLY DEFERRED,
  FOREIGN KEY (credential_id, credential_kind) REFERENCES credential (id, kind) ON DELETE NO ACTION DEFERRABLE INITIALLY DEFERRED,
  FOREIGN KEY (account_id) REFERENCES tailscale_account (id) ON DELETE NO ACTION DEFERRABLE INITIALLY DEFERRED,
  CHECK (kind IN ('ssh', 'monitor', 'proxy', 'tailscale', 'tailcat', 'command', 'local')),
  CHECK ((name IS NULL AND owner_server_id IS NOT NULL) OR (name IS NOT NULL AND owner_server_id IS NULL)),
  CHECK (port IS NULL OR port BETWEEN 1 AND 65535),
  CHECK (proxy_type IS NULL OR proxy_type IN ('socks5', 'http')),
  CHECK (kind != 'ssh' OR (host IS NOT NULL AND port BETWEEN 1 AND 65535 AND credential_id IS NOT NULL AND credential_kind = 'ssh' AND account_id IS NULL AND url IS NULL AND proxy_type IS NULL AND tailcat_address IS NULL AND command IS NULL)),
  CHECK (kind != 'monitor' OR (url IS NOT NULL AND credential_id IS NOT NULL AND credential_kind = 'monitor' AND account_id IS NULL AND host IS NULL AND port IS NULL AND proxy_type IS NULL AND tailcat_address IS NULL AND command IS NULL)),
  CHECK (kind != 'proxy' OR (proxy_type IN ('socks5', 'http') AND host IS NOT NULL AND port BETWEEN 1 AND 65535 AND ((credential_id IS NULL AND credential_kind IS NULL) OR (credential_id IS NOT NULL AND credential_kind = 'proxy')) AND account_id IS NULL AND url IS NULL AND tailcat_address IS NULL AND command IS NULL)),
  CHECK (kind != 'tailscale' OR (account_id IS NOT NULL AND via IS NULL AND credential_id IS NULL AND credential_kind IS NULL AND host IS NULL AND port IS NULL AND url IS NULL AND proxy_type IS NULL AND tailcat_address IS NULL AND command IS NULL)),
  CHECK (kind != 'tailcat' OR (tailcat_address IS NOT NULL AND via IS NULL AND credential_id IS NULL AND credential_kind IS NULL AND account_id IS NULL AND host IS NULL AND port IS NULL AND url IS NULL AND proxy_type IS NULL AND command IS NULL)),
  CHECK (kind != 'command' OR (command IS NOT NULL AND via IS NULL AND credential_id IS NULL AND credential_kind IS NULL AND account_id IS NULL AND host IS NULL AND port IS NULL AND url IS NULL AND proxy_type IS NULL AND tailcat_address IS NULL)),
  CHECK (kind != 'local' OR (via IS NULL AND credential_id IS NULL AND credential_kind IS NULL AND account_id IS NULL AND host IS NULL AND port IS NULL AND url IS NULL AND proxy_type IS NULL AND tailcat_address IS NULL AND command IS NULL))
) WITHOUT ROWID;
''');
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

    _replaceWithV53NodeTable();
    expect(_nodeColumns().containsKey('alias'), isFalse);

    await const NodeAliasMigration().apply();
    expect(_nodeColumns(), fresh);
  });

  test('is safe to run again on an already-migrated database', () async {
    await createTables(SqliteDb.instance);
    final before = _nodeColumns();
    await const NodeAliasMigration().apply();
    expect(_nodeColumns(), before);
  });

  test('existing v53 SSH node migrates with null alias and falls back', () async {
    await createTables(SqliteDb.instance);
    _replaceWithV53NodeTable();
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
