import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/store/db.dart';
import 'package:sqlite3/sqlite3.dart';

import '../../helpers/table_names.dart';

/// What the schema itself guarantees, rather than what the Dart above it
/// remembers to do.
///
/// Each of these was previously a rule living in one call site: the SSH/monitor
/// exclusivity in `Spix.validate()`, the orphan cleanup in `delServer`, the
/// uniqueness of a snippet name in whatever dialog last checked. A rule in one
/// call site is a rule until someone adds a second call site.

void main() {
  late Database db;

  late AppDb appDb;

  // Created by Drift, asserted through the raw handle it was handed. Drift
  // owns the DDL; these are the guarantees it has to deliver.
  setUp(() async {
    db = sqlite3.openInMemory();
    db.execute('PRAGMA foreign_keys = ON;');
    appDb = AppDb(NativeDatabase.opened(db));
    // Forces `onCreate`; nothing exists until the executor opens.
    await appDb.customStatement('SELECT 1;');
  });

  tearDown(() async {
    await appDb.close();
  });

  void addServer(String id) {
    db.execute(
      'INSERT INTO server (id, name) VALUES (?, ?);',
      [id, 'srv $id'],
    );
  }

  test('Drift creates exactly the tables the app names', () {
    final tables = db
        .select("SELECT name FROM sqlite_master WHERE type='table';")
        .map((r) => r['name'] as String)
        .where((n) => !n.startsWith('sqlite_'));
    expect(tables.toSet(), Tables.names.toSet());
  });

  group('route table constraints', () {
    test('credential ownership and per-kind checks are enforced in SQL', () {
      addServer('s1');
      // Owned SSH credential succeeds.
      db.execute(
        'INSERT INTO credential (id, kind, owner_server_id, user) '
        "VALUES ('c1', 'ssh', 's1', 'root');",
      );
      // Shared monitor credential succeeds.
      db.execute(
        'INSERT INTO credential (id, kind, name, pwd) '
        "VALUES ('c2', 'monitor', 'Mon', 'pw');",
      );
      // Both name and owner_server_id set is refused.
      expect(
        () => db.execute(
          'INSERT INTO credential (id, kind, name, owner_server_id, user) '
          "VALUES ('c-bad', 'ssh', 'Both', 's1', 'root');",
        ),
        throwsA(isA<SqliteException>()),
      );
      // SSH credential without user is refused.
      expect(
        () => db.execute(
          'INSERT INTO credential (id, kind, owner_server_id) '
          "VALUES ('c-nouser', 'ssh', 's1');",
        ),
        throwsA(isA<SqliteException>()),
      );
    });

    test('node kind, port range, and composite credential FK are enforced in SQL', () {
      addServer('s1');
      db.execute(
        'INSERT INTO credential (id, kind, owner_server_id, user) '
        "VALUES ('c-ssh', 'ssh', 's1', 'root');",
      );
      db.execute(
        'INSERT INTO credential (id, kind, owner_server_id, pwd) '
        "VALUES ('c-mon', 'monitor', 's1', 'pw');",
      );
      expect(
        () => db.execute(
          'INSERT INTO node (id, kind, owner_server_id, host, port, credential_id, credential_kind) '
          "VALUES ('bad-port', 'ssh', 's1', '10.0.0.1', 70000, 'c-ssh', 'ssh');",
        ),
        throwsA(isA<SqliteException>()),
      );
      expect(
        () => db.execute(
          'INSERT INTO node (id, kind, owner_server_id, host, port, credential_id, credential_kind) '
          "VALUES ('wrong-cred', 'ssh', 's1', '10.0.0.1', 22, 'c-mon', 'ssh');",
        ),
        throwsA(isA<SqliteException>()),
      );
    });
  });

  test('deleting a server takes everything hanging off it', () {
    db.execute(
      "INSERT INTO private_key (id, name, key) VALUES ('k_del', 'k_del', 'PEM');",
    );
    addServer('srv');
    db.execute(
      'INSERT INTO credential (id, kind, owner_server_id, user) '
      "VALUES ('c_del', 'ssh', 'srv', 'root');",
    );
    db.execute("INSERT INTO credential_key VALUES ('c_del', 0, 'k_del');");
    db.execute(
      'INSERT INTO node (id, kind, owner_server_id, host, port, credential_id, credential_kind) '
      "VALUES ('n_del', 'ssh', 'srv', '10.0.0.1', 22, 'c_del', 'ssh');",
    );
    db.execute("INSERT INTO server_route VALUES ('srv', 0, 'n_del', 1);");
    db.execute("INSERT INTO server_tag VALUES ('srv', 'prod');");
    db.execute("INSERT INTO server_env VALUES ('srv', 'TERM', 'xterm');");
    db.execute("INSERT INTO server_disabled_cmd VALUES ('srv', 'sensors');");
    db.execute(
      'INSERT INTO port_forward (id, server_id, name, type, local_port) '
      "VALUES ('pf', 'srv', 'pg', 'local', 15432);",
    );
    db.execute(
      'INSERT INTO remote_desktop_profile '
      '(id, server_id, name, protocol, port) '
      "VALUES ('rd', 'srv', 'desktop', 'rdp', 3389);",
    );
    db.execute(
      "INSERT INTO conn_stat VALUES ('cs', 'srv', 'srv', 1, 'success', '', 5);",
    );
    db.execute("INSERT INTO server_dist VALUES ('srv', 'debian', 1);");

    db.execute("DELETE FROM server WHERE id = 'srv';");

    for (final t in const [
      'credential',
      'credential_key',
      'node',
      'server_route',
      'server_tag',
      'server_env',
      'server_disabled_cmd',
      'port_forward',
      'remote_desktop_profile',
      'conn_stat',
      'server_dist',
    ]) {
      expect(
        db.select('SELECT count(*) AS n FROM $t;').single['n'],
        0,
        reason: '$t still has rows for a server that is gone',
      );
    }
  });

  test('deleting a private key keeps the credentials and servers that used it', () {
    db.execute(
      'INSERT INTO private_key (id, name, key) '
      "VALUES ('k1', 'work', 'PRIVATE');",
    );
    addServer('srv');
    db.execute(
      'INSERT INTO credential (id, kind, owner_server_id, user) '
      "VALUES ('c1', 'ssh', 'srv', 'root');",
    );
    db.execute("INSERT INTO credential_key VALUES ('c1', 0, 'k1');");

    db.execute("DELETE FROM private_key WHERE id = 'k1';");

    expect(
      db.select("SELECT count(*) AS n FROM credential_key WHERE credential_id = 'c1';").single['n'],
      0,
    );
    expect(
      db.select("SELECT count(*) AS n FROM credential WHERE id = 'c1';").single['n'],
      1,
    );
    expect(
      db.select("SELECT count(*) AS n FROM server WHERE id = 'srv';").single['n'],
      1,
    );
  });

  test('an auto-run target that is deleted stops being one', () {
    addServer('srv');
    db.execute(
      'INSERT INTO snippet (id, name, script) '
      "VALUES ('s1', 'deploy', 'echo');",
    );
    db.execute("INSERT INTO snippet_auto_run_on VALUES ('s1', 'srv');");

    db.execute("DELETE FROM server WHERE id = 'srv';");

    expect(
      db.select('SELECT count(*) AS n FROM snippet_auto_run_on;').single['n'],
      0,
    );
    expect(
      db.select('SELECT count(*) AS n FROM snippet;').single['n'],
      1,
      reason: 'the snippet itself is not a per-server thing',
    );
  });

  test('a name the user typed is not a key, but is still unique', () {
    db.execute(
      'INSERT INTO snippet (id, name, script) '
      "VALUES ('s1', 'deploy', 'echo a');",
    );
    // A different snippet, same name.
    expect(
      () => db.execute(
        'INSERT INTO snippet (id, name, script) '
        "VALUES ('s2', 'deploy', 'b');",
      ),
      throwsA(isA<SqliteException>()),
    );
    // Renaming is one column, and s1 keeps its identity.
    db.execute("UPDATE snippet SET name = 'release' WHERE id = 's1';");
    expect(
      db.select("SELECT name FROM snippet WHERE id = 's1';").single['name'],
      'release',
    );
  });

  test('a port forward names a real server and a real type', () {
    expect(
      () => db.execute(
        'INSERT INTO port_forward (id, server_id, name, type, local_port) '
        "VALUES ('pf', 'nope', 'x', 'local', 1);",
      ),
      throwsA(isA<SqliteException>()),
      reason: 'no such server',
    );

    addServer('srv');
    expect(
      () => db.execute(
        'INSERT INTO port_forward (id, server_id, name, type, local_port) '
        "VALUES ('pf', 'srv', 'x', 'sideways', 1);",
      ),
      throwsA(isA<SqliteException>()),
      reason: 'no such forward type',
    );
  });

  test(
    'a remote desktop profile has a valid protocol, port, and local name',
    () {
      addServer('srv');
      db.execute(
        'INSERT INTO remote_desktop_profile '
        '(id, server_id, name, protocol, port) '
        "VALUES ('rdp', 'srv', 'desktop', 'rdp', 3389);",
      );
      expect(
        () => db.execute(
          'INSERT INTO remote_desktop_profile '
          '(id, server_id, name, protocol, port) '
          "VALUES ('vnc', 'srv', 'desktop', 'vnc', 5900);",
        ),
        throwsA(isA<SqliteException>()),
        reason: 'names are unique for one server',
      );
      expect(
        () => db.execute(
          'INSERT INTO remote_desktop_profile '
          '(id, server_id, name, protocol, port) '
          "VALUES ('bad-protocol', 'srv', 'other', 'spice', 5900);",
        ),
        throwsA(isA<SqliteException>()),
      );
      expect(
        () => db.execute(
          'INSERT INTO remote_desktop_profile '
          '(id, server_id, name, protocol, port) '
          "VALUES ('bad-port', 'srv', 'third', 'vnc', 0);",
        ),
        throwsA(isA<SqliteException>()),
      );
    },
  );

  group('sync metadata', () {
    test('every sync root carries updated_at and rev', () {
      for (final t in Tables.syncRoots) {
        final cols = db
            .select('PRAGMA table_info($t);')
            .map((r) => r['name'] as String)
            .toSet();
        expect(cols, containsAll(['updated_at', 'rev']), reason: t);
      }
    });

    test('a child table has neither: it moves with its parent', () {
      for (final t in const [
        'server_tag',
        'server_env',
        'server_route',
        'credential_key',
        'credential_identity_file',
      ]) {
        final cols = db
            .select('PRAGMA table_info($t);')
            .map((r) => r['name'] as String)
            .toSet();
        expect(cols, isNot(contains('updated_at')), reason: t);
      }
    });

    test('an incremental pull is one indexed query per root', () {
      addServer('a');
      db.execute("UPDATE server SET updated_at = 100 WHERE id = 'a';");
      addServer('b');
      db.execute("UPDATE server SET updated_at = 300 WHERE id = 'b';");

      final since = db
          .select('SELECT id FROM server WHERE updated_at > ? ORDER BY id;', [
            200,
          ])
          .map((r) => r['id'])
          .toList();
      expect(since, ['b'], reason: 'only what changed since the watermark');
    });

    test('a deletion is a fact that survives, so it can travel', () {
      addServer('gone');
      db.execute("DELETE FROM server WHERE id = 'gone';");
      // The store records it; the schema is what makes the record possible.
      db.execute("INSERT INTO tombstone VALUES ('server', 'gone', 500);");

      final deleted = db
          .select(
            'SELECT row_id FROM tombstone WHERE tbl = ? AND deleted_at > ?;',
            ['server', 400],
          )
          .map((r) => r['row_id'])
          .toList();
      expect(deleted, [
        'gone',
      ], reason: 'without this a peer re-adds the row it still has');
    });
  });

  test('tags are queryable, not decodable', () {
    addServer('a');
    addServer('b');
    db.execute(
      "INSERT INTO server_tag VALUES ('a', 'prod'), ('b', 'prod'), "
      "('a', 'db');",
    );

    // The question the server list asks, as one statement rather than a decode
    // of every record.
    final tagged = db
        .select(
          "SELECT server_id FROM server_tag WHERE tag = 'prod' "
          'ORDER BY server_id;',
        )
        .map((r) => r['server_id'])
        .toList();
    expect(tagged, ['a', 'b']);

    final allTags = db
        .select('SELECT DISTINCT tag FROM server_tag ORDER BY tag;')
        .map((r) => r['tag'])
        .toList();
    expect(allTags, ['db', 'prod']);
  });
}
