import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/route/credential.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/store/migrations/all.dart';
import 'package:server_box/data/store/migrations/m052_server_routes.dart';
import 'package:server_box/data/store/migrations/m053_node_alias.dart';
import 'package:server_box/data/store/migrations/m054_cloudflare_node.dart';
import 'package:server_box/data/store/schema.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:sqlite3/sqlite3.dart';

import '../helpers/test_db.dart';

Map<String, (String, bool, Object?)> _nodeColumns() => _columns('node');

Map<String, (String, bool, Object?)> _columns(String table) => {
  for (final row in SqliteDb.instance.select('PRAGMA table_info($table);'))
    row['name'] as String: (
      row['type'] as String,
      (row['notnull'] as int) == 1,
      row['dflt_value'],
    ),
};

void main() {
  setUp(() async => openTestDb());
  tearDown(() async => closeTestDb());

  test(
    'v54 -> v55 preserves existing nodes/aliases/routes and matches fresh schema',
    () async {
      final freshCols = _nodeColumns();
      final freshCredCols = _columns('credential');
      final db = SqliteDb.instance;

      // Replace `node` with the exact v53 DDL, then apply m053 so we start at v54.
      db.execute('PRAGMA foreign_keys = OFF;');
      db.execute('PRAGMA legacy_alter_table = ON;');
      db.execute('DROP TABLE node;');
      db.execute(File('test/fixtures/schema/node_v53.sql').readAsStringSync());
      db.execute('DROP TABLE credential;');
      db.execute(
        File('test/fixtures/schema/credential_v54.sql').readAsStringSync(),
      );
      db.execute('PRAGMA legacy_alter_table = OFF;');
      db.execute('PRAGMA foreign_keys = ON;');

      await const NodeAliasMigration().apply();

      db.execute(
        "INSERT INTO server (id, name, updated_at, rev) VALUES ('s1', 'Prod', 100, 1);",
      );
      db.execute(
        'INSERT INTO credential (id, kind, owner_server_id, user, updated_at, rev) '
        "VALUES ('c1', 'ssh', 's1', 'root', 100, 1);",
      );
      db.execute(
        'INSERT INTO node (id, kind, owner_server_id, command, updated_at, rev) '
        "VALUES ('n_cmd', 'command', 's1', 'cloudflared access ssh --hostname %h', 100, 1);",
      );
      db.execute(
        'INSERT INTO node (id, kind, owner_server_id, host, port, credential_id, credential_kind, via, alias, updated_at, rev) '
        "VALUES ('n_ssh', 'ssh', 's1', 'ssh.example.com', 22, 'c1', 'ssh', 'n_cmd', 'prod-alias', 100, 1);",
      );
      db.execute(
        'INSERT INTO server_route (server_id, ord, node_id, enabled) '
        "VALUES ('s1', 0, 'n_ssh', 1);",
      );

      db.execute(
        'INSERT INTO credential (id, kind, name, user, pwd, updated_at, rev) '
        "VALUES ('c_proxy', 'proxy', 'Corp proxy', 'u', 'p', 100, 1);",
      );

      // v54 rejects `cloudflare` before m054 runs.
      expect(
        () => db.execute(
          'INSERT INTO credential (id, kind, name, user, pwd) '
          "VALUES ('c_cf', 'cloudflare', 'Corp CF', 'id', 'secret');",
        ),
        throwsA(isA<SqliteException>()),
      );
      expect(
        () => db.execute(
          "INSERT INTO node (id, kind, owner_server_id) VALUES ('n_cf', 'cloudflare', 's1');",
        ),
        throwsA(isA<SqliteException>()),
      );

      // Run schema migration from v54 -> v55.
      Stores.setting.set(
        SchemaVersion.versionKey,
        ServerRoutesMigration.appliedAt + 2,
        updateLastUpdateTsOnSet: false,
      );
      await SchemaVersion.migrate(kSchemaMigrations);
      expect(SchemaVersion.stored, SchemaVersion.current);
      expect(db.select('PRAGMA foreign_key_check;'), isEmpty);

      // Migrated table columns match a fresh v55 Drift database identically.
      expect(_nodeColumns(), freshCols);
      expect(_nodeColumns().keys.toList(), freshCols.keys.toList());
      expect(_columns('credential'), freshCredCols);

      // Existing nodes, aliases, and routes survived intact.
      Stores.node.invalidate();
      final existingSsh = Stores.node.fetchOne('n_ssh');
      expect(existingSsh, isA<SshNode>());
      expect((existingSsh as SshNode).via, 'n_cmd');
      expect(existingSsh.alias, 'prod-alias');
      expect(
        db.select(
          "SELECT ord, node_id, enabled FROM server_route WHERE server_id = 's1';",
        ).map((r) => (r['ord'], r['node_id'], r['enabled'])).toList(),
        [(0, 'n_ssh', 1)],
      );
      expect(Stores.node.fetchOne('n_cmd'), isA<CommandNode>());
      Stores.credential.invalidate();
      expect(Stores.credential.fetchOne('c1'), isA<SshCredential>());
      expect(
        Stores.credential.fetchOne('c_proxy'),
        const ProxyCredential(
          id: 'c_proxy',
          name: 'Corp proxy',
          user: 'u',
          pwd: 'p',
        ),
      );

      // Can now persist both browser-auth and service-token CloudflareNodes.
      const browserCf = CloudflareNode(
        id: 'n_cf_browser',
        ownerServerId: 's1',
      );
      const token = CloudflareCredential(
        id: 'c_cf',
        name: 'Corp CF',
        clientId: 'id-123.access',
        clientSecret: 'secret-456',
      );
      const serviceCf = CloudflareNode(
        id: 'n_cf_svc',
        name: 'Corp CF',
        hostname: 'ssh.corp.example.com',
        credentialId: 'c_cf',
      );
      Stores.credential.put(token);
      Stores.node.put(browserCf);
      Stores.node.put(serviceCf);
      Stores.node.invalidate();

      expect(Stores.node.fetchOne('n_cf_browser'), browserCf);
      expect(Stores.node.fetchOne('n_cf_svc'), serviceCf);
      Stores.credential.invalidate();
      expect(Stores.credential.fetchOne('c_cf'), token);

      // CHECK constraints reject a token without its secret, another kind of
      // credential, and `via` on cloudflare.
      expect(
        () => db.execute(
          'INSERT INTO credential (id, kind, name, user) '
          "VALUES ('bad_partial', 'cloudflare', 'Half', 'only-id');",
        ),
        throwsA(isA<SqliteException>()),
      );
      expect(
        () => db.execute(
          'INSERT INTO node (id, kind, owner_server_id, credential_id, credential_kind) '
          "VALUES ('bad_kind', 'cloudflare', 's1', 'c_proxy', 'proxy');",
        ),
        throwsA(isA<SqliteException>()),
      );
      expect(
        () => db.execute(
          'INSERT INTO node (id, kind, owner_server_id, via) '
          "VALUES ('bad_via', 'cloudflare', 's1', 'n_cmd');",
        ),
        throwsA(isA<SqliteException>()),
      );

      // Idempotent re-run is a safe no-op.
      await const CloudflareNodeMigration().apply();
      expect(Stores.node.fetchOne('n_cf_svc'), serviceCf);
    },
  );
}
