import 'dart:async';
import 'dart:convert';

import 'package:server_box/core/ssh/host_keys.dart';
import 'package:server_box/data/store/setting.dart';
import 'package:server_box/data/store/stores.dart' show getIt;
import 'package:sqlite3/sqlite3.dart';

/// A single unresolved route entry kept in `sync_state` when its destination
/// `node` has not yet arrived locally (or is held).
final class PendingServerRoute {
  const PendingServerRoute({
    required this.ord,
    required this.nodeId,
    required this.enabled,
  });

  final int ord;
  final String nodeId;
  final bool enabled;

  Map<String, dynamic> toJson() => {
    'ord': ord,
    'nodeId': nodeId,
    'enabled': enabled,
  };

  factory PendingServerRoute.fromJson(Map<String, dynamic> json) =>
      PendingServerRoute(
        ord: (json['ord'] as num).toInt(),
        nodeId: json['nodeId'] as String,
        enabled: (json['enabled'] as bool?) ?? true,
      );
}

/// Unresolved legacy jump-server intent attached to a node in `sync_state`.
final class PendingNodeJump {
  const PendingNodeJump({
    required this.jumpServerIds,
    this.hlc,
    this.updatedAt,
  });

  final List<String> jumpServerIds;

  /// HLC of the write that established this jump intent, used to compare
  /// derived clone writes against tombstones/stamps without letting later
  /// unrelated edits to the owner server revive deleted clones.
  final String? hlc;

  /// Wall-clock timestamp (`updated_at`) of the write that established this
  /// jump intent, used as fallback when no HLC stamp exists.
  final int? updatedAt;
}

/// A deferred sync record whose required foreign-key parent (`server`,
/// `credential`, or `tailscale_account`) has not yet arrived locally.
final class PendingRecord {
  const PendingRecord({
    required this.id,
    required this.data,
    this.hlc,
  });

  final String id;
  final Map<String, dynamic> data;
  final String? hlc;
}

/// General out-of-order sync reference storage in `sync_state` (#2107).
///
/// Replaces the v52 per-column `pending_link:server_*` entries so any synced
/// insert naming an object not yet present locally never stalls on SQLite
/// foreign keys while remaining fail-closed during planning and dialing.
abstract final class PendingRefs {
  static const nodeViaPrefix = 'pending_ref:node_via:';
  static const nodeCredPrefix = 'pending_ref:node_cred:';
  static const nodeJumpPrefix = 'pending_ref:node_jump:';
  static const serverRoutePrefix = 'pending_ref:server_route:';
  static const pendingNodePrefix = 'pending_record:node:';
  static const pendingCredPrefix = 'pending_record:credential:';
  static const legacyDeletedProxyPrefix = 'legacy_deleted_proxy:';

  static void _put(Database db, String key, Object value) {
    try {
      db.execute(
        'INSERT INTO sync_state (k, v) VALUES (?, ?) '
        'ON CONFLICT (k) DO UPDATE SET v = excluded.v;',
        [key, jsonEncode(value)],
      );
    } on SqliteException {
      // Historical migration fixtures may not have `sync_state` yet.
    }
  }

  static void _delete(Database db, String key) {
    try {
      db.execute('DELETE FROM sync_state WHERE k = ?;', [key]);
    } on SqliteException {
      // Historical migration fixtures may not have `sync_state` yet.
    }
  }

  static void _deletePrefix(Database db, String prefix) {
    try {
      db.execute('DELETE FROM sync_state WHERE substr(k, 1, ?) = ?;', [
        prefix.length,
        prefix,
      ]);
    } on SqliteException {
      // Historical migration fixtures may not have `sync_state` yet.
    }
  }

  static ResultSet? _selectPrefix(Database db, String prefix) {
    try {
      return db.select(
        'SELECT k, v FROM sync_state WHERE substr(k, 1, ?) = ?;',
        [prefix.length, prefix],
      );
    } on SqliteException {
      return null;
    }
  }

  // ---- Node.via pending references ----

  static void setNodeVia(Database db, String nodeId, String targetNodeId) =>
      _put(db, '$nodeViaPrefix$nodeId', {'targetId': targetNodeId});

  static void clearNodeVia(Database db, String nodeId) =>
      _delete(db, '$nodeViaPrefix$nodeId');

  static String? nodeViaOf(Database db, String nodeId) {
    try {
      final row = db
          .select('SELECT v FROM sync_state WHERE k = ?;', [
            '$nodeViaPrefix$nodeId',
          ])
          .firstOrNull;
      if (row == null) return null;
      final decoded = jsonDecode(row['v'] as String);
      if (decoded is Map) {
        final target = decoded['targetId'];
        if (target is String && target.isNotEmpty) return target;
      }
    } catch (_) {}
    return null;
  }

  static Map<String, String> allNodeVias(Database db) {
    final rows = _selectPrefix(db, nodeViaPrefix);
    if (rows == null || rows.isEmpty) return const {};
    final out = <String, String>{};
    for (final row in rows) {
      final key = row['k'] as String;
      final nodeId = key.substring(nodeViaPrefix.length);
      try {
        final decoded = jsonDecode(row['v'] as String);
        if (decoded is Map) {
          final target = decoded['targetId'];
          if (target is String && target.isNotEmpty) out[nodeId] = target;
        }
      } catch (_) {}
    }
    return out;
  }

  // ---- Optional Node.credentialId pending references (ProxyNode) ----

  static void setNodeCred(Database db, String nodeId, String credId) =>
      _put(db, '$nodeCredPrefix$nodeId', {'targetId': credId});

  static void clearNodeCred(Database db, String nodeId) =>
      _delete(db, '$nodeCredPrefix$nodeId');

  /// Whether [nodeId] currently holds any pending link (`via`, optional
  /// `credential_id`, or unresolved legacy jump server) in `sync_state`.
  static bool hasNodeLinkRef(Database db, String nodeId) {
    try {
      return db.select(
        'SELECT 1 FROM sync_state WHERE k IN (?, ?, ?) LIMIT 1;',
        [
          '$nodeViaPrefix$nodeId',
          '$nodeCredPrefix$nodeId',
          '$nodeJumpPrefix$nodeId',
        ],
      ).isNotEmpty;
    } on SqliteException {
      return false;
    }
  }

  // ---- Unresolved legacy jump server IDs (resolved to real SSH node IDs once arrived) ----

  static void setNodeJump(
    Database db,
    String nodeId,
    List<String> jumpServerIds, {
    String? hlc,
    int? updatedAt,
  }) {
    if (jumpServerIds.isEmpty) {
      clearNodeJump(db, nodeId);
      return;
    }
    _put(db, '$nodeJumpPrefix$nodeId', {
      'jumpIds': jumpServerIds,
      if (hlc != null && hlc.isNotEmpty) 'h': hlc,
      'at': ?updatedAt,
    });
  }

  static void clearNodeJump(Database db, String nodeId) =>
      _delete(db, '$nodeJumpPrefix$nodeId');

  static Map<String, PendingNodeJump> allNodeJumpEntries(Database db) {
    final rows = _selectPrefix(db, nodeJumpPrefix);
    if (rows == null || rows.isEmpty) return const {};
    final out = <String, PendingNodeJump>{};
    for (final row in rows) {
      final key = row['k'] as String;
      final nodeId = key.substring(nodeJumpPrefix.length);
      try {
        final decoded = jsonDecode(row['v'] as String);
        if (decoded is Map && decoded['jumpIds'] is List) {
          final ids = [
            for (final item in decoded['jumpIds'] as List)
              if (item is String && item.isNotEmpty) item,
          ];
          if (ids.isNotEmpty) {
            final hlc = decoded['h'];
            final at = decoded['at'];
            out[nodeId] = PendingNodeJump(
              jumpServerIds: ids,
              hlc: hlc is String && hlc.isNotEmpty ? hlc : null,
              updatedAt: at is num ? at.toInt() : null,
            );
          }
        }
      } catch (_) {}
    }
    return out;
  }

  static Map<String, List<String>> allNodeJumps(Database db) => {
    for (final e in allNodeJumpEntries(db).entries)
      e.key: e.value.jumpServerIds,
  };

  // ---- Provenance for legacy `ssh_proxy` tombstones ----

  static void markLegacyDeletedProxy(Database db, String proxyId) =>
      _put(db, '$legacyDeletedProxyPrefix$proxyId', true);

  static void clearLegacyDeletedProxy(Database db, String proxyId) =>
      _delete(db, '$legacyDeletedProxyPrefix$proxyId');

  static bool isLegacyDeletedProxy(Database db, String proxyId) {
    try {
      return db.select(
        'SELECT 1 FROM sync_state WHERE k = ? LIMIT 1;',
        ['$legacyDeletedProxyPrefix$proxyId'],
      ).isNotEmpty;
    } on SqliteException {
      return false;
    }
  }

  static Map<String, String> allNodeCreds(Database db) {
    final rows = _selectPrefix(db, nodeCredPrefix);
    if (rows == null || rows.isEmpty) return const {};
    final out = <String, String>{};
    for (final row in rows) {
      final key = row['k'] as String;
      final nodeId = key.substring(nodeCredPrefix.length);
      try {
        final decoded = jsonDecode(row['v'] as String);
        if (decoded is Map) {
          final target = decoded['targetId'];
          if (target is String && target.isNotEmpty) out[nodeId] = target;
        }
      } catch (_) {}
    }
    return out;
  }

  // ---- ServerRoute pending references ----

  static void setServerRoutes(
    Database db,
    String serverId,
    List<PendingServerRoute> routes,
  ) {
    if (routes.isEmpty) {
      clearServerRoutes(db, serverId);
      return;
    }
    _put(db, '$serverRoutePrefix$serverId', [
      for (final r in routes) r.toJson(),
    ]);
  }

  static void clearServerRoutes(Database db, String serverId) =>
      _delete(db, '$serverRoutePrefix$serverId');

  static List<PendingServerRoute> serverRoutesOf(Database db, String serverId) {
    try {
      final row = db
          .select('SELECT v FROM sync_state WHERE k = ?;', [
            '$serverRoutePrefix$serverId',
          ])
          .firstOrNull;
      if (row == null) return const [];
      final decoded = jsonDecode(row['v'] as String);
      if (decoded is! List) return const [];
      return [
        for (final item in decoded)
          if (item is Map)
            PendingServerRoute.fromJson(Map<String, dynamic>.from(item)),
      ];
    } catch (_) {
      return const [];
    }
  }

  static Map<String, List<PendingServerRoute>> allServerRoutes(Database db) {
    final rows = _selectPrefix(db, serverRoutePrefix);
    if (rows == null || rows.isEmpty) return const {};
    final out = <String, List<PendingServerRoute>>{};
    for (final row in rows) {
      final key = row['k'] as String;
      final serverId = key.substring(serverRoutePrefix.length);
      try {
        final decoded = jsonDecode(row['v'] as String);
        if (decoded is! List) continue;
        final list = [
          for (final item in decoded)
            if (item is Map)
              PendingServerRoute.fromJson(Map<String, dynamic>.from(item)),
        ];
        if (list.isNotEmpty) out[serverId] = list;
      } catch (_) {}
    }
    return out;
  }

  // ---- Pending whole records (missing NOT NULL parent FK) ----

  static void setPendingNode(
    Database db,
    String nodeId,
    Map<String, dynamic> data, {
    String? hlc,
  }) => _put(db, '$pendingNodePrefix$nodeId', {
    'h': ?hlc,
    'data': data,
  });

  static void clearPendingNode(Database db, String nodeId) =>
      _delete(db, '$pendingNodePrefix$nodeId');

  static Map<String, PendingRecord> allPendingNodes(Database db) =>
      _allPendingRecords(db, pendingNodePrefix);

  static void setPendingCredential(
    Database db,
    String credId,
    Map<String, dynamic> data, {
    String? hlc,
  }) => _put(db, '$pendingCredPrefix$credId', {
    'h': ?hlc,
    'data': data,
  });

  static void clearPendingCredential(Database db, String credId) =>
      _delete(db, '$pendingCredPrefix$credId');

  static Map<String, PendingRecord> allPendingCredentials(Database db) =>
      _allPendingRecords(db, pendingCredPrefix);

  static Map<String, PendingRecord> _allPendingRecords(
    Database db,
    String prefix,
  ) {
    final rows = _selectPrefix(db, prefix);
    if (rows == null || rows.isEmpty) return const {};
    final out = <String, PendingRecord>{};
    for (final row in rows) {
      final key = row['k'] as String;
      final id = key.substring(prefix.length);
      try {
        final decoded = jsonDecode(row['v'] as String);
        if (decoded is Map && decoded['data'] is Map) {
          out[id] = PendingRecord(
            id: id,
            data: Map<String, dynamic>.from(decoded['data'] as Map),
            hlc: decoded['h'] as String?,
          );
        }
      } catch (_) {}
    }
    return out;
  }

  /// Extracts a mapping of `tailscaleNodeId -> accountId` for every pending
  /// Tailscale node currently buffered in `sync_state`.
  static Map<String, String> pendingTailscaleAccountsByNodeId(Database db) {
    final pending = allPendingNodes(db);
    if (pending.isEmpty) return const {};
    final out = <String, String>{};
    for (final entry in pending.entries) {
      if (entry.value.data['kind'] == 'tailscale') {
        final accId = entry.value.data['accountId'];
        if (accId is String && accId.isNotEmpty) {
          out[entry.key] = accId;
        }
      }
    }
    return out;
  }

  static const _pendingRefPrefix = 'pending_ref:';
  static const _pendingRecordPrefix = 'pending_record:';

  /// Whether `sync_state` currently holds any pending reference or deferred
  /// record that `EntityRecords.resolvePendingRefs` could satisfy.
  static bool hasAnyPending(Database db) {
    try {
      return db.select(
        'SELECT 1 FROM sync_state '
        'WHERE substr(k, 1, ?) = ? OR substr(k, 1, ?) = ? '
        'LIMIT 1;',
        [
          _pendingRefPrefix.length,
          _pendingRefPrefix,
          _pendingRecordPrefix.length,
          _pendingRecordPrefix,
        ],
      ).isNotEmpty;
    } on SqliteException {
      return false;
    }
  }

  static void clearForNode(Database db, String nodeId) {
    clearNodeVia(db, nodeId);
    clearNodeCred(db, nodeId);
    clearNodeJump(db, nodeId);
    clearPendingNode(db, nodeId);
  }

  static void clearForServer(Database db, String serverId) {
    clearServerRoutes(db, serverId);
  }

  static void clearAll(Database db) {
    for (final prefix in const [
      nodeViaPrefix,
      nodeCredPrefix,
      nodeJumpPrefix,
      serverRoutePrefix,
      pendingNodePrefix,
      pendingCredPrefix,
      legacyDeletedProxyPrefix,
    ]) {
      _deletePrefix(db, prefix);
    }
  }
}

/// Manages local `held` state on `server`, `node`, `credential`, and
/// `tailscale_account` rows when a synced tombstone arrives for an object that
/// is still referenced locally (#2107).
abstract final class HeldRows {
  static const tables = <String>{
    'server',
    'node',
    'credential',
    'tailscale_account',
  };

  static bool supportsHeld(String table) => tables.contains(table);

  static Set<String> heldIds(Database db, String table) {
    if (!supportsHeld(table)) return const {};
    try {
      final sql = switch (table) {
        'node' =>
          'SELECT n.id FROM node n '
              'LEFT JOIN server s ON s.id = n.owner_server_id '
              'WHERE n.held = 1 OR (s.id IS NOT NULL AND s.held = 1);',
        'credential' =>
          'SELECT c.id FROM credential c '
              'LEFT JOIN server s ON s.id = c.owner_server_id '
              'WHERE c.held = 1 OR (s.id IS NOT NULL AND s.held = 1);',
        _ => 'SELECT id FROM $table WHERE held = 1;',
      };
      return {for (final row in db.select(sql)) row['id'] as String};
    } on SqliteException {
      return const {};
    }
  }

  /// Whether [id] in [table] is still referenced by another row in the
  /// database, preventing immediate `DELETE` on tombstone arrival.
  static bool isReferenced(Database db, String table, String id) {
    switch (table) {
      case 'credential':
        return db.select(
          'SELECT 1 FROM node WHERE credential_id = ? LIMIT 1;',
          [id],
        ).isNotEmpty;
      case 'tailscale_account':
        return db.select(
          'SELECT 1 FROM node WHERE account_id = ? LIMIT 1;',
          [id],
        ).isNotEmpty;
      case 'node':
        if (db.select(
          'SELECT 1 FROM node WHERE via = ? LIMIT 1;',
          [id],
        ).isNotEmpty) {
          return true;
        }
        return db.select(
          'SELECT 1 FROM server_route WHERE node_id = ? LIMIT 1;',
          [id],
        ).isNotEmpty;
      case 'server':
        // Deleting a server cascades its owned nodes and credentials; block if
        // any other server or shared node still points at one of them.
        if (db.select(
          'SELECT 1 FROM node other '
          'JOIN node owned ON other.via = owned.id '
          'WHERE owned.owner_server_id = ? '
          '  AND (other.owner_server_id IS NULL OR other.owner_server_id != ?) '
          'LIMIT 1;',
          [id, id],
        ).isNotEmpty) {
          return true;
        }
        if (db.select(
          'SELECT 1 FROM server_route sr '
          'JOIN node owned ON sr.node_id = owned.id '
          'WHERE owned.owner_server_id = ? AND sr.server_id != ? '
          'LIMIT 1;',
          [id, id],
        ).isNotEmpty) {
          return true;
        }
        if (db.select(
          'SELECT 1 FROM node other '
          'JOIN credential owned ON other.credential_id = owned.id '
          'WHERE owned.owner_server_id = ? '
          '  AND (other.owner_server_id IS NULL OR other.owner_server_id != ?) '
          'LIMIT 1;',
          [id, id],
        ).isNotEmpty) {
          return true;
        }
        return false;
      default:
        return false;
    }
  }

  /// Marks an existing row as locally held instead of deleting it.
  ///
  /// For a held `server`, non-route children (snippets, port forwards, PVE,
  /// BMC links, tags, envs, disabled commands, and the server's own routes)
  /// are cleared immediately so deleted server metadata does not linger while
  /// the shell row stays behind to protect cross-server route foreign keys.
  static void markHeld(Database db, String table, String id) {
    db.execute('UPDATE $table SET held = 1 WHERE id = ?;', [id]);
    if (table == 'server') {
      for (final child in const [
        'server_route',
        'server_tag',
        'server_env',
        'server_disabled_cmd',
        'snippet_auto_run_on',
        'port_forward',
        'remote_desktop_profile',
        'server_pve',
      ]) {
        db.execute('DELETE FROM $child WHERE server_id = ?;', [id]);
      }
      db.execute(
        'UPDATE bmc_target SET server_id = NULL WHERE server_id = ?;',
        [id],
      );
      PendingRefs.clearForServer(db, id);
    }
  }

  /// Purges every `held = 1` row across all four tables that is no longer
  /// referenced, repeating until a fixed point is reached.
  ///
  /// Returns the set of table names from which at least one held row was
  /// purged.
  static Set<String> purgeUnreferenced(Database db) {
    final purgedTables = <String>{};
    final forgottenSshNodes = <String>{};
    var progress = true;
    while (progress) {
      progress = false;
      // Order: servers (clearing their own routes/owned objects) -> nodes ->
      // credentials & tailscale accounts.
      for (final table in const [
        'server',
        'node',
        'credential',
        'tailscale_account',
      ]) {
        final ids = {
          for (final row in db.select('SELECT id FROM $table WHERE held = 1;'))
            row['id'] as String,
        };
        for (final id in ids) {
          if (isReferenced(db, table, id)) continue;
          if (table == 'server') {
            for (final row in db.select(
              "SELECT id FROM node WHERE owner_server_id = ? AND kind = 'ssh';",
              [id],
            )) {
              forgottenSshNodes.add(row['id'] as String);
            }
          } else if (table == 'node') {
            if (db.select(
              "SELECT 1 FROM node WHERE id = ? AND kind = 'ssh' LIMIT 1;",
              [id],
            ).isNotEmpty) {
              forgottenSshNodes.add(id);
            }
          }
          db.execute('DELETE FROM $table WHERE id = ? AND held = 1;', [id]);
          if (table == 'node') {
            PendingRefs.clearForNode(db, id);
          } else if (table == 'server') {
            PendingRefs.clearForServer(db, id);
          }
          purgedTables.add(table);
          progress = true;
        }
      }
    }
    if (forgottenSshNodes.isNotEmpty && getIt.isRegistered<SettingStore>()) {
      for (final nid in forgottenSshNodes) {
        unawaited(forgetHostKeyFingerprints(nid));
      }
    }
    return purgedTables;
  }
}
