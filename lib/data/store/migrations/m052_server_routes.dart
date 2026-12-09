import 'dart:convert';

import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/core/ssh/host_keys.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/legacy_spi.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/monitor/monitor_http_credential.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart' as legacy;
import 'package:server_box/data/model/server/ssh_proxy.dart';
import 'package:server_box/data/model/server/system.dart';
import 'package:server_box/data/store/db.dart';
import 'package:server_box/data/store/pending_ref.dart';
import 'package:server_box/data/store/schema.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/setting.dart';
import 'package:sqlite3/sqlite3.dart';

/// Schema v52 -> v53: replaces every connection column on `server` (and
/// `server_jump`, `server_key`, `server_identity_file`, `ssh_proxy`,
/// `known_host`) with ordered `server_route` entries over shared/owned
/// `credential` and `node` tables (#2107).
///
/// - Deterministic BLAKE3 IDs via [RouteIds] & [LegacySpi.lift] guarantee two
///   devices upgrading independently converge on the same IDs.
/// - Writes unstamped at each source record's existing `(updated_at, rev)` so
///   upgrading never broadcasts synthetic edits over sync.
/// - Rewrites `sshKnownHostFingerprints` from `serverId::keyType` to
///   `nodeId::keyType` for every owned SSH node, reading only from the setting
///   (never the obsolete `known_host` table).
class ServerRoutesMigration extends SchemaMigration {
  const ServerRoutesMigration();

  static const appliedAt = 52;

  @override
  int get from => appliedAt;

  @override
  bool get olderBuildsRead => false;

  static const _tailscaleAccountCols = '''
  "updated_at" INTEGER NOT NULL DEFAULT 0,
  "rev" INTEGER NOT NULL DEFAULT 0,
  "id" TEXT NOT NULL,
  "name" TEXT NOT NULL,
  "control_url" TEXT NULL,
  "hostname" TEXT NULL,
  "auth_mode" TEXT NOT NULL DEFAULT 'interactive',
  "auth_key" TEXT NULL,
  "ephemeral" INTEGER NOT NULL DEFAULT 0 CHECK ("ephemeral" IN (0, 1)),
  "held" INTEGER NOT NULL DEFAULT 0 CHECK ("held" IN (0, 1)),
  PRIMARY KEY ("id")
''';

  static const _serverV53Cols = '''
  "updated_at" INTEGER NOT NULL DEFAULT 0,
  "rev" INTEGER NOT NULL DEFAULT 0,
  "id" TEXT NOT NULL,
  "name" TEXT NOT NULL,
  "auto_connect" INTEGER NOT NULL DEFAULT 1 CHECK ("auto_connect" IN (0, 1)),
  "system_type" TEXT NULL,
  "held" INTEGER NOT NULL DEFAULT 0 CHECK ("held" IN (0, 1)),
  "dial_mode" TEXT NULL,
  "ssh_file_transport" TEXT NULL,
  "ssh_mosh_enabled" INTEGER NOT NULL DEFAULT 0 CHECK ("ssh_mosh_enabled" IN (0, 1)),
  "ssh_mosh_port" TEXT NULL,
  "ssh_mosh_server_path" TEXT NULL,
  "ssh_mosh_prediction" TEXT NULL,
  "wol_mac" TEXT NULL,
  "wol_ip" TEXT NULL,
  "wol_pwd" TEXT NULL,
  "prefer_temp_dev" TEXT NULL,
  "temp_is_celsius" INTEGER NOT NULL DEFAULT 1 CHECK ("temp_is_celsius" IN (0, 1)),
  "logo_url" TEXT NULL,
  "net_dev" TEXT NULL,
  "script_dir" TEXT NULL,
  "geo_lat" REAL NULL,
  "geo_lon" REAL NULL,
  "disk_counts_network" INTEGER NOT NULL DEFAULT 0 CHECK ("disk_counts_network" IN (0, 1)),
  PRIMARY KEY ("id"),
  CHECK (dial_mode IS NULL OR dial_mode IN ('sequential', 'race'))
''';

  static const _credentialDdl = '''
CREATE TABLE IF NOT EXISTS "credential" (
  "updated_at" INTEGER NOT NULL DEFAULT 0,
  "rev" INTEGER NOT NULL DEFAULT 0,
  "id" TEXT NOT NULL,
  "kind" TEXT NOT NULL,
  "name" TEXT NULL,
  "owner_server_id" TEXT NULL REFERENCES server (id) ON DELETE CASCADE,
  "held" INTEGER NOT NULL DEFAULT 0 CHECK ("held" IN (0, 1)),
  "user" TEXT NULL,
  "pwd" TEXT NULL,
  "identity_agent" TEXT NULL,
  "forward_agent" INTEGER NOT NULL DEFAULT 0 CHECK ("forward_agent" IN (0, 1)),
  PRIMARY KEY ("id"),
  UNIQUE (id, kind),
  CHECK (kind IN ('ssh', 'monitor', 'proxy')),
  CHECK ((name IS NULL AND owner_server_id IS NOT NULL) OR (name IS NOT NULL AND owner_server_id IS NULL)),
  CHECK (kind != 'ssh' OR user IS NOT NULL),
  CHECK (kind != 'monitor' OR (user IS NULL AND identity_agent IS NULL AND forward_agent = 0)),
  CHECK (kind != 'proxy' OR (identity_agent IS NULL AND forward_agent = 0))
) WITHOUT ROWID;
''';

  static const _credentialKeyDdl = '''
CREATE TABLE IF NOT EXISTS "credential_key" (
  "credential_id" TEXT NOT NULL REFERENCES credential (id) ON DELETE CASCADE,
  "ord" INTEGER NOT NULL,
  "key_id" TEXT NOT NULL REFERENCES private_key (id) ON DELETE CASCADE,
  PRIMARY KEY ("credential_id", "ord")
) WITHOUT ROWID;
''';

  static const _credentialIdentityFileDdl = '''
CREATE TABLE IF NOT EXISTS "credential_identity_file" (
  "credential_id" TEXT NOT NULL REFERENCES credential (id) ON DELETE CASCADE,
  "ord" INTEGER NOT NULL,
  "path" TEXT NOT NULL,
  PRIMARY KEY ("credential_id", "ord")
) WITHOUT ROWID;
''';

  static const _nodeDdl = '''
CREATE TABLE IF NOT EXISTS "node" (
  "updated_at" INTEGER NOT NULL DEFAULT 0,
  "rev" INTEGER NOT NULL DEFAULT 0,
  "id" TEXT NOT NULL,
  "kind" TEXT NOT NULL,
  "name" TEXT NULL,
  "owner_server_id" TEXT NULL REFERENCES server (id) ON DELETE CASCADE,
  "held" INTEGER NOT NULL DEFAULT 0 CHECK ("held" IN (0, 1)),
  "via" TEXT NULL,
  "credential_id" TEXT NULL,
  "credential_kind" TEXT NULL,
  "account_id" TEXT NULL,
  "host" TEXT NULL,
  "port" INTEGER NULL,
  "legacy_algorithms" INTEGER NOT NULL DEFAULT 0 CHECK ("legacy_algorithms" IN (0, 1)),
  "control_path" TEXT NULL,
  "url" TEXT NULL,
  "cert_sha256" TEXT NULL,
  "allow_insecure" INTEGER NOT NULL DEFAULT 0 CHECK ("allow_insecure" IN (0, 1)),
  "proxy_type" TEXT NULL,
  "tailcat_address" TEXT NULL,
  "tailcat_derp_map_url" TEXT NULL,
  "command" TEXT NULL,
  PRIMARY KEY ("id"),
  FOREIGN KEY (via) REFERENCES node (id) ON DELETE NO ACTION DEFERRABLE INITIALLY DEFERRED,
  FOREIGN KEY (credential_id, credential_kind) REFERENCES credential (id, kind) ON DELETE NO ACTION DEFERRABLE INITIALLY DEFERRED,
  FOREIGN KEY (account_id) REFERENCES tailscale_account (id) ON DELETE NO ACTION DEFERRABLE INITIALLY DEFERRED,
  CHECK (kind IN ('ssh', 'monitor', 'proxy', 'tailscale', 'tailcat', 'command', 'local')),
  CHECK ((name IS NULL AND owner_server_id IS NOT NULL) OR (name IS NOT NULL AND owner_server_id IS NULL)),
  CHECK (port IS NULL OR port BETWEEN 1 AND 65535),
  CHECK (proxy_type IS NULL OR proxy_type IN ('socks5', 'http')),
  CHECK (kind != 'ssh' OR (host IS NOT NULL AND port BETWEEN 1 AND 65535 AND credential_id IS NOT NULL AND credential_kind = 'ssh' AND account_id IS NULL AND url IS NULL AND proxy_type IS NULL AND tailcat_address IS NULL AND command IS NULL)),
  CHECK (kind != 'monitor' OR (url IS NOT NULL AND credential_id IS NOT NULL AND credential_kind = 'monitor' AND account_id IS NULL AND host IS NULL AND port IS NULL AND proxy_type IS NULL AND tailcat_address IS NULL AND command IS NULL)),
  CHECK (kind != 'proxy' OR (proxy_type IN ('socks5', 'http') AND host IS NOT NULL AND port BETWEEN 1 AND 65535 AND ((credential_id IS NULL AND credential_kind IS NULL) OR (credential_id IS NOT NULL AND credential_kind = 'proxy')) AND account_id IS NULL AND url IS NULL AND tailcat_address IS NULL AND command IS NULL)),
  CHECK (kind != 'tailscale' OR (account_id IS NOT NULL AND via IS NULL AND credential_id IS NULL AND credential_kind IS NULL AND host IS NULL AND port IS NULL AND url IS NULL AND proxy_type IS NULL AND tailcat_address IS NULL AND command IS NULL)),
  CHECK (kind != 'tailcat' OR (tailcat_address IS NOT NULL AND via IS NULL AND credential_id IS NULL AND credential_kind IS NULL AND account_id IS NULL AND host IS NULL AND port IS NULL AND url IS NULL AND proxy_type IS NULL AND command IS NULL)),
  CHECK (kind != 'command' OR (command IS NOT NULL AND via IS NULL AND credential_id IS NULL AND credential_kind IS NULL AND account_id IS NULL AND host IS NULL AND port IS NULL AND url IS NULL AND proxy_type IS NULL AND tailcat_address IS NULL)),
  CHECK (kind != 'local' OR (via IS NULL AND credential_id IS NULL AND credential_kind IS NULL AND account_id IS NULL AND host IS NULL AND port IS NULL AND url IS NULL AND proxy_type IS NULL AND tailcat_address IS NULL AND command IS NULL))
) WITHOUT ROWID;
''';

  static const _serverRouteDdl = '''
CREATE TABLE IF NOT EXISTS "server_route" (
  "server_id" TEXT NOT NULL REFERENCES server (id) ON DELETE CASCADE,
  "ord" INTEGER NOT NULL,
  "node_id" TEXT NOT NULL,
  "enabled" INTEGER NOT NULL DEFAULT 1 CHECK ("enabled" IN (0, 1)),
  PRIMARY KEY ("server_id", "ord"),
  FOREIGN KEY (node_id) REFERENCES node (id) ON DELETE NO ACTION DEFERRABLE INITIALLY DEFERRED
) WITHOUT ROWID;
''';

  @override
  Future<void> apply() async {
    final db = SqliteDb.instance;
    final existingTables = {
      for (final row
          in db.select("SELECT name FROM sqlite_master WHERE type = 'table';"))
        row['name'] as String,
    };
    final serverCols = {
      for (final row in db.select('PRAGMA table_info(server);'))
        row['name'] as String,
    };

    // Idempotent guard: already on v53 schema (e.g. re-run or Hive import
    // directly into v53 tables). Still remap any legacy `serverId::keyType`
    // fingerprints onto the owned SSH nodes idempotently.
    if (SchemaVersion.routesInPlace(db)) {
      final sshNodeIdsByServerId = <String, List<String>>{};
      for (final row in db.select(
        'SELECT id, owner_server_id FROM node '
        "WHERE kind = 'ssh' AND owner_server_id IS NOT NULL;",
      )) {
        final sid = row['owner_server_id'] as String;
        (sshNodeIdsByServerId[sid] ??= []).add(row['id'] as String);
      }
      if (sshNodeIdsByServerId.isNotEmpty) {
        _remapKnownHostsSetting(db, sshNodeIdsByServerId);
        if (existingTables.contains('kv')) {
          final store = SettingStore.resolve();
          await store.init();
        }
      }
      return;
    }

    // 1. Read every v52 table into memory before altering schema.
    final proxyRows = existingTables.contains('ssh_proxy')
        ? db.select('SELECT * FROM ssh_proxy ORDER BY name;')
        : const <Row>[];
    final tailscaleRows = existingTables.contains('tailscale_account')
        ? db.select('SELECT * FROM tailscale_account ORDER BY name;')
        : const <Row>[];
    final serverRows = db.select('SELECT * FROM server;');
    final existingKeyIds = existingTables.contains('private_key')
        ? {
            for (final r in db.select('SELECT id FROM private_key;'))
              r['id'] as String,
          }
        : <String>{};

    final jumpsByServer = <String, List<String>>{};
    if (existingTables.contains('server_jump')) {
      for (final r in db.select(
        'SELECT server_id, jump_id FROM server_jump ORDER BY ord;',
      )) {
        (jumpsByServer[r['server_id'] as String] ??= []).add(
          r['jump_id'] as String,
        );
      }
    }
    final keysByServer = <String, List<String>>{};
    if (existingTables.contains('server_key')) {
      for (final r in db.select(
        'SELECT server_id, key_id FROM server_key ORDER BY ord;',
      )) {
        (keysByServer[r['server_id'] as String] ??= []).add(
          r['key_id'] as String,
        );
      }
    }
    final filesByServer = <String, List<String>>{};
    if (existingTables.contains('server_identity_file')) {
      for (final r in db.select(
        'SELECT server_id, path FROM server_identity_file ORDER BY ord;',
      )) {
        (filesByServer[r['server_id'] as String] ??= []).add(
          r['path'] as String,
        );
      }
    }

    final pendingProxies = _readLegacyPending(
      db,
      existingTables,
      ServerStore.pendingProxySyncPrefix,
      'proxyId',
    );
    final pendingSshTs = _readLegacyPending(
      db,
      existingTables,
      ServerStore.pendingSshTailscaleSyncPrefix,
      'accountId',
    );
    final pendingMonTs = _readLegacyPending(
      db,
      existingTables,
      ServerStore.pendingMonitorTailscaleSyncPrefix,
      'accountId',
    );

    final hasSyncRecord = existingTables.contains('sync_record');
    final hlcBySource = <(String, String), String>{};
    if (hasSyncRecord) {
      for (final r in db.select(
        "SELECT c, id, hlc FROM sync_record WHERE c IN ('server', 'ssh_proxy', 'tailscale_account');",
      )) {
        hlcBySource[(r['c'] as String, r['id'] as String)] = r['hlc'] as String;
      }
    }

    // 2. Lift shared proxies and Tailscale accounts.
    final sharedNodeNames = <String>{};
    String allocNodeName(String raw) {
      final base = raw.trim().isEmpty ? 'node' : raw.trim();
      if (sharedNodeNames.add(base)) return base;
      for (var n = 2; ; n++) {
        final cand = '$base ($n)';
        if (sharedNodeNames.add(cand)) return cand;
      }
    }

    final sharedCredNames = <(route.CredentialKind, String)>{};
    String allocCredName(route.CredentialKind kind, String raw) {
      final base = raw.trim().isEmpty ? kind.name : raw.trim();
      if (sharedCredNames.add((kind, base))) return base;
      for (var n = 2; ; n++) {
        final cand = '$base ($n)';
        if (sharedCredNames.add((kind, cand))) return cand;
      }
    }

    final rows = LegacyRouteRows();
    final proxyIds = <String>{};

    for (final r in proxyRows) {
      final proxy = SshProxy(
        id: r['id'] as String,
        name: r['name'] as String,
        type: SshProxyType.fromName(r['type']),
        host: r['host'] as String,
        port: r['port'] as int,
        user: r['user'] as String?,
        pwd: r['pwd'] as String?,
      );
      proxyIds.add(proxy.id);
      final updatedAt = r['updated_at'] as int? ?? 0;
      final rev = r['rev'] as int? ?? 0;
      final hlc = hlcBySource[('ssh_proxy', proxy.id)];
      final pair = LegacySpi.liftProxy(proxy);
      if (pair.credential case final cred?) {
        final namedCred = cred.copyWith(
          name: () => allocCredName(cred.kind, cred.name ?? proxy.name),
        );
        rows.add(namedCred, updatedAt: updatedAt, rev: rev, hlc: hlc);
      }
      final namedNode = pair.node.copyWith(
        name: () => allocNodeName(pair.node.name ?? proxy.name),
      );
      rows.add(namedNode, updatedAt: updatedAt, rev: rev, hlc: hlc);
    }

    final tailscaleNameById = <String, String>{};
    for (final r in tailscaleRows) {
      final accId = r['id'] as String;
      final accName = r['name'] as String;
      tailscaleNameById[accId] = accName;
      final updatedAt = r['updated_at'] as int? ?? 0;
      final rev = r['rev'] as int? ?? 0;
      final hlc = hlcBySource[('tailscale_account', accId)];
      final tsNode = LegacySpi.liftTailscaleAccount(
        accountId: accId,
        name: allocNodeName(accName),
      );
      rows.add(tsNode, updatedAt: updatedAt, rev: rev, hlc: hlc);
    }

    // 3. Reconstruct legacy Spi objects & topologically sort by jumpIds.
    final legacyById = <String, LegacyServerRow>{};
    final serverOrder = <String>[];
    for (final r in serverRows) {
      final id = r['id'] as String;
      serverOrder.add(id);
      final sshIp = r['ssh_ip'] as String?;
      final monitorAddr = r['monitor_addr'] as String?;
      final keyIds = keysByServer[id];
      final fallbackKeyId = r['ssh_key_id'] as String?;
      final resolvedKeys = (keyIds != null && keyIds.isNotEmpty)
          ? keyIds
          : (fallbackKeyId != null && fallbackKeyId.isNotEmpty
                ? [fallbackKeyId]
                : null);
      final tailcatAddr = serverCols.contains('ssh_tailcat_address')
          ? r['ssh_tailcat_address'] as String?
          : null;
      final hasSshRow =
          sshIp != null || (tailcatAddr != null && tailcatAddr.isNotEmpty);
      final spi = Spi(
        id: id,
        name: r['name'] as String,
        autoConnect: (r['auto_connect'] as int? ?? 1) == 1,
        customSystemType: SystemType.values.firstWhereOrNull(
          (e) => e.name == r['system_type'],
        ),
        ssh: !hasSshRow
            ? null
            : legacy.SshCredential(
                ip: sshIp ?? '',
                port: r['ssh_port'] as int? ?? 22,
                user: r['ssh_user'] as String? ?? 'root',
                pwd: r['ssh_pwd'] as String?,
                keyId: resolvedKeys?.firstOrNull,
                keyIds: resolvedKeys,
                identityFiles: filesByServer[id],
                alterUrl: r['ssh_alter_url'] as String?,
                proxyId: r['ssh_proxy_id'] as String?,
                tailscaleAccountId: serverCols.contains('ssh_tailscale_account_id')
                    ? r['ssh_tailscale_account_id'] as String?
                    : null,
                proxyCommand: r['ssh_proxy_command'] as String?,
                tailcatAddress: tailcatAddr,
                tailcatDerpMapUrl: serverCols.contains('ssh_tailcat_derp_map_url')
                    ? r['ssh_tailcat_derp_map_url'] as String?
                    : null,
                identityAgent: r['ssh_identity_agent'] as String?,
                forwardAgent: (r['ssh_forward_agent'] as int? ?? 0) == 1,
                controlPath: r['ssh_control_path'] as String?,
                fileTransport:
                    legacy.SshFileTransport.values.firstWhereOrNull(
                      (e) => e.name == r['ssh_file_transport'],
                    ) ??
                    legacy.SshFileTransport.sftp,
                allowLegacyAlgorithms:
                    (r['ssh_allow_legacy_algorithms'] as int? ?? 0) == 1,
                moshEnabled: (r['ssh_mosh_enabled'] as int? ?? 0) == 1,
                moshPort: r['ssh_mosh_port'] as String?,
                moshServerPath: r['ssh_mosh_server_path'] as String?,
                moshPrediction:
                    legacy.MoshPrediction.values.firstWhereOrNull(
                      (e) => e.name == r['ssh_mosh_prediction'],
                    ) ??
                    legacy.MoshPrediction.adaptive,
                jumpIds: jumpsByServer[id],
              ),
        monitorHttp: monitorAddr == null
            ? null
            : MonitorHttpCredential(
                addr: monitorAddr,
                fallbackAddr: r['monitor_fallback_addr'] as String?,
                pwd: r['monitor_pwd'] as String?,
                certSha256: r['monitor_cert_sha256'] as String?,
                allowInsecure: (r['monitor_allow_insecure'] as int? ?? 0) == 1,
                tailscaleAccountId:
                    serverCols.contains('monitor_tailscale_account_id')
                        ? r['monitor_tailscale_account_id'] as String?
                        : null,
              ),
        preferredTransport: ServerTransport.fromName(r['preferred_transport']),
        sshEnabled: (r['ssh_enabled'] as int? ?? 1) == 1,
        monitorEnabled: (r['monitor_enabled'] as int? ?? 1) == 1,
        local: (r['is_local'] as int? ?? 0) == 1,
      );
      legacyById[id] = (
        spi: spi,
        updatedAt: r['updated_at'] as int? ?? 0,
        rev: r['rev'] as int? ?? 0,
        hlc: hlcBySource[('server', id)],
      );
    }

    rows.liftServers(
      legacyById,
      order: serverOrder,
      jumpsByServer: jumpsByServer,
      proxyExists: proxyIds.contains,
      tailscaleAccountName: (accId) => tailscaleNameById[accId],
      pendingProxies: pendingProxies,
      pendingSshTailscale: pendingSshTs,
      pendingMonitorTailscale: pendingMonTs,
    );

    // 4. Execute schema rebuild & data copy inside a single transaction with
    //    foreign_keys OFF and legacy_alter_table ON.
    db.execute('PRAGMA foreign_keys = OFF;');
    db.execute('PRAGMA legacy_alter_table = ON;');
    try {
      db.execute('BEGIN;');
      try {
        // 4a. Rebuild `tailscale_account` with `held` column and no table-level
        //     UNIQUE(name) (replaced by partial unique index WHERE held = 0).
        db.execute('DROP TABLE IF EXISTS tailscale_account_m052;');
        db.execute(
          'CREATE TABLE tailscale_account_m052 ($_tailscaleAccountCols) WITHOUT ROWID;',
        );
        if (existingTables.contains('tailscale_account')) {
          db.execute(
            'INSERT INTO tailscale_account_m052 '
            '(updated_at, rev, id, name, control_url, hostname, auth_mode, auth_key, ephemeral, held) '
            'SELECT updated_at, rev, id, name, control_url, hostname, auth_mode, auth_key, ephemeral, 0 '
            'FROM tailscale_account;',
          );
          db.execute('DROP TABLE tailscale_account;');
        }
        db.execute(
          'ALTER TABLE tailscale_account_m052 RENAME TO tailscale_account;',
        );

        // 4b. Rebuild `server` into v53 layout (tolerating older test tables
        // that predate optional columns such as `ssh_mosh_*` or `disk_counts_network`).
        String colOr(String col, String fallback) =>
            serverCols.contains(col) ? col : fallback;
        db.execute('DROP TABLE IF EXISTS server_m052;');
        db.execute('CREATE TABLE server_m052 ($_serverV53Cols) WITHOUT ROWID;');
        db.execute(
          'INSERT INTO server_m052 ('
          '  updated_at, rev, id, name, auto_connect, system_type, held, dial_mode,'
          '  ssh_file_transport, ssh_mosh_enabled, ssh_mosh_port, ssh_mosh_server_path, ssh_mosh_prediction,'
          '  wol_mac, wol_ip, wol_pwd,'
          '  prefer_temp_dev, temp_is_celsius, logo_url, net_dev, script_dir,'
          '  geo_lat, geo_lon, disk_counts_network'
          ') '
          'SELECT '
          '  updated_at, rev, id, name, auto_connect, system_type, 0, NULL,'
          '  ${colOr('ssh_file_transport', 'NULL')}, '
          '  ${colOr('ssh_mosh_enabled', '0')}, '
          '  ${colOr('ssh_mosh_port', 'NULL')}, '
          '  ${colOr('ssh_mosh_server_path', 'NULL')}, '
          '  ${colOr('ssh_mosh_prediction', 'NULL')}, '
          '  wol_mac, wol_ip, wol_pwd,'
          '  prefer_temp_dev, temp_is_celsius, logo_url, net_dev, script_dir,'
          '  ${colOr('geo_lat', 'NULL')}, '
          '  ${colOr('geo_lon', 'NULL')}, '
          '  ${colOr('disk_counts_network', '0')} '
          'FROM server;',
        );
        db.execute('DROP TABLE server;');
        db.execute('ALTER TABLE server_m052 RENAME TO server;');

        // 4c. Create the five new tables.
        db.execute(_credentialDdl);
        db.execute(_credentialKeyDdl);
        db.execute(_credentialIdentityFileDdl);
        db.execute(_nodeDdl);
        db.execute(_serverRouteDdl);

        // 4d. Insert the lifted credentials, nodes, routes and pending refs.
        rows.insert(
          db,
          existingKeyIds: existingKeyIds,
          hasSyncRecord: hasSyncRecord,
        );

        // 4g. Drop legacy `pending_link:server_*`.
        if (existingTables.contains('sync_state')) {
          for (final prefix in const [
            ServerStore.pendingProxySyncPrefix,
            ServerStore.pendingSshTailscaleSyncPrefix,
            ServerStore.pendingMonitorTailscaleSyncPrefix,
          ]) {
            db.execute('DELETE FROM sync_state WHERE substr(k, 1, ?) = ?;', [
              prefix.length,
              prefix,
            ]);
          }
        }

        // 4h. Migrate `ssh_proxy` tombstones / sync_records to `node`, keeping
        //     explicit legacy-delete provenance for delayed pre-v53 server ops.
        if (existingTables.contains('tombstone')) {
          if (existingTables.contains('sync_state')) {
            for (final r in db.select(
              "SELECT row_id FROM tombstone WHERE tbl = 'ssh_proxy';",
            )) {
              final pid = r['row_id'] as String;
              if (!proxyIds.contains(pid)) {
                PendingRefs.markLegacyDeletedProxy(db, pid);
              }
            }
          }
          db.execute(
            "UPDATE OR IGNORE tombstone SET tbl = 'node' WHERE tbl = 'ssh_proxy';",
          );
          db.execute("DELETE FROM tombstone WHERE tbl = 'ssh_proxy';");
        }
        if (hasSyncRecord) {
          db.execute(
            "UPDATE OR IGNORE sync_record SET c = 'node' WHERE c = 'ssh_proxy';",
          );
          db.execute("DELETE FROM sync_record WHERE c = 'ssh_proxy';");
        }

        // 4i. Drop retired tables.
        for (final dropped in const [
          'server_jump',
          'server_key',
          'server_identity_file',
          'ssh_proxy',
          'known_host',
        ]) {
          db.execute('DROP TABLE IF EXISTS $dropped;');
        }

        // 4j. Remap `sshKnownHostFingerprints` in `kv` (`setting` store only,
        //     never `known_host`), unstamped.
        if (existingTables.contains('kv') &&
            rows.ownSshNodeIdsByServer.isNotEmpty) {
          _remapKnownHostsSetting(db, rows.ownSshNodeIdsByServer);
        }

        // 4k. Restore all v53 indexes.
        AppDb.restoreIndexes();

        db.execute('COMMIT;');
      } catch (_) {
        db.execute('ROLLBACK;');
        rethrow;
      }

      final broken = db.select('PRAGMA foreign_key_check;');
      if (broken.isNotEmpty) {
        Loggers.app.warning(
          'm052 left ${broken.length} foreign key violations: $broken',
        );
      }
    } finally {
      db.execute('PRAGMA legacy_alter_table = OFF;');
      db.execute('PRAGMA foreign_keys = ON;');
    }

    // Refresh in-memory SettingStore cache if already initialized.
    if (existingTables.contains('kv')) {
      final store = SettingStore.resolve();
      await store.init();
    }
  }

  static Map<String, String> _readLegacyPending(
    Database db,
    Set<String> tables,
    String prefix,
    String field,
  ) {
    if (!tables.contains('sync_state')) return const {};
    final out = <String, String>{};
    for (final row in db.select(
      'SELECT k, v FROM sync_state WHERE substr(k, 1, ?) = ?;',
      [prefix.length, prefix],
    )) {
      final key = row['k'] as String;
      final serverId = key.substring(prefix.length);
      try {
        final decoded = jsonDecode(row['v'] as String);
        if (decoded is Map) {
          final val = decoded[field];
          if (val is String && val.isNotEmpty) out[serverId] = val;
        }
      } catch (_) {}
    }
    return out;
  }

  static void _remapKnownHostsSetting(
    Database db,
    Map<String, List<String>> ownSshNodeIdsByServer,
  ) {
    final rows = db.select(
      "SELECT value FROM kv WHERE store = 'setting' AND key = 'sshKnownHostFingerprints';",
    );
    if (rows.isEmpty) return;
    Object? decoded;
    try {
      decoded = jsonDecode(rows.single['value'] as String);
    } catch (e) {
      Loggers.app.warning('m052: sshKnownHostFingerprints unreadable', e);
      return;
    }
    if (decoded is! Map) return;
    final known = <String, String>{
      for (final e in decoded.entries)
        if (e.key is String && e.value is String)
          e.key as String: e.value as String,
    };
    final remapped = remapHostKeys(
      known: known,
      homes: ownSshNodeIdsByServer,
    );
    db.execute(
      "UPDATE kv SET value = ? WHERE store = 'setting' AND key = 'sshKnownHostFingerprints';",
      [jsonEncode(remapped)],
    );
    SqliteStore.invalidateAllCaches();
  }
}

/// A v52 server as m052 and m004's Hive path read it, with the stamp it keeps.
typedef LegacyServerRow = ({Spi spi, int updatedAt, int rev, String? hlc});

/// The rows lifting v52 servers writes (#2107): credentials, nodes, routes and
/// pending references, each object stamped as the record it came from.
///
/// Shared by [ServerRoutesMigration] and `KvToTablesMigration`'s Hive path
/// (TODO: that use goes with `HiveImport`).
final class LegacyRouteRows {
  final _creds = <({route.Credential cred, int updatedAt, int rev, String? hlc})>[];
  final _nodes = <({Node node, int updatedAt, int rev, String? hlc})>[];
  final _routesByServer = <String, List<ServerRoute>>{};
  final _pendingViaRefs = <PendingViaRef>[];
  final _pendingJumpRefs = <PendingJumpRef>[];
  final _pendingTailscaleNodes = <String, TailscaleNode>{};

  /// Each lifted server's own SSH nodes, where its host keys go.
  final ownSshNodeIdsByServer = <String, List<String>>{};

  /// Adds a credential or node lifted outside a server (a shared proxy or
  /// Tailscale account).
  void add(
    Object item, {
    required int updatedAt,
    required int rev,
    String? hlc,
  }) {
    switch (item) {
      case final route.Credential cred:
        _creds.add((cred: cred, updatedAt: updatedAt, rev: rev, hlc: hlc));
      case final Node node:
        _nodes.add((node: node, updatedAt: updatedAt, rev: rev, hlc: hlc));
      default:
        throw ArgumentError.value(item, 'item');
    }
  }

  /// Lifts [servers], each jump server before the servers going through it;
  /// a jump not among them is asked of [storedJumpNodes].
  void liftServers(
    Map<String, LegacyServerRow> servers, {
    required List<String> order,
    required Map<String, List<String>> jumpsByServer,
    bool Function(String proxyId)? proxyExists,
    String? Function(String accountId)? tailscaleAccountName,
    List<String> Function(String jumpId)? storedJumpNodes,
    Map<String, String> pendingProxies = const {},
    Map<String, String> pendingSshTailscale = const {},
    Map<String, String> pendingMonitorTailscale = const {},
  }) {
    final dialable = <String, List<String>>{};
    for (final sid in _topologicalSort(order, jumpsByServer)) {
      final entry = servers[sid];
      if (entry == null) continue;
      final lifted = LegacySpi.lift(
        entry.spi,
        resolveJumpNodes: (jumpId) {
          // Do not resolve cyclic jump edges (jumpId -> ... -> sid): they must
          // stay blocked instead of letting DFS order turn one side direct.
          if (_reaches(jumpId, sid, jumpsByServer)) return const [];
          return dialable[jumpId] ?? storedJumpNodes?.call(jumpId) ?? const [];
        },
        proxyExists: proxyExists,
        tailscaleAccountName: tailscaleAccountName,
        pendingProxyId: pendingProxies[sid],
        pendingSshTailscaleId: pendingSshTailscale[sid],
        pendingMonitorTailscaleId: pendingMonitorTailscale[sid],
      );
      for (final c in lifted.credentials) {
        add(c, updatedAt: entry.updatedAt, rev: entry.rev, hlc: entry.hlc);
      }
      for (final n in lifted.nodes) {
        add(n, updatedAt: entry.updatedAt, rev: entry.rev, hlc: entry.hlc);
      }
      _routesByServer[sid] = lifted.spi.routes;
      ownSshNodeIdsByServer[sid] = lifted.ownSshNodeIds;
      _pendingViaRefs.addAll(lifted.pendingViaRefs);
      _pendingJumpRefs.addAll(lifted.pendingJumpRefs);
      for (final pts in lifted.pendingTailscaleNodes) {
        _pendingTailscaleNodes[pts.id] = pts;
      }
      dialable[sid] = lifted.dialableSshNodeIds;
    }
  }

  /// Writes every row: credentials, then nodes (their `via` once all exist),
  /// then routes and pending references. Keys naming no private key in
  /// [existingKeyIds] are dropped.
  void insert(
    Database db, {
    required Set<String> existingKeyIds,
    required bool hasSyncRecord,
  }) {
    for (final entry in _creds) {
      _insertCredential(
        db,
        entry.cred,
        updatedAt: entry.updatedAt,
        rev: entry.rev,
        existingKeyIds: existingKeyIds,
      );
      if (hasSyncRecord && entry.hlc != null) {
        db.execute(
          'INSERT OR IGNORE INTO sync_record (c, id, hlc) VALUES (?, ?, ?);',
          ['credential', entry.cred.id, entry.hlc],
        );
      }
    }
    for (final entry in _nodes) {
      _insertNode(db, entry.node, updatedAt: entry.updatedAt, rev: entry.rev);
      if (hasSyncRecord && entry.hlc != null) {
        db.execute(
          'INSERT OR IGNORE INTO sync_record (c, id, hlc) VALUES (?, ?, ?);',
          ['node', entry.node.id, entry.hlc],
        );
      }
    }
    for (final entry in _nodes) {
      if (entry.node.via case final viaId?) {
        db.execute('UPDATE node SET via = ? WHERE id = ?;', [
          viaId,
          entry.node.id,
        ]);
      }
    }
    for (final MapEntry(key: serverId, value: routes)
        in _routesByServer.entries) {
      for (var i = 0; i < routes.length; i++) {
        db.execute(
          'INSERT OR IGNORE INTO server_route (server_id, ord, node_id, enabled) '
          'VALUES (?, ?, ?, ?);',
          [serverId, i, routes[i].nodeId, routes[i].enabled ? 1 : 0],
        );
      }
    }
    for (final pts in _pendingTailscaleNodes.values) {
      PendingRefs.setPendingNode(db, pts.id, pts.toJson());
    }
    for (final pvr in _pendingViaRefs) {
      PendingRefs.setNodeVia(db, pvr.nodeId, pvr.targetNodeId);
    }
    for (final pjr in _pendingJumpRefs) {
      PendingRefs.setNodeJump(db, pjr.nodeId, pjr.jumpServerIds);
    }
  }

  static List<String> _topologicalSort(
    List<String> servers,
    Map<String, List<String>> jumpsByServer,
  ) {
    final serverSet = servers.toSet();
    final visited = <String>{};
    final visiting = <String>{};
    final order = <String>[];

    void dfs(String id) {
      if (visited.contains(id) || visiting.contains(id)) return;
      visiting.add(id);
      for (final jumpId in jumpsByServer[id] ?? const <String>[]) {
        if (serverSet.contains(jumpId)) dfs(jumpId);
      }
      visiting.remove(id);
      visited.add(id);
      order.add(id);
    }

    for (final id in servers) {
      dfs(id);
    }
    return order;
  }

  /// Whether [target] is reachable from [start] along [jumpsByServer].
  static bool _reaches(
    String start,
    String target,
    Map<String, List<String>> jumpsByServer,
  ) {
    if (start == target) return true;
    final seen = <String>{start};
    final stack = <String>[start];
    while (stack.isNotEmpty) {
      final cur = stack.removeLast();
      for (final next in jumpsByServer[cur] ?? const <String>[]) {
        if (next == target) return true;
        if (seen.add(next)) stack.add(next);
      }
    }
    return false;
  }

  static void _insertCredential(
    Database db,
    route.Credential cred, {
    required int updatedAt,
    required int rev,
    required Set<String> existingKeyIds,
  }) {
    final String? user;
    final String? pwd;
    final String? identityAgent;
    final int forwardAgent;
    switch (cred) {
      case route.SshCredential():
        user = cred.user;
        pwd = cred.pwd;
        identityAgent = cred.identityAgent;
        forwardAgent = cred.forwardAgent ? 1 : 0;
      case route.MonitorCredential():
        user = null;
        pwd = cred.pwd;
        identityAgent = null;
        forwardAgent = 0;
      case route.ProxyCredential():
        user = cred.user;
        pwd = cred.pwd;
        identityAgent = null;
        forwardAgent = 0;
    }

    db.execute(
      'INSERT OR IGNORE INTO credential '
      '(updated_at, rev, id, kind, name, owner_server_id, held, user, pwd, identity_agent, forward_agent) '
      'VALUES (?, ?, ?, ?, ?, ?, 0, ?, ?, ?, ?);',
      [
        updatedAt,
        rev,
        cred.id,
        cred.kind.name,
        cred.name,
        cred.ownerServerId,
        user,
        pwd,
        identityAgent,
        forwardAgent,
      ],
    );

    if (cred is route.SshCredential) {
      var ord = 0;
      for (final keyId in cred.keyIds) {
        if (!existingKeyIds.contains(keyId)) continue;
        db.execute(
          'INSERT OR IGNORE INTO credential_key (credential_id, ord, key_id) '
          'VALUES (?, ?, ?);',
          [cred.id, ord++, keyId],
        );
      }
      var fOrd = 0;
      for (final path in cred.identityFiles) {
        if (path.isEmpty) continue;
        db.execute(
          'INSERT OR IGNORE INTO credential_identity_file (credential_id, ord, path) '
          'VALUES (?, ?, ?);',
          [cred.id, fOrd++, path],
        );
      }
    }
  }

  static void _insertNode(
    Database db,
    Node node, {
    required int updatedAt,
    required int rev,
  }) {
    String? host;
    int? port;
    var legacyAlgorithms = 0;
    String? controlPath;
    String? url;
    String? certSha256;
    var allowInsecure = 0;
    String? proxyType;
    String? tailcatAddress;
    String? tailcatDerpMapUrl;
    String? command;

    switch (node) {
      case SshNode():
        host = node.host;
        port = node.port;
        legacyAlgorithms = node.legacyAlgorithms ? 1 : 0;
        controlPath = node.controlPath;
      case MonitorNode():
        url = node.url.toString();
        certSha256 = node.certSha256;
        allowInsecure = node.allowInsecure ? 1 : 0;
      case ProxyNode():
        proxyType = node.type.name;
        host = node.host;
        port = node.port;
      case TailscaleNode():
        break;
      case TailcatNode():
        tailcatAddress = node.address;
        tailcatDerpMapUrl = node.derpMapUrl;
      case CommandNode():
        command = node.command;
      case LocalNode():
        break;
    }

    db.execute(
      'INSERT OR IGNORE INTO node '
      '(updated_at, rev, id, kind, name, owner_server_id, held, via, '
      ' credential_id, credential_kind, account_id, '
      ' host, port, legacy_algorithms, control_path, '
      ' url, cert_sha256, allow_insecure, '
      ' proxy_type, tailcat_address, tailcat_derp_map_url, command) '
      'VALUES (?, ?, ?, ?, ?, ?, 0, NULL, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);',
      [
        updatedAt,
        rev,
        node.id,
        node.kind.name,
        node.name,
        node.ownerServerId,
        node.credentialId,
        node.credentialKind?.name,
        node.accountId,
        host,
        port,
        legacyAlgorithms,
        controlPath,
        url,
        certSha256,
        allowInsecure,
        proxyType,
        tailcatAddress,
        tailcatDerpMapUrl,
        command,
      ],
    );
  }

}
