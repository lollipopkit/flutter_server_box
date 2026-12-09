import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';

/// `server` as today's Drift creates it.
String freshServerDdl() =>
    SqliteDb.instance
            .select("SELECT sql FROM sqlite_master WHERE name = 'server';")
            .single['sql']
        as String;

/// The three PVE columns m030 moved out, as Drift declared them from v4 to v30.
const pveServerColumns =
    '"pve_addr" TEXT NULL, '
    '"pve_ignore_cert" INTEGER NOT NULL DEFAULT 0 '
    'CHECK ("pve_ignore_cert" IN (0, 1)), '
    '"pve_pwd" TEXT NULL, ';

/// `server` as a fresh install created it at v29 and v30: today's table with
/// the PVE columns m030 dropped put back where they stood, before
/// `prefer_temp_dev`.
///
/// Derived rather than copied so the rest of the table follows today's, with
/// the anchor asserted to have been found — a change that moves it fails here
/// rather than producing a shape that never existed.
String serverDdlBeforePveTable(String fresh) {
  const anchor = '"prefer_temp_dev" TEXT NULL, ';
  expect(fresh, contains(anchor));
  expect(fresh, isNot(contains('"pve_addr"')));
  return serverDdlBeforeDiskCountsNetwork(
    fresh,
  ).replaceFirst(anchor, '$pveServerColumns$anchor');
}

/// The column m032 added, as Drift declares it: last, where `ADD COLUMN` puts
/// it too.
const diskCountsNetworkColumn =
    ', "disk_counts_network" INTEGER NOT NULL DEFAULT 0 '
    'CHECK ("disk_counts_network" IN (0, 1))';

/// `server` as it was before v33: the v35 table less `disk_counts_network`,
/// asserted to have been found.
String serverDdlBeforeDiskCountsNetwork(String fresh) {
  expect(fresh, contains(diskCountsNetworkColumn));
  return serverDdlBeforeMonitorCertPin(
    fresh,
  ).replaceFirst(diskCountsNetworkColumn, '');
}

/// `monitor_ignore_cert` as Drift declared it from v4 to v35.
const monitorIgnoreCertColumn =
    '"monitor_ignore_cert" INTEGER NULL CHECK ("monitor_ignore_cert" IN (0, 1)), ';

/// `server` as it was at v35: today's table with `monitor_ignore_cert` where
/// m035 put `monitor_cert_sha256`, the anchor asserted to have been found.
String serverDdlBeforeMonitorCertPin(String fresh) {
  const anchor = '"monitor_cert_sha256" TEXT NULL, ';
  final before = serverDdlBeforeIdentityAgent(fresh);
  expect(before, contains(anchor));
  return before.replaceFirst(anchor, monitorIgnoreCertColumn);
}

/// The column m039 added: last, where `ADD COLUMN` puts it too.
const identityAgentColumn = ', "ssh_identity_agent" TEXT NULL';

/// `server` as it was before v40, asserted to have been found.
String serverDdlBeforeIdentityAgent(String fresh) {
  final before = serverDdlBeforeForwardAgent(fresh);
  expect(before, contains(identityAgentColumn));
  return before.replaceFirst(identityAgentColumn, '');
}

/// The column m040 added: last, where `ADD COLUMN` puts it too.
const forwardAgentColumn =
    ', "ssh_forward_agent" INTEGER NOT NULL DEFAULT 0 '
    'CHECK ("ssh_forward_agent" IN (0, 1))';

/// `server` as it was before v41, asserted to have been found.
String serverDdlBeforeForwardAgent(String fresh) {
  final before = serverDdlBeforeControlPath(fresh);
  expect(before, contains(forwardAgentColumn));
  return before.replaceFirst(forwardAgentColumn, '');
}

/// The column m041 added: last, where `ADD COLUMN` puts it too.
const controlPathColumn = ', "ssh_control_path" TEXT NULL';

/// `server` as it was before v42, asserted to have been found.
String serverDdlBeforeControlPath(String fresh) {
  final before = serverDdlBeforeMonitorFallback(fresh);
  expect(before, contains(controlPathColumn));
  return before.replaceFirst(controlPathColumn, '');
}

/// The three BMC columns m043 moved out, as Drift declared them from v6 to v43.
const bmcServerColumns =
    '"bmc_addr" TEXT NULL, '
    '"bmc_cert_sha256" TEXT NULL, '
    '"bmc_cred_id" TEXT NULL REFERENCES bmc_credential (id) ON DELETE SET NULL, ';

/// The two columns m051 added: last, where `ADD COLUMN` puts them too.
const sshTailcatColumns =
    ', "ssh_tailcat_address" TEXT NULL, "ssh_tailcat_derp_map_url" TEXT NULL';

/// Frozen `server` DDL as Drift created it at schema v52 (right before m052
/// replaced connection columns with `server_route` / `node` / `credential`).
const v52ServerDdl =
    'CREATE TABLE "server" ('
    '"updated_at" INTEGER NOT NULL DEFAULT 0, '
    '"rev" INTEGER NOT NULL DEFAULT 0, '
    '"id" TEXT NOT NULL, '
    '"name" TEXT NOT NULL, '
    '"auto_connect" INTEGER NOT NULL DEFAULT 1 CHECK ("auto_connect" IN (0, 1)), '
    '"system_type" TEXT NULL, '
    '"ssh_ip" TEXT NULL, '
    '"ssh_port" INTEGER NULL, '
    '"ssh_user" TEXT NULL, '
    '"ssh_pwd" TEXT NULL, '
    '"ssh_key_id" TEXT NULL REFERENCES private_key (id) ON DELETE SET NULL, '
    '"ssh_alter_url" TEXT NULL, '
    '"ssh_proxy_command" TEXT NULL, '
    '"ssh_file_transport" TEXT NULL, '
    '"ssh_allow_legacy_algorithms" INTEGER NOT NULL DEFAULT 0 CHECK ("ssh_allow_legacy_algorithms" IN (0, 1)), '
    '"preferred_transport" TEXT NULL, '
    '"ssh_enabled" INTEGER NOT NULL DEFAULT 1 CHECK ("ssh_enabled" IN (0, 1)), '
    '"monitor_enabled" INTEGER NOT NULL DEFAULT 1 CHECK ("monitor_enabled" IN (0, 1)), '
    '"is_local" INTEGER NOT NULL DEFAULT 0 CHECK ("is_local" IN (0, 1)), '
    '"monitor_addr" TEXT NULL, '
    '"monitor_user" TEXT NULL, '
    '"monitor_pwd" TEXT NULL, '
    '"monitor_cert_sha256" TEXT NULL, '
    '"monitor_allow_insecure" INTEGER NULL CHECK ("monitor_allow_insecure" IN (0, 1)), '
    '"wol_mac" TEXT NULL, '
    '"wol_ip" TEXT NULL, '
    '"wol_pwd" TEXT NULL, '
    '"prefer_temp_dev" TEXT NULL, '
    '"temp_is_celsius" INTEGER NOT NULL DEFAULT 1 CHECK ("temp_is_celsius" IN (0, 1)), '
    '"logo_url" TEXT NULL, '
    '"net_dev" TEXT NULL, '
    '"script_dir" TEXT NULL, '
    '"geo_lat" REAL NULL, '
    '"geo_lon" REAL NULL, '
    '"disk_counts_network" INTEGER NOT NULL DEFAULT 0 CHECK ("disk_counts_network" IN (0, 1)), '
    '"ssh_identity_agent" TEXT NULL, '
    '"ssh_forward_agent" INTEGER NOT NULL DEFAULT 0 CHECK ("ssh_forward_agent" IN (0, 1)), '
    '"ssh_control_path" TEXT NULL, '
    '"monitor_fallback_addr" TEXT NULL, '
    '"ssh_mosh_enabled" INTEGER NOT NULL DEFAULT 0 CHECK ("ssh_mosh_enabled" IN (0, 1)), '
    '"ssh_mosh_port" TEXT NULL, '
    '"ssh_mosh_server_path" TEXT NULL, '
    '"ssh_mosh_prediction" TEXT NULL, '
    '"ssh_proxy_id" TEXT NULL REFERENCES ssh_proxy (id) ON DELETE SET NULL, '
    '"ssh_tailscale_account_id" TEXT NULL REFERENCES tailscale_account (id) ON DELETE SET NULL, '
    '"monitor_tailscale_account_id" TEXT NULL REFERENCES tailscale_account (id) ON DELETE SET NULL, '
    '"ssh_tailcat_address" TEXT NULL, '
    '"ssh_tailcat_derp_map_url" TEXT NULL, '
    'PRIMARY KEY ("id"), '
    'CHECK (ssh_ip IS NOT NULL OR monitor_addr IS NOT NULL OR is_local = 1), '
    'CHECK (ssh_port IS NULL OR ssh_port BETWEEN 1 AND 65535)) WITHOUT ROWID';

/// `server` as it was before m051 (v52), asserted to have been found.
///
/// Accepts either today's v53 [freshServerDdl] (substituting [v52ServerDdl])
/// or an explicit v52 DDL string.
String serverDdlBeforeSshTailcat(String fresh) {
  final base = fresh.contains(sshTailcatColumns) ? fresh : v52ServerDdl;
  expect(base, contains(sshTailcatColumns));
  return base.replaceFirst(sshTailcatColumns, '');
}

/// The two columns m050 added: last at v51, where `ADD COLUMN` puts them too.
const tailscaleAccountColumns =
    ', "ssh_tailscale_account_id" TEXT NULL REFERENCES tailscale_account (id) ON DELETE SET NULL, '
    '"monitor_tailscale_account_id" TEXT NULL REFERENCES tailscale_account (id) ON DELETE SET NULL';

/// `server` as it was before m050, asserted to have been found.
String serverDdlBeforeTailscale(String fresh) {
  final before = serverDdlBeforeSshTailcat(fresh);
  expect(before, contains(tailscaleAccountColumns));
  return before.replaceFirst(tailscaleAccountColumns, '');
}

/// The column m047 dropped, as Drift declared it from v4 to v47.
const sshKeyPathColumn = '"ssh_key_path" TEXT NULL, ';

/// `server` as it was before v48: today's table without Tailscale columns and
/// with `ssh_key_path` put back before `ssh_alter_url`.
String serverDdlBeforeDropSshKeyPath(String fresh) {
  const anchor = '"ssh_alter_url" TEXT NULL, ';
  final before = serverDdlBeforeTailscale(fresh);
  expect(before, contains(anchor));
  expect(before, isNot(contains('"ssh_key_path"')));
  return before.replaceFirst(anchor, '$sshKeyPathColumn$anchor');
}

/// The column m046 added: last at v47, where `ADD COLUMN` puts it too.
const sshProxyIdColumn =
    ', "ssh_proxy_id" TEXT NULL REFERENCES ssh_proxy (id) ON DELETE SET NULL';

/// `server` as it was before v47, asserted to have been found.
String serverDdlBeforeSshProxy(String fresh) {
  final before = serverDdlBeforeDropSshKeyPath(fresh);
  expect(before, contains(sshProxyIdColumn));
  return before.replaceFirst(sshProxyIdColumn, '');
}

/// The four columns m045 added: last at v46, where `ADD COLUMN` puts them too.
const sshMoshColumns =
    ', "ssh_mosh_enabled" INTEGER NOT NULL DEFAULT 0 '
    'CHECK ("ssh_mosh_enabled" IN (0, 1)), '
    '"ssh_mosh_port" TEXT NULL, '
    '"ssh_mosh_server_path" TEXT NULL, '
    '"ssh_mosh_prediction" TEXT NULL';

/// `server` as it was before v46, asserted to have been found.
String serverDdlBeforeSshMosh(String fresh) {
  final before = serverDdlBeforeSshProxy(fresh);
  expect(before, contains(sshMoshColumns));
  return before.replaceFirst(sshMoshColumns, '');
}

/// `server` as it was before v44: today's table with the three BMC columns
/// m043 moved into `bmc_target` put back before `prefer_temp_dev`, the anchor
/// asserted to have been found.
String serverDdlBeforeBmcTarget(String fresh) {
  const anchor = '"prefer_temp_dev" TEXT NULL, ';
  final before = serverDdlBeforeSshMosh(fresh);
  expect(before, contains(anchor));
  expect(before, isNot(contains('"bmc_addr"')));
  return before.replaceFirst(anchor, '$bmcServerColumns$anchor');
}

/// The column m042 added: last, where `ADD COLUMN` puts it too.
const monitorFallbackColumn = ', "monitor_fallback_addr" TEXT NULL';

/// `server` as it was before v43, asserted to have been found.
String serverDdlBeforeMonitorFallback(String fresh) {
  final before = serverDdlBeforeBmcTarget(fresh);
  expect(before, contains(monitorFallbackColumn));
  return before.replaceFirst(monitorFallbackColumn, '');
}

/// Replaces `server` with [ddl], keeping every child table: the same pragmas
/// the rebuild steps use, so neither a cascade nor a rewritten foreign key
/// touches what is already there.
void replaceServerTable(String ddl) {
  final db = SqliteDb.instance;
  db.execute('PRAGMA foreign_keys = OFF;');
  db.execute('PRAGMA legacy_alter_table = ON;');
  db.execute('DROP TABLE server;');
  db.execute(ddl);
  db.execute('PRAGMA legacy_alter_table = OFF;');
  db.execute('PRAGMA foreign_keys = ON;');
}

/// `server_custom_cmd` as Drift created it from v4 to v36; m036 drops it.
void createServerCustomCmdTable() => SqliteDb.instance.execute(
  'CREATE TABLE IF NOT EXISTS "server_custom_cmd" ('
  '"server_id" TEXT NOT NULL REFERENCES server (id) ON DELETE CASCADE, '
  '"name" TEXT NOT NULL, "cmd" TEXT NOT NULL, '
  'PRIMARY KEY ("server_id", "name")) WITHOUT ROWID;',
);

/// Legacy v52 tables dropped by m052 (`ssh_proxy`, `server_jump`, `server_key`,
/// `server_identity_file`, `known_host`), for historical migration tests.
void createV52LegacyTables() {
  final db = SqliteDb.instance;
  db.execute(
    'CREATE TABLE IF NOT EXISTS "ssh_proxy" ('
    '"updated_at" INTEGER NOT NULL DEFAULT 0, '
    '"rev" INTEGER NOT NULL DEFAULT 0, '
    '"id" TEXT NOT NULL, "name" TEXT NOT NULL UNIQUE, '
    '"type" TEXT NOT NULL, "host" TEXT NOT NULL, "port" INTEGER NOT NULL, '
    '"user" TEXT NULL, "pwd" TEXT NULL, '
    'PRIMARY KEY ("id"), CHECK (port BETWEEN 1 AND 65535)) WITHOUT ROWID;',
  );
  db.execute(
    'CREATE TABLE IF NOT EXISTS "server_jump" ('
    '"server_id" TEXT NOT NULL REFERENCES server (id) ON DELETE CASCADE, '
    '"ord" INTEGER NOT NULL, '
    '"jump_id" TEXT NOT NULL REFERENCES server (id) ON DELETE CASCADE, '
    'PRIMARY KEY ("server_id", "ord")) WITHOUT ROWID;',
  );
  db.execute(
    'CREATE TABLE IF NOT EXISTS "server_key" ('
    '"server_id" TEXT NOT NULL REFERENCES server (id) ON DELETE CASCADE, '
    '"ord" INTEGER NOT NULL, '
    '"key_id" TEXT NOT NULL REFERENCES private_key (id) ON DELETE CASCADE, '
    'PRIMARY KEY ("server_id", "ord")) WITHOUT ROWID;',
  );
  db.execute(
    'CREATE TABLE IF NOT EXISTS "server_identity_file" ('
    '"server_id" TEXT NOT NULL REFERENCES server (id) ON DELETE CASCADE, '
    '"ord" INTEGER NOT NULL, "path" TEXT NOT NULL, '
    'PRIMARY KEY ("server_id", "ord")) WITHOUT ROWID;',
  );
  db.execute(
    'CREATE TABLE IF NOT EXISTS "known_host" ('
    '"server_id" TEXT NOT NULL REFERENCES server (id) ON DELETE CASCADE, '
    '"key_type" TEXT NOT NULL, "fingerprint" TEXT NOT NULL, '
    'PRIMARY KEY ("server_id", "key_type")) WITHOUT ROWID;',
  );
}
