import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:logging/logging.dart';
import 'package:server_box/core/plugin/plugin_bundled.dart';
import 'package:server_box/core/plugin/plugin_service.dart';
import 'package:server_box/core/plugin/plugin_store.dart';
import 'package:server_box/data/store/setting.dart';
import 'package:server_box/data/store/stores.dart';

final _log = Logger('PluginBackup');

/// Result returned when restoring a [BackupV2.plugins] section.
final class PluginRestoreReport {
  final List<String> missingPlugins;
  final List<String> appliedEnabled;

  const PluginRestoreReport({
    this.missingPlugins = const [],
    this.appliedEnabled = const [],
  });
}

/// Encrypted backup and cross-device sync codec for plugin metadata, card
/// placement, custom catalog URL, and non-sensitive [PluginStore] KV data.
///
/// Security boundary: `approvedPermissions` (especially `process` / `root`),
/// dev mount paths, and `.wasm` binaries are never exported or auto-granted.
abstract final class PluginBackup {
  static const schemaVersion = 1;
  static const _validPlacements = {'inline', 'card', 'hidden'};
  static const legacyCatalogUrlKey = 'plugin_custom_catalog_url';
  static PluginService? _attachedService;

  static void attachService(PluginService service) {
    _attachedService = service;
  }

  static void detachService(PluginService service) {
    if (identical(_attachedService, service)) {
      _attachedService = null;
    }
  }

  static void touchUpdatedAt() {
    if (!getIt.isRegistered<SettingStore>()) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    final prev = Stores.setting.pluginStateUpdatedAtMs.fetch();
    Stores.setting.pluginStateUpdatedAtMs.put(now > prev ? now : prev + 1);
  }

  static bool lacksLocal(Map<String, Object?> remote) {
    if (!getIt.isRegistered<SettingStore>()) return false;
    final localAt = Stores.setting.pluginStateUpdatedAtMs.fetch();
    final remoteAt = remote['updatedAtMs'];
    if (localAt <= 0) return false;
    if (remoteAt is! int) return true;
    return localAt > remoteAt;
  }

  static Directory get _defaultRoot => Directory('${Paths.doc}/plugins');

  /// Normalizes a user-supplied custom catalog URL; returns `null` for empty
  /// or non-HTTP(S) values.
  static String? normalizeCatalogUrl(String? raw) {
    final trimmed = raw?.trim() ?? '';
    if (trimmed.isEmpty) return null;
    final uri = Uri.tryParse(trimmed);
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty) {
      return null;
    }
    return trimmed;
  }

  /// Exports plugin metadata and non-sensitive store entries from disk and
  /// `Stores.setting`.
  static Future<Map<String, Object?>> exportSnapshot({
    Directory? rootDir,
    PluginService? service,
  }) async {
    final dir = rootDir ?? _defaultRoot;
    final store = PluginStore(dir);
    final tracker = BundledPluginTracker(dir.path);
    final activeService = service ?? _attachedService;

    String? customCatalogUrl;
    var updatedAtMs = 0;
    Map<String, String> cardPlacements = const {};
    if (getIt.isRegistered<SettingStore>()) {
      customCatalogUrl = normalizeCatalogUrl(
        Stores.setting.pluginCustomCatalogUrl.fetch(),
      );
      updatedAtMs = Stores.setting.pluginStateUpdatedAtMs.fetch();
      cardPlacements = Map<String, String>.from(
        Stores.setting.pluginCardPlacements.fetch(),
      );
    }

    final dismissed = (await tracker.loadDismissed()).toList()..sort();
    final installed = <Map<String, Object?>>[];
    if (activeService != null) {
      try {
        final list = await activeService.list();
        for (final p in list) {
          if (p.isDev) continue;
          installed.add({
            'id': p.id,
            'version': p.version,
            'enabled': p.enabled,
            if (p.signer != null) 'signer': p.signer,
          });
        }
        installed.sort(
          (a, b) => (a['id'] as String).compareTo(b['id'] as String),
        );
      } catch (e, s) {
        _log.warning('Failed to list plugins for backup', e, s);
      }
    }

    final storeData = await store.exportSnapshot();
    return {
      'schema': schemaVersion,
      'updatedAtMs': updatedAtMs,
      'customCatalogUrl': customCatalogUrl ?? '',
      if (cardPlacements.isNotEmpty) 'cardPlacements': cardPlacements,
      if (dismissed.isNotEmpty) 'dismissed': dismissed,
      if (installed.isNotEmpty) 'installed': installed,
      if (storeData.isNotEmpty) 'store': storeData,
    };
  }

  /// Restores a previously exported snapshot into local stores and existing
  /// installed plugins without touching permissions or auto-installing code.
  static Future<PluginRestoreReport> restoreSnapshot(
    Map<String, Object?> raw, {
    bool force = false,
    Directory? rootDir,
    PluginService? service,
  }) async {
    if (raw.isEmpty) return const PluginRestoreReport();
    final dir = rootDir ?? _defaultRoot;
    final store = PluginStore(dir);
    final tracker = BundledPluginTracker(dir.path);
    final activeService = service ?? _attachedService;
    // TODO: remove legacy `lk.*` alias remapping once old backups are retired.
    String canonicalId(String id) => kLegacyBundledPluginAliases[id] ?? id;

    if (getIt.isRegistered<SettingStore>()) {
      if (raw.containsKey('customCatalogUrl')) {
        final rawUrl = raw['customCatalogUrl'];
        if (rawUrl is String) {
          final url = normalizeCatalogUrl(rawUrl);
          Stores.setting.pluginCustomCatalogUrl.put(url ?? '');
          try {
            await PrefStore.shared.remove(legacyCatalogUrlKey);
          } catch (_) {
            // PrefStore may be uninitialized in isolated tests.
          }
        }
      } else if (force) {
        Stores.setting.pluginCustomCatalogUrl.put('');
        try {
          await PrefStore.shared.remove(legacyCatalogUrlKey);
        } catch (_) {
          // PrefStore may be uninitialized in isolated tests.
        }
      }
      final rawPlacements = raw['cardPlacements'];
      if (rawPlacements is Map) {
        final merged = force
            ? <String, String>{}
            : Map<String, String>.from(
                Stores.setting.pluginCardPlacements.fetch(),
              );
        final legacyEntries = <String, String>{};
        for (final entry in rawPlacements.entries) {
          final k = entry.key?.toString() ?? '';
          final v = entry.value?.toString().trim() ?? '';
          if (k.isEmpty || !_validPlacements.contains(v)) continue;
          final target = canonicalId(k);
          if (target == k) {
            merged[k] = v;
          } else {
            legacyEntries[target] = v;
          }
        }
        for (final e in legacyEntries.entries) {
          merged.putIfAbsent(e.key, () => e.value);
        }
        Stores.setting.pluginCardPlacements.put(merged);
      }
    }

    final rawDismissed = raw['dismissed'];
    if (rawDismissed is List) {
      for (final item in rawDismissed) {
        if (item is String && item.isNotEmpty) {
          await tracker.markDismissed(canonicalId(item));
        }
      }
    }

    final rawStore = raw['store'];
    if (rawStore is Map) {
      final remapped = <String, Object?>{};
      final legacyStore = <String, Object?>{};
      for (final entry in rawStore.entries) {
        if (entry.key is! String) continue;
        final k = entry.key as String;
        final target = canonicalId(k);
        if (target == k) {
          remapped[k] = entry.value;
        } else {
          legacyStore[target] = entry.value;
        }
      }
      for (final entry in legacyStore.entries) {
        remapped.putIfAbsent(entry.key, () => entry.value);
      }
      await store.importSnapshot(remapped, force: force);
    }

    final missing = <String>[];
    final appliedEnabled = <String>[];
    final rawInstalled = raw['installed'];
    if (rawInstalled is List && activeService != null) {
      try {
        final localById = {for (final p in await activeService.list()) p.id: p};
        for (final item in rawInstalled) {
          if (item is! Map) continue;
          final rawId = item['id'];
          final enabled = item['enabled'];
          if (rawId is! String || rawId.isEmpty) continue;
          final id = canonicalId(rawId);
          final local = localById[id];
          if (local == null) {
            missing.add(id);
            continue;
          }
          if (enabled is bool && local.enabled != enabled && !local.isDev) {
            await activeService.setEnabled(
              id,
              enabled: enabled,
              touchBackup: false,
            );
            appliedEnabled.add(id);
          }
        }
      } catch (e, s) {
        _log.warning('Failed to apply restored plugin enabled states', e, s);
      }
    }

    final remoteAt = raw['updatedAtMs'];
    if (remoteAt is int && getIt.isRegistered<SettingStore>()) {
      final prev = Stores.setting.pluginStateUpdatedAtMs.fetch();
      if (remoteAt > prev) {
        Stores.setting.pluginStateUpdatedAtMs.put(remoteAt);
      }
    }

    if (missing.isNotEmpty) {
      _log.info('Plugins missing on this device after restore: $missing');
    }
    return PluginRestoreReport(
      missingPlugins: missing,
      appliedEnabled: appliedEnabled,
    );
  }
}
