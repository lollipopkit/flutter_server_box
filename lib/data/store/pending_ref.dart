import 'dart:async';
import 'dart:convert';

import 'package:server_box/core/monitor/monitor_login_devices.dart';
import 'package:server_box/core/ssh/host_keys.dart';
import 'package:server_box/data/store/entity_store.dart';
import 'package:server_box/data/store/server_dependents.dart';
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
  static const serverRoutePrefix = 'pending_ref:server_route:';
  static const pendingNodePrefix = 'pending_record:node:';
  static const pendingCredPrefix = 'pending_record:credential:';
  static const legacyJumpServerPrefix = 'pending_record:legacy_jump_server:';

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

  // ---- Pre-v53 server ops waiting for their jump servers ----
  // TODO(#2107): remove with pre-v53 sync support.

  /// Keeps a pre-v53 server op none of whose jump servers is here yet, to be
  /// lifted again once one is: which nodes a jump route goes through is only
  /// known then.
  static void setLegacyJumpServer(
    Database db,
    String serverId,
    Map<String, Object?> op,
  ) => _put(db, '$legacyJumpServerPrefix$serverId', op);

  static void clearLegacyJumpServer(Database db, String serverId) =>
      _delete(db, '$legacyJumpServerPrefix$serverId');

  static Map<String, Map<String, dynamic>> allLegacyJumpServers(Database db) {
    final rows = _selectPrefix(db, legacyJumpServerPrefix);
    if (rows == null || rows.isEmpty) return const {};
    return {
      for (final row in rows)
        if (jsonDecode(row['v'] as String) case final Map<String, dynamic> v)
          (row['k'] as String).substring(legacyJumpServerPrefix.length):
              v,
    };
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

  // ---- Optional Node.credentialId pending references (proxy, cloudflare) ----

  static void setNodeCred(Database db, String nodeId, String credId) =>
      _put(db, '$nodeCredPrefix$nodeId', {'targetId': credId});

  static void clearNodeCred(Database db, String nodeId) =>
      _delete(db, '$nodeCredPrefix$nodeId');

  static String? nodeCredOf(Database db, String nodeId) {
    try {
      final row = db
          .select('SELECT v FROM sync_state WHERE k = ?;', [
            '$nodeCredPrefix$nodeId',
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

  /// Whether [nodeId] currently holds any pending link (`via` or optional
  /// `credential_id`) in `sync_state`.
  static bool hasNodeLinkRef(Database db, String nodeId) {
    try {
      return db.select(
        'SELECT 1 FROM sync_state WHERE k IN (?, ?) LIMIT 1;',
        ['$nodeViaPrefix$nodeId', '$nodeCredPrefix$nodeId'],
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

  static void clearForNode(Database db, String nodeId) {
    clearNodeVia(db, nodeId);
    clearNodeCred(db, nodeId);
    clearPendingNode(db, nodeId);
  }

  static void clearForServer(Database db, String serverId) {
    clearServerRoutes(db, serverId);
    clearLegacyJumpServer(db, serverId);
  }

  static void clearAll(Database db) {
    for (final prefix in const [
      nodeViaPrefix,
      nodeCredPrefix,
      serverRoutePrefix,
      pendingNodePrefix,
      pendingCredPrefix,
      legacyJumpServerPrefix,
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
    final droppedMonitorNodes = <String, String?>{};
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
            final serverDeletedAt =
                db
                        .select(
                          "SELECT deleted_at FROM tombstone WHERE tbl = 'server' AND row_id = ? LIMIT 1;",
                          [id],
                        )
                        .firstOrNull?['deleted_at']
                    as int?;
            int? tombstoneAt(int childUpdatedAt) {
              if (serverDeletedAt == null) return null;
              return serverDeletedAt > childUpdatedAt
                  ? serverDeletedAt
                  : childUpdatedAt + 1;
            }
            const nodeSync = SyncedTable('node');
            for (final row in db.select(
              'SELECT id, kind, url, updated_at FROM node WHERE owner_server_id = ?;',
              [id],
            )) {
              final nid = row['id'] as String;
              final kind = row['kind'] as String?;
              final childUpdatedAt = (row['updated_at'] as int?) ?? 0;
              if (kind == 'ssh') {
                forgottenSshNodes.add(nid);
              } else if (kind == 'monitor') {
                droppedMonitorNodes[nid] = row['url'] as String?;
              }
              PendingRefs.clearForNode(db, nid);
              final hasTombstone = db
                  .select(
                    "SELECT 1 FROM tombstone WHERE tbl = 'node' AND row_id = ? LIMIT 1;",
                    [nid],
                  )
                  .isNotEmpty;
              if (!hasTombstone) {
                nodeSync.tombstone(nid, at: tombstoneAt(childUpdatedAt));
              }
            }
            const credSync = SyncedTable('credential');
            for (final row in db.select(
              'SELECT id, updated_at FROM credential WHERE owner_server_id = ?;',
              [id],
            )) {
              final cid = row['id'] as String;
              final childUpdatedAt = (row['updated_at'] as int?) ?? 0;
              final hasTombstone = db
                  .select(
                    "SELECT 1 FROM tombstone WHERE tbl = 'credential' AND row_id = ? LIMIT 1;",
                    [cid],
                  )
                  .isNotEmpty;
              if (!hasTombstone) {
                credSync.tombstone(cid, at: tombstoneAt(childUpdatedAt));
              }
            }
          } else if (table == 'node') {
            final row = db
                .select(
                  'SELECT kind, url FROM node WHERE id = ? LIMIT 1;',
                  [id],
                )
                .firstOrNull;
            if (row?['kind'] == 'ssh') {
              forgottenSshNodes.add(id);
            } else if (row?['kind'] == 'monitor') {
              droppedMonitorNodes[id] = row?['url'] as String?;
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
    if (forgottenSshNodes.isNotEmpty) {
      final sshSnapshot = Set<String>.of(forgottenSshNodes);
      afterStoreCommit(() {
        if (!getIt.isRegistered<SettingStore>()) return;
        for (final nid in sshSnapshot) {
          if (ServerDependents.isNodeLive(nid)) continue;
          unawaited(
            forgetHostKeyFingerprints(
              nid,
              stamp: false,
              onlyIf: () => !ServerDependents.isNodeLive(nid),
            ),
          );
        }
      });
    }
    if (droppedMonitorNodes.isNotEmpty) {
      final snapshot = Map<String, String?>.of(droppedMonitorNodes);
      afterStoreCommit(() {
        for (final entry in snapshot.entries) {
          if (ServerDependents.isNodeLive(entry.key)) continue;
          unawaited(
            MonitorLoginDevices.dropForNode(entry.key, oldEndpoint: entry.value),
          );
        }
      });
    }
    return purgedTables;
  }
}
