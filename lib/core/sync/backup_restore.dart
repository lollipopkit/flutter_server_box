import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:collection/collection.dart' show DeepCollectionEquality;
import 'package:fl_lib/fl_lib.dart';
import 'package:fl_lib/theme.dart'
    show ThemeBackup, ThemeBlobStore, ThemeRestoreReport;
import 'package:flutter/foundation.dart' show compute;
import 'package:logging/logging.dart';
import 'package:server_box/core/plugin/plugin_backup.dart';
import 'package:server_box/core/ssh/host_keys.dart';
import 'package:server_box/core/sync/category.dart';
import 'package:server_box/core/sync/lkc.dart';
import 'package:server_box/data/file/backend/local.dart';
import 'package:server_box/data/model/app/bak/backup.dart';
import 'package:server_box/data/model/app/bak/backup2.dart';
import 'package:server_box/data/model/bmc/bmc_credential.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/legacy_spi.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/route_ids.dart';
import 'package:server_box/data/model/server/private_key_info.dart';
import 'package:server_box/data/model/server/ssh_proxy.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/res/misc.dart';
import 'package:server_box/data/store/entity_store.dart';
import 'package:server_box/data/store/migrations/all.dart';
import 'package:server_box/data/store/migrations/m030_pve_virt.dart';
import 'package:server_box/data/store/migrations/m043_bmc_target.dart';
import 'package:server_box/data/store/migrations/m052_server_routes.dart';
import 'package:server_box/data/store/pending_ref.dart';
import 'package:server_box/data/store/store_invalidation.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/data/store/sync_recorder.dart';
import 'package:server_box/data/store/sync_records.dart';

final _loggerV1 = Logger('Backup');
final _loggerV2 = Logger('BackupV2');

/// Adapts a decoded [BackupV2] or [BackupV1] DTO to fl_lib's [Mergeable].
final class MergeableBackup implements Mergeable {
  const MergeableBackup(this.payload);

  final Object payload;

  @override
  Future<void> merge({bool force = false}) => switch (payload) {
    final BackupV2 v2 => v2.merge(force: force),
    final BackupV1 v1 => v1.merge(force: force),
    _ => throw UnsupportedError('Unsupported backup payload: ${payload.runtimeType}'),
  };
}

/// Snapshot export and store-loading orchestration for [BackupV2].
abstract final class BackupArchive {
  /// [only]: the categories carried beside the records every backup holds;
  /// all when null. [blobs]: where theme packages are kept apart, when the
  /// backup goes where they can be (LK Cloud).
  static Future<BackupV2> loadFromStore({
    Set<SyncCategory>? only,
    ThemeBlobStore? blobs,
  }) async {
    final categories = only ?? SyncCategory.values.toSet();
    final includeSettings = categories.contains(SyncCategory.settings);
    final includePlugins = categories.contains(SyncCategory.plugins);
    return BackupV2(
      version: BackupV2.formatVer,
      date: DateTimeX.timestamp,
      spis: Stores.server.getAllMap(),
      snippets: Stores.snippet.getAllMap(),
      keys: Stores.key.getAllMap(),
      credentials: Stores.credential.getAllMap(),
      nodes: Stores.node.getAllMap(),
      tailscaleAccounts: Stores.tailscaleAccount.getAllMap(),
      bmcCredentials: Stores.bmcCredential.getAllMap(),
      bmcTargets: Stores.bmcTarget.getAllMap(),
      portForwards: Stores.portForward.getAllMap(),
      remoteDesktopProfiles: Stores.remoteDesktop.getAllMap(),
      container: Stores.container.getAllMap(),
      pve: Stores.pve.getAllMap(),
      history: _backupStore(Stores.history),
      settings: includeSettings ? _backupStore(Stores.setting) : const {},
      themes: includeSettings ? await _themes(blobs) : const {},
      stores: {
        for (final MapEntry(key: name, value: store) in _syncedStores.entries)
          if (_covers(categories, name)) name: _backupStore(store),
      },
      plugins: includePlugins ? await PluginBackup.exportSnapshot() : const {},
    );
  }

  /// [only] and [blobs] as [loadFromStore]; what [only] leaves out is
  /// taken from [carry] when given ([BackupV2Restore.carrying]). Never
  /// written unsealed: it holds private keys and credentials.
  static Future<String> backup(
    String? name,
    BackupSeal seal, {
    Set<SyncCategory>? only,
    ThemeBlobStore? blobs,
    BackupV2? carry,
  }) async {
    var bak = await loadFromStore(only: only, blobs: blobs);
    if (carry != null && only != null) bak = bak.carrying(carry, only);
    final plain = await compute(
      _encodeBackupArchive,
      (
        jsonTree: BackupV2.toJsonValue(bak.toJson()),
        compress: BackupV2.compressBackups,
      ),
    );
    final Uint8List bytes = switch (seal) {
      SealToKey(:final key) => await key.seal(plain: plain),
      SealWithPassword(:final password) =>
        utf8.encode(await AgeCryptor.encrypt(plain, password)),
    };

    final path = Paths.doc.joinPath(
      name ??
          switch (seal) {
            SealToKey() => Miscs.bakFileName,
            SealWithPassword() => Miscs.exportBakFileName,
          },
    );
    await const LocalFileBackend().write(
      path,
      () => Stream.value(bytes),
      size: bytes.length,
    );
    return path;
  }
}

/// What [BackupArchive.backup] seals a file with.
sealed class BackupSeal {
  const BackupSeal();
}

/// The synced backup (`Miscs.bakFileName`): sealed to the remote's sync key.
final class SealToKey extends BackupSeal {
  const SealToKey(this.key);

  final SyncKeyHandle key;
}

/// An export (`Miscs.exportBakFileName`): age with the backup password,
/// which `age -d` opens.
final class SealWithPassword extends BackupSeal {
  SealWithPassword(this.password) {
    if (password.isEmpty) throw ArgumentError.value(password, 'password', 'empty');
  }

  final String password;
}

/// Restoring a legacy [BackupV1] into this device's stores.
///
/// TODO: remove with [BackupV1] once no supported install can still hold a v1
/// backup.
extension BackupV1Restore on BackupV1 {
  Future<void> merge({bool force = false}) async {
    final curTime = Stores.lastModTime;
    final bakTime = lastModTime ?? 0;
    final shouldRestore = force || curTime < bakTime;
    if (!shouldRestore) {
      _loggerV1.info('No need to restore, local is newer');
      return;
    }
    final keysBefore = [for (final k in Stores.key.fetch()) k.key];

    final settings_ = settings;
    final restoredSpis = _withRestoredKeyIds(spis);

    SqliteStore.transact(() {
      Stores.key.replaceAll(keys, notify: false);
      final serverIdMap = <String, String>{};
      final finalServerIds = <String>[];
      Stores.server.replaceAllLegacy(
        restoredSpis,
        notify: false,
        outIdMap: serverIdMap,
        outFinalIds: finalServerIds,
      );
      Stores.snippet.replaceAll(snippets, notify: false);
      Stores.container.restoreLegacyMap(
        container,
        notify: false,
        serverIdMap: serverIdMap,
      );
      for (final finalId in finalServerIds) {
        Stores.pve.restoreOne(finalId, null, notify: false);
      }
      _restoreInto(Stores.history, history);

      if (settings_ != null) {
        _restoreInto(Stores.setting, settings_);
        if (settings_.isNotEmpty) {
          for (final step in kRestoreSettingsMigrations) {
            step.applySync();
          }
          Stores.setting.migrateLegacyServerSort();
        }
      }
    });

    StoreInvalidation.after(
      servers: true,
      keys: true,
      snippets: true,
      containers: true,
      keysBefore: keysBefore,
      fromSync: !force,
    );
    await Provider.reload();
    await RNodes.app.notify();

    _loggerV1.info('Restore success');
  }

  List<LegacySpiData> _withRestoredKeyIds(List<LegacySpiData> spis) {
    final restored = <String, String>{};
    for (final key in keys) {
      if (Stores.key.fetchOneRaw(key.id) != null) continue;
      final local = Stores.key.fetchByName(key.name)?.id;
      if (local != null && local != key.id) restored[key.id] = local;
    }
    if (restored.isEmpty) return spis;

    return [
      for (final data in spis)
        if (data.ssh case final ssh?
            when ssh.resolvedKeyIds.any(restored.containsKey))
          data.copyWith(
            ssh: () => ssh.copyWith(
              keyIds: () => [
                for (final id in ssh.resolvedKeyIds) restored[id] ?? id,
              ],
            ),
          )
        else
          data,
    ];
  }
}

/// Restoring a [BackupV2] into this device's stores: one transaction for every
/// store, then the migrations the file predates, then the providers told.
extension BackupV2Restore on BackupV2 {
  Future<void> merge({bool force = false}) async {
    await restoreStores(force: force);
  }

  /// Whether this file was written by a build with `server_pve`, and so has
  /// a [pve] section that is the complete state.
  bool get carriesPveSection => version > PveVirtMigration.appliedAt;

  /// Whether this file was written by a build with standalone `bmc_target`.
  bool get carriesBmcTargetsSection => version > BmcTargetMigration.appliedAt;

  /// Whether this file was written by a build with route-based `credential`
  /// and `node` sections (schema v53+).
  ///
  /// Backups carrying legacy `sshProxies` without `nodes`/`credentials` are
  /// always lifted through the pre-v53 path even if their version header is
  /// `formatVer`.
  bool get carriesRoutesSection =>
      credentials.isNotEmpty ||
      nodes.isNotEmpty ||
      (version > ServerRoutesMigration.appliedAt && sshProxies.isEmpty);

  /// This backup holding only what [categories] cover beside the records
  /// every backup holds: what a device that leaves the rest out takes.
  BackupV2 only(Set<SyncCategory> categories) => _mix(categories, null);

  /// This backup with what [categories] leave out taken from [from] as it
  /// is: a device that leaves something out carries the others' on.
  BackupV2 carrying(BackupV2 from, Set<SyncCategory> categories) =>
      _mix(categories, from);

  BackupV2 _mix(Set<SyncCategory> categories, BackupV2? from) {
    final withSettings = categories.contains(SyncCategory.settings);
    final withPlugins = categories.contains(SyncCategory.plugins);
    return copyWith(
      settings: withSettings ? settings : from?.settings ?? const {},
      themes: withSettings ? themes : from?.themes ?? const {},
      plugins: withPlugins ? plugins : from?.plugins ?? const {},
      stores: {
        for (final e in stores.entries)
          if (_covers(categories, e.key)) e.key: e.value,
        if (from != null)
          for (final e in from.stores.entries)
            if (!_covers(categories, e.key)) e.key: e.value,
      },
    );
  }

  /// Whether this file lacks a record this device holds, or holds one older
  /// than this device's, a delete included — see `SyncIface.lacks`.
  bool lacksLocal({required Set<SyncCategory> categories}) {
    if (categories.contains(SyncCategory.plugins) &&
        PluginBackup.lacksLocal(plugins)) {
      return true;
    }
    return [
      // Each read only when the ones before found nothing, and the entity
      // stores without their records: the comparison reads ids and stamps.
      () => (Stores.server.stampsOnly, spis),
      () => (Stores.credential.stampsOnly, credentials),
      () => (Stores.node.stampsOnly, nodes),
      () => (Stores.snippet.stampsOnly, snippets),
      () => (Stores.key.stampsOnly, keys),
      () => (Stores.tailscaleAccount.stampsOnly, tailscaleAccounts),
      () => (Stores.bmcCredential.stampsOnly, bmcCredentials),
      () => (Stores.bmcTarget.stampsOnly, bmcTargets),
      () => (Stores.portForward.stampsOnly, portForwards),
      () => (Stores.remoteDesktop.stampsOnly, remoteDesktopProfiles),
      () => (_backupStore(Stores.history), history),
      if (categories.contains(SyncCategory.settings))
        () => (_backupStore(Stores.setting), settings),
      for (final MapEntry(key: name, value: store) in _syncedStores.entries)
        if (_covers(categories, name)) () => (_backupStore(store), _storeRows(name)),
    ].any((pair) {
      final (local, remote) = pair();
      return _lacks(local, remote);
    });
  }

  Map<String, Object?> _storeRows(String name) => switch (stores[name]) {
    final Map<String, Object?> rows => rows,
    final Map<Object?, Object?> rows => rows.cast<String, Object?>(),
    _ => const {},
  };

  /// [merge], answering what became of [themes]: which came back,
  /// and which could not — for a restore the user started to say so.
  Future<ThemeRestoreReport?> restoreStores({bool force = false}) async {
    validateRestorableTypedStores();
    _loggerV2.info('Merging...');

    // Before the settings that select one: the network is not something to
    // hold the transaction open for, and a selection is only restored onto a
    // theme that is there.
    final themeReport = themes.isEmpty
        ? null
        : await ThemeBackup.restore(themes, blobs: LkcThemeBlobs.available);
    if (themeReport != null && themeReport.failed.isNotEmpty) {
      _loggerV2.warning('Themes not restored: ${themeReport.failed}');
    }

    // Every store shares this SQLite connection. Keep the reference order, but
    // commit the whole restore as one unit so a later failure cannot leave the
    // earlier stores visible without it.
    final restored = _restoredServerGraph(force: force);
    final keysBefore = [for (final k in Stores.key.fetch()) k.key];
    final tailscaleAccountsBefore = Stores.tailscaleAccount.fetch();
    final credentialsBefore = Stores.credential.fetch();
    final nodesBefore = Stores.node.fetch();
    final pendingNodeViasBefore = PendingRefs.allNodeVias(Stores.node.db);
    final pendingNodeCredsBefore = PendingRefs.allNodeCreds(Stores.node.db);
    // A restore the user started ([force]) is their change, and syncs out; a
    // sync's merge is another device's, stamped as no device's
    // (`SyncRecorder.applying`).
    T asChanged<T>(T Function() write) =>
        force ? write() : SyncRecorder.applying(write);
    final changed = asChanged(() => runStoreTransaction(() {
      final keysChanged = Stores.key.merge(keys, force: force, notify: false);
      final credsChanged = Stores.bmcCredential.merge(
        bmcCredentials,
        force: force,
        notify: false,
      );
      final tailscaleTsBefore = Stores.tailscaleAccount.timestamps;
      final parkedTailscales = _releaseRenamedUniqueNames<TailscaleAccount>(
        restored.tailscaleAccounts,
        store: Stores.tailscaleAccount,
        idOf: (a) => a.id,
        nameOf: (a) => a.name,
        tmpPrefix: '__sb_ts_restore_tmp_',
        force: force,
      );
      final tailscaleChanged = Stores.tailscaleAccount.merge(
        restored.tailscaleAccounts,
        force: force,
        notify: false,
        // [_restoredServerGraph] matched them, and every server reference with them.
        byName: false,
      );
      for (final MapEntry(key: id, value: tmpName)
          in parkedTailscales.entries) {
        final stuck = Stores.tailscaleAccount.db.select(
          'SELECT 1 FROM tailscale_account WHERE id = ? AND name = ?;',
          [id, tmpName],
        ).isNotEmpty;
        if (stuck) {
          throw StateError(
            'Tailscale restore aborted: parked account $id was not finalized',
          );
        }
      }
      final deletedTailscaleIds = _winningDeletedIds(
        rawRecordsMap: tailscaleAccounts,
        restoredRecordsMap: restored.tailscaleAccounts,
        idRemap: restored.tailscaleIds,
        tsBefore: tailscaleTsBefore,
        tombstonedIds: Stores.tailscaleAccount.tombstonedIds,
        force: force,
      );

      var routeCredsChanged = false;
      var nodesChanged = false;
      final appliedServerIds = <String>{};
      var serversChanged = false;

      if (carriesRoutesSection) {
        final promotedRouteNodeIds = {
          for (final entry in restored.routeNodes.entries)
            if (!entry.key.startsWith(StoreDefaults.prefixKey) &&
                entry.value is Map &&
                (entry.value as Map)['ownerServerId'] == null)
              entry.key,
        };
        final promotedRouteCredentialIds = {
          for (final entry in restored.routeCredentials.entries)
            if (!entry.key.startsWith(StoreDefaults.prefixKey) &&
                entry.value is Map &&
                (entry.value as Map)['ownerServerId'] == null)
              entry.key,
        };
        serversChanged = Stores.server.mergeLegacy(
          restored.servers,
          force: force,
          notify: false,
          appliedIds: appliedServerIds,
          byName: false,
          promotedNodeIds: promotedRouteNodeIds,
          promotedCredentialIds: promotedRouteCredentialIds,
        );
        final parkedCreds = _parkSharedRouteNames(
          restored.routeCredentials,
          table: 'credential',
          tmpPrefix: '__sb_cred_restore_tmp_',
          scopedByKind: true,
          force: force,
        );
        routeCredsChanged = Stores.credential.merge(
          restored.routeCredentials,
          force: force,
          notify: false,
          byName: false,
        );
        _assertNoParkedNamesLeft('credential', parkedCreds);

        final parkedNodes = _parkSharedRouteNames(
          restored.routeNodes,
          table: 'node',
          tmpPrefix: '__sb_node_restore_tmp_',
          scopedByKind: false,
          force: force,
        );
        nodesChanged = Stores.node.merge(
          restored.routeNodes,
          force: force,
          notify: false,
          byName: false,
        );
        _assertNoParkedNamesLeft('node', parkedNodes);
      } else {
        final proxyTsBefore = Stores.node.timestamps;
        if (restored.liftedProxyCreds.isNotEmpty) {
          routeCredsChanged = Stores.credential.merge(
            restored.liftedProxyCreds,
            force: force,
            notify: false,
            byName: false,
          );
        }
        if (restored.liftedProxyNodes.isNotEmpty) {
          final parkedProxies = _releaseRenamedUniqueNames<Node>(
            restored.liftedProxyNodes,
            store: Stores.node,
            idOf: (n) => n.id,
            nameOf: (n) => n.name ?? '',
            isValid: (n) => n is ProxyNode && n.port >= 1 && n.port <= 65535,
            tmpPrefix: '__sb_proxy_restore_tmp_',
            force: force,
          );
          nodesChanged = Stores.node.merge(
            restored.liftedProxyNodes,
            force: force,
            notify: false,
            byName: false,
          );
          for (final MapEntry(key: id, value: tmpName)
              in parkedProxies.entries) {
            final stuck = Stores.node.db.select(
              'SELECT 1 FROM node WHERE id = ? AND name = ?;',
              [id, tmpName],
            ).isNotEmpty;
            if (stuck) {
              throw StateError(
                'SSH proxy restore aborted: parked node $id was not finalized',
              );
            }
          }
        }
        final deletedProxyIds = _winningDeletedIds(
          rawRecordsMap: sshProxies,
          restoredRecordsMap: restored.liftedProxyNodes,
          idRemap: restored.proxyIds,
          tsBefore: proxyTsBefore,
          tombstonedIds: Stores.node.tombstonedIds,
          force: force,
        );
        serversChanged = Stores.server.mergeLegacy(
          restored.servers,
          force: force,
          notify: false,
          appliedIds: appliedServerIds,
          byName: false,
        );
        if (deletedProxyIds.isNotEmpty) {
          final db = SqliteDb.instance;
          for (final entry in PendingRefs.allNodeVias(db).entries) {
            if (deletedProxyIds.contains(entry.value)) {
              PendingRefs.clearNodeVia(db, entry.key);
              serversChanged = true;
            }
          }
        }
      }

      final resolvedTables = EntityRecords.resolvePendingRefs(
        extraNodeAliases: restored.proxyIds,
        extraTailscaleAliases: restored.tailscaleIds,
      );
      if (resolvedTables.contains(Stores.server.table)) {
        Stores.server.dropCache();
        serversChanged = true;
      }
      if (resolvedTables.contains(Stores.node.table)) {
        Stores.node.dropCache();
        nodesChanged = true;
      }
      if (resolvedTables.contains(Stores.credential.table)) {
        Stores.credential.dropCache();
        routeCredsChanged = true;
      }
      if (carriesRoutesSection && force && appliedServerIds.isNotEmpty) {
        final at = SyncClock.now();
        var cleanedNodes = false;
        var cleanedCreds = false;
        for (final sid in appliedServerIds) {
          final cleaned = Stores.server.cleanupOrphanedOwned(sid, at: at);
          if (cleaned.nodesChanged) cleanedNodes = true;
          if (cleaned.credentialsChanged) cleanedCreds = true;
        }
        if (cleanedNodes) {
          Stores.node.dropCache();
          Stores.server.dropCache();
          nodesChanged = true;
        }
        if (cleanedCreds) {
          Stores.credential.dropCache();
          Stores.server.dropCache();
          routeCredsChanged = true;
        }
      }
      final purgedTables = HeldRows.purgeUnreferenced(SqliteDb.instance);
      if (purgedTables.contains(Stores.server.table)) {
        Stores.server.dropCache();
        serversChanged = true;
      }
      if (purgedTables.contains(Stores.node.table)) {
        Stores.node.dropCache();
        nodesChanged = true;
      }
      if (purgedTables.contains(Stores.credential.table)) {
        Stores.credential.dropCache();
        routeCredsChanged = true;
      }
      if (deletedTailscaleIds.isNotEmpty) {
        Stores.server.dropCache();
      }
      final snippetsChanged = Stores.snippet.merge(
        _snippetsWithRestoredServerIds(restored.serverIds),
        force: force,
        notify: false,
      );
      final forwardsChanged = Stores.portForward.merge(
        _portForwardsWithRestoredServerIds(restored.serverIds),
        force: force,
        notify: false,
      );
      final remoteDesktopsChanged = Stores.remoteDesktop.merge(
        _remoteDesktopsWithRestoredServerIds(restored.serverIds),
        force: force,
        notify: false,
      );
      final (:data, :liftedServerIds) = _bmcTargetsToRestore(
        restored.servers,
        appliedServerIds,
        restored.serverIds,
        restored.credIds,
      );
      var bmcTargetsChanged =
          data != null &&
          Stores.bmcTarget.merge(
            data,
            force: force,
            notify: false,
          );
      // A forced restore from a pre-v44 backup speaks for every applied server:
      // any locally linked BMC for a server that had no BMC in that backup is
      // cleared, while standalone (unlinked) BMCs remain untouched.
      if (force && !carriesBmcTargetsSection && bmcTargets.isEmpty) {
        for (final serverId in appliedServerIds) {
          if (liftedServerIds.contains(serverId)) continue;
          final existing = Stores.bmcTarget.forServer(serverId);
          if (existing != null) {
            Stores.bmcTarget.deleteById(existing.id, notify: false);
            bmcTargetsChanged = true;
          }
        }
      }

      final restoredContainer = _containerWithRestoredServerIds(
        restored.serverIds,
      );
      var containerChanged = false;
      final containerIds = <String>{
        for (final key in restored.servers.keys)
          if (!_isInternalStoreKey(key)) key,
        for (final key in restoredContainer.keys)
          if (!_isInternalStoreKey(key)) key,
      };
      for (final serverId in containerIds) {
        // A container host is a child of its server and carries no timestamp
        // of its own — editing one stamps the parent. So the backup speaks for
        // it exactly where it spoke for the parent. Applied to every server
        // instead, this deleted a host configured here after the backup was
        // taken, on a server `merge` had just correctly decided to keep.
        if (!appliedServerIds.contains(serverId)) continue;
        if (Stores.container.restoreOne(
          serverId,
          restoredContainer[serverId] ?? const <String, Object?>{},
          notify: false,
        )) {
          containerChanged = true;
          serversChanged = true;
        }
      }

      // Same rule as the container host just above: a child of its server,
      // restored exactly where the server was — and only as far as the file
      // can speak for it, see [_pveToRestore].
      final restoredPve = _pveWithRestoredServerIds(restored.serverIds);
      for (final serverId in containerIds.union(restoredPve.keys.toSet())) {
        if (!appliedServerIds.contains(serverId)) continue;
        final value = _pveToRestore(serverId, restoredPve, force: force);
        if (value == null) continue;
        if (Stores.pve.restoreOne(serverId, value, notify: false)) {
          serversChanged = true;
        }
      }

      final historyNotifications = _mergeSqliteStore(
        Stores.history,
        _mergeDataForStore(
          Stores.history,
          _historyWithRestoredServerIds(restored.serverIds),
        ),
        force: force,
      );
      final effectiveSettings = carriesRoutesSection
          ? settings
          : _settingsWithRemappedKnownHosts(settings, restored.serverIds);
      final settingNotifications = effectiveSettings.isEmpty
          ? const <String>{}
          : _mergeSqliteStore(
              Stores.setting,
              _mergeDataForStore(Stores.setting, effectiveSettings),
              force: force,
            );
      final storeNotifications = <SqliteStore, Set<String>>{
        for (final MapEntry(key: name, value: store) in _syncedStores.entries)
          // Not kept by a device that keeps none.
          if (stores.containsKey(name) &&
              (store != Stores.keyPassphrase ||
                  Stores.setting.rememberKeyPassphrase.fetch()))
            store: _mergeSqliteStore(
              store,
              _mergeDataForStore(
                store,
                store == Stores.sudoPassword
                    ? _remapStoreServerIds(_storeRows(name), restored.serverIds)
                    : _storeRows(name),
              ),
              force: force,
            ),
      };
      // Restoring does not run the schema migrator. Convert legacy setting
      // shapes in version order before this transaction can commit, so a
      // failed conversion rolls the entire restore back with it.
      if (settings.isNotEmpty) {
        for (final step in restoreSettingsMigrationsFor(version)) {
          step.applySync();
        }
        if (Stores.setting.migrateLegacyServerSort()) {
          settingNotifications.add(Stores.setting.serverListSort.key);
        }
      }
      return (
        keys: keysChanged,
        credentials: routeCredsChanged,
        nodes: nodesChanged,
        tailscale: tailscaleChanged,
        creds: credsChanged,
        servers: serversChanged,
        snippets: snippetsChanged,
        forwards: forwardsChanged,
        remoteDesktops: remoteDesktopsChanged,
        bmcTargets: bmcTargetsChanged,
        container: containerChanged,
        history: historyNotifications,
        settings: settingNotifications,
        stores: storeNotifications,
      );
    }));

    // Notifications and provider reloads happen only after the outer
    // transaction commits, so a failed restore leaves every store as it was.
    // The themes installed before it stay installed, selected by nothing.
    StoreInvalidation.after(
      servers: changed.servers,
      credentials: changed.credentials,
      nodes: changed.nodes,
      keys: changed.keys,
      tailscale: changed.tailscale,
      creds: changed.creds,
      bmcTargets: changed.bmcTargets,
      snippets: changed.snippets,
      forwards: changed.forwards,
      remoteDesktops: changed.remoteDesktops,
      containers: changed.container,
      keysBefore: keysBefore,
      tailscaleAccountsBefore: tailscaleAccountsBefore,
      credentialsBefore: credentialsBefore,
      nodesBefore: nodesBefore,
      pendingNodeViasBefore: pendingNodeViasBefore,
      pendingNodeCredsBefore: pendingNodeCredsBefore,
      fromSync: !force,
    );
    Stores.history.notifyKeys(changed.history);
    Stores.setting.notifyKeys(changed.settings);
    for (final MapEntry(key: store, value: keys) in changed.stores.entries) {
      store.notifyKeys(keys);
    }

    // After the settings: it points what they restored at this device's
    // installations, and falls back where a theme did not come back.
    if (themeReport != null) ThemeBackup.reselect(themeReport);

    // Restore plugin metadata and non-sensitive KV state (never permissions).
    if (plugins.isNotEmpty) {
      await PluginBackup.restoreSnapshot(plugins, force: force);
    }

    _loggerV2.info('Merge completed');
    return themeReport;
  }

  /// A pre-table backup identifies a private key by its name. When that name
  /// already exists locally, [PrivateKeyStore.reconcile] correctly keeps the
  /// local generated id; the server's old reference must follow it before the
  /// foreign key can accept the server row.
  ///
  /// [BmcCredentialStore.reconcile] does the same thing for the same reason,
  /// so `bmc.credId` needs the same treatment — restoring one backup twice
  /// would otherwise leave every server pointing at an account id that the
  /// second restore did not create.
  ///
  /// A server is matched by name only as [ServerStore.reconcile] matches it
  /// in `EntityStore.merge`: in a restore ([force]) or for a record carrying
  /// no id. In a sync, another device's server of the same name is another
  /// server. Never onto an id another server of the backup has: both would
  /// be restored as one.
  /// Remaps legacy `serverId::keyType` entries in `sshKnownHostFingerprints`
  /// onto the derived `nodeId::keyType` keys of each server's own SSH nodes so
  /// restoring a pre-v53 backup does not prompt for every host key again (#2107).
  static Map<String, Object?> _settingsWithRemappedKnownHosts(
    Map<String, Object?> rawSettings,
    Map<String, String> serverIds,
  ) {
    final rawKnown = rawSettings['sshKnownHostFingerprints'];
    if (rawKnown is! Map || rawKnown.isEmpty) return rawSettings;
    final known = <String, String>{
      for (final e in rawKnown.entries)
        if (e.key is String && e.value is String)
          e.key as String: e.value as String,
    };
    if (known.isEmpty) return rawSettings;

    final sshNodeIdsByServer = <String, List<String>>{};
    for (final row in Stores.node.db.select(
      'SELECT id, owner_server_id FROM node '
      "WHERE kind = 'ssh' AND owner_server_id IS NOT NULL AND held = 0;",
    )) {
      final sid = row['owner_server_id'] as String;
      (sshNodeIdsByServer[sid] ??= []).add(row['id'] as String);
    }
    for (final entry in serverIds.entries) {
      final nodes = sshNodeIdsByServer[entry.value];
      if (nodes != null && nodes.isNotEmpty) {
        sshNodeIdsByServer.putIfAbsent(entry.key, () => nodes);
      }
    }

    final remapped = remapHostKeys(
      known: known,
      homes: sshNodeIdsByServer,
    );
    return {...rawSettings, 'sshKnownHostFingerprints': remapped};
  }

  ({
    Map<String, Object?> liftedProxyNodes,
    Map<String, Object?> liftedProxyCreds,
    Map<String, Object?> routeCredentials,
    Map<String, Object?> routeNodes,
    Map<String, String> proxyIds,
    Map<String, Object?> tailscaleAccounts,
    Map<String, String> tailscaleIds,
    Map<String, Object?> servers,
    Map<String, String> serverIds,
    Map<String, String> credIds,
  })
  _restoredServerGraph({required bool force}) {
    final keyIds = _restoredIds(
      keys,
      PrivateKeyInfo.fromJson,
      (key) => key.id,
      (key, allowByName) => Stores.key.fetchOneRaw(key.id) != null
          ? key.id
          : (allowByName ? Stores.key.fetchByName(key.name)?.id : null),
      force: force,
    );
    final credIds = _restoredIds(
      bmcCredentials,
      BmcCredential.fromJson,
      (cred) => cred.id,
      (cred, allowByName) => Stores.bmcCredential.fetchOneRaw(cred.id) != null
          ? cred.id
          : (allowByName ? Stores.bmcCredential.fetchByName(cred.name)?.id : null),
      force: force,
    );
    final (:tailscaleAccounts, :tailscaleIds) = _restoredTailscaleAccounts(
      force: force,
    );
    final (:liftedProxyNodes, :liftedProxyCreds, :proxyIds) =
        _restoredLegacyProxies(force: force);
    // Every local id per name, not one: a server's name is not unique, and a
    // map keyed by it answers with whichever record happened to be last.
    final localByName = <String, List<String>>{};
    for (final server in Stores.server.fetch()) {
      (localByName[server.name] ??= <String>[]).add(server.id);
    }
    final serverIds = <String, String>{};
    final decoded = <String, Map<String, Object?>>{};
    final sourceOwners = <String, String>{};
    final destinationOwners = <String, String>{};

    void claimSourceId(String id, String sourceKey) {
      final owner = sourceOwners[id];
      if (owner != null && owner != sourceKey) {
        throw FormatException(
          'Backup server id $id is shared by $owner and $sourceKey',
        );
      }
      sourceOwners[id] = sourceKey;
    }

    final backupIds = <String>{
      for (final entry in spis.entries)
        if (!_isInternalStoreKey(entry.key) && entry.value is Map) ...[
          entry.key,
          if ((entry.value as Map)['id'] case final String id when id.isNotEmpty)
            id,
        ],
    };

    for (final entry in spis.entries) {
      if (_isInternalStoreKey(entry.key) || entry.value is! Map) continue;
      final server = Map<String, Object?>.from(entry.value as Map);
      final embedded = server['id'];
      final backupId = embedded is String && embedded.isNotEmpty
          ? embedded
          : entry.key;
      final name = server['name'];
      // An id this device already holds is the identity; a name only stands in
      // for a record that carries none. A name is ambiguous when more than one
      // local server has it, and resolves to nothing then — the same rule
      // `ServerStore.reconcile` applies, and it has to be the same one, since
      // the id decided here is what reconcile is later handed. Resolving it to
      // one of them instead overwrote whichever the lookup answered with.
      final idLess = embedded is! String || embedded.isEmpty;
      final namedLocally =
          (force || idLess) && name is String ? localByName[name] : null;
      final restoredId = Stores.server.fetchOneRaw(backupId) != null
          ? backupId
          : (namedLocally != null &&
                    namedLocally.length == 1 &&
                    !backupIds.contains(namedLocally.single)
                ? namedLocally.single
                : backupId);
      claimSourceId(entry.key, entry.key);
      claimSourceId(backupId, entry.key);
      final destinationOwner = destinationOwners[restoredId];
      if (destinationOwner != null && destinationOwner != entry.key) {
        throw FormatException(
          'Backup servers $destinationOwner and ${entry.key} restore to the same id $restoredId',
        );
      }
      destinationOwners[restoredId] = entry.key;
      serverIds[entry.key] = restoredId;
      serverIds[backupId] = restoredId;
      server['id'] = restoredId;
      decoded[restoredId] = server;
    }

    final servers = <String, Object?>{
      for (final entry in spis.entries)
        if (_isInternalStoreKey(entry.key)) entry.key: entry.value,
      for (final entry in decoded.entries)
        entry.key: _serverWithRestoredIds(
          entry.value,
          keyIds,
          proxyIds,
          tailscaleIds,
          credIds,
          serverIds,
        ),
    };
    final timestamps = spis[StoreDefaults.defaultLastUpdateTsKey];
    if (timestamps is Map) {
      servers[StoreDefaults.defaultLastUpdateTsKey] = {
        for (final entry in timestamps.entries)
          serverIds['${entry.key}'] ?? '${entry.key}': entry.value,
      };
    }

    final routeCredentials = _routeCredentialsWithRestoredIds(
      credentials,
      serverIds: serverIds,
      keyIds: keyIds,
      force: force,
    );
    final routeNodes = _routeNodesWithRestoredIds(
      nodes,
      serverIds: serverIds,
      tailscaleIds: tailscaleIds,
      force: force,
    );

    return (
      liftedProxyNodes: liftedProxyNodes,
      liftedProxyCreds: liftedProxyCreds,
      routeCredentials: routeCredentials,
      routeNodes: routeNodes,
      proxyIds: proxyIds,
      tailscaleAccounts: tailscaleAccounts,
      tailscaleIds: tailscaleIds,
      servers: servers,
      serverIds: serverIds,
      credIds: credIds,
    );
  }

  /// Matches [EntityStore.merge]'s LWW rule: forced restores always win; an
  /// unseen local id always wins; otherwise the incoming timestamp must be
  /// strictly greater than the local timestamp.
  static bool _lwwWins(
    bool force,
    Map<String, int>? incomingTs,
    Map<String, int> currentTs,
    String id,
  ) {
    if (force) return true;
    if (!currentTs.containsKey(id)) return true;
    return (incomingTs?[id] ?? 0) > (currentTs[id] ?? 0);
  }

  static Map<String, Object?> _routeCredentialsWithRestoredIds(
    Map<String, Object?> raw, {
    required Map<String, String> serverIds,
    required Map<String, String> keyIds,
    required bool force,
  }) {
    if (raw.isEmpty) return const {};
    // Track occupied shared credential names per kind using LWW outcomes so
    // surviving local shared rows reserve their names and losing incoming rows
    // never reserve or trigger spurious renames on winning entries.
    final incomingTs = EntityStore.parseTimestamps(
      raw[StoreDefaults.defaultLastUpdateTsKey],
    );
    final currentTs = Stores.credential.timestamps;
    bool wins(String id) => _lwwWins(force, incomingTs, currentTs, id);

    final incomingIds = {
      for (final e in raw.entries)
        if (!_isInternalStoreKey(e.key) && e.value is Map) e.key,
    };
    final occupiedByKind = <String, Set<String>>{};
    for (final c in Stores.credential.fetchShared()) {
      final isUpdated = incomingIds.contains(c.id) && wins(c.id);
      final isDeleted =
          !incomingIds.contains(c.id) &&
          incomingTs.containsKey(c.id) &&
          wins(c.id);
      if (isUpdated || isDeleted) continue;
      if (c.name case final name?) {
        (occupiedByKind[c.kind.name] ??= {}).add(name);
      }
    }

    final out = <String, Object?>{};
    final winningUpdates = <String, Map<String, Object?>>{};
    final winningInserts = <String, Map<String, Object?>>{};
    for (final entry in raw.entries) {
      if (_isInternalStoreKey(entry.key) || entry.value is! Map) {
        out[entry.key] = entry.value;
        continue;
      }
      final m = Map<String, Object?>.from(entry.value as Map);
      final owner = m['ownerServerId'];
      if (owner is String && serverIds.containsKey(owner)) {
        m['ownerServerId'] = serverIds[owner];
      }
      final kIds = m['keyIds'];
      if (kIds is List) {
        m['keyIds'] = [
          for (final id in kIds) id is String ? keyIds[id] ?? id : id,
        ];
      }
      out[entry.key] = m;
      if (!wins(entry.key)) continue;
      if (currentTs.containsKey(entry.key)) {
        winningUpdates[entry.key] = m;
      } else {
        winningInserts[entry.key] = m;
      }
    }

    void assignUniqueSharedName(String key, Map<String, Object?> m) {
      if (m['ownerServerId'] != null ||
          m['name'] is! String ||
          m['kind'] is! String) {
        return;
      }
      final kind = m['kind'] as String;
      final taken = occupiedByKind[kind] ??= <String>{};
      var name = m['name'] as String;
      if (taken.contains(name)) {
        name = _freeUniqueName(name, (m['id'] as String?) ?? key, taken);
        m['name'] = name;
      }
      taken.add(name);
    }

    winningUpdates.forEach(assignUniqueSharedName);
    winningInserts.forEach(assignUniqueSharedName);
    return out;
  }

  static Map<String, Object?> _routeNodesWithRestoredIds(
    Map<String, Object?> raw, {
    required Map<String, String> serverIds,
    required Map<String, String> tailscaleIds,
    required bool force,
  }) {
    if (raw.isEmpty) return const {};
    final incomingTs = EntityStore.parseTimestamps(
      raw[StoreDefaults.defaultLastUpdateTsKey],
    );
    final currentTs = Stores.node.timestamps;
    bool wins(String id) => _lwwWins(force, incomingTs, currentTs, id);

    final incomingIds = {
      for (final e in raw.entries)
        if (!_isInternalStoreKey(e.key) && e.value is Map) e.key,
    };
    final occupiedNames = <String>{};
    for (final n in Stores.node.fetchShared()) {
      final isUpdated = incomingIds.contains(n.id) && wins(n.id);
      final isDeleted =
          !incomingIds.contains(n.id) &&
          incomingTs.containsKey(n.id) &&
          wins(n.id);
      if (isUpdated || isDeleted) continue;
      if (n.name case final name?) occupiedNames.add(name);
    }

    final out = <String, Object?>{};
    final winningUpdates = <String, Map<String, Object?>>{};
    final winningInserts = <String, Map<String, Object?>>{};
    for (final entry in raw.entries) {
      if (_isInternalStoreKey(entry.key) || entry.value is! Map) {
        out[entry.key] = entry.value;
        continue;
      }
      final m = Map<String, Object?>.from(entry.value as Map);
      final owner = m['ownerServerId'];
      if (owner is String && serverIds.containsKey(owner)) {
        m['ownerServerId'] = serverIds[owner];
      }
      final accId = m['accountId'];
      if (accId is String && tailscaleIds.containsKey(accId)) {
        m['accountId'] = tailscaleIds[accId];
      }
      out[entry.key] = m;
      if (!wins(entry.key)) continue;
      if (currentTs.containsKey(entry.key)) {
        winningUpdates[entry.key] = m;
      } else {
        winningInserts[entry.key] = m;
      }
    }

    void assignUniqueSharedName(String key, Map<String, Object?> m) {
      if (m['ownerServerId'] != null || m['name'] is! String) return;
      var name = m['name'] as String;
      if (occupiedNames.contains(name)) {
        name = _freeUniqueName(
          name,
          (m['id'] as String?) ?? key,
          occupiedNames,
        );
        m['name'] = name;
      }
      occupiedNames.add(name);
    }

    winningUpdates.forEach(assignUniqueSharedName);
    winningInserts.forEach(assignUniqueSharedName);
    return out;
  }

  /// Temporarily parks names of existing shared `node` or `credential` rows
  /// that will be overwritten or renamed during a v53 backup merge, so swaps
  /// or chained renames never trip the partial unique index mid-batch.
  static Map<String, String> _parkSharedRouteNames(
    Map<String, Object?> incoming, {
    required String table,
    required String tmpPrefix,
    required bool scopedByKind,
    required bool force,
  }) {
    if (incoming.isEmpty) return const {};
    final db = SqliteDb.instance;
    final incomingTs = EntityStore.parseTimestamps(
      incoming[StoreDefaults.defaultLastUpdateTsKey],
    );
    final storeTs = table == 'node'
        ? Stores.node.timestamps
        : Stores.credential.timestamps;

    final claimedNames = <(String?, String)>{};
    final winningIds = <String>{};
    for (final entry in incoming.entries) {
      if (_isInternalStoreKey(entry.key) || entry.value is! Map) continue;
      final m = entry.value as Map;
      if (m['ownerServerId'] != null || m['name'] is! String) continue;
      final id = entry.key;
      if (!_lwwWins(force, incomingTs, storeTs, id)) continue;
      winningIds.add(id);
      final scope = scopedByKind ? m['kind'] as String? : null;
      claimedNames.add((scope, m['name'] as String));
    }
    if (claimedNames.isEmpty) return const {};

    final parked = <String, String>{};
    final rows = db.select(
      'SELECT id, kind, name FROM $table '
      'WHERE name IS NOT NULL AND held = 0;',
    );
    for (final row in rows) {
      final id = row['id'] as String;
      final name = row['name'] as String;
      final scope = scopedByKind ? row['kind'] as String : null;
      if (!claimedNames.contains((scope, name))) continue;
      // Only park rows that will be updated or tombstoned by this restore.
      final isDeleted =
          !incoming.containsKey(id) &&
          incomingTs.containsKey(id) &&
          _lwwWins(force, incomingTs, storeTs, id);
      if (!winningIds.contains(id) && !isDeleted) continue;
      final tmp = '$tmpPrefix${ShortId.generate()}';
      db.execute('UPDATE $table SET name = ? WHERE id = ?;', [tmp, id]);
      parked[id] = tmp;
    }
    return parked;
  }

  static void _assertNoParkedNamesLeft(
    String table,
    Map<String, String> parked,
  ) {
    final db = SqliteDb.instance;
    for (final MapEntry(key: id, value: tmp) in parked.entries) {
      final stuck = db.select(
        'SELECT 1 FROM $table WHERE id = ? AND name = ? AND held = 0;',
        [id, tmp],
      ).isNotEmpty;
      if (stuck) {
        throw StateError(
          'Restore aborted: parked $table/$id was not finalized',
        );
      }
    }
  }

  /// Lifts legacy pre-v53 `sshProxies` backup entries into v53 `node` and
  /// `credential` maps, reusing [_restoredUniqueNamedEntities] for conflict
  /// planning, port validation, and deterministic IDs.
  ///
  /// TODO(#2107): remove once pre-v53 backup compatibility is retired.
  ({
    Map<String, Object?> liftedProxyNodes,
    Map<String, Object?> liftedProxyCreds,
    Map<String, String> proxyIds,
  })
  _restoredLegacyProxies({required bool force}) {
    if (sshProxies.isEmpty) {
      return (
        liftedProxyNodes: const {},
        liftedProxyCreds: const {},
        proxyIds: const {},
      );
    }

    // 1. Lift valid legacy SshProxy JSON entries into ProxyNode JSON while
    //    preserving original embedded IDs, timestamps, and proxy credentials.
    final rawNodeMap = <String, Object?>{};
    final proxyCredSourceByBackupId = <String, ({String? user, String? pwd})>{};
    for (final entry in sshProxies.entries) {
      if (_isInternalStoreKey(entry.key)) {
        rawNodeMap[entry.key] = entry.value;
        continue;
      }
      if (entry.value is! Map) {
        rawNodeMap[entry.key] = entry.value;
        continue;
      }
      final itemMap = Map<String, Object?>.from(entry.value as Map);
      final embedded = itemMap['id'];
      final idLess = embedded is! String || embedded.isEmpty;
      final backupId = idLess ? entry.key : embedded;
      try {
        final proxy = SshProxy.fromJson(<String, dynamic>{
          ...itemMap,
          'id': backupId,
        });
        if (proxy.port < 1 || proxy.port > 65535) {
          // Leave invalid port out of planning (matching legacy isValid).
          rawNodeMap[entry.key] = entry.value;
          continue;
        }
        final hasAuth =
            (proxy.user != null && proxy.user!.isNotEmpty) ||
            (proxy.pwd != null && proxy.pwd!.isNotEmpty);
        if (hasAuth) {
          proxyCredSourceByBackupId[entry.key] = (
            user: proxy.user,
            pwd: proxy.pwd,
          );
          proxyCredSourceByBackupId[backupId] = (
            user: proxy.user,
            pwd: proxy.pwd,
          );
        }
        final lifted = LegacySpi.liftProxy(proxy);
        final nodeJson = lifted.node.toJson();
        if (idLess) nodeJson.remove('id');
        rawNodeMap[entry.key] = nodeJson;
      } catch (_) {
        rawNodeMap[entry.key] = entry.value;
      }
    }

    // 2. Plan unique names, ID reconciliation, and conflict resolution using
    //    the shared planner against `Stores.node`.
    final planned = _restoredUniqueNamedEntities<Node>(
      rawRecords: rawNodeMap,
      store: Stores.node,
      label: 'SSH proxy',
      pluralLabel: 'SSH proxies',
      fromJson: Node.fromJson,
      idOf: (n) => n.id,
      nameOf: (n) => n.name ?? '',
      fetchByName: (name) =>
          Stores.node.fetchShared().firstWhereOrNull((n) => n.name == name),
      isValid: (n) => n is ProxyNode && n.port >= 1 && n.port <= 65535,
      force: force,
    );

    // 3. Emit planned ProxyNode + derived ProxyCredential entries so
    //    `credentialId` follows any reconciled node ID.
    final plannedTs = EntityStore.parseTimestamps(
      planned.records[StoreDefaults.defaultLastUpdateTsKey],
    );
    final reverseIdMap = <String, List<String>>{};
    planned.idMap.forEach((src, dst) {
      (reverseIdMap[dst] ??= []).add(src);
    });

    final nodeMap = <String, Object?>{};
    final credMap = <String, Object?>{};
    final credTs = <String, int>{};
    final takenCredNames = {
      for (final c in Stores.credential.fetchShared(
        kind: route.CredentialKind.proxy,
      ))
        if (c.name != null) c.name!,
    };

    for (final entry in planned.records.entries) {
      if (_isInternalStoreKey(entry.key)) {
        nodeMap[entry.key] = entry.value;
        continue;
      }
      if (entry.value is! Map) continue;
      final m = Map<String, Object?>.from(entry.value as Map);
      if (m['kind'] != NodeKind.proxy.name) continue;
      final nodeId = (m['id'] as String?) ?? entry.key;
      ({String? user, String? pwd})? auth;
      for (final srcId in [nodeId, ...?reverseIdMap[nodeId]]) {
        auth = proxyCredSourceByBackupId[srcId];
        if (auth != null) break;
      }
      if (auth != null) {
        final credId = RouteIds.proxyCredential(nodeId);
        m['credentialId'] = credId;
        var credName = (m['name'] as String?) ?? nodeId;
        if (Stores.credential.fetchOneRaw(credId) == null &&
            takenCredNames.contains(credName)) {
          credName = _freeUniqueName(credName, credId, takenCredNames);
        }
        takenCredNames.add(credName);
        credMap[credId] = route.ProxyCredential(
          id: credId,
          name: credName,
          user: auth.user,
          pwd: auth.pwd,
        ).toJson();
        final ts = plannedTs[nodeId];
        if (ts != null) credTs[credId] = ts;
      } else {
        m.remove('credentialId');
      }
      nodeMap[entry.key] = m;
    }

    if (credTs.isNotEmpty) {
      credMap[StoreDefaults.defaultLastUpdateTsKey] = credTs;
    }

    return (
      liftedProxyNodes: nodeMap,
      liftedProxyCreds: credMap,
      proxyIds: planned.idMap,
    );
  }

  /// Collects backup record IDs (both original and remapped) whose winning
  /// deletion stamp means any pending server link targeting them should be
  /// cleared, even when no local row or tombstone existed.
  static Set<String> _winningDeletedIds({
    required Map<String, Object?> rawRecordsMap,
    required Map<String, Object?> restoredRecordsMap,
    required Map<String, String> idRemap,
    required Map<String, int> tsBefore,
    required Iterable<String> tombstonedIds,
    required bool force,
  }) {
    final restoredRecords = {
      for (final key in restoredRecordsMap.keys)
        if (!_isInternalStoreKey(key)) key,
    };
    final rawRecords = {
      for (final key in rawRecordsMap.keys)
        if (!_isInternalStoreKey(key)) key,
    };
    final deleted = <String>{};

    bool wins(String id, int bakTs) {
      if (force) return true;
      if (!tsBefore.containsKey(id)) return true;
      return bakTs > tsBefore[id]!;
    }

    final restoredTs = EntityStore.parseTimestamps(
      restoredRecordsMap[StoreDefaults.defaultLastUpdateTsKey],
    );
    for (final MapEntry(key: id, value: bakTs) in restoredTs.entries) {
      if (restoredRecords.contains(id)) continue;
      if (wins(id, bakTs)) deleted.add(id);
    }

    final rawTs = EntityStore.parseTimestamps(
      rawRecordsMap[StoreDefaults.defaultLastUpdateTsKey],
    );
    for (final MapEntry(key: rawId, value: bakTs) in rawTs.entries) {
      if (rawRecords.contains(rawId) || idRemap.containsKey(rawId)) continue;
      if (wins(rawId, bakTs)) deleted.add(rawId);
    }

    deleted.addAll(tombstonedIds);
    return deleted;
  }

  /// Resolves every backup Tailscale account to one distinct destination id
  /// before the restore transaction starts, avoiding UNIQUE(name) collisions
  /// without requiring secrets (`authKey` may be absent in a legacy plain export).
  ({
    Map<String, Object?> tailscaleAccounts,
    Map<String, String> tailscaleIds,
  })
  _restoredTailscaleAccounts({required bool force}) {
    final res = _restoredUniqueNamedEntities<TailscaleAccount>(
      rawRecords: tailscaleAccounts,
      store: Stores.tailscaleAccount,
      label: 'Tailscale account',
      pluralLabel: 'Tailscale accounts',
      fromJson: TailscaleAccount.fromJson,
      idOf: (a) => a.id,
      nameOf: (a) => a.name,
      fetchByName: Stores.tailscaleAccount.fetchByName,
      force: force,
    );
    // TODO: remove once legacy plain exports (`srvbox_bak_v4.json`, no longer
    // written) are gone: they lack `authKey` while keeping
    // `authMode == authKey`. Preserve a saved local auth key for the same
    // account and control server rather than silently overwriting it with NULL.
    final preserved = <String, Object?>{};
    for (final entry in res.records.entries) {
      if (_isInternalStoreKey(entry.key)) {
        preserved[entry.key] = entry.value;
        continue;
      }
      if (entry.value case final TailscaleAccount incoming) {
        if (incoming.authMode == TailscaleAuthMode.authKey &&
            !incoming.hasAuthKey) {
          final local = Stores.tailscaleAccount.fetchOne(entry.key);
          if (local != null &&
              local.hasAuthKey &&
              local.sameControlServerAs(incoming)) {
            preserved[entry.key] = incoming.copyWith(
              authKey: () => local.authKey,
            );
            continue;
          }
        }
        preserved[entry.key] = incoming;
        continue;
      }
      if (entry.value case final Map<Object?, Object?> raw) {
        final map = Map<String, Object?>.from(raw);
        try {
          final incoming = TailscaleAccount.fromJson(
            map.cast<String, dynamic>(),
          );
          if (incoming.authMode == TailscaleAuthMode.authKey &&
              !incoming.hasAuthKey) {
            final local = Stores.tailscaleAccount.fetchOne(entry.key);
            if (local != null &&
                local.hasAuthKey &&
                local.sameControlServerAs(incoming)) {
              map['authKey'] = local.authKey;
            }
          }
        } catch (_) {
          // Leave malformed entries untouched for downstream store validation.
        }
        preserved[entry.key] = map;
        continue;
      }
      preserved[entry.key] = entry.value;
    }
    return (tailscaleAccounts: preserved, tailscaleIds: res.idMap);
  }

  static ({Map<String, Object?> records, Map<String, String> idMap})
  _restoredUniqueNamedEntities<T extends Object>({
    required Map<String, Object?> rawRecords,
    required EntityStore<T> store,
    required String label,
    required String pluralLabel,
    required T Function(Map<String, dynamic>) fromJson,
    required String Function(T) idOf,
    required String Function(T) nameOf,
    required T? Function(String name) fetchByName,
    bool Function(T)? isValid,
    required bool force,
  }) {
    final rawTimestamps = rawRecords[StoreDefaults.defaultLastUpdateTsKey];
    final parsedTimestamps = EntityStore.parseTimestamps(rawTimestamps);
    final backupIds = <String>{
      for (final entry in rawRecords.entries)
        if (!_isInternalStoreKey(entry.key) && entry.value is Map) ...[
          entry.key,
          if ((entry.value as Map)['id'] case final String id when id.isNotEmpty)
            id,
        ],
      // Include tombstoned ids so another backup record reusing a deleted
      // record's name does not reconcile onto the row being deleted.
      ...parsedTimestamps.keys,
    };

    final idMap = <String, String>{};
    final existingUpdates = <String, Map<String, Object?>>{};
    final newInserts = <String, Map<String, Object?>>{};
    final passthroughMalformed = <String, Object?>{};
    final sourceOwners = <String, String>{};
    final destinationOwners = <String, String>{};

    void claimSourceId(String id, String sourceKey) {
      final owner = sourceOwners[id];
      if (owner != null && owner != sourceKey) {
        throw FormatException(
          'Backup $label id $id is shared by $owner and $sourceKey',
        );
      }
      sourceOwners[id] = sourceKey;
    }

    for (final entry in rawRecords.entries) {
      if (_isInternalStoreKey(entry.key) || entry.value is! Map) continue;
      final itemMap = Map<String, Object?>.from(entry.value as Map);
      final embedded = itemMap['id'];
      final idLess = embedded is! String || embedded.isEmpty;
      final backupId = idLess ? entry.key : embedded;
      final T decoded;
      try {
        decoded = fromJson(<String, dynamic>{...itemMap, 'id': backupId});
        if (isValid != null && !isValid(decoded)) {
          passthroughMalformed[entry.key] = entry.value;
          continue;
        }
      } catch (_) {
        // Malformed records are skipped by merge too; preserve as-is.
        passthroughMalformed[entry.key] = entry.value;
        continue;
      }

      final hasLocalById = store.fetchOneRaw(backupId) != null;
      final localByName = (force || idLess) ? fetchByName(nameOf(decoded)) : null;
      final restoredId = hasLocalById
          ? backupId
          : (localByName != null && !backupIds.contains(idOf(localByName))
                ? idOf(localByName)
                : backupId);

      claimSourceId(entry.key, entry.key);
      claimSourceId(backupId, entry.key);
      final destinationOwner = destinationOwners[restoredId];
      if (destinationOwner != null && destinationOwner != entry.key) {
        throw FormatException(
          'Backup $pluralLabel $destinationOwner and ${entry.key} restore to the same id $restoredId',
        );
      }
      destinationOwners[restoredId] = entry.key;

      idMap[entry.key] = restoredId;
      idMap[backupId] = restoredId;
      itemMap['id'] = restoredId;
      if (hasLocalById || restoredId != backupId) {
        existingUpdates[restoredId] = itemMap;
      } else {
        newInserts[restoredId] = itemMap;
      }
    }

    Map<String, int>? remappedTimestamps;
    if (rawTimestamps != null) {
      remappedTimestamps = <String, int>{};
      for (final entry in parsedTimestamps.entries) {
        final targetKey = idMap[entry.key] ?? entry.key;
        final prev = remappedTimestamps[targetKey];
        if (prev != null && prev > entry.value) continue;
        remappedTimestamps[targetKey] = entry.value;
      }
    }

    // A backup record whose name collides with a distinct surviving local row
    // would fail the UNIQUE(name) constraint and be skipped, leaving dependent
    // servers without their link. Resolve such collisions explicitly before
    // insertion for both forced and non-forced restores.
    {
      final currentTs = store.timestamps;
      bool wins(String id) => _lwwWins(force, remappedTimestamps, currentTs, id);

      final localById = {for (final local in store.fetch()) idOf(local): local};
      final occupiedNames = <String>{};
      for (final local in localById.values) {
        final localId = idOf(local);
        final isUpdated = existingUpdates.containsKey(localId) && wins(localId);
        final isDeleted =
            !existingUpdates.containsKey(localId) &&
            !newInserts.containsKey(localId) &&
            !passthroughMalformed.containsKey(localId) &&
            remappedTimestamps != null &&
            remappedTimestamps.containsKey(localId) &&
            wins(localId);
        if (!isUpdated && !isDeleted) {
          occupiedNames.add(nameOf(local));
        }
      }

      // Compute transitively blocked updates via a fixed point so blocked
      // updates keep their existing name (applying their other field changes
      // without hitting UNIQUE(name)) and new inserts never claim a still-held
      // name.
      final movableTargets = <String, String>{};
      final claimedTargets = <String>{};
      for (final entry in existingUpdates.entries) {
        if (!wins(entry.key)) continue;
        final name = entry.value['name'];
        if (name is! String) continue;
        if (claimedTargets.add(name)) {
          movableTargets[entry.key] = name;
        } else {
          final local = localById[entry.key];
          if (local != null) {
            entry.value['name'] = nameOf(local);
            occupiedNames.add(nameOf(local));
          }
        }
      }
      var changed = true;
      while (changed) {
        changed = false;
        final blocked = <String>[];
        for (final entry in movableTargets.entries) {
          if (occupiedNames.contains(entry.value)) {
            blocked.add(entry.key);
          }
        }
        for (final id in blocked) {
          movableTargets.remove(id);
          final local = localById[id];
          if (local != null) {
            existingUpdates[id]!['name'] = nameOf(local);
            if (occupiedNames.add(nameOf(local))) {
              changed = true;
            }
          }
        }
      }
      occupiedNames.addAll(movableTargets.values);

      for (final entry in newInserts.entries) {
        if (!wins(entry.key)) continue;
        final name = entry.value['name'];
        if (name is! String) continue;
        if (occupiedNames.contains(name)) {
          final unique = _freeUniqueName(name, entry.key, occupiedNames);
          entry.value['name'] = unique;
          occupiedNames.add(unique);
        } else {
          occupiedNames.add(name);
        }
      }
    }

    // Apply updates to existing local rows before inserts so a rename frees
    // its old unique name before another backup record claims it. Keep
    // malformed entries first so they can never overwrite a resolved record.
    final records = <String, Object?>{
      for (final entry in rawRecords.entries)
        if (_isInternalStoreKey(entry.key)) entry.key: entry.value,
      ...passthroughMalformed,
      ...existingUpdates,
      ...newInserts,
    };
    if (remappedTimestamps != null) {
      records[StoreDefaults.defaultLastUpdateTsKey] = remappedTimestamps;
    }
    return (records: records, idMap: idMap);
  }

  static String _freeUniqueName(
    String name,
    String id,
    Set<String> occupiedNames,
  ) {
    for (final len in [6, id.length]) {
      final candidate = '$name (${id.substring(0, len.clamp(0, id.length))})';
      if (!occupiedNames.contains(candidate)) return candidate;
    }
    for (var n = 2; ; n++) {
      final candidate = '$name ($id) $n';
      if (!occupiedNames.contains(candidate)) return candidate;
    }
  }

  /// Temporarily parks the names of existing rows in [store] whose current name
  /// is claimed by another safely-movable winning entry in this restore
  /// (including local rows that `merge` is about to delete via tombstone,
  /// since `EntityStore.merge` writes records before deleting tombstones).
  ///
  /// Uses a fixed-point pass to exclude rows rejected by table constraints,
  /// transitively blocked by an untouched local row, or shadowed by an earlier
  /// duplicate target name in the same backup. Returns `id -> tmpName` parked
  /// so the caller can verify none remain stuck.
  static Map<String, String> _releaseRenamedUniqueNames<T extends Object>(
    Map<String, Object?> incoming, {
    required EntityStore<T> store,
    required String Function(T) idOf,
    required String Function(T) nameOf,
    bool Function(T)? isValid,
    required String tmpPrefix,
    required bool force,
  }) {
    final localById = {for (final item in store.fetch()) idOf(item): item};
    if (localById.isEmpty) return const {};
    final currentTs = store.timestamps;
    final incomingTs = EntityStore.parseTimestamps(
      incoming[StoreDefaults.defaultLastUpdateTsKey],
    );

    bool wins(String id) => _lwwWins(force, incomingTs, currentTs, id);

    final winningDecoded = <String, T>{};
    for (final entry in incoming.entries) {
      if (_isInternalStoreKey(entry.key) || entry.value is! Map) continue;
      if (!wins(entry.key)) continue;
      final json = Map<String, dynamic>.from(entry.value as Map);
      json['id'] ??= entry.key;
      final decoded = store.fromJson(json);
      if (decoded == null || (isValid != null && !isValid(decoded))) continue;
      winningDecoded[entry.key] = decoded;
    }
    if (winningDecoded.isEmpty) return const {};

    final deletingIds = <String>{};
    final blockedNames = <String>{};
    for (final local in localById.values) {
      final localId = idOf(local);
      if (winningDecoded.containsKey(localId)) continue;
      final deleted =
          !incoming.containsKey(localId) &&
          incomingTs[localId] is int &&
          wins(localId);
      if (deleted) {
        deletingIds.add(localId);
      } else {
        blockedNames.add(nameOf(local));
      }
    }

    final movable = <String, T>{};
    final claimedTargetNames = <String>{};
    for (final entry in winningDecoded.entries) {
      if (claimedTargetNames.add(nameOf(entry.value))) {
        movable[entry.key] = entry.value;
      } else {
        final local = localById[entry.key];
        if (local != null) blockedNames.add(nameOf(local));
      }
    }

    var changed = true;
    while (changed) {
      changed = false;
      final toRemove = <String>[];
      for (final entry in movable.entries) {
        if (blockedNames.contains(nameOf(entry.value))) {
          toRemove.add(entry.key);
        }
      }
      for (final id in toRemove) {
        movable.remove(id);
        final local = localById[id];
        if (local != null && blockedNames.add(nameOf(local))) {
          changed = true;
        }
      }
    }
    if (movable.isEmpty) return const {};

    final reservedNames = <String>{
      for (final item in localById.values) nameOf(item),
      for (final item in winningDecoded.values) nameOf(item),
    };
    final parked = <String, String>{};
    var seq = 0;
    void park(String id) {
      String tmpName;
      do {
        tmpName = '$tmpPrefix${id}_${seq++}';
      } while (reservedNames.contains(tmpName));
      reservedNames.add(tmpName);
      parked[id] = tmpName;
      store.db.execute(
        'UPDATE ${store.table} SET name = ? WHERE id = ?;',
        [tmpName, id],
      );
    }

    for (final entry in movable.entries) {
      final local = localById[entry.key];
      if (local == null || nameOf(entry.value) == nameOf(local)) continue;
      final claimedByOther = movable.entries.any(
        (other) =>
            other.key != entry.key && nameOf(other.value) == nameOf(local),
      );
      if (claimedByOther) park(entry.key);
    }
    for (final id in deletingIds) {
      final local = localById[id]!;
      final claimedByMovable = movable.values.any(
        (item) => nameOf(item) == nameOf(local),
      );
      if (claimedByMovable) park(id);
    }
    return parked;
  }

  /// Backup id -> local id, for the records of [store] whose name already
  /// exists here.
  ///
  /// A record that will not decode is skipped rather than failing the restore:
  /// `merge` skips it too, so leaving its server reference untouched is what
  /// makes the foreign key reject exactly the matching malformed record.
  /// [decode] runs once per record; [idOf] and [localIdOf] are handed the
  /// result. Passing them the raw map instead made each of them decode it
  /// again, which is two decodes per record for one lookup.
  Map<String, String> _restoredIds<T>(
    Map<String, Object?> store,
    T Function(Map<String, dynamic>) decode,
    String Function(T) idOf,
    String? Function(T, bool allowByName) localIdOf, {
    required bool force,
  }) {
    final out = <String, String>{};
    for (final entry in store.entries) {
      if (_isInternalStoreKey(entry.key) || entry.value is! Map) continue;
      try {
        final json = Map<String, dynamic>.from(entry.value as Map);
        final idLess = json['id'] == null;
        if (idLess) json['id'] = entry.key;
        final record = decode(json);
        final restored = localIdOf(record, force || idLess);
        if (restored != null) {
          out[entry.key] = restored;
          out[idOf(record)] = restored;
        }
      } catch (_) {
        continue;
      }
    }
    return out;
  }

  Map<String, Object?> _snippetsWithRestoredServerIds(
    Map<String, String> serverIds,
  ) => {
    for (final entry in snippets.entries)
      entry.key: _snippetWithRestoredServerIds(entry.value, serverIds),
  };

  Map<String, Object?> _portForwardsWithRestoredServerIds(
    Map<String, String> serverIds,
  ) => {
    for (final entry in portForwards.entries)
      entry.key: _recordWithRestoredServerId(entry.value, serverIds),
  };

  Map<String, Object?> _remoteDesktopsWithRestoredServerIds(
    Map<String, String> serverIds,
  ) => {
    for (final entry in remoteDesktopProfiles.entries)
      entry.key: _recordWithRestoredServerId(entry.value, serverIds),
  };

  /// Rewrites `credId` and `serverId` on [bmcTargets], or lifts legacy nested
  /// `spi.bmc` entries from backups written at schema v43 and earlier.
  ({Map<String, Object?>? data, Set<String> liftedServerIds})
  _bmcTargetsToRestore(
    Map<String, Object?> restoredServers,
    Set<String> appliedServerIds,
    Map<String, String> serverIds,
    Map<String, String> credIds,
  ) {
    if (carriesBmcTargetsSection || bmcTargets.isNotEmpty) {
      return (
        data: {
          for (final entry in bmcTargets.entries)
            entry.key: _isInternalStoreKey(entry.key)
                ? entry.value
                : _bmcTargetWithRestoredIds(
                    entry.value,
                    serverIds,
                    credIds,
                  ),
        },
        liftedServerIds: const <String>{},
      );
    }

    // Legacy backup (<= v43): promote any `spis[*].bmc` into `bmc_target`
    // records for servers that were actually applied by this restore.
    final serverTs = restoredServers[StoreDefaults.defaultLastUpdateTsKey];
    final lifted = <String, Object?>{};
    final liftedTs = <String, Object?>{};
    final liftedServerIds = <String>{};
    for (final entry in restoredServers.entries) {
      if (_isInternalStoreKey(entry.key) || entry.value is! Map) continue;
      final server = entry.value as Map;
      final serverId = (server['id'] as String?) ?? entry.key;
      if (!appliedServerIds.contains(serverId)) continue;
      final bmc = server['bmc'];
      if (bmc is! Map) continue;
      final addr = bmc['addr'];
      if (addr is! String || addr.trim().isEmpty) continue;
      // Reuse an existing linked target id so updating never collides with
      // the unique `server_id` index.
      final targetId =
          Stores.bmcTarget.forServer(serverId)?.id ?? 'bmc_$serverId';
      final rawCredId = bmc['credId'];
      // `_serverWithRestoredIds` already remapped `bmc['credId']` through `credIds`.
      final credId = rawCredId is String ? rawCredId : null;
      liftedServerIds.add(serverId);
      lifted[targetId] = <String, Object?>{
        'id': targetId,
        'name': (server['name'] as String?) ?? addr,
        'addr': addr,
        'credId': ?credId,
        if (bmc['certSha256'] is String) 'certSha256': bmc['certSha256'],
        'serverId': serverId,
        if (server['tags'] is List) 'tags': server['tags'],
      };
      if (serverTs is Map && serverTs[entry.key] != null) {
        liftedTs[targetId] = serverTs[entry.key];
      }
    }
    if (lifted.isEmpty) {
      return (data: null, liftedServerIds: liftedServerIds);
    }
    if (liftedTs.isNotEmpty) {
      lifted[StoreDefaults.defaultLastUpdateTsKey] = liftedTs;
    }
    return (data: lifted, liftedServerIds: liftedServerIds);
  }

  Object? _bmcTargetWithRestoredIds(
    Object? value,
    Map<String, String> serverIds,
    Map<String, String> credIds,
  ) {
    if (value is! Map) return value;
    final map = Map<String, Object?>.from(value);
    final credId = map['credId'];
    if (credId is String && credIds.containsKey(credId)) {
      map['credId'] = credIds[credId];
    }
    final serverId = map['serverId'];
    if (serverId is String && serverIds.containsKey(serverId)) {
      map['serverId'] = serverIds[serverId];
    }
    return map;
  }

  Map<String, Object?> _containerWithRestoredServerIds(
    Map<String, String> serverIds,
  ) => {
    for (final entry in container.entries)
      serverIds[entry.key] ?? entry.key: entry.value,
  };

  Map<String, Object?> _pveWithRestoredServerIds(
    Map<String, String> serverIds,
  ) => {
    for (final entry in pve.entries)
      if (!_isInternalStoreKey(entry.key))
        serverIds[entry.key] ?? entry.key: entry.value,
  };

  /// What restoring [serverId]'s PVE configuration writes: an entry for
  /// `PveStore.restoreOne` (empty removes the row, unreadable is skipped
  /// there), or null to leave the row as it is.
  ///
  /// **A file with a [pve] section** ([carriesPveSection]) is the whole
  /// truth: its entry, or none, which removes the row. That is how removing
  /// PVE on one device reaches the others.
  ///
  /// **A file from an older build** has no section and cannot say "removed"
  /// any other way than it says "never had", so a sync leaves the row alone.
  /// Restoring one ([force]) is the file's state, and at the time it was
  /// written the server had no PVE here. The `custom.pveAddr`/`pvePwd` such a
  /// file may carry are not read.
  Object? _pveToRestore(
    String serverId,
    Map<String, Object?> restoredPve, {
    required bool force,
  }) {
    if (!carriesPveSection) return force ? const <String, Object?>{} : null;
    // A malformed entry is passed on for `PveStore.restoreOne` to skip:
    // read as "none", it would delete the credentials here.
    return restoredPve[serverId] ?? const <String, Object?>{};
  }

  static Map<String, Object?> _remapStoreServerIds(
    Map<String, Object?> raw,
    Map<String, String> serverIds,
  ) {
    if (raw.isEmpty || serverIds.isEmpty) return raw;
    final recordKeys = [
      for (final k in raw.keys)
        if (!_isInternalStoreKey(k)) k,
    ];
    final out = <String, Object?>{};
    for (final entry in raw.entries) {
      if (entry.key == StoreDefaults.defaultLastUpdateTsKey) {
        final ts = _kvTimestamps(entry.value, recordKeys);
        if (ts.isNotEmpty) {
          out[entry.key] = {
            for (final t in ts.entries)
              serverIds[t.key] ?? t.key: t.value,
          };
        } else {
          out[entry.key] = entry.value;
        }
      } else if (_isInternalStoreKey(entry.key)) {
        out[entry.key] = entry.value;
      } else {
        out[serverIds[entry.key] ?? entry.key] = entry.value;
      }
    }
    return out;
  }

  Map<String, Object?> _historyWithRestoredServerIds(
    Map<String, String> serverIds,
  ) {
    final restored = Map<String, Object?>.from(history);
    // This key belonged to the retired recent-server dialog. Older backups
    // may still contain it, but restoring one must not put unused history back
    // into the database after the local migration removed it.
    // TODO: Remove once supported backups can no longer contain this key.
    restored.remove('sshServerHistory');
    final lastPaths = restored['sftpLastPath'];
    if (lastPaths is Map) {
      restored['sftpLastPath'] = {
        for (final entry in lastPaths.entries)
          serverIds['${entry.key}'] ?? '${entry.key}': entry.value,
      };
    }
    // The terminal and file tabs' saved sessions, which a cold start no longer
    // reopens (m037).
    // TODO: Remove once supported backups can no longer contain these keys.
    restored.remove('sshTabs');
    restored.remove('fileTabs');
    return restored;
  }
}

Object? _serverWithRestoredIds(
  Object? value,
  Map<String, String> keyIds,
  Map<String, String> proxyIds,
  Map<String, String> tailscaleIds,
  Map<String, String> credIds,
  Map<String, String> serverIds,
) {
  if (value is! Map) return value;
  final server = Map<String, Object?>.from(value);
  final ssh = server['ssh'];
  if (ssh is Map) {
    server['ssh'] = _sshWithRestoredIds(
      ssh,
      keyIds,
      proxyIds,
      tailscaleIds,
      serverIds,
    );
  } else {
    for (final key in const ['pubKeyId', 'keyId']) {
      final id = server[key];
      if (id is String && keyIds.containsKey(id)) server[key] = keyIds[id];
    }
  }
  final monitorHttp = server['monitorHttp'];
  if (monitorHttp is Map) {
    final restored = Map<String, Object?>.from(monitorHttp);
    final id = restored['tailscaleAccountId'];
    if (id is String && tailscaleIds.containsKey(id)) {
      restored['tailscaleAccountId'] = tailscaleIds[id];
    }
    server['monitorHttp'] = restored;
  }
  final bmc = server['bmc'];
  if (bmc is Map) {
    final restored = Map<String, Object?>.from(bmc);
    final id = restored['credId'];
    if (id is String && credIds.containsKey(id)) {
      restored['credId'] = credIds[id];
    }
    server['bmc'] = restored;
  }
  return server;
}

Map<String, Object?> _sshWithRestoredKeyId(
  Map<Object?, Object?> value,
  Map<String, String> keyIds,
) {
  final ssh = Map<String, Object?>.from(value);
  for (final key in const ['pubKeyId', 'keyId']) {
    final id = ssh[key];
    if (id is String && keyIds.containsKey(id)) ssh[key] = keyIds[id];
  }
  final list = ssh['keyIds'];
  if (list is List) {
    ssh['keyIds'] = [
      for (final id in list) id is String ? keyIds[id] ?? id : id,
    ];
  }
  return ssh;
}

Map<String, Object?> _sshWithRestoredIds(
  Map<Object?, Object?> value,
  Map<String, String> keyIds,
  Map<String, String> proxyIds,
  Map<String, String> tailscaleIds,
  Map<String, String> serverIds,
) {
  final ssh = _sshWithRestoredKeyId(value, keyIds);
  final proxyId = ssh['proxyId'];
  if (proxyId is String) ssh['proxyId'] = proxyIds[proxyId] ?? proxyId;
  final tailscaleAccountId = ssh['tailscaleAccountId'];
  if (tailscaleAccountId is String) {
    ssh['tailscaleAccountId'] =
        tailscaleIds[tailscaleAccountId] ?? tailscaleAccountId;
  }
  final jumpId = ssh['jumpId'];
  if (jumpId is String) ssh['jumpId'] = serverIds[jumpId] ?? jumpId;
  final jumpIds = ssh['jumpIds'];
  if (jumpIds is List) {
    ssh['jumpIds'] = [
      for (final id in jumpIds) id is String ? serverIds[id] ?? id : id,
    ];
  }
  return ssh;
}

Object? _snippetWithRestoredServerIds(
  Object? value,
  Map<String, String> serverIds,
) {
  if (value is! Map) return value;
  final snippet = Map<String, Object?>.from(value);
  final targets = snippet['autoRunOn'];
  if (targets is List) {
    snippet['autoRunOn'] = [
      for (final id in targets) id is String ? serverIds[id] ?? id : id,
    ];
  }
  return snippet;
}

Object? _recordWithRestoredServerId(
  Object? value,
  Map<String, String> serverIds,
) {
  if (value is! Map) return value;
  final record = Map<String, Object?>.from(value);
  final id = record['serverId'];
  if (id is String) record['serverId'] = serverIds[id] ?? id;
  return record;
}

Map<String, Object?> _mergeDataForStore(
  SqliteStore store,
  Map<String, Object?> rows,
) {
  final result = Map<String, Object?>.from(rows)
    ..removeWhere((key, _) => _isLocalOnly(store, key));
  // An older build's stamp on a device-local key would make the merge rewrite
  // this device's own value and take that stamp.
  // TODO: rm once no build that stamps device-local keys is around.
  final ts = result[store.lastUpdateTsKey];
  if (ts != null) {
    result[store.lastUpdateTsKey] = {
      for (final MapEntry(:key, :value) in _kvTimestamps(
        ts,
        result.keys.where((key) => key != store.lastUpdateTsKey),
      ).entries)
        if (!store.isDeviceLocalKey(key)) key: value,
    };
  }

  // Mergeable treats an absent key as a deletion. Keep local-only state in
  // the input until fl_lib can expose an internal-key exclusion policy.
  for (final entry
      in store
          .getAllMap(includeInternalKeys: true)
          .entries
          .where((entry) => _isLocalOnly(store, entry.key))) {
    result[entry.key] = entry.value;
  }
  return result;
}

/// Synchronous equivalent of `Mergeable.mergeStore` for the shared SQLite
/// database. The caller owns the outer transaction and delivers [Set] as
/// notifications only after commit.
Set<String> _mergeSqliteStore(
  SqliteStore store,
  Map<String, Object?> backupData, {
  required bool force,
}) {
  final incomingTimestamps = _kvTimestamps(
    backupData[store.lastUpdateTsKey],
    backupData.keys.where((key) => key != store.lastUpdateTsKey),
  );
  final timestamps = Map<String, int>.from(store.lastUpdateTs ?? const {});
  final current = store.getAllMap(includeInternalKeys: true);
  final currentKeys = current.keys
      .where((key) => key != store.lastUpdateTsKey)
      .toSet();
  final backupKeys = backupData.keys
      .where((key) => key != store.lastUpdateTsKey)
      .toSet();
  final notifications = <String>{};
  var timestampDirty = false;
  var wroteAny = false;

  try {
    for (final key in {...backupKeys, ...currentKeys}) {
      final backupTimestamp = incomingTimestamps[key] ?? 0;
      // A restore the user started is their edit now, stamped by the clock as
      // its log op is: the backup's older time would let the snapshot sync put
      // back what it replaced.
      final at = force ? null : backupTimestamp;
      final currentTimestamp = timestamps[key] ?? 0;
      final backupHasKey = backupKeys.contains(key);
      final currentHasKey = currentKeys.contains(key);

      if (backupHasKey && !currentHasKey) {
        // Nothing here to protect. A key this device does not hold and has no
        // timestamp for was never written and never deleted, so the backup's
        // copy is the only copy — `0 <= 0` used to drop it, which is every entry
        // of every envelope that carries no timestamps.
        if (!force &&
            currentTimestamp > 0 &&
            backupTimestamp <= currentTimestamp) {
          continue;
        }
        final value = backupData[key];
        if (value == null) continue;
        wroteAny = true;
        final stamped = _writeKv(store, key, value, at: at);
        notifications.add(key);
        if (!store.isInternalKey(key)) {
          timestamps[key] = stamped;
          timestampDirty = true;
        }
        continue;
      }

      if (!backupHasKey && currentHasKey) {
        if (!force && backupTimestamp <= currentTimestamp) continue;
        wroteAny = true;
        final stamped = _deleteKv(store, key, at: at);
        notifications.add(key);
        if (!store.isInternalKey(key)) {
          // Preserve the existing merge contract: a deletion keeps the local
          // timestamp entry unless the backup supplied a newer tombstone.
          timestamps[key] =
              stamped > currentTimestamp ? stamped : currentTimestamp;
          timestampDirty = true;
        }
        continue;
      }

      if (!backupHasKey || !currentHasKey) continue;
      if (!force && backupTimestamp <= currentTimestamp) continue;
      final value = backupData[key];
      if (const DeepCollectionEquality().equals(value, current[key])) {
        // The same, edited later there: the later stamp, or the two devices'
        // stamps differ for good and so does every backup they write. On a force
        // restore, stamp as an edit now too so a newer remote edit does not
        // overwrite the restored value on the next sync.
        if (!store.isInternalKey(key)) {
          if (force) {
            timestamps[key] = _recordKv(store, key, null);
            timestampDirty = true;
          } else if (backupTimestamp > currentTimestamp) {
            timestamps[key] = backupTimestamp;
            timestampDirty = true;
          }
        }
        continue;
      }
      wroteAny = true;
      final stamped = value == null
          ? _deleteKv(store, key, at: at)
          : _writeKv(store, key, value, at: at);
      notifications.add(key);
      if (!store.isInternalKey(key)) {
        timestamps[key] = value == null && currentTimestamp > stamped
            ? currentTimestamp
            : stamped;
        timestampDirty = true;
      }
    }

    if (timestampDirty) {
      // The map itself, as `KvStore` writes it: a string holding it read the
      // same but made the next backup differ in shape from the other device's.
      wroteAny = true;
      _writeKv(store, store.lastUpdateTsKey, timestamps);
      notifications.add(store.lastUpdateTsKey);
    }
  } finally {
    // Once for the store, even if a later write throws partway through.
    if (wroteAny) SqliteStore.invalidateAllCaches();
  }
  return notifications;
}

/// Writes [key] as the merge decided; when it is a key that syncs, stamps it
/// too ([at]: the backup's time for it, the clock's when null), as
/// `KvStore.onEdit` would. Answers the stamp's time.
int _writeKv(SqliteStore store, String key, Object value, {int? at}) {
  final encoded = json.encode(BackupV2.toJsonValue(value));
  SqliteDb.instance.execute(
    'INSERT INTO kv (store, key, value, updated_at) VALUES (?, ?, ?, ?) '
    'ON CONFLICT (store, key) DO UPDATE SET '
    'value = excluded.value, updated_at = excluded.updated_at;',
    [store.name, key, encoded, SyncClock.now()],
  );
  return _recordKv(store, key, at);
}

int _deleteKv(SqliteStore store, String key, {int? at}) {
  SqliteDb.instance.execute('DELETE FROM kv WHERE store = ? AND key = ?;', [
    store.name,
    key,
  ]);
  return _recordKv(store, key, at);
}

int _recordKv(SqliteStore store, String key, int? at) {
  final fallback = at ?? SyncClock.now();
  if (!SyncedStores.byName.containsKey(store.name)) return fallback;
  if (store.isInternalKey(key) || store.isDeviceLocalKey(key)) return fallback;
  final h = SyncRecorder.record('kv:${store.name}', key, at: at);
  return h == null ? fallback : SyncRecorder.msOf(h);
}

/// [SyncedStores.byName] excluding settings, which have their own section.
Map<String, SqliteStore> get _syncedStores => {
  for (final MapEntry(:key, :value) in SyncedStores.byName.entries)
    if (key != Stores.setting.name) key: value,
};

bool _covers(Set<SyncCategory> categories, String name) =>
    switch (SyncCategory.of('kv:$name')) {
      null => true,
      final c => categories.contains(c),
    };

bool _lacks(Map<String, Object?> local, Map<String, Object?> remote) {
  const tsKey = StoreDefaults.defaultLastUpdateTsKey;
  Map<String, int> stamps(Map<String, Object?> rows) =>
      _kvTimestamps(rows[tsKey], rows.keys.where((key) => key != tsKey));
  final localStamps = stamps(local);
  final remoteStamps = stamps(remote);

  for (final key in local.keys) {
    if (_isInternalStoreKey(key)) continue;
    final localAt = localStamps[key] ?? 0;
    final remoteAt = remoteStamps[key];
    if (remote.containsKey(key)) {
      if (localAt > (remoteAt ?? 0)) return true;
    } else if (remoteAt == null || localAt > remoteAt) {
      return true;
    }
  }

  // A local tombstone only means `remote` lacks the delete when `remote` still
  // holds the live record with an older stamp; lone tombstones absent on both
  // sides are not adopted by peers and must not trigger ping-pong uploads.
  for (final MapEntry(:key, value: localAt) in localStamps.entries) {
    if (_isInternalStoreKey(key) || local.containsKey(key)) continue;
    if (!remote.containsKey(key)) continue;
    if (localAt > (remoteStamps[key] ?? 0)) return true;
  }

  return false;
}

Future<Map<String, Object?>> _themes(ThemeBlobStore? blobs) async {
  final export = await ThemeBackup.export(blobs: blobs);
  if (export.skipped.isNotEmpty) {
    _loggerV2.warning('Themes without a package to carry: ${export.skipped}');
  }
  return export.entries;
}

Map<String, Object?> _backupStore(SqliteStore store) {
  final rows = store.getAllMap(includeInternalKeys: true);
  rows.removeWhere((key, _) => _isLocalOnly(store, key));
  if (store.lastUpdateTs case final stamps?) {
    final filtered = {
      for (final MapEntry(:key, :value) in stamps.entries)
        if (!store.isInternalKey(key) && !store.isDeviceLocalKey(key))
          key: value,
    };
    if (filtered.isNotEmpty) {
      rows[store.lastUpdateTsKey] = filtered;
    } else {
      rows.remove(store.lastUpdateTsKey);
    }
  }
  return rows;
}

Map<String, int> _kvTimestamps(Object? raw, Iterable<String> recordKeys) {
  Object? decoded = raw;
  if (raw is String) {
    try {
      decoded = json.decode(raw);
    } catch (_) {
      decoded = int.tryParse(raw);
    }
  }
  if (decoded is num) {
    final timestamp = decoded.toInt();
    return {for (final key in recordKeys) key: timestamp};
  }
  if (decoded is! Map) return const {};
  return {
    for (final entry in decoded.entries)
      if (entry.key is String && entry.value is num)
        entry.key as String: (entry.value as num).toInt(),
  };
}

bool _isLocalOnly(SqliteStore store, String key) =>
    (store.isInternalKey(key) && key != store.lastUpdateTsKey) ||
    store.isDeviceLocalKey(key);

bool _isInternalStoreKey(String key) => BackupV2.isInternalStoreKey(key);

void _restoreInto(SqliteStore store, Map<String, Object?> incoming) {
  for (final key in store.keys().difference(incoming.keys.toSet())) {
    if (store.isDeviceLocalKey(key)) continue;
    store.remove(key, updateLastUpdateTsOnRemove: false);
  }
  for (final entry in incoming.entries) {
    if (store.isDeviceLocalKey(entry.key)) continue;
    final value = entry.value;
    if (value == null) {
      store.remove(entry.key, updateLastUpdateTsOnRemove: false);
      continue;
    }
    store.set(entry.key, value, updateLastUpdateTsOnSet: false);
  }
}

Uint8List _encodeBackupArchive(({Object? jsonTree, bool compress}) args) {
  final encoded = utf8.encode(json.encode(args.jsonTree));
  if (!args.compress) return encoded;
  return Uint8List.fromList(gzip.encode(encoded));
}
