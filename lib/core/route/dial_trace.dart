import 'dart:async';
import 'dart:collection';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/services.dart' show ServicesBinding;
import 'package:meta/meta.dart';
import 'package:server_box/core/route/failures.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/route_graph.dart';
import 'package:server_box/data/model/route/server_route.dart';

/// Protocol-level stage at which a hop ran or failed.
enum DialStage {
  config,
  transport,
  verify,
  auth,
}

/// Outcome of a single hop inside a candidate dial attempt.
enum DialHopOutcome {
  ok,
  failed,
  notReached,
}

/// Coarse device network classification captured at dial time.
///
/// Never exposes interface names, SSIDs, or local IP addresses.
enum DialNetworkKind {
  wifi,
  cellular,
  ethernet,
  vpn,
  bluetooth,
  satellite,
  other,
  none,
  unknown,
}

/// Per-hop timing and attribution inside a [DialAttemptTrace].
@immutable
final class DialHopTrace {
  const DialHopTrace({
    required this.position,
    required this.nodeId,
    required this.kind,
    required this.outcome,
    this.transportMs,
    this.verifyMs,
    this.authMs,
    this.failedStage,
    this.failureClass,
    this.error,
  });

  /// Zero-based position from this device outward (`0` is the first hop
  /// leaving the device; the last position is the destination node).
  final int position;

  /// Internal node ID used only for attribution; never emitted verbatim in
  /// exported reports.
  final String nodeId;
  final NodeKind kind;
  final DialHopOutcome outcome;
  final int? transportMs;
  final int? verifyMs;
  final int? authMs;
  final DialStage? failedStage;
  final DialFailureClass? failureClass;

  /// Raw or pre-redacted error text; always passed through
  /// `DialTraceExporter.redactText` before leaving memory.
  final String? error;

  DialHopTrace mapError(String Function(String) transform) => error == null
      ? this
      : DialHopTrace(
          position: position,
          nodeId: nodeId,
          kind: kind,
          outcome: outcome,
          transportMs: transportMs,
          verifyMs: verifyMs,
          authMs: authMs,
          failedStage: failedStage,
          failureClass: failureClass,
          error: transform(error!),
        );
}

/// One candidate route attempt inside a [DialTrace].
@immutable
final class DialAttemptTrace {
  const DialAttemptTrace({
    required this.routeIndex,
    required this.hops,
    required this.durationMs,
    required this.succeeded,
    this.destinationKind,
    this.failureClass,
    this.failingHopPosition,
    this.failingStage,
    this.error,
  });

  final int routeIndex;
  final NodeKind? destinationKind;
  final List<DialHopTrace> hops;
  final int durationMs;
  final bool succeeded;
  final DialFailureClass? failureClass;
  final int? failingHopPosition;
  final DialStage? failingStage;
  final String? error;

  DialAttemptTrace mapErrors(String Function(String) transform) =>
      DialAttemptTrace(
        routeIndex: routeIndex,
        destinationKind: destinationKind,
        hops: List.unmodifiable([
          for (final h in hops) h.mapError(transform),
        ]),
        durationMs: durationMs,
        succeeded: succeeded,
        failureClass: failureClass,
        failingHopPosition: failingHopPosition,
        failingStage: failingStage,
        error: error == null ? null : transform(error!),
      );
}

/// Structured trace of a single `RouteDialer.dial` invocation.
@immutable
final class DialTrace {
  const DialTrace({
    required this.serverId,
    required this.timestamp,
    required this.mode,
    required this.totalDurationMs,
    required this.succeeded,
    required this.networks,
    required this.appVersion,
    required this.platform,
    required this.osVersion,
    required this.attempts,
  });

  final String serverId;
  final DateTime timestamp;
  final DialMode mode;
  final int totalDurationMs;
  final bool succeeded;
  final List<DialNetworkKind> networks;
  final String appVersion;
  final String platform;
  final String osVersion;
  final List<DialAttemptTrace> attempts;

  DialTrace mapText(String Function(String) transform) => DialTrace(
    serverId: serverId,
    timestamp: timestamp,
    mode: mode,
    totalDurationMs: totalDurationMs,
    succeeded: succeeded,
    networks: networks,
    appVersion: appVersion,
    platform: platform,
    osVersion: transform(osVersion),
    attempts: List.unmodifiable([
      for (final a in attempts) a.mapErrors(transform),
    ]),
  );
}

/// Callback invoked by transport dialers when a hop finishes or fails.
typedef HopTraceCallback =
    void Function({
      required String nodeId,
      required NodeKind kind,
      required DialStage stage,
      required int durationMs,
      required bool succeeded,
      DialFailureClass? failureClass,
      Object? error,
    });

/// Mutable per-candidate accumulator owned by one in-flight candidate attempt.
///
/// Copies only lightweight `(id, kind)` metadata so long-lived closures cannot
/// retain [RouteCandidate] credential or account maps.
final class CandidateTraceTracker {
  CandidateTraceTracker({
    required this.routeIndex,
    required RouteCandidate candidate,
  }) : _orderedNodes = [
         for (final n in candidate.chain.reversed) (id: n.id, kind: n.kind),
       ],
       _destinationKind = candidate.destinationOrNull?.kind,
       _started = Stopwatch()..start();

  final int routeIndex;
  final List<({String id, NodeKind kind})> _orderedNodes;
  final NodeKind? _destinationKind;
  Stopwatch _started;
  final Map<String, _HopAccumulator> _byNodeId = {};

  /// Clears accumulated stage timings before re-dialling the same candidate
  /// (for example after unlocking a passphrase-protected key).
  void reset() {
    _byNodeId.clear();
    _started = Stopwatch()..start();
  }

  /// Whether [nodeId] has already recorded a failed stage in this attempt.
  bool hasFailed(String nodeId) =>
      _byNodeId[nodeId]?.outcome == DialHopOutcome.failed;

  _HopAccumulator _accFor(String nodeId, NodeKind kind) => _byNodeId.putIfAbsent(
    nodeId,
    () => _HopAccumulator(nodeId: nodeId, kind: kind),
  );

  void recordStage({
    required String nodeId,
    required NodeKind kind,
    required DialStage stage,
    required int durationMs,
    required bool succeeded,
    DialFailureClass? failureClass,
    Object? error,
  }) {
    final acc = _accFor(nodeId, kind);
    switch (stage) {
      case DialStage.transport:
        acc.transportMs = (acc.transportMs ?? 0) + durationMs;
      case DialStage.verify:
        acc.verifyMs = (acc.verifyMs ?? 0) + durationMs;
      case DialStage.auth:
        acc.authMs = (acc.authMs ?? 0) + durationMs;
      case DialStage.config:
        break;
    }
    if (succeeded) {
      if (acc.outcome != DialHopOutcome.failed) {
        acc.outcome = DialHopOutcome.ok;
      }
    } else {
      acc.outcome = DialHopOutcome.failed;
      acc.failedStage = stage;
      acc.failureClass = failureClass;
      if (error != null) acc.error = _preserveError(error);
    }
  }

  DialAttemptTrace finishSuccess() {
    _started.stop();
    final hops = <DialHopTrace>[];
    for (var i = 0; i < _orderedNodes.length; i++) {
      final node = _orderedNodes[i];
      final acc = _byNodeId[node.id];
      hops.add(
        DialHopTrace(
          position: i,
          nodeId: node.id,
          kind: node.kind,
          outcome: DialHopOutcome.ok,
          transportMs: acc?.transportMs,
          verifyMs: acc?.verifyMs,
          authMs: acc?.authMs,
        ),
      );
    }
    return DialAttemptTrace(
      routeIndex: routeIndex,
      destinationKind: _destinationKind,
      hops: List.unmodifiable(hops),
      durationMs: _started.elapsedMilliseconds,
      succeeded: true,
    );
  }

  DialAttemptTrace finishFailure({
    required String? failingNodeId,
    required DialFailureClass failureClass,
    required Object error,
    DialStage? stage,
  }) {
    _started.stop();
    final rawError = _preserveError(error);
    int? failingPos;
    DialStage? failingStage = stage;

    final isConfigBlocked = stage == DialStage.config;

    if (failingNodeId != null) {
      final idx = _orderedNodes.indexWhere((n) => n.id == failingNodeId);
      if (idx >= 0) failingPos = idx;
    }
    if (!isConfigBlocked) {
      if (failingPos == null) {
        for (var i = 0; i < _orderedNodes.length; i++) {
          final acc = _byNodeId[_orderedNodes[i].id];
          if (acc?.outcome == DialHopOutcome.failed) {
            failingPos = i;
            failingStage ??= acc!.failedStage;
            break;
          }
        }
      }
      if (failingPos == null && _orderedNodes.isNotEmpty) {
        failingPos = _orderedNodes.length - 1;
      }
    }

    final hops = <DialHopTrace>[];
    for (var i = 0; i < _orderedNodes.length; i++) {
      final node = _orderedNodes[i];
      final acc = _byNodeId[node.id];
      final isFailing = failingPos == i;
      final DialHopOutcome outcome;
      if (isFailing) {
        outcome = DialHopOutcome.failed;
        failingStage ??= acc?.failedStage;
      } else if (!isConfigBlocked && failingPos != null && i < failingPos) {
        // Reaching a downstream hop proves every upstream hop succeeded, even
        // when a pooled jump/Tailscale dialer attributed a forwarding error
        // directly to the downstream target node.
        outcome = acc?.outcome == DialHopOutcome.failed
            ? DialHopOutcome.failed
            : DialHopOutcome.ok;
      } else {
        outcome = DialHopOutcome.notReached;
      }
      hops.add(
        DialHopTrace(
          position: i,
          nodeId: node.id,
          kind: node.kind,
          outcome: outcome,
          transportMs: acc?.transportMs,
          verifyMs: acc?.verifyMs,
          authMs: acc?.authMs,
          failedStage: isFailing ? (acc?.failedStage ?? failingStage) : null,
          failureClass: isFailing ? (acc?.failureClass ?? failureClass) : null,
          error: isFailing ? (acc?.error ?? rawError) : null,
        ),
      );
    }

    return DialAttemptTrace(
      routeIndex: routeIndex,
      destinationKind: _destinationKind,
      hops: List.unmodifiable(hops),
      durationMs: _started.elapsedMilliseconds,
      succeeded: false,
      failureClass: failureClass,
      failingHopPosition: failingPos,
      failingStage: failingStage,
      error: rawError,
    );
  }
}

final class _HopAccumulator {
  _HopAccumulator({required this.nodeId, required this.kind});

  final String nodeId;
  final NodeKind kind;
  int? transportMs;
  int? verifyMs;
  int? authMs;
  DialHopOutcome outcome = DialHopOutcome.notReached;
  DialStage? failedStage;
  DialFailureClass? failureClass;
  String? error;
}

/// Bounded in-memory ring buffer of recent [DialTrace] entries.
///
/// Kept in memory only: never written to disk, synced, or uploaded.
final class DialTraceBuffer {
  DialTraceBuffer({
    this.maxPerServer = defaultMaxPerServer,
    this.maxTotal = defaultMaxTotal,
  }) : assert(maxPerServer > 0),
       assert(maxTotal > 0);

  static const defaultMaxPerServer = 10;
  static const defaultMaxTotal = 100;

  static final shared = DialTraceBuffer();

  final int maxPerServer;
  final int maxTotal;

  final ListQueue<DialTrace> _all = ListQueue<DialTrace>();
  final Map<String, ListQueue<DialTrace>> _byServer = {};
  final Map<String, int> _generations = {};
  var _globalGeneration = 0;

  int get length => _all.length;

  /// Monotonic generation bumped by [clear].
  int get globalGeneration => _globalGeneration;

  /// Monotonic generation for [serverId], bumped by [removeServer] so in-flight
  /// dials started before deletion or ID rename cannot restore old traces.
  int generationOf(String serverId) => _generations[serverId] ?? 0;

  void record(
    DialTrace trace, {
    int? expectedGeneration,
    int? expectedGlobalGeneration,
  }) {
    if (expectedGlobalGeneration != null &&
        expectedGlobalGeneration != _globalGeneration) {
      return;
    }
    if (expectedGeneration != null &&
        expectedGeneration != generationOf(trace.serverId)) {
      return;
    }
    final serverQueue = _byServer.putIfAbsent(
      trace.serverId,
      ListQueue<DialTrace>.new,
    );
    serverQueue.addLast(trace);
    _all.addLast(trace);

    while (serverQueue.length > maxPerServer) {
      final evicted = serverQueue.removeFirst();
      _all.remove(evicted);
    }
    while (_all.length > maxTotal) {
      final evicted = _all.removeFirst();
      final q = _byServer[evicted.serverId];
      if (q != null) {
        q.remove(evicted);
        if (q.isEmpty) _byServer.remove(evicted.serverId);
      }
    }
  }

  /// Recent traces for [serverId], newest first.
  List<DialTrace> forServer(String serverId, {int? limit}) {
    if (limit != null && limit <= 0) return const [];
    final q = _byServer[serverId];
    if (q == null || q.isEmpty) return const [];
    final list = q.toList(growable: false).reversed.toList(growable: false);
    if (limit != null && list.length > limit) {
      return List.unmodifiable(list.sublist(0, limit));
    }
    return List.unmodifiable(list);
  }

  DialTrace? latestForServer(String serverId) {
    final q = _byServer[serverId];
    return (q == null || q.isEmpty) ? null : q.last;
  }

  void removeServer(String serverId) {
    _generations[serverId] = generationOf(serverId) + 1;
    final removed = _byServer.remove(serverId);
    if (removed == null || removed.isEmpty) return;
    final set = removed.toSet();
    _all.removeWhere(set.contains);
  }

  void clear() {
    _globalGeneration++;
    _all.clear();
    _byServer.clear();
    _generations.clear();
  }
}

/// Detects the current coarse network types using `connectivity_plus` with a
/// `NetworkInterface.list` fallback when the plugin is unavailable (for example
/// headless tests, worker isolates, or Linux setups without NetworkManager).
abstract final class DialNetworkProbe {
  @visibleForTesting
  static Future<List<ConnectivityResult>> Function()? checkConnectivityOverride;

  @visibleForTesting
  static Future<List<NetworkInterface>> Function()? listInterfacesOverride;

  @visibleForTesting
  static String? operatingSystemOverride;

  static const _cacheTtl = Duration(seconds: 5);
  static List<DialNetworkKind>? _cached;
  static DateTime? _cachedAt;
  static Future<List<DialNetworkKind>>? _inFlight;

  @visibleForTesting
  static DateTime Function()? nowOverride;

  static DateTime _now() => (nowOverride ?? DateTime.now)();

  @visibleForTesting
  static void seedCacheForTesting(
    List<DialNetworkKind> kinds, {
    required DateTime at,
  }) {
    _cached = List.unmodifiable(kinds);
    _cachedAt = at;
  }

  @visibleForTesting
  static void resetCacheForTesting() {
    _cached = null;
    _cachedAt = null;
    _inFlight = null;
    nowOverride = null;
  }

  /// Most recently observed network types when still fresh within [_cacheTtl],
  /// or `[DialNetworkKind.unknown]` once expired.
  static List<DialNetworkKind> get cachedOrUnknown {
    final cached = _cached;
    final at = _cachedAt;
    if (cached != null && at != null && _now().difference(at) < _cacheTtl) {
      return cached;
    }
    return const [DialNetworkKind.unknown];
  }

  static bool get _hasOverrides =>
      checkConnectivityOverride != null || listInterfacesOverride != null;

  static bool get _hasServicesBinding {
    try {
      ServicesBinding.instance;
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<List<DialNetworkKind>> detect() {
    if (!_hasOverrides) {
      final cached = _cached;
      final at = _cachedAt;
      if (cached != null &&
          at != null &&
          _now().difference(at) < _cacheTtl) {
        return Future.value(cached);
      }
      final existing = _inFlight;
      if (existing != null) return existing;
    }

    final future = _detectNow();
    if (!_hasOverrides) {
      _inFlight = future.whenComplete(() => _inFlight = null);
      return _inFlight!;
    }
    return future;
  }

  static Future<List<DialNetworkKind>> _detectNow() async {
    List<DialNetworkKind>? fromPlugin;
    final shouldTryPlugin =
        checkConnectivityOverride != null || _hasServicesBinding;
    if (shouldTryPlugin) {
      try {
        final check =
            checkConnectivityOverride ?? () => Connectivity().checkConnectivity();
        final raw = await check();
        final mapped = _mapConnectivityResults(raw);
        if (mapped.isNotEmpty &&
            !(mapped.length == 1 && mapped.first == DialNetworkKind.other)) {
          fromPlugin = mapped;
        }
      } catch (_) {
        // MissingPluginException in widget tests or D-Bus/NetworkManager
        // absence on Linux — fall back to interface inspection below.
      }
    }

    if (fromPlugin != null) {
      _remember(fromPlugin);
      return fromPlugin;
    }

    try {
      final listIfaces =
          listInterfacesOverride ??
          () => NetworkInterface.list(
            includeLoopback: false,
            includeLinkLocal: false,
          );
      final ifaces = await listIfaces();
      final inferred = inferFromInterfaceNames(
        [for (final i in ifaces) i.name],
        operatingSystem: operatingSystemOverride ?? Platform.operatingSystem,
      );
      if (inferred.isNotEmpty) {
        _remember(inferred);
        return inferred;
      }
    } catch (_) {
      // Interface enumeration unavailable.
    }

    return const [DialNetworkKind.unknown];
  }

  static void _remember(List<DialNetworkKind> kinds) {
    if (_hasOverrides) return;
    _cached = kinds;
    _cachedAt = _now();
  }

  static List<DialNetworkKind> _mapConnectivityResults(
    List<ConnectivityResult> results,
  ) {
    final out = <DialNetworkKind>[];
    void add(DialNetworkKind kind) {
      if (!out.contains(kind)) out.add(kind);
    }

    for (final r in results) {
      switch (r) {
        case ConnectivityResult.wifi:
          add(DialNetworkKind.wifi);
        case ConnectivityResult.mobile:
          add(DialNetworkKind.cellular);
        case ConnectivityResult.ethernet:
          add(DialNetworkKind.ethernet);
        case ConnectivityResult.vpn:
          add(DialNetworkKind.vpn);
        case ConnectivityResult.bluetooth:
          add(DialNetworkKind.bluetooth);
        case ConnectivityResult.satellite:
          add(DialNetworkKind.satellite);
        case ConnectivityResult.other:
          add(DialNetworkKind.other);
        case ConnectivityResult.none:
          add(DialNetworkKind.none);
      }
    }
    return List.unmodifiable(out);
  }

  @visibleForTesting
  static List<DialNetworkKind> inferFromInterfaceNames(
    Iterable<String> names, {
    required String operatingSystem,
  }) {
    final out = <DialNetworkKind>[];
    void add(DialNetworkKind kind) {
      if (!out.contains(kind)) out.add(kind);
    }

    for (final raw in names) {
      final name = raw.toLowerCase();
      if (_isVpnInterface(name)) {
        add(DialNetworkKind.vpn);
      } else if (_isCellularInterface(name)) {
        add(DialNetworkKind.cellular);
      } else if (_isWifiInterface(name, operatingSystem: operatingSystem)) {
        add(DialNetworkKind.wifi);
      } else if (_isEthernetInterface(name)) {
        add(DialNetworkKind.ethernet);
      }
    }
    return List.unmodifiable(out);
  }

  static bool _isVpnInterface(String name) =>
      name.startsWith('tun') ||
      name.startsWith('utun') ||
      name.startsWith('tap') ||
      name.startsWith('wg') ||
      name.startsWith('tailscale') ||
      name.startsWith('ppp') ||
      name.startsWith('ipsec') ||
      name.startsWith('zt');

  static bool _isCellularInterface(String name) =>
      name.startsWith('rmnet') ||
      name.startsWith('ccmni') ||
      name.startsWith('pdp_ip') ||
      name.startsWith('wwan') ||
      name.startsWith('wwp') ||
      name.startsWith('cell');

  static bool _isWifiInterface(
    String name, {
    required String operatingSystem,
  }) {
    if (name.startsWith('wlan') ||
        name.startsWith('wlp') ||
        name.startsWith('wlo') ||
        name.startsWith('wifi') ||
        name.startsWith('wi-fi') ||
        name.startsWith('ath')) {
      return true;
    }
    // On iOS, `en0` is Wi-Fi; on macOS/Linux/Windows `en*` can be Ethernet.
    if (operatingSystem == 'ios' && name == 'en0') return true;
    return false;
  }

  static bool _isEthernetInterface(String name) =>
      name.startsWith('eth') ||
      name.startsWith('enp') ||
      name.startsWith('eno') ||
      name.startsWith('ens') ||
      name.startsWith('enx') ||
      name.startsWith('em') ||
      name.startsWith('ethernet');
}

/// Preserves newlines and enough length for PEM blocks / JWTs to match intact
/// during redaction; final single-line compaction and truncation happen *after*
/// redaction in `DialTraceExporter`.
///
/// Never throws even if [error]'s `toString()` throws, so trace recording can
/// never disrupt route failover.
String _preserveError(Object error) {
  final String raw;
  try {
    raw = error.toString().trim();
  } catch (_) {
    return '<unprintable ${error.runtimeType}>';
  }
  const maxRaw = 4096;
  return raw.length <= maxRaw ? raw : raw.substring(0, maxRaw);
}
