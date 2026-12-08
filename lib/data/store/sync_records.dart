import 'dart:convert';

import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/store/benchmark.dart';
import 'package:server_box/data/store/entity_store.dart';
import 'package:server_box/data/store/picked_files.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/store_invalidation.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/data/store/sync_skills.dart';
import 'package:server_box/data/store/sync_themes.dart';
import 'package:server_box/data/store/tables.dart';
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
    // The preset may have come before or after its theme.
    if (won.any((op) => op.c == SyncThemes.c) || written.contains('kv:${Stores.setting.name}')) SyncThemes.reselect();
    final servers = written.contains(Stores.server.table);
    StoreInvalidation.after(
      servers: servers,
      keys: written.contains(Stores.key.table),
      proxies: written.contains(Stores.sshProxy.table),
      tailscale: written.contains(Stores.tailscaleAccount.table),
      creds: written.contains(Stores.bmcCredential.table),
      bmcTargets: written.contains(Stores.bmcTarget.table),
      snippets: written.contains(Stores.snippet.table),
      forwards: written.contains(Stores.portForward.table),
      remoteDesktops: written.contains(Stores.remoteDesktop.table),
      containers: servers,
      keysBefore: keysBefore,
      fromSync: true,
    );
  }
}

/// The entity tables as records: a sync root's table and the row's id. A
/// server carries its children that are not records of their own: its
/// container hosts and PVE settings.
final class EntityRecords implements SyncTableRecords {
  EntityRecords._();

  static final instance = EntityRecords._();

  /// The private keys before a write that touched them: whose passphrases go
  /// with them ([ServerSyncRecords._announce]).
  List<String>? _keysBefore;

  @override
  bool claims(String c) => Stores.syncedEntities.containsKey(c);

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

  /// Writes [ops] (each already decided to win) as other devices' changes,
  /// each record stamped with its op's [SyncOp.h], inside the stores'
  /// transaction. A record this device cannot take (a name another record
  /// here holds) is left as it is and logged.
  @override
  Set<String> write(List<SyncOp> ops) {
    final entities = Stores.syncedEntities;
    // This write's own: one that failed before left nothing for this one.
    _keysBefore = ops.any((op) => op.c == Stores.key.table) ? [for (final k in Stores.key.fetch()) k.key] : null;
    final touched = <EntityStore>{};
    final linked = <(EntityStore, Object, String)>[];
    var proxiesChanged = false;
    var tailscaleChanged = false;
    final deletedProxyIds = <String>{};
    final deletedTailscaleIds = <String>{};
    final retainedProxyLinks = <String, String>{};
    final retainedSshTailscaleLinks = <String, String>{};
    final retainedMonitorTailscaleLinks = <String, String>{};
    final serversTouchedInBatch = <String>{};
    for (final op in ops) {
      final store = entities[op.c];
      if (store == null) continue;
      touched.add(store);
      if (store == Stores.sshProxy) {
        if (op.d != null) {
          proxiesChanged = true;
        } else {
          final aliased = _aliasOf(op.c, op.id);
          final canonicalId = aliased ?? op.id;
          deletedProxyIds.add(op.id);
          if (aliased != null) deletedProxyIds.add(aliased);
          // Snapshot linked servers before DELETE triggers ON DELETE SET NULL,
          // so a surviving canonical proxy in the same batch can restore links
          // for servers whose routes were not changed by this batch.
          for (final row in Stores.server.db.select(
            'SELECT id FROM server WHERE ssh_proxy_id = ?;',
            [canonicalId],
          )) {
            retainedProxyLinks.putIfAbsent(
              row['id'] as String,
              () => canonicalId,
            );
          }
        }
      }
      if (store == Stores.tailscaleAccount) {
        if (op.d != null) {
          tailscaleChanged = true;
        } else {
          final aliased = _aliasOf(op.c, op.id);
          final canonicalId = aliased ?? op.id;
          deletedTailscaleIds.add(op.id);
          if (aliased != null) deletedTailscaleIds.add(aliased);
          // Snapshot linked servers before DELETE triggers ON DELETE SET NULL,
          // so a surviving canonical account in the same batch retains links
          // for servers whose routes were not changed by this batch.
          for (final row in Stores.server.db.select(
            'SELECT id FROM server WHERE ssh_tailscale_account_id = ?;',
            [canonicalId],
          )) {
            retainedSshTailscaleLinks.putIfAbsent(
              row['id'] as String,
              () => canonicalId,
            );
          }
          for (final row in Stores.server.db.select(
            'SELECT id FROM server WHERE monitor_tailscale_account_id = ?;',
            [canonicalId],
          )) {
            retainedMonitorTailscaleLinks.putIfAbsent(
              row['id'] as String,
              () => canonicalId,
            );
          }
        }
      }
      SyncRecorder.receiving(op.h, () {
        final item = _entity(store, op);
        if (store == Stores.server && (op.d == null || item != null)) {
          serversTouchedInBatch.add(_aliasOf(op.c, op.id) ?? op.id);
        }
        if (item != null) linked.add((store, item, op.h));
      });
    }
    // Once every row exists, so a reference to one written later in the same
    // ops still lands (a jump server, private key, or aliased SSH proxy).
    for (final (store, item, h) in linked) {
      final linkItem = store == Stores.server
          ? _resolveServerTailscaleLinks(
              _resolveServerProxyLink(item as Spi, h),
              h,
            )
          : item;
      SyncRecorder.receiving(h, () => store.writeLinks(linkItem));
      store.dropCache();
    }
    var serverLinksChanged = false;
    if (retainedProxyLinks.isNotEmpty) {
      // ON DELETE SET NULL already modified server rows; invalidate cache even
      // when deletion is final.
      serverLinksChanged = true;
      for (final MapEntry(key: serverId, value: proxyId)
          in retainedProxyLinks.entries) {
        if (serversTouchedInBatch.contains(serverId)) continue;
        final proxyExists = Stores.sshProxy.db.select(
          'SELECT 1 FROM ssh_proxy WHERE id = ?;',
          [proxyId],
        ).isNotEmpty;
        if (!proxyExists) continue;
        final serverRows = Stores.server.db.select(
          'SELECT ssh_proxy_id FROM server WHERE id = ?;',
          [serverId],
        );
        if (serverRows.isNotEmpty &&
            serverRows.single['ssh_proxy_id'] == null) {
          Stores.server.db.execute(
            'UPDATE server SET ssh_proxy_id = ? WHERE id = ?;',
            [proxyId, serverId],
          );
        }
      }
    }
    for (final (column, retained) in [
      ('ssh_tailscale_account_id', retainedSshTailscaleLinks),
      ('monitor_tailscale_account_id', retainedMonitorTailscaleLinks),
    ]) {
      if (retained.isEmpty) continue;
      serverLinksChanged = true;
      for (final MapEntry(key: serverId, value: accountId)
          in retained.entries) {
        if (serversTouchedInBatch.contains(serverId)) continue;
        final accountExists = Stores.tailscaleAccount.db.select(
          'SELECT 1 FROM tailscale_account WHERE id = ?;',
          [accountId],
        ).isNotEmpty;
        if (!accountExists) continue;
        final serverRows = Stores.server.db.select(
          'SELECT $column FROM server WHERE id = ?;',
          [serverId],
        );
        if (serverRows.isNotEmpty && serverRows.single[column] == null) {
          Stores.server.db.execute(
            'UPDATE server SET $column = ? WHERE id = ?;',
            [accountId, serverId],
          );
        }
      }
    }
    if (proxiesChanged && resolvePendingServerProxies()) {
      serverLinksChanged = true;
    }
    if (deletedProxyIds.isNotEmpty &&
        _clearPendingServersForDeletedProxies(deletedProxyIds)) {
      serverLinksChanged = true;
    }
    if ((tailscaleChanged || deletedTailscaleIds.isNotEmpty) &&
        resolvePendingServerTailscales(
          deletedAccountIds: deletedTailscaleIds,
        )) {
      serverLinksChanged = true;
    }
    if (serverLinksChanged) {
      Stores.server.dropCache();
      touched.add(Stores.server);
    }
    return {for (final store in touched) store.table};
  }

  /// Writes one entity op; the item to link once all are written, if any.
  static Object? _entity(EntityStore store, SyncOp op) {
    final isServer = store == Stores.server;
    final d = op.d;
    // The record this device holds the op's under ([_aliasOf]).
    final id = _aliasOf(op.c, op.id) ?? op.id;
    if (d == null) {
      store.db.execute('DELETE FROM ${store.table} WHERE ${store.idColumn} = ?;', [id]);
      if (isServer) {
        _clearPendingServerProxy(id);
        _clearPendingServerTailscale(id);
      }
      if (store == Stores.key) backfillServerPrimaryKeys(store.db);
      store.synced.tombstone(id);
      if (id != op.id) SyncRecorder.record(op.c, op.id);
      return null;
    }
    if (d is! Map) return null;
    final json = isServer ? d['spi'] : d;
    if (json is! Map) return null;
    final map = Map<String, dynamic>.from(SyncRecords.plain(json) as Map);
    map['id'] = id;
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
        if (isServer) {
          // The container store asks the server store, whose cache predates
          // this row.
          store.dropCache();
          Stores.container.restoreOne(id, d['container'] ?? const <String, Object?>{}, notify: false);
          Stores.pve.restoreOne(id, d['pve'], notify: false);
        }
      });
    } on SqliteException catch (e) {
      Loggers.app.warning('Sync skipped ${op.c}/${op.id}', e);
      return null;
    }
    return item;
  }

  /// The names a table holds once (per `scope` column, its JSON field).
  static const _uniqueNames = <String, ({String scope, String scopeJson})?>{
    'private_key': null,
    'ssh_proxy': null,
    'tailscale_account': null,
    'bmc_credential': null,
    'snippet': null,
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
  static void Function()? _yieldName(EntityStore store, String c, String id, String h, Map<String, dynamic> map) {
    void none() {}
    if (!_uniqueNames.containsKey(store.table)) return none;
    final name = map['name'];
    if (name is! String) return none;
    final scope = _uniqueNames[store.table];
    final rows = store.db.select(
      'SELECT id FROM ${store.table} WHERE name = ? AND id != ?${scope == null ? '' : ' AND ${scope.scope} IS ?'};',
      [name, id, if (scope != null) map[scope.scopeJson]],
    );
    if (rows.isEmpty) return none;
    final holder = rows.first['id'] as String;
    if (store.db.select('SELECT 1 FROM ${store.table} WHERE id = ?;', [id]).isEmpty && _sameBut(store, holder, map)) {
      _alias(c, id, holder);
      return null;
    }
    final held = SyncRecorder.stampsOf([(c, holder)])[(c, holder)] ?? '';
    if (h.compareTo(held) > 0) {
      final renamed = _suffixed(store, name, holder, scope, map);
      return () => store.db.execute('UPDATE ${store.table} SET name = ? WHERE id = ?;', [renamed, holder]);
    }
    map['name'] = _suffixed(store, name, id, scope, map);
    return none;
  }

  /// Whether [holder] is [map] in every field but the id.
  static bool _sameBut(EntityStore store, String holder, Map<String, dynamic> map) {
    final item = store.fetchOneRaw(holder);
    final incoming = store.fromJson({...map, 'id': holder});
    if (item == null || incoming == null) return false;
    return jsonEncode(store.toJson(item)) == jsonEncode(store.toJson(incoming));
  }

  /// The id this device holds another device's record [id] under, the same
  /// record made under two ids ([_yieldName]).
  static String? _aliasOf(String c, String id) =>
      SqliteDb.instance.select('SELECT v FROM sync_state WHERE k = ?;', ['alias:$c:$id']).firstOrNull?['v'] as String?;

  static void _alias(String c, String id, String local) => SqliteDb.instance.execute(
    'INSERT INTO sync_state (k, v) VALUES (?, ?) ON CONFLICT (k) DO UPDATE SET v = excluded.v;',
    ['alias:$c:$id', local],
  );

  static const _pendingServerProxyPrefix = ServerStore.pendingProxySyncPrefix;

  /// Resolves a synced server's `ssh.proxyId` through any recorded `ssh_proxy`
  /// alias before [ServerStore.writeLinks] runs. If the proxy has not arrived
  /// yet, records the unresolved link in `sync_state` so a later proxy op can
  /// relink the server once the proxy (or its alias) becomes available.
  static Spi _resolveServerProxyLink(Spi spi, String serverStamp) {
    final rawProxyId = spi.ssh?.proxyId?.trim();
    if (rawProxyId == null || rawProxyId.isEmpty) {
      _clearPendingServerProxy(spi.id);
      return spi;
    }
    final mappedId = _aliasOf(Stores.sshProxy.table, rawProxyId) ?? rawProxyId;
    final exists = Stores.sshProxy.db.select(
      'SELECT 1 FROM ssh_proxy WHERE id = ?;',
      [mappedId],
    ).isNotEmpty;
    if (exists) {
      _clearPendingServerProxy(spi.id);
      if (mappedId == rawProxyId) return spi;
      return spi.copyWith(ssh: spi.ssh!.copyWith(proxyId: () => mappedId));
    }
    final tombstoned = Stores.sshProxy.db.select(
      'SELECT 1 FROM tombstone WHERE tbl = ? AND row_id IN (?, ?);',
      [Stores.sshProxy.table, rawProxyId, mappedId],
    ).isNotEmpty;
    if (tombstoned) {
      _clearPendingServerProxy(spi.id);
      return spi.copyWith(ssh: spi.ssh!.copyWith(proxyId: () => null));
    }
    SqliteDb.instance.execute(
      'INSERT INTO sync_state (k, v) VALUES (?, ?) ON CONFLICT (k) DO UPDATE SET v = excluded.v;',
      [
        '$_pendingServerProxyPrefix${spi.id}',
        jsonEncode({'proxyId': rawProxyId}),
      ],
    );
    return spi;
  }

  static void _clearPendingServerProxy(String serverId) {
    SqliteDb.instance.execute(
      'DELETE FROM sync_state WHERE k = ?;',
      ['$_pendingServerProxyPrefix$serverId'],
    );
  }

  /// Clears pending server proxy links targeting any proxy in [deletedIds]
  /// (directly or via recorded alias) when a winning proxy tombstone arrives,
  /// even if no local `ssh_proxy` row existed.
  static bool _clearPendingServersForDeletedProxies(Set<String> deletedIds) {
    final pending = SqliteDb.instance.select(
      'SELECT k, v FROM sync_state WHERE substr(k, 1, ?) = ?;',
      [_pendingServerProxyPrefix.length, _pendingServerProxyPrefix],
    );
    if (pending.isEmpty) return false;
    var cleared = false;
    for (final row in pending) {
      final key = row['k'] as String;
      final serverId = key.substring(_pendingServerProxyPrefix.length);
      final String? pendingProxyId;
      try {
        final decoded = jsonDecode(row['v'] as String);
        pendingProxyId = decoded is Map ? decoded['proxyId'] as String? : null;
      } catch (_) {
        continue;
      }
      if (pendingProxyId == null || pendingProxyId.isEmpty) continue;
      final aliased = _aliasOf(Stores.sshProxy.table, pendingProxyId);
      if (deletedIds.contains(pendingProxyId) ||
          (aliased != null && deletedIds.contains(aliased))) {
        final targetId = aliased ?? pendingProxyId;
        final stillAlive = Stores.sshProxy.db.select(
          'SELECT 1 FROM ssh_proxy WHERE id = ?;',
          [targetId],
        ).isNotEmpty;
        if (stillAlive) continue;
        _clearPendingServerProxy(serverId);
        cleared = true;
      }
    }
    return cleared;
  }

  /// Relinks servers whose synced or restored `ssh.proxyId` arrived before
  /// its proxy row or alias existed, and clears pending links whose proxy has
  /// a winning deletion stamp in [deletedProxyIds]. [extraAliases] supplies
  /// restore-time proxy ID mappings alongside persisted log-sync aliases.
  /// Returns whether any server route or pending link changed.
  static bool resolvePendingServerProxies({
    Map<String, String> extraAliases = const {},
    Set<String> deletedProxyIds = const {},
  }) {
    final pending = SqliteDb.instance.select(
      'SELECT k, v FROM sync_state WHERE substr(k, 1, ?) = ?;',
      [_pendingServerProxyPrefix.length, _pendingServerProxyPrefix],
    );
    if (pending.isEmpty) return false;
    var changed = false;
    for (final row in pending) {
      final key = row['k'] as String;
      final serverId = key.substring(_pendingServerProxyPrefix.length);
      final String? pendingProxyId;
      try {
        final decoded = jsonDecode(row['v'] as String);
        if (decoded is! Map) {
          _clearPendingServerProxy(serverId);
          continue;
        }
        pendingProxyId = decoded['proxyId'] as String?;
      } catch (_) {
        _clearPendingServerProxy(serverId);
        continue;
      }
      if (pendingProxyId == null || pendingProxyId.isEmpty) {
        _clearPendingServerProxy(serverId);
        continue;
      }

      final serverRows = Stores.server.db.select(
        'SELECT ssh_proxy_id FROM server WHERE id = ?;',
        [serverId],
      );
      if (serverRows.isEmpty) {
        _clearPendingServerProxy(serverId);
        continue;
      }
      if (serverRows.single['ssh_proxy_id'] != null) {
        _clearPendingServerProxy(serverId);
        continue;
      }

      final extraAlias = extraAliases[pendingProxyId];
      final syncAlias = _aliasOf(Stores.sshProxy.table, pendingProxyId);
      String? resolvedId;
      for (final candidate in <String?>[extraAlias, syncAlias, pendingProxyId]) {
        if (candidate == null || candidate.isEmpty) continue;
        final proxyExists = Stores.sshProxy.db.select(
          'SELECT 1 FROM ssh_proxy WHERE id = ?;',
          [candidate],
        ).isNotEmpty;
        if (proxyExists) {
          resolvedId = candidate;
          break;
        }
      }

      if (resolvedId != null) {
        Stores.server.db.execute(
          'UPDATE server SET ssh_proxy_id = ? WHERE id = ?;',
          [resolvedId, serverId],
        );
        _clearPendingServerProxy(serverId);
        changed = true;
        continue;
      }

      if (deletedProxyIds.isNotEmpty &&
          (deletedProxyIds.contains(pendingProxyId) ||
              (extraAlias != null && deletedProxyIds.contains(extraAlias)) ||
              (syncAlias != null && deletedProxyIds.contains(syncAlias)))) {
        _clearPendingServerProxy(serverId);
        changed = true;
      }
    }
    return changed;
  }

  static Spi _resolveServerTailscaleLinks(Spi spi, String serverStamp) {
    var next = spi;

    String? resolveOne(String? rawId, String prefix) {
      final trimmed = rawId?.trim();
      if (trimmed == null || trimmed.isEmpty) {
        SqliteDb.instance.execute(
          'DELETE FROM sync_state WHERE k = ?;',
          ['$prefix${spi.id}'],
        );
        return rawId;
      }
      final mappedId =
          _aliasOf(Stores.tailscaleAccount.table, trimmed) ?? trimmed;
      final exists = Stores.tailscaleAccount.db.select(
        'SELECT 1 FROM tailscale_account WHERE id = ?;',
        [mappedId],
      ).isNotEmpty;
      if (exists) {
        SqliteDb.instance.execute(
          'DELETE FROM sync_state WHERE k = ?;',
          ['$prefix${spi.id}'],
        );
        return mappedId;
      }
      final tombstoned = Stores.tailscaleAccount.db.select(
        'SELECT 1 FROM tombstone WHERE tbl = ? AND row_id IN (?, ?);',
        [Stores.tailscaleAccount.table, trimmed, mappedId],
      ).isNotEmpty;
      if (tombstoned) {
        SqliteDb.instance.execute(
          'DELETE FROM sync_state WHERE k = ?;',
          ['$prefix${spi.id}'],
        );
        return null;
      }
      SqliteDb.instance.execute(
        'INSERT INTO sync_state (k, v) VALUES (?, ?) '
        'ON CONFLICT (k) DO UPDATE SET v = excluded.v;',
        ['$prefix${spi.id}', jsonEncode({'accountId': trimmed})],
      );
      return trimmed;
    }

    final ssh = next.ssh;
    if (ssh != null) {
      final resolved = resolveOne(
        ssh.tailscaleAccountId,
        ServerStore.pendingSshTailscaleSyncPrefix,
      );
      if (resolved != ssh.tailscaleAccountId) {
        next = next.copyWith(
          ssh: ssh.copyWith(tailscaleAccountId: () => resolved),
        );
      }
    } else {
      SqliteDb.instance.execute(
        'DELETE FROM sync_state WHERE k = ?;',
        ['${ServerStore.pendingSshTailscaleSyncPrefix}${spi.id}'],
      );
    }

    final monitorHttp = next.monitorHttp;
    if (monitorHttp != null) {
      final resolved = resolveOne(
        monitorHttp.tailscaleAccountId,
        ServerStore.pendingMonitorTailscaleSyncPrefix,
      );
      if (resolved != monitorHttp.tailscaleAccountId) {
        next = next.copyWith(
          monitorHttp: monitorHttp.withTailscaleAccountId(resolved),
        );
      }
    } else {
      SqliteDb.instance.execute(
        'DELETE FROM sync_state WHERE k = ?;',
        ['${ServerStore.pendingMonitorTailscaleSyncPrefix}${spi.id}'],
      );
    }

    return next;
  }

  static void _clearPendingServerTailscale(String serverId) {
    for (final prefix in const [
      ServerStore.pendingSshTailscaleSyncPrefix,
      ServerStore.pendingMonitorTailscaleSyncPrefix,
    ]) {
      try {
        Stores.server.db.execute('DELETE FROM sync_state WHERE k = ?;', [
          '$prefix$serverId',
        ]);
      } on SqliteException {
        // Ignore on older migration fixtures without `sync_state`.
      }
    }
  }

  /// Resolves pending synced/restored `ssh.tailscaleAccountId` and
  /// `monitorHttp.tailscaleAccountId` links once matching `tailscale_account`
  /// rows arrive or are deleted.
  static bool resolvePendingServerTailscales({
    Map<String, String> extraAliases = const {},
    Set<String> deletedAccountIds = const {},
  }) {
    var changed = false;
    for (final (prefix, column) in const [
      (ServerStore.pendingSshTailscaleSyncPrefix, 'ssh_tailscale_account_id'),
      (
        ServerStore.pendingMonitorTailscaleSyncPrefix,
        'monitor_tailscale_account_id',
      ),
    ]) {
      final ResultSet rows;
      try {
        rows = Stores.server.db.select(
          'SELECT k, v FROM sync_state WHERE substr(k, 1, ?) = ?;',
          [prefix.length, prefix],
        );
      } on SqliteException {
        continue;
      }
      for (final row in rows) {
        final key = row['k'] as String;
        final serverId = key.substring(prefix.length);
        void clearKey() {
          Stores.server.db.execute('DELETE FROM sync_state WHERE k = ?;', [key]);
        }

        String? pendingId;
        try {
          final decoded = jsonDecode(row['v'] as String);
          if (decoded is Map) {
            pendingId = decoded['accountId'] as String?;
          }
        } catch (_) {}
        if (pendingId == null || pendingId.isEmpty) {
          clearKey();
          continue;
        }
        final serverRows = Stores.server.db.select(
          'SELECT $column FROM server WHERE id = ?;',
          [serverId],
        );
        if (serverRows.isEmpty || serverRows.single[column] != null) {
          clearKey();
          continue;
        }
        final extraAlias = extraAliases[pendingId];
        final syncAlias = _aliasOf(Stores.tailscaleAccount.table, pendingId);
        String? resolvedId;
        for (final candidate in <String?>[extraAlias, syncAlias, pendingId]) {
          if (candidate == null || candidate.isEmpty) continue;
          final exists = Stores.tailscaleAccount.db.select(
            'SELECT 1 FROM tailscale_account WHERE id = ?;',
            [candidate],
          ).isNotEmpty;
          if (exists) {
            resolvedId = candidate;
            break;
          }
        }
        if (resolvedId != null) {
          Stores.server.db.execute(
            'UPDATE server SET $column = ? WHERE id = ?;',
            [resolvedId, serverId],
          );
          clearKey();
          changed = true;
          continue;
        }
        if (deletedAccountIds.isNotEmpty &&
            (deletedAccountIds.contains(pendingId) ||
                (extraAlias != null &&
                    deletedAccountIds.contains(extraAlias)) ||
                (syncAlias != null && deletedAccountIds.contains(syncAlias)))) {
          clearKey();
          changed = true;
        }
      }
    }
    return changed;
  }

  static String _suffixed(EntityStore store, String name, String id, ({String scope, String scopeJson})? scope, Map<String, dynamic> map) {
    bool isFree(String candidate) => store.db.select(
      'SELECT 1 FROM ${store.table} WHERE name = ? AND id != ?${scope == null ? '' : ' AND ${scope.scope} IS ?'};',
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
