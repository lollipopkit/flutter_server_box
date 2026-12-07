import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/store/migrations/all.dart';
import 'package:server_box/data/store/migrations/m024_remote_desktop_profiles.dart';
import 'package:server_box/data/store/migrations/m049_rd_nullable_server_id.dart';
import 'package:server_box/data/store/schema.dart';
import 'package:server_box/data/store/tables.dart';
import 'package:sqlite3/sqlite3.dart';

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

  test('relaxes server_id to nullable while preserving existing rows', () async {
    final db = SqliteDb.instance;
    db.execute('PRAGMA foreign_keys = ON;');
    await createTables(db);
    db.execute(
      "INSERT INTO server (id, name, ssh_ip) VALUES ('s1', 'host1', '10.0.0.1');",
    );
    // Recreate legacy v24 table with NOT NULL server_id.
    db.execute('DROP TABLE remote_desktop_profile;');
    await const RemoteDesktopProfilesMigration().apply();
    db.execute(
      'INSERT INTO remote_desktop_profile '
      '(id, server_id, name, protocol, host, port) VALUES '
      "('p1', 's1', 'Win11', 'rdp', '127.0.0.1', 3389);",
    );

    await const RemoteDesktopNullableServerIdMigration().apply();

    // Existing row preserved.
    final kept = db.select(
      "SELECT id, server_id, name FROM remote_desktop_profile WHERE id = 'p1';",
    );
    expect(kept, hasLength(1));
    expect(kept.single['server_id'], 's1');
    expect(kept.single['name'], 'Win11');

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
