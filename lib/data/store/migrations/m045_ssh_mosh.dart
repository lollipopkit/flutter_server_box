import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/data/store/schema.dart';

/// Adds `server.ssh_mosh_enabled`, `server.ssh_mosh_port`,
/// `server.ssh_mosh_server_path`, and `server.ssh_mosh_prediction` for
/// per-server Mosh configuration.
///
/// Written by hand: Drift creates tables only for a new database.
/// `m045_ssh_mosh_test.dart` checks the two agree.
class SshMoshMigration extends SchemaMigration {
  const SshMoshMigration();

  @override
  int get from => 45;

  @override
  bool get olderBuildsRead => true;

  @override
  Future<void> apply() async {
    final db = SqliteDb.instance;
    final columns = db
        .select('PRAGMA table_info(server);')
        .map((row) => row['name'] as String)
        .toSet();
    if (!columns.contains('ssh_mosh_enabled')) {
      db.execute(
        'ALTER TABLE server ADD COLUMN ssh_mosh_enabled INTEGER NOT NULL '
        'DEFAULT 0 CHECK ("ssh_mosh_enabled" IN (0, 1));',
      );
    }
    if (!columns.contains('ssh_mosh_port')) {
      db.execute('ALTER TABLE server ADD COLUMN ssh_mosh_port TEXT;');
    }
    if (!columns.contains('ssh_mosh_server_path')) {
      db.execute('ALTER TABLE server ADD COLUMN ssh_mosh_server_path TEXT;');
    }
    if (!columns.contains('ssh_mosh_prediction')) {
      db.execute('ALTER TABLE server ADD COLUMN ssh_mosh_prediction TEXT;');
    }
  }
}
