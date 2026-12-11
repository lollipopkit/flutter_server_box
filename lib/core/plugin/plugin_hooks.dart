import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';
import 'package:server_box/data/provider/plugin/plugins.dart';
import 'package:server_box/src/rust/api/plugin.dart' as ffi;

/// Container-scoped dispatcher coordinating throttled, deduplicated lifecycle
/// hook dispatch from host server events to enabled plugins without eagerly
/// initializing the Wasmtime runtime when no plugins are loaded.
final class PluginHookDispatcher {
  static const _statusMinInterval = Duration(seconds: 10);
  static const _maxTrackedServers = 512;
  static final _log = Logger('PluginHooks');

  final Map<String, DateTime> _lastStatusAt = {};
  final Set<String> _inFlight = {};
  bool _disposed = false;

  /// Dispatches `onServerConnected` (on state transition into `finished`) and
  /// throttled `onServerStatus` hooks concurrently to enabled plugins.
  Future<void> onServerRefreshed({
    required ProviderContainer container,
    required String serverId,
    required bool justConnected,
    required String transport,
  }) async {
    if (_disposed) return;
    final PluginsState? state;
    try {
      // Avoid bootstrapping the Wasmtime runtime if pluginsProvider has never
      // been initialized or no enabled plugins exist.
      if (!container.read(pluginsProvider.exists)) return;
      state = container.read(pluginsProvider).asData?.value;
    } on StateError {
      return;
    }
    if (state == null || state.plugins.isEmpty) return;

    final args = <String, Object?>{
      'serverId': serverId,
      'transport': transport,
    };
    final tasks = <Future<void>>[];

    if (justConnected && _hasHookSubscriber(state.plugins, 'onServerConnected')) {
      tasks.add(
        _dispatchOnce(
          container: container,
          serverId: serverId,
          hookName: 'onServerConnected',
          args: args,
        ),
      );
    }

    if (_hasHookSubscriber(state.plugins, 'onServerStatus')) {
      final now = DateTime.now();
      final last = _lastStatusAt[serverId];
      final key = 'onServerStatus::$serverId';
      if (!_inFlight.contains(key) &&
          (last == null || now.difference(last) >= _statusMinInterval)) {
        _pruneStatusTimestamps(now);
        _lastStatusAt[serverId] = now;
        tasks.add(
          _dispatchOnce(
            container: container,
            serverId: serverId,
            hookName: 'onServerStatus',
            args: args,
          ),
        );
      }
    }

    if (tasks.isNotEmpty) {
      await Future.wait(tasks);
    }
  }

  void _pruneStatusTimestamps(DateTime now) {
    if (_lastStatusAt.length < _maxTrackedServers) return;
    _lastStatusAt.removeWhere(
      (_, ts) => now.difference(ts) >= _statusMinInterval * 6,
    );
    while (_lastStatusAt.length >= _maxTrackedServers) {
      _lastStatusAt.remove(_lastStatusAt.keys.first);
    }
  }

  static bool _hasHookSubscriber(
    List<ffi.PluginInfo> plugins,
    String hookName,
  ) {
    for (final p in plugins) {
      if (!p.enabled) continue;
      for (final m in p.methods) {
        if (m.kind == ffi.PluginExportKind.hook && m.name == hookName) {
          return true;
        }
      }
    }
    return false;
  }

  Future<void> _dispatchOnce({
    required ProviderContainer container,
    required String serverId,
    required String hookName,
    required Map<String, Object?> args,
  }) async {
    if (_disposed) return;
    final key = '$hookName::$serverId';
    if (!_inFlight.add(key)) return;
    try {
      final svc = container.read(pluginServiceProvider);
      await svc.dispatchHook(
        container: container,
        hookName: hookName,
        args: args,
        serverId: serverId,
      );
    } on StateError {
      // Container was disposed while the hook was running.
    } catch (e, s) {
      _log.warning('hook $hookName for $serverId failed: $e', e, s);
    } finally {
      _inFlight.remove(key);
    }
  }

  void dispose() {
    _disposed = true;
    _lastStatusAt.clear();
    _inFlight.clear();
  }
}
