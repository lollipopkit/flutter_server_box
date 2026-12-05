import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/data/store/schema.dart';

/// Drops the dead `server.ssh_key_path` column whose data moved into
/// `server_identity_file` at v35 (`m034_identity_files`).
class DropSshKeyPathMigration extends SchemaMigration {
  const DropSshKeyPathMigration();

  @override
  int get from => 47;

  @override
  Future<void> apply() async {
    final db = SqliteDb.instance;
    final columns = db
        .select('PRAGMA table_info(server);')
        .map((row) => row['name'] as String)
        .toSet();
    if (columns.contains('ssh_key_path')) {
      db.execute('ALTER TABLE server DROP COLUMN ssh_key_path;');
    }
  }
}
