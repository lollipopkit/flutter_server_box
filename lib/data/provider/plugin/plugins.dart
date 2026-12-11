import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/plugin/plugin_dev_server.dart';
import 'package:server_box/core/plugin/plugin_hooks.dart';
import 'package:server_box/core/plugin/plugin_service.dart';
import 'package:server_box/core/plugin/plugin_web_preview.dart';
import 'package:server_box/src/rust/api/plugin.dart' as ffi;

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

/// Value-equal projection of enabled plugins exporting `ui.card`, so
/// `ServerDetailPage` only rebuilds when server-card plugins actually change.
final class ServerCardPlugins {
  final List<ffi.PluginInfo> items;

  const ServerCardPlugins([this.items = const []]);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ServerCardPlugins && listEquals(items, other.items);

  @override
  int get hashCode => Object.hashAll(items);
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
    // Subscribe BEFORE listing so no lifecycle event between list() and
    // subscribe() can be missed, and start draining only after build() returns.
    final cursor = await svc.subscribeEvents();
    if (_disposed) {
      cursor.close();
      cursor.dispose();
      return const PluginsState();
    }
    _cursor = cursor;
    final initial = await svc.list(locale: _locale);
    if (!_disposed) {
      scheduleMicrotask(() => _listenEvents(svc, cursor));
    }
    return PluginsState(plugins: initial);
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
          case ffi.PluginWatchEvent_Installed() ||
              ffi.PluginWatchEvent_Reloaded() ||
              ffi.PluginWatchEvent_PermissionsChanged() ||
              ffi.PluginWatchEvent_Toggled() ||
              ffi.PluginWatchEvent_Removed():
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
    if (!_disposed) await _reloadList(svc);
  }

  Future<void> remove(String id) async {
    final svc = ref.read(pluginServiceProvider);
    await svc.remove(id);
    if (!_disposed) await _reloadList(svc);
  }
}
