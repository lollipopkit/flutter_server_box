import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/data/store/migrations/m053_node_alias.dart';
import 'package:server_box/data/store/migrations/m054_cloudflare_node.dart';
import 'package:server_box/data/store/schema.dart';

/// Drops `benchmark_run` and its retired sync/tombstone rows now that
/// benchmarks live in the `lk.benchmark` plugin.
///
/// Idempotent by construction: every statement uses `IF EXISTS` or `DELETE`.
class DropBenchmarkRunMigration extends SchemaMigration {
  const DropBenchmarkRunMigration();

  @override
  int get from => 55;

  /// Repairs `node` / `credential` schema on pre-merge `plugin-system` dev
  /// builds whose version numbers overlapped with `m053` (`node.alias`) and
  /// `m054` (`node.cf_hostname` / `cloudflare` CHECK constraints).
  ///
  /// TODO: drop once no pre-merge `plugin-system` dev builds remain.
  static Future<bool> repairSkippedNodeMigrations() async {
    final db = SqliteDb.instance;
    final nodeCols = db
        .select('PRAGMA table_info(node);')
        .map((row) => row['name'] as String)
        .toSet();
    if (nodeCols.isEmpty) return false;

    var repaired = false;
    if (!nodeCols.contains('alias')) {
      await const NodeAliasMigration().apply();
      repaired = true;
    }
    if (!nodeCols.contains('cf_hostname')) {
      await const CloudflareNodeMigration().apply();
      repaired = true;
    }
    if (repaired) {
      SqliteStore.invalidateAllCaches();
    }
    return repaired;
  }

  @override
  Future<void> apply() async {
    await repairSkippedNodeMigrations();
    final db = SqliteDb.instance;
    db.execute('DROP INDEX IF EXISTS idx_benchmark_run_server_started;');
    db.execute('DROP TABLE IF EXISTS benchmark_run;');
    db.execute("DELETE FROM tombstone WHERE tbl = 'benchmark_run';");
    db.execute("DELETE FROM sync_record WHERE c IN ('benchmark', 'benchmarks');");
    db.execute("DELETE FROM sync_passed WHERE c IN ('benchmark', 'benchmarks');");
    db.execute("DELETE FROM sync_state WHERE k LIKE 'retry:benchmark:%';");
  }
}
