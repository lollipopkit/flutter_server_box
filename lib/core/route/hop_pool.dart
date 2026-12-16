import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dartssh2/dartssh2.dart';
import 'package:server_box/core/route/dial_cancel.dart';
import 'package:server_box/core/route/failures.dart';
import 'package:server_box/core/tailscale/errors.dart';
import 'package:server_box/core/utils/blake3.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';

/// BLAKE3 of a JSON-encodable dial configuration, in pure Dart: pool keys are
/// built in worker isolates whose native bridge may be unavailable.
String routeConfigDigest(Object? payload) =>
    blake3HexDart(utf8.encode(jsonEncode(payload)));

/// Everything [node] and its `via` chain are dialled with, as a JSON-encodable
/// list: nodes, credentials (with the key material their key ids resolve to,
/// so replacing a key under the same id dials again), Tailscale accounts and
/// unresolved `via` references.
List<Object?> routeChainPayload(
  Node node, {
  required Map<String, Node> nodesById,
  required Map<String, route.Credential> credentialsById,
  required Map<String, TailscaleAccount> tailscaleAccountsById,
  Map<String, String> pendingNodeVias = const {},
  Map<String, String> pendingNodeCreds = const {},
  String? Function(String keyId)? privateKeyOf,
  String? Function(SshNode node, String path)? identityFileOf,
}) {
  final payload = <Object?>[];
  final visited = <String>{};
  Node? cur = node;
  while (cur != null && visited.add(cur.id)) {
    final cred = cur.credentialId == null
        ? null
        : credentialsById[cur.credentialId!];
    final account = cur is TailscaleNode
        ? tailscaleAccountsById[cur.accountId]
        : null;
    payload.add({
      'node': cur.toJson(),
      'cred': cred?.toJson(),
      if (cred is route.SshCredential && privateKeyOf != null)
        'keys': [for (final kid in cred.keyIds) privateKeyOf(kid)],
      if (cred is route.SshCredential &&
          identityFileOf != null &&
          cur is SshNode &&
          cred.keyIds.isEmpty &&
          cred.identityFiles.isNotEmpty)
        'identityFiles': [
          for (final path in cred.identityFiles) identityFileOf(cur, path),
        ],
      'account': account == null
          ? null
          : {
              'id': account.id,
              'hostname': account.hostname,
              'controlUrl': account.controlUrl,
              'ephemeral': account.ephemeral,
              'authKey': account.authKey,
            },
      'pendingVia': ?pendingNodeVias[cur.id],
      'pendingCred': ?pendingNodeCreds[cur.id],
    });
    cur = cur.via == null ? null : nodesById[cur.via!];
  }
  return payload;
}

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

  /// Retains an independent lease on the exact same pooled entry so callers
  /// holding a pinned operation keep the underlying session alive even if the
  /// originating lease is released or replaced.
  HopLease<T> retain() {
    if (_released || _entry.closed) {
      throw StateError('Cannot retain a released or closed HopLease');
    }
    _entry.refCount++;
    _entry.idleTimer?.cancel();
    _entry.idleTimer = null;
    return HopLease._(_pool, _entry);
  }

  void release() {
    if (_released) return;
    _released = true;
    _pool._releaseEntry(_entry);
  }
}

/// Pool key pairing a hop's stable [nodeId] with a BLAKE3 [configDigest] of
/// everything the hop was dialled with: the node, its credential and keys, its
/// entire `via` chain, and any Tailscale account (#2107 Pool).
///
/// Editing any upstream field produces a different [configDigest], so new
/// acquisitions dial fresh while existing in-use sessions continue under their
/// leases until their last lease is released.
final class HopPoolKey {
  const HopPoolKey({
    required this.nodeId,
    required this.configDigest,
    this.partition = '',
  });

  final String nodeId;
  final String configDigest;

  /// Optional isolation partition within the same `(nodeId, configDigest)`
  /// (e.g. `'unattended'` vs interactive). Partitions share the same config
  /// digest so they never join each other's dials and never supersede each
  /// other's cached sessions, while a real config edit changes [configDigest]
  /// and supersedes every partition for [nodeId].
  final String partition;

  /// Computes a deterministic digest for [hopNode] and its full `via` closure
  /// ([routeChainPayload]).
  factory HopPoolKey.forNode(
    Node hopNode, {
    required Map<String, Node> nodesById,
    required Map<String, route.Credential> credentialsById,
    required Map<String, TailscaleAccount> tailscaleAccountsById,
    Map<String, String> pendingNodeVias = const {},
    Map<String, String> pendingNodeCreds = const {},
    String? Function(String keyId)? privateKeyOf,
    String? Function(SshNode node, String path)? identityFileOf,
    bool unattended = false,
    bool noBrowser = false,
  }) => HopPoolKey(
    nodeId: hopNode.id,
    configDigest: routeConfigDigest(
      routeChainPayload(
        hopNode,
        nodesById: nodesById,
        credentialsById: credentialsById,
        tailscaleAccountsById: tailscaleAccountsById,
        pendingNodeVias: pendingNodeVias,
        pendingNodeCreds: pendingNodeCreds,
        privateKeyOf: privateKeyOf,
        identityFileOf: identityFileOf,
      ),
    ),
    // A dial that may not ask is never joined by one that may, nor the
    // other way round, without evicting the other partition's pooled session.
    // [noBrowser] splits the same way for a chain whose sign-in is a browser.
    partition: unattended
        ? 'unattended'
        : noBrowser
        ? 'no-browser'
        : '',
  );

  @override
  bool operator ==(Object other) =>
      other is HopPoolKey &&
      other.nodeId == nodeId &&
      other.configDigest == configDigest &&
      other.partition == partition;

  @override
  int get hashCode => Object.hash(nodeId, configDigest, partition);

  @override
  String toString() =>
      'HopPoolKey($nodeId@${configDigest.substring(0, configDigest.length.clamp(0, 8))}'
      '${partition.isEmpty ? '' : ':$partition'})';
}

final class _PoolEntry<T extends Object> {
  _PoolEntry(this.key, this.value, this.isAlive, this.close, this.epoch);

  final HopPoolKey key;
  final T value;
  final bool Function(T) isAlive;
  final FutureOr<void> Function(T) close;

  /// [HopPool]'s network epoch when the dial that produced this entry started.
  final int epoch;

  int refCount = 0;
  int pendingWaiters = 0;
  Timer? idleTimer;
  var closed = false;
  var superseded = false;
}

final class _InFlight<T extends Object> {
  _InFlight(this.cancel, this.future, this.epoch);

  final DialCancel cancel;
  final Future<_PoolEntry<T>> future;
  final int epoch;
  int waiters = 0;
  int totalListeners = 0;
  var superseded = false;

  /// Completes once the dial and any cleanup of a discarded result finish.
  late final Future<void> done;
}

/// Process-wide (or scoped) connection pool for shared hop sessions (#2107).
///
/// Guarantees:
/// - **Single-flight**: concurrent candidates needing the same `(nodeId, digest)`
///   share one in-flight dial; cancelling one waiter leaves the dial running
///   for remaining waiters and cancels the dial only if EVERY waiter cancels.
/// - **Safe edit isolation**: when a node/credential/via is edited, its digest
///   changes. A new acquisition removes older entries and dials for the same
///   `nodeId` from lookup; they close once their active leases reach zero
///   (without disrupting active sessions).
/// - **Network epochs**: after [invalidateAll], a dial started before it never
///   hands a new lease out; its waiters dial again.
/// - **Idle retention**: an authenticated hop left over from a lost race stays
///   in the pool for [idleTimeout] and closes when idle.
final class HopPool<T extends Object> {
  HopPool({
    this.idleTimeout = const Duration(seconds: 30),
    this._timerZone,
  });

  final Zone? _timerZone;

  final Duration idleTimeout;
  final Map<HopPoolKey, _PoolEntry<T>> _entries = {};
  final Set<_PoolEntry<T>> _liveEntries = {};
  final Map<HopPoolKey, _InFlight<T>> _inFlight = {};
  final Set<_InFlight<T>> _activeFlights = {};
  final Set<Future<void>> _pendingCloses = {};
  final Map<String, String> _latestDigestByNode = {};
  final Map<String, ({String baseDigest, int revision})> _capturedByNode = {};
  final Map<String, int> _latestRevisionByNode = {};
  var _revisionClock = 0;
  var _closeGeneration = 0;
  var _epoch = 0;
  var _disposed = false;

  /// Captures a monotonic configuration revision for [nodeId] before an async
  /// pre-pass (such as reading `IdentityFile`s from disk).
  ///
  /// Concurrent callers observing the same [baseDigest] share the same
  /// revision so they can share a single flight; once [baseDigest] changes,
  /// the revision advances so an older pre-pass finishing later cannot
  /// overwrite lookup state for the newer configuration.
  int captureRevision(String nodeId, String baseDigest) {
    final existing = _capturedByNode[nodeId];
    if (existing != null && existing.baseDigest == baseDigest) {
      return existing.revision;
    }
    final next = ++_revisionClock;
    _capturedByNode[nodeId] = (baseDigest: baseDigest, revision: next);
    return next;
  }

  bool _isRevisionCurrent(String nodeId, int? revision) {
    if (revision == null) return true;
    final captured = _capturedByNode[nodeId]?.revision ?? 0;
    final latest = _latestRevisionByNode[nodeId] ?? 0;
    return revision >= captured && revision >= latest;
  }

  /// Whether [error] represents a network/transport failure that should be
  /// retried once when the network epoch changes mid-dial.
  ///
  /// Intentionally narrower than [classifyDialFailure]: only genuine transport
  /// errors are retried on the same hop, excluding user decisions, auth/config
  /// failures, unknown errors, and HTTP-level Monitor errors (such as 403/404
  /// or `relayForbidden`) that should fail over to another route rather than
  /// re-hitting the same endpoint.
  static bool _isRetryableNetworkError(Object error) => switch (error) {
    NodeDialFailure(:final failureClass, :final error) =>
      failureClass == DialFailureClass.unreachable &&
      _isRetryableNetworkError(error),
    RouteDialException(:final failures) =>
      failures.isNotEmpty &&
      failures.every(
        (f) =>
            f.failureClass == DialFailureClass.unreachable &&
            _isRetryableNetworkError(f.error),
      ),
    SocketException() ||
    TimeoutException() ||
    HandshakeException() ||
    HttpException() ||
    SSHHandshakeError() => true,
    SSHSocketError(:final error) => _isRetryableNetworkError(error),
    SSHAuthAbortError(:final reason) =>
      reason != null && _isRetryableNetworkError(reason),
    SSHErr(:final type, :final cause, :final retryable) =>
      type == SSHErrType.connect &&
      (cause != null ? _isRetryableNetworkError(cause) : retryable),
    MonitorHttpErr(:final type) =>
      type == MonitorHttpErrType.net ||
      type == MonitorHttpErrType.targetUnreachable,
    TailscaleErr(:final type) =>
      type == TailscaleErrType.timeout ||
      type == TailscaleErrType.dialFailed ||
      type == TailscaleErrType.eof ||
      type == TailscaleErrType.io ||
      type == TailscaleErrType.unavailable,
    _ => false,
  };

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
    int? revision,
  }) async {
    if (_disposed) {
      throw StateError('HopPool has been disposed');
    }
    cancel.throwIfCancelled();

    if (!_isRevisionCurrent(key.nodeId, revision)) {
      throw const SocketException('Pooled hop configuration superseded');
    }
    if (revision != null) {
      _latestRevisionByNode[key.nodeId] = revision;
    }

    // Older-digest entries and dials for the same nodeId leave lookup; their
    // current leases and waiters keep them until released. Different partitions
    // sharing the same configDigest (e.g. interactive vs unattended) coexist.
    _latestDigestByNode[key.nodeId] = key.configDigest;
    for (final existing in List<_PoolEntry<T>>.of(_entries.values)) {
      if (existing.key.nodeId == key.nodeId &&
          existing.key.configDigest != key.configDigest) {
        existing.superseded = true;
        _entries.remove(existing.key);
        if (existing.refCount == 0 && existing.pendingWaiters == 0) {
          _evictAndClose(existing);
        }
      }
    }
    for (final entry in List.of(_inFlight.entries)) {
      if (entry.key.nodeId == key.nodeId &&
          entry.key.configDigest != key.configDigest) {
        entry.value.superseded = true;
        _inFlight.remove(entry.key);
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
      final started = _InFlight<T>(flightCancel, completer.future, _epoch);
      flight = started;
      _inFlight[key] = started;
      _activeFlights.add(started);

      started.done = () async {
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
          final entry = _PoolEntry<T>(key, value, isAlive, close, started.epoch)
            ..superseded = started.superseded || started.epoch != _epoch
            ..pendingWaiters = started.totalListeners;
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
          _activeFlights.remove(started);
          if (identical(_inFlight[key], started)) {
            _inFlight.remove(key);
          }
        }
      }();
    }

    final joined = flight;
    joined.waiters++;
    joined.totalListeners++;
    final waiterCompleter = Completer<HopLease<T>>();
    var waiterSettled = false;

    void onWaiterCancel() {
      if (waiterSettled) return;
      waiterSettled = true;
      joined.waiters--;
      if (joined.waiters <= 0) {
        joined.cancel.cancel();
      }
      if (!waiterCompleter.isCompleted) {
        waiterCompleter.completeError(const DialCancelledException());
      }
    }

    final disposeCancel = cancel.listen(onWaiterCancel);

    unawaited(
      joined.future.then<void>(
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
          joined.waiters--;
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
          if (entry.epoch != _epoch) {
            // Dialled on a network that has since changed: dial again only if
            // no newer configuration has replaced this node's config digest.
            if (!entry.closed &&
                entry.refCount == 0 &&
                entry.pendingWaiters == 0) {
              _evictAndClose(entry);
            }
            final currentDigest = _latestDigestByNode[key.nodeId];
            if (!_isRevisionCurrent(key.nodeId, revision) ||
                (currentDigest != null && currentDigest != key.configDigest)) {
              if (!waiterCompleter.isCompleted) {
                waiterCompleter.completeError(
                  const SocketException('Pooled hop configuration superseded'),
                );
              }
              return;
            }
            waiterCompleter.complete(
              acquire(
                key,
                dial: dial,
                isAlive: isAlive,
                close: close,
                cancel: cancel,
                revision: revision,
              ),
            );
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
          joined.waiters--;
          // If the dial failed with a network error on a network epoch that has
          // since changed (and neither cancelled, shut down, nor superseded by
          // a newer config/revision), retry once on the new network instead of
          // failing with the old socket error. Non-network errors (such as user
          // cancellations or auth failures) always propagate unchanged.
          final currentDigest = _latestDigestByNode[key.nodeId];
          final configStillCurrent =
              _isRevisionCurrent(key.nodeId, revision) &&
              (currentDigest == null || currentDigest == key.configDigest);
          if (!_disposed &&
              closeGen == _closeGeneration &&
              !cancel.isCancelled &&
              joined.epoch != _epoch &&
              configStillCurrent &&
              _isRetryableNetworkError(e)) {
            if (!waiterCompleter.isCompleted) {
              waiterCompleter.complete(
                acquire(
                  key,
                  dial: dial,
                  isAlive: isAlive,
                  close: close,
                  cancel: cancel,
                  revision: revision,
                ),
              );
            }
            return;
          }
          if (!waiterCompleter.isCompleted) {
            waiterCompleter.completeError(e, s);
          }
        },
      ),
    );

    return waiterCompleter.future;
  }

  /// The current network epoch, for [install].
  int get epoch => _epoch;

  /// Makes [value], dialled during [dialEpoch], the pooled session for [key]:
  /// the next acquisition of [key] gets it, and the entry it replaces closes
  /// once its leases are released. Refused (and [value] closed) when the
  /// network changed since [dialEpoch], the pool is shutting down, a newer
  /// config digest already exists for `key.nodeId`, or [replacing] is no
  /// longer the active pooled entry for [key].
  bool install(
    HopPoolKey key,
    T value, {
    required int dialEpoch,
    required bool Function(T value) isAlive,
    required FutureOr<void> Function(T value) close,
    HopLease<T>? replacing,
  }) {
    final latestDigest = _latestDigestByNode[key.nodeId];
    final hasOtherDigest =
        (latestDigest != null && latestDigest != key.configDigest) ||
        _entries.keys.any(
          (k) => k.nodeId == key.nodeId && k.configDigest != key.configDigest,
        ) ||
        _inFlight.keys.any(
          (k) => k.nodeId == key.nodeId && k.configDigest != key.configDigest,
        );
    final replaced = _entries[key];
    if (_disposed ||
        idleTimeout <= Duration.zero ||
        dialEpoch != _epoch ||
        !isAlive(value) ||
        hasOtherDigest ||
        (replacing != null && !identical(replaced, replacing._entry))) {
      _trackClose(() => close(value));
      return false;
    }
    _latestDigestByNode[key.nodeId] = key.configDigest;
    final inFlight = _inFlight.remove(key);
    if (inFlight != null) {
      inFlight.superseded = true;
    }
    final entry = _PoolEntry<T>(key, value, isAlive, close, dialEpoch);
    _liveEntries.add(entry);
    _entries[key] = entry;
    if (replaced != null) {
      replaced.superseded = true;
      if (replaced.refCount == 0 && replaced.pendingWaiters == 0) {
        _evictAndClose(replaced);
      }
    }
    _scheduleIdleOrClose(entry);
    return true;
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
    void onIdle() {
      if (entry.refCount == 0 && entry.pendingWaiters == 0) {
        _evictAndClose(entry);
      }
    }

    entry.idleTimer = _timerZone == null
        ? Timer(idleTimeout, onIdle)
        : _timerZone.createTimer(idleTimeout, onIdle);
  }

  void _trackClose(FutureOr<void> Function() run) {
    late final Future<void> pending;
    pending = Future.sync(run)
        .catchError((_) {})
        .whenComplete(() => _pendingCloses.remove(pending));
    _pendingCloses.add(pending);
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
    _trackClose(() => entry.close(entry.value));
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

  /// Starts a new network epoch (e.g. on device network change): every pooled
  /// entry and in-flight dial leaves lookup, and a dial started before this
  /// call hands no new lease out. Idle entries close immediately; in-use
  /// entries close once their active leases release.
  void invalidateAll() {
    _epoch++;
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

  /// Number of currently active (unreleased) leases targeting [nodeId].
  int activeLeasesFor(String nodeId) {
    var total = 0;
    for (final entry in _liveEntries) {
      if (entry.key.nodeId == nodeId) total += entry.refCount;
    }
    return total;
  }

  /// Closes every idle entry and cancels every in-flight dial. Active leases
  /// close as soon as they are released.
  void dispose() {
    _disposed = true;
    for (final flight in List<_InFlight<T>>.of(_activeFlights)) {
      flight.cancel.cancel();
    }
    _inFlight.clear();
    _latestDigestByNode.clear();
    _capturedByNode.clear();
    _latestRevisionByNode.clear();
    for (final entry in List<_PoolEntry<T>>.of(_liveEntries)) {
      entry.superseded = true;
      if (entry.refCount == 0 && entry.pendingWaiters == 0) {
        _evictAndClose(entry);
      }
    }
  }

  /// Immediately closes all entries regardless of refcount (for app shutdown or
  /// test teardown), returning once every close and every cancelled dial
  /// started before this call has finished.
  Future<void> closeAll() async {
    _closeGeneration++;
    final flights = List<_InFlight<T>>.of(_activeFlights);
    for (final flight in flights) {
      flight.cancel.cancel();
    }
    _inFlight.clear();
    final snapshot = List<_PoolEntry<T>>.of(_liveEntries);
    _entries.clear();
    _liveEntries.clear();
    _latestDigestByNode.clear();
    _capturedByNode.clear();
    _latestRevisionByNode.clear();
    for (final entry in snapshot) {
      _evictAndClose(entry);
    }
    await Future.wait([
      ...List.of(_pendingCloses),
      for (final f in flights) f.done,
    ]);
  }
}
