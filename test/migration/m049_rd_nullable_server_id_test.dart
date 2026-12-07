import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/store/migrations/all.dart';
import 'package:server_box/data/store/migrations/m049_rd_nullable_server_id.dart';
import 'package:server_box/data/store/schema.dart';
import 'package:server_box/data/store/tables.dart';
import 'package:sqlite3/sqlite3.dart';

/// Literal v49 `remote_desktop_profile` DDL as shipped before m049, kept
/// frozen here so this regression test does not depend on today's migration
/// classes to recreate the pre-upgrade schema.
const _v49RemoteDesktopTableSql = '''
CREATE TABLE remote_desktop_profile (
  updated_at INTEGER NOT NULL DEFAULT 0,
  rev INTEGER NOT NULL DEFAULT 0,
  id TEXT NOT NULL PRIMARY KEY,
  server_id TEXT NOT NULL REFERENCES server (id) ON DELETE CASCADE,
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
''';

void main() {
  setUp(() => SqliteDb.openInMemory());

  tearDown(() async {
    await closeTables();
    await SqliteDb.close();
  });

  test('is registered at v49 as the latest migration', () {
    expect(const RemoteDesktopNullableServerIdMigration().from, 49);
    expect(
      kSchemaMigrations.whereType<RemoteDesktopNullableServerIdMigration>(),
      hasLength(1),
    );
    expect(kSchemaMigrations.last.from, SchemaVersion.current - 1);
  });

  test('migrates a frozen v49 table preserving credentials, trust, sync metadata, and direct uniqueness', () async {
    final db = SqliteDb.instance;
    db.execute('PRAGMA foreign_keys = ON;');
    await createTables(db);
    db.execute(
      "INSERT INTO server (id, name, ssh_ip) VALUES ('s1', 'host1', '10.0.0.1');",
    );
    // Replace with the frozen v49 table definition (NOT NULL server_id).
    db.execute('DROP TABLE remote_desktop_profile;');
    db.execute(_v49RemoteDesktopTableSql);
    db.execute(
      'CREATE INDEX idx_remote_desktop_profile_server '
      'ON remote_desktop_profile(server_id);',
    );
    db.execute(
      'INSERT INTO remote_desktop_profile '
      '(updated_at, rev, id, server_id, name, protocol, host, port, '
      'username, password, domain, view_only, shared, trusted_cert_sha256) '
      'VALUES '
      "(1733500000, 7, 'p1', 's1', 'Win11', 'rdp', '10.0.0.5', 3390, "
      "'admin', 's3cr3t', 'CORP', 1, 0, 'AA:BB:CC');",
    );

    await const RemoteDesktopNullableServerIdMigration().apply();

    // Existing row preserves all credentials, trust, and sync metadata.
    final kept = db.select(
      "SELECT * FROM remote_desktop_profile WHERE id = 'p1';",
    );
    expect(kept, hasLength(1));
    final row = kept.single;
    expect(row['updated_at'], 1733500000);
    expect(row['rev'], 7);
    expect(row['server_id'], 's1');
    expect(row['name'], 'Win11');
    expect(row['protocol'], 'rdp');
    expect(row['host'], '10.0.0.5');
    expect(row['port'], 3390);
    expect(row['username'], 'admin');
    expect(row['password'], 's3cr3t');
    expect(row['domain'], 'CORP');
    expect(row['view_only'], 1);
    expect(row['shared'], 0);
    expect(row['trusted_cert_sha256'], 'AA:BB:CC');

    // Direct profile with NULL server_id is allowed, even with same name as a
    // server-bound profile.
    db.execute(
      'INSERT INTO remote_desktop_profile '
      '(id, server_id, name, protocol, host, port) VALUES '
      "('p-direct', NULL, 'Win11', 'rdp', '192.168.1.50', 3389);",
    );
    final direct = db.select(
      "SELECT id, server_id, host FROM remote_desktop_profile WHERE id = 'p-direct';",
    );
    expect(direct, hasLength(1));
    expect(direct.single['server_id'], isNull);
    expect(direct.single['host'], '192.168.1.50');

    // Duplicate direct profile name is rejected by partial unique index.
    expect(
      () => db.execute(
        'INSERT INTO remote_desktop_profile '
        '(id, server_id, name, protocol, host, port) VALUES '
        "('p-direct-dup', NULL, 'Win11', 'vnc', '192.168.1.51', 5900);",
      ),
      throwsA(isA<SqliteException>()),
    );
  });
}
