import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/data/store/db.dart';
import 'package:server_box/data/store/migrations/m052_server_routes.dart';
import 'package:server_box/data/store/schema.dart';

/// Adds the standalone `tailscale_account` table and the nullable
/// `server.ssh_tailscale_account_id` and `server.monitor_tailscale_account_id`
/// foreign keys referencing it (`ON DELETE SET NULL`).
class TailscaleAccountMigration extends SchemaMigration {
  const TailscaleAccountMigration();

  @override
  int get from => 50;

  @override
  Future<void> apply() async {
    final db = SqliteDb.instance;
    if (ServerRoutesMigration.hasMigratedSchema(db)) return;
    db.execute('''
CREATE TABLE IF NOT EXISTS tailscale_account (
  "updated_at" INTEGER NOT NULL DEFAULT 0,
  "rev" INTEGER NOT NULL DEFAULT 0,
  "id" TEXT NOT NULL,
  "name" TEXT NOT NULL UNIQUE,
  "control_url" TEXT NULL,
  "hostname" TEXT NULL,
  "auth_mode" TEXT NOT NULL DEFAULT 'interactive',
  "auth_key" TEXT NULL,
  "ephemeral" INTEGER NOT NULL DEFAULT 0 CHECK ("ephemeral" IN (0, 1)),
  PRIMARY KEY ("id")
) WITHOUT ROWID;
''');

    final columns = db
        .select('PRAGMA table_info(server);')
        .map((row) => row['name'] as String)
        .toSet();
    if (!columns.contains('ssh_tailscale_account_id')) {
      db.execute(
        'ALTER TABLE server ADD COLUMN ssh_tailscale_account_id TEXT NULL '
        'REFERENCES tailscale_account (id) ON DELETE SET NULL;',
      );
    }
    if (!columns.contains('monitor_tailscale_account_id')) {
      db.execute(
        'ALTER TABLE server ADD COLUMN monitor_tailscale_account_id TEXT NULL '
        'REFERENCES tailscale_account (id) ON DELETE SET NULL;',
      );
    }

    AppDb.restoreIndexes();
  }
}
