import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/model/server/ssh_proxy.dart';
import 'package:server_box/data/store/migrations/all.dart';
import 'package:server_box/data/store/migrations/m045_ssh_proxy.dart';
import 'package:server_box/data/store/schema.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/ssh_proxy.dart';
import 'package:server_box/data/store/tables.dart';

String _proxyTableShape() => '${(
  [
    for (final r in SqliteDb.instance.select('PRAGMA table_info(ssh_proxy);'))
      (r['name'], r['type'], r['notnull'], r['pk']),
  ],
  [
    for (final r in SqliteDb.instance.select('PRAGMA table_info(server);'))
      if (r['name'] == 'ssh_proxy_id') (r['name'], r['type'], r['notnull']),
  ],
  [
    for (final r in SqliteDb.instance.select('PRAGMA foreign_key_list(server);'))
      if (r['from'] == 'ssh_proxy_id')
        (r['table'], r['from'], r['to'], r['on_delete']),
  ],
)}';

Future<void> _v45() async {
  await createTables(SqliteDb.instance);
  final db = SqliteDb.instance;
  db.execute('PRAGMA foreign_keys = OFF;');
  db.execute('DROP INDEX IF EXISTS idx_server_ssh_proxy;');
  db.execute('ALTER TABLE server DROP COLUMN ssh_proxy_id;');
  db.execute('DROP TABLE ssh_proxy;');
  db.execute('PRAGMA foreign_keys = ON;');
}

void main() {
  setUp(() => SqliteDb.openInMemory());

  tearDown(() async {
    await closeTables();
    await SqliteDb.close();
  });

  test('is registered once, from 45, as the latest migration', () {
    expect(const SshProxyMigration().from, 45);
    expect(const SshProxyMigration().olderBuildsRead, isFalse);
    expect(kSchemaMigrations.whereType<SshProxyMigration>(), hasLength(1));
    expect(kSchemaMigrations.last.from, SchemaVersion.current - 1);
  });

  test('creates the same table and server column shape as a fresh database', () async {
    await createTables(SqliteDb.instance);
    final fresh = _proxyTableShape();
    await closeTables();
    await SqliteDb.close();
    SqliteDb.openInMemory();
    await _v45();

    await const SshProxyMigration().apply();
    // Idempotent re-run.
    await const SshProxyMigration().apply();

    expect(_proxyTableShape(), fresh);
    final indexes = SqliteDb.instance
        .select("SELECT name FROM sqlite_master WHERE type = 'index';")
        .map((r) => r['name'])
        .toSet();
    expect(indexes, contains('idx_server_ssh_proxy'));
  });

  test('allows storing proxies and linking servers after migration', () async {
    await _v45();
    await const SshProxyMigration().apply();

    final proxyStore = SshProxyStore();
    proxyStore.put(
      const SshProxy(
        id: 'p1',
        name: 'socks',
        type: SshProxyType.socks5,
        host: '127.0.0.1',
        port: 1080,
      ),
    );
    final serverStore = ServerStore();
    serverStore.put(
      const Spi(
        id: 's1',
        name: 'host',
        ssh: SshCredential(ip: '10.0.0.1', proxyId: 'p1'),
      ),
    );

    expect(serverStore.fetchOneRaw('s1')!.ssh!.proxyId, 'p1');
    expect(proxyStore.serversUsing('p1'), 1);
  });
}
