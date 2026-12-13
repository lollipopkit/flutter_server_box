import 'package:flutter/foundation.dart' show listEquals;
import 'package:server_box/core/monitor/exec.dart';
import 'package:server_box/core/monitor/http.dart';
import 'package:server_box/core/route/connection.dart';
import 'package:server_box/core/route/route_dial_service.dart';
import 'package:server_box/data/model/server/monitor/monitor_capabilities.dart';
import 'package:server_box/data/model/server/monitor/monitor_metrics.dart';
import 'package:server_box/data/model/server/monitor/monitor_metrics_mapper.dart';
import 'package:server_box/data/model/server/server.dart';
import 'package:server_box/data/model/server/server_exec.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/status/status_history.dart';
import 'package:server_box/data/provider/server/data_source.dart';

/// Reads status from a `monitor` agent's HTTP API over a pooled
/// [RouteMonitorLease] (#2107).
///
/// Transport failover is orchestrated by `ServerNotifier._refreshStatus`; this
/// data source reports monitor failures directly to its caller.
class MonitorHttpDataSource implements ServerDataSource {
  MonitorHttpDataSource.fromRouteLease(
    this._routeLease, {
    required this.spi,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final Spi spi;
  final RouteMonitorLease _routeLease;
  final DateTime Function() _clock;
  int? _lastMetricsTimeMs;
  MonitorHttpClient get _client => _routeLease.client;

  /// Route connection metadata for the active pooled lease.
  MonitorConnection get routeConnection => _routeLease.connection;

  RouteMonitorLease get routeLease => _routeLease;

  /// Whether this source's underlying route lease is still live and matches
  /// [other]'s current Monitor route configuration.
  bool matches(Spi other) {
    if (!_routeLease.isAlive) return false;
    if (_routeLease.configDigest != RouteDialService.monitorConfigDigest(other)) {
      return false;
    }
    return listEquals(spi.routes, other.routes);
  }

  /// Runs commands through the agent, on the session the status poll already
  /// authenticated — so the process list does not log in again per command.
  late final CommandExec exec = MonitorExec(
    _client,
    onError: _onTransportError,
  );

  void _onTransportError(Object error) {
    if (RouteDialService.isMonitorTransportError(error)) {
      _routeLease.invalidate();
    }
  }

  Future<T> _guardTransport<T>(Future<T> Function() run) async {
    try {
      return await run();
    } catch (e) {
      _onTransportError(e);
      rethrow;
    }
  }

  /// What the agent says it allows, and what it runs on.
  ///
  /// Reuses the capabilities snapshot already fetched when the pooled route
  /// connection was dialed so the first poll does not issue a duplicate request.
  Future<MonitorCapabilities> capabilities() {
    if (_routeLease.connection.takeInitialCapabilities(
          maxAge: const Duration(seconds: 30),
        )
        case final caps?) {
      return Future.value(caps);
    }
    return _guardTransport(_client.capabilities);
  }

  /// How long the last [fetchStatus] spent on its request, in milliseconds.
  ///
  /// The request and nothing else. What follows it here — the mapping and the
  /// history append — is Dart on the isolate drawing frames, and counting it
  /// as a network reading reports a fast agent on a fast network as a slow
  /// one. Null until the first call, and describes the last one.
  int? get lastRequestMs => _lastRequestMs;
  int? _lastRequestMs;

  @override
  Future<ServerStatus> fetchStatus(ServerStatus into) async {
    final request = Stopwatch()..start();
    final metrics = await _guardTransport(_client.metrics);
    request.stop();
    _lastRequestMs = request.elapsedMilliseconds;
    final status = applyMonitorMetrics(into, metrics);
    final now = _clock();
    final sampleMs = _epochMs(metrics.timestamp);
    // Advance [lastSampleAt] whenever the agent produced a new reading (even on
    // poll #1 while counter deltas are still pending and history is only seeded
    // with older buckets, or when the remote clock lags this device). Repeating
    // the exact same parsed agent timestamp leaves [lastSampleAt] unchanged so
    // a frozen collector still turns stale after [serverStaleAfter]; unparseable
    // or absent timestamps fall back to receipt time, matching `recordSample`.
    if (sampleMs == null ||
        sampleMs != _lastMetricsTimeMs ||
        status.lastSampleAt == null) {
      if (sampleMs != null) _lastMetricsTimeMs = sampleMs;
      status.lastSampleAt = now;
    }
    // Cumulative-counter rates (`netSpeed`, `diskIO`) have no delta on the
    // first poll of a fresh status; recording that baseline-only poll into
    // `history` leaves an artificial 1-sample null break right after seeded
    // agent history.
    final awaitingCounterBaseline =
        (metrics.diskio.isNotEmpty &&
            status.diskIO.now.isNotEmpty &&
            !status.diskIO.hasWindow) ||
        (status.netSpeed.now.isNotEmpty && !status.netSpeed.hasWindow);
    if (!awaitingCounterBaseline) {
      status.recordSample(
        // The agent's own sampling instant, not now(): it refreshes its metrics
        // once per collection cycle and the app polls faster than that, so
        // stamping receipt time would turn repeats into distinct points
        timeMs: sampleMs ?? now.millisecondsSinceEpoch,
      );
    }
    return status;
  }

  @override
  Future<List<StatusHistorySample>> fetchHistory({
    int minutes = 60,
    int maxPoints = StatusHistory.capacity,
    DateTime? from,
    DateTime? to,
  }) async {
    final points = await _guardTransport(
      () => _client.history(
        minutes: minutes,
        maxPoints: maxPoints,
        from: from,
        to: to,
      ),
    );
    return [
      for (final p in points)
        StatusHistorySample(
          timeMs: _epochMs(p.timestamp) ?? 0,
          cpu: p.cpu,
          mem: p.memory,
          swap: p.swap,
          disk: p.disk,
          netRx: p.netRxSpeed,
          netTx: p.netTxSpeed,
          diskRead: p.diskioReadSpeed,
          diskWrite: p.diskioWriteSpeed,
          gpu: _busiestGpuUsage(p.gpus),
          temp: p.temperature,
          battery: p.batteryPercent,
          temps: p.temps.isEmpty
              ? null
              : {for (final t in p.temps) t.device: t.celsius},
          netRxs: p.ifaces.isEmpty
              ? null
              : {for (final i in p.ifaces) i.name: i.rxBytesPerSec},
          netTxs: p.ifaces.isEmpty
              ? null
              : {for (final i in p.ifaces) i.name: i.txBytesPerSec},
          mounts: p.mounts.isEmpty
              ? null
              : [
                  for (final m in p.mounts)
                    (mount: m.mount, used: m.used, total: m.total),
                ],
          gpus: p.gpus.isEmpty
              ? null
              : [
                  for (final g in p.gpus)
                    (
                      id: g.id,
                      name: g.name,
                      usagePercent: g.usagePercent,
                      memoryUsed: g.memoryUsed,
                      memoryTotal: g.memoryTotal,
                    ),
                ],
        ),
    ];
  }

  static double? _busiestGpuUsage(List<MonitorHistoryGpu> gpus) {
    double? top;
    for (final g in gpus) {
      final u = g.usagePercent;
      if (u != null && (top == null || u > top)) {
        top = u;
      }
    }
    return top;
  }

  @override
  void close() {
    _routeLease.release();
  }

  static int? _epochMs(String iso) =>
      DateTime.tryParse(iso)?.millisecondsSinceEpoch;
}
