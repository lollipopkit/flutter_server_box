import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/store/migrations/all.dart';
import 'package:server_box/data/store/migrations/m053_node_alias.dart';
import 'package:server_box/data/store/migrations/m055_drop_benchmark_run.dart';
import 'package:server_box/data/store/schema.dart';
import 'package:server_box/data/store/stores.dart';

import '../helpers/test_db.dart';

void _resetToV53NodeSchema() {
  final db = SqliteDb.instance;
  db.execute('PRAGMA foreign_keys = OFF;');
  db.execute('PRAGMA legacy_alter_table = ON;');
  db.execute('DROP TABLE node;');
  db.execute(File('test/fixtures/schema/node_v53.sql').readAsStringSync());
  db.execute('DROP TABLE credential;');
  db.execute(File('test/fixtures/schema/credential_v54.sql').readAsStringSync());
  db.execute('PRAGMA legacy_alter_table = OFF;');
  db.execute('PRAGMA foreign_keys = ON;');
}

void _assertCloudflareConstraintsActive() {
  final db = SqliteDb.instance;
  db.execute(
    'INSERT INTO credential (id, kind, name, user, pwd) '
    "VALUES ('c_cf', 'cloudflare', 'Corp CF', 'id', 'secret');",
  );
  db.execute(
    'INSERT INTO node (id, kind, name, cf_hostname, credential_id, credential_kind) '
    "VALUES ('n_cf', 'cloudflare', 'CF Node', 'ssh.example.com', 'c_cf', 'cloudflare');",
  );
  expect(db.select('PRAGMA foreign_key_check;'), isEmpty);
}

void main() {
  test('is registered once at v55', () {
    expect(const DropBenchmarkRunMigration().from, 55);
    expect(const DropBenchmarkRunMigration().olderBuildsRead, isFalse);
    expect(
      kSchemaMigrations.whereType<DropBenchmarkRunMigration>(),
      hasLength(1),
    );
    expect(kSchemaMigrations.last.from, SchemaVersion.current - 1);
  });

  test('drops benchmark_run and cleans retired sync/tombstone rows idempotently', () async {
    await openTestDb();
    addTearDown(closeTestDb);

    final db = SqliteDb.instance;
    db.execute('''
CREATE TABLE benchmark_run (
  id TEXT NOT NULL PRIMARY KEY
) WITHOUT ROWID;
''');
    db.execute("INSERT INTO benchmark_run (id) VALUES ('run-1');");
    db.execute(
      "INSERT INTO tombstone (tbl, row_id, deleted_at) VALUES ('benchmark_run', 'run-0', 100);",
    );
    db.execute(
      "INSERT INTO tombstone (tbl, row_id, deleted_at) VALUES ('server', 'srv-1', 100);",
    );
    db.execute(
      "INSERT INTO sync_record (c, id, hlc) VALUES ('benchmark', 'run-1', '100-0-a');",
    );
    db.execute(
      "INSERT INTO sync_record (c, id, hlc) VALUES ('servers', 'srv-1', '100-0-a');",
    );
    db.execute(
      "INSERT INTO sync_passed (e, c, id, h, d) VALUES ('e1', 'benchmark', 'run-1', 'h', 'd');",
    );
    db.execute(
      "INSERT INTO sync_passed (e, c, id, h, d) VALUES ('e1', 'servers', 'srv-1', 'h', 'd');",
    );
    db.execute(
      "INSERT INTO sync_state (k, v) VALUES ('retry:benchmark:run-1', '1');",
    );
    db.execute(
      "INSERT INTO sync_state (k, v) VALUES ('retry:servers:srv-1', '1');",
    );

    await const DropBenchmarkRunMigration().apply();
    // Idempotent second run.
    await const DropBenchmarkRunMigration().apply();

    final tables = db
        .select(
          "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'benchmark_run';",
        );
    expect(tables, isEmpty);
    expect(
      db.select("SELECT row_id FROM tombstone WHERE tbl = 'benchmark_run';"),
      isEmpty,
    );
    expect(
      db.select("SELECT row_id FROM tombstone WHERE tbl = 'server';"),
      hasLength(1),
    );
    expect(
      db.select("SELECT id FROM sync_record WHERE c IN ('benchmark', 'benchmarks');"),
      isEmpty,
    );
    expect(
      db.select("SELECT id FROM sync_record WHERE c = 'servers';"),
      hasLength(1),
    );
    expect(
      db.select("SELECT id FROM sync_passed WHERE c IN ('benchmark', 'benchmarks');"),
      isEmpty,
    );
    expect(
      db.select("SELECT id FROM sync_passed WHERE c = 'servers';"),
      hasLength(1),
    );
    expect(
      db.select("SELECT k FROM sync_state WHERE k LIKE 'retry:benchmark:%';"),
      isEmpty,
    );
    expect(
      db.select("SELECT k FROM sync_state WHERE k = 'retry:servers:srv-1';"),
      hasLength(1),
    );
  });

  test('repairs missing node.alias and node.cf_hostname for pre-merge dev installs', () async {
    await openTestDb();
    addTearDown(closeTestDb);

    final db = SqliteDb.instance;
    _resetToV53NodeSchema();

    await const DropBenchmarkRunMigration().apply();
    await const DropBenchmarkRunMigration().apply();

    final cols = db
        .select('PRAGMA table_info(node);')
        .map((r) => r['name'] as String)
        .toSet();
    expect(cols, containsAll(['alias', 'cf_hostname']));
    _assertCloudflareConstraintsActive();
  });

  test('migrates pre-merge v54 dev install (missing alias and cf_hostname) cleanly via SchemaVersion.migrate', () async {
    await openTestDb();
    addTearDown(closeTestDb);

    final db = SqliteDb.instance;
    _resetToV53NodeSchema();
    Stores.setting.set(
      SchemaVersion.versionKey,
      54,
      updateLastUpdateTsOnSet: false,
    );

    await SchemaVersion.migrate(kSchemaMigrations);
    expect(SchemaVersion.stored, SchemaVersion.current);

    final cols = db
        .select('PRAGMA table_info(node);')
        .map((r) => r['name'] as String)
        .toSet();
    expect(cols, containsAll(['alias', 'cf_hostname']));
    _assertCloudflareConstraintsActive();
  });

  test('repairSkippedNodeMigrations repairs v55/v56 dev installs missing cf_hostname', () async {
    await openTestDb();
    addTearDown(closeTestDb);

    final db = SqliteDb.instance;
    _resetToV53NodeSchema();
    await const NodeAliasMigration().apply();

    expect(await DropBenchmarkRunMigration.repairSkippedNodeMigrations(), isTrue);
    expect(await DropBenchmarkRunMigration.repairSkippedNodeMigrations(), isFalse);

    final cols = db
        .select('PRAGMA table_info(node);')
        .map((r) => r['name'] as String)
        .toSet();
    expect(cols, containsAll(['alias', 'cf_hostname']));
    _assertCloudflareConstraintsActive();
  });
}
