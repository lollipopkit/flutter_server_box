import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/data/store/migrations/m052_server_routes.dart';
import 'package:server_box/data/store/schema.dart';

/// Adds the opt-in bit for a monitor credential to use plaintext HTTP.
///
/// The column is nullable because SSH servers have no monitor credential. The
/// check makes the step safe to retry after a process stops between SQLite
/// committing the DDL and [SchemaVersion] recording this migration.
class MonitorInsecureHttpMigration extends SchemaMigration {
  const MonitorInsecureHttpMigration();

  @override
  int get from => 5;

  @override
  Future<void> apply() async {
    final db = SqliteDb.instance;
    if (ServerRoutesMigration.hasMigratedSchema(db)) return;
    final columns = db
        .select('PRAGMA table_info(server);')
        .map((row) => row['name'] as String)
        .toSet();
    if (!columns.contains('monitor_allow_insecure')) {
      SqliteDb.instance.execute(
        'ALTER TABLE server ADD COLUMN monitor_allow_insecure INTEGER;',
      );
    }
  }
}
