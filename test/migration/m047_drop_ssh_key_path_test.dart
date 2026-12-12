import 'dart:convert';
import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/data/store/credential.dart';
import 'package:server_box/data/store/migrations/all.dart';
import 'package:server_box/data/store/migrations/m004_kv_to_tables.dart';
import 'package:server_box/data/store/migrations/m034_identity_files.dart';
import 'package:server_box/data/store/migrations/m047_drop_ssh_key_path.dart';
import 'package:server_box/data/store/migrations/m050_tailscale_account.dart';
import 'package:server_box/data/store/migrations/m051_ssh_tailcat.dart';
import 'package:server_box/data/store/migrations/m052_server_routes.dart';
import 'package:server_box/data/store/node.dart';
import 'package:server_box/data/store/schema.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/tables.dart';

import '../helpers/server_ddl.dart';

Map<String, (String, bool, Object?)> _serverColumns() => {
  for (final row in SqliteDb.instance.select('PRAGMA table_info(server);'))
    row['name'] as String: (
      row['type'] as String,
      (row['notnull'] as int) == 1,
      row['dflt_value'],
    ),
};

Future<void> _createV47Server() async {
  await createTables(SqliteDb.instance);
  createV52LegacyTables();
  replaceServerTable(
    File('test/fixtures/schema/server_v47.sql').readAsStringSync(),
  );
}

void main() {
  setUp(() => SqliteDb.openInMemory());

  tearDown(() async {
    await closeTables();
    await SqliteDb.close();
  });

  test('is registered once at v47 and olderBuildsRead is false', () {
    expect(const DropSshKeyPathMigration().from, 47);
    expect(const DropSshKeyPathMigration().olderBuildsRead, isFalse);
    expect(kSchemaMigrations.whereType<DropSshKeyPathMigration>(), hasLength(1));
    expect(kSchemaMigrations.last.from, SchemaVersion.current - 1);
  });

  test('drops ssh_key_path and matches the fresh table shape', () async {
    await createTables(SqliteDb.instance);
    final fresh = _serverColumns();
    expect(fresh.containsKey('ssh_key_path'), isFalse);

    await closeTables();
    await SqliteDb.close();
    SqliteDb.openInMemory();
    await _createV47Server();
    expect(_serverColumns().containsKey('ssh_key_path'), isTrue);

    await const DropSshKeyPathMigration().apply();
    // Idempotent re-run.
    await const DropSshKeyPathMigration().apply();
    await const TailscaleAccountMigration().apply();
    await const SshTailcatMigration().apply();
    await const ServerRoutesMigration().apply();

    expect(_serverColumns(), fresh);
  });

  test('preserves existing server rows and identity files', () async {
    await _createV47Server();
    SqliteDb.instance.execute(
      'INSERT INTO server (id, name, ssh_ip, ssh_port, ssh_user, ssh_key_path) '
      "VALUES ('s1', 'host', '10.0.0.1', 22, 'root', NULL);",
    );
    SqliteDb.instance.execute(
      "INSERT INTO server_identity_file VALUES ('s1', 0, '~/.ssh/id_ed25519');",
    );

    await const DropSshKeyPathMigration().apply();
    await const TailscaleAccountMigration().apply();
    await const SshTailcatMigration().apply();
    await const ServerRoutesMigration().apply();

    final loaded = ServerStore().fetchOneRaw('s1')!;
    final nodes = {for (final n in NodeStore().fetch()) n.id: n};
    final creds = {for (final c in CredentialStore().fetch()) c.id: c};
    expect(loaded.name, 'host');
    expect(
      SpiRouteQuery.primarySshNodeOf(loaded, nodesById: nodes)!.host,
      '10.0.0.1',
    );
    expect(
      SpiRouteQuery.primarySshCredentialOf(
        loaded,
        nodesById: nodes,
        credentialsById: creds,
      )!.identityFiles,
      ['~/.ssh/id_ed25519'],
    );
  });

  test(
    'moves remaining ssh_key_path values to server_identity_file before dropping',
    () async {
      await _createV47Server();
      SqliteDb.instance.execute(
        'INSERT INTO server (id, name, ssh_ip, ssh_port, ssh_user, ssh_key_path) '
        "VALUES ('s-single', 'single', '10.0.0.1', 22, 'root', '~/.ssh/id_rsa');",
      );
      final encodedMulti =
          '${IdentityFilesMigration.legacyPrefix}'
          '${jsonEncode(['~/.ssh/a', '~/.ssh/b'])}';
      SqliteDb.instance.execute(
        'INSERT INTO server (id, name, ssh_ip, ssh_port, ssh_user, ssh_key_path) '
        "VALUES ('s-multi', 'multi', '10.0.0.2', 22, 'root', ?);",
        [encodedMulti],
      );

      await const DropSshKeyPathMigration().apply();
      await const TailscaleAccountMigration().apply();
    await const SshTailcatMigration().apply();
    await const ServerRoutesMigration().apply();

      expect(_serverColumns().containsKey('ssh_key_path'), isFalse);
      final nodes = {for (final n in NodeStore().fetch()) n.id: n};
      final creds = {for (final c in CredentialStore().fetch()) c.id: c};
      final serverStore = ServerStore();
      expect(
        SpiRouteQuery.primarySshCredentialOf(
          serverStore.fetchOneRaw('s-single')!,
          nodesById: nodes,
          credentialsById: creds,
        )!.identityFiles,
        ['~/.ssh/id_rsa'],
      );
      expect(
        SpiRouteQuery.primarySshCredentialOf(
          serverStore.fetchOneRaw('s-multi')!,
          nodesById: nodes,
          credentialsById: creds,
        )!.identityFiles,
        ['~/.ssh/a', '~/.ssh/b'],
      );
    },
  );

  test(
    'interrupted migration resumed with late Hive server preserves identity file path',
    () async {
      await _createV47Server();
      // Simulate a v47 database resuming a late Hive box import into `kv`
      // after m034 has already run and before m047 drops `ssh_key_path`.
      SqliteDb.instance.execute(
        'INSERT INTO kv (store, key, value, updated_at) VALUES (?, ?, ?, ?);',
        [
          'server',
          'late-srv',
          jsonEncode({
            'id': 'late-srv',
            'name': 'late-host',
            'ssh': {
              'ip': '10.0.0.9',
              'port': 22,
              'user': 'root',
              'pubKeyId': '~/.ssh/late_id_ed25519',
            },
          }),
          1000,
        ],
      );

      await const KvToTablesMigration().apply();
      await const DropSshKeyPathMigration().apply();
      await const TailscaleAccountMigration().apply();
    await const SshTailcatMigration().apply();
    await const ServerRoutesMigration().apply();

      expect(_serverColumns().containsKey('ssh_key_path'), isFalse);
      final loaded = ServerStore().fetchOneRaw('late-srv');
      expect(loaded, isNotNull);
      expect(
        SpiRouteQuery.primarySshCredentialOf(
          loaded!,
          nodesById: {for (final n in NodeStore().fetch()) n.id: n},
          credentialsById: {for (final c in CredentialStore().fetch()) c.id: c},
        )!.identityFiles,
        ['~/.ssh/late_id_ed25519'],
      );
    },
  );
}
