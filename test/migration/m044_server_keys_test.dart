import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/data/model/server/private_key_info.dart';
import 'package:server_box/data/store/credential.dart';
import 'package:server_box/data/store/migrations/all.dart';
import 'package:server_box/data/store/migrations/m044_server_keys.dart';
import 'package:server_box/data/store/migrations/m052_server_routes.dart';
import 'package:server_box/data/store/node.dart';
import 'package:server_box/data/store/private_key.dart';
import 'package:server_box/data/store/schema.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/tables.dart';

import '../helpers/route_fixture.dart';
import '../helpers/server_ddl.dart';

String _shape() => '${(
  [
    for (final r in SqliteDb.instance.select('PRAGMA table_info(server_key);'))
      (r['name'], r['type'], r['notnull'], r['pk']),
  ],
  [
    for (final r in SqliteDb.instance.select('PRAGMA foreign_key_list(server_key);'))
      (r['table'], r['from'], r['to'], r['on_delete']),
  ],
)}';

Future<void> _v44() async {
  await createTables(SqliteDb.instance);
  createV52LegacyTables();
  replaceServerTable(v52ServerDdl);
  SqliteDb.instance.execute('DROP TABLE server_key;');
}

void main() {
  setUp(() => SqliteDb.openInMemory());

  tearDown(() async {
    await closeTables();
    await SqliteDb.close();
  });

  test('is registered once, from 44, as the latest migration', () {
    expect(const ServerKeysMigration().from, 44);
    expect(kSchemaMigrations.whereType<ServerKeysMigration>(), hasLength(1));
    expect(kSchemaMigrations.last.from, SchemaVersion.current - 1);
  });

  test('creates the same table shape a fresh database has', () async {
    await createTables(SqliteDb.instance);
    createV52LegacyTables();
    final fresh = _shape();
    await closeTables();
    await SqliteDb.close();
    SqliteDb.openInMemory();
    await _v44();

    await const ServerKeysMigration().apply();

    expect(_shape(), fresh);
  });

  test('copies existing server.ssh_key_id rows into server_key and is idempotent', () async {
    await _v44();
    final db = SqliteDb.instance;
    db.execute(
      "INSERT INTO private_key (id, name, key) VALUES ('k1', 'prod', 'PEM-1');",
    );
    db.execute(
      'INSERT INTO server (id, name, ssh_ip, ssh_port, ssh_user, ssh_key_id) '
      "VALUES ('s1', 's1', '10.0.0.1', 22, 'root', 'k1');",
    );
    db.execute(
      'INSERT INTO server (id, name, ssh_ip, ssh_port, ssh_user, ssh_key_id) '
      "VALUES ('s2', 's2', '10.0.0.2', 22, 'root', NULL);",
    );

    await const ServerKeysMigration().apply();
    await const ServerKeysMigration().apply();
    await const ServerRoutesMigration().apply();

    final store = ServerStore();
    final nodes = {for (final n in NodeStore().fetch()) n.id: n};
    final creds = {for (final c in CredentialStore().fetch()) c.id: c};
    List<String> keysOf(String id) => SpiRouteQuery.primarySshCredentialOf(
      store.fetchOneRaw(id)!,
      nodesById: nodes,
      credentialsById: creds,
    )!.keyIds;
    expect(keysOf('s1'), ['k1']);
    expect(keysOf('s2'), isEmpty);
  });

  test('persists ordered multi-key lists and cascades key deletion cleanly', () async {
    await createTables(SqliteDb.instance);
    SqliteDb.instance.execute('PRAGMA foreign_keys = ON;');

    final keyStore = PrivateKeyStore();
    keyStore.put(const PrivateKeyInfo(id: 'k1', name: 'first', key: 'PEM-1'));
    keyStore.put(const PrivateKeyInfo(id: 'k2', name: 'second', key: 'PEM-2'));
    keyStore.put(const PrivateKeyInfo(id: 'k3', name: 'third', key: 'PEM-3'));

    final serverStore = ServerStore();
    final fixture = sshServerFixture(
      id: 's1',
      name: 's1',
      host: '10.0.0.1',
      keyIds: ['k2', 'k1', 'k3'],
    );
    serverStore.saveWithOwned(
      fixture.spi,
      credentials: fixture.credentials,
      nodes: fixture.nodes,
    );

    final loaded = serverStore.fetchOneRaw('s1')!;
    final loadedCred = SpiRouteQuery.primarySshCredentialOf(
      loaded,
      nodesById: {for (final n in NodeStore().fetch()) n.id: n},
      credentialsById: {for (final c in CredentialStore().fetch()) c.id: c},
    )!;
    expect(loadedCred.keyIds, ['k2', 'k1', 'k3']);
    expect(loadedCred.keyIds.first, 'k2');

    // Deleting the primary key cascades out of `credential_key` leaving the
    // surviving keys in order.
    keyStore.deleteById('k2');
    serverStore.dropCache();
    final afterDelete = serverStore.fetchOneRaw('s1')!;
    final afterCred = SpiRouteQuery.primarySshCredentialOf(
      afterDelete,
      nodesById: {for (final n in NodeStore().fetch()) n.id: n},
      credentialsById: {for (final c in CredentialStore().fetch()) c.id: c},
    )!;
    expect(afterCred.keyIds, ['k1', 'k3']);
    expect(afterCred.keyIds.first, 'k1');
    expect(
      SqliteDb.instance
          .select('SELECT key_id FROM credential_key ORDER BY ord;')
          .map((r) => r['key_id'])
          .toList(),
      ['k1', 'k3'],
    );
  });
}
