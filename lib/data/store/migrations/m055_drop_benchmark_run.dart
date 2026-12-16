import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/data/store/schema.dart';

/// Drops `benchmark_run` and its retired sync/tombstone rows now that
/// benchmarks live in the `lk.benchmark` plugin.
///
/// Idempotent by construction: every statement uses `IF EXISTS` or `DELETE`.
class DropBenchmarkRunMigration extends SchemaMigration {
  const DropBenchmarkRunMigration();

  @override
  int get from => 55;

  @override
  Future<void> apply() async {
    final db = SqliteDb.instance;
    // TODO: drop this guard once no pre-merge `plugin-system` v54 dev builds
    // remain. Those builds reached schema v54 via this migration before
    // `origin/main` claimed v53 -> v54 for `node.alias`, so they skipped m053.
    final nodeCols = db
        .select('PRAGMA table_info(node);')
        .map((row) => row['name'] as String)
        .toSet();
    if (nodeCols.isNotEmpty && !nodeCols.contains('alias')) {
      db.execute('ALTER TABLE node ADD COLUMN alias TEXT;');
    }
    db.execute('DROP INDEX IF EXISTS idx_benchmark_run_server_started;');
    db.execute('DROP TABLE IF EXISTS benchmark_run;');
    db.execute("DELETE FROM tombstone WHERE tbl = 'benchmark_run';");
    db.execute("DELETE FROM sync_record WHERE c IN ('benchmark', 'benchmarks');");
    db.execute("DELETE FROM sync_passed WHERE c IN ('benchmark', 'benchmarks');");
    db.execute("DELETE FROM sync_state WHERE k LIKE 'retry:benchmark:%';");
  }
}
