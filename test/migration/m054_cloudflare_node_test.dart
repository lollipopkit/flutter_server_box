import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/store/migrations/all.dart';
import 'package:server_box/data/store/migrations/m052_server_routes.dart';
import 'package:server_box/data/store/migrations/m053_node_alias.dart';
import 'package:server_box/data/store/migrations/m054_cloudflare_node.dart';
import 'package:server_box/data/store/schema.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:sqlite3/sqlite3.dart';

import '../helpers/test_db.dart';

Map<String, (String, bool, Object?)> _nodeColumns() => {
  for (final row in SqliteDb.instance.select('PRAGMA table_info(node);'))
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
      final db = SqliteDb.instance;

      // Replace `node` with the exact v53 DDL, then apply m053 so we start at v54.
      db.execute('PRAGMA foreign_keys = OFF;');
      db.execute('PRAGMA legacy_alter_table = ON;');
      db.execute('DROP TABLE node;');
      db.execute(File('test/fixtures/schema/node_v53.sql').readAsStringSync());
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

      // v54 rejects `cloudflare` before m054 runs.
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
      expect(SchemaVersion.stored, 55);
      expect(db.select('PRAGMA foreign_key_check;'), isEmpty);

      // Migrated table columns match a fresh v55 Drift database identically.
      expect(_nodeColumns(), freshCols);
      expect(_nodeColumns().keys.toList(), freshCols.keys.toList());

      // Existing nodes, aliases, and routes survived intact.
      Stores.node.invalidate();
      final existingSsh = Stores.node.fetchOne('n_ssh');
      expect(existingSsh, isA<SshNode>());
      expect((existingSsh as SshNode).via, 'n_cmd');
      expect(existingSsh.alias, 'prod-alias');
      expect(Stores.node.fetchOne('n_cmd'), isA<CommandNode>());

      // Can now persist both browser-auth and service-token CloudflareNodes.
      const browserCf = CloudflareNode(
        id: 'n_cf_browser',
        ownerServerId: 's1',
      );
      const serviceCf = CloudflareNode(
        id: 'n_cf_svc',
        name: 'Corp CF',
        hostname: 'ssh.corp.example.com',
        serviceTokenId: 'id-123.access',
        serviceTokenSecret: 'secret-456',
      );
      Stores.node.put(browserCf);
      Stores.node.put(serviceCf);
      Stores.node.invalidate();

      expect(Stores.node.fetchOne('n_cf_browser'), browserCf);
      expect(Stores.node.fetchOne('n_cf_svc'), serviceCf);

      // CHECK constraints reject partial service tokens and `via` on cloudflare.
      expect(
        () => db.execute(
          'INSERT INTO node (id, kind, owner_server_id, cf_service_token_id) '
          "VALUES ('bad_partial', 'cloudflare', 's1', 'only-id');",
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
