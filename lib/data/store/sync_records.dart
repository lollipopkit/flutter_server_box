import 'dart:async';
import 'dart:convert';

import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/core/ssh/host_keys.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/legacy_spi.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_proxy.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/store/benchmark.dart';
import 'package:server_box/data/store/entity_store.dart';
import 'package:server_box/data/store/pending_ref.dart';
import 'package:server_box/data/store/picked_files.dart';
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
      proxies: nodes || credentials,
      tailscale: written.contains(Stores.tailscaleAccount.table),
      creds: written.contains(Stores.bmcCredential.table),
      bmcTargets: written.contains(Stores.bmcTarget.table),
      snippets: written.contains(Stores.snippet.table),
      forwards: written.contains(Stores.portForward.table),
      remoteDesktops: written.contains(Stores.remoteDesktop.table),
      containers: servers,
      keysBefore: keysBefore,
      tailscaleAccountsBefore: tailscaleAccountsBefore,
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

  @override
  bool claims(String c) =>
      Stores.syncedEntities.containsKey(c) || c == _legacyProxyTable;

  static const _legacyProxyTable = 'ssh_proxy';

  @override
  Object? Function(String c, String id) reader() {
    final entities = Stores.syncedEntities;
    Map<String, Object?>? containers;
    Map<String, Object?>? pves;
    Map<String, String>? pendingVias;
    Map<String, String>? pendingCreds;
    Map<String, PendingNodeJump>? pendingJumps;
    return (c, id) {
      final store = entities[c];
      final item = store?.fetchOneRaw(id);
      if (store == null || item == null) return null;
      final rawJson = c == Stores.node.table
          ? Stores.node.exportJson(
              item as Node,
              pendingVia:
                  (pendingVias ??= PendingRefs.allNodeVias(store.db))[id],
              pendingCred:
                  (pendingCreds ??= PendingRefs.allNodeCreds(store.db))[id],
              pendingJump:
                  (pendingJumps ??= PendingRefs.allNodeJumpEntries(store.db))[id],
            )
          : store.toJson(item);
      final json = SyncRecords.plain(rawJson);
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

    // Pass 2: link edges (`node.via`, `ProxyNode.credentialId`, `server_route`,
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
    // and purge held rows that are no longer referenced.
    final resolvedTables = resolvePendingRefs();
    touched.addAll(resolvedTables);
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
          PendingRefs.isLegacyDeletedProxy(db, target);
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
      final db = SqliteDb.instance;
      final credId = RouteIds.proxyCredential(id);
      final stamps = SyncRecorder.stampsOf([
        ('node', id),
        ('credential', credId),
      ]);
      final localNodeStamp = stamps[('node', id)] ?? '';
      final nodeDeleteWins =
          localNodeStamp.isEmpty || op.h.compareTo(localNodeStamp) > 0;
      if (nodeDeleteWins) {
        legacyProxyDeleted.add(id);
        legacyProxyDeleted.add(op.id);
        PendingRefs.markLegacyDeletedProxy(db, id);
        if (op.id != id) PendingRefs.markLegacyDeletedProxy(db, op.id);
        _deleteOrHold(Stores.node, id);
      }
      final localCredStamp = stamps[('credential', credId)] ?? '';
      final credDeleteWins =
          localCredStamp.isEmpty || op.h.compareTo(localCredStamp) > 0;
      if (credDeleteWins &&
          db.select(
            'SELECT 1 FROM credential WHERE id = ? LIMIT 1;',
            [credId],
          ).isNotEmpty) {
        _deleteOrHold(Stores.credential, credId);
      }
      SyncRecorder.record(op.c, op.id);
      return nodeDeleteWins || credDeleteWins;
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

    SqliteStore.transact(() {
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
          PendingRefs.clearLegacyDeletedProxy(SqliteDb.instance, finalNode.id);
          if (op.id != finalNode.id) {
            PendingRefs.clearLegacyDeletedProxy(SqliteDb.instance, op.id);
          }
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
    if (store.hasHeldColumn && HeldRows.isReferenced(db, store.table, id)) {
      HeldRows.markHeld(db, store.table, id);
    } else {
      if (store == Stores.node) {
        if (db.select(
          "SELECT 1 FROM node WHERE id = ? AND kind = 'ssh' LIMIT 1;",
          [id],
        ).isNotEmpty) {
          sshNodesToForget.add(id);
        }
      } else if (store == Stores.server) {
        for (final row in db.select(
          "SELECT id FROM node WHERE owner_server_id = ? AND kind = 'ssh';",
          [id],
        )) {
          sshNodesToForget.add(row['id'] as String);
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
    if (sshNodesToForget.isNotEmpty && getIt.isRegistered<SettingStore>()) {
      for (final nid in sshNodesToForget) {
        unawaited(forgetHostKeyFingerprints(nid));
      }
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
      SqliteStore.transact(() {
        yielded();
        store.write(item);
        store.synced.stamp(id);
        if (id != op.id) SyncRecorder.record(op.c, op.id);
        if (store == Stores.node) {
          PendingRefs.clearPendingNode(store.db, id);
          PendingRefs.clearLegacyDeletedProxy(store.db, id);
          if (op.id != id) {
            PendingRefs.clearLegacyDeletedProxy(store.db, op.id);
          }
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
  static Spi? _applyLegacyServerOp(
    SyncOp op,
    String serverId,
    Map<String, dynamic> spiMap,
    Map<Object?, Object?> envelope,
    Set<String> touched,
  ) {
    final rawSpi = Stores.server.fromJson(spiMap);
    if (rawSpi == null) return null;
    // Rewrite legacy proxyId and tailscaleAccountId through recorded aliases
    // before lifting so derived TailscaleNode / ProxyNode FKs target canonical
    // ids rather than aliased/deleted ones.
    final aliasedSsh = rawSpi.ssh?.copyWith(
      proxyId: rawSpi.ssh!.proxyId == null
          ? null
          : () {
              final raw = rawSpi.ssh!.proxyId!;
              return _aliasOf('node', raw) ??
                  _aliasOf(_legacyProxyTable, raw) ??
                  raw;
            },
      tailscaleAccountId: rawSpi.ssh!.tailscaleAccountId == null
          ? null
          : () {
              final raw = rawSpi.ssh!.tailscaleAccountId!;
              return _aliasOf('tailscale_account', raw) ?? raw;
            },
    );
    final aliasedMon = rawSpi.monitorHttp == null
        ? null
        : rawSpi.monitorHttp!.tailscaleAccountId == null
        ? rawSpi.monitorHttp
        : rawSpi.monitorHttp!.withTailscaleAccountId(
            _aliasOf(
                  'tailscale_account',
                  rawSpi.monitorHttp!.tailscaleAccountId!,
                ) ??
                rawSpi.monitorHttp!.tailscaleAccountId!,
          );
    final spi = rawSpi.copyWith(ssh: aliasedSsh, monitorHttp: aliasedMon);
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

    final lifted = LegacySpi.lift(
      spi,
      resolveJumpNodes: (jid) => Stores.server.dialableSshNodeIdsOf(
        _aliasOf('server', jid) ?? jid,
        forServerId: serverId,
      ),
      proxyExists: proxyExists,
      tailscaleAccountName: tailscaleName,
    );

    bool canWriteDerived(String table, String objId) => _canWriteDerived(
      db,
      table,
      objId,
      intentHlc: op.h,
      intentUpdatedAt: SyncRecorder.msOf(op.h),
    );

    late Spi filteredCanonicalSpi;
    try {
      SqliteStore.transact(() {
        final sshNodesBefore = Stores.server.sshNodeAddressesOf(serverId);
        final canonicalSpi = lifted.spi.withoutLegacyConnectionFields();
        Stores.server.write(canonicalSpi);
        Stores.server.synced.stamp(serverId);
        if (serverId != op.id) SyncRecorder.record(op.c, op.id);
        Stores.server.dropCache();
        Stores.container.restoreOne(
          serverId,
          envelope['container'] ?? const <String, Object?>{},
          notify: false,
        );
        Stores.pve.restoreOne(serverId, envelope['pve'], notify: false);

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
        final suppressedNodeIds = <String>{};
        for (final node in lifted.nodes) {
          if (!canWriteDerived('node', node.id)) {
            // Exclude derived nodes suppressed by a newer tombstone (no live
            // row exists) so neither link pass buffers them as pending routes.
            // Keep routes to live nodes (promoted to shared or newer live stamp).
            if (db.select(
              'SELECT 1 FROM node WHERE id = ? AND held = 0;',
              [node.id],
            ).isEmpty) {
              suppressedNodeIds.add(node.id);
            }
            continue;
          }
          Stores.node.write(node);
          writtenNodes.add(node);
          touched.add(Stores.node.table);
        }
        for (final node in writtenNodes) {
          Stores.node.writeLinks(node);
          Stores.node.synced.stamp(node.id);
        }

        filteredCanonicalSpi = suppressedNodeIds.isEmpty
            ? canonicalSpi
            : canonicalSpi.copyWith(
                routes: [
                  for (final r in canonicalSpi.routes)
                    if (!suppressedNodeIds.contains(r.nodeId)) r,
                ],
              );
        Stores.server.writeLinks(filteredCanonicalSpi);
        // What the previous lift wrote and this one no longer routes through:
        // removed at the op's own time, so every device lifting it agrees.
        final cleaned = Stores.server.cleanupOrphanedOwned(
          serverId,
          at: SyncRecorder.msOf(op.h),
          mayDelete: (table, id) {
            final stamp =
                SyncRecorder.stampsOf([(table, id)])[(table, id)] ?? '';
            return op.h.compareTo(stamp) > 0;
          },
        );
        if (cleaned.nodesChanged) {
          touched.add(Stores.node.table);
          Stores.node.dropCache();
        }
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

        final writtenNodeIds = <String>{
          for (final node in writtenNodes) node.id,
        };
        for (final pts in lifted.pendingTailscaleNodes) {
          PendingRefs.setPendingNode(db, pts.id, pts.toJson(), hlc: op.h);
        }
        for (final pvr in lifted.pendingViaRefs) {
          // Only attach pending links to nodes whose derived update actually
          // won against local stamps (never re-blocking a newer v53 direct edit).
          if (!writtenNodeIds.contains(pvr.nodeId)) continue;
          if (!PendingRefs.isLegacyDeletedProxy(db, pvr.targetNodeId)) {
            PendingRefs.setNodeVia(db, pvr.nodeId, pvr.targetNodeId);
          }
        }
        for (final pjr in lifted.pendingJumpRefs) {
          if (!writtenNodeIds.contains(pjr.nodeId)) continue;
          PendingRefs.setNodeJump(
            db,
            pjr.nodeId,
            pjr.jumpServerIds,
            hlc: op.h,
            updatedAt: SyncRecorder.msOf(op.h),
          );
        }
      });
    } on SqliteException catch (e) {
      Loggers.app.warning('Sync skipped legacy server/${op.id}', e);
      return null;
    }
    return filteredCanonicalSpi;
  }

  /// Whether a legacy derived write at `(intentHlc, intentUpdatedAt)` may
  /// create or overwrite `(table, objId)` without clobbering a promoted shared
  /// object, a newer per-object stamp, or a newer tombstone.
  static bool _canWriteDerived(
    Database db,
    String table,
    String objId, {
    required String? intentHlc,
    required int intentUpdatedAt,
    bool requireExplicitSupersedeIfHeld = false,
  }) {
    final shared = db.select(
      'SELECT 1 FROM $table WHERE id = ? AND owner_server_id IS NULL AND held = 0;',
      [objId],
    ).isNotEmpty;
    if (shared) return false;

    final existingHlc =
        SyncRecorder.stampsOf([(table, objId)])[(table, objId)] ?? '';
    final tombRow = db
        .select(
          'SELECT deleted_at FROM tombstone WHERE tbl = ? AND row_id = ?;',
          [table, objId],
        )
        .firstOrNull;
    final deletedAt = tombRow?['deleted_at'] as int?;

    final hasIntentHlc = intentHlc != null && intentHlc.isNotEmpty;
    final hasExistingHlc = existingHlc.isNotEmpty;
    if (hasIntentHlc && hasExistingHlc) {
      if (intentHlc.compareTo(existingHlc) <= 0) return false;
      if (deletedAt != null && deletedAt > SyncRecorder.msOf(existingHlc)) {
        if (SyncRecorder.msOf(intentHlc) <= deletedAt) return false;
      }
      return true;
    }

    if (deletedAt != null) {
      final intentMs = hasIntentHlc
          ? SyncRecorder.msOf(intentHlc)
          : intentUpdatedAt;
      if (intentMs <= deletedAt) return false;
      return true;
    }

    if (requireExplicitSupersedeIfHeld) return false;
    return true;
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
      if (map['pendingJumpIds'] case final List<Object?> rawJumps) {
        map['pendingJumpIds'] = [
          for (final j in rawJumps)
            if (j is String && j.isNotEmpty) _aliasOf('server', j) ?? j,
        ];
      }
    } else if (table == 'credential') {
      if (map['ownerServerId'] case final String sid) {
        map['ownerServerId'] = _aliasOf('server', sid) ?? sid;
      }
      if (map['pendingJumpIds'] case final List<Object?> rawJumps) {
        map['pendingJumpIds'] = [
          for (final j in rawJumps)
            if (j is String && j.isNotEmpty) _aliasOf('server', j) ?? j,
        ];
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
  /// `ProxyNode.credentialId`, and `server_route` entries in a fixed-point
  /// loop until no further progress can be made.
  ///
  /// Returns the set of entity table names modified.
  static Set<String> resolvePendingRefs({
    Map<String, String> extraNodeAliases = const {},
    Map<String, String> extraCredAliases = const {},
    Map<String, String> extraTailscaleAliases = const {},
    Set<String>? touchedServerIds,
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
          SqliteStore.transact(() {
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
          SqliteStore.transact(() {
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

      // 3. Resolve pending `server_route` entries before jump expansion so
      //    newly materialized targets and bastions carry their true `ord` and
      //    `enabled` flags.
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
            final enabledInt = pr.enabled ? 1 : 0;
            final existingAtOrd = db
                .select(
                  'SELECT node_id, enabled FROM server_route '
                  'WHERE server_id = ? AND ord = ?;',
                  [serverId, pr.ord],
                )
                .firstOrNull;
            final sameSlot =
                existingAtOrd != null &&
                existingAtOrd['node_id'] as String == resolved &&
                (existingAtOrd['enabled'] as int? ?? 1) == enabledInt;
            if (!sameSlot) {
              var targetOrd = pr.ord;
              if (existingAtOrd != null) {
                targetOrd =
                    (db
                            .select(
                              'SELECT MAX(ord) AS m FROM server_route WHERE server_id = ?;',
                              [serverId],
                            )
                            .firstOrNull?['m'] as int? ??
                        -1) +
                    1;
              }
              db.execute(
                'INSERT INTO server_route (server_id, ord, node_id, enabled) '
                'VALUES (?, ?, ?, ?);',
                [serverId, targetOrd, resolved, enabledInt],
              );
            }
            serverChanged = true;
          } else {
            remaining.add(pr);
          }
        }
        if (serverChanged) {
          PendingRefs.setServerRoutes(db, serverId, remaining);
          touched.add(Stores.server.table);
          touchedServerIds?.add(serverId);
          progress = true;
        }
      }

      // 4a. Resolve pending legacy jump server references by server ID,
      //     rebuilding all eligible jump route alternatives in configured order
      //     while keeping cyclic or still-missing bastions pending.
      final pendingJumpEntries = PendingRefs.allNodeJumpEntries(db);
      if (pendingJumpEntries.isNotEmpty) {
        final pendingViasSnapshot = Map<String, String>.of(
          PendingRefs.allNodeVias(db),
        );
        final baseNodeMap = Stores.node.fetchByIds(pendingJumpEntries.keys);
        final groupedByOwner =
            <
              (String, String),
              List<
                ({
                  String nodeId,
                  Node node,
                  PendingNodeJump jump,
                  int ord,
                  int enabled,
                })
              >
            >{};
        final hopOnly =
            <({String nodeId, Node node, PendingNodeJump jump})>[];
        for (final entry in pendingJumpEntries.entries) {
          final nodeId = entry.key;
          final node = baseNodeMap[nodeId];
          if (node == null) {
            PendingRefs.clearNodeJump(db, nodeId);
            continue;
          }
          final owner = node.ownerServerId;
          if (owner == null) {
            hopOnly.add((nodeId: nodeId, node: node, jump: entry.value));
          } else {
            final routeRow = db
                .select(
                  'SELECT ord, enabled FROM server_route '
                  'WHERE server_id = ? AND node_id = ? LIMIT 1;',
                  [owner, nodeId],
                )
                .firstOrNull;
            int? ord;
            int? enabled;
            if (routeRow != null) {
              ord = routeRow['ord'] as int? ?? 0;
              enabled = routeRow['enabled'] as int? ?? 1;
            } else {
              for (final pr in PendingRefs.serverRoutesOf(db, owner)) {
                final resolvedPendingId =
                    _resolveTargetId(db, 'node', pr.nodeId, extraNodeAliases) ??
                    _aliasOf('node', pr.nodeId) ??
                    extraNodeAliases[pr.nodeId] ??
                    pr.nodeId;
                if (resolvedPendingId == nodeId) {
                  ord = pr.ord;
                  enabled = pr.enabled ? 1 : 0;
                  break;
                }
              }
            }
            if (ord == null || enabled == null) {
              // Owned node retained only as a hop (no physical or pending route
              // on its owner): still allow link resolution without recreating a
              // route on the owner server.
              hopOnly.add((nodeId: nodeId, node: node, jump: entry.value));
              continue;
            }
            final groupKey = (
              owner,
              entry.value.jumpServerIds.join('\u0000'),
            );
            (groupedByOwner[groupKey] ??= []).add((
              nodeId: nodeId,
              node: node,
              jump: entry.value,
              ord: ord,
              enabled: enabled,
            ));
          }
        }

        final dialableCache = <String, List<String>>{};
        List<String> dialableOf(String serverId) =>
            dialableCache[serverId] ??= Stores.server.dialableSshNodeIdsOf(
              serverId,
            );

        final nodeEdgeCache = <String, ({String? owner, String? via})?>{};
        ({String? owner, String? via})? nodeEdgeOf(String nid) {
          if (nodeEdgeCache.containsKey(nid)) return nodeEdgeCache[nid];
          final r = db
              .select(
                'SELECT owner_server_id, via FROM node WHERE id = ? AND held = 0;',
                [nid],
              )
              .firstOrNull;
          final val = r == null
              ? null
              : (
                  owner: r['owner_server_id'] as String?,
                  via: r['via'] as String?,
                );
          nodeEdgeCache[nid] = val;
          return val;
        }

        bool wouldCloseJumpCycle({
          required String hopId,
          required Set<String> forbiddenNodeIds,
          required String? ownerServerId,
        }) {
          final visitedNodes = <String>{};
          final visitedServers = <String>{};
          final stack = <String>[hopId];
          while (stack.isNotEmpty) {
            final cur = stack.removeLast();
            if (forbiddenNodeIds.contains(cur)) return true;
            if (!visitedNodes.add(cur)) continue;
            final edge = nodeEdgeOf(cur);
            if (edge != null) {
              if (ownerServerId != null && edge.owner == ownerServerId) {
                return true;
              }
              if (edge.via case final nextVia? when nextVia.isNotEmpty) {
                stack.add(nextVia);
              }
            }
            if (pendingViasSnapshot[cur] case final pv? when pv.isNotEmpty) {
              stack.add(pv);
              final resolvedPv = _aliasOf('node', pv) ?? extraNodeAliases[pv];
              if (resolvedPv != null && resolvedPv != pv) {
                stack.add(resolvedPv);
              }
            }
            if (pendingJumpEntries[cur] case final pj?) {
              for (final rawJid in pj.jumpServerIds) {
                final jid = _aliasOf('server', rawJid) ?? rawJid;
                if (ownerServerId != null && jid == ownerServerId) {
                  return true;
                }
                if (visitedServers.add(jid)) {
                  stack.addAll(dialableOf(jid));
                  stack.add(RouteIds.sshNode(jid));
                }
              }
            }
          }
          return false;
        }

        ({List<String> hops, Set<String> allKnownHops, bool hasUnresolved})
        resolveJumpHops(
          List<String> jumpServerIds, {
          required Set<String> forbiddenNodeIds,
          required String? ownerServerId,
        }) {
          final hops = <String>[];
          final allKnownHops = <String>{};
          var hasUnresolved = false;
          var anyNonSelf = false;
          for (final rawJid in jumpServerIds) {
            final jid = _aliasOf('server', rawJid) ?? rawJid;
            if (ownerServerId != null && jid == ownerServerId) continue;
            anyNonSelf = true;
            final cappedBeforeBastion =
                hops.length >= LegacySpi.maxLiftedJumpNodes;
            final candidates = dialableOf(jid);
            var addedForBastion = 0;
            var hitCycleForBastion = false;
            for (final hopId in candidates) {
              if (wouldCloseJumpCycle(
                hopId: hopId,
                forbiddenNodeIds: forbiddenNodeIds,
                ownerServerId: ownerServerId,
              )) {
                hitCycleForBastion = true;
                continue;
              }
              allKnownHops.add(hopId);
              if (hops.length < LegacySpi.maxLiftedJumpNodes) {
                if (!hops.contains(hopId)) {
                  hops.add(hopId);
                }
                addedForBastion++;
              }
            }
            // Keep pending intent only for bastions that can still affect the
            // retained 64-hop prefix; a missing bastion after the cap does not
            // delay completion.
            if (!cappedBeforeBastion &&
                (addedForBastion == 0 || hitCycleForBastion)) {
              hasUnresolved = true;
            }
          }
          if (!anyNonSelf) {
            hasUnresolved = true;
          }
          return (
            hops: hops,
            allKnownHops: allKnownHops,
            hasUnresolved: hasUnresolved,
          );
        }

        for (final entry in hopOnly) {
          final ownerId = entry.node.ownerServerId;
          if (entry.node.via != null) {
            if (ownerId != null) {
              PendingRefs.clearNodeJump(db, entry.nodeId);
              touched.add(Stores.node.table);
              progress = true;
            } else {
              final res = resolveJumpHops(
                entry.jump.jumpServerIds,
                forbiddenNodeIds: {entry.nodeId},
                ownerServerId: null,
              );
              if (!res.hasUnresolved) {
                PendingRefs.clearNodeJump(db, entry.nodeId);
                touched.add(Stores.node.table);
                progress = true;
              }
            }
            continue;
          }
          final res = resolveJumpHops(
            entry.jump.jumpServerIds,
            forbiddenNodeIds: {entry.nodeId},
            ownerServerId: ownerId,
          );
          if (res.hops.isEmpty) continue;
          final targetHop = res.hops.first;
          var changed = false;
          if (entry.node.via != targetHop) {
            db.execute('UPDATE node SET via = ? WHERE id = ?;', [
              targetHop,
              entry.nodeId,
            ]);
            nodeEdgeCache[entry.nodeId] = (owner: ownerId, via: targetHop);
            changed = true;
          }
          if (pendingViasSnapshot.remove(entry.nodeId) != null) {
            PendingRefs.clearNodeVia(db, entry.nodeId);
            changed = true;
          }
          if (ownerId != null || !res.hasUnresolved) {
            PendingRefs.clearNodeJump(db, entry.nodeId);
            changed = true;
          }
          if (changed) {
            touched.add(Stores.node.table);
            touched.add(Stores.server.table);
            touchedServerIds?.addAll(Stores.node.dependantsOf(entry.nodeId));
            progress = true;
          }
        }

        String cloneIdFor(String ownerId, int idx, String hop) => idx == 0
            ? RouteIds.sshNode(ownerId, via: hop)
            : idx == 1
            ? RouteIds.sshNodeAlt(ownerId, via: hop)
            : RouteIds.sshNode('$ownerId:$idx', via: hop);

        for (final MapEntry(key: (ownerId, _), value: group)
            in groupedByOwner.entries) {
          group.sort((a, b) => a.ord.compareTo(b.ord));
          final groupNodeIds = {for (final item in group) item.nodeId};
          final res = resolveJumpHops(
            group.first.jump.jumpServerIds,
            forbiddenNodeIds: groupNodeIds,
            ownerServerId: ownerId,
          );
          if (res.hops.isEmpty) continue;
          final hops = res.hops;

          final baseHopForIdx = <int, String>{};
          for (var idx = 0; idx < group.length; idx++) {
            final item = group[idx];
            final currentVia = item.node.via;
            String? collidingHop;
            for (final h in hops) {
              if (cloneIdFor(ownerId, idx, h) == item.nodeId) {
                collidingHop = h;
                break;
              }
            }
            if (collidingHop != null) {
              baseHopForIdx[idx] = collidingHop;
            } else if (currentVia != null && hops.contains(currentVia)) {
              baseHopForIdx[idx] = currentVia;
            } else {
              baseHopForIdx[idx] = hops.first;
            }
          }

          var groupChanged = false;
          // Compare clone tombstones/stamps against the jump intent's own
          // version (falling back to the base node's stamp/timestamp, never
          // the latest unrelated edit to the owner server).
          final baseNodeMeta = db
              .select(
                'SELECT updated_at, rev FROM node WHERE id = ?;',
                [group.first.nodeId],
              )
              .firstOrNull;
          final baseNodeHlc =
              SyncRecorder.stampsOf([('node', group.first.nodeId)])[(
                'node',
                group.first.nodeId,
              )];
          final intentHlc = group.first.jump.hlc ?? baseNodeHlc;
          final intentUpdatedAt =
              group.first.jump.updatedAt ??
              (baseNodeMeta?['updated_at'] as int? ?? 0);
          final intentRev = baseNodeMeta?['rev'] as int? ?? 0;

          final existingPhysicalRows = db.select(
            'SELECT ord, node_id, enabled FROM server_route '
            'WHERE server_id = ? ORDER BY ord;',
            [ownerId],
          );
          final existingPhysicalByNodeId = <String, ({int ord, int enabled})>{
            for (final r in existingPhysicalRows)
              r['node_id'] as String: (
                ord: r['ord'] as int,
                enabled: r['enabled'] as int? ?? 1,
              ),
          };
          final existingPendingRoutes = PendingRefs.serverRoutesOf(db, ownerId);

          for (var idx = 0; idx < group.length; idx++) {
            final item = group[idx];
            final assignedHop = baseHopForIdx[idx]!;
            if (item.node.via != assignedHop) {
              db.execute('UPDATE node SET via = ? WHERE id = ?;', [
                assignedHop,
                item.nodeId,
              ]);
              nodeEdgeCache[item.nodeId] = (owner: ownerId, via: assignedHop);
              groupChanged = true;
            }
            if (pendingViasSnapshot.remove(item.nodeId) != null) {
              PendingRefs.clearNodeVia(db, item.nodeId);
              groupChanged = true;
            }
            if (!res.hasUnresolved) {
              PendingRefs.clearNodeJump(db, item.nodeId);
              groupChanged = true;
            }
          }

          final desiredSshRoutes = <({String nodeId, int enabled})>[];
          final desiredSshNodeIds = <String>{};
          for (final hop in hops) {
            for (var idx = 0; idx < group.length; idx++) {
              final item = group[idx];
              if (baseHopForIdx[idx] == hop) {
                if (desiredSshNodeIds.add(item.nodeId)) {
                  final existing = existingPhysicalByNodeId[item.nodeId];
                  desiredSshRoutes.add((
                    nodeId: item.nodeId,
                    enabled: existing?.enabled ?? item.enabled,
                  ));
                }
                continue;
              }
              final base = item.node;
              if (base is! SshNode) continue;
              final cloneId = cloneIdFor(ownerId, idx, hop);
              if (desiredSshNodeIds.contains(cloneId)) continue;

              final alreadyRouted = existingPhysicalByNodeId[cloneId];
              if (alreadyRouted != null) {
                desiredSshNodeIds.add(cloneId);
                desiredSshRoutes.add((
                  nodeId: cloneId,
                  enabled: alreadyRouted.enabled,
                ));
                continue;
              }

              final cloneRow = db
                  .select('SELECT held FROM node WHERE id = ?;', [cloneId])
                  .firstOrNull;
              final isHeldClone =
                  cloneRow != null && (cloneRow['held'] as int? ?? 0) == 1;
              if (!_canWriteDerived(
                db,
                'node',
                cloneId,
                intentHlc: intentHlc,
                intentUpdatedAt: intentUpdatedAt,
                requireExplicitSupersedeIfHeld: isHeldClone,
              )) {
                continue;
              }

              if (cloneRow == null || isHeldClone) {
                final cloned = base.copyWith(id: cloneId, via: () => hop);
                Stores.node.write(cloned);
                Stores.node.writeLinks(cloned);
                db.execute(
                  'UPDATE node SET updated_at = ?, rev = ? WHERE id = ?;',
                  [intentUpdatedAt, intentRev, cloneId],
                );
                if (intentHlc != null && intentHlc.isNotEmpty) {
                  db.execute(
                    'INSERT OR REPLACE INTO sync_record (c, id, hlc) VALUES (?, ?, ?);',
                    ['node', cloneId, intentHlc],
                  );
                }
                db.execute(
                  "DELETE FROM tombstone WHERE tbl = 'node' AND row_id = ?;",
                  [cloneId],
                );
                nodeEdgeCache[cloneId] = (owner: ownerId, via: hop);
                groupChanged = true;
              }
              desiredSshNodeIds.add(cloneId);
              desiredSshRoutes.add((nodeId: cloneId, enabled: item.enabled));
            }
          }

          // Track every existing route belonging to this legacy jump group
          // (including alternatives displaced by the 64-hop cap) so we replace
          // the group cleanly while preserving unrelated routes (e.g. Monitor).
          final jumpGroupNodeIds = <String>{
            ...desiredSshNodeIds,
            ...groupNodeIds,
            for (final hop in res.allKnownHops)
              for (var idx = 0; idx < group.length; idx++)
                cloneIdFor(ownerId, idx, hop),
          };

          final allExisting =
              <({int ord, bool isPending, String nodeId, int enabled})>[
                for (final r in existingPhysicalRows)
                  (
                    ord: r['ord'] as int,
                    isPending: false,
                    nodeId: r['node_id'] as String,
                    enabled: r['enabled'] as int? ?? 1,
                  ),
                for (final pr in existingPendingRoutes)
                  (
                    ord: pr.ord,
                    isPending: true,
                    nodeId: pr.nodeId,
                    enabled: pr.enabled ? 1 : 0,
                  ),
              ]..sort((a, b) => a.ord.compareTo(b.ord));

          String resolveEntryId(
            ({int ord, bool isPending, String nodeId, int enabled}) entry,
          ) => entry.isPending
              ? (_resolveTargetId(db, 'node', entry.nodeId, extraNodeAliases) ??
                    _aliasOf('node', entry.nodeId) ??
                    extraNodeAliases[entry.nodeId] ??
                    entry.nodeId)
              : entry.nodeId;

          int? firstGroupOrd;
          for (final entry in allExisting) {
            if (jumpGroupNodeIds.contains(resolveEntryId(entry))) {
              firstGroupOrd = entry.ord;
              break;
            }
          }
          final insertionOrd = firstGroupOrd ?? group.first.ord;

          final before = <({bool isPending, String nodeId, int enabled})>[];
          final after = <({bool isPending, String nodeId, int enabled})>[];
          for (final entry in allExisting) {
            if (jumpGroupNodeIds.contains(resolveEntryId(entry))) continue;
            final routeEntry = (
              isPending: entry.isPending,
              nodeId: entry.nodeId,
              enabled: entry.enabled,
            );
            if (entry.ord < insertionOrd) {
              before.add(routeEntry);
            } else {
              after.add(routeEntry);
            }
          }

          final combined = <({bool isPending, String nodeId, int enabled})>[
            ...before,
            for (final r in desiredSshRoutes)
              (isPending: false, nodeId: r.nodeId, enabled: r.enabled),
            ...after,
          ];

          final nextPhysical = <({int ord, String nodeId, int enabled})>[];
          final nextPending = <PendingServerRoute>[];
          for (var i = 0; i < combined.length; i++) {
            final entry = combined[i];
            if (entry.isPending) {
              nextPending.add(
                PendingServerRoute(
                  ord: i,
                  nodeId: entry.nodeId,
                  enabled: entry.enabled == 1,
                ),
              );
            } else {
              nextPhysical.add((
                ord: i,
                nodeId: entry.nodeId,
                enabled: entry.enabled,
              ));
            }
          }

          var physicalChanged =
              nextPhysical.length != existingPhysicalRows.length;
          if (!physicalChanged) {
            for (var i = 0; i < nextPhysical.length; i++) {
              final cur = existingPhysicalRows[i];
              final nxt = nextPhysical[i];
              if ((cur['ord'] as int) != nxt.ord ||
                  (cur['node_id'] as String) != nxt.nodeId ||
                  (cur['enabled'] as int? ?? 1) != nxt.enabled) {
                physicalChanged = true;
                break;
              }
            }
          }
          if (physicalChanged) {
            db.execute('DELETE FROM server_route WHERE server_id = ?;', [
              ownerId,
            ]);
            for (final r in nextPhysical) {
              db.execute(
                'INSERT INTO server_route (server_id, ord, node_id, enabled) '
                'VALUES (?, ?, ?, ?);',
                [ownerId, r.ord, r.nodeId, r.enabled],
              );
            }
            // Remove displaced owned jump clones that are no longer routed or
            // referenced by any other node/server.
            for (final oldNodeId in existingPhysicalByNodeId.keys) {
              if (!jumpGroupNodeIds.contains(oldNodeId) ||
                  desiredSshNodeIds.contains(oldNodeId)) {
                continue;
              }
              final isOwnedByServer = db.select(
                'SELECT 1 FROM node WHERE id = ? AND owner_server_id = ?;',
                [oldNodeId, ownerId],
              ).isNotEmpty;
              if (isOwnedByServer && !HeldRows.isReferenced(db, 'node', oldNodeId)) {
                db.execute('DELETE FROM node WHERE id = ?;', [oldNodeId]);
                PendingRefs.clearForNode(db, oldNodeId);
              }
            }
            groupChanged = true;
          }

          var pendingChanged =
              nextPending.length != existingPendingRoutes.length;
          if (!pendingChanged) {
            for (var i = 0; i < nextPending.length; i++) {
              final cur = existingPendingRoutes[i];
              final nxt = nextPending[i];
              if (cur.ord != nxt.ord ||
                  cur.nodeId != nxt.nodeId ||
                  cur.enabled != nxt.enabled) {
                pendingChanged = true;
                break;
              }
            }
          }
          if (pendingChanged) {
            PendingRefs.setServerRoutes(db, ownerId, nextPending);
            groupChanged = true;
          }

          if (groupChanged) {
            touched.add(Stores.node.table);
            touched.add(Stores.server.table);
            touchedServerIds?.add(ownerId);
            progress = true;
          }
        }
      }

      // 4b. Resolve pending `node.via` (skip nodes owned by pending `nodeJump`
      //     so placeholder IDs never bypass cycle checks or clear jump lists).
      final remainingPendingJumps = PendingRefs.allNodeJumps(db);
      for (final entry in PendingRefs.allNodeVias(db).entries) {
        final nodeId = entry.key;
        if (remainingPendingJumps.containsKey(nodeId)) continue;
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
        if (resolved != null && !_viaChainReaches(db, resolved, nodeId)) {
          db.execute('UPDATE node SET via = ? WHERE id = ?;', [
            resolved,
            nodeId,
          ]);
          PendingRefs.clearNodeVia(db, nodeId);
          touched.add(Stores.node.table);
          touched.add(Stores.server.table);
          touchedServerIds?.addAll(Stores.node.dependantsOf(nodeId));
          progress = true;
        }
      }

      // 5. Resolve pending `ProxyNode.credentialId`.
      for (final entry in PendingRefs.allNodeCreds(db).entries) {
        final nodeId = entry.key;
        final rawTarget = entry.value;
        final nodeExists = db.select(
          "SELECT 1 FROM node WHERE id = ? AND kind = 'proxy' AND held = 0;",
          [nodeId],
        ).isNotEmpty;
        if (!nodeExists) {
          PendingRefs.clearNodeCred(db, nodeId);
          continue;
        }
        final resolved = _resolveTargetId(
          db,
          'credential',
          rawTarget,
          extraCredAliases,
          extraWhere: " AND kind = 'proxy'",
        );
        if (resolved != null) {
          db.execute(
            "UPDATE node SET credential_id = ?, credential_kind = 'proxy' WHERE id = ?;",
            [resolved, nodeId],
          );
          PendingRefs.clearNodeCred(db, nodeId);
          touched.add(Stores.node.table);
          progress = true;
        }
      }
    }

    if (touched.contains(Stores.node.table)) Stores.node.dropCache();
    if (touched.contains(Stores.credential.table)) {
      Stores.credential.dropCache();
    }
    if (touched.contains(Stores.server.table)) Stores.server.dropCache();
    return touched;
  }

  static bool _viaChainReaches(
    Database db,
    String startNodeId,
    String targetNodeId,
  ) {
    final visited = <String>{};
    String? cur = startNodeId;
    while (cur != null && cur.isNotEmpty) {
      if (cur == targetNodeId) return true;
      if (!visited.add(cur)) return false;
      cur = db
          .select('SELECT via FROM node WHERE id = ? AND held = 0;', [cur])
          .firstOrNull?['via'] as String?;
    }
    return false;
  }

  static String? _resolveTargetId(
    Database db,
    String table,
    String rawId,
    Map<String, String> extraAliases, {
    String extraWhere = '',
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
        [candidate],
      ).isNotEmpty) {
        return candidate;
      }
    }
    return null;
  }

  /// Compatibility entry point kept for backup restore callers.
  ///
  /// TODO(#2107): remove in PR 7 once legacy backup callers are retired.
  static bool resolvePendingServerProxies({
    Map<String, String> extraAliases = const {},
    Set<String> deletedProxyIds = const {},
  }) => resolvePendingRefs(extraNodeAliases: extraAliases).isNotEmpty;

  /// Compatibility entry point kept for backup restore callers.
  ///
  /// TODO(#2107): remove in PR 7 once legacy backup callers are retired.
  static bool resolvePendingServerTailscales({
    Map<String, String> extraAliases = const {},
    Set<String> deletedAccountIds = const {},
  }) => resolvePendingRefs(extraTailscaleAliases: extraAliases).isNotEmpty;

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
        jsonEncode(store.toJson(incoming));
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
