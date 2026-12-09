import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/data/store/db.dart';
import 'package:server_box/data/store/migrations/m052_server_routes.dart';
import 'package:server_box/data/store/schema.dart';

/// Adds the standalone `ssh_proxy` table and the nullable `server.ssh_proxy_id`
/// foreign key referencing it (`ON DELETE SET NULL`).
class SshProxyMigration extends SchemaMigration {
  const SshProxyMigration();

  @override
  int get from => 46;

  @override
  Future<void> apply() async {
    final db = SqliteDb.instance;
    if (ServerRoutesMigration.hasMigratedSchema(db)) return;
    db.execute('''
CREATE TABLE IF NOT EXISTS ssh_proxy (
  "updated_at" INTEGER NOT NULL DEFAULT 0,
  "rev" INTEGER NOT NULL DEFAULT 0,
  "id" TEXT NOT NULL,
  "name" TEXT NOT NULL UNIQUE,
  "type" TEXT NOT NULL,
  "host" TEXT NOT NULL,
  "port" INTEGER NOT NULL,
  "user" TEXT NULL,
  "pwd" TEXT NULL,
  PRIMARY KEY ("id"),
  CHECK (port BETWEEN 1 AND 65535)
) WITHOUT ROWID;
''');

    final columns = db
        .select('PRAGMA table_info(server);')
        .map((row) => row['name'] as String)
        .toSet();
    if (!columns.contains('ssh_proxy_id')) {
      db.execute(
        'ALTER TABLE server ADD COLUMN ssh_proxy_id TEXT NULL '
        'REFERENCES ssh_proxy (id) ON DELETE SET NULL;',
      );
    }

    AppDb.restoreIndexes();
  }
}
