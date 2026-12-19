import 'dart:async';
import 'dart:io';

import 'package:fl_lib/fl_lib.dart' hide Provider;
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:server_box/core/cloudflare/errors.dart';
import 'package:server_box/core/route/route_dial_service.dart';
import 'package:server_box/core/utils/refresh_interval.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/server/server.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/lifecycle.dart';
import 'package:server_box/data/provider/server/refresh_scheduler.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/provider/server/try_limiter.dart';
import 'package:server_box/data/store/cloudflare_token.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/data/terminal/session_manager.dart';

/// Multi-server connection orchestration: refresh scheduling, auto-refresh
/// timer, bulk connect, and disconnect.
///
/// Layered above `serversProvider` (inventory) and `serverProvider` (per-server
/// state) so the server provider graph remains strictly acyclic.
final class ServerConnections {
  ServerConnections(this._ref);

  static const _maxConcurrentRefreshes = 4;

  /// What [checkNetworkChange] reads the device's interfaces with.
  @visibleForTesting
  static Future<List<NetworkInterface>> Function() listInterfaces = () =>
      NetworkInterface.list(includeLoopback: false, includeLinkLocal: false);

  final Ref _ref;
  int _autoRefreshGeneration = 0;
  Timer? _autoRefreshTimer;
  ServerRefreshScheduler? _refreshScheduler;
  String? _lastNetworkFingerprint;
  Future<bool>? _checkingNetwork;
  var _disposed = false;

  /// Disconnects per server, counted: a connect that awaited the network
  /// probe yields to a disconnect issued meanwhile.
  final _disconnects = <String, int>{};

  int _disconnectsOf(String id) =>
      (_disconnects[id] ?? 0) +
      _ref.read(serversProvider.notifier).manualDisconnectGeneration(id);

  ServerRefreshScheduler get _refreshes =>
      _refreshScheduler ??= ServerRefreshScheduler(
        maxConcurrent: _maxConcurrentRefreshes,
        refresh: (serverId) =>
            _ref.read(serverProvider(serverId).notifier).refresh(),
      );

  /// If [spi] is specified, refreshes only that server interactively.
  /// If [onlyFailed] is true, refreshes only failed servers.
  /// If [shouldContinue] is supplied and returns false after the network probe,
  /// the sweep is skipped.
  Future<void> refresh({
    Spi? spi,
    bool onlyFailed = false,
    bool Function()? shouldContinue,
  }) async {
    if (spi != null) {
      final disconnects = _disconnectsOf(spi.id);
      await checkNetworkChange();
      if (_disposed ||
          (shouldContinue != null && !shouldContinue()) ||
          disconnects != _disconnectsOf(spi.id) ||
          !_ref.read(serversProvider).servers.containsKey(spi.id)) {
        return;
      }
      _ref.read(serversProvider.notifier).clearManualDisconnected(spi.id);
      TryLimiter.reset(spi.id);
      final serverNotifier = _ref.read(serverProvider(spi.id).notifier);
      await serverNotifier.refresh(interactive: true);
      return;
    }
    // Before the snapshot: a poll must not start on routes a detected change
    // is about to retire.
    await checkNetworkChange();
    if (_disposed || (shouldContinue != null && !shouldContinue())) return;
    final serversState = _ref.read(serversProvider);
    final serversToRefresh = <MapEntry<String, Spi>>[];
    final idsToResetLimiter = <String>[];

    for (final entry in serversState.servers.entries) {
      final serverId = entry.key;
      final item = entry.value;

      if (serversState.manualDisconnectedIds.contains(serverId)) continue;

      final serverState = _ref.read(serverProvider(serverId));

      final error = serverState.status.err;
      if (error is SSHErr &&
          (error.type == SSHErrType.interactiveAuth ||
              error.type == SSHErrType.passwordChangeRequired) &&
          !_cloudflareTokenSavedSince(error)) {
        continue;
      }

      if (onlyFailed) {
        if (serverState.conn != ServerConn.failed) {
          continue;
        }
        idsToResetLimiter.add(serverId);
      }

      if (serverState.conn == ServerConn.disconnected && !item.autoConnect) {
        continue;
      }

      serversToRefresh.add(entry);
    }

    for (final id in idsToResetLimiter) {
      TryLimiter.reset(id);
    }

    await _refreshEach(serversToRefresh.map((e) => e.key).toList());
  }

  /// Whether [error] waits for a Cloudflare Access sign-in that one made
  /// since (for another server behind the same app, say): a poll, which
  /// never opens a browser, may now get through.
  static bool _cloudflareTokenSavedSince(SSHErr error) {
    final revision = CloudflareAccessErr.loginRequiredIn(error)?.tokenRevision;
    return revision != null &&
        getIt.isRegistered<CloudflareTokenStore>() &&
        Stores.cloudflareToken.revision != revision;
  }

  /// Connects every server, including manually disconnected and non-autoConnect
  /// ones, non-interactively.
  Future<void> connectAll() async {
    final disconnects = {
      for (final id in _ref.read(serversProvider).servers.keys)
        id: _disconnectsOf(id),
    };
    await checkNetworkChange();
    if (_disposed) return;
    // A server disconnected while the probe ran stays disconnected; one
    // added meanwhile is connected too.
    final ids = [
      for (final id in _ref.read(serversProvider).servers.keys)
        if ((disconnects[id] ?? 0) == _disconnectsOf(id)) id,
    ];
    if (ids.isEmpty) return;
    final servers = _ref.read(serversProvider.notifier);
    for (final id in ids) {
      servers.clearManualDisconnected(id);
      TryLimiter.reset(id);
    }
    await _refreshEach(ids);
  }

  ServerRefreshLane _laneFor(String id) {
    final conn = _ref.read(serverProvider(id)).conn;
    return conn == ServerConn.finished
        ? ServerRefreshLane.fast
        : ServerRefreshLane.dial;
  }

  Future<void> _refreshEach(List<String> ids) =>
      _refreshes.refresh(ids, laneOf: _laneFor);

  Future<void> startAutoRefresh() async {
    stopAutoRefresh();
    final rawDuration = Stores.setting.serverStatusUpdateInterval.fetch();
    final duration = normalizeServerStatusRefreshSeconds(rawDuration);
    if (duration == null) {
      return;
    }
    if (duration != rawDuration) {
      Loggers.app.warning(
        'Invalid duration: $rawDuration, use default $duration',
      );
    }
    final generation = ++_autoRefreshGeneration;
    void schedule() {
      if (generation != _autoRefreshGeneration) return;
      _autoRefreshTimer = Timer(Duration(seconds: duration), () {
        if (generation != _autoRefreshGeneration) return;
        // Schedule the next tick immediately instead of awaiting the slowest
        // server in this sweep: `ServerRefreshScheduler` coalesces in-flight
        // offline dials per server while letting healthy connected servers keep
        // polling on cadence without going stale.
        schedule();
        unawaited(
          refresh(
            shouldContinue: () => generation == _autoRefreshGeneration,
          ).catchError((Object e, StackTrace s) {
            Loggers.app.warning('Auto refresh failed', e, s);
          }),
        );
      });
    }

    schedule();
  }

  void stopAutoRefresh() {
    _autoRefreshGeneration++;
    _autoRefreshTimer?.cancel();
    _autoRefreshTimer = null;
  }

  void closeServer({String? id}) {
    if (id == null) {
      final ids = _ref.read(serversProvider).servers.keys.toList();
      for (final serverId in ids) {
        closeOneServer(serverId);
      }
      return;
    }
    closeOneServer(id);
  }

  void closeOneServer(String id) {
    _disconnects[id] = (_disconnects[id] ?? 0) + 1;
    final sessionId = TermSessionManager.statusSessionId(id);
    final spi = _ref.read(serversProvider).servers[id];
    if (spi == null) {
      TermSessionManager.remove(sessionId);
      Loggers.app.warning('Server with id $id not found');
      return;
    }

    _ref.read(serverProvider(id).notifier).closeConnection();
    _ref.read(serversProvider.notifier).markManualDisconnected(id);
    TermSessionManager.remove(sessionId);
  }

  /// Probes the device's active non-loopback network interfaces and triggers
  /// [onNetworkChanged] whenever the interface/address set changes (for
  /// example Wi-Fi <-> cellular or VPN switch). Concurrent callers share one
  /// probe.
  ///
  /// The first call records the initial baseline without dropping active
  /// routes. Returns true when a change was detected.
  Future<bool> checkNetworkChange() {
    if (_disposed) return Future.value(false);
    return _checkingNetwork ??= _probeNetwork().whenComplete(
      () => _checkingNetwork = null,
    );
  }

  Future<bool> _probeNetwork() async {
    final List<NetworkInterface> ifaces;
    try {
      ifaces = await listInterfaces();
    } catch (_) {
      return false;
    }
    if (_disposed) return false;
    final fp = ({
      for (final iface in ifaces)
        for (final addr in iface.addresses) '${iface.name}=${_networkOf(addr)}',
    }.toList()..sort()).join('|');
    final prev = _lastNetworkFingerprint;
    _lastNetworkFingerprint = fp;
    if (prev == null || prev == fp) return false;
    onNetworkChanged();
    return true;
  }

  /// The network [addr] says this device is on: an IPv4 address, or an IPv6
  /// address's /64 prefix — temporary (privacy) addresses rotate within it
  /// without the network changing.
  static String _networkOf(InternetAddress addr) {
    if (addr.type != InternetAddressType.IPv6) return addr.address;
    final raw = addr.rawAddress;
    return [
      for (var i = 0; i < 8; i += 2)
        ((raw[i] << 8) | raw[i + 1]).toRadixString(16),
    ].join(':');
  }

  /// Drops active-route stickiness, primary cooldown, and pooled route
  /// connections on every server when device network connectivity changes so
  /// the next dial plans from the top of `Spi.routes` (#2107).
  void onNetworkChanged() {
    if (_disposed) return;
    RouteDialService.onNetworkChanged();
    final ids = _ref.read(serversProvider).servers.keys.toList();
    for (final id in ids) {
      _ref.read(serverProvider(id).notifier).onNetworkChanged();
    }
  }

  void _dispose() {
    _disposed = true;
    stopAutoRefresh();
  }
}

final serverConnectionsProvider = Provider<ServerConnections>((ref) {
  final connections = ServerConnections(ref);
  final unregister = ref
      .read(serverLifecycleProvider)
      .onRefresh(connections.refresh);
  ref.onDispose(() {
    unregister();
    connections._dispose();
  });
  return connections;
});
