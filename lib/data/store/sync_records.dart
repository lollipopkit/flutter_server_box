import 'dart:async';
import 'dart:convert';

import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/core/monitor/monitor_login_devices.dart';
import 'package:server_box/core/ssh/host_keys.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/legacy_spi.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/route_ids.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_proxy.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/store/benchmark.dart';
import 'package:server_box/data/store/entity_store.dart';
import 'package:server_box/data/store/pending_ref.dart';
import 'package:server_box/data/store/picked_files.dart';
import 'package:server_box/data/store/server_dependents.dart';
import 'package:server_box/data/store/setting.dart';
import 'package:server_box/data/store/store_invalidation.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/data/store/sync_skills.dart';
import 'package:server_box/data/store/sync_themes.dart';
import 'package:sqlite3/sqlite3.dart';

/// ServerBox's records for fl_lib's [SyncRecords]: the entity tables, and the
/// kinds kept outside the stores (themes, picked files, skills, benchmarks).
abstract final class ServerSyncRecords {
  /// Registers them, and what tells the app of other devices' ops. Before any
  /// sync runs.
  static void install() {
    SyncRecords.tables = EntityRecords.instance;
    SyncRecords.kinds
      ..clear()
      ..addAll({
        // A theme is added only: one removed here says nothing to the others.
        SyncThemes.c: SyncKind.batched(
          reader: () {
            Future<Map<String, Object?>?>? themes;
            return (id) => (themes ??= SyncThemes.read()).then(
              (t) => t == null ? SyncRecords.unread : t[id] ?? SyncRecords.silent,
            );
          },
          stamp: SyncThemes.stamp,
          install: SyncThemes.install,
        ),
        PickedFiles.c: const SyncKind(read: PickedFiles.read, stamp: PickedFiles.stamp, install: PickedFiles.install),
        SyncSkills.c: const SyncKind(read: SyncSkills.read, stamp: SyncSkills.stamp, install: SyncSkills.install),
        BenchmarkStore.c: SyncKind(read: (id) => Stores.benchmark.read(id), install: (ops) => Stores.benchmark.install(ops)),
      });
    SyncRecords.afterRead = (carries) async {
      // Read past: what could not be written then is tried again.
      if (carries(BenchmarkStore.c)) Stores.benchmark.retry();
      if (carries(SyncThemes.c)) await SyncThemes.retry();
    };
    SyncRecords.announce = _announce;
  }

  /// Tells the app what other devices' ops changed, as a backup's merge does.
  static void _announce(List<SyncOp> won, Set<String> written) {
    final keysBefore = EntityRecords.instance._keysBefore;
    EntityRecords.instance._keysBefore = null;
    final tailscaleAccountsBefore =
        EntityRecords.instance._tailscaleAccountsBefore;
    EntityRecords.instance._tailscaleAccountsBefore = null;
    final credentialsBefore = EntityRecords.instance._credentialsBefore;
    EntityRecords.instance._credentialsBefore = null;
    final nodesBefore = EntityRecords.instance._nodesBefore;
    EntityRecords.instance._nodesBefore = null;
    final pendingNodeViasBefore = EntityRecords.instance._pendingNodeViasBefore;
    EntityRecords.instance._pendingNodeViasBefore = null;
    final pendingNodeCredsBefore =
        EntityRecords.instance._pendingNodeCredsBefore;
    EntityRecords.instance._pendingNodeCredsBefore = null;
    // The preset may have come before or after its theme.
    if (won.any((op) => op.c == SyncThemes.c) || written.contains('kv:${Stores.setting.name}')) SyncThemes.reselect();
    final servers = written.contains(Stores.server.table);
    final credentials = written.contains(Stores.credential.table);
    final nodes = written.contains(Stores.node.table);
    StoreInvalidation.after(
      servers: servers,
      credentials: credentials,
      nodes: nodes,
      keys: written.contains(Stores.key.table),
      tailscale: written.contains(Stores.tailscaleAccount.table),
      creds: written.contains(Stores.bmcCredential.table),
      bmcTargets: written.contains(Stores.bmcTarget.table),
      snippets: written.contains(Stores.snippet.table),
      forwards: written.contains(Stores.portForward.table),
      remoteDesktops: written.contains(Stores.remoteDesktop.table),
      containers: servers,
      keysBefore: keysBefore,
      tailscaleAccountsBefore: tailscaleAccountsBefore,
      credentialsBefore: credentialsBefore,
      nodesBefore: nodesBefore,
      pendingNodeViasBefore: pendingNodeViasBefore,
      pendingNodeCredsBefore: pendingNodeCredsBefore,
      fromSync: true,
    );
  }
}

/// The entity tables as records: a sync root's table and the row's id. A
/// server carries its children that are not records of their own: its
/// container hosts and PVE settings. A tombstone for a row still referenced
/// here holds it rather than deleting it, a reference arriving before what it
/// names is kept pending, and a pre-v53 op is lifted (#2107).
final class EntityRecords implements SyncTableRecords {
  EntityRecords._();

  static final instance = EntityRecords._();

  /// The private keys before a write that touched them: whose passphrases go
  /// with them ([ServerSyncRecords._announce]).
  List<String>? _keysBefore;

  /// The Tailscale accounts before a write that touched them, so sync reload
  /// can mark removed accounts deleted even without an active UI handle.
  List<TailscaleAccount>? _tailscaleAccountsBefore;

  /// Pre-write snapshots of credentials and nodes so [StoreReload] can detect
  /// changed route topology even when the route providers were never built.
  List<route.Credential>? _credentialsBefore;
  List<Node>? _nodesBefore;
  Map<String, String>? _pendingNodeViasBefore;
  Map<String, String>? _pendingNodeCredsBefore;

  @override
  bool claims(String c) =>
      Stores.syncedEntities.containsKey(c) || c == _legacyProxyTable;

  static const _legacyProxyTable = 'ssh_proxy';

  @override
  Object? Function(String c, String id) reader() {
    final entities = Stores.syncedEntities;
    Map<String, Object?>? containers;
    Map<String, Object?>? pves;
    return (c, id) {
      final store = entities[c];
      final item = store?.fetchOneRaw(id);
      if (store == null || item == null) return null;
      final json = SyncRecords.plain(store.toJson(item));
      if (c != Stores.server.table) return json;
      return {
        'spi': json,
        'container': (containers ??= Stores.container.getAllMap())[id] ?? const <String, Object?>{},
        'pve': (pves ??= Stores.pve.getAllMap())[id],
      };
    };
  }

  /// One record kept by an entity table, for a test.
  static Object? read(String c, String id) => instance.reader()(c, id);

  static int _applyPriority(String c) => switch (c) {
    'private_key' => 0,
    'bmc_credential' => 1,
    'tailscale_account' => 2,
    'server' => 3,
    'credential' => 4,
    'node' || _legacyProxyTable => 5,
    _ => 6,
  };

  /// Writes [ops] (each already decided to win) as other devices' changes,
  /// each record stamped with its op's [SyncOp.h], inside the stores'
  /// transaction. A record this device cannot take (a name another record
  /// here holds) is left as it is and logged.
  @override
  Set<String> write(List<SyncOp> ops) {
    final entities = Stores.syncedEntities;
    // This write's own: one that failed before left nothing for this one.
    _keysBefore = ops.any((op) => op.c == Stores.key.table) ? [for (final k in Stores.key.fetch()) k.key] : null;
    _tailscaleAccountsBefore =
        ops.any((op) => op.c == Stores.tailscaleAccount.table)
        ? Stores.tailscaleAccount.fetch()
        : null;
    final touchesTopology = ops.any(
      (op) =>
          op.c == Stores.credential.table ||
          op.c == Stores.node.table ||
          op.c == Stores.server.table ||
          op.c == _legacyProxyTable,
    );
    _credentialsBefore = touchesTopology ? Stores.credential.fetch() : null;
    _nodesBefore = touchesTopology ? Stores.node.fetch() : null;
    _pendingNodeViasBefore = touchesTopology
        ? PendingRefs.allNodeVias(Stores.node.db)
        : null;
    _pendingNodeCredsBefore = touchesTopology
        ? PendingRefs.allNodeCreds(Stores.node.db)
        : null;

    // Order parents before dependants within a batch to minimize pending hops,
    // and topologically order legacy server ops by `jumpIds` so jump hosts are
    // lifted before servers jumping through them.
    final orderedOps = _orderBatchOps(ops);

    final touched = <String>{};
    final linked = <(EntityStore, Object, String)>[];
    final legacyProxyDeleted = <String>{};

    for (final op in orderedOps) {
      if (op.c == _legacyProxyTable) {
        SyncRecorder.receiving(op.h, () {
          if (_applyLegacyProxyOp(op, legacyProxyDeleted: legacyProxyDeleted)) {
            touched.add(Stores.node.table);
            touched.add(Stores.credential.table);
          }
        });
        continue;
      }

      final store = entities[op.c];
      if (store == null) continue;
      touched.add(store.table);

      SyncRecorder.receiving(op.h, () {
        final item = _entity(store, op, touched);
        if (item != null) linked.add((store, item, op.h));
      });
    }

    // Pass 2: link edges (`node.via`, optional `node.credentialId`, `server_route`,
    // `credential_key`, etc.) now that every row in the batch exists.
    // Link nodes before servers so server_route sees newly linked nodes.
    linked.sort(
      (a, b) => _linkPriority(a.$1.table).compareTo(_linkPriority(b.$1.table)),
    );
    for (final (store, item, h) in linked) {
      SyncRecorder.receiving(h, () => store.writeLinks(item));
      store.dropCache();
    }

    // Pass 3: materialize any pending records/refs whose dependencies arrived
    // and replay any legacy jump-target servers once their jump servers become
    // dialable, looping to a fixed point so v53 jump routes materialized by
    // `resolvePendingRefs` unblock waiting pre-v53 targets (and vice versa).
    while (true) {
      final resolvedTables = resolvePendingRefs();
      touched.addAll(resolvedTables);
      final replayed = _replayLegacyJumpServers(touched);
      if (resolvedTables.isEmpty && !replayed) break;
    }
    final purgedTables = HeldRows.purgeUnreferenced(SqliteDb.instance);
    touched.addAll(purgedTables);

    // Legacy v52 `ssh_proxy` compatibility ONLY (TODO(#2107)):
    // Clear pending `node.via` pointing at a target deleted as a legacy
    // `ssh_proxy` (v52 ON DELETE SET NULL). NEVER clear pending refs for v53
    // `node` tombstones so v53 routes remain fail-closed and convergent across
    // all arrival orders.
    final db = SqliteDb.instance;
    for (final entry in PendingRefs.allNodeVias(db).entries) {
      final target = entry.value;
      final isLive = db.select(
        'SELECT 1 FROM node n '
        'LEFT JOIN server s ON s.id = n.owner_server_id '
        'WHERE n.id = ? AND n.held = 0 AND (s.id IS NULL OR s.held = 0) '
        'LIMIT 1;',
        [target],
      ).isNotEmpty;
      if (isLive) continue;
      final deletedAsLegacyProxy =
          legacyProxyDeleted.contains(target) ||
          (db.select(
            "SELECT 1 FROM sync_record WHERE c = 'ssh_proxy' AND id = ? LIMIT 1;",
            [target],
          ).isNotEmpty &&
              db.select(
                "SELECT 1 FROM tombstone WHERE tbl IN ('node', 'ssh_proxy') AND row_id = ? LIMIT 1;",
                [target],
              ).isNotEmpty);
      if (deletedAsLegacyProxy) {
        PendingRefs.clearNodeVia(db, entry.key);
        touched.add(Stores.server.table);
      }
    }

    if (touched.contains(Stores.tailscaleAccount.table) ||
        touched.contains(Stores.credential.table) ||
        touched.contains(Stores.node.table)) {
      Stores.node.dropCache();
      Stores.server.dropCache();
      touched.add(Stores.server.table);
    }
    for (final tbl in touched) {
      entities[tbl]?.dropCache();
    }
    return touched;
  }

  static List<SyncOp> _orderBatchOps(List<SyncOp> ops) {
    final sorted = List<SyncOp>.from(ops)
      ..sort((a, b) => _applyPriority(a.c).compareTo(_applyPriority(b.c)));
    // Topologically order `server` ops with legacy `ssh.jumpIds` so jump hosts
    // in the same batch are lifted before servers jumping through them.
    final serverOps = <SyncOp>[
      for (final op in sorted)
        if (op.c == 'server') op,
    ];
    if (serverOps.length <= 1) return sorted;

    final byId = <String, SyncOp>{for (final op in serverOps) op.id: op};
    final jumpDeps = <String, List<String>>{};
    for (final op in serverOps) {
      if (op.d is! Map) continue;
      final spiRaw = (op.d as Map)['spi'];
      if (spiRaw is! Map) continue;
      final sshRaw = spiRaw['ssh'];
      if (sshRaw is! Map) continue;
      final deps = <String>[
        if (sshRaw['jumpId'] case final String j when j.isNotEmpty) j,
        if (sshRaw['jumpIds'] case final List<Object?> list)
          for (final j in list)
            if (j is String && j.isNotEmpty) j,
      ];
      if (deps.isNotEmpty) jumpDeps[op.id] = deps;
    }
    if (jumpDeps.isEmpty) return sorted;

    final orderedServers = <SyncOp>[];
    final state = <String, int>{};
    void visit(String id) {
      final st = state[id];
      if (st == 1 || st == 2) return;
      state[id] = 1;
      for (final dep in jumpDeps[id] ?? const <String>[]) {
        if (byId.containsKey(dep)) visit(dep);
      }
      state[id] = 2;
      final op = byId[id];
      if (op != null) orderedServers.add(op);
    }

    for (final op in serverOps) {
      visit(op.id);
    }

    var sIdx = 0;
    return [
      for (final op in sorted)
        if (op.c == 'server') orderedServers[sIdx++] else op,
    ];
  }

  static int _linkPriority(String table) => switch (table) {
    'credential' => 0,
    'node' => 1,
    'server' => 2,
    _ => 3,
  };

  /// Applies a pre-v53 `ssh_proxy` sync op by lifting it into a shared
  /// [ProxyNode] and optional [route.ProxyCredential].
  ///
  /// TODO(#2107): remove once pre-v53 peers are no longer supported.
  static bool _applyLegacyProxyOp(
    SyncOp op, {
    required Set<String> legacyProxyDeleted,
  }) {
    final id = _aliasOf('node', op.id) ?? _aliasOf(_legacyProxyTable, op.id) ?? op.id;
    if (op.d == null) {
      legacyProxyDeleted.add(id);
      legacyProxyDeleted.add(op.id);
      _deleteOrHold(Stores.node, id);
      final credId = RouteIds.proxyCredential(id);
      if (SqliteDb.instance.select(
        'SELECT 1 FROM credential WHERE id = ? LIMIT 1;',
        [credId],
      ).isNotEmpty) {
        _deleteOrHold(Stores.credential, credId);
      }
      SyncRecorder.record(op.c, op.id);
      return true;
    }
    if (op.d is! Map) return false;
    final map = Map<String, dynamic>.from(SyncRecords.plain(op.d) as Map);
    map['id'] = id;
    final SshProxy proxy;
    try {
      proxy = SshProxy.fromJson(map);
    } catch (e, s) {
      Loggers.app.warning('Sync skipped legacy ssh_proxy/${op.id}', e, s);
      return false;
    }
    final lifted = LegacySpi.liftProxy(proxy);
    final stamps = SyncRecorder.stampsOf([
      ('node', lifted.node.id),
      if (lifted.credential case final cred?) ('credential', cred.id),
    ]);
    final localNodeStamp = stamps[('node', lifted.node.id)] ?? '';
    if (localNodeStamp.isNotEmpty && op.h.compareTo(localNodeStamp) <= 0) {
      return false;
    }

    runStoreTransaction(() {
      if (lifted.credential case final cred?) {
        final localCredStamp = stamps[('credential', cred.id)] ?? '';
        // Respect credential-side LWW so a legacy ssh_proxy op never overwrites
        // a newer v53 ProxyCredential password rotation.
        if (localCredStamp.isEmpty || op.h.compareTo(localCredStamp) > 0) {
          final credMap = cred.toJson();
          final credYield = _yieldName(
            Stores.credential,
            'credential',
            cred.id,
            op.h,
            credMap,
          );
          if (credYield != null) {
            final finalCred = Stores.credential.fromJson(credMap);
            if (finalCred != null) {
              credYield();
              Stores.credential.write(finalCred);
              Stores.credential.writeLinks(finalCred);
              Stores.credential.synced.stamp(finalCred.id);
            }
          }
        }
      }

      final nodeMap = lifted.node.toJson();
      final nodeYield = _yieldName(Stores.node, 'node', lifted.node.id, op.h, nodeMap);
      if (nodeYield != null) {
        final finalNode = Stores.node.fromJson(nodeMap);
        if (finalNode != null) {
          nodeYield();
          Stores.node.write(finalNode);
          Stores.node.writeLinks(finalNode);
          Stores.node.synced.stamp(finalNode.id);
        }
      }
      SyncRecorder.record(op.c, op.id);
    });
    return true;
  }

  static void _deleteOrHold(EntityStore store, String id) {
    final db = store.db;
    if (store == Stores.node) {
      PendingRefs.clearPendingNode(db, id);
    } else if (store == Stores.credential) {
      PendingRefs.clearPendingCredential(db, id);
    }
    final sshNodesToForget = <String>{};
    final monitorNodesToDrop = <String, String?>{};
    if (store.hasHeldColumn && HeldRows.isReferenced(db, store.table, id)) {
      HeldRows.markHeld(db, store.table, id);
    } else {
      if (store == Stores.node) {
        final row = db
            .select('SELECT kind, url FROM node WHERE id = ? LIMIT 1;', [id])
            .firstOrNull;
        if (row?['kind'] == 'ssh') sshNodesToForget.add(id);
        if (row?['kind'] == 'monitor') {
          monitorNodesToDrop[id] = row?['url'] as String?;
        }
      } else if (store == Stores.server) {
        for (final row in db.select(
          "SELECT id, kind, url FROM node WHERE owner_server_id = ? AND kind IN ('ssh', 'monitor');",
          [id],
        )) {
          final nid = row['id'] as String;
          if (row['kind'] == 'ssh') {
            sshNodesToForget.add(nid);
          } else {
            monitorNodesToDrop[nid] = row['url'] as String?;
          }
        }
      }
      db.execute('DELETE FROM ${store.table} WHERE ${store.idColumn} = ?;', [
        id,
      ]);
      if (store == Stores.server) {
        PendingRefs.clearForServer(db, id);
      } else if (store == Stores.node) {
        PendingRefs.clearForNode(db, id);
      }
    }
    store.synced.tombstone(id);
    if (sshNodesToForget.isNotEmpty) {
      final sshSnapshot = Set<String>.of(sshNodesToForget);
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
    if (monitorNodesToDrop.isNotEmpty) {
      afterStoreCommit(() {
        for (final entry in monitorNodesToDrop.entries) {
          if (ServerDependents.isNodeLive(entry.key)) continue;
          unawaited(
            MonitorLoginDevices.dropForNode(entry.key, oldEndpoint: entry.value),
          );
        }
      });
    }
  }

  /// Writes one entity op; the item to link once all are written, if any.
  static Object? _entity(EntityStore store, SyncOp op, Set<String> touched) {
    final isServer = store == Stores.server;
    final d = op.d;
    // The record this device holds the op's under ([_aliasOf]).
    final id = _aliasOf(op.c, op.id) ?? op.id;

    if (d == null) {
      _deleteOrHold(store, id);
      if (id != op.id) SyncRecorder.record(op.c, op.id);
      return null;
    }
    if (d is! Map) return null;
    final json = isServer ? d['spi'] : d;
    if (json is! Map) return null;
    final map = Map<String, dynamic>.from(SyncRecords.plain(json) as Map);
    map['id'] = id;

    // Pre-v53 legacy server op: lift deterministically without overwriting any
    // object promoted to shared or superseded by a newer stamp/tombstone.
    if (isServer && _isLegacyServerPayload(map)) {
      return _applyLegacyServerOp(op, id, map, d, touched);
    }

    // Rewrite foreign-key IDs through recorded aliases before checking parents.
    _rewriteAliasedIds(store.table, map);

    // Defer owned credentials or nodes whose NOT NULL parent is not yet here.
    if (_shouldDeferPending(store.table, id, map, op.h)) {
      SyncRecorder.record(op.c, op.id);
      return null;
    }

    // Not [EntityStore.reconcile]: it matches by name alone, for backups
    // written before ids existed. An op names its record by id; another
    // record of the same name is another record unless it is the same in
    // every field ([_yieldName]).
    final yielded = _yieldName(store, op.c, id, op.h, map);
    if (yielded == null) {
      // The same record as one here under another id: that id is this one's.
      SyncRecorder.record(op.c, op.id);
      return null;
    }
    final item = store.fromJson(map);
    if (item == null) return null;

    try {
      runStoreTransaction(() {
        yielded();
        store.write(item);
        store.synced.stamp(id);
        if (id != op.id) SyncRecorder.record(op.c, op.id);
        if (store == Stores.node) {
          PendingRefs.clearPendingNode(store.db, id);
        } else if (store == Stores.credential) {
          PendingRefs.clearPendingCredential(store.db, id);
        }
        if (isServer) {
          // The container store asks the server store, whose cache predates
          // this row.
          store.dropCache();
          Stores.container.restoreOne(
            id,
            d['container'] ?? const <String, Object?>{},
            notify: false,
          );
          Stores.pve.restoreOne(id, d['pve'], notify: false);
        }
      });
    } on SqliteException catch (e) {
      Loggers.app.warning('Sync skipped ${op.c}/${op.id}', e);
      return null;
    }
    return item;
  }

  static bool _isLegacyServerPayload(Map<String, dynamic> map) {
    final routes = map['routes'];
    final hasRoutes = routes is List && routes.isNotEmpty;
    if (hasRoutes) return false;
    return map.containsKey('ssh') ||
        map.containsKey('monitorHttp') ||
        map['local'] == true ||
        map.containsKey('ip');
  }

  /// Lifts a pre-v53 `server` sync op (#2107 Identity and convergence).
  ///
  /// Only writes derived objects still owned by that server (never overwrites
  /// an object promoted to shared), and respects per-object LWW stamps and
  /// tombstones.
  ///
  /// TODO(#2107): remove once pre-v53 peers are no longer supported.
  ///
  /// [replay]: the same op lifted again once a jump server it names arrived
  /// (`PendingRefs.setLegacyJumpServer`): what it lifted before at the same
  /// stamp is replaced, and the envelope's other parts are not applied again.
  static Spi? _applyLegacyServerOp(
    SyncOp op,
    String serverId,
    Map<String, dynamic> spiMap,
    Map<Object?, Object?> envelope,
    Set<String> touched, {
    bool replay = false,
  }) {
    final LegacySpiData rawLegacy;
    try {
      rawLegacy = LegacySpiData.fromJson(spiMap);
    } catch (e, s) {
      Loggers.app.warning('Sync skipped legacy server/${op.id}', e, s);
      return null;
    }
    // Rewrite legacy proxyId and tailscaleAccountId through recorded aliases
    // before lifting so derived TailscaleNode / ProxyNode FKs target canonical
    // ids rather than aliased/deleted ones.
    final aliasedSsh = rawLegacy.ssh?.copyWith(
      proxyId: rawLegacy.ssh!.proxyId == null
          ? null
          : () {
              final raw = rawLegacy.ssh!.proxyId!;
              return _aliasOf('node', raw) ??
                  _aliasOf(_legacyProxyTable, raw) ??
                  raw;
            },
      tailscaleAccountId: rawLegacy.ssh!.tailscaleAccountId == null
          ? null
          : () {
              final raw = rawLegacy.ssh!.tailscaleAccountId!;
              return _aliasOf('tailscale_account', raw) ?? raw;
            },
    );
    final aliasedMon = rawLegacy.monitorHttp == null
        ? null
        : rawLegacy.monitorHttp!.tailscaleAccountId == null
        ? rawLegacy.monitorHttp
        : rawLegacy.monitorHttp!.withTailscaleAccountId(
            _aliasOf(
                  'tailscale_account',
                  rawLegacy.monitorHttp!.tailscaleAccountId!,
                ) ??
                rawLegacy.monitorHttp!.tailscaleAccountId!,
          );
    final legacyData = rawLegacy.copyWith(
      ssh: () => aliasedSsh,
      monitorHttp: () => aliasedMon,
    );
    final db = SqliteDb.instance;

    bool proxyExists(String proxyId) {
      final mapped =
          _aliasOf('node', proxyId) ??
          _aliasOf(_legacyProxyTable, proxyId) ??
          proxyId;
      return db.select(
        "SELECT 1 FROM node WHERE id = ? AND kind = 'proxy' AND held = 0;",
        [mapped],
      ).isNotEmpty;
    }

    String? tailscaleName(String accountId) {
      final mapped = _aliasOf('tailscale_account', accountId) ?? accountId;
      return db
          .select(
            'SELECT name FROM tailscale_account WHERE id = ? AND held = 0;',
            [mapped],
          )
          .firstOrNull?['name'] as String?;
    }

    final lifted = LegacySpi.liftData(
      legacyData,
      resolveJumpNodes: (jid) => _resolvedJumpSshNodeIds(db, jid),
      proxyExists: proxyExists,
      tailscaleAccountName: tailscaleName,
    );

    bool canWriteDerived(String table, String objId) {
      // Never overwrite an object promoted to shared.
      final shared = db.select(
        'SELECT 1 FROM $table WHERE id = ? AND owner_server_id IS NULL AND held = 0;',
        [objId],
      ).isNotEmpty;
      if (shared) return false;
      // Respect per-object LWW (including tombstones). A replay replaces what
      // the same op lifted earlier at its own HLC stamp.
      final existingHlc =
          SyncRecorder.stampsOf([(table, objId)])[(table, objId)] ?? '';
      if (existingHlc.isNotEmpty) {
        final order = op.h.compareTo(existingHlc);
        if (replay ? order < 0 : order <= 0) {
          return false;
        }
      }
      final tombRow = db
          .select(
            'SELECT deleted_at FROM tombstone WHERE tbl = ? AND row_id = ?;',
            [table, objId],
          )
          .firstOrNull;
      if (tombRow != null) {
        final deletedAt = tombRow['deleted_at'] as int? ?? 0;
        final opMs = SyncRecorder.msOf(op.h);
        if (replay ? opMs < deletedAt : opMs <= deletedAt) return false;
      }
      return true;
    }

    final monitorNodesAfterTx = <String, String?>{};
    try {
      runStoreTransaction(() {
        final sshNodesBefore = Stores.server.sshNodeAddressesOf(serverId);
        final canonicalSpi = lifted.spi;
        Stores.server.write(canonicalSpi);
        Stores.server.synced.stamp(serverId);
        if (serverId != op.id) SyncRecorder.record(op.c, op.id);
        Stores.server.dropCache();
        if (!replay) {
          Stores.container.restoreOne(
            serverId,
            envelope['container'] ?? const <String, Object?>{},
            notify: false,
          );
          Stores.pve.restoreOne(serverId, envelope['pve'], notify: false);
        }

        for (final tsNode in lifted.sharedTailscaleNodes) {
          final exists = db.select(
            'SELECT 1 FROM node WHERE id = ? AND held = 0;',
            [tsNode.id],
          ).isNotEmpty;
          if (!exists && canWriteDerived('node', tsNode.id)) {
            final nodeMap = tsNode.toJson();
            final y = _yieldName(Stores.node, 'node', tsNode.id, op.h, nodeMap);
            if (y != null) {
              final n = Stores.node.fromJson(nodeMap);
              if (n != null) {
                y();
                Stores.node.write(n);
                Stores.node.writeLinks(n);
                Stores.node.synced.stamp(n.id);
                touched.add(Stores.node.table);
              }
            }
          }
        }

        for (final cred in lifted.credentials) {
          if (!canWriteDerived('credential', cred.id)) continue;
          Stores.credential.write(cred);
          Stores.credential.writeLinks(cred);
          Stores.credential.synced.stamp(cred.id);
          touched.add(Stores.credential.table);
        }

        final writtenNodes = <Node>[];
        for (final node in lifted.nodes) {
          if (!canWriteDerived('node', node.id)) continue;
          Stores.node.write(node);
          writtenNodes.add(node);
          touched.add(Stores.node.table);
        }
        final writtenNodeIds = {for (final node in writtenNodes) node.id};
        for (final node in writtenNodes) {
          Stores.node.writeLinks(node);
          Stores.node.synced.stamp(node.id);
        }

        Stores.server.writeLinks(canonicalSpi);
        // What the previous lift wrote and this one no longer routes through:
        // removed at the op's own time, so every device lifting it agrees.
        final cleaned = Stores.server.cleanupOrphanedOwned(
          serverId,
          at: SyncRecorder.msOf(op.h),
          mayDelete: (table, id) {
            final stamp =
                SyncRecorder.stampsOf([(table, id)])[(table, id)] ?? '';
            final order = op.h.compareTo(stamp);
            // A replay replaces what the same op lifted before.
            return replay ? order >= 0 : order > 0;
          },
        );
        if (cleaned.nodesChanged) {
          touched.add(Stores.node.table);
          Stores.node.dropCache();
        }
        monitorNodesAfterTx.addAll(cleaned.monitorNodes);
        if (cleaned.credentialsChanged) {
          touched.add(Stores.credential.table);
          Stores.credential.dropCache();
        }
        // Unstamped: a server op's lift must not advance the HLC stamp of
        // `kv:setting:sshKnownHostFingerprints` and drop genuine host-key ops.
        Stores.server.rehomeLiftedHostKeys(
          serverId,
          sshNodesBefore,
          stamp: false,
        );

        for (final pts in lifted.pendingTailscaleNodes) {
          if (lifted.pendingViaRefs.any(
            (pvr) =>
                pvr.targetNodeId == pts.id &&
                writtenNodeIds.contains(pvr.nodeId),
          )) {
            PendingRefs.setPendingNode(db, pts.id, pts.toJson(), hlc: op.h);
          }
        }
        for (final pvr in lifted.pendingViaRefs) {
          // Respect per-node LWW: a node skipped by `canWriteDerived` (for
          // example a newer edit that made it direct) must not have its old
          // pending `via` restored on replay.
          if (!writtenNodeIds.contains(pvr.nodeId)) continue;
          // Do not create a dead pending link for a legacy ssh_proxy that
          // already carries a winning tombstone on this device.
          final deletedAsLegacyProxy =
              db.select(
                "SELECT 1 FROM sync_record WHERE c = 'ssh_proxy' AND id = ? LIMIT 1;",
                [pvr.targetNodeId],
              ).isNotEmpty &&
              db.select(
                "SELECT 1 FROM tombstone WHERE tbl IN ('node', 'ssh_proxy') AND row_id = ? LIMIT 1;",
                [pvr.targetNodeId],
              ).isNotEmpty;
          if (!deletedAsLegacyProxy) {
            PendingRefs.setNodeVia(db, pvr.nodeId, pvr.targetNodeId);
          }
        }
        // Keep the op for replay until EVERY referenced jump server has
        // settled dialable SSH nodes, so multi-jump and chained-jump targets
        // converge identically regardless of arrival order.
        final jumpIds = [
          for (final jid in legacyData.resolvedJumpIds)
            if (jid != serverId) jid,
        ];
        final resolvedJumpIds = [
          for (final jid in jumpIds)
            if (_resolvedJumpSshNodeIds(db, jid).isNotEmpty) jid,
        ];
        if (jumpIds.isNotEmpty && resolvedJumpIds.length < jumpIds.length) {
          PendingRefs.setLegacyJumpServer(db, serverId, {
            'c': op.c,
            'id': op.id,
            'h': op.h,
            'spi': spiMap,
            'jumpIds': jumpIds,
            'resolvedJumpIds': resolvedJumpIds,
          });
        } else {
          PendingRefs.clearLegacyJumpServer(db, serverId);
        }
      });
    } on SqliteException catch (e) {
      Loggers.app.warning('Sync skipped legacy server/${op.id}', e);
      return null;
    }
    if (monitorNodesAfterTx.isNotEmpty) {
      afterStoreCommit(() {
        for (final entry in monitorNodesAfterTx.entries) {
          unawaited(
            MonitorLoginDevices.dropForNode(entry.key, oldEndpoint: entry.value),
          );
        }
      });
    }
    return lifted.spi;
  }

  /// Returns [jumpServerId]'s dialable SSH node IDs only once [jumpServerId]
  /// has no pending legacy jump replay or pending server routes of its own.
  ///
  /// While a jump server is still waiting on its own upstream jump (for example
  /// `J -> K` before `K` arrives), its lifted SSH node IDs are provisional and
  /// will be replaced on replay; binding dependents (`T -> J`) to those
  /// provisional IDs would pin `T` to a doomed node across out-of-order syncs.
  static List<String> _resolvedJumpSshNodeIds(
    Database db,
    String jumpServerId,
  ) {
    final pendingLegacy = PendingRefs.allLegacyJumpServers(db)[jumpServerId];
    if (pendingLegacy != null) {
      final h = pendingLegacy['h'] as String?;
      final stamp = SyncRecorder.stampsOf([
        (Stores.server.table, jumpServerId),
      ])[(Stores.server.table, jumpServerId)];
      if (h != null && stamp == h) {
        return const [];
      }
      PendingRefs.clearLegacyJumpServer(db, jumpServerId);
    }
    if (PendingRefs.allServerRoutes(db).containsKey(jumpServerId)) {
      return const [];
    }
    return Stores.server.dialableSshNodeIdsOf(jumpServerId);
  }

  /// Lifts again each kept pre-v53 server op one of whose jump servers is
  /// here now, at its own stamp, so every device derives the same routes. An
  /// op the server has moved on from (a newer edit, a delete) is dropped.
  ///
  /// TODO(#2107): remove with pre-v53 sync support.
  static bool _replayLegacyJumpServers(Set<String> touched) {
    final db = SqliteDb.instance;
    // Repeated: a replayed server may be the jump server another waits for.
    var anyReplayed = false;
    var progress = true;
    while (progress) {
      progress = false;
      for (final MapEntry(key: serverId, value: rec)
          in PendingRefs.allLegacyJumpServers(db).entries) {
        final h = rec['h'] as String?;
        final stamp =
            SyncRecorder.stampsOf([(Stores.server.table, serverId)])[(
              Stores.server.table,
              serverId,
            )];
        final spiMap = rec['spi'];
        if (h == null || stamp != h || spiMap is! Map) {
          PendingRefs.clearLegacyJumpServer(db, serverId);
          progress = true;
          continue;
        }
        final jumpIds = [
          for (final j in rec['jumpIds'] as List? ?? const []) j as String,
        ];
        final prevResolved = {
          for (final j in rec['resolvedJumpIds'] as List? ?? const [])
            j as String,
        };
        final hasNewDialableJump = jumpIds.any(
          (jid) =>
              !prevResolved.contains(jid) &&
              _resolvedJumpSshNodeIds(db, jid).isNotEmpty,
        );
        if (!hasNewDialableJump) {
          continue;
        }
        final SyncOp op = (
          c: rec['c'] as String? ?? Stores.server.table,
          id: rec['id'] as String? ?? serverId,
          h: h,
          d: null,
        );
        final applied = SyncRecorder.receiving(
          h,
          () => _applyLegacyServerOp(
            op,
            serverId,
            Map<String, dynamic>.from(spiMap),
            const {},
            touched,
            replay: true,
          ),
        );
        // One that cannot be written is not tried again.
        if (applied == null) {
          PendingRefs.clearLegacyJumpServer(db, serverId);
        } else {
          anyReplayed = true;
        }
        touched.add(Stores.server.table);
        progress = true;
      }
    }
    return anyReplayed;
  }

  static void _rewriteAliasedIds(String table, Map<String, dynamic> map) {
    if (table == 'node') {
      if (map['via'] case final String via) {
        map['via'] = _aliasOf('node', via) ?? via;
      }
      if (map['credentialId'] case final String cid) {
        map['credentialId'] = _aliasOf('credential', cid) ?? cid;
      }
      if (map['accountId'] case final String aid) {
        map['accountId'] = _aliasOf('tailscale_account', aid) ?? aid;
      }
      if (map['ownerServerId'] case final String sid) {
        map['ownerServerId'] = _aliasOf('server', sid) ?? sid;
      }
    } else if (table == 'credential') {
      if (map['ownerServerId'] case final String sid) {
        map['ownerServerId'] = _aliasOf('server', sid) ?? sid;
      }
      if (map['keyIds'] case final List<Object?> rawKeys) {
        map['keyIds'] = [
          for (final k in rawKeys)
            if (k is String) _aliasOf('private_key', k) ?? k,
        ];
      }
    } else if (table == 'server') {
      if (map['routes'] case final List<Object?> rawRoutes) {
        map['routes'] = <Map<String, dynamic>>[
          for (final r in rawRoutes)
            if (r is Map)
              <String, dynamic>{
                for (final e in r.entries) '${e.key}': e.value,
                if (r['nodeId'] is String)
                  'nodeId':
                      _aliasOf('node', r['nodeId'] as String) ?? r['nodeId'],
              },
        ];
      }
    }
  }

  static bool _shouldDeferPending(
    String table,
    String id,
    Map<String, dynamic> map,
    String hlc,
  ) {
    final db = SqliteDb.instance;
    if (table == 'credential') {
      final ownerId = map['ownerServerId'] as String?;
      if (ownerId != null && ownerId.isNotEmpty) {
        final serverExists = db.select(
          'SELECT 1 FROM server WHERE id = ? AND held = 0;',
          [ownerId],
        ).isNotEmpty;
        if (!serverExists) {
          PendingRefs.setPendingCredential(db, id, map, hlc: hlc);
          return true;
        }
      }
      return false;
    }

    if (table == 'node') {
      final ownerId = map['ownerServerId'] as String?;
      if (ownerId != null && ownerId.isNotEmpty) {
        final serverExists = db.select(
          'SELECT 1 FROM server WHERE id = ? AND held = 0;',
          [ownerId],
        ).isNotEmpty;
        if (!serverExists) {
          PendingRefs.setPendingNode(db, id, map, hlc: hlc);
          return true;
        }
      }
      final kind = map['kind'] as String?;
      if (kind == 'ssh' || kind == 'monitor') {
        final credId = map['credentialId'] as String?;
        if (credId == null ||
            db.select(
              'SELECT 1 FROM credential c '
              'LEFT JOIN server s ON s.id = c.owner_server_id '
              'WHERE c.id = ? AND c.kind = ? AND c.held = 0 '
              '  AND (s.id IS NULL OR s.held = 0);',
              [credId, kind],
            ).isEmpty) {
          PendingRefs.setPendingNode(db, id, map, hlc: hlc);
          return true;
        }
      } else if (kind == 'tailscale') {
        final accId = map['accountId'] as String?;
        if (accId == null ||
            db.select(
              'SELECT 1 FROM tailscale_account WHERE id = ? AND held = 0;',
              [accId],
            ).isEmpty) {
          PendingRefs.setPendingNode(db, id, map, hlc: hlc);
          return true;
        }
      }
      return false;
    }

    return false;
  }

  /// Resolves pending synced/restored credentials, nodes, `node.via`,
  /// optional node credentials, and `server_route` entries in a fixed-point
  /// loop until no further progress can be made.
  ///
  /// Returns the set of entity table names modified.
  static Set<String> resolvePendingRefs({
    Map<String, String> extraNodeAliases = const {},
    Map<String, String> extraCredAliases = const {},
    Map<String, String> extraTailscaleAliases = const {},
  }) {
    final db = SqliteDb.instance;
    final touched = <String>{};
    var progress = true;

    while (progress) {
      progress = false;

      // 1. Materialize pending credentials whose owner server has arrived.
      for (final rec in PendingRefs.allPendingCredentials(db).values) {
        final map = Map<String, dynamic>.from(rec.data);
        _rewriteAliasedIds('credential', map);
        final ownerId = map['ownerServerId'] as String?;
        if (ownerId != null &&
            db.select('SELECT 1 FROM server WHERE id = ? AND held = 0;', [
              ownerId,
            ]).isEmpty) {
          continue;
        }
        final yielded = _yieldName(
          Stores.credential,
          'credential',
          rec.id,
          rec.hlc ?? '',
          map,
        );
        if (yielded == null) {
          PendingRefs.clearPendingCredential(db, rec.id);
          progress = true;
          continue;
        }
        final item = Stores.credential.fromJson(map);
        if (item == null) {
          PendingRefs.clearPendingCredential(db, rec.id);
          continue;
        }
        void apply() {
          runStoreTransaction(() {
            yielded();
            Stores.credential.write(item);
            Stores.credential.writeLinks(item);
            Stores.credential.synced.stamp(item.id);
            PendingRefs.clearPendingCredential(db, rec.id);
          });
        }

        try {
          if (rec.hlc case final h?) {
            SyncRecorder.receiving(h, apply);
          } else {
            apply();
          }
          touched.add(Stores.credential.table);
          progress = true;
        } on SqliteException catch (e) {
          Loggers.app.warning('Pending credential skipped ${rec.id}', e);
        }
      }

      // 2. Materialize pending nodes whose required parents have arrived.
      for (final rec in PendingRefs.allPendingNodes(db).values) {
        final map = Map<String, dynamic>.from(rec.data);
        _rewriteAliasedIds('node', map);
        if (map['accountId'] case final String aid) {
          map['accountId'] = extraTailscaleAliases[aid] ?? aid;
        }
        if (map['credentialId'] case final String cid) {
          map['credentialId'] = extraCredAliases[cid] ?? cid;
        }
        final ownerId = map['ownerServerId'] as String?;
        if (ownerId != null &&
            db.select('SELECT 1 FROM server WHERE id = ? AND held = 0;', [
              ownerId,
            ]).isEmpty) {
          continue;
        }
        final kind = map['kind'] as String?;
        if (kind == 'ssh' || kind == 'monitor') {
          final cid = map['credentialId'] as String?;
          if (cid == null ||
              db.select(
                'SELECT 1 FROM credential c '
                'LEFT JOIN server s ON s.id = c.owner_server_id '
                'WHERE c.id = ? AND c.kind = ? AND c.held = 0 '
                '  AND (s.id IS NULL OR s.held = 0);',
                [cid, kind],
              ).isEmpty) {
            continue;
          }
        } else if (kind == 'tailscale') {
          final aid = map['accountId'] as String?;
          if (aid == null ||
              db.select(
                'SELECT 1 FROM tailscale_account WHERE id = ? AND held = 0;',
                [aid],
              ).isEmpty) {
            continue;
          }
        }

        final yielded = _yieldName(
          Stores.node,
          'node',
          rec.id,
          rec.hlc ?? '',
          map,
        );
        if (yielded == null) {
          PendingRefs.clearPendingNode(db, rec.id);
          progress = true;
          continue;
        }
        final item = Stores.node.fromJson(map);
        if (item == null) {
          PendingRefs.clearPendingNode(db, rec.id);
          continue;
        }
        void apply() {
          runStoreTransaction(() {
            yielded();
            Stores.node.write(item);
            Stores.node.writeLinks(item);
            Stores.node.synced.stamp(item.id);
            PendingRefs.clearPendingNode(db, rec.id);
          });
        }

        try {
          if (rec.hlc case final h?) {
            SyncRecorder.receiving(h, apply);
          } else {
            apply();
          }
          touched.add(Stores.node.table);
          progress = true;
        } on SqliteException catch (e) {
          Loggers.app.warning('Pending node skipped ${rec.id}', e);
        }
      }

      // 3. Resolve pending `node.via`.
      for (final entry in PendingRefs.allNodeVias(db).entries) {
        final nodeId = entry.key;
        final rawTarget = entry.value;
        final nodeExists = db.select(
          'SELECT 1 FROM node WHERE id = ? AND held = 0;',
          [nodeId],
        ).isNotEmpty;
        if (!nodeExists) {
          PendingRefs.clearNodeVia(db, nodeId);
          continue;
        }
        final resolved = _resolveTargetId(
          db,
          'node',
          rawTarget,
          extraNodeAliases,
        );
        if (resolved != null) {
          db.execute('UPDATE node SET via = ? WHERE id = ?;', [
            resolved,
            nodeId,
          ]);
          PendingRefs.clearNodeVia(db, nodeId);
          touched.add(Stores.node.table);
          touched.add(Stores.server.table);
          progress = true;
        }
      }

      // 4. Resolve pending optional `credentialId`s (proxy, cloudflare).
      for (final entry in PendingRefs.allNodeCreds(db).entries) {
        final nodeId = entry.key;
        final rawTarget = entry.value;
        final nodeKind = NodeKind.tryFromName(
          db
              .select(
                'SELECT kind FROM node WHERE id = ? AND held = 0;',
                [nodeId],
              )
              .firstOrNull?['kind'],
        );
        final credKind = nodeKind != null && nodeKind.credentialOptional
            ? nodeKind.credentialKind!.name
            : null;
        if (credKind == null) {
          PendingRefs.clearNodeCred(db, nodeId);
          continue;
        }
        final resolved = _resolveTargetId(
          db,
          'credential',
          rawTarget,
          extraCredAliases,
          extraWhere: ' AND kind = ?',
          extraArgs: [credKind],
        );
        if (resolved != null) {
          db.execute(
            'UPDATE node SET credential_id = ?, credential_kind = ? WHERE id = ?;',
            [resolved, credKind, nodeId],
          );
          PendingRefs.clearNodeCred(db, nodeId);
          touched.add(Stores.node.table);
          progress = true;
        }
      }

      // 5. Resolve pending `server_route` entries.
      for (final entry in PendingRefs.allServerRoutes(db).entries) {
        final serverId = entry.key;
        final serverExists = db.select(
          'SELECT 1 FROM server WHERE id = ? AND held = 0;',
          [serverId],
        ).isNotEmpty;
        if (!serverExists) {
          PendingRefs.clearServerRoutes(db, serverId);
          continue;
        }
        final remaining = <PendingServerRoute>[];
        var serverChanged = false;
        for (final pr in entry.value) {
          final resolved = _resolveTargetId(
            db,
            'node',
            pr.nodeId,
            extraNodeAliases,
          );
          if (resolved != null) {
            db.execute(
              'INSERT OR REPLACE INTO server_route (server_id, ord, node_id, enabled) '
              'VALUES (?, ?, ?, ?);',
              [serverId, pr.ord, resolved, pr.enabled ? 1 : 0],
            );
            serverChanged = true;
          } else {
            remaining.add(pr);
          }
        }
        if (serverChanged) {
          PendingRefs.setServerRoutes(db, serverId, remaining);
          touched.add(Stores.server.table);
          progress = true;
        }
      }
    }

    return touched;
  }

  static String? _resolveTargetId(
    Database db,
    String table,
    String rawId,
    Map<String, String> extraAliases, {
    String extraWhere = '',
    List<Object?> extraArgs = const [],
  }) {
    final extra = extraAliases[rawId];
    final syncAlias = _aliasOf(table, rawId);
    final heldFilter = HeldRows.supportsHeld(table) ? ' AND t.held = 0' : '';
    final ownerJoin = (table == 'node' || table == 'credential')
        ? ' LEFT JOIN server s ON s.id = t.owner_server_id'
        : '';
    final ownerFilter = (table == 'node' || table == 'credential')
        ? ' AND (s.id IS NULL OR s.held = 0)'
        : '';
    for (final candidate in <String?>[extra, syncAlias, rawId]) {
      if (candidate == null || candidate.isEmpty) continue;
      if (db.select(
        'SELECT 1 FROM $table t$ownerJoin '
        'WHERE t.id = ?$heldFilter$ownerFilter$extraWhere;',
        [candidate, ...extraArgs],
      ).isNotEmpty) {
        return candidate;
      }
    }
    return null;
  }

  /// The names a table holds once (per `scope` column, its JSON field).
  ///
  /// For `node` (across kinds) and `credential` (per `kind`), only shared
  /// (`name IS NOT NULL`) non-held (`held = 0`) rows participate.
  static const _uniqueNames = <String, ({String scope, String scopeJson})?>{
    'private_key': null,
    'tailscale_account': null,
    'bmc_credential': null,
    'snippet': null,
    'node': null,
    'credential': (scope: 'kind', scopeJson: 'kind'),
    'remote_desktop_profile': (scope: 'server_id', scopeJson: 'serverId'),
  };

  /// Two devices naming two records alike: the one stamped later keeps the
  /// name, the other is given `<name> (<its id's start>)`. Derived from the
  /// stamps alone and written unstamped, so every device comes to the same
  /// names and none sends a rename that could race another's.
  ///
  /// The rename of the record here, if any, to run with the write (nothing
  /// to do: a no-op); null when the one here is the same record in every
  /// field but the id, as two devices that each restored a backup written
  /// before ids existed hold one: the op's id then names it from now on.
  static void Function()? _yieldName(
    EntityStore store,
    String c,
    String id,
    String h,
    Map<String, dynamic> map,
  ) {
    void none() {}
    if (!_uniqueNames.containsKey(store.table)) return none;
    final name = map['name'];
    if (name is! String) return none;
    final scope = _uniqueNames[store.table];
    final heldFilter = store.hasHeldColumn ? ' AND held = 0' : '';
    final rows = store.db.select(
      'SELECT id FROM ${store.table} WHERE name = ? AND id != ?$heldFilter'
      '${scope == null ? '' : ' AND ${scope.scope} IS ?'};',
      [name, id, if (scope != null) map[scope.scopeJson]],
    );
    if (rows.isEmpty) return none;
    final holder = rows.first['id'] as String;
    if (store.db.select('SELECT 1 FROM ${store.table} WHERE id = ?;', [
          id,
        ]).isEmpty &&
        _sameBut(store, holder, map)) {
      _alias(c, id, holder);
      return null;
    }
    final heldStamp = SyncRecorder.stampsOf([(c, holder)])[(c, holder)] ?? '';
    if (h.compareTo(heldStamp) > 0) {
      final renamed = _suffixed(store, name, holder, scope, map);
      return () => store.db.execute(
        'UPDATE ${store.table} SET name = ? WHERE id = ?;',
        [renamed, holder],
      );
    }
    map['name'] = _suffixed(store, name, id, scope, map);
    return none;
  }

  /// Whether [holder] is [map] in every field but the id.
  static bool _sameBut(
    EntityStore store,
    String holder,
    Map<String, dynamic> map,
  ) {
    final item = store.fetchOneRaw(holder);
    final incoming = store.fromJson({...map, 'id': holder});
    if (item == null || incoming == null) return false;
    return jsonEncode(store.toJson(item)) ==
        jsonEncode(store.toValueJson(incoming));
  }

  /// The id this device holds another device's record [id] under, the same
  /// record made under two ids ([_yieldName]).
  static String? _aliasOf(String c, String id) {
    try {
      return SqliteDb.instance
              .select('SELECT v FROM sync_state WHERE k = ?;', ['alias:$c:$id'])
              .firstOrNull?['v']
          as String?;
    } on SqliteException {
      return null;
    }
  }

  static void _alias(String c, String id, String local) => SqliteDb.instance.execute(
    'INSERT INTO sync_state (k, v) VALUES (?, ?) ON CONFLICT (k) DO UPDATE SET v = excluded.v;',
    ['alias:$c:$id', local],
  );

  static String _suffixed(
    EntityStore store,
    String name,
    String id,
    ({String scope, String scopeJson})? scope,
    Map<String, dynamic> map,
  ) {
    final heldFilter = store.hasHeldColumn ? ' AND held = 0' : '';
    bool isFree(String candidate) => store.db.select(
      'SELECT 1 FROM ${store.table} WHERE name = ? AND id != ?$heldFilter'
      '${scope == null ? '' : ' AND ${scope.scope} IS ?'};',
      [candidate, id, if (scope != null) map[scope.scopeJson]],
    ).isEmpty;

    for (final len in [6, id.length]) {
      final candidate = '$name (${id.substring(0, len.clamp(0, id.length))})';
      if (isFree(candidate)) return candidate;
    }
    for (var n = 2; ; n++) {
      final candidate = '$name ($id) $n';
      if (isFree(candidate)) return candidate;
    }
  }
}
