import 'dart:async';

import 'package:fl_lib/fl_lib.dart' show Loggers;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/plugin/plugin_backup.dart';
import 'package:server_box/core/plugin/plugin_bundled.dart';
import 'package:server_box/core/plugin/plugin_dev_server.dart';
import 'package:server_box/core/plugin/plugin_hooks.dart';
import 'package:server_box/core/plugin/plugin_metrics.dart';
import 'package:server_box/core/plugin/plugin_service.dart';
import 'package:server_box/core/plugin/plugin_web_preview.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/store/setting.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/src/rust/api/plugin.dart' as ffi;

/// Increments the persisted open count for [pluginId] so the plugin picker
/// sheet's "Frequent" sort adapts to actual usage.
void recordPluginUsage(String pluginId) {
  if (pluginId.isEmpty || !getIt.isRegistered<SettingStore>()) return;
  try {
    final prop = Stores.setting.pluginUsageCounts;
    final next = Map<String, int>.from(prop.fetch());
    next[pluginId] = (next[pluginId] ?? 0) + 1;
    prop.put(next);
  } catch (e, s) {
    Loggers.app.warning('Record plugin usage failed', e, s);
  }
}

/// Appends any unseen [pluginIds] to `pluginInstallOrder` while preserving the
/// order of previously recorded IDs and deduplicating any legacy duplicates.
void syncPluginInstallOrder(Iterable<String> pluginIds) {
  if (!getIt.isRegistered<SettingStore>()) return;
  try {
    final prop = Stores.setting.pluginInstallOrder;
    final current = prop.fetch();
    final seen = <String>{};
    final next = <String>[];
    var changed = false;
    for (final id in current) {
      if (id.isNotEmpty && seen.add(id)) {
        next.add(id);
      } else {
        changed = true;
      }
    }
    for (final id in pluginIds) {
      if (id.isNotEmpty && seen.add(id)) {
        next.add(id);
        changed = true;
      }
    }
    if (changed) {
      prop.put(next);
    }
  } catch (e, s) {
    Loggers.app.warning('Sync plugin install order failed', e, s);
  }
}

/// Removes persisted install-order and usage-count records for an uninstalled
/// plugin.
void clearPluginTracking(String pluginId) {
  if (pluginId.isEmpty || !getIt.isRegistered<SettingStore>()) return;
  try {
    final orderProp = Stores.setting.pluginInstallOrder;
    final order = orderProp.fetch();
    if (order.contains(pluginId)) {
      orderProp.put([
        for (final id in order)
          if (id != pluginId) id,
      ]);
    }
    final usageProp = Stores.setting.pluginUsageCounts;
    final usage = usageProp.fetch();
    if (usage.containsKey(pluginId)) {
      final next = Map<String, int>.from(usage)..remove(pluginId);
      usageProp.put(next);
    }
  } catch (e, s) {
    Loggers.app.warning('Clear plugin tracking failed', e, s);
  }
}

/// Singleton [PluginService] exposed via Riverpod so tests can override it.
final pluginServiceProvider = Provider<PluginService>((ref) {
  final svc = PluginService();
  ref.onDispose(svc.dispose);
  return svc;
});

/// Container-scoped lifecycle hook dispatcher tied to the host container.
final pluginHookDispatcherProvider = Provider<PluginHookDispatcher>((ref) {
  final dispatcher = PluginHookDispatcher();
  ref.onDispose(dispatcher.dispose);
  return dispatcher;
});

/// Ephemeral LAN/loopback dev hot-reload server for mobile plugin iteration.
final pluginDevServerProvider = Provider<PluginDevServer>((ref) {
  final server = PluginDevServer();
  ref.onDispose(server.dispose);
  return server;
});

/// Ephemeral loopback server for opening legacy `ui/index.html` web bundles.
final pluginWebPreviewProvider = Provider<PluginWebPreviewServer>((ref) {
  final server = PluginWebPreviewServer();
  ref.onDispose(server.stop);
  return server;
});

bool _pluginInfoListEquals(List<ffi.PluginInfo> a, List<ffi.PluginInfo> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    final x = a[i];
    final y = b[i];
    if (x.id != y.id ||
        x.version != y.version ||
        x.title != y.title ||
        x.glyph != y.glyph ||
        x.tone != y.tone ||
        x.generation != y.generation ||
        x.enabled != y.enabled ||
        x.isDev != y.isDev ||
        x.hasNativeUi != y.hasNativeUi ||
        x.hasServerCard != y.hasServerCard ||
        x.hasProbes != y.hasProbes ||
        x.hasHooks != y.hasHooks ||
        x.hasWebUi != y.hasWebUi ||
        x.cardSlot != y.cardSlot ||
        !listEquals(x.os, y.os) ||
        !listEquals(x.subscribedHooks, y.subscribedHooks) ||
        !listEquals(x.approvedPermissions, y.approvedPermissions) ||
        !listEquals(x.pendingPermissions, y.pendingPermissions) ||
        !_pluginMethodsEquals(x.methods, y.methods)) {
      return false;
    }
  }
  return true;
}

bool _pluginMethodsEquals(
  List<ffi.PluginMethodInfo> a,
  List<ffi.PluginMethodInfo> b,
) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i].kind != b[i].kind ||
        a[i].name != b[i].name ||
        !listEquals(a[i].params, b[i].params)) {
      return false;
    }
  }
  return true;
}

int _pluginInfoListHash(List<ffi.PluginInfo> list) => Object.hashAll(
  list.map(
    (p) => Object.hash(
      p.id,
      p.version,
      p.title,
      p.glyph,
      p.tone,
      p.generation,
      p.enabled,
      p.isDev,
      p.hasNativeUi,
      p.hasServerCard,
      p.hasProbes,
      p.hasHooks,
      p.hasWebUi,
      p.cardSlot,
      Object.hashAll(p.os),
      Object.hashAll(p.subscribedHooks),
      Object.hashAll(p.approvedPermissions),
      Object.hashAll(p.pendingPermissions),
      Object.hashAll(
        p.methods.map((m) => Object.hash(m.kind, m.name, Object.hashAll(m.params))),
      ),
    ),
  ),
);

/// Mirrors Rust `TargetOs::from_str_lossy` (crates/sbm_app_runtime/src/lib.rs).
String _targetOsFamily(String raw) => switch (raw.trim().toLowerCase()) {
  'linux' => 'linux',
  'darwin' || 'macos' => 'darwin',
  'windows' => 'windows',
  'freebsd' => 'freebsd',
  _ => 'other',
};

/// Mirrors Rust `TargetOs::matches_str` so UI filtering agrees with the
/// probe and background schedulers.
@visibleForTesting
bool pluginOsMatches(List<String> declared, String targetOs) {
  if (declared.isEmpty) return true;
  final families = {for (final d in declared) _targetOsFamily(d)};
  if (targetOs.trim().toLowerCase() == 'bsd') {
    return families.contains('freebsd') || families.contains('other');
  }
  return families.contains(_targetOsFamily(targetOs));
}

/// Named host detail-card slots a plugin's `ui.card` can blend into.
enum PluginHostSlot {
  compute,
  storage,
  network,
  hardware,
  system;

  static PluginHostSlot? tryParse(String? raw) => switch (raw?.trim()) {
    'compute' => PluginHostSlot.compute,
    'storage' => PluginHostSlot.storage,
    'network' => PluginHostSlot.network,
    'hardware' => PluginHostSlot.hardware,
    'system' => PluginHostSlot.system,
    _ => null,
  };
}

/// How a plugin's `ui.card` is rendered on the server detail page.
enum PluginCardPlacement {
  /// Embedded inside the declared host card without an outer card border.
  inline,

  /// Rendered as a standalone server-detail card.
  card,

  /// Omitted from the server detail page (still reachable from tools/plugins).
  hidden;

  static PluginCardPlacement? tryParse(String? raw) => switch (raw?.trim()) {
    'inline' => PluginCardPlacement.inline,
    'card' => PluginCardPlacement.card,
    'hidden' => PluginCardPlacement.hidden,
    _ => null,
  };
}

/// Persisted per-plugin card placement overrides (`pluginId -> placement`).
class PluginCardPlacementsNotifier extends Notifier<Map<String, String>> {
  bool _writing = false;

  static Map<String, String> _read() {
    try {
      return Map<String, String>.unmodifiable(
        Stores.setting.pluginCardPlacements.fetch(),
      );
    } catch (_) {
      return const {};
    }
  }

  @override
  Map<String, String> build() {
    try {
      final listenable = Stores.setting.pluginCardPlacements.listenable();
      void onChanged() {
        if (_writing || !ref.mounted) return;
        state = _read();
      }

      listenable.addListener(onChanged);
      ref.onDispose(() => listenable.removeListener(onChanged));
    } catch (_) {
      // Tests without an initialized SettingStore keep in-memory state only.
    }
    return _read();
  }

  void setPlacement(String pluginId, PluginCardPlacement? placement) {
    final next = Map<String, String>.from(state);
    if (placement == null) {
      next.remove(pluginId);
    } else {
      next[pluginId] = placement.name;
    }
    state = Map<String, String>.unmodifiable(next);
    _writing = true;
    try {
      Stores.setting.pluginCardPlacements.put(next);
      PluginBackup.touchUpdatedAt();
    } catch (_) {
      // Tests without an initialized SettingStore keep in-memory state only.
    } finally {
      _writing = false;
    }
  }
}

final pluginCardPlacementsProvider =
    NotifierProvider<PluginCardPlacementsNotifier, Map<String, String>>(
      PluginCardPlacementsNotifier.new,
    );

extension PluginInfoX on ffi.PluginInfo {
  /// Host detail card slot declared by this plugin's manifest, or `null` when
  /// it defaults to a standalone card.
  PluginHostSlot? get declaredHostSlot => PluginHostSlot.tryParse(cardSlot);

  /// Effective detail-page placement combining user [overrides] with manifest
  /// `cardSlot`.
  PluginCardPlacement effectiveCardPlacement(Map<String, String> overrides) {
    final override = PluginCardPlacement.tryParse(overrides[id]);
    if (override != null) {
      if (override == PluginCardPlacement.inline && declaredHostSlot == null) {
        return PluginCardPlacement.card;
      }
      return override;
    }
    return declaredHostSlot != null
        ? PluginCardPlacement.inline
        : PluginCardPlacement.card;
  }

  /// Whether this plugin supports [targetOs] (when declared in manifest `os`)
  /// and the server's shell capability (when it requires `process` or `root`).
  bool supportsServer({
    String? targetOs,
    required bool hasShellAccess,
  }) {
    final needsShell =
        permissions.contains('process') || permissions.contains('root');
    if (needsShell && !hasShellAccess) return false;
    if (targetOs == null || targetOs.isEmpty) return true;
    return pluginOsMatches(os, targetOs);
  }
}

/// Value-equal projection of enabled plugins exporting `ui.card`, so
/// `ServerDetailPage` only rebuilds when server-card plugins actually change.
final class ServerCardPlugins {
  final List<ffi.PluginInfo> items;

  const ServerCardPlugins([this.items = const []]);

  List<ffi.PluginInfo> forServer({
    String? targetOs,
    required bool hasShellAccess,
  }) => [
    for (final p in items)
      if (p.supportsServer(
        targetOs: targetOs,
        hasShellAccess: hasShellAccess,
      ))
        p,
  ];

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ServerCardPlugins && _pluginInfoListEquals(items, other.items);

  @override
  int get hashCode => _pluginInfoListHash(items);
}

/// Value-equal projection of enabled plugins exposing an interactive UI
/// (`sbm:app/ui.spec` or `ui/index.html`) for server quick-action bars.
final class RunnableUiPlugins {
  final List<ffi.PluginInfo> items;

  const RunnableUiPlugins([this.items = const []]);

  List<ffi.PluginInfo> forServer({
    String? targetOs,
    required bool hasShellAccess,
  }) => [
    for (final p in items)
      if (p.supportsServer(
        targetOs: targetOs,
        hasShellAccess: hasShellAccess,
      ))
        p,
  ];

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RunnableUiPlugins && _pluginInfoListEquals(items, other.items);

  @override
  int get hashCode => _pluginInfoListHash(items);
}

/// Immutable snapshot of installed/mounted plugins and the latest reload status.
final class PluginsState {
  final List<ffi.PluginInfo> plugins;
  final String? lastReloadError;
  final String? lastReloadPluginId;

  const PluginsState({
    this.plugins = const [],
    this.lastReloadError,
    this.lastReloadPluginId,
  });

  ServerCardPlugins get serverCards => ServerCardPlugins([
    for (final p in plugins)
      if (p.enabled && p.hasServerCard) p,
  ]);

  RunnableUiPlugins get runnableUi => RunnableUiPlugins([
    for (final p in plugins)
      if (p.enabled && (p.hasNativeUi || p.hasWebUi)) p,
  ]);

  ffi.PluginInfo? byId(String id) {
    for (final p in plugins) {
      if (p.id == id) return p;
    }
    return null;
  }

  PluginsState copyWith({
    List<ffi.PluginInfo>? plugins,
    String? lastReloadError,
    String? lastReloadPluginId,
    bool clearReloadError = false,
  }) => PluginsState(
    plugins: plugins ?? this.plugins,
    lastReloadError:
        clearReloadError ? null : (lastReloadError ?? this.lastReloadError),
    lastReloadPluginId: clearReloadError
        ? null
        : (lastReloadPluginId ?? this.lastReloadPluginId),
  );
}

final pluginsProvider = AsyncNotifierProvider<PluginsNotifier, PluginsState>(
  PluginsNotifier.new,
);

/// Manages the lifecycle of loaded plugins and reacts to live hot-reload events
/// emitted by Rust's `PluginManager`.
class PluginsNotifier extends AsyncNotifier<PluginsState> {
  bool _disposed = false;
  ffi.PluginEventCursor? _cursor;
  int _refreshSeq = 0;

  String get _locale => l10n.localeName;

  @override
  Future<PluginsState> build() async {
    _disposed = false;
    ref.onDispose(() {
      _disposed = true;
      final cursor = _cursor;
      _cursor = null;
      // Wake any blocked `nextEvent()` in Rust before dropping the handle.
      cursor?.close();
      cursor?.dispose();
    });

    final svc = ref.read(pluginServiceProvider);
    await svc.init();
    if (_disposed) {
      return const PluginsState();
    }
    unawaited(
      svc
          .pruneServerStores(() {
            if (_disposed) return null;
            try {
              return ref.read(serversProvider).servers.keys;
            } catch (_) {
              return null;
            }
          })
          .catchError(
            (Object e, StackTrace s) =>
                Loggers.app.warning('Prune orphan plugin stores', e, s),
          ),
    );
    // Subscribe BEFORE listing or background bundled seeding so no lifecycle
    // event is missed and the UI displays the Plugins trigger as soon as the
    // first plugin is ready.
    final cursor = await svc.subscribeEvents();
    if (_disposed) {
      cursor.close();
      cursor.dispose();
      return const PluginsState();
    }
    _cursor = cursor;
    final initial = await svc.list(locale: _locale);
    if (!_disposed) {
      _syncCanonicalInstallOrder(initial);
      ref.read(pluginMetricsRevisionsProvider.notifier).syncAllFromBackend();
      final locale = _locale;
      scheduleMicrotask(() {
        if (_disposed) return;
        unawaited(_listenEvents(svc, cursor));
        unawaited(
          svc.ensureBundledPlugins(locale: locale).catchError((
            Object e,
            StackTrace s,
          ) {
            Loggers.app.warning('Seed bundled plugins', e, s);
          }),
        );
      });
    }
    return PluginsState(plugins: initial);
  }

  void _syncCanonicalInstallOrder(List<ffi.PluginInfo> plugins) {
    final ids = {for (final p in plugins) p.id};
    syncPluginInstallOrder([
      for (final b in kBundledPlugins)
        if (ids.contains(b.id)) b.id,
      for (final p in plugins) p.id,
    ]);
  }

  Future<void> _listenEvents(
    PluginService svc,
    ffi.PluginEventCursor cursor,
  ) async {
    try {
      while (!_disposed) {
        final ev = await cursor.nextEvent();
        if (ev == null || _disposed) break;
        switch (ev) {
          case ffi.PluginWatchEvent_ReloadFailed(:final id, :final reason):
            if (_disposed) break;
            final cur = state.asData?.value ?? const PluginsState();
            state = AsyncData(
              cur.copyWith(lastReloadPluginId: id, lastReloadError: reason),
            );
          case ffi.PluginWatchEvent_Removed(:final id):
            clearPluginTracking(id);
            ref
                .read(pluginMetricsRevisionsProvider.notifier)
                .syncAllFromBackend();
            await _reloadList(svc, clearReloadError: true);
          case ffi.PluginWatchEvent_Installed():
            ref
                .read(pluginMetricsRevisionsProvider.notifier)
                .syncAllFromBackend();
            await _reloadList(svc, clearReloadError: true);
          case ffi.PluginWatchEvent_Reloaded() ||
              ffi.PluginWatchEvent_PermissionsChanged() ||
              ffi.PluginWatchEvent_Toggled():
            ref
                .read(pluginMetricsRevisionsProvider.notifier)
                .syncAllFromBackend();
            await _reloadList(svc, clearReloadError: true);
        }
      }
    } catch (_) {
      // Event stream exits cleanly on dispose or runtime shutdown.
    }
  }

  Future<void> _reloadList(
    PluginService svc, {
    bool clearReloadError = false,
  }) async {
    final seq = ++_refreshSeq;
    final list = await svc.list(locale: _locale);
    if (_disposed || seq != _refreshSeq) return;
    _syncCanonicalInstallOrder(list);
    final cur = state.asData?.value ?? const PluginsState();
    state = AsyncData(
      cur.copyWith(plugins: list, clearReloadError: clearReloadError),
    );
  }

  Future<void> refresh() async {
    final svc = ref.read(pluginServiceProvider);
    await svc.init();
    if (_disposed) return;
    await _reloadList(svc);
  }

  Future<ffi.PluginPreview> inspectFsba(List<int> bytes) async {
    final svc = ref.read(pluginServiceProvider);
    await svc.init();
    return svc.inspectFsba(bytes, locale: _locale);
  }

  Future<ffi.PluginPreview> inspectDevDir(String dir) async {
    final svc = ref.read(pluginServiceProvider);
    await svc.init();
    return svc.inspectDevDir(dir, locale: _locale);
  }

  Future<ffi.PluginInfo> installFsba(
    List<int> bytes, {
    required bool approvePermissions,
    List<String>? reviewedPermissions,
  }) async {
    final svc = ref.read(pluginServiceProvider);
    await svc.init();
    final info = await svc.installFsba(
      bytes,
      locale: _locale,
      approvePermissions: approvePermissions,
      reviewedPermissions: reviewedPermissions,
    );
    syncPluginInstallOrder([info.id]);
    if (!_disposed) await _reloadList(svc, clearReloadError: true);
    return info;
  }

  Future<ffi.PluginInfo> mountDevDir(
    String dir, {
    required bool approvePermissions,
    List<String>? reviewedPermissions,
  }) async {
    final svc = ref.read(pluginServiceProvider);
    await svc.init();
    final info = await svc.mountDevDir(
      dir,
      locale: _locale,
      approvePermissions: approvePermissions,
      reviewedPermissions: reviewedPermissions,
    );
    syncPluginInstallOrder([info.id]);
    if (!_disposed) await _reloadList(svc, clearReloadError: true);
    return info;
  }

  Future<ffi.PluginInfo> reloadPlugin(String id) async {
    final svc = ref.read(pluginServiceProvider);
    final info = await svc.reload(id, locale: _locale);
    if (!_disposed) await _reloadList(svc, clearReloadError: true);
    return info;
  }

  Future<ffi.PluginInfo> approvePermissions(
    String id, {
    List<String>? expectedPermissions,
  }) async {
    final svc = ref.read(pluginServiceProvider);
    final info = await svc.approvePermissions(
      id,
      locale: _locale,
      expectedPermissions: expectedPermissions,
    );
    if (!_disposed) await _reloadList(svc);
    return info;
  }

  Future<void> setEnabled(String id, {required bool enabled}) async {
    final svc = ref.read(pluginServiceProvider);
    await svc.setEnabled(id, enabled: enabled);
    if (!enabled) {
      ref.read(pluginMetricsRevisionsProvider.notifier).syncAllFromBackend();
    }
    if (!_disposed) await _reloadList(svc);
  }

  Future<void> remove(String id) async {
    final svc = ref.read(pluginServiceProvider);
    await svc.remove(id);
    clearPluginTracking(id);
    ref.read(pluginMetricsRevisionsProvider.notifier).syncAllFromBackend();
    if (!_disposed) await _reloadList(svc);
  }
}
