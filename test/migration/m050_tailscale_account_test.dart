import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/server/monitor/monitor_http_credential.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/store/migrations/all.dart';
import 'package:server_box/data/store/migrations/m050_tailscale_account.dart';
import 'package:server_box/data/store/schema.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/tables.dart';
import 'package:server_box/data/store/tailscale_account.dart';

String _tailscaleSchemaShape() => '${(
  [
    for (final r
        in SqliteDb.instance.select('PRAGMA table_info(tailscale_account);'))
      (r['name'], r['type'], r['notnull'], r['pk']),
  ],
  [
    for (final r in SqliteDb.instance.select('PRAGMA table_info(server);'))
      if (r['name'] == 'ssh_tailscale_account_id' ||
          r['name'] == 'monitor_tailscale_account_id')
        (r['name'], r['type'], r['notnull']),
  ],
  [
    for (final r in SqliteDb.instance.select('PRAGMA foreign_key_list(server);'))
      if (r['from'] == 'ssh_tailscale_account_id' ||
          r['from'] == 'monitor_tailscale_account_id')
        (r['table'], r['from'], r['to'], r['on_delete']),
  ],
)}';

Future<void> _v50() async {
  await createTables(SqliteDb.instance);
  final db = SqliteDb.instance;
  db.execute('PRAGMA foreign_keys = OFF;');
  db.execute('DROP INDEX IF EXISTS idx_server_ssh_tailscale;');
  db.execute('DROP INDEX IF EXISTS idx_server_monitor_tailscale;');
  db.execute('ALTER TABLE server DROP COLUMN ssh_tailscale_account_id;');
  db.execute('ALTER TABLE server DROP COLUMN monitor_tailscale_account_id;');
  db.execute('DROP TABLE tailscale_account;');
  db.execute('PRAGMA foreign_keys = ON;');
}

void main() {
  setUp(() => SqliteDb.openInMemory());

  tearDown(() async {
    await closeTables();
    await SqliteDb.close();
  });

  test('is registered once, from 50, as the latest migration', () {
    expect(const TailscaleAccountMigration().from, 50);
    expect(const TailscaleAccountMigration().olderBuildsRead, isFalse);
    expect(
      kSchemaMigrations.whereType<TailscaleAccountMigration>(),
      hasLength(1),
    );
    expect(kSchemaMigrations.last.from, SchemaVersion.current - 1);
  });

  test('creates the same table and server column shape as a fresh database', () async {
    await createTables(SqliteDb.instance);
    final fresh = _tailscaleSchemaShape();
    await closeTables();
    await SqliteDb.close();
    SqliteDb.openInMemory();
    await _v50();

    await const TailscaleAccountMigration().apply();
    // Idempotent re-run.
    await const TailscaleAccountMigration().apply();

    expect(_tailscaleSchemaShape(), fresh);
    final indexes = SqliteDb.instance
        .select("SELECT name FROM sqlite_master WHERE type = 'index';")
        .map((r) => r['name'])
        .toSet();
    expect(indexes, contains('idx_server_ssh_tailscale'));
    expect(indexes, contains('idx_server_monitor_tailscale'));
  });

  test('preserves existing servers and supports SSH and Monitor Tailscale links', () async {
    await _v50();
    final db = SqliteDb.instance;
    db.execute(
      'INSERT INTO server (id, name, ssh_ip, ssh_port, ssh_user) '
      "VALUES ('legacy', 'Legacy Host', '10.0.0.10', 22, 'root');",
    );

    await const TailscaleAccountMigration().apply();

    final accountStore = TailscaleAccountStore();
    const acc = TailscaleAccount(
      id: 'ts1',
      name: 'Personal',
      controlUrl: 'https://headscale.example.com',
      hostname: 'laptop',
      authMode: TailscaleAuthMode.authKey,
      authKey: 'tskey-auth-secret',
      ephemeral: true,
    );
    accountStore.put(acc);

    final serverStore = ServerStore();
    serverStore.put(
      const Spi(
        id: 's1',
        name: 'Tailnet Host',
        ssh: SshCredential(ip: '100.64.0.10', tailscaleAccountId: 'ts1'),
        monitorHttp: MonitorHttpCredential(
          addr: 'https://100.64.0.10:3770',
          tailscaleAccountId: 'ts1',
        ),
      ),
    );

    final loaded = serverStore.fetchOneRaw('s1')!;
    expect(loaded.ssh?.tailscaleAccountId, 'ts1');
    expect(loaded.monitorHttp?.tailscaleAccountId, 'ts1');
    expect(serverStore.fetchOneRaw('legacy')?.ssh?.ip, '10.0.0.10');
    expect(accountStore.serversUsing('ts1'), 1);

    // Deleting the account clears both foreign keys via ON DELETE SET NULL.
    accountStore.deleteById('ts1');
    serverStore.invalidate();
    final afterDelete = serverStore.fetchOneRaw('s1')!;
    expect(afterDelete.ssh?.tailscaleAccountId, isNull);
    expect(afterDelete.monitorHttp?.tailscaleAccountId, isNull);
  });
}
