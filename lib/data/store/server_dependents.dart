import 'dart:async';

import 'package:fl_lib/fl_lib.dart' show SqliteDb;
import 'package:server_box/core/monitor/monitor_login_devices.dart';
import 'package:server_box/core/ssh/host_keys.dart';
import 'package:server_box/data/store/entity_store.dart';
import 'package:server_box/data/store/pending_ref.dart';
import 'package:server_box/data/store/setting.dart';
import 'package:server_box/data/store/stores.dart' show getIt;
import 'package:sqlite3/sqlite3.dart';

/// The synced records that name one server, read before it goes.
final class ServerDependents {
  ServerDependents.of(Database db, String serverId)
    : _db = db,
      portForwards = _ids(
        db,
        'SELECT id FROM port_forward WHERE server_id = ?;',
        serverId,
      ),
      remoteDesktops = _ids(
        db,
        'SELECT id FROM remote_desktop_profile WHERE server_id = ?;',
        serverId,
      ),
      snippets = _ids(
        db,
        'SELECT snippet_id AS id FROM snippet_auto_run_on WHERE server_id = ?;',
        serverId,
      ),
      bmcTargets = [
        for (final row in db.select(
          'SELECT id, updated_at FROM bmc_target WHERE server_id = ?;',
          [serverId],
        ))
          (id: row['id'] as String, updatedAt: (row['updated_at'] as int?) ?? 0),
      ],
      ownedNodes = [
        for (final row in db.select(
          'SELECT id, kind, url, updated_at FROM node WHERE owner_server_id = ?;',
          [serverId],
        ))
          (
            id: row['id'] as String,
            kind: row['kind'] as String,
            url: row['url'] as String?,
            updatedAt: (row['updated_at'] as int?) ?? 0,
          ),
      ],
      ownedCredentials = [
        for (final row in db.select(
          'SELECT id, updated_at FROM credential WHERE owner_server_id = ?;',
          [serverId],
        ))
          (
            id: row['id'] as String,
            updatedAt: (row['updated_at'] as int?) ?? 0,
          ),
      ];

  final Database _db;

  /// Deleted with the server (`ON DELETE CASCADE`).
  final List<String> portForwards;
  final List<String> remoteDesktops;

  /// Owned route objects deleted with the server (`ON DELETE CASCADE`).
  final List<({String id, String kind, String? url, int updatedAt})> ownedNodes;
  final List<({String id, int updatedAt})> ownedCredentials;

  /// Lose the server from their auto-run list.
  final List<String> snippets;

  /// Lose their link to the server.
  final List<({String id, int updatedAt})> bmcTargets;

  /// Whether [nodeId] is currently a live (non-held, non-held-owner) row in `node`.
  ///
  /// Checked inside post-commit cleanup callbacks and queued host-key writes so
  /// a node that was promoted or restored later in the same transaction never
  /// loses its SSH host keys or Monitor device registration.
  static bool isNodeLive(String nodeId) {
    if (!SqliteDb.isOpen) return false;
    return SqliteDb.instance
        .select(
          'SELECT 1 FROM node n '
          'LEFT JOIN server s ON s.id = n.owner_server_id '
          'WHERE n.id = ? AND n.held = 0 '
          '  AND (s.id IS NULL OR s.held = 0) '
          'LIMIT 1;',
          [nodeId],
        )
        .isNotEmpty;
  }

  /// Queues SSH host-key fingerprint removal for [nodeId] only if it is no
  /// longer live when the queued write executes.
  static void forgetHostKeysIfGone(String nodeId, {bool stamp = true}) {
    if (!getIt.isRegistered<SettingStore>()) return;
    unawaited(
      forgetHostKeyFingerprints(
        nodeId,
        stamp: stamp,
        onlyIf: () => !isNodeLive(nodeId),
      ),
    );
  }

  /// Drops stored Monitor login devices for [nodeId] if it is no longer live.
  static void dropMonitorDevicesIfGone(String nodeId, {String? oldEndpoint}) {
    if (isNodeLive(nodeId)) return;
    unawaited(
      MonitorLoginDevices.dropForNode(nodeId, oldEndpoint: oldEndpoint),
    );
  }

  /// Records the server's deletion on each dependent, for both syncs: a
  /// tombstone for what goes with it, a stamp for what loses a reference to it,
  /// and post-commit SSH host-key / Monitor device cleanup for cascade-deleted
  /// owned nodes. Without the tombstones a peer still holding a forward,
  /// profile, or owned route reads its absence as an addition and puts it back.
  ///
  /// [at]: the deletion's time, the clock's when null. [keepNewerBmc]: a BMC
  /// target edited after [at] keeps its own stamp (a merge, where the
  /// deletion is another device's and may be older than an edit here).
  /// [recordOwned]: false when the server row is marked `held` instead of
  /// deleted, so its owned route rows survive until purged.
  /// [promotedNodeIds] / [promotedCredentialIds]: ids promoted to shared in
  /// the same restore so their pre-delete local stamps are preserved across the
  /// server cascade for LWW comparison in the subsequent node/credential merge.
  void recordDeletion({
    int? at,
    bool keepNewerBmc = false,
    bool recordOwned = true,
    bool stampHostKeys = true,
    Set<String> promotedNodeIds = const {},
    Set<String> promotedCredentialIds = const {},
  }) {
    const forwards = SyncedTable('port_forward');
    for (final id in portForwards) {
      forwards.tombstone(id, at: at);
    }
    const profiles = SyncedTable('remote_desktop_profile');
    for (final id in remoteDesktops) {
      profiles.tombstone(id, at: at);
    }
    const snippetSync = SyncedTable('snippet');
    for (final id in snippets) {
      snippetSync.stamp(id, at: at);
    }
    const bmcSync = SyncedTable('bmc_target');
    for (final bmc in bmcTargets) {
      final newer = keepNewerBmc && at != null && bmc.updatedAt > at;
      bmcSync.stamp(bmc.id, at: newer ? bmc.updatedAt : at);
    }
    if (!recordOwned) return;

    const nodeSync = SyncedTable('node');
    for (final node in ownedNodes) {
      // Clear pending refs before the cascade regardless of promotion: a
      // winning promoted node re-creates any unresolved refs in node merge,
      // while a losing stale backup leaves no orphaned entries behind.
      PendingRefs.clearForNode(_db, node.id);
      if (promotedNodeIds.contains(node.id)) {
        // Preserve this owned node's own pre-delete stamp across the server
        // cascade so a newer shared promotion still wins LWW in node merge
        // while an older stale backup record is rejected.
        if (node.updatedAt > 0) {
          nodeSync.tombstone(node.id, at: node.updatedAt);
        }
        continue;
      }
      nodeSync.tombstone(node.id, at: at);
    }
    const credSync = SyncedTable('credential');
    for (final cred in ownedCredentials) {
      if (promotedCredentialIds.contains(cred.id)) {
        if (cred.updatedAt > 0) {
          credSync.tombstone(cred.id, at: cred.updatedAt);
        }
        continue;
      }
      credSync.tombstone(cred.id, at: at);
    }
    if (ownedNodes.isEmpty) return;

    final sshNodes = <String>[
      for (final n in ownedNodes)
        if (n.kind == 'ssh') n.id,
    ];
    final monitorNodes = <String, String?>{
      for (final n in ownedNodes)
        if (n.kind == 'monitor') n.id: n.url,
    };
    if (sshNodes.isEmpty && monitorNodes.isEmpty) return;

    afterStoreCommit(() {
      for (final nid in sshNodes) {
        forgetHostKeysIfGone(nid, stamp: stampHostKeys);
      }
      for (final entry in monitorNodes.entries) {
        dropMonitorDevicesIfGone(entry.key, oldEndpoint: entry.value);
      }
    });
  }

  static List<String> _ids(Database db, String sql, String serverId) => db
      .select(sql, [serverId])
      .map((row) => row['id'] as String)
      .toSet()
      .toList();
}
