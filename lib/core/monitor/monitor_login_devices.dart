import 'dart:async';
import 'dart:convert';

import 'package:fl_lib/fl_lib.dart';
import 'package:meta/meta.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/monitor/agent_endpoint.dart';
import 'package:server_box/data/store/node.dart';
import 'package:server_box/data/store/stores.dart';

/// Per `(MonitorNode.id, normalized endpoint)` (or legacy normalized endpoint
/// when no node id is known), the device token its last sign-in gave this app.
///
/// Sent with every later sign-in, it keeps this device out of the agent's
/// account-wide login throttle, so failed attempts from elsewhere cannot lock
/// it out (`monitor/src/api/ratelimit.rs`). It signs nothing in on its own,
/// but it is a credential of sorts, so it lives in the Keychain/Keystore
/// rather than in the synced database: it belongs to this device.
///
/// Keyed by `(MonitorNode.id, normalized endpoint)` (#2107):
/// - different URLs of one server keep separate device tokens;
/// - one shared `MonitorNode` used by several servers shares one sign-in and
///   one device token;
/// - editing a `MonitorNode`'s URL or deleting the node drops its entries and
///   bumps its generation so an in-flight sign-in to the old URL stores nothing.
abstract final class MonitorLoginDevices {
  static const _key = 'monitorLoginDevices';
  static const _nodeKeyPrefix = 'node:';
  static final _signingZoneKey = Object();

  static Map<String, String>? _cache;
  static Future<Map<String, String>>? _loading;
  static Future<void> _writes = Future.value();
  static var _upgraded = false;

  /// How long a sign-in waits for another to the same agent.
  static const _waitForOther = Duration(seconds: 3);

  /// The sign-in running per key, so concurrent callers share one registration.
  static final _signingIn = <String, Completer<void>>{};

  /// Monotonic per-node generation bumped synchronously whenever a
  /// `MonitorNode`'s URL changes or the node is deleted.
  static final _nodeGenerations = <String, int>{};

  /// Where the map is kept. Tests replace it; the platform store is not there.
  @visibleForTesting
  static DeviceTokenStore store = const _SecureDeviceTokenStore();

  @visibleForTesting
  static void resetForTest() {
    _cache = null;
    _loading = null;
    _upgraded = false;
    _signingIn.clear();
    _nodeGenerations.clear();
  }

  /// Current mutation generation for [nodeId] (incremented on URL edit/delete).
  static int generationOf(String nodeId) => _nodeGenerations[nodeId] ?? 0;

  static String _storageKey(String? nodeId, String addr) {
    final normalized = normalizeAgentEndpoint(addr);
    if (nodeId == null || nodeId.isEmpty) return normalized;
    return '$_nodeKeyPrefix${nodeId.length}:$nodeId:$normalized';
  }

  static (String nodeId, String endpoint)? _parseNodeKey(String key) {
    if (!key.startsWith(_nodeKeyPrefix)) return null;
    final lenEnd = key.indexOf(':', _nodeKeyPrefix.length);
    if (lenEnd <= _nodeKeyPrefix.length) return null;
    final idLen = int.tryParse(key.substring(_nodeKeyPrefix.length, lenEnd));
    if (idLen == null || idLen < 0) return null;
    final sep = lenEnd + 1 + idLen;
    if (sep >= key.length || key.codeUnitAt(sep) != 0x3A /* : */) return null;
    return (key.substring(lenEnd + 1, sep), key.substring(sep + 1));
  }

  static Future<Map<String, String>> _all({bool autoUpgrade = true}) async {
    var cached = _cache;
    if (cached == null) {
      final loading = _loading ??= () async {
        Map<String, String> loaded;
        try {
          loaded = await store.read() ?? {};
        } catch (e, s) {
          Loggers.app.warning('Read monitor device tokens', e, s);
          loaded = {};
        }
        return _cache ??= loaded;
      }();
      try {
        cached = await loading;
      } finally {
        if (identical(_loading, loading)) _loading = null;
      }
    }
    if (autoUpgrade && !_upgraded && getIt.isRegistered<NodeStore>()) {
      _upgraded = true;
      final hasLegacy = cached.keys.any((k) => !k.startsWith(_nodeKeyPrefix));
      if (hasLegacy) {
        final monitorNodes = Stores.node
            .fetch()
            .whereType<MonitorNode>()
            .toList();
        if (monitorNodes.isNotEmpty) {
          _applyUpgrade(cached, monitorNodes);
        }
      }
    }
    return cached;
  }

  static bool _applyUpgrade(
    Map<String, String> all,
    Iterable<MonitorNode> nodes,
  ) {
    final byEndpoint = <String, List<String>>{};
    for (final node in nodes) {
      final ep = normalizeAgentEndpoint(node.url.toString());
      if (ep.isEmpty) continue;
      (byEndpoint[ep] ??= []).add(node.id);
    }
    if (byEndpoint.isEmpty) return false;

    final toRemove = <String>[];
    final toAdd = <String, String>{};
    for (final entry in all.entries) {
      if (entry.key.startsWith(_nodeKeyPrefix)) continue;
      final normalized = normalizeAgentEndpoint(entry.key);
      final nodeIds = byEndpoint[normalized];
      if (nodeIds == null || nodeIds.isEmpty) continue;
      for (final nodeId in nodeIds) {
        final targetKey = _storageKey(nodeId, normalized);
        if (!all.containsKey(targetKey)) {
          toAdd[targetKey] = entry.value;
        }
      }
      toRemove.add(entry.key);
    }
    if (toRemove.isEmpty && toAdd.isEmpty) return false;
    for (final k in toRemove) {
      all.remove(k);
    }
    all.addAll(toAdd);
    unawaited(_persist(all));
    return true;
  }

  /// Maps legacy endpoint-only entries to every [MonitorNode] in [nodes] whose
  /// normalized URL matches, removing migrated legacy keys.
  static Future<void> upgradeFromNodes(Iterable<MonitorNode> nodes) async {
    final all = await _all(autoUpgrade: false);
    if (_applyUpgrade(all, nodes)) {
      await _writes;
    }
  }

  static Future<void> _persist(Map<String, String> all) {
    final snapshot = Map<String, String>.of(all);
    _writes = _writes.then((_) async {
      try {
        await store.write(snapshot);
      } catch (e, s) {
        Loggers.app.warning('Write monitor device tokens', e, s);
      }
    });
    return _writes;
  }

  /// Runs [signIn] with this device's token for `(nodeId, addr)` (null for
  /// none yet), one at a time while there is none.
  ///
  /// The clients a server has (its status, the Monitor tab, its web apps)
  /// sign in together at launch, and before the first one has kept the token
  /// the agent hands out, every one of them would arrive without it and be
  /// listed as a device of its own. Once there is a token there is nothing to
  /// wait for. [abandoned] completes when the caller gives up (its client is
  /// disposed): a sign-in nobody waits for any more must not hold the next.
  static Future<T> signingIn<T>(
    String addr,
    Future<T> Function(String? device) signIn, {
    String? nodeId,
    Future<void>? abandoned,
  }) async {
    final startGen = nodeId == null ? null : generationOf(nodeId);
    Future<T> runSignIn(String? device) {
      if (nodeId == null) return signIn(device);
      return runZoned(
        () => signIn(device),
        zoneValues: {_signingZoneKey: (nodeId, startGen!)},
      );
    }

    if (await of(addr, nodeId: nodeId) case final device?) {
      return runSignIn(device);
    }
    final key = _storageKey(nodeId, addr);
    final before = _signingIn[key]?.future;
    final done = Completer<void>();
    _signingIn[key] = done;
    void release() {
      if (!done.isCompleted) done.complete();
      if (identical(_signingIn[key], done)) _signingIn.remove(key);
    }

    unawaited(abandoned?.then((_) => release()));
    try {
      // Not for ever: one hanging on an agent that does not answer would hold
      // every other client of it for as long as its timeouts, a fire-and-
      // forget one with nobody to dispose it longest. Past this the worst is
      // one more device listed.
      await before?.timeout(_waitForOther, onTimeout: () {});
      return await runSignIn(await of(addr, nodeId: nodeId));
    } finally {
      release();
    }
  }

  /// The token `(nodeId, addr)`'s agent gave this device, if any.
  static Future<String?> of(String addr, {String? nodeId}) async {
    final expectedGen =
        (nodeId != null && nodeId.isNotEmpty) ? generationOf(nodeId) : null;
    final all = await _all();
    final key = _storageKey(nodeId, addr);
    if (all[key] case final found?) return found;
    if (nodeId != null && nodeId.isNotEmpty) {
      // Skip legacy copy if `dropForNode(nodeId)` bumped the generation while
      // awaiting `_all()`, consistent with `remember`'s stale-write guard.
      if (expectedGen != null && generationOf(nodeId) != expectedGen) {
        return null;
      }
      final legacyKey = normalizeAgentEndpoint(addr);
      if (all[legacyKey] case final legacyToken?) {
        all[key] = legacyToken;
        unawaited(_persist(all));
        return legacyToken;
      }
    }
    return null;
  }

  /// Keeps [device], the token `(nodeId, addr)`'s agent just gave this device.
  ///
  /// When [nodeId] is set and its generation changed since the sign-in began
  /// (either via [expectedGeneration] or captured by [signingIn]), the stale
  /// response is ignored and nothing is stored.
  static Future<void> remember(
    String addr,
    String device, {
    String? nodeId,
    int? expectedGeneration,
  }) async {
    int? expected;
    if (nodeId != null && nodeId.isNotEmpty) {
      expected = expectedGeneration;
      if (expected == null) {
        final zoneCtx = Zone.current[_signingZoneKey];
        if (zoneCtx is (String, int) && zoneCtx.$1 == nodeId) {
          expected = zoneCtx.$2;
        }
      }
      if (expected != null && generationOf(nodeId) != expected) {
        return;
      }
    }
    final all = await _all();
    // Re-check after awaiting `_all()` in case `dropForNode(nodeId)` ran
    // while reading from storage.
    if (nodeId != null &&
        nodeId.isNotEmpty &&
        expected != null &&
        generationOf(nodeId) != expected) {
      return;
    }
    all[_storageKey(nodeId, addr)] = device;
    await _persist(all);
  }

  /// Drops stored device tokens for [nodeId] (all of them, or those not
  /// matching [keepEndpoint]) and bumps its generation synchronously so any
  /// in-flight sign-in to an older URL stores nothing when it completes.
  ///
  /// When [oldEndpoint] is supplied and a legacy endpoint-only entry still
  /// exists (before any sign-in ran upgrade), removes that legacy entry once
  /// no other stored `MonitorNode` points at [oldEndpoint].
  static Future<void> dropForNode(
    String nodeId, {
    String? keepEndpoint,
    String? oldEndpoint,
  }) async {
    if (nodeId.isEmpty) return;
    _nodeGenerations[nodeId] = (_nodeGenerations[nodeId] ?? 0) + 1;
    final normalizedKeep = keepEndpoint == null
        ? null
        : normalizeAgentEndpoint(keepEndpoint);
    final normalizedOld = oldEndpoint == null
        ? null
        : normalizeAgentEndpoint(oldEndpoint);
    // Run upgrade first so sibling nodes sharing a legacy endpoint keep their
    // migrated tokens before we remove [nodeId]'s entries.
    final all = await _all();
    final toRemove = <String>[];
    for (final k in all.keys) {
      final parsed = _parseNodeKey(k);
      if (parsed == null) {
        if (normalizedOld != null &&
            normalizeAgentEndpoint(k) == normalizedOld &&
            normalizedKeep != normalizedOld &&
            !_hasOtherNodeAtEndpoint(nodeId, normalizedOld)) {
          toRemove.add(k);
        }
        continue;
      }
      if (parsed.$1 != nodeId) continue;
      if (normalizedKeep != null && parsed.$2 == normalizedKeep) continue;
      toRemove.add(k);
    }
    if (toRemove.isEmpty) return;
    for (final k in toRemove) {
      all.remove(k);
    }
    await _persist(all);
  }

  static bool _hasOtherNodeAtEndpoint(String excludeNodeId, String endpoint) {
    if (!getIt.isRegistered<NodeStore>()) return false;
    for (final node in Stores.node.fetch().whereType<MonitorNode>()) {
      if (node.id != excludeNodeId &&
          normalizeAgentEndpoint(node.url.toString()) == endpoint) {
        return true;
      }
    }
    return false;
  }
}

/// Reads and writes the whole device token map.
abstract interface class DeviceTokenStore {
  Future<Map<String, String>?> read();
  Future<void> write(Map<String, String> all);
}

final class _SecureDeviceTokenStore implements DeviceTokenStore {
  const _SecureDeviceTokenStore();

  @override
  Future<Map<String, String>?> read() async {
    final raw = await SecureStore.storage.read(key: MonitorLoginDevices._key);
    if (raw == null) return null;
    final decoded = json.decode(raw);
    if (decoded is! Map) return null;
    return {
      for (final e in decoded.entries)
        if (e.key is String && e.value is String) e.key as String: e.value as String,
    };
  }

  @override
  Future<void> write(Map<String, String> all) =>
      SecureStore.storage.write(key: MonitorLoginDevices._key, value: json.encode(all));
}

/// An in-memory [DeviceTokenStore] for tests.
@visibleForTesting
final class MemoryDeviceTokenStore implements DeviceTokenStore {
  Map<String, String>? saved;

  @override
  Future<Map<String, String>?> read() async => saved == null ? null : Map.of(saved!);

  @override
  Future<void> write(Map<String, String> all) async => saved = Map.of(all);
}
