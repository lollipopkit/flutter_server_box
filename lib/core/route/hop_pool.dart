import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:server_box/core/route/dial_cancel.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/src/rust/api/digest.dart';

/// Reference-counted lease on a pooled hop session (such as an authenticated
/// bastion `SSHClient` or relay `MonitorHttpClient`).
///
/// Releasing a lease decrements the pool entry's refcount; when the last lease
/// is released, the underlying session is kept briefly for idle reuse (or
/// closed immediately if superseded by a config edit or pool disposal).
final class HopLease<T extends Object> {
  HopLease._(this._pool, this._entry);

  final HopPool<T> _pool;
  final _PoolEntry<T> _entry;
  var _released = false;

  HopPoolKey get key => _entry.key;
  T get value => _entry.value;
  bool get isReleased => _released;

  /// Whether the underlying pool entry has been superseded/invalidated or
  /// closed (for example after a config edit, transport failure, or network
  /// change).
  bool get isSuperseded => _entry.superseded || _entry.closed;

  /// Marks this lease's own pool entry unhealthy so the next acquisition
  /// dials fresh. A newer entry or in-flight dial for the same key is left
  /// untouched, so a late failure on an old session never evicts its
  /// replacement. The session closes once its last lease is released.
  void invalidate() => _pool._invalidateEntry(_entry);

  void release() {
    if (_released) return;
    _released = true;
    _pool._releaseEntry(_entry);
  }
}

/// Pool key pairing a hop's stable [nodeId] with a BLAKE3 [configDigest] of
/// everything the hop was dialled with: the node, its credential, its entire
/// `via` chain, and any Tailscale account (#2107 Pool).
///
/// Editing any upstream field produces a different [configDigest], so new
/// acquisitions dial fresh while existing in-use sessions continue under their
/// leases until their last lease is released.
final class HopPoolKey {
  const HopPoolKey({
    required this.nodeId,
    required this.configDigest,
  });

  final String nodeId;
  final String configDigest;

  /// Computes a deterministic BLAKE3 digest for [hopNode] and its full `via`
  /// closure from [nodesById], [credentialsById], and [tailscaleAccountsById].
  factory HopPoolKey.forNode(
    Node hopNode, {
    required Map<String, Node> nodesById,
    required Map<String, route.Credential> credentialsById,
    required Map<String, TailscaleAccount> tailscaleAccountsById,
    String? extraSalt,
  }) {
    final chainPayload = <Object?>[];
    final visited = <String>{};
    Node? cur = hopNode;
    while (cur != null && visited.add(cur.id)) {
      final cred = cur.credentialId == null
          ? null
          : credentialsById[cur.credentialId!];
      final account = cur is TailscaleNode
          ? tailscaleAccountsById[cur.accountId]
          : null;
      chainPayload.add({
        'node': cur.toJson(),
        'cred': cred?.toJson(),
        'account': account == null
            ? null
            : {
                'id': account.id,
                'hostname': account.hostname,
                'controlUrl': account.controlUrl,
                'ephemeral': account.ephemeral,
                'authKey': account.authKey,
              },
      });
      cur = cur.via == null ? null : nodesById[cur.via!];
    }
    if (extraSalt != null) {
      chainPayload.add({'salt': extraSalt});
    }
    final bytes = utf8.encode(jsonEncode(chainPayload));
    return HopPoolKey(
      nodeId: hopNode.id,
      configDigest: blake3Hex(data: bytes),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is HopPoolKey &&
      other.nodeId == nodeId &&
      other.configDigest == configDigest;

  @override
  int get hashCode => Object.hash(nodeId, configDigest);

  @override
  String toString() =>
      'HopPoolKey($nodeId@${configDigest.substring(0, configDigest.length.clamp(0, 8))})';
}

final class _PoolEntry<T extends Object> {
  _PoolEntry(this.key, this.value, this.isAlive, this.close);

  final HopPoolKey key;
  final T value;
  final bool Function(T) isAlive;
  final FutureOr<void> Function(T) close;

  int refCount = 0;
  int pendingWaiters = 0;
  Timer? idleTimer;
  var closed = false;
  var superseded = false;
}

final class _InFlight<T extends Object> {
  _InFlight(this.cancel, this.future);

  final DialCancel cancel;
  final Future<_PoolEntry<T>> future;
  int waiters = 0;
  int totalListeners = 0;
  var superseded = false;
}

/// Process-wide (or scoped) connection pool for shared hop sessions (#2107).
///
/// Guarantees:
/// - **Single-flight**: concurrent candidates needing the same `(nodeId, digest)`
///   share one in-flight dial; cancelling one waiter leaves the dial running
///   for remaining waiters and cancels the dial only if EVERY waiter cancels.
/// - **Safe edit isolation**: when a node/credential/via is edited, its digest
///   changes. New dials establish a fresh entry and mark older entries for the
///   same `nodeId` as superseded so they close immediately once their active
///   leases reach zero (without disrupting active sessions).
/// - **Idle retention**: an authenticated hop left over from a lost race stays
///   in the pool for [idleTimeout] and closes when idle.
final class HopPool<T extends Object> {
  HopPool({
    this.idleTimeout = const Duration(seconds: 30),
  });

  final Duration idleTimeout;
  final Map<HopPoolKey, _PoolEntry<T>> _entries = {};
  final Set<_PoolEntry<T>> _liveEntries = {};
  final Map<HopPoolKey, _InFlight<T>> _inFlight = {};
  final Set<_InFlight<T>> _activeFlights = {};
  var _closeGeneration = 0;
  var _disposed = false;

  /// Number of live (non-closed) entries currently held in the pool (for tests).
  int get liveEntryCount => _entries.length;

  /// Active lease count for [key] (for tests).
  int refCountOf(HopPoolKey key) => _entries[key]?.refCount ?? 0;

  /// Whether [key] currently has a live pooled connection.
  bool hasLive(HopPoolKey key, {bool Function(T value)? isAlive}) {
    final entry = _entries[key];
    if (entry == null || entry.closed) return false;
    if (isAlive != null && !isAlive(entry.value)) return false;
    return true;
  }

  /// Acquires a reference-counted [HopLease] for [key].
  ///
  /// If a live entry already exists, returns a lease immediately. If a dial for
  /// [key] is already in flight, joins it. Otherwise runs [dial] with an
  /// internal [DialCancel] that cancels only when every waiter cancels.
  Future<HopLease<T>> acquire(
    HopPoolKey key, {
    required Future<T> Function(DialCancel cancel) dial,
    required bool Function(T value) isAlive,
    required FutureOr<void> Function(T value) close,
    required DialCancel cancel,
  }) async {
    if (_disposed) {
      throw StateError('HopPool has been disposed');
    }
    cancel.throwIfCancelled();

    // Mark any older-digest entries AND in-flight dials for the same nodeId as
    // superseded so they close promptly when their current leases end (while
    // keeping in-use sessions alive!).
    for (final existing in List<_PoolEntry<T>>.of(_entries.values)) {
      if (existing.key.nodeId == key.nodeId && existing.key != key) {
        existing.superseded = true;
        if (existing.refCount == 0 && existing.pendingWaiters == 0) {
          _evictAndClose(existing);
        }
      }
    }
    for (final entry in _inFlight.entries) {
      if (entry.key.nodeId == key.nodeId && entry.key != key) {
        entry.value.superseded = true;
      }
    }

    // 1. Reuse existing live entry.
    final cached = _entries[key];
    if (cached != null && !cached.closed) {
      if (isAlive(cached.value)) {
        cached.idleTimer?.cancel();
        cached.idleTimer = null;
        cached.refCount++;
        return HopLease._(this, cached);
      }
      _evictAndClose(cached);
    }

    // 2. Join or start single-flight dial (treat cancelled flights as absent
    // so new callers start a fresh dial instead of inheriting a cancellation).
    final closeGen = _closeGeneration;
    var flight = _inFlight[key];
    if (flight != null && flight.cancel.isCancelled) {
      flight = null;
    }
    if (flight == null) {
      final flightCancel = DialCancel();
      final completer = Completer<_PoolEntry<T>>();
      flight = _InFlight<T>(flightCancel, completer.future);
      _inFlight[key] = flight;
      _activeFlights.add(flight);

      unawaited(() async {
        try {
          final value = await dial(flightCancel);
          if (_disposed ||
              flightCancel.isCancelled ||
              closeGen != _closeGeneration) {
            try {
              await close(value);
            } catch (_) {}
            if (!completer.isCompleted) {
              completer.completeError(const DialCancelledException());
            }
            return;
          }
          final entry = _PoolEntry<T>(key, value, isAlive, close)
            ..superseded = flight!.superseded
            ..pendingWaiters = flight.totalListeners;
          _liveEntries.add(entry);
          if (!entry.superseded) {
            _entries[key] = entry;
          }
          if (!completer.isCompleted) {
            completer.complete(entry);
          }
          if (entry.refCount == 0 && entry.pendingWaiters == 0) {
            _scheduleIdleOrClose(entry);
          }
        } catch (e, s) {
          if (!completer.isCompleted) {
            completer.completeError(e, s);
          }
        } finally {
          _activeFlights.remove(flight);
          if (identical(_inFlight[key], flight)) {
            _inFlight.remove(key);
          }
        }
      }());
    }

    flight.waiters++;
    flight.totalListeners++;
    final waiterCompleter = Completer<HopLease<T>>();
    var waiterSettled = false;

    void onWaiterCancel() {
      if (waiterSettled) return;
      waiterSettled = true;
      flight!.waiters--;
      if (flight.waiters <= 0) {
        flight.cancel.cancel();
      }
      if (!waiterCompleter.isCompleted) {
        waiterCompleter.completeError(const DialCancelledException());
      }
    }

    final disposeCancel = cancel.listen(onWaiterCancel);

    unawaited(
      flight.future.then<void>(
        (entry) {
          disposeCancel();
          entry.pendingWaiters = (entry.pendingWaiters - 1).clamp(0, 1 << 30);
          if (waiterSettled) {
            // Waiter cancelled before completion; only schedule idle/close if
            // no other live waiters are still queued behind this same flight.
            if (!entry.closed &&
                entry.refCount == 0 &&
                entry.pendingWaiters == 0) {
              _scheduleIdleOrClose(entry);
            }
            return;
          }
          waiterSettled = true;
          flight!.waiters--;
          if (_disposed || closeGen != _closeGeneration) {
            if (!entry.closed &&
                entry.refCount == 0 &&
                entry.pendingWaiters == 0) {
              _evictAndClose(entry);
            }
            if (!waiterCompleter.isCompleted) {
              waiterCompleter.completeError(const DialCancelledException());
            }
            return;
          }
          if (entry.closed || !entry.isAlive(entry.value)) {
            if (entry.refCount == 0 && entry.pendingWaiters == 0) {
              _evictAndClose(entry);
            }
            if (!waiterCompleter.isCompleted) {
              waiterCompleter.completeError(
                const SocketException('Pooled hop connection closed'),
              );
            }
            return;
          }
          entry.idleTimer?.cancel();
          entry.idleTimer = null;
          entry.refCount++;
          if (!waiterCompleter.isCompleted) {
            waiterCompleter.complete(
              HopLease._(this, entry),
            );
          }
        },
        onError: (Object e, StackTrace s) {
          disposeCancel();
          if (waiterSettled) return;
          waiterSettled = true;
          flight!.waiters--;
          if (!waiterCompleter.isCompleted) {
            waiterCompleter.completeError(e, s);
          }
        },
      ),
    );

    return waiterCompleter.future;
  }

  void _releaseEntry(_PoolEntry<T> entry) {
    if (entry.closed) return;
    entry.refCount = (entry.refCount - 1).clamp(0, 1 << 30);
    if (entry.refCount == 0 && entry.pendingWaiters == 0) {
      _scheduleIdleOrClose(entry);
    }
  }

  void _scheduleIdleOrClose(_PoolEntry<T> entry) {
    if (entry.closed) return;
    if (_disposed ||
        entry.superseded ||
        idleTimeout <= Duration.zero ||
        !entry.isAlive(entry.value)) {
      _evictAndClose(entry);
      return;
    }
    entry.idleTimer?.cancel();
    entry.idleTimer = Timer(idleTimeout, () {
      if (entry.refCount == 0 && entry.pendingWaiters == 0) {
        _evictAndClose(entry);
      }
    });
  }

  void _evictAndClose(_PoolEntry<T> entry) {
    if (entry.closed) return;
    entry.closed = true;
    entry.idleTimer?.cancel();
    entry.idleTimer = null;
    _liveEntries.remove(entry);
    if (identical(_entries[entry.key], entry)) {
      _entries.remove(entry.key);
    }
    unawaited(Future.sync(() => entry.close(entry.value)).catchError((_) {}));
  }

  void _invalidateEntry(_PoolEntry<T> entry) {
    if (entry.closed) return;
    entry.superseded = true;
    if (identical(_entries[entry.key], entry)) {
      _entries.remove(entry.key);
    }
    if (entry.refCount == 0 && entry.pendingWaiters == 0) {
      _evictAndClose(entry);
    }
  }

  /// Marks every pooled entry and in-flight dial as superseded and removes all
  /// entries from active lookup (e.g. on device network change). Idle entries
  /// close immediately; in-use entries close once their active leases release.
  void invalidateAll() {
    for (final flight in List<_InFlight<T>>.of(_inFlight.values)) {
      flight.superseded = true;
    }
    _inFlight.clear();
    final snapshot = List<_PoolEntry<T>>.of(_entries.values);
    _entries.clear();
    for (final entry in snapshot) {
      entry.superseded = true;
      if (entry.refCount == 0 && entry.pendingWaiters == 0) {
        _evictAndClose(entry);
      }
    }
  }

  /// Closes every idle entry and cancels every in-flight dial. Active leases
  /// close as soon as they are released.
  void dispose() {
    _disposed = true;
    for (final flight in List<_InFlight<T>>.of(_activeFlights)) {
      flight.cancel.cancel();
    }
    _inFlight.clear();
    for (final entry in List<_PoolEntry<T>>.of(_liveEntries)) {
      entry.superseded = true;
      if (entry.refCount == 0 && entry.pendingWaiters == 0) {
        _evictAndClose(entry);
      }
    }
  }

  /// Immediately closes all entries regardless of refcount (for app shutdown or
  /// test teardown).
  Future<void> closeAll() async {
    _closeGeneration++;
    for (final flight in List<_InFlight<T>>.of(_activeFlights)) {
      flight.cancel.cancel();
    }
    _inFlight.clear();
    final snapshot = List<_PoolEntry<T>>.of(_liveEntries);
    _entries.clear();
    _liveEntries.clear();
    for (final entry in snapshot) {
      if (entry.closed) continue;
      entry.closed = true;
      entry.idleTimer?.cancel();
      entry.idleTimer = null;
      try {
        await entry.close(entry.value);
      } catch (_) {}
    }
  }
}
