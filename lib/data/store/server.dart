import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:fl_pi_llm_ui/fl_pi_llm_ui.dart' show LlmStores;
import 'package:flutter/foundation.dart' show mapEquals;
import 'package:server_box/core/monitor/monitor_login_devices.dart';
import 'package:server_box/core/route/route_planner.dart';
import 'package:server_box/core/ssh/host_keys.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/legacy_spi.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/custom.dart';
import 'package:server_box/data/model/server/geo.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/system.dart';
import 'package:server_box/data/model/server/wol_cfg.dart';
import 'package:server_box/data/store/bmc_target.dart';
import 'package:server_box/data/store/connection_stats.dart';
import 'package:server_box/data/store/credential.dart';
import 'package:server_box/data/store/entity_store.dart';
import 'package:server_box/data/store/node.dart';
import 'package:server_box/data/store/pending_ref.dart';
import 'package:server_box/data/store/port_forward.dart';
import 'package:server_box/data/store/pve.dart';
import 'package:server_box/data/store/remote_desktop.dart';
import 'package:server_box/data/store/setting.dart';
import 'package:server_box/data/store/snippet.dart';
import 'package:server_box/data/store/stores.dart' show getIt;
import 'package:server_box/data/store/tailscale_account.dart';
import 'package:sqlite3/sqlite3.dart';

/// Servers, as rows in `server` plus `server_route`, `server_tag`,
/// `server_env`, and `server_disabled_cmd` (#2107).
class ServerStore extends EntityStore<Spi> {
  /// Legacy v52 `sync_state` prefixes, kept for m052 migration & test helpers.
  ///
  /// TODO(#2107): remove once v52 compatibility tests migrate.
  static const pendingProxySyncPrefix = 'pending_link:server_proxy:';
  static const pendingSshTailscaleSyncPrefix =
      'pending_link:server_ssh_tailscale:';
  static const pendingMonitorTailscaleSyncPrefix =
      'pending_link:server_monitor_tailscale:';

  ServerStore({
    this._credentials,
    this._nodes,
    this._portForwards,
    this._remoteDesktops,
    this._snippets,
    this._pve,
    this._bmcTargets,
  });

  final CredentialStore? _credentials;
  final NodeStore? _nodes;
  final PortForwardStore? _portForwards;
  final RemoteDesktopStore? _remoteDesktops;
  final SnippetStore? _snippets;
  final PveStore? _pve;
  final BmcTargetStore? _bmcTargets;

  CredentialStore get _credStore => _credentials ?? CredentialStore();
  NodeStore get _nodeStore => _nodes ?? NodeStore();

  bool _hasPve(String id) => db.select(
    'SELECT 1 FROM server_pve WHERE server_id = ?;',
    [id],
  ).isNotEmpty;

  @override
  String get table => 'server';

  @override
  bool get hasHeldColumn => true;

  @override
  String idOf(Spi item) => item.id;

  @override
  String? nameOf(Spi item) => item.name;

  @override
  Spi reconcile(Spi incoming) {
    if (fetchOneRaw(incoming.id) != null) return incoming;
    final named = fetch().where((server) => server.name == incoming.name);
    if (named.length != 1) return incoming;
    return incoming.copyWith(id: named.first.id);
  }

  @override
  List<Spi> readAll() {
    final rows = db.select('SELECT * FROM server WHERE held = 0;');
    if (rows.isEmpty) return const [];

    final tags = _group('SELECT server_id, tag FROM server_tag;', 'tag');
    final disabled = _group(
      'SELECT server_id, cmd_type FROM server_disabled_cmd;',
      'cmd_type',
    );
    final envs = _pairs(
      'SELECT server_id, key, value FROM server_env;',
      'key',
      'value',
    );
    final routesByServer = _readRoutesByServer();

    return [
      for (final row in rows)
        _toBaseSpi(
          row,
          tags: tags[row['id']],
          disabled: disabled[row['id']],
          envs: envs[row['id']],
          routes: routesByServer[row['id']] ?? const [],
        ),
    ];
  }

  Map<String, List<ServerRoute>> _readRoutesByServer() {
    final byServer = <String, List<(int ord, ServerRoute route)>>{};
    for (final row in db.select(
      'SELECT server_id, ord, node_id, enabled FROM server_route ORDER BY ord;',
    )) {
      final serverId = row['server_id'] as String;
      final ord = row['ord'] as int;
      final route = ServerRoute(
        nodeId: row['node_id'] as String,
        enabled: (row['enabled'] as int? ?? 1) == 1,
      );
      (byServer[serverId] ??= []).add((ord, route));
    }

    final pendingRoutes = PendingRefs.allServerRoutes(db);
    for (final entry in pendingRoutes.entries) {
      final list = byServer[entry.key] ??= [];
      for (final pr in entry.value) {
        if (!list.any((e) => e.$2.nodeId == pr.nodeId && e.$1 == pr.ord)) {
          list.add((pr.ord, ServerRoute(nodeId: pr.nodeId, enabled: pr.enabled)));
        }
      }
    }

    final out = <String, List<ServerRoute>>{};
    for (final entry in byServer.entries) {
      entry.value.sort((a, b) => a.$1.compareTo(b.$1));
      out[entry.key] = List.unmodifiable([for (final e in entry.value) e.$2]);
    }
    return out;
  }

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

  static Spi _toBaseSpi(
    Row row, {
    List<String>? tags,
    List<String>? disabled,
    Map<String, String>? envs,
    List<ServerRoute> routes = const [],
  }) {
    final fileTransport =
        SshFileTransport.values.firstWhereOrNull(
          (e) => e.name == row['ssh_file_transport'],
        ) ??
        SshFileTransport.sftp;
    final moshEnabled = (row['ssh_mosh_enabled'] as int? ?? 0) == 1;
    final moshPort = row['ssh_mosh_port'] as String?;
    final moshServerPath = row['ssh_mosh_server_path'] as String?;
    final moshPrediction =
        MoshPrediction.values.firstWhereOrNull(
          (e) => e.name == row['ssh_mosh_prediction'],
        ) ??
        MoshPrediction.adaptive;
    final usage = SshUsage(
      fileTransport: fileTransport,
      moshEnabled: moshEnabled,
      moshPort: moshPort,
      moshServerPath: moshServerPath,
      moshPrediction: moshPrediction,
    );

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
      routes: routes,
      dialMode: DialMode.tryFromName(row['dial_mode']),
      sshUsage: usage.isDefault ? null : usage,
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

  static ServerCustom? _customOf(Row row) {
    const strings = [
      'prefer_temp_dev',
      'logo_url',
      'net_dev',
      'script_dir',
    ];
    final tempIsCelsius = (row['temp_is_celsius'] as int) == 1;
    final diskCountsNetwork = (row['disk_counts_network'] as int) == 1;
    final geo = GeoCoord.tryNew(
      (row['geo_lat'] as num?)?.toDouble(),
      (row['geo_lon'] as num?)?.toDouble(),
    );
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

  // ---- Pending reference compatibility getters (TODO(#2107): remove in PR 5/7) ----

  /// Returns an unresolved SSH proxy node ID pending on [serverId]'s primary
  /// SSH route, or null if resolved.
  String? pendingProxyIdOf(String serverId) {
    final pendingVias = PendingRefs.allNodeVias(db);
    if (pendingVias.isEmpty) return null;
    final pendingTs = PendingRefs.pendingTailscaleAccountsByNodeId(db);
    for (final row in db.select(
      'SELECT n.id FROM server_route sr JOIN node n ON n.id = sr.node_id '
      "WHERE sr.server_id = ? AND n.kind = 'ssh' ORDER BY sr.ord;",
      [serverId],
    )) {
      final target = pendingVias[row['id'] as String];
      if (target != null && !pendingTs.containsKey(target)) {
        return target;
      }
    }
    return null;
  }

  /// Returns an unresolved SSH Tailscale account ID pending on [serverId].
  String? pendingSshTailscaleIdOf(String serverId) =>
      _pendingTailscaleAccountOf(serverId, 'ssh');

  /// Returns an unresolved Monitor Tailscale account ID pending on [serverId].
  String? pendingMonitorTailscaleIdOf(String serverId) =>
      _pendingTailscaleAccountOf(serverId, 'monitor');

  String? _pendingTailscaleAccountOf(String serverId, String nodeKind) {
    final pendingVias = PendingRefs.allNodeVias(db);
    if (pendingVias.isEmpty) return null;
    final pendingTs = PendingRefs.pendingTailscaleAccountsByNodeId(db);
    if (pendingTs.isEmpty) return null;
    for (final row in db.select(
      'SELECT n.id FROM server_route sr JOIN node n ON n.id = sr.node_id '
      'WHERE sr.server_id = ? AND n.kind = ? ORDER BY sr.ord;',
      [serverId, nodeKind],
    )) {
      final target = pendingVias[row['id'] as String];
      if (target != null && pendingTs.containsKey(target)) {
        return pendingTs[target];
      }
    }
    return null;
  }

  // ---- Write & atomic save ----

  /// Atomically writes [spi] together with its owned [credentials] and [nodes],
  /// then deletes any previously owned nodes/credentials of [spi.id] that are
  /// no longer referenced (each removed owned object gets its own tombstone).
  ///
  /// When [old] is provided, checks for concurrent modifications against the
  /// stored server before writing. Set [insideTransaction] when the caller
  /// already owns the outer `runStoreTransaction` and will invalidate caches
  /// after commit.
  void saveWithOwned(
    Spi spi, {
    Spi? old,
    Map<String, route.Credential>? expectedOwnedCredentials,
    Map<String, Node>? expectedOwnedNodes,
    List<route.Credential> credentials = const [],
    List<Node> nodes = const [],
    Map<String, TailscaleNode> pendingTailscaleNodes = const {},
    List<Node> deferredPendingNodes = const [],
    List<PendingViaRef> pendingViaRefs = const [],
    Set<String> clearedPendingViaNodeIds = const {},
    bool strict = true,
    bool insideTransaction = false,
  }) {
    try {
      runStoreTransaction(() {
        if (old != null) {
          _requireStored(old);
          _requireStoredOwned(
            old.id,
            expectedCredentials: expectedOwnedCredentials,
            expectedNodes: expectedOwnedNodes,
          );
        }
        final at = SyncClock.now();
        _writeWithOwnedInTx(
          spi,
          credentials: credentials,
          nodes: nodes,
          pendingTailscaleNodes: pendingTailscaleNodes,
          deferredPendingNodes: deferredPendingNodes,
          pendingViaRefs: pendingViaRefs,
          clearedPendingViaNodeIds: clearedPendingViaNodeIds,
          strict: strict,
          at: at,
        );
        synced.stamp(spi.id, at: at);
      });
    } on SqliteException catch (e) {
      if (e.extendedResultCode == 2067) {
        throw DuplicateNameException(spi.name);
      }
      rethrow;
    }
    if (!insideTransaction) {
      _credentials?.invalidate();
      _nodes?.invalidate();
      invalidate();
    }
  }

  void _writeWithOwnedInTx(
    Spi spi, {
    required List<route.Credential> credentials,
    required List<Node> nodes,
    Map<String, TailscaleNode> pendingTailscaleNodes = const {},
    List<Node> deferredPendingNodes = const [],
    List<PendingViaRef> pendingViaRefs = const [],
    Set<String> clearedPendingViaNodeIds = const {},
    required bool strict,
    required int at,
  }) {
    for (final c in credentials) {
      if (c.ownerServerId != spi.id) {
        throw ArgumentError.value(
          c.ownerServerId,
          'credentials[${c.id}].ownerServerId',
          'Expected owned credential belonging to server ${spi.id}',
        );
      }
    }
    for (final n in nodes) {
      if (n.ownerServerId != spi.id) {
        throw ArgumentError.value(
          n.ownerServerId,
          'nodes[${n.id}].ownerServerId',
          'Expected owned node belonging to server ${spi.id}',
        );
      }
    }
    if (pendingViaRefs.isNotEmpty) {
      final ownedById = {for (final n in nodes) n.id: n};
      for (final pvr in pendingViaRefs) {
        final node = ownedById[pvr.nodeId];
        if (node == null) {
          throw ArgumentError.value(
            pvr.nodeId,
            'pendingViaRefs.nodeId',
            'Expected node owned by server ${spi.id}',
          );
        }
        if (node.via != null) {
          throw ArgumentError.value(
            node.via,
            'nodes[${pvr.nodeId}].via',
            'Cannot set pendingViaRef on a node with a resolved via',
          );
        }
      }
    }

    // Materialize any lazy shared TailscaleNode(s) atomically inside the same
    // transaction so a rejected/rolled-back save leaves no orphan shared nodes.
    var effectiveNodes = nodes;
    if (pendingTailscaleNodes.isNotEmpty) {
      final remap = <String, String>{};
      for (final entry in pendingTailscaleNodes.entries) {
        final ensured = _nodeStore.ensureTailscaleNodeInTx(
          entry.value.accountId,
          accountName: entry.value.name,
          at: at,
        );
        if (ensured.id != entry.key) {
          remap[entry.key] = ensured.id;
        }
      }
      if (remap.isNotEmpty) {
        effectiveNodes = [
          for (final n in nodes) _remapOwnedNodeVia(n, remap),
        ];
      }
    }

    final credSync = SyncedTable('credential');
    final nodeSync = SyncedTable('node');

    _writeServerRowAndChildren(spi);

    // Read transaction-visible rows directly from SQLite for only the submitted
    // IDs (skipping empty write sets) so diff-skipping never acts on a stale
    // cache and save cost stays proportional to the server being saved.
    final storedCreds = credentials.isEmpty
        ? const <String, route.Credential>{}
        : _credStore.readByIds(credentials.map((c) => c.id));
    final storedNodes = effectiveNodes.isEmpty
        ? const <String, Node>{}
        : _nodeStore.readByIds(effectiveNodes.map((n) => n.id));

    for (final c in credentials) {
      final existing = storedCreds[c.id];
      if (existing != c) {
        _credStore.write(c);
        _credStore.writeLinks(c, strict: strict);
        credSync.stamp(c.id, at: at);
      }
    }
    final changedNodes = <Node>[];
    for (final n in effectiveNodes) {
      final existing = storedNodes[n.id];
      final reconcilePending =
          (n.via != null || clearedPendingViaNodeIds.contains(n.id)) &&
          PendingRefs.hasNodeLinkRef(db, n.id);
      if (existing != n || reconcilePending) {
        changedNodes.add(n);
        _nodeStore.write(n);
      }
    }
    for (final n in changedNodes) {
      _nodeStore.writeLinks(
        n,
        strict: strict,
        preservePendingVia: !clearedPendingViaNodeIds.contains(n.id),
      );
      nodeSync.stamp(n.id, at: at);
    }

    for (final pendingNode in deferredPendingNodes) {
      PendingRefs.setPendingNode(db, pendingNode.id, pendingNode.toJson());
    }
    if (pendingViaRefs.isNotEmpty) {
      final stampedNodeIds = {for (final n in changedNodes) n.id};
      for (final pvr in pendingViaRefs) {
        final prev = PendingRefs.nodeViaOf(db, pvr.nodeId);
        PendingRefs.setNodeVia(db, pvr.nodeId, pvr.targetNodeId);
        if (prev != pvr.targetNodeId && stampedNodeIds.add(pvr.nodeId)) {
          nodeSync.stamp(pvr.nodeId, at: at);
        }
      }
    }

    _writeServerRoutes(spi.id, spi.routes, strict: strict);
    final cleaned = cleanupOrphanedOwned(spi.id, at: at);
    if (cleaned.sshNodes.isNotEmpty || cleaned.monitorNodes.isNotEmpty) {
      final sshNodes = Set<String>.of(cleaned.sshNodes);
      final monitorNodes = Map<String, String?>.of(cleaned.monitorNodes);
      afterStoreCommit(() {
        _scheduleForgetHostKeys(sshNodes);
        _scheduleDropMonitorDevices(monitorNodes);
      });
    }
  }

  static Node _remapOwnedNodeVia(Node node, Map<String, String> remap) {
    final via = node.via;
    if (via == null) return node;
    final mapped = remap[via];
    if (mapped == null) return node;
    return switch (node) {
      SshNode n => SshNode(
        id: n.id,
        name: n.name,
        ownerServerId: n.ownerServerId,
        host: n.host,
        port: n.port,
        credentialId: n.credentialId,
        via: mapped,
        legacyAlgorithms: n.legacyAlgorithms,
        controlPath: n.controlPath,
      ),
      MonitorNode n => MonitorNode(
        id: n.id,
        name: n.name,
        ownerServerId: n.ownerServerId,
        url: n.url,
        credentialId: n.credentialId,
        certSha256: n.certSha256,
        allowInsecure: n.allowInsecure,
        via: mapped,
      ),
      ProxyNode n => ProxyNode(
        id: n.id,
        name: n.name,
        ownerServerId: n.ownerServerId,
        type: n.type,
        host: n.host,
        port: n.port,
        credentialId: n.credentialId,
        via: mapped,
      ),
      TailscaleNode() || TailcatNode() || CommandNode() || LocalNode() => node,
    };
  }

  @override
  void put(Spi item) {
    super.put(item);
    _nodes?.invalidate();
    _credentials?.invalidate();
  }

  /// Persists a pre-v53 [LegacySpiData] record by lifting its connection fields
  /// into owned/shared route objects and `server_route` entries.
  ///
  /// Used by legacy import/restore paths and migration tests.
  /// TODO(#2107): remove once legacy backup/import compatibility is retired.
  void saveLegacy(LegacySpiData data, {bool strict = true}) {
    try {
      runStoreTransaction(() {
        final at = SyncClock.now();
        _writeServerRowAndChildren(data.base);
        _applyLegacyLiftData(data, strict: strict, at: at);
        synced.stamp(data.base.id, at: at);
      });
    } on SqliteException catch (e) {
      if (e.extendedResultCode == 2067) {
        throw DuplicateNameException(data.base.name);
      }
      rethrow;
    }
    _nodes?.invalidate();
    _credentials?.invalidate();
    invalidate();
  }

  /// Replaces all servers with lifted pre-v53 [items] (used by v1 backup
  /// restore), topologically sorted by `jumpIds`.
  ///
  /// TODO(#2107): remove with [BackupV1Restore].
  bool replaceAllLegacy(
    Iterable<LegacySpiData> items, {
    bool notify = true,
    bool fromSync = false,
    Map<String, String>? outIdMap,
    List<String>? outFinalIds,
  }) {
    try {
      runStoreTransaction(() {
        final at = SyncClock.now();
        final nodeSync = SyncedTable('node');
        final credSync = SyncedTable('credential');
        for (final row in db.select(
          'SELECT id FROM node WHERE owner_server_id IS NOT NULL;',
        )) {
          final nid = row['id'] as String;
          PendingRefs.clearForNode(db, nid);
          nodeSync.tombstone(nid, at: at);
        }
        for (final row in db.select(
          'SELECT id FROM credential WHERE owner_server_id IS NOT NULL;',
        )) {
          credSync.tombstone(row['id'] as String, at: at);
        }
        for (final id in keys()) {
          synced.tombstone(id, at: at);
        }
        db.execute('DELETE FROM $table;');
        onClearedInTransaction();

        // Reserve all explicit non-empty backup IDs before name matching so a
        // name-reconciled server can never steal an ID that belongs to another
        // server in the same backup.
        final itemList = items.toList();
        final backupIds = <String>{
          for (final item in itemList)
            if (item.base.id.isNotEmpty) item.base.id,
        };
        final idRemap = <String, String>{};
        final assignedIds = <String>{};
        final resolvedItems = <LegacySpiData>[];
        for (final item in itemList) {
          final originalId = item.base.id;
          var resolvedBase = reconcile(item.base);
          if (resolvedBase.id != originalId &&
              (backupIds.contains(resolvedBase.id) ||
                  assignedIds.contains(resolvedBase.id))) {
            resolvedBase = item.base;
          }
          if (resolvedBase.id.isEmpty ||
              !assignedIds.add(resolvedBase.id)) {
            String fresh;
            do {
              fresh = ShortId.generate();
            } while (backupIds.contains(fresh) || !assignedIds.add(fresh));
            resolvedBase = resolvedBase.copyWith(id: fresh);
          }
          if (originalId.isNotEmpty) {
            idRemap[originalId] = resolvedBase.id;
          }
          outFinalIds?.add(resolvedBase.id);
          resolvedItems.add(item.copyWith(base: resolvedBase));
        }
        outIdMap?.addAll(idRemap);

        final remapped = <LegacySpiData>[
          for (final item in resolvedItems)
            if (item.ssh case final ssh? when ssh.resolvedJumpIds.isNotEmpty)
              item.copyWith(
                ssh: () => ssh.copyWith(
                  jumpIds: () => [
                    for (final jid in ssh.resolvedJumpIds) idRemap[jid] ?? jid,
                  ],
                ),
              )
            else
              item,
        ];

        for (final item in remapped) {
          _writeServerRowAndChildren(item.base);
          synced.stamp(item.base.id, at: at);
        }
        for (final item in _topologicalLegacyOrder(remapped)) {
          _applyLegacyLiftData(item, strict: false, at: at);
        }
      });
    } catch (_) {
      dropCache();
      rethrow;
    } finally {
      _nodes?.dropCache();
      _credentials?.dropCache();
    }
    if (notify) {
      _nodes?.invalidate(fromSync: fromSync);
      _credentials?.invalidate(fromSync: fromSync);
      invalidate(fromSync: fromSync);
    }
    return true;
  }

  /// Merges a pre-v53 `spis` backup map using the same LWW rules as
  /// [EntityStore.merge], lifting each winning legacy record into route rows.
  ///
  /// TODO(#2107): remove once pre-v53 backup restore is retired.
  bool mergeLegacy(
    Map<String, Object?> backupData, {
    required bool force,
    bool notify = true,
    Set<String>? appliedIds,
    bool byName = true,
  }) {
    final incoming = EntityStore.parseTimestamps(
      backupData[EntityStore.lastModKey],
    );
    final current = timestamps;
    final records = backupData.keys
        .where((k) => !k.startsWith(StoreDefaults.prefixKey))
        .toSet();

    var changed = false;
    runStoreTransaction(() {
      final pendingLegacy = <(LegacySpiData data, int at)>[];
      final writtenRoutes = <Spi>[];
      for (final id in {...records, ...current.keys}) {
        final bakTs = incoming[id];
        final known = current.containsKey(id);
        if (!force && known && (bakTs ?? 0) <= (current[id] ?? 0)) continue;
        final at = bakTs ?? SyncClock.now();

        if (!records.contains(id)) {
          if (!known || bakTs == null) continue;
          final snippetIds = db
              .select(
                'SELECT snippet_id AS id FROM snippet_auto_run_on WHERE server_id = ?;',
                [id],
              )
              .map((row) => row['id'] as String)
              .toSet();
          final linkedBmcs = [
            for (final row in db.select(
              'SELECT id, updated_at FROM bmc_target WHERE server_id = ?;',
              [id],
            ))
              (
                id: row['id'] as String,
                updatedAt: (row['updated_at'] as int?) ?? 0,
              ),
          ];
          for (final row in db.select(
            'SELECT id FROM port_forward WHERE server_id = ?;',
            [id],
          )) {
            final pfId = row['id'] as String;
            db.execute(
              'INSERT OR REPLACE INTO tombstone (tbl, row_id, deleted_at) VALUES (?, ?, ?);',
              ['port_forward', pfId, at],
            );
          }
          final snippetSync = SyncedTable('snippet');
          for (final snippetId in snippetIds) {
            snippetSync.stamp(snippetId, at: at);
          }
          if (linkedBmcs.isNotEmpty) {
            final bmcSync = SyncedTable('bmc_target');
            for (final bmc in linkedBmcs) {
              final stampAt = !force && bmc.updatedAt > at ? bmc.updatedAt : at;
              bmcSync.stamp(bmc.id, at: stampAt);
            }
          }
          if (hasHeldColumn && HeldRows.isReferenced(db, table, id)) {
            HeldRows.markHeld(db, table, id);
          } else {
            db.execute('DELETE FROM $table WHERE $idColumn = ?;', [id]);
            PendingRefs.clearForServer(db, id);
          }
          synced.tombstone(id, at: at);
          appliedIds?.add(id);
          changed = true;
          continue;
        }

        final raw = backupData[id];
        if (raw is! Map) continue;
        final json = Map<String, dynamic>.from(raw);
        final idLess = json['id'] == null;
        if (idLess) json['id'] = id;

        final rawRoutes = json['routes'];
        if (rawRoutes is List && rawRoutes.isNotEmpty) {
          final item = fromJson(json);
          if (item == null) continue;
          try {
            final resolved =
                byName && (force || idLess) ? reconcile(item) : item;
            runStoreTransaction(() {
              write(resolved);
              synced.stamp(resolved.id, at: at);
            });
            writtenRoutes.add(resolved);
            appliedIds?.add(resolved.id);
            changed = true;
          } on SqliteException catch (e) {
            Loggers.app.warning('Restore skipped $table/$id', e);
          }
          continue;
        }

        final LegacySpiData legacy;
        try {
          legacy = LegacySpiData.fromJson(json);
        } catch (e, s) {
          Loggers.app.warning('Failed to parse legacy server record $id', e, s);
          continue;
        }
        if (!legacy.hasLegacyConnectionFields) {
          try {
            final resolved =
                byName && (force || idLess) ? reconcile(legacy.base) : legacy.base;
            runStoreTransaction(() {
              write(resolved);
              synced.stamp(resolved.id, at: at);
            });
            writtenRoutes.add(resolved);
            appliedIds?.add(resolved.id);
            changed = true;
          } on SqliteException catch (e) {
            Loggers.app.warning('Restore skipped $table/$id', e);
          }
          continue;
        }
        final resolvedBase =
            byName && (force || idLess) ? reconcile(legacy.base) : legacy.base;
        pendingLegacy.add((legacy.copyWith(base: resolvedBase), at));
      }

      // Link winning route-native servers first so legacy jump dependants in
      // the same batch resolve against the updated routes.
      for (final item in writtenRoutes) {
        writeLinks(item);
      }
      if (pendingLegacy.isNotEmpty) {
        final atById = {for (final e in pendingLegacy) e.$1.base.id: e.$2};
        final ordered = _topologicalLegacyOrder([
          for (final e in pendingLegacy) e.$1,
        ]);
        for (final item in ordered) {
          final at = atById[item.base.id] ?? SyncClock.now();
          try {
            // Keep each legacy server's base write, route lift, and stamp
            // inside one per-record savepoint so one malformed row (e.g. an
            // out-of-range port) rolls back cleanly without aborting valid
            // records in the same restore.
            runStoreTransaction(() {
              _writeServerRowAndChildren(item.base);
              _applyLegacyLiftData(
                item,
                strict: false,
                at: at,
                respectExistingStamps: !force,
              );
              synced.stamp(item.base.id, at: at);
            });
            appliedIds?.add(item.base.id);
            changed = true;
          } on SqliteException catch (e) {
            _nodes?.dropCache();
            _credentials?.dropCache();
            Loggers.app.warning(
              'Restore skipped legacy $table/${item.base.id}',
              e,
            );
          }
        }
      }
    });
    if (changed) {
      dropCache();
      _nodes?.dropCache();
      _credentials?.dropCache();
      if (notify) {
        _nodes?.invalidate(fromSync: !force);
        _credentials?.invalidate(fromSync: !force);
        invalidate(fromSync: !force);
      }
    }
    return changed;
  }

  static List<LegacySpiData> _topologicalLegacyOrder(
    List<LegacySpiData> items,
  ) {
    if (items.length <= 1) return items;
    final byId = <String, LegacySpiData>{
      for (final item in items) item.base.id: item,
    };
    final ordered = <LegacySpiData>[];
    final state = <String, int>{}; // 0/null = unvisited, 1 = visiting, 2 = done

    void visit(String id) {
      final st = state[id];
      if (st == 2 || st == 1) return;
      state[id] = 1;
      final item = byId[id];
      if (item != null) {
        for (final jumpId in item.resolvedJumpIds) {
          if (byId.containsKey(jumpId)) visit(jumpId);
        }
        ordered.add(item);
      }
      state[id] = 2;
    }

    for (final item in items) {
      visit(item.base.id);
    }
    return ordered;
  }

  @override
  void write(Spi item) {
    _writeServerRowAndChildren(item);
  }

  void _writeServerRowAndChildren(Spi item) {
    final custom = item.custom;
    final usage = item.sshUsage;
    const columns = [
      'id',
      'name',
      'auto_connect',
      'system_type',
      'held',
      'dial_mode',
      'ssh_file_transport',
      'ssh_mosh_enabled',
      'ssh_mosh_port',
      'ssh_mosh_server_path',
      'ssh_mosh_prediction',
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
    ];
    upsert(columns, [
      item.id,
      item.name,
      item.autoConnect ? 1 : 0,
      item.customSystemType?.name,
      0,
      item.dialMode?.name,
      usage?.fileTransport.name,
      (usage?.moshEnabled ?? false) ? 1 : 0,
      usage?.moshPort,
      usage?.moshServerPath,
      usage?.moshPrediction.name,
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
    ]);

    for (final t in const [
      'server_tag',
      'server_env',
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
    for (final cmd in item.disabledCmdTypes ?? const <String>[]) {
      db.execute('INSERT OR IGNORE INTO server_disabled_cmd VALUES (?, ?);', [
        item.id,
        cmd,
      ]);
    }
  }

  @override
  void writeLinks(Spi item, {bool strict = false}) {
    _writeServerRoutes(item.id, item.routes, strict: strict);
    if (strict) {
      final cleaned = cleanupOrphanedOwned(item.id, at: SyncClock.now());
      _scheduleForgetHostKeys(cleaned.sshNodes);
      _scheduleDropMonitorDevices(cleaned.monitorNodes);
    }
    _nodes?.dropCache();
    _credentials?.dropCache();
  }

  void _applyLegacyLiftData(
    LegacySpiData data, {
    required bool strict,
    required int at,
    bool respectExistingStamps = false,
  }) {
    final serverId = data.base.id;
    final sshNodesBefore = sshNodeAddressesOf(serverId);
    final credSync = SyncedTable('credential');
    final nodeSync = SyncedTable('node');
    final existingCredTs =
        respectExistingStamps ? _credStore.timestamps : const <String, int>{};
    final existingNodeTs =
        respectExistingStamps ? _nodeStore.timestamps : const <String, int>{};
    bool canOverwriteDerived(String tbl, String objId) {
      if (!respectExistingStamps) return true;
      final existingTs =
          (tbl == 'credential' ? existingCredTs : existingNodeTs)[objId];
      return existingTs == null || at > existingTs;
    }

    final existingPendingProxy = pendingProxyIdOf(serverId);
    final existingPendingSshTs = pendingSshTailscaleIdOf(serverId);
    final existingPendingMonTs = pendingMonitorTailscaleIdOf(serverId);

    final enforceFk =
        (db.select('PRAGMA foreign_keys;').firstOrNull?['foreign_keys']
                as int? ??
            0) !=
        0;

    bool proxyAvailable(String proxyId) {
      final exists = db.select(
        "SELECT 1 FROM node WHERE id = ? AND kind = 'proxy' AND held = 0;",
        [proxyId],
      ).isNotEmpty;
      if (exists) return true;
      if (strict && enforceFk && proxyId != existingPendingProxy) {
        // Force FK check at commit for newly-entered missing proxyId.
        return true;
      }
      return false;
    }

    String? tailscaleNameFor(String accountId, {required bool isSsh}) {
      final row = db
          .select(
            'SELECT name FROM tailscale_account WHERE id = ? AND held = 0;',
            [accountId],
          )
          .firstOrNull;
      if (row != null) return row['name'] as String;
      final existingPending =
          isSsh ? existingPendingSshTs : existingPendingMonTs;
      if (strict && enforceFk && accountId != existingPending) {
        // Trigger SQLite FK check by trying to write a TailscaleNode for it.
        return 'tailscale-$accountId';
      }
      return null;
    }

    // Track which Tailscale account belongs to SSH vs Monitor during lookup.
    final sshTsId = data.ssh?.tailscaleAccountId?.trim();
    final lifted = LegacySpi.liftData(
      data,
      resolveJumpNodes: dialableSshNodeIdsOf,
      proxyExists: proxyAvailable,
      tailscaleAccountName: (accountId) =>
          tailscaleNameFor(accountId, isSsh: accountId == sshTsId),
    );

    // Ensure `sshUsage` derived from legacy SSH fields is persisted on the row.
    _writeServerRowAndChildren(lifted.spi);

    // 1. Ensure shared TailscaleNode(s) exist.
    for (final tsNode in lifted.sharedTailscaleNodes) {
      final existing = db
          .select('SELECT id, held FROM node WHERE id = ?;', [tsNode.id])
          .firstOrNull;
      if ((existing == null || (existing['held'] as int? ?? 0) == 1) &&
          canOverwriteDerived('node', tsNode.id)) {
        final uniqueName = _uniqueSharedNodeName(tsNode.name ?? 'tailscale');
        final toWrite = tsNode.copyWith(name: () => uniqueName);
        _nodeStore.write(toWrite);
        _nodeStore.writeLinks(toWrite, strict: strict);
        nodeSync.stamp(toWrite.id, at: at);
      }
    }

    // 2. Write owned credentials (never overwriting a promoted shared one or a
    // newer local edit on non-force merge).
    // One unchanged since the last lift is neither written nor stamped: a
    // stamp is an edit every peer takes over its own.
    _credStore.dropCache();
    _nodeStore.dropCache();
    for (final cred in lifted.credentials) {
      if (_isSharedRow('credential', cred.id)) continue;
      if (!canOverwriteDerived('credential', cred.id)) continue;
      if (_credStore.fetchOneRaw(cred.id) == cred) continue;
      _credStore.write(cred);
      _credStore.writeLinks(cred, strict: strict);
      credSync.stamp(cred.id, at: at);
    }

    // 3. Write owned nodes (never overwriting a promoted shared one or a newer
    // local edit on non-force merge).
    final pendingViaByNode = {
      for (final pvr in lifted.pendingViaRefs) pvr.nodeId: pvr.targetNodeId,
    };
    final writtenNodes = <Node>[];
    for (final node in lifted.nodes) {
      if (_isSharedRow('node', node.id)) continue;
      if (!canOverwriteDerived('node', node.id)) continue;
      if (_nodeStore.fetchOneRaw(node.id) == node &&
          !PendingRefs.hasNodeLinkRef(db, node.id) &&
          !pendingViaByNode.containsKey(node.id)) {
        continue;
      }
      _nodeStore.write(node);
      writtenNodes.add(node);
    }
    final writtenNodeIds = {for (final node in writtenNodes) node.id};
    for (final node in writtenNodes) {
      _nodeStore.writeLinks(node, strict: strict);
      nodeSync.stamp(node.id, at: at);
    }

    // 4. Persist pending via refs & pending Tailscale nodes from the lift.
    for (final pendingTs in lifted.pendingTailscaleNodes) {
      if (!respectExistingStamps ||
          lifted.pendingViaRefs.any(
            (pvr) =>
                pvr.targetNodeId == pendingTs.id &&
                writtenNodeIds.contains(pvr.nodeId),
          )) {
        PendingRefs.setPendingNode(db, pendingTs.id, pendingTs.toJson());
      }
    }
    for (final pvr in lifted.pendingViaRefs) {
      if (respectExistingStamps && !writtenNodeIds.contains(pvr.nodeId)) {
        continue;
      }
      PendingRefs.setNodeVia(db, pvr.nodeId, pvr.targetNodeId);
    }

    // 5. Write server_route rows.
    _writeServerRoutes(serverId, lifted.spi.routes, strict: strict);

    // 6. Clean up owned nodes/credentials left unreferenced after this save.
    // The host did not change with the nodes the legacy fields lift to: their
    // keys move to the nodes that replace them, and v52's `serverId::*` too.
    final cleaned = cleanupOrphanedOwned(
      serverId,
      at: at,
      mayDelete: respectExistingStamps ? canOverwriteDerived : null,
    );
    _scheduleDropMonitorDevices(cleaned.monitorNodes);
    rehomeLiftedHostKeys(serverId, sshNodesBefore);

    _nodes?.dropCache();
    _credentials?.dropCache();
  }

  /// The SSH nodes a server going through [jumpServerId] goes via
  /// ([LegacySpi.dialableSshNodeIds]).
  ///
  /// TODO(#2107): remove with the legacy `Spi` fields (PR 7).
  List<String> dialableSshNodeIdsOf(String jumpServerId) =>
      LegacySpi.dialableSshNodeIds([
        for (final r in db.select(
          'SELECT sr.node_id, sr.enabled FROM server_route sr '
          'JOIN node n ON n.id = sr.node_id '
          "WHERE sr.server_id = ? AND n.kind = 'ssh' AND n.held = 0 "
          'ORDER BY sr.ord;',
          [jumpServerId],
        ))
          ServerRoute(
            nodeId: r['node_id'] as String,
            enabled: (r['enabled'] as int? ?? 1) == 1,
          ),
      ]);

  bool _isSharedRow(String tbl, String id) => db.select(
    'SELECT 1 FROM $tbl WHERE id = ? AND owner_server_id IS NULL AND held = 0;',
    [id],
  ).isNotEmpty;

  String _uniqueSharedNodeName(String base) {
    bool taken(String candidate) => db.select(
      'SELECT 1 FROM node WHERE name = ? AND held = 0;',
      [candidate],
    ).isNotEmpty;
    if (!taken(base)) return base;
    for (var n = 2; ; n++) {
      final candidate = '$base ($n)';
      if (!taken(candidate)) return candidate;
    }
  }

  void _writeServerRoutes(
    String serverId,
    List<ServerRoute> routes, {
    required bool strict,
  }) {
    db.execute('DELETE FROM server_route WHERE server_id = ?;', [serverId]);
    final pending = <PendingServerRoute>[];
    final enforceFk =
        (db.select('PRAGMA foreign_keys;').firstOrNull?['foreign_keys']
                as int? ??
            0) !=
        0;
    for (var i = 0; i < routes.length; i++) {
      final r = routes[i];
      if (!strict && enforceFk) {
        final exists = db.select(
          'SELECT 1 FROM node WHERE id = ? AND held = 0;',
          [r.nodeId],
        ).isNotEmpty;
        if (!exists) {
          pending.add(
            PendingServerRoute(ord: i, nodeId: r.nodeId, enabled: r.enabled),
          );
          continue;
        }
      }
      db.execute(
        'INSERT INTO server_route (server_id, ord, node_id, enabled) '
        'VALUES (?, ?, ?, ?);',
        [serverId, i, r.nodeId, r.enabled ? 1 : 0],
      );
    }
    PendingRefs.setServerRoutes(db, serverId, pending);
  }

  /// Deletes owned nodes and owned credentials belonging to [serverId] that
  /// are no longer referenced by any `server_route` (disabled routes included)
  /// or any other `node.via`, writing an individual tombstone for each removed
  /// sync root. Returns the deleted `SshNode` IDs so callers can forget their
  /// host keys.
  ///
  /// [mayDelete] keeps a row it refuses: a synced op older than the row's own
  /// stamp removes nothing the row's own edit has not seen.
  ({
    Set<String> sshNodes,
    Map<String, String?> monitorNodes,
    bool nodesChanged,
    bool credentialsChanged,
  })
  cleanupOrphanedOwned(
    String serverId, {
    required int at,
    bool Function(String table, String id)? mayDelete,
  }) {
    final nodeSync = SyncedTable('node');
    final credSync = SyncedTable('credential');
    final deletedSshNodes = <String>{};
    final deletedMonitorNodes = <String, String?>{};
    var deletedAnyNode = false;
    var deletedAnyCred = false;

    // Iteratively drop unreferenced owned nodes (so dropping a destination
    // node also frees an owned CommandNode / TailcatNode it pointed at).
    var progress = true;
    while (progress) {
      progress = false;
      final orphans = db
          .select(
            'SELECT n.id, n.kind, n.url FROM node n '
            'WHERE n.owner_server_id = ? AND n.held = 0 '
            '  AND NOT EXISTS (SELECT 1 FROM server_route sr WHERE sr.node_id = n.id) '
            '  AND NOT EXISTS (SELECT 1 FROM node other WHERE other.via = n.id);',
            [serverId],
          )
          .map(
            (r) => (
              id: r['id'] as String,
              kind: r['kind'] as String,
              url: r['url'] as String?,
            ),
          )
          .toList();
      for (final o in orphans) {
        if (mayDelete?.call('node', o.id) == false) continue;
        if (o.kind == 'ssh') deletedSshNodes.add(o.id);
        if (o.kind == 'monitor') deletedMonitorNodes[o.id] = o.url;
        db.execute('DELETE FROM node WHERE id = ?;', [o.id]);
        PendingRefs.clearForNode(db, o.id);
        nodeSync.tombstone(o.id, at: at);
        deletedAnyNode = true;
        progress = true;
      }
    }

    final orphanCreds = db
        .select(
          'SELECT c.id FROM credential c '
          'WHERE c.owner_server_id = ? AND c.held = 0 '
          '  AND NOT EXISTS (SELECT 1 FROM node n WHERE n.credential_id = c.id);',
          [serverId],
        )
        .map((r) => r['id'] as String)
        .toList();
    for (final cid in orphanCreds) {
      if (mayDelete?.call('credential', cid) == false) continue;
      db.execute('DELETE FROM credential WHERE id = ?;', [cid]);
      credSync.tombstone(cid, at: at);
      deletedAnyCred = true;
    }
    return (
      sshNodes: deletedSshNodes,
      monitorNodes: deletedMonitorNodes,
      nodesChanged: deletedAnyNode,
      credentialsChanged: deletedAnyCred,
    );
  }

  /// A [RoutePlanner] over what is stored now.
  RoutePlanner routePlanner() => RoutePlanner(
    nodesById: {for (final n in _nodeStore.fetch()) n.id: n},
    credentialsById: {for (final c in _credStore.fetch()) c.id: c},
    tailscaleAccountsById: {
      for (final a in getIt<TailscaleAccountStore>().fetch()) a.id: a,
    },
    heldNodeIds: HeldRows.heldIds(db, 'node'),
    heldCredentialIds: HeldRows.heldIds(db, 'credential'),
    heldTailscaleAccountIds: HeldRows.heldIds(db, 'tailscale_account'),
    pendingNodeVias: PendingRefs.allNodeVias(db),
    pendingNodeCreds: PendingRefs.allNodeCreds(db),
  );

  /// The SSH nodes [serverId]'s routes go to, owned or shared, held or not:
  /// where its host keys are filed.
  List<String> sshNodeIdsOf(String serverId) =>
      sshNodeAddressesOf(serverId).keys.toList();

  /// [sshNodeIdsOf], each with the `host:port` it dials.
  Map<String, String> sshNodeAddressesOf(String serverId) => {
    for (final row in db.select(
      'SELECT DISTINCT n.id, n.host, n.port FROM server_route sr '
      'JOIN node n ON n.id = sr.node_id '
      "WHERE sr.server_id = ? AND n.kind = 'ssh' ORDER BY n.id;",
      [serverId],
    ))
      row['id'] as String: '${row['host']}:${row['port']}',
  };

  /// The servers routing to each SSH node.
  Map<String, Set<String>> serversBySshNode() {
    final out = <String, Set<String>>{};
    for (final row in db.select(
      'SELECT DISTINCT sr.node_id, sr.server_id FROM server_route sr '
      "JOIN node n ON n.id = sr.node_id WHERE n.kind = 'ssh';",
    )) {
      (out[row['node_id'] as String] ??= {}).add(row['server_id'] as String);
    }
    return out;
  }

  /// Moves the host keys [serverId]'s SSH nodes held before a save
  /// ([before], from [sshNodeAddressesOf]) onto the nodes replacing them at
  /// the same address, and v52's `serverId::*` (or [formerId]'s) onto every
  /// node; a deleted node whose address is gone takes its keys with it, while
  /// a node that still exists in `node` (shared, still referenced as a hop, or
  /// spared by LWW) keeps its keys intact. In the caller's transaction, so a
  /// save rolled back moves nothing.
  ///
  /// TODO(#2107): remove with the legacy `Spi` fields (PR 7).
  void rehomeLiftedHostKeys(
    String serverId,
    Map<String, String> before, {
    String? formerId,
    bool stamp = true,
  }) {
    if (!getIt.isRegistered<SettingStore>()) return;
    final after = sshNodeAddressesOf(serverId);
    final removedFromServer = [
      for (final id in before.keys)
        if (!after.containsKey(id)) id,
    ];
    final stillAlive = <String>{
      if (removedFromServer.isNotEmpty)
        for (final row in db.select(
          'SELECT id FROM node WHERE id IN '
          '(${List.filled(removedFromServer.length, '?').join(', ')});',
          removedFromServer,
        ))
          row['id'] as String,
    };
    final move = <String, List<String>>{
      for (final id in {serverId, ?formerId}) id: after.keys.toList(),
    };
    final copyOnly = <String, List<String>>{};
    for (final id in removedFromServer) {
      final address = before[id]!;
      final matching = [
        for (final MapEntry(key: home, value: at) in after.entries)
          if (at == address) home,
      ];
      if (stillAlive.contains(id)) {
        if (matching.isNotEmpty) copyOnly[id] = matching;
      } else {
        move[id] = matching;
      }
    }
    rehomeHostKeys(move, copyOnly: copyOnly, stamp: stamp);
  }

  static void _scheduleForgetHostKeys(Iterable<String> sshNodeIds) {
    if (sshNodeIds.isEmpty || !getIt.isRegistered<SettingStore>()) return;
    for (final nid in sshNodeIds) {
      unawaited(forgetHostKeyFingerprints(nid));
    }
  }

  static void _scheduleDropMonitorDevices(Map<String, String?> monitorNodes) {
    if (monitorNodes.isEmpty) return;
    final snapshot = Map<String, String?>.of(monitorNodes);
    afterStoreCommit(() {
      for (final entry in snapshot.entries) {
        unawaited(
          MonitorLoginDevices.dropForNode(entry.key, oldEndpoint: entry.value),
        );
      }
    });
  }

  @override
  void onClearedInTransaction() {
    PendingRefs.clearAll(db);
  }

  @override
  Map<String, dynamic> toJson(Spi item) {
    final effective = item.sshUsage?.isDefault == true
        ? item.copyWith(sshUsage: null)
        : item;
    return effective.toJson();
  }

  @override
  Spi decodeJson(Map<String, dynamic> json) => Spi.fromJson(json);

  // ---- Tags ----

  List<String> allTags() => db
      .select('SELECT DISTINCT tag FROM server_tag ORDER BY tag;')
      .map((r) => r['tag'] as String)
      .toList();

  void renameTag(String from, String to) {
    if (from == to) return;
    runStoreTransaction(() {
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

  void removeTag(String tag) {
    runStoreTransaction(() {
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

  // ---- Delete impact & transitive closure deletion (#2107 Semantics) ----

  /// Reports which other servers depend (transitively through `node.via`) on
  /// [serverId]'s owned destination nodes, and which of those would be left
  /// with no enabled route after [serverId] is deleted.
  ({
    Set<String> affectedServerIds,
    Set<String> serversLeftWithoutEnabledRoute,
  })
  dependantsOf(String serverId) => dependantsOfMany([serverId]);

  /// Batch equivalent of [dependantsOf] for deleting [serverIds] together.
  ///
  /// Excludes [serverIds] themselves from both returned sets.
  ({
    Set<String> affectedServerIds,
    Set<String> serversLeftWithoutEnabledRoute,
  })
  dependantsOfMany(Iterable<String> serverIds) {
    final deleting = serverIds.toSet();
    if (deleting.isEmpty) {
      return (
        affectedServerIds: const {},
        serversLeftWithoutEnabledRoute: const {},
      );
    }
    final ownNodeIds = <String>{};
    for (final sid in deleting) {
      for (final row in db.select(
        'SELECT id FROM node WHERE owner_server_id = ?;',
        [sid],
      )) {
        ownNodeIds.add(row['id'] as String);
      }
    }
    if (ownNodeIds.isEmpty) {
      return (
        affectedServerIds: const {},
        serversLeftWithoutEnabledRoute: const {},
      );
    }
    final closure = _nodeStore.transitiveDependantNodes(
      ownNodeIds,
      includeHeld: true,
    );
    final affected = <String>{};
    for (final nid in closure) {
      for (final row in db.select(
        'SELECT sr.server_id FROM server_route sr '
        'JOIN server s ON s.id = sr.server_id '
        'WHERE sr.node_id = ? AND s.held = 0;',
        [nid],
      )) {
        final sid = row['server_id'] as String;
        if (!deleting.contains(sid)) affected.add(sid);
      }
    }
    final leftEmpty = <String>{};
    for (final sid in affected) {
      final remainingEnabled = db
          .select(
            'SELECT node_id FROM server_route WHERE server_id = ? AND enabled = 1;',
            [sid],
          )
          .map((r) => r['node_id'] as String)
          .where((nid) => !closure.contains(nid));
      if (remainingEnabled.isEmpty) leftEmpty.add(sid);
    }
    return (
      affectedServerIds: affected,
      serversLeftWithoutEnabledRoute: leftEmpty,
    );
  }

  @override
  void deleteById(String id, {bool notify = true}) {
    deleteByIdReturningAffected(id, notify: notify);
  }

  /// Deletes server [id] and its transitive route-dependant closure, returning
  /// the live set of surviving server IDs whose routes were modified.
  ///
  /// When [confirmedAffectedServerIds] or
  /// [confirmedServersLeftWithoutEnabledRoute] is supplied, checks the
  /// commit-time impact inside the transaction and throws
  /// [DeleteImpactChangedException] if any unconfirmed surviving server would
  /// lose routes or lose its last remaining enabled route.
  Set<String> deleteByIdReturningAffected(
    String id, {
    bool notify = true,
    Set<String>? confirmedAffectedServerIds,
    Set<String>? confirmedServersLeftWithoutEnabledRoute,
  }) {
    late final List<String> pfIds;
    late final List<String> remoteDesktopIds;
    late final List<String> snippetIds;
    late final List<String> bmcTargetIds;
    late final bool hadPve;
    late final Set<String> sshNodeIdsToForget;
    late final Set<String> affectedServerIds;
    final monitorNodesAfterTx = <String, String?>{};

    runStoreTransaction(() {
      pfIds = db
          .select('SELECT id FROM port_forward WHERE server_id = ?;', [id])
          .map((r) => r['id'] as String)
          .toList();
      remoteDesktopIds = db
          .select('SELECT id FROM remote_desktop_profile WHERE server_id = ?;', [
            id,
          ])
          .map((r) => r['id'] as String)
          .toList();
      snippetIds = _referencingIds(
        'SELECT snippet_id AS id FROM snippet_auto_run_on WHERE server_id = ?;',
        id,
      );
      bmcTargetIds = _referencingIds(
        'SELECT id FROM bmc_target WHERE server_id = ?;',
        id,
      );
      hadPve = _hasPve(id);

      final ownNodes = db
          .select('SELECT id, kind FROM node WHERE owner_server_id = ?;', [id])
          .map((r) => (id: r['id'] as String, kind: r['kind'] as String))
          .toList();
      final ownNodeIds = {for (final n in ownNodes) n.id};
      final ownCredIds = db
          .select('SELECT id FROM credential WHERE owner_server_id = ?;', [id])
          .map((r) => r['id'] as String)
          .toList();

      final closure = ownNodeIds.isEmpty
          ? const <String>{}
          : _nodeStore.transitiveDependantNodes(ownNodeIds, includeHeld: true);
      final externalClosureNodes = closure.difference(ownNodeIds);

      affectedServerIds = <String>{};
      final heldAffectedServerIds = <String>{};
      for (final nid in closure) {
        for (final row in db.select(
          'SELECT sr.server_id, s.held FROM server_route sr '
          'JOIN server s ON s.id = sr.server_id '
          'WHERE sr.node_id = ? AND sr.server_id != ?;',
          [nid, id],
        )) {
          final sid = row['server_id'] as String;
          if ((row['held'] as int? ?? 0) == 0) {
            affectedServerIds.add(sid);
          } else {
            heldAffectedServerIds.add(sid);
          }
        }
      }
      final serversLeftWithoutEnabledRoute = <String>{};
      if (confirmedServersLeftWithoutEnabledRoute != null) {
        for (final sid in affectedServerIds) {
          final hasRemainingEnabled = db
              .select(
                'SELECT node_id FROM server_route '
                'WHERE server_id = ? AND enabled = 1;',
                [sid],
              )
              .any((r) => !closure.contains(r['node_id'] as String));
          if (!hasRemainingEnabled) {
            serversLeftWithoutEnabledRoute.add(sid);
          }
        }
      }
      final unconfirmedAffected =
          confirmedAffectedServerIds != null &&
          affectedServerIds.any(
            (sid) => !confirmedAffectedServerIds.contains(sid),
          );
      final unconfirmedLeftEmpty =
          confirmedServersLeftWithoutEnabledRoute != null &&
          serversLeftWithoutEnabledRoute.any(
            (sid) => !confirmedServersLeftWithoutEnabledRoute.contains(sid),
          );
      if (unconfirmedAffected || unconfirmedLeftEmpty) {
        throw DeleteImpactChangedException(
          Set<String>.unmodifiable(affectedServerIds),
          serversLeftWithoutEnabledRoute: Set<String>.unmodifiable(
            serversLeftWithoutEnabledRoute,
          ),
        );
      }

      sshNodeIdsToForget = <String>{
        for (final n in ownNodes)
          if (n.kind == 'ssh') n.id,
        for (final nid in externalClosureNodes)
          if (db.select(
            "SELECT 1 FROM node WHERE id = ? AND kind = 'ssh';",
            [nid],
          ).isNotEmpty)
            nid,
      };

      final at = SyncClock.now();
      final nodeSync = SyncedTable('node');
      final credSync = SyncedTable('credential');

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

      // Remove affected routes on other servers and stamp each active affected
      // server. Also strip references on held servers (without stamping) and on
      // the server being deleted so deleting `externalClosureNodes` never
      // trips a `server_route(node_id)` foreign-key constraint.
      for (final sid in {...affectedServerIds, ...heldAffectedServerIds}) {
        final kept = db
            .select(
              'SELECT node_id, enabled FROM server_route WHERE server_id = ? ORDER BY ord;',
              [sid],
            )
            .where((r) => !closure.contains(r['node_id'] as String))
            .toList();
        db.execute('DELETE FROM server_route WHERE server_id = ?;', [sid]);
        for (var i = 0; i < kept.length; i++) {
          db.execute(
            'INSERT INTO server_route (server_id, ord, node_id, enabled) '
            'VALUES (?, ?, ?, ?);',
            [sid, i, kept[i]['node_id'], kept[i]['enabled']],
          );
        }
        if (affectedServerIds.contains(sid)) {
          synced.stamp(sid, at: at);
        }
      }
      db.execute('DELETE FROM server_route WHERE server_id = ?;', [id]);

      final monitorNodesToDrop = <String, String?>{};
      // Delete external closure nodes (each active node gets its own stamped
      // tombstone; already-held nodes keep their existing tombstone stamp).
      for (final nid in externalClosureNodes) {
        final row = db
            .select(
              'SELECT held, kind, url FROM node WHERE id = ? LIMIT 1;',
              [nid],
            )
            .firstOrNull;
        final wasHeld = (row?['held'] as int? ?? 0) == 1;
        if (row?['kind'] == 'monitor') {
          monitorNodesToDrop[nid] = row?['url'] as String?;
        }
        db.execute('DELETE FROM node WHERE id = ?;', [nid]);
        PendingRefs.clearForNode(db, nid);
        if (!wasHeld) {
          nodeSync.tombstone(nid, at: at);
        }
      }

      // Clean up owned objects left unreferenced on each affected server.
      for (final sid in affectedServerIds) {
        final cleaned = cleanupOrphanedOwned(sid, at: at);
        sshNodeIdsToForget.addAll(cleaned.sshNodes);
        monitorNodesToDrop.addAll(cleaned.monitorNodes);
      }

      // Record individual tombstones for this server's own nodes & credentials.
      for (final nid in ownNodeIds) {
        final row = db
            .select(
              "SELECT url FROM node WHERE id = ? AND kind = 'monitor' LIMIT 1;",
              [nid],
            )
            .firstOrNull;
        if (row != null) {
          monitorNodesToDrop[nid] = row['url'] as String?;
        }
        PendingRefs.clearForNode(db, nid);
        nodeSync.tombstone(nid, at: at);
      }
      for (final cid in ownCredIds) {
        credSync.tombstone(cid, at: at);
      }

      db.execute('DELETE FROM port_forward WHERE server_id = ?;', [id]);
      db.execute('DELETE FROM remote_desktop_profile WHERE server_id = ?;', [
        id,
      ]);
      db.execute('DELETE FROM $table WHERE $idColumn = ?;', [id]);
      PendingRefs.clearForServer(db, id);
      synced.tombstone(id, at: at);
      monitorNodesAfterTx.addAll(monitorNodesToDrop);
    });
    _scheduleDropMonitorDevices(monitorNodesAfterTx);
    if (sshNodeIdsToForget.isNotEmpty && getIt.isRegistered<SettingStore>()) {
      for (final nid in sshNodeIdsToForget) {
        forgetHostKeyFingerprints(nid);
      }
    }
    ConnectionStatsStore.invalidateCache();
    if (!notify) return affectedServerIds;
    _nodes?.invalidate();
    _credentials?.invalidate();
    invalidate();
    if (pfIds.isNotEmpty) _portForwards?.invalidate();
    if (remoteDesktopIds.isNotEmpty) _remoteDesktops?.invalidate();
    if (snippetIds.isNotEmpty) _snippets?.invalidate();
    if (hadPve) _pve?.invalidate();
    if (bmcTargetIds.isNotEmpty) _bmcTargets?.invalidate();
    return affectedServerIds;
  }

  @override
  void update(Spi old, Spi neu) {
    runStoreTransaction(() {
      _requireStored(old);
      super.update(old, neu);
    });
  }

  void _requireStored(Spi old) {
    final stored = fetchOneRaw(old.id);
    if (stored == null) throw const ServerChangedConcurrently();
    if (stored == old) return;
    throw const ServerChangedConcurrently();
  }

  void _requireStoredOwned(
    String serverId, {
    Map<String, route.Credential>? expectedCredentials,
    Map<String, Node>? expectedNodes,
  }) {
    if (expectedCredentials != null) {
      final storedCreds = {
        for (final c in _credStore.readAll())
          if (c.ownerServerId == serverId) c.id: c,
      };
      if (!mapEquals(storedCreds, expectedCredentials)) {
        throw const ServerChangedConcurrently();
      }
    }
    if (expectedNodes != null) {
      final storedNodes = {
        for (final n in _nodeStore.readAll())
          if (n.ownerServerId == serverId) n.id: n,
      };
      if (!mapEquals(storedNodes, expectedNodes)) {
        throw const ServerChangedConcurrently();
      }
    }
  }

  /// Changes a server's stable id without exposing a state in which either
  /// the parent or one of its dependent rows is missing.
  void rename(
    Spi old,
    Spi replacement, {
    Map<String, route.Credential>? expectedOwnedCredentials,
    Map<String, Node>? expectedOwnedNodes,
    List<route.Credential>? ownedCredentials,
    List<Node>? ownedNodes,
    Map<String, TailscaleNode> pendingTailscaleNodes = const {},
    Set<String> clearedPendingViaNodeIds = const {},
    bool insideTransaction = false,
  }) {
    final isRouteSave = ownedCredentials != null || ownedNodes != null;
    if (old.id == replacement.id) {
      if (isRouteSave) {
        saveWithOwned(
          replacement,
          old: old,
          expectedOwnedCredentials: expectedOwnedCredentials,
          expectedOwnedNodes: expectedOwnedNodes,
          credentials: ownedCredentials ?? const [],
          nodes: ownedNodes ?? const [],
          pendingTailscaleNodes: pendingTailscaleNodes,
          clearedPendingViaNodeIds: clearedPendingViaNodeIds,
          insideTransaction: insideTransaction,
        );
      } else {
        update(old, replacement);
      }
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
    final bmcTargetIds = _referencingIds(
      'SELECT id FROM bmc_target WHERE server_id = ?;',
      old.id,
    );
    final hadPve = _hasPve(old.id);

    try {
      runStoreTransaction(() {
        _requireStored(old);
        _requireStoredOwned(
          old.id,
          expectedCredentials: expectedOwnedCredentials,
          expectedNodes: expectedOwnedNodes,
        );
        final at = SyncClock.now();
        final nodeSync = SyncedTable('node');
        final credSync = SyncedTable('credential');

        db.execute('UPDATE server SET name = ? WHERE id = ?;', [
          '__server_rename_${ShortId.generate()}',
          old.id,
        ]);
        final columns = [
          for (final row in db.select('PRAGMA table_info(server);'))
            '"${row['name']}"',
        ];
        final values = [
          for (final c in columns) c == '"id"' || c == '"name"' ? '?' : c,
        ];
        db.execute(
          'INSERT INTO server (${columns.join(', ')}) '
          'SELECT ${values.join(', ')} FROM server WHERE id = ?;',
          [
            for (final c in columns)
              if (c == '"id"')
                replacement.id
              else if (c == '"name"')
                '__server_rename_${ShortId.generate()}',
            old.id,
          ],
        );

        // Move owned credentials, owned nodes, and routes onto the new id
        // before deleting the old server row (which cascades `owner_server_id`).
        final ownedCredIds = db
            .select('SELECT id FROM credential WHERE owner_server_id = ?;', [
              old.id,
            ])
            .map((r) => r['id'] as String)
            .toList();
        final ownedNodeIds = db
            .select('SELECT id FROM node WHERE owner_server_id = ?;', [old.id])
            .map((r) => r['id'] as String)
            .toList();
        db.execute(
          'UPDATE credential SET owner_server_id = ? WHERE owner_server_id = ?;',
          [replacement.id, old.id],
        );
        db.execute(
          'UPDATE node SET owner_server_id = ? WHERE owner_server_id = ?;',
          [replacement.id, old.id],
        );
        db.execute(
          'UPDATE server_route SET server_id = ? WHERE server_id = ?;',
          [replacement.id, old.id],
        );
        for (final cid in ownedCredIds) {
          credSync.stamp(cid, at: at);
        }
        for (final nid in ownedNodeIds) {
          nodeSync.stamp(nid, at: at);
        }

        // Carry over pending server routes if any.
        final oldPendingRoutes = PendingRefs.serverRoutesOf(db, old.id);
        if (oldPendingRoutes.isNotEmpty) {
          PendingRefs.setServerRoutes(db, replacement.id, oldPendingRoutes);
          PendingRefs.clearServerRoutes(db, old.id);
        }

        final sshNodesBeforeWrite = sshNodeAddressesOf(replacement.id);

        if (isRouteSave) {
          _writeWithOwnedInTx(
            replacement,
            credentials: ownedCredentials ?? const [],
            nodes: ownedNodes ?? const [],
            pendingTailscaleNodes: pendingTailscaleNodes,
            clearedPendingViaNodeIds: clearedPendingViaNodeIds,
            strict: true,
            at: at,
          );
        } else {
          write(replacement);
          writeLinks(replacement, strict: true);
        }

        rehomeLiftedHostKeys(
          replacement.id,
          sshNodesBeforeWrite,
          formerId: old.id,
        );

        for (final table in const [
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
        // Drop cached BMC targets inside the transaction so subsequent
        // in-transaction lookups (`_writeLinkedBmcInTx`) see the moved target
        // under `replacement.id` without notifying listeners before commit.
        if (bmcTargetIds.isNotEmpty) {
          _bmcTargets?.dropCache();
        }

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

        db.execute('DELETE FROM server WHERE id = ?;', [old.id]);
        PendingRefs.clearForServer(db, old.id);
        synced.tombstone(old.id, at: at);
        synced.stamp(replacement.id, at: at);
        if (insideTransaction) {
          afterStoreCommit(() {
            ConnectionStatsStore.invalidateCache();
            if (portForwardIds.isNotEmpty) _portForwards?.invalidate();
            if (remoteDesktopIds.isNotEmpty) _remoteDesktops?.invalidate();
            if (snippetIds.isNotEmpty) _snippets?.invalidate();
            if (hadPve) _pve?.invalidate();
            if (bmcTargetIds.isNotEmpty) _bmcTargets?.invalidate();
          });
        }
      });
    } on SqliteException catch (e) {
      if (e.extendedResultCode == 2067) {
        throw DuplicateNameException(replacement.name);
      }
      rethrow;
    }

    if (!insideTransaction) {
      _nodes?.invalidate();
      _credentials?.invalidate();
      ConnectionStatsStore.invalidateCache();
      invalidate();
      if (portForwardIds.isNotEmpty) _portForwards?.invalidate();
      if (remoteDesktopIds.isNotEmpty) _remoteDesktops?.invalidate();
      if (snippetIds.isNotEmpty) _snippets?.invalidate();
      if (hadPve) _pve?.invalidate();
      if (bmcTargetIds.isNotEmpty) _bmcTargets?.invalidate();
    }
  }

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
