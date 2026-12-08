import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/data/store/schema.dart';

/// Adds `server.ssh_tailcat_address` and `server.ssh_tailcat_derp_map_url`
/// for per-server native Tailcat SSH transport configuration.
///
/// Written by hand: Drift creates tables only for a new database.
/// `m050_ssh_tailcat_test.dart` checks the two agree.
class SshTailcatMigration extends SchemaMigration {
  const SshTailcatMigration();

  @override
  int get from => 50;

  @override
  bool get olderBuildsRead => true;

  @override
  Future<void> apply() async {
    final db = SqliteDb.instance;
    final columns = db
        .select('PRAGMA table_info(server);')
        .map((row) => row['name'] as String)
        .toSet();
    if (!columns.contains('ssh_tailcat_address')) {
      db.execute('ALTER TABLE server ADD COLUMN ssh_tailcat_address TEXT;');
    }
    if (!columns.contains('ssh_tailcat_derp_map_url')) {
      db.execute('ALTER TABLE server ADD COLUMN ssh_tailcat_derp_map_url TEXT;');
    }
  }
}
