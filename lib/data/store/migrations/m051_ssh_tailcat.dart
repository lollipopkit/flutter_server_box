import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/data/store/schema.dart';

/// Adds `server.ssh_tailcat_address` and `server.ssh_tailcat_derp_map_url`
/// for native Tailcat SSH transport.
class SshTailcatMigration extends SchemaMigration {
  const SshTailcatMigration();

  @override
  int get from => 51;

  /// Both columns are nullable and ignored by v51 builds that neither select
  /// nor name them in upserts.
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
      db.execute('ALTER TABLE server ADD COLUMN ssh_tailcat_address TEXT NULL;');
    }
    if (!columns.contains('ssh_tailcat_derp_map_url')) {
      db.execute(
        'ALTER TABLE server ADD COLUMN ssh_tailcat_derp_map_url TEXT NULL;',
      );
    }
  }
}
