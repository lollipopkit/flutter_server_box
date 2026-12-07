import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/data/store/schema.dart';

/// Relaxes `remote_desktop_profile.server_id` to nullable so remote desktop
/// profiles can connect directly without being bound to an SSH server.
class RemoteDesktopNullableServerIdMigration extends SchemaMigration {
  const RemoteDesktopNullableServerIdMigration();

  @override
  int get from => 49;

  @override
  Future<void> apply() async {
    final db = SqliteDb.instance;
    db.execute('PRAGMA foreign_keys = OFF;');
    try {
      SqliteStore.transact(() {
        db.execute('DROP TABLE IF EXISTS remote_desktop_profile_new;');
        db.execute('''
CREATE TABLE remote_desktop_profile_new (
  updated_at INTEGER NOT NULL DEFAULT 0,
  rev INTEGER NOT NULL DEFAULT 0,
  id TEXT NOT NULL PRIMARY KEY,
  server_id TEXT REFERENCES server (id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  protocol TEXT NOT NULL CHECK (protocol IN ('rdp', 'vnc')),
  host TEXT NOT NULL DEFAULT '127.0.0.1',
  port INTEGER NOT NULL CHECK (port BETWEEN 1 AND 65535),
  username TEXT,
  password TEXT,
  domain TEXT,
  view_only INTEGER NOT NULL DEFAULT 0 CHECK (view_only IN (0, 1)),
  shared INTEGER NOT NULL DEFAULT 1 CHECK (shared IN (0, 1)),
  trusted_cert_sha256 TEXT,
  UNIQUE (server_id, name)
) WITHOUT ROWID;
''');
        db.execute('''
INSERT INTO remote_desktop_profile_new (
  updated_at, rev, id, server_id, name, protocol, host, port,
  username, password, domain, view_only, shared, trusted_cert_sha256
)
SELECT
  updated_at, rev, id, server_id, name, protocol, host, port,
  username, password, domain, view_only, shared, trusted_cert_sha256
FROM remote_desktop_profile;
''');
        db.execute('DROP TABLE remote_desktop_profile;');
        db.execute(
          'ALTER TABLE remote_desktop_profile_new RENAME TO remote_desktop_profile;',
        );
        db.execute(
          'CREATE INDEX IF NOT EXISTS idx_remote_desktop_profile_server '
          'ON remote_desktop_profile(server_id);',
        );
        db.execute(
          'CREATE UNIQUE INDEX IF NOT EXISTS idx_remote_desktop_profile_direct_name '
          'ON remote_desktop_profile(name) WHERE server_id IS NULL;',
        );
      });
    } finally {
      db.execute('PRAGMA foreign_keys = ON;');
    }
    final fkErrors = db.select('PRAGMA foreign_key_check(remote_desktop_profile);');
    if (fkErrors.isNotEmpty) {
      throw StateError(
        'Foreign key violation in remote_desktop_profile after m049 migration',
      );
    }
  }
}
