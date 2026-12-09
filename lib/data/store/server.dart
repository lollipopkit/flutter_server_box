import 'dart:convert';

import 'package:fl_lib/fl_lib.dart';
import 'package:fl_pi_llm_ui/fl_pi_llm_ui.dart' show LlmStores;
import 'package:server_box/data/model/server/custom.dart';
import 'package:server_box/data/model/server/geo.dart';
import 'package:server_box/data/model/server/monitor/monitor_http_credential.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/model/server/system.dart';
import 'package:server_box/data/model/server/wol_cfg.dart';
import 'package:server_box/data/store/bmc_target.dart';
import 'package:server_box/data/store/connection_stats.dart';
import 'package:server_box/data/store/entity_store.dart';
import 'package:server_box/data/store/port_forward.dart';
import 'package:server_box/data/store/pve.dart';
import 'package:server_box/data/store/remote_desktop.dart';
import 'package:server_box/data/store/snippet.dart';
import 'package:sqlite3/sqlite3.dart';

/// Servers, as rows in `server` plus the child tables hanging off it.
///
/// A [Spi] is assembled from seven tables, but never six queries per server:
/// [readAll] reads each child table once and groups in Dart, so the cost is
/// the number of tables rather than the number of servers.
class ServerStore extends EntityStore<Spi> {
  /// Prefix in `sync_state` for servers whose synced `ssh.proxyId` arrived
  /// before the referenced `ssh_proxy` row (or its alias) existed locally.
  static const pendingProxySyncPrefix = 'pending_link:server_proxy:';

  /// Prefix in `sync_state` for servers whose synced `ssh.tailscaleAccountId`
  /// arrived before the referenced `tailscale_account` row existed locally.
  static const pendingSshTailscaleSyncPrefix =
      'pending_link:server_ssh_tailscale:';

  /// Prefix in `sync_state` for servers whose synced
  /// `monitorHttp.tailscaleAccountId` arrived before the referenced
  /// `tailscale_account` row existed locally.
  static const pendingMonitorTailscaleSyncPrefix =
      'pending_link:server_monitor_tailscale:';

  ServerStore({
    this._portForwards,
    this._remoteDesktops,
    this._snippets,
    this._pve,
    this._bmcTargets,
  });

  final PortForwardStore? _portForwards;
  final RemoteDesktopStore? _remoteDesktops;
  final SnippetStore? _snippets;

  /// `server_pve` cascades with its server and moves with a rename, neither
  /// of which goes through [PveStore], so its watchers hear it from here.
  final PveStore? _pve;

  /// `bmc_target.server_id` clears on delete and moves on rename, so its
  /// watchers hear it from here.
  final BmcTargetStore? _bmcTargets;

  bool _hasPve(String id) => db.select(
    'SELECT 1 FROM server_pve WHERE server_id = ?;',
    [id],
  ).isNotEmpty;

  @override
  String get table => 'server';

  @override
  String idOf(Spi item) => item.id;

  @override
  String? nameOf(Spi item) => item.name;

  /// A name stands in for an identity a record does not carry — nothing more.
  ///
  /// Unlike a private key's or a snippet's, a server's name is not unique, so
  /// matching on one is ambiguous by construction. Two guards keep that from
  /// destroying a record: an id that already exists here *is* the identity and
  /// is never overruled by a name, and a name carried by more than one local
  /// server resolves to nothing. Without the first, restoring a device that
  /// has two servers of the same name pointed both incoming records at
  /// whichever one matched first, and the second overwrote the first.
  @override
  Spi reconcile(Spi incoming) {
    if (fetchOneRaw(incoming.id) != null) return incoming;
    final named = fetch().where((server) => server.name == incoming.name);
    if (named.length != 1) return incoming;
    return incoming.copyWith(id: named.first.id);
  }

  @override
  List<Spi> readAll() {
    final rows = db.select('SELECT * FROM server;');
    if (rows.isEmpty) return const [];

    final tags = _group('SELECT server_id, tag FROM server_tag;', 'tag');
    final disabled = _group(
      'SELECT server_id, cmd_type FROM server_disabled_cmd;',
      'cmd_type',
    );
    final jumps = _group(
      'SELECT server_id, jump_id FROM server_jump ORDER BY ord;',
      'jump_id',
    );
    final identityFiles = _group(
      'SELECT server_id, path FROM server_identity_file ORDER BY ord;',
      'path',
    );
    final keys = _group(
      'SELECT server_id, key_id FROM server_key ORDER BY ord;',
      'key_id',
    );
    final envs = _pairs(
      'SELECT server_id, key, value FROM server_env;',
      'key',
      'value',
    );
    final pendingProxies = _pendingProxies();
    final pendingSshTailscales = _pendingLinkMap(
      pendingSshTailscaleSyncPrefix,
      'accountId',
    );
    final pendingMonitorTailscales = _pendingLinkMap(
      pendingMonitorTailscaleSyncPrefix,
      'accountId',
    );

    return [
      for (final row in rows)
        _toSpi(
          row,
          tags: tags[row['id']],
          disabled: disabled[row['id']],
          jumps: jumps[row['id']],
          identityFiles: identityFiles[row['id']],
          keyIds: keys[row['id']],
          envs: envs[row['id']],
          pendingProxyId: pendingProxies[row['id']],
          pendingSshTailscaleId: pendingSshTailscales[row['id']],
          pendingMonitorTailscaleId: pendingMonitorTailscales[row['id']],
        ),
    ];
  }

  /// Pending synced `ssh.proxyId` per server id. Surfaced on [Spi.ssh] so an
  /// unresolved proxy reference fails closed with a missing-proxy error rather
  /// than silently falling back to a direct SSH connection.
  Map<String, String> _pendingProxies() {
    final ResultSet rows;
    try {
      rows = db.select(
        'SELECT k, v FROM sync_state WHERE substr(k, 1, ?) = ?;',
        [pendingProxySyncPrefix.length, pendingProxySyncPrefix],
      );
    } on SqliteException {
      return const {};
    }
    if (rows.isEmpty) return const {};
    final out = <String, String>{};
    for (final row in rows) {
      final key = row['k'] as String;
      final serverId = key.substring(pendingProxySyncPrefix.length);
      try {
        final decoded = jsonDecode(row['v'] as String);
        if (decoded is Map) {
          final proxyId = decoded['proxyId'];
          if (proxyId is String && proxyId.isNotEmpty) {
            out[serverId] = proxyId;
          }
        }
      } catch (_) {}
    }
    return out;
  }

  /// Returns the unresolved synced/restored SSH proxy ID persisted in
  /// `sync_state` for [serverId], or null if none is pending.
  String? pendingProxyIdOf(String serverId) {
    try {
      final row = db
          .select('SELECT v FROM sync_state WHERE k = ?;', [
            '$pendingProxySyncPrefix$serverId',
          ])
          .firstOrNull;
      if (row == null) return null;
      final decoded = jsonDecode(row['v'] as String);
      if (decoded is Map) {
        final proxyId = decoded['proxyId'];
        if (proxyId is String && proxyId.isNotEmpty) return proxyId;
      }
    } on SqliteException {
      return null;
    } catch (_) {
      return null;
    }
    return null;
  }

  void _writePendingProxy(String serverId, String proxyId) {
    try {
      db.execute(
        'INSERT INTO sync_state (k, v) VALUES (?, ?) '
        'ON CONFLICT (k) DO UPDATE SET v = excluded.v;',
        ['$pendingProxySyncPrefix$serverId', jsonEncode({'proxyId': proxyId})],
      );
    } on SqliteException {
      // Older migration fixtures may not have `sync_state` yet.
    }
  }

  void _clearPendingProxy(String serverId) {
    _clearPendingLink(pendingProxySyncPrefix, serverId);
  }

  void _clearAllPendingLinksForServer(String serverId) {
    for (final prefix in const [
      pendingProxySyncPrefix,
      pendingSshTailscaleSyncPrefix,
      pendingMonitorTailscaleSyncPrefix,
    ]) {
      _clearPendingLink(prefix, serverId);
    }
  }

  void _clearAllPendingProxies() {
    for (final prefix in const [
      pendingProxySyncPrefix,
      pendingSshTailscaleSyncPrefix,
      pendingMonitorTailscaleSyncPrefix,
    ]) {
      try {
        db.execute('DELETE FROM sync_state WHERE substr(k, 1, ?) = ?;', [
          prefix.length,
          prefix,
        ]);
      } on SqliteException {
        // Older migration fixtures may not have `sync_state` yet.
      }
    }
  }

  Map<String, String> _pendingLinkMap(String prefix, String field) {
    final ResultSet rows;
    try {
      rows = db.select(
        'SELECT k, v FROM sync_state WHERE substr(k, 1, ?) = ?;',
        [prefix.length, prefix],
      );
    } on SqliteException {
      return const {};
    }
    if (rows.isEmpty) return const {};
    final out = <String, String>{};
    for (final row in rows) {
      final key = row['k'] as String;
      final serverId = key.substring(prefix.length);
      try {
        final decoded = jsonDecode(row['v'] as String);
        if (decoded is Map) {
          final val = decoded[field];
          if (val is String && val.isNotEmpty) {
            out[serverId] = val;
          }
        }
      } catch (_) {}
    }
    return out;
  }

  String? _pendingLinkOf(String prefix, String field, String serverId) {
    try {
      final row = db
          .select('SELECT v FROM sync_state WHERE k = ?;', ['$prefix$serverId'])
          .firstOrNull;
      if (row == null) return null;
      final decoded = jsonDecode(row['v'] as String);
      if (decoded is Map) {
        final val = decoded[field];
        if (val is String && val.isNotEmpty) return val;
      }
    } on SqliteException {
      return null;
    } catch (_) {
      return null;
    }
    return null;
  }

  void _writePendingLink(
    String prefix,
    String field,
    String serverId,
    String targetId,
  ) {
    try {
      db.execute(
        'INSERT INTO sync_state (k, v) VALUES (?, ?) '
        'ON CONFLICT (k) DO UPDATE SET v = excluded.v;',
        ['$prefix$serverId', jsonEncode({field: targetId})],
      );
    } on SqliteException {
      // Older migration fixtures may not have `sync_state` yet.
    }
  }

  void _clearPendingLink(String prefix, String serverId) {
    try {
      db.execute('DELETE FROM sync_state WHERE k = ?;', ['$prefix$serverId']);
    } on SqliteException {
      // Older migration fixtures may not have `sync_state` yet.
    }
  }

  /// Pending synced/restored SSH Tailscale account ID for [serverId], if any.
  String? pendingSshTailscaleIdOf(String serverId) =>
      _pendingLinkOf(pendingSshTailscaleSyncPrefix, 'accountId', serverId);

  /// Pending synced/restored Monitor Tailscale account ID for [serverId], if any.
  String? pendingMonitorTailscaleIdOf(String serverId) =>
      _pendingLinkOf(pendingMonitorTailscaleSyncPrefix, 'accountId', serverId);

  Map<String, List<String>> _group(String sql, String column) {
    final out = <String, List<String>>{};
    for (final row in db.select(sql)) {
      (out[row['server_id'] as String] ??= []).add(row[column] as String);
    }
    return out;
  }

  Map<String, Map<String, String>> _pairs(String sql, String k, String v) {
    final out = <String, Map<String, String>>{};
    for (final row in db.select(sql)) {
      (out[row['server_id'] as String] ??= {})[row[k] as String] =
          row[v] as String;
    }
    return out;
  }

  static Spi _toSpi(
    Row row, {
    List<String>? tags,
    List<String>? disabled,
    List<String>? jumps,
    List<String>? identityFiles,
    List<String>? keyIds,
    Map<String, String>? envs,
    String? pendingProxyId,
    String? pendingSshTailscaleId,
    String? pendingMonitorTailscaleId,
  }) {
    final sshIp = row['ssh_ip'] as String?;
    final monitorAddr = row['monitor_addr'] as String?;
    return Spi(
      id: row['id'] as String,
      name: row['name'] as String,
      autoConnect: (row['auto_connect'] as int) == 1,
      customSystemType: SystemType.values.firstWhereOrNull(
        (e) => e.name == row['system_type'],
      ),
      tags: tags,
      disabledCmdTypes: disabled,
      envs: envs,
      ssh: sshIp == null
          ? null
          : SshCredential(
              ip: sshIp,
              port: row['ssh_port'] as int? ?? 22,
              user: row['ssh_user'] as String? ?? 'root',
              pwd: row['ssh_pwd'] as String?,
              keyId: keyIds?.firstOrNull ?? row['ssh_key_id'] as String?,
              keyIds: keyIds,
              identityFiles: identityFiles,
              alterUrl: row['ssh_alter_url'] as String?,
              proxyId: (row['ssh_proxy_id'] as String?) ?? pendingProxyId,
              tailscaleAccountId:
                  (row['ssh_tailscale_account_id'] as String?) ??
                  pendingSshTailscaleId,
              proxyCommand: row['ssh_proxy_command'] as String?,
              tailcatAddress: row['ssh_tailcat_address'] as String?,
              tailcatDerpMapUrl: row['ssh_tailcat_derp_map_url'] as String?,
              identityAgent: row['ssh_identity_agent'] as String?,
              forwardAgent: (row['ssh_forward_agent'] as int? ?? 0) == 1,
              controlPath: row['ssh_control_path'] as String?,
              // By name, never by index — and null for every row written
              // before the column, which is `sftp` because that was the only
              // one such a build had.
              fileTransport:
                  SshFileTransport.values.firstWhereOrNull(
                    (e) => e.name == row['ssh_file_transport'],
                  ) ??
                  SshFileTransport.sftp,
              // Null for every row written before the column, which is what
              // those builds proposed: false.
              allowLegacyAlgorithms:
                  (row['ssh_allow_legacy_algorithms'] as int? ?? 0) == 1,
              moshEnabled: (row['ssh_mosh_enabled'] as int? ?? 0) == 1,
              moshPort: row['ssh_mosh_port'] as String?,
              moshServerPath: row['ssh_mosh_server_path'] as String?,
              moshPrediction:
                  MoshPrediction.values.firstWhereOrNull(
                    (e) => e.name == row['ssh_mosh_prediction'],
                  ) ??
                  MoshPrediction.adaptive,
              jumpIds: jumps,
            ),
      preferredTransport: ServerTransport.fromName(row['preferred_transport']),
      // Null for every row written before the columns, which is what those
      // servers were doing: dialling whatever they had configured.
      sshEnabled: (row['ssh_enabled'] as int? ?? 1) == 1,
      monitorEnabled: (row['monitor_enabled'] as int? ?? 1) == 1,
      local: (row['is_local'] as int? ?? 0) == 1,
      monitorHttp: monitorAddr == null
          ? null
          : MonitorHttpCredential(
              addr: monitorAddr,
              fallbackAddr: row['monitor_fallback_addr'] as String?,
              legacyUser: row['monitor_user'] as String?,
              pwd: row['monitor_pwd'] as String?,
              certSha256: row['monitor_cert_sha256'] as String?,
              allowInsecure: (row['monitor_allow_insecure'] as int? ?? 0) == 1,
              tailscaleAccountId:
                  (row['monitor_tailscale_account_id'] as String?) ??
                  pendingMonitorTailscaleId,
            ),
      wolCfg: row['wol_mac'] == null
          ? null
          : WakeOnLanCfg(
              mac: row['wol_mac'] as String,
              ip: row['wol_ip'] as String? ?? '',
              pwd: row['wol_pwd'] as String?,
            ),
      custom: _customOf(row),
    );
  }

  /// Null when the record says nothing beyond the defaults.
  ///
  /// `temp_is_celsius` always has a value — it is `NOT NULL` with a default —
  /// so building a [ServerCustom] unconditionally would give every server a
  /// non-null `custom` it did not have before, and put it in every backup.
  static ServerCustom? _customOf(Row row) {
    const strings = [
      'prefer_temp_dev',
      'logo_url',
      'net_dev',
      'script_dir',
    ];
    final tempIsCelsius = (row['temp_is_celsius'] as int) == 1;
    final diskCountsNetwork = (row['disk_counts_network'] as int) == 1;
    // Null unless both columns hold a value in range — the one place the pair
    // becomes a coordinate, since the schema has no way to say "both or
    // neither". `as num?` rather than `as double?`: a REAL column has real
    // affinity and gives back a double, but a row written by hand, or by an
    // older tool, can still have an integer sitting in it.
    final geo = GeoCoord.tryNew(
      (row['geo_lat'] as num?)?.toDouble(),
      (row['geo_lon'] as num?)?.toDouble(),
    );
    // Field by field rather than against `const ServerCustom()`: that value's
    // `tempIsCelsius` is false, while the column's default — and what an empty
    // record means here — is true, so the two would never match.
    if (tempIsCelsius &&
        !diskCountsNetwork &&
        geo == null &&
        strings.every((c) => row[c] == null)) {
      return null;
    }
    return ServerCustom(
      preferTempDev: row['prefer_temp_dev'] as String?,
      tempIsCelsius: tempIsCelsius,
      logoUrl: row['logo_url'] as String?,
      netDev: row['net_dev'] as String?,
      scriptDir: row['script_dir'] as String?,
      geo: geo,
      diskCountsNetwork: diskCountsNetwork,
    );
  }

  @override
  void write(Spi item) {
    final ssh = item.ssh;
    final monitor = item.monitorHttp;
    final custom = item.custom;
    const columns = [
      'id',
      'name',
      'auto_connect',
      'system_type',
      'ssh_ip',
      'ssh_port',
      'ssh_user',
      'ssh_pwd',
      'ssh_key_id',
      'ssh_alter_url',
      'ssh_proxy_command',
      'ssh_identity_agent',
      'ssh_forward_agent',
      'ssh_control_path',
      'ssh_file_transport',
      'ssh_allow_legacy_algorithms',
      'ssh_mosh_enabled',
      'ssh_mosh_port',
      'ssh_mosh_server_path',
      'ssh_mosh_prediction',
      'preferred_transport',
      'ssh_enabled',
      'monitor_enabled',
      'is_local',
      'monitor_addr',
      'monitor_user',
      'monitor_pwd',
      'monitor_cert_sha256',
      'monitor_allow_insecure',
      'monitor_fallback_addr',
      'wol_mac',
      'wol_ip',
      'wol_pwd',
      'prefer_temp_dev',
      'temp_is_celsius',
      'logo_url',
      'net_dev',
      'script_dir',
      'geo_lat',
      'geo_lon',
      'disk_counts_network',
      'ssh_proxy_id',
      'ssh_tailscale_account_id',
      'monitor_tailscale_account_id',
      'ssh_tailcat_address',
      'ssh_tailcat_derp_map_url',
    ];
    upsert(columns, [
      item.id,
      item.name,
      item.autoConnect ? 1 : 0,
      item.customSystemType?.name,
      ssh?.ip,
      ssh?.port,
      ssh?.user,
      ssh?.pwd,
      // Populated in [writeLinks] once every referenced key exists.
      null,
      ssh?.alterUrl,
      ssh?.proxyCommand,
      ssh?.identityAgent,
      (ssh?.forwardAgent ?? false) ? 1 : 0,
      ssh?.controlPath,
      ssh?.fileTransport.name,
      (ssh?.allowLegacyAlgorithms ?? false) ? 1 : 0,
      (ssh?.moshEnabled ?? false) ? 1 : 0,
      ssh?.moshPort,
      ssh?.moshServerPath,
      ssh?.moshPrediction.name,
      // Written only when it means something. A server with one way in has
      // nothing to prefer, and storing a value there would leave a preference
      // behind for the *other* transport if that one is ever configured.
      //
      // The stored preference, not `item.transport`, which resolves the
      // switches as well as the configuration: saving a server with SSH
      // switched off would otherwise write "the agent leads" over the order
      // the user set, and switching SSH back on would not bring it back.
      ssh != null && monitor != null
          ? (item.preferredTransport ?? ServerTransport.ssh).name
          : null,
      item.sshEnabled ? 1 : 0,
      item.monitorEnabled ? 1 : 0,
      item.local ? 1 : 0,
      monitor?.addr,
      monitor?.legacyUser,
      monitor?.pwd,
      monitor?.certSha256,
      monitor == null ? null : (monitor.allowInsecure ? 1 : 0),
      monitor?.fallbackAddr,
      item.wolCfg?.mac,
      item.wolCfg?.ip,
      item.wolCfg?.pwd,
      custom?.preferTempDev,
      (custom?.tempIsCelsius ?? true) ? 1 : 0,
      custom?.logoUrl,
      custom?.netDev,
      custom?.scriptDir,
      custom?.geo?.lat,
      custom?.geo?.lon,
      (custom?.diskCountsNetwork ?? false) ? 1 : 0,
      // Populated in [writeLinks] once every referenced proxy/account exists.
      null,
      null,
      null,
      ssh?.tailcatAddress,
      ssh?.tailcatDerpMapUrl,
    ]);

    // Replaced wholesale rather than diffed: the record arrives as one object,
    // so what it does not carry is what was removed.
    for (final t in const [
      'server_tag',
      'server_env',
      'server_jump',
      'server_identity_file',
      'server_key',
      'server_disabled_cmd',
    ]) {
      db.execute('DELETE FROM $t WHERE server_id = ?;', [item.id]);
    }

    for (final tag in item.tags ?? const <String>[]) {
      db.execute('INSERT OR IGNORE INTO server_tag VALUES (?, ?);', [
        item.id,
        tag,
      ]);
    }
    (item.envs ?? const <String, String>{}).forEach((k, v) {
      db.execute('INSERT OR IGNORE INTO server_env VALUES (?, ?, ?);', [
        item.id,
        k,
        v,
      ]);
    });
    var ord = 0;
    for (final path in item.ssh?.resolvedIdentityFiles ?? const <String>[]) {
      db.execute('INSERT INTO server_identity_file VALUES (?, ?, ?);', [
        item.id,
        ord++,
        path,
      ]);
    }
    for (final cmd in item.disabledCmdTypes ?? const <String>[]) {
      db.execute('INSERT OR IGNORE INTO server_disabled_cmd VALUES (?, ?);', [
        item.id,
        cmd,
      ]);
    }
  }

  /// Writes cross-record links (`server_jump` and `server_key` /
  /// `server.ssh_key_id`) once every row in the batch exists.
  ///
  /// When [strict] is false (restore / sync), targets that are still missing
  /// after the batch are dropped rather than failing the whole restore/sync.
  /// When [strict] is true (interactive [put] / [rename]), key IDs are written
  /// verbatim so SQLite foreign keys reject any key deleted concurrently.
  @override
  void writeLinks(Spi item, {bool strict = false}) {
    db.execute('DELETE FROM server_jump WHERE server_id = ?;', [item.id]);
    var ord = 0;
    for (final jump in item.ssh?.resolvedJumpIds ?? const <String>[]) {
      final exists = db.select('SELECT 1 FROM server WHERE id = ?;', [
        jump,
      ]).isNotEmpty;
      if (!exists) continue;
      db.execute('INSERT INTO server_jump VALUES (?, ?, ?);', [
        item.id,
        ord++,
        jump,
      ]);
    }

    db.execute('DELETE FROM server_key WHERE server_id = ?;', [item.id]);
    final rawKeyIds = item.ssh?.resolvedKeyIds ?? const <String>[];
    final List<String> keyIds;
    if (strict || rawKeyIds.isEmpty) {
      keyIds = rawKeyIds;
    } else {
      final enforceFk =
          (db.select('PRAGMA foreign_keys;').firstOrNull?['foreign_keys']
                  as int? ??
              0) !=
          0;
      keyIds = <String>[
        for (final keyId in rawKeyIds)
          if (!enforceFk ||
              db.select('SELECT 1 FROM private_key WHERE id = ?;', [
                keyId,
              ]).isNotEmpty)
            keyId,
      ];
    }
    db.execute('UPDATE server SET ssh_key_id = ? WHERE id = ?;', [
      keyIds.firstOrNull,
      item.id,
    ]);
    var keyOrd = 0;
    for (final keyId in keyIds) {
      db.execute('INSERT INTO server_key VALUES (?, ?, ?);', [
        item.id,
        keyOrd++,
        keyId,
      ]);
    }

    final rawProxyId = item.ssh?.proxyId?.trim();
    String? resolvedProxyId = rawProxyId == null || rawProxyId.isEmpty
        ? null
        : rawProxyId;
    final existingPending = pendingProxyIdOf(item.id);
    String? pendingToPersist;
    if (resolvedProxyId != null) {
      final proxyExists = db.select('SELECT 1 FROM ssh_proxy WHERE id = ?;', [
        resolvedProxyId,
      ]).isNotEmpty;
      if (!proxyExists) {
        if (strict) {
          // Preserve an already-pending synced/restored proxy across unrelated
          // local edits (tags, Monitor certs, etc.) instead of failing FK,
          // while still rejecting any other invalid proxyId or mixed route via SQLite FK.
          final samePendingRoute =
              existingPending != null &&
              resolvedProxyId == existingPending &&
              item.ssh != null &&
              item.ssh!.resolvedJumpIds.isEmpty &&
              (item.ssh!.tailscaleAccountId?.trim().isEmpty ?? true) &&
              (item.ssh!.proxyCommand?.trim().isEmpty ?? true) &&
              !item.ssh!.hasTailcat;
          if (samePendingRoute) {
            pendingToPersist = existingPending;
            resolvedProxyId = null;
          }
        } else {
          // Non-strict (backup restore / sync): retain unresolved proxyId via
          // pending-link so the server stays fail-closed rather than silently
          // becoming direct SSH while satisfying the SQLite foreign key.
          final enforceFk =
              (db.select('PRAGMA foreign_keys;').firstOrNull?['foreign_keys']
                      as int? ??
                  0) !=
              0;
          if (enforceFk) {
            pendingToPersist = resolvedProxyId;
            resolvedProxyId = null;
          }
        }
      }
    }
    db.execute('UPDATE server SET ssh_proxy_id = ? WHERE id = ?;', [
      resolvedProxyId,
      item.id,
    ]);
    if (pendingToPersist != null) {
      _writePendingProxy(item.id, pendingToPersist);
    } else {
      _clearPendingProxy(item.id);
    }

    _writeTailscaleLink(
      serverId: item.id,
      column: 'ssh_tailscale_account_id',
      prefix: pendingSshTailscaleSyncPrefix,
      rawAccountId: item.ssh?.tailscaleAccountId,
      strict: strict,
      samePendingCheck: (existingPending, candidate) =>
          existingPending != null &&
          candidate == existingPending &&
          item.ssh != null &&
          item.ssh!.resolvedJumpIds.isEmpty &&
          (item.ssh!.proxyId?.trim().isEmpty ?? true) &&
          (item.ssh!.proxyCommand?.trim().isEmpty ?? true) &&
          !item.ssh!.hasTailcat,
    );
    _writeTailscaleLink(
      serverId: item.id,
      column: 'monitor_tailscale_account_id',
      prefix: pendingMonitorTailscaleSyncPrefix,
      rawAccountId: item.monitorHttp?.tailscaleAccountId,
      strict: strict,
      samePendingCheck: (existingPending, candidate) =>
          existingPending != null && candidate == existingPending,
    );
  }

  void _writeTailscaleLink({
    required String serverId,
    required String column,
    required String prefix,
    required String? rawAccountId,
    required bool strict,
    required bool Function(String? existingPending, String candidate)
    samePendingCheck,
  }) {
    final trimmed = rawAccountId?.trim();
    String? resolvedId = trimmed == null || trimmed.isEmpty ? null : trimmed;
    final existingPending = _pendingLinkOf(prefix, 'accountId', serverId);
    String? pendingToPersist;
    if (resolvedId != null) {
      final exists = db.select(
        'SELECT 1 FROM tailscale_account WHERE id = ?;',
        [resolvedId],
      ).isNotEmpty;
      if (!exists) {
        if (strict) {
          if (samePendingCheck(existingPending, resolvedId)) {
            pendingToPersist = existingPending;
            resolvedId = null;
          }
        } else {
          final enforceFk =
              (db.select('PRAGMA foreign_keys;').firstOrNull?['foreign_keys']
                      as int? ??
                  0) !=
              0;
          if (enforceFk) {
            pendingToPersist = resolvedId;
            resolvedId = null;
          }
        }
      }
    }
    db.execute('UPDATE server SET $column = ? WHERE id = ?;', [
      resolvedId,
      serverId,
    ]);
    if (pendingToPersist != null) {
      _writePendingLink(prefix, 'accountId', serverId, pendingToPersist);
    } else {
      _clearPendingLink(prefix, serverId);
    }
  }

  @override
  void onClearedInTransaction() => _clearAllPendingProxies();

  @override
  Map<String, dynamic> toJson(Spi item) => item.toJson();

  @override
  Spi decodeJson(Map<String, dynamic> json) => Spi.fromJson(json);

  /// Every tag in use, for the filter bar.
  List<String> allTags() => db
      .select('SELECT DISTINCT tag FROM server_tag ORDER BY tag;')
      .map((r) => r['tag'] as String)
      .toList();

  /// Renames a tag across every server carrying it, stamping affected rows.
  void renameTag(String from, String to) {
    if (from == to) return;
    SqliteStore.transact(() {
      final owners = db
          .select('SELECT server_id FROM server_tag WHERE tag = ?;', [from])
          .map((r) => r['server_id'] as String)
          .toList();
      if (owners.isEmpty) return;
      db.execute(
        'UPDATE OR REPLACE server_tag SET tag = ? WHERE tag = ?;',
        [to, from],
      );
      for (final id in owners) {
        synced.stamp(id);
      }
    });
    invalidate();
  }

  /// Removes a tag from every server carrying it, stamping affected rows.
  void removeTag(String tag) {
    SqliteStore.transact(() {
      final owners = db
          .select('SELECT server_id FROM server_tag WHERE tag = ?;', [tag])
          .map((r) => r['server_id'] as String)
          .toList();
      if (owners.isEmpty) return;
      db.execute('DELETE FROM server_tag WHERE tag = ?;', [tag]);
      for (final id in owners) {
        synced.stamp(id);
      }
    });
    invalidate();
  }

  @override
  void deleteById(String id, {bool notify = true}) {
    final pfIds = db
        .select('SELECT id FROM port_forward WHERE server_id = ?;', [id])
        .map((r) => r['id'] as String)
        .toList();
    final remoteDesktopIds = db
        .select('SELECT id FROM remote_desktop_profile WHERE server_id = ?;', [
          id,
        ])
        .map((r) => r['id'] as String)
        .toList();
    final snippetIds = _referencingIds(
      'SELECT snippet_id AS id FROM snippet_auto_run_on WHERE server_id = ?;',
      id,
    );
    final jumpOwnerIds = _referencingIds(
      'SELECT server_id AS id FROM server_jump WHERE jump_id = ?;',
      id,
    );
    final bmcTargetIds = _referencingIds(
      'SELECT id FROM bmc_target WHERE server_id = ?;',
      id,
    );
    final hadPve = _hasPve(id);
    SqliteStore.transact(() {
      final at = SyncClock.now();
      for (final pfId in pfIds) {
        db.execute(
          'INSERT OR REPLACE INTO tombstone (tbl, row_id, deleted_at) VALUES (?, ?, ?);',
          ['port_forward', pfId, at],
        );
      }
      for (final profileId in remoteDesktopIds) {
        db.execute(
          'INSERT OR REPLACE INTO tombstone (tbl, row_id, deleted_at) VALUES (?, ?, ?);',
          ['remote_desktop_profile', profileId, at],
        );
      }
      final snippetSync = SyncedTable('snippet');
      for (final snippetId in snippetIds) {
        snippetSync.stamp(snippetId, at: at);
      }
      for (final ownerId in jumpOwnerIds) {
        if (ownerId != id) synced.stamp(ownerId, at: at);
      }
      if (bmcTargetIds.isNotEmpty) {
        db.execute(
          'UPDATE bmc_target SET server_id = NULL WHERE server_id = ?;',
          [id],
        );
        final bmcSync = SyncedTable('bmc_target');
        for (final targetId in bmcTargetIds) {
          bmcSync.stamp(targetId, at: at);
        }
      }
      db.execute('DELETE FROM port_forward WHERE server_id = ?;', [id]);
      db.execute('DELETE FROM remote_desktop_profile WHERE server_id = ?;', [
        id,
      ]);
      db.execute('DELETE FROM $table WHERE $idColumn = ?;', [id]);
      _clearAllPendingLinksForServer(id);
      synced.tombstone(id, at: at);
    });
    ConnectionStatsStore.invalidateCache();
    if (!notify) return;
    invalidate();
    if (pfIds.isNotEmpty) _portForwards?.invalidate();
    if (remoteDesktopIds.isNotEmpty) _remoteDesktops?.invalidate();
    if (snippetIds.isNotEmpty) _snippets?.invalidate();
    if (hadPve) _pve?.invalidate();
    if (bmcTargetIds.isNotEmpty) _bmcTargets?.invalidate();
  }

  /// Writes [neu] over [old]; throws [ServerChangedConcurrently] when the
  /// stored row is no longer [old].
  @override
  void update(Spi old, Spi neu) {
    SqliteStore.transact(() {
      _requireStored(old);
      super.update(old, neu);
    });
  }

  void _requireStored(Spi old) {
    if (fetchOneRaw(old.id) != old) throw const ServerChangedConcurrently();
  }

  /// Changes a server's stable id without exposing a state in which either
  /// the parent or one of its dependent rows is missing. Throws
  /// [ServerChangedConcurrently] when the stored row is no longer [old].
  void rename(Spi old, Spi replacement) {
    if (old.id == replacement.id) {
      update(old, replacement);
      return;
    }
    if (db.select('SELECT 1 FROM server WHERE id = ?;', [
      replacement.id,
    ]).isNotEmpty) {
      throw StateError('server id already exists: ${replacement.id}');
    }

    final snippetIds = _referencingIds(
      'SELECT snippet_id AS id FROM snippet_auto_run_on WHERE server_id = ?;',
      old.id,
    );
    final portForwardIds = _referencingIds(
      'SELECT id FROM port_forward WHERE server_id = ?;',
      old.id,
    );
    final remoteDesktopIds = _referencingIds(
      'SELECT id FROM remote_desktop_profile WHERE server_id = ?;',
      old.id,
    );
    final jumpOwnerIds = _referencingIds(
      'SELECT server_id AS id FROM server_jump WHERE jump_id = ?;',
      old.id,
    );
    final bmcTargetIds = _referencingIds(
      'SELECT id FROM bmc_target WHERE server_id = ?;',
      old.id,
    );
    final hadPve = _hasPve(old.id);

    try {
      SqliteStore.transact(() {
        _requireStored(old);
        final at = SyncClock.now();
        // Free a same-name replacement without deleting the old parent first.
        db.execute('UPDATE server SET name = ? WHERE id = ?;', [
          '__server_rename_${ShortId.generate()}',
          old.id,
        ]);
        // The whole row first, so a column this build does not know (a newer
        // one's: `SchemaVersion.readsAhead`) moves with it; [write] then sets
        // only the columns it names.
        final columns = [
          for (final row in db.select('PRAGMA table_info(server);')) '"${row['name']}"',
        ];
        final values = [
          for (final c in columns) c == '"id"' || c == '"name"' ? '?' : c,
        ];
        db.execute(
          'INSERT INTO server (${columns.join(', ')}) '
          'SELECT ${values.join(', ')} FROM server WHERE id = ?;',
          [
            for (final c in columns)
              if (c == '"id"') replacement.id else if (c == '"name"') '__server_rename_${ShortId.generate()}',
            old.id,
          ],
        );
        write(replacement);
        // Carry over a matching pending proxy entry only when the renamed
        // server retains the exact same unresolved proxy route.
        final oldPending = pendingProxyIdOf(old.id);
        final replacementProxyId = replacement.ssh?.proxyId?.trim();
        final retainPending =
            oldPending != null &&
            replacementProxyId == oldPending &&
            replacement.ssh != null &&
            replacement.ssh!.resolvedJumpIds.isEmpty &&
            (replacement.ssh!.tailscaleAccountId?.trim().isEmpty ?? true) &&
            (replacement.ssh!.proxyCommand?.trim().isEmpty ?? true) &&
            !replacement.ssh!.hasTailcat;
        if (retainPending) {
          _writePendingProxy(replacement.id, oldPending);
        }
        final oldSshTailscale = pendingSshTailscaleIdOf(old.id);
        final replacementSshTs = replacement.ssh?.tailscaleAccountId?.trim();
        if (oldSshTailscale != null &&
            replacementSshTs == oldSshTailscale &&
            replacement.ssh != null &&
            replacement.ssh!.resolvedJumpIds.isEmpty &&
            (replacement.ssh!.proxyId?.trim().isEmpty ?? true) &&
            (replacement.ssh!.proxyCommand?.trim().isEmpty ?? true) &&
            !replacement.ssh!.hasTailcat) {
          _writePendingLink(
            pendingSshTailscaleSyncPrefix,
            'accountId',
            replacement.id,
            oldSshTailscale,
          );
        }
        final oldMonitorTailscale = pendingMonitorTailscaleIdOf(old.id);
        final replacementMonitorTs =
            replacement.monitorHttp?.tailscaleAccountId?.trim();
        if (oldMonitorTailscale != null &&
            replacementMonitorTs == oldMonitorTailscale) {
          _writePendingLink(
            pendingMonitorTailscaleSyncPrefix,
            'accountId',
            replacement.id,
            oldMonitorTailscale,
          );
        }
        writeLinks(replacement, strict: true);

        // Every table whose `server_id` references this row. A table left out
        // keeps pointing at the old id, which the DELETE below then cascades
        // away — `server_dist` and `benchmark_run` were missing, so renaming a
        // server discarded its recorded distribution and its whole benchmark
        // history, including a row naming a directory with a live run in it.
        for (final table in const [
          'known_host',
          'container_host',
          'container_runtime',
          'server_pve',
          'bmc_target',
          'port_forward',
          'remote_desktop_profile',
          'conn_stat',
          'server_dist',
          'benchmark_run',
        ]) {
          db.execute('UPDATE $table SET server_id = ? WHERE server_id = ?;', [
            replacement.id,
            old.id,
          ]);
        }
        db.execute(
          'UPDATE snippet_auto_run_on SET server_id = ? WHERE server_id = ?;',
          [replacement.id, old.id],
        );
        db.execute('UPDATE server_jump SET jump_id = ? WHERE jump_id = ?;', [
          replacement.id,
          old.id,
        ]);

        // The server's terminal chats are listed by its id — see
        // `AgentScope.terminal`.
        _rescopeTerminalChats(old.id, replacement.id);

        final snippetSync = SyncedTable('snippet');
        for (final snippetId in snippetIds) {
          snippetSync.stamp(snippetId, at: at);
        }
        final forwardSync = SyncedTable('port_forward');
        for (final forwardId in portForwardIds) {
          forwardSync.stamp(forwardId, at: at);
        }
        final remoteDesktopSync = SyncedTable('remote_desktop_profile');
        for (final profileId in remoteDesktopIds) {
          remoteDesktopSync.stamp(profileId, at: at);
        }
        final bmcTargetSync = SyncedTable('bmc_target');
        for (final targetId in bmcTargetIds) {
          bmcTargetSync.stamp(targetId, at: at);
        }
        for (final ownerId in jumpOwnerIds) {
          if (ownerId != old.id) synced.stamp(ownerId, at: at);
        }

        db.execute('DELETE FROM server WHERE id = ?;', [old.id]);
        _clearAllPendingLinksForServer(old.id);
        synced.tombstone(old.id, at: at);
        synced.stamp(replacement.id, at: at);
      });
    } on SqliteException catch (e) {
      if (e.extendedResultCode == 2067) {
        throw DuplicateNameException(replacement.name);
      }
      rethrow;
    }

    ConnectionStatsStore.invalidateCache();
    invalidate();
    if (portForwardIds.isNotEmpty) _portForwards?.invalidate();
    if (remoteDesktopIds.isNotEmpty) _remoteDesktops?.invalidate();
    if (snippetIds.isNotEmpty) _snippets?.invalidate();
    if (hadPve) _pve?.invalidate();
    if (bmcTargetIds.isNotEmpty) _bmcTargets?.invalidate();
  }

  /// Moves the chats of server [from]'s terminals to [to], within the rename's
  /// transaction: a chat keeps its terminal by the server's id.
  void _rescopeTerminalChats(String from, String to) {
    final chats = LlmStores.chat;
    for (final trashed in const [false, true]) {
      for (final meta in chats.all(scope: 'terminal:$from', trashed: trashed)) {
        if (!chats.set(meta.id, {...meta.toJson(), 'scope': 'terminal:$to'})) {
          throw StateError('Moving chat ${meta.id} to server $to failed');
        }
      }
    }
  }

  List<String> _referencingIds(String sql, String serverId) => db
      .select(sql, [serverId])
      .map((row) => row['id'] as String)
      .toSet()
      .toList();
}

/// The server was changed elsewhere since the caller read it.
class ServerChangedConcurrently implements Exception {
  const ServerChangedConcurrently();

  @override
  String toString() => '${libL10n.server}: ${libL10n.retry}';
}
