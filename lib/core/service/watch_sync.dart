import 'dart:async';
import 'dart:convert';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/foundation.dart';
import 'package:server_box/core/diag.dart';
import 'package:server_box/core/monitor/http.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/service/scoped_token.dart';
import 'package:server_box/core/utils/coalesced.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/monitor/agent_endpoint.dart';
import 'package:server_box/data/model/server/monitor/monitor_http_credential.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/store/credential.dart';
import 'package:server_box/data/store/node.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:watch_connectivity/watch_connectivity.dart';

/// Keeps the watch app's server list in step with this app's.
///
/// The watch is a separate process on a separate device that reaches monitor
/// agents directly; all it needs from here is *which* servers to show and how
/// to authenticate each direct `MonitorNode` endpoint (#2107).
///
/// Each `(serverId, nodeId)` direct Monitor endpoint owns an independent
/// [_EndpointTokenSlot] state machine scoped to `watch:$serverId:$nodeId`, so
/// multiple direct URLs of one server never revoke each other, and revoking
/// one URL leaves the others working. Legacy `watch:$serverId` tokens from
/// older builds are kept for the first endpoint until it mints its own
/// per-node token, then best-effort revoked.
final class WatchSync {
  WatchSync._()
    : _enabled = null,
      _readContext = null,
      _writeContext = null,
      _issueToken = null,
      _revokeToken = null,
      _issueEndpointToken = null,
      _revokeEndpointToken = null,
      _now = DateTime.now,
      _revokeRetryDelay = _defaultRevokeRetryDelay,
      _revokeCredentialTtl = _defaultRevokeCredentialTtl,
      _mintWait = _defaultMintWait;

  @visibleForTesting
  WatchSync.forTest({
    required Future<Map<String, dynamic>?> Function() this._readContext,
    required Future<void> Function(Map<String, dynamic> payload) this._writeContext,
    this._issueToken,
    this._revokeToken,
    this._issueEndpointToken,
    this._revokeEndpointToken,
    DateTime Function()? now,
    this._revokeRetryDelay = Duration.zero,
    this._revokeCredentialTtl = _defaultRevokeCredentialTtl,
    this._mintWait = _defaultMintWait,
  }) : _enabled = true,
       _now = now ?? DateTime.now;

  static final instance = WatchSync._();

  final bool? _enabled;
  final Future<Map<String, dynamic>?> Function()? _readContext;
  final Future<void> Function(Map<String, dynamic> payload)? _writeContext;
  final Future<ScopedToken> Function(Spi spi, String endpoint)? _issueToken;
  final Future<void> Function(Spi spi, String? endpoint)? _revokeToken;
  final Future<ScopedToken> Function(
    Spi spi,
    DirectMonitorEndpoint endpoint,
    String clientId,
  )?
  _issueEndpointToken;
  final Future<void> Function(
    Spi spi,
    DirectMonitorEndpoint endpoint,
    String clientId,
    String? endpointOverride,
  )?
  _revokeEndpointToken;
  final DateTime Function() _now;
  final Duration _revokeRetryDelay;
  final Duration _revokeCredentialTtl;
  final Duration _mintWait;

  bool get _isEnabled => _enabled ?? isIOS;

  /// Bumped when the payload shape changes in a way an older watch app cannot
  /// read. The watch ignores keys it does not know, so additive changes (such
  /// as the `endpoints` list) do not need it.
  static const _payloadVersion = 3;

  /// Coalesces the burst of store events one server/node edit produces.
  static const _pushDebounce = Duration(milliseconds: 500);

  /// Bounded retries and retention window for a pre-deletion / pre-change
  /// credential snapshot held in memory solely to revoke its old watch token.
  static const _maxRevokeRetries = 2;
  static const _defaultRevokeRetryDelay = Duration(seconds: 3);
  static const _defaultRevokeCredentialTtl = Duration(seconds: 30);

  /// How long a reply to the watch waits for tokens still being minted, so a
  /// fresh watch does not start from an empty list.
  static const _defaultMintWait = Duration(seconds: 5);

  /// Non-secret metadata persisted in `sync_state` recording unrevoked legacy
  /// `watch:$serverId` issuers across app restarts until DELETE succeeds or
  /// the token expires.
  static const _pendingLegacyMetaKey = 'local:watch_pending_legacy_revokes';

  /// One instance for the whole app: [MethodChannel.setMethodCallHandler] keeps
  /// a single handler, so a second `WatchConnectivity` would silently take the
  /// callbacks over — including the responder the watch depends on.
  WatchConnectivity? _wc;

  StreamSubscription<Map<String, dynamic>>? _activationSub;
  StreamSubscription<Map<String, dynamic>>? _messageSub;
  StreamSubscription<Map<String, dynamic>>? _contextSub;
  StreamSubscription<dynamic>? _serverStoreSub;
  StreamSubscription<dynamic>? _nodeStoreSub;
  StreamSubscription<dynamic>? _credStoreSub;
  Timer? _pushDebouncer;
  late final _pushes = Coalesced(_pushOnce);

  /// Per-`(serverId, nodeId)` token state machines.
  final Map<ScopedEndpointSlotKey, _EndpointTokenSlot> _slots = {};

  /// Servers currently undergoing deletion; blocks mints across all their slots.
  final Set<String> _deletingServers = {};

  /// Legacy `watch:$serverId` revocations deferred until the watch confirms
  /// Keychain storage of the replacement per-node token (via `ackContext`), and
  /// kept active through bounded retries until DELETE succeeds.
  final Map<ScopedEndpointSlotKey, _PendingLegacyCleanup>
  _pendingLegacyCleanups = {};

  /// Legacy `watch:$serverId` tokens observed in prior delivered watch context
  /// or restored from persisted `sync_state` metadata (retained until DELETE
  /// succeeds or known expiry).
  final Map<String, ScopedToken> _priorLegacyTokens = {};

  /// Server IDs whose legacy `watch:$serverId` token has been confirmed
  /// revoked by a successful DELETE in this run.
  final Set<String> _handledLegacyServers = {};

  /// Most recent watch-confirmed `ackContext` timestamps by `(serverId, nodeId)`
  /// slot key, so an ACK arriving while a context write is still returning is
  /// never dropped and server IDs containing `:` cannot collide.
  final Map<ScopedEndpointSlotKey, int> _ackedEndpointStamps = {};

  /// Whether `_seedFromContext()` has completed a full context read and seeded
  /// reusable per-node tokens. Kept separate from `_priorLegacyDiscovered` so
  /// an early endpoint edit never skips full seeding of unrelated nodes.
  var _contextSeeded = false;
  var _priorLegacyDiscovered = false;
  var _persistedLegacyLoaded = false;

  bool _hasActiveLegacyRevokeFor(String serverId) {
    final legacyId = legacyWatchClientId(serverId);
    for (final entry in _slots.entries) {
      if (entry.key.$1 == serverId &&
          entry.value.pendingRevokes.any((r) => r.clientId == legacyId)) {
        return true;
      }
    }
    return _pendingLegacyCleanups.keys.any((k) => k.$1 == serverId);
  }

  /// Lazily seeded once from the existing watch application context.
  Future<void>? _contextSeed;

  /// Bounded retry timer scheduled when initial context discovery fails so the
  /// watch recovers without waiting for an unrelated store change or pull.
  Timer? _discoveryRetryTimer;
  var _discoveryRetryAttempts = 0;
  static const _maxDiscoveryRetries = 5;

  void _scheduleDiscoveryRetry() {
    if (_disposed ||
        _contextSeeded ||
        _discoveryRetryTimer != null ||
        _discoveryRetryAttempts >= _maxDiscoveryRetries) {
      return;
    }
    final delaySec = 2 << _discoveryRetryAttempts;
    _discoveryRetryAttempts++;
    _discoveryRetryTimer = Timer(Duration(seconds: delaySec), () {
      _discoveryRetryTimer = null;
      if (_disposed || _contextSeeded) return;
      unawaited(push());
    });
  }

  /// Completes once [_wc] is either connected or known to be unavailable, so
  /// callers racing app startup wait rather than silently doing nothing.
  Future<void>? _ready;

  /// Whether the phone currently has a paired watch. When false, slots only
  /// drain pending revocations and never mint new tokens or re-trigger pushes.
  var _paired = true;

  var _disposed = false;

  /// Whether a watch is paired with this phone.
  Future<bool> get isWatchPaired async {
    if (!_isEnabled) return false;
    if (_writeContext != null) return true;
    await _setupOnce();
    return await _wc?.isPaired ?? false;
  }

  Future<void> init() async {
    if (!_isEnabled) return;
    await push();
  }

  /// Rebuilds the payload and hands it to the watch.
  Future<void> push() {
    if (!_isEnabled || _disposed) return Future.value();
    return _pushes();
  }

  Future<void> _pushOnce() async {
    if (_disposed) return;
    if (_writeContext case final writeContext?) {
      final payload = await buildPayload();
      if (_disposed) return;
      if (!_persistPendingLegacyBeforeWrite(payload)) return;
      _markDeliveredLegacyCleanups(payload);
      await writeContext(payload);
      return;
    }

    try {
      await _setupOnce();
    } catch (e, s) {
      Loggers.app.warning('Watch sync setup failed', e, s);
      if (!_contextSeeded) _scheduleDiscoveryRetry();
      return;
    }

    final wc = _wc;
    if (wc == null) return;
    final bool paired;
    try {
      paired = await wc.isPaired;
    } catch (e, s) {
      Loggers.app.warning('Watch paired check failed', e, s);
      if (!_contextSeeded) _scheduleDiscoveryRetry();
      return;
    }
    _paired = paired;
    if (!paired) {
      _revokeSelectedServers();
      return;
    }

    final payload = await buildPayload();
    if (_disposed) return;
    if (!_persistPendingLegacyBeforeWrite(payload)) return;
    _markDeliveredLegacyCleanups(payload);

    Diag.crumb(SbDiag.sync, 'watch push');
    try {
      await wc.updateApplicationContext(payload);
    } catch (e, s) {
      Loggers.app.warning('Failed to update watch application context', e, s);
      return;
    }

    try {
      if (await wc.isReachable) await wc.sendMessage(payload);
    } catch (e, s) {
      Loggers.app.info('Watch realtime update skipped: $e', e, s);
    }
  }

  @visibleForTesting
  static int nextRevision() {
    final now = DateTime.now().millisecondsSinceEpoch;
    _revision = now > _revision ? now : _revision + 1;
    return _revision;
  }

  static int _revision = 0;

  /// What the watch app is told to display right now.
  ///
  /// Reads only tokens currently active in per-endpoint slots so a slow or
  /// offline monitor never blocks publishing the remaining servers/endpoints.
  /// Any selected endpoint without a ready token is reconciled in the
  /// background and triggers a follow-up [push] once minted.
  Future<Map<String, dynamic>> buildPayload({Duration? waitForMints}) async {
    await _seedFromContextOnce();

    if (waitForMints != null && _priorLegacyDiscovered) {
      final missing = <_EndpointTokenSlot>[];
      _readyTokens(syncedServerIds(), missing: missing);
      final running = [
        for (final slot in missing)
          if (slot.phase == _SlotPhase.minting) ?slot.running,
      ];
      if (running.isNotEmpty) {
        await Future.wait(running).timeout(
          waitForMints,
          onTimeout: () => const [],
        );
      }
    }

    final revision = nextRevision();
    final selectedIds = syncedServerIds();
    return payloadFrom(
      selectedIds: selectedIds,
      lookup: Stores.server.fetchOneRaw,
      endpointTokens: _readyTokens(
        selectedIds,
        reconcile: _priorLegacyDiscovered && waitForMints == null,
      ),
      stamp: revision,
    );
  }

  /// Active tokens for every direct Monitor endpoint of [selectedIds].
  Map<ScopedEndpointSlotKey, ScopedToken> _readyTokens(
    List<String> selectedIds, {
    List<_EndpointTokenSlot>? missing,
    bool reconcile = true,
  }) {
    final now = _now();
    final tokens = <ScopedEndpointSlotKey, ScopedToken>{};
    for (final id in selectedIds) {
      if (_deletingServers.contains(id)) continue;
      final spi = Stores.server.fetchOneRaw(id);
      if (spi == null) continue;
      final endpoints = SpiRouteQuery.directMonitorEndpointsOf(spi);
      for (final ep in endpoints) {
        final slotKey = (id, ep.nodeId);
        final slot = _slot(slotKey);
        if (slot.deleting) continue;
        final key = ep.issueKey;
        if (slot.usableToken(key: key, endpoint: ep.endpoint, now: now)
            case final tok?) {
          tokens[slotKey] = tok;
          if (slot.needsLegacyUpgrade && reconcile) {
            // Keep serving the legacy `watch:$serverId` token while minting
            // the replacement `watch:$serverId:$nodeId` token in the background.
            _reconcileSlot(slot);
          }
        } else {
          if (reconcile) _reconcileSlot(slot);
          missing?.add(slot);
        }
      }
    }
    return tokens;
  }

  Future<void> _seedFromContextOnce() {
    if (_contextSeeded) return Future.value();
    return _contextSeed ??= _seedFromContext().whenComplete(() {
      if (!_contextSeeded) _contextSeed = null;
    });
  }

  void _ensurePersistedLegacyLoaded() {
    if (_persistedLegacyLoaded) return;
    final persisted = _readPersistedPendingLegacy();
    if (persisted == null) return;
    _persistedLegacyLoaded = true;
    final nowSec = _now().millisecondsSinceEpoch ~/ 1000;
    var pruned = false;
    final kept = <String, _PersistedWatchLegacy>{};
    for (final entry in persisted.entries) {
      final serverExists =
          !getIt.isRegistered<ServerStore>() ||
          Stores.server.fetchOneRaw(entry.key) != null;
      if (_handledLegacyServers.contains(entry.key) ||
          (!serverExists && !_deletingServers.contains(entry.key)) ||
          (entry.value.expiresAt > 0 && nowSec >= entry.value.expiresAt)) {
        pruned = true;
        continue;
      }
      kept[entry.key] = entry.value;
      _priorLegacyTokens.putIfAbsent(
        entry.key,
        () => ScopedToken.held(
          endpoint: entry.value.endpoint,
          expiresAt: entry.value.expiresAt,
          legacySlot: true,
        ),
      );
    }
    if (pruned) _writePersistedPendingLegacy(kept);
  }

  Map<String, _PersistedWatchLegacy>? _readPersistedPendingLegacy() {
    if (!getIt.isRegistered<ServerStore>()) return const {};
    try {
      final rows = Stores.server.db.select(
        'SELECT v FROM sync_state WHERE k = ? LIMIT 1;',
        [_pendingLegacyMetaKey],
      );
      if (rows.isEmpty) return const {};
      final decoded = jsonDecode(rows.first['v'] as String);
      if (decoded is! Map) return const {};
      final out = <String, _PersistedWatchLegacy>{};
      for (final entry in decoded.entries) {
        final serverId = entry.key;
        final val = entry.value;
        if (serverId is! String || val is! Map) continue;
        final ep = val['endpoint'];
        final exp = val['expiresAt'];
        final repNode = val['replacementNodeId'];
        final delStamp = val['deliveredStamp'];
        if (ep is String && ep.isNotEmpty) {
          out[serverId] = (
            endpoint: normalizeAgentEndpoint(ep),
            expiresAt: exp is num ? exp.toInt() : 0,
            replacementNodeId: repNode is String && repNode.isNotEmpty
                ? repNode
                : null,
            deliveredStamp: delStamp is num ? delStamp.toInt() : null,
          );
        }
      }
      return out;
    } catch (e, s) {
      Loggers.app.warning('Failed to read pending watch legacy revoke', e, s);
      return null;
    }
  }

  bool _writePersistedPendingLegacy(
    Map<String, _PersistedWatchLegacy> entries,
  ) {
    if (!getIt.isRegistered<ServerStore>()) return true;
    try {
      if (entries.isEmpty) {
        Stores.server.db.execute(
          'DELETE FROM sync_state WHERE k = ?;',
          [_pendingLegacyMetaKey],
        );
        return true;
      }
      final encoded = jsonEncode({
        for (final entry in entries.entries)
          entry.key: {
            'endpoint': entry.value.endpoint,
            'expiresAt': entry.value.expiresAt,
            'replacementNodeId': ?entry.value.replacementNodeId,
            'deliveredStamp': ?entry.value.deliveredStamp,
          },
      });
      Stores.server.db.execute(
        'INSERT INTO sync_state (k, v) VALUES (?, ?) '
        'ON CONFLICT (k) DO UPDATE SET v = excluded.v;',
        [_pendingLegacyMetaKey, encoded],
      );
      return true;
    } catch (e, s) {
      Loggers.app.warning('Failed to persist pending watch legacy revoke', e, s);
      return false;
    }
  }

  bool _upsertPersistedPendingLegacy(
    String serverId,
    String endpoint,
    int expiresAt, {
    String? replacementNodeId,
    int? deliveredStamp,
  }) {
    final read = _readPersistedPendingLegacy();
    if (read == null) return false;
    final existing = Map<String, _PersistedWatchLegacy>.of(read);
    final prev = existing[serverId];
    final next = (
      endpoint: normalizeAgentEndpoint(endpoint),
      expiresAt: expiresAt,
      replacementNodeId: replacementNodeId ?? prev?.replacementNodeId,
      deliveredStamp: deliveredStamp ?? prev?.deliveredStamp,
    );
    if (prev == next) return true;
    existing[serverId] = next;
    return _writePersistedPendingLegacy(existing);
  }

  void _removePersistedPendingLegacy(String serverId) {
    final read = _readPersistedPendingLegacy();
    if (read == null) return;
    final existing = Map<String, _PersistedWatchLegacy>.of(read);
    if (existing.remove(serverId) != null) {
      _writePersistedPendingLegacy(existing);
    }
  }

  Future<void> _seedFromContext() async {
    _ensurePersistedLegacyLoaded();
    final existing = await _existingTokens();
    if (_disposed) return;
    if (existing == null) {
      _scheduleDiscoveryRetry();
      return;
    }
    final (:endpoints, :legacy) = existing;
    _contextSeeded = true;
    _priorLegacyDiscovered = true;
    _discoveryRetryAttempts = 0;
    _discoveryRetryTimer?.cancel();
    _discoveryRetryTimer = null;
    final activeLegacy = <String, ScopedToken>{
      for (final entry in legacy.entries)
        if (!_handledLegacyServers.contains(entry.key) &&
            !_hasActiveLegacyRevokeFor(entry.key))
          entry.key: entry.value,
    };
    for (final entry in activeLegacy.entries) {
      _priorLegacyTokens.putIfAbsent(entry.key, () => entry.value);
      _upsertPersistedPendingLegacy(
        entry.key,
        entry.value.endpoint,
        entry.value.expiresAt,
      );
    }
    if (endpoints.isEmpty && activeLegacy.isEmpty) return;

    final selectedIds = syncedServerIds();
    final invalidatedSlots = <ScopedEndpointSlotKey>{
      for (final entry in _slots.entries)
        if (entry.value.revokeGen > 0 || entry.value.hasPendingRevoke)
          entry.key,
    };
    final reusable = reusableEndpointTokens(
      serverIds: selectedIds,
      lookup: Stores.server.fetchOneRaw,
      existing: endpoints,
      legacyExisting: activeLegacy,
      now: _now(),
      invalidatedSlots: invalidatedSlots,
      invalidatedServerIds: _deletingServers,
    );
    for (final entry in reusable.entries) {
      final (serverId, nodeId) = entry.key;
      final spi = Stores.server.fetchOneRaw(serverId);
      if (spi == null) continue;
      final ep = SpiRouteQuery.directMonitorEndpointsOf(spi)
          .where((e) => e.nodeId == nodeId)
          .firstOrNull;
      if (ep == null) continue;
      final slot = _slot(entry.key);
      if (slot.revokeGen > 0 ||
          slot.hasPendingRevoke ||
          slot.phase != _SlotPhase.idle) {
        continue;
      }
      if (entry.value.legacySlot) {
        slot.seedLegacy(
          token: entry.value,
          key: ep.issueKey,
          endpoint: ep,
          legacyEndpoint: entry.value.endpoint,
        );
      } else {
        slot.seed(token: entry.value, key: ep.issueKey, endpoint: ep);
      }
    }

    // Track legacy cleanup targets for selected servers, AND immediately queue
    // revocation for any excluded server whose legacy token was discovered now
    // (for example after an earlier failed context read during exclusion).
    final selectedSet = selectedIds.toSet();
    final excludedSet = Stores.setting.watchExcludedServerIds.fetch().toSet();
    for (final entry in activeLegacy.entries) {
      final serverId = entry.key;
      if (_deletingServers.contains(serverId)) continue;
      final spi = Stores.server.fetchOneRaw(serverId);
      if (spi == null) continue;
      final eps = SpiRouteQuery.directMonitorEndpointsOf(spi);
      if (!selectedSet.contains(serverId)) {
        if (excludedSet.contains(serverId)) {
          _queuePriorLegacyRevoke(spi, eps, entry.value);
        }
        continue;
      }
      final targetEp = eps
          .where((e) => e.endpoint == entry.value.endpoint)
          .firstOrNull;
      if (targetEp == null) continue;
      final slot = _slot((serverId, targetEp.nodeId));
      if (slot.revokeGen > 0 ||
          slot.hasPendingRevoke ||
          slot.legacyEndpointToRevoke != null) {
        continue;
      }
      slot.legacyEndpointToRevoke = entry.value.endpoint;
    }
  }

  _EndpointTokenSlot _slot(ScopedEndpointSlotKey key) =>
      _slots.putIfAbsent(key, () => _EndpointTokenSlot(key.$1, key.$2));

  /// Schedules a revoke for a single `(spi.id, endpoint.nodeId)` slot without
  /// affecting other direct Monitor endpoints on the same server (#2107).
  void revokeEndpoint(Spi spi, DirectMonitorEndpoint endpoint) {
    if (_disposed) return;
    final slotKey = (spi.id, endpoint.nodeId);
    final slot = _slot(slotKey);
    final pendingLegacy = _pendingLegacyCleanups[slotKey];
    final activeLegacyOnly =
        slot.needsLegacyUpgrade && slot.activeToken?.legacySlot == true;
    final slotLegacyMatches = slot.legacyEndpointToRevoke == endpoint.endpoint;
    final pendingLegacyMatches =
        pendingLegacy != null && pendingLegacy.legacyEndpoint == endpoint.endpoint;
    if (pendingLegacyMatches) {
      _pendingLegacyCleanups.remove(slotKey)?.cancelTimer();
    }

    if (activeLegacyOnly && slotLegacyMatches) {
      _queueRevoke(
        slot,
        spi,
        endpoint,
        clientId: legacyWatchClientId(spi.id),
        endpointOverride: endpoint.endpoint,
      );
      _reconcileSlot(slot);
      return;
    }

    _queueRevoke(
      slot,
      spi,
      endpoint,
      clientId: watchClientId(spi.id, endpoint.nodeId),
      endpointOverride: null,
    );

    if (slotLegacyMatches || pendingLegacyMatches) {
      _queueRevoke(
        slot,
        spi,
        endpoint,
        clientId: legacyWatchClientId(spi.id),
        endpointOverride: endpoint.endpoint,
      );
    } else {
      _ensurePersistedLegacyLoaded();
      if (_priorLegacyTokens[spi.id]?.endpoint == endpoint.endpoint) {
        _queueRevoke(
          slot,
          spi,
          endpoint,
          clientId: legacyWatchClientId(spi.id),
          endpointOverride: endpoint.endpoint,
        );
      } else if (!_priorLegacyDiscovered) {
        // Context has not been read successfully yet: inspect prior context to
        // check if this edited endpoint is the legacy `watch:$serverId` issuer,
        // revoking only on exact endpoint match so unrelated nodes stay intact.
        unawaited(_revokeLegacyEndpointFromPriorContext(spi, endpoint));
      }
    }
    _reconcileSlot(slot);
  }

  Future<void> _revokeLegacyEndpointFromPriorContext(
    Spi spi,
    DirectMonitorEndpoint endpoint,
  ) async {
    _ensurePersistedLegacyLoaded();
    final existing = await _existingTokens();
    if (_disposed || existing == null) return;
    final (endpoints: _, :legacy) = existing;
    _priorLegacyDiscovered = true;
    for (final entry in legacy.entries) {
      if (_handledLegacyServers.contains(entry.key)) continue;
      _priorLegacyTokens.putIfAbsent(entry.key, () => entry.value);
      _upsertPersistedPendingLegacy(
        entry.key,
        entry.value.endpoint,
        entry.value.expiresAt,
      );
    }
    final priorLegacy = _priorLegacyTokens[spi.id];
    if (priorLegacy == null || priorLegacy.endpoint != endpoint.endpoint) {
      return;
    }
    final slot = _slot((spi.id, endpoint.nodeId));
    _queueRevoke(
      slot,
      spi,
      endpoint,
      clientId: legacyWatchClientId(spi.id),
      endpointOverride: priorLegacy.endpoint,
    );
    _reconcileSlot(slot);
  }

  void _scheduleRevokeAll(Spi spi, {bool useActiveEndpoint = true}) {
    if (_disposed) return;
    final endpoints = SpiRouteQuery.directMonitorEndpointsOf(spi);
    final handledNodeIds = <String>{};
    var queuedLegacyRevoke = false;
    for (final ep in endpoints) {
      handledNodeIds.add(ep.nodeId);
      final slotKey = (spi.id, ep.nodeId);
      final slot = _slot(slotKey);
      final pendingLegacy = _pendingLegacyCleanups.remove(slotKey);
      pendingLegacy?.cancelTimer();
      final activeEp = useActiveEndpoint ? slot.activeToken?.endpoint : null;
      final clientId = slot.needsLegacyUpgrade
          ? legacyWatchClientId(spi.id)
          : watchClientId(spi.id, ep.nodeId);
      final endpointOverride = slot.needsLegacyUpgrade
          ? (slot.legacyEndpointToRevoke ?? activeEp)
          : activeEp;
      if (slot.needsLegacyUpgrade) {
        queuedLegacyRevoke = true;
      }
      _queueRevoke(
        slot,
        spi,
        ep,
        clientId: clientId,
        endpointOverride: endpointOverride,
      );
      if (pendingLegacy != null && !slot.needsLegacyUpgrade) {
        queuedLegacyRevoke = true;
        _queueRevoke(
          slot,
          spi,
          pendingLegacy.endpoint,
          clientId: legacyWatchClientId(spi.id),
          endpointOverride: pendingLegacy.legacyEndpoint,
        );
      }
      _reconcileSlot(slot);
    }
    // Also drain any pre-existing slot for this server whose node was already
    // removed from routes.
    for (final entry in List.of(_slots.entries)) {
      if (entry.key.$1 != spi.id || handledNodeIds.contains(entry.key.$2)) {
        continue;
      }
      final slot = entry.value;
      final pendingLegacy = _pendingLegacyCleanups.remove(entry.key);
      pendingLegacy?.cancelTimer();
      final activeTok = slot.activeToken;
      if (activeTok == null && pendingLegacy == null) continue;
      if (activeTok != null) {
        final fallbackEp =
            slot.activeEndpoint ??
            _lookupStoredMonitorEndpoint(slot.nodeId, activeTok.endpoint) ??
            DirectMonitorEndpoint(
              nodeId: slot.nodeId,
              url: activeTok.endpoint,
            );
        final clientId = slot.needsLegacyUpgrade
            ? legacyWatchClientId(spi.id)
            : watchClientId(spi.id, slot.nodeId);
        if (slot.needsLegacyUpgrade) queuedLegacyRevoke = true;
        _queueRevoke(
          slot,
          spi,
          fallbackEp,
          clientId: clientId,
          endpointOverride: activeTok.endpoint,
        );
      }
      if (pendingLegacy != null && !slot.needsLegacyUpgrade) {
        queuedLegacyRevoke = true;
        _queueRevoke(
          slot,
          spi,
          pendingLegacy.endpoint,
          clientId: legacyWatchClientId(spi.id),
          endpointOverride: pendingLegacy.legacyEndpoint,
        );
      }
      _reconcileSlot(slot);
    }
    if (!queuedLegacyRevoke) {
      _ensurePersistedLegacyLoaded();
      final priorLegacy = _priorLegacyTokens[spi.id];
      if (priorLegacy != null) {
        _queuePriorLegacyRevoke(spi, endpoints, priorLegacy);
      } else if (!_priorLegacyDiscovered) {
        // Context has not been read successfully yet (e.g. server excluded
        // immediately after upgrade or after a transient read failure): read
        // prior context independently of reuse eligibility so any legacy
        // `watch:$serverId` token is still discovered and revoked.
        unawaited(_revokeLegacyFromPriorContext(spi, endpoints));
      }
    }
  }

  static DirectMonitorEndpoint? _lookupStoredMonitorEndpoint(
    String nodeId,
    String fallbackUrl,
  ) {
    if (!getIt.isRegistered<NodeStore>() ||
        !getIt.isRegistered<CredentialStore>()) {
      return null;
    }
    final node = Stores.node.fetchOne(nodeId);
    if (node is! MonitorNode) return null;
    final cred = Stores.credential.fetchOne(node.credentialId);
    if (cred is! route.MonitorCredential) return null;
    return DirectMonitorEndpoint(
      nodeId: node.id,
      url: fallbackUrl,
      pwd: cred.pwd,
      certSha256: node.certSha256,
      allowInsecure: node.allowInsecure,
    );
  }

  /// Resolves a verified credential for [legacyEndpoint] on [spi], returning
  /// null when only unrelated Monitor nodes are configured so another node's
  /// login is never sent to [legacyEndpoint].
  static DirectMonitorEndpoint? _verifiedLegacyCredentialFor(
    Spi spi,
    List<DirectMonitorEndpoint> endpoints,
    String legacyEndpoint,
  ) {
    final matching = endpoints
        .where((e) => e.endpoint == legacyEndpoint)
        .firstOrNull;
    if (matching != null) return matching;
    if (spi.routes.isNotEmpty &&
        getIt.isRegistered<NodeStore>() &&
        getIt.isRegistered<CredentialStore>()) {
      for (final r in spi.routes) {
        final node = Stores.node.fetchOne(r.nodeId);
        if (node is! MonitorNode) continue;
        final normUrl = normalizeAgentEndpoint(node.url.toString());
        if (normUrl != legacyEndpoint) continue;
        final cred = Stores.credential.fetchOne(node.credentialId);
        if (cred is! route.MonitorCredential) continue;
        return DirectMonitorEndpoint(
          nodeId: node.id,
          url: normUrl,
          pwd: cred.pwd,
          certSha256: node.certSha256,
          allowInsecure: node.allowInsecure,
        );
      }
    }
    return null;
  }

  void _queuePriorLegacyRevoke(
    Spi spi,
    List<DirectMonitorEndpoint> endpoints,
    ScopedToken legacyToken,
  ) {
    final target = _verifiedLegacyCredentialFor(
      spi,
      endpoints,
      legacyToken.endpoint,
    );
    if (target == null) {
      Loggers.app.info(
        'Skipping legacy watch revoke for ${spi.id}: no matching credential '
        'for ${legacyToken.endpoint}',
      );
      return;
    }
    final slot = _slot((spi.id, target.nodeId));
    _queueRevoke(
      slot,
      spi,
      target,
      clientId: legacyWatchClientId(spi.id),
      endpointOverride: legacyToken.endpoint,
      reusePending: true,
    );
    _reconcileSlot(slot);
  }

  Future<void> _revokeLegacyFromPriorContext(
    Spi spi,
    List<DirectMonitorEndpoint> fallbackEndpoints,
  ) async {
    _ensurePersistedLegacyLoaded();
    final existing = await _existingTokens();
    if (_disposed || existing == null) return;
    final (endpoints: _, :legacy) = existing;
    _priorLegacyDiscovered = true;
    for (final entry in legacy.entries) {
      if (_handledLegacyServers.contains(entry.key)) continue;
      _priorLegacyTokens.putIfAbsent(entry.key, () => entry.value);
      _upsertPersistedPendingLegacy(
        entry.key,
        entry.value.endpoint,
        entry.value.expiresAt,
      );
    }
    final priorLegacy = _priorLegacyTokens[spi.id];
    if (priorLegacy == null) return;
    final current = SpiRouteQuery.directMonitorEndpointsOf(spi);
    _queuePriorLegacyRevoke(
      spi,
      current.isNotEmpty ? current : fallbackEndpoints,
      priorLegacy,
    );
  }

  /// Revokes all old direct endpoints of [spi] after a server edit is saved.
  void revokeEditedServer(Spi spi) {
    _scheduleRevokeAll(spi, useActiveEndpoint: false);
  }

  void _queueRevoke(
    _EndpointTokenSlot slot,
    Spi spi,
    DirectMonitorEndpoint endpoint, {
    required String clientId,
    required String? endpointOverride,
    bool reusePending = false,
  }) {
    final now = _now();
    slot.requestRevoke(
      _PendingRevoke(
        spi: spi,
        endpoint: endpoint,
        clientId: clientId,
        endpointOverride: endpointOverride,
        deadline: now.add(_revokeCredentialTtl),
      ),
      reusePendingAt: reusePending ? now : null,
    );
  }

  void _reconcileSlot(_EndpointTokenSlot slot) {
    if (_disposed) return;
    if (slot.retryTimer != null) return;
    if (slot.running != null) {
      slot.dirty = true;
      return;
    }
    slot.running = _runSlot(slot).whenComplete(() {
      slot.running = null;
      if (_disposed || slot.retryTimer != null) return;
      if (slot.dirty) {
        slot.dirty = false;
        _reconcileSlot(slot);
      } else if (slot.isSettled &&
          identical(_slots[slot.key], slot) &&
          _lookupDirectEndpoint(slot.serverId, slot.nodeId) == null) {
        _slots.remove(slot.key);
      }
    });
  }

  (Spi, DirectMonitorEndpoint)? _lookupDirectEndpoint(
    String serverId,
    String nodeId,
  ) {
    final spi = Stores.server.fetchOneRaw(serverId);
    if (spi == null) return null;
    for (final ep in SpiRouteQuery.directMonitorEndpointsOf(spi)) {
      if (ep.nodeId == nodeId) return (spi, ep);
    }
    return null;
  }

  Future<void> _runSlot(_EndpointTokenSlot slot) async {
    while (!_disposed) {
      slot.dirty = false;

      // 1. Revoke always runs before any mint for the same endpoint slot.
      if (slot.hasPendingRevoke) {
        final shouldRetryLater = await _stepRevoke(slot);
        if (shouldRetryLater) return;
        continue;
      }

      if (!_isEnabled ||
          !_paired ||
          slot.deleting ||
          _deletingServers.contains(slot.serverId)) {
        slot.clearActive();
        slot.phase = _SlotPhase.idle;
        return;
      }

      // 2. Check desired state from the store.
      final found = _lookupDirectEndpoint(slot.serverId, slot.nodeId);
      final excluded = Stores.setting.watchExcludedServerIds
          .fetch()
          .contains(slot.serverId);

      if (found == null || excluded) {
        slot.clearActive();
        slot.phase = _SlotPhase.idle;
        return;
      }

      final (spi, ep) = found;
      final key = ep.issueKey;

      // Already active with matching credentials, valid expiry, and per-node token.
      if (!slot.needsLegacyUpgrade &&
          slot.usableToken(key: key, endpoint: ep.endpoint, now: _now()) !=
              null) {
        slot.phase = _SlotPhase.active;
        return;
      }

      // Endpoint moved on this same nodeId: backstop-revoke the old endpoint.
      final upgradingLegacy = slot.needsLegacyUpgrade;
      final legacyEndpointToRevoke = slot.legacyEndpointToRevoke;
      final previousEndpoint = slot.activeToken?.endpoint;
      if (!upgradingLegacy) {
        slot.clearActive();
        if (previousEndpoint != null && previousEndpoint != ep.endpoint) {
          try {
            await _revokeEndpoint(
              spi,
              ep,
              clientId: watchClientId(spi.id, ep.nodeId),
              endpointOverride: previousEndpoint,
            );
          } catch (e, s) {
            Loggers.app.info('Backstop revoke at $previousEndpoint', e, s);
          }
          continue;
        }
      }

      slot.phase = _SlotPhase.minting;
      final genBeforeMint = slot.revokeGen;
      final minted = await _mintToken(spi, ep);

      if (_disposed) return;

      if (slot.hasPendingRevoke || slot.revokeGen != genBeforeMint) {
        if (minted != null) {
          _queueRevoke(
            slot,
            spi,
            ep,
            clientId: watchClientId(spi.id, ep.nodeId),
            endpointOverride: ep.endpoint,
            reusePending: true,
          );
        }
        continue;
      }

      if (minted == null) {
        slot.phase = slot.activeToken != null
            ? _SlotPhase.active
            : _SlotPhase.idle;
        return;
      }

      // Re-check latest selection and credentials before activating.
      final latestFound = _lookupDirectEndpoint(slot.serverId, slot.nodeId);
      final latestExcluded = Stores.setting.watchExcludedServerIds
          .fetch()
          .contains(slot.serverId);
      if (latestFound == null ||
          latestExcluded ||
          slot.deleting ||
          _deletingServers.contains(slot.serverId) ||
          !_paired) {
        _queueRevoke(
          slot,
          spi,
          ep,
          clientId: watchClientId(spi.id, ep.nodeId),
          endpointOverride: ep.endpoint,
        );
        continue;
      }
      final (_, latestEp) = latestFound;
      if (latestEp.issueKey != key) {
        if (latestEp.endpoint != ep.endpoint) {
          _queueRevoke(
            slot,
            spi,
            ep,
            clientId: watchClientId(spi.id, ep.nodeId),
            endpointOverride: ep.endpoint,
          );
        }
        continue;
      }

      if (!minted.servesEndpoint(ep.endpoint, _now())) {
        slot.phase = slot.activeToken != null
            ? _SlotPhase.active
            : _SlotPhase.idle;
        return;
      }

      slot.activate(
        token: minted.copyWith(legacySlot: false),
        key: key,
        endpoint: ep,
      );

      // Defer revoking the pre-#2107 `watch:$serverId` token until the watch
      // acknowledges persisting this replacement per-node token in Keychain.
      if (upgradingLegacy && legacyEndpointToRevoke != null) {
        final slotKey = (spi.id, ep.nodeId);
        final priorExp = _priorLegacyTokens[spi.id]?.expiresAt ?? 0;
        _upsertPersistedPendingLegacy(spi.id, legacyEndpointToRevoke, priorExp);
        _pendingLegacyCleanups.remove(slotKey)?.cancelTimer();
        _pendingLegacyCleanups[slotKey] = _PendingLegacyCleanup(
          spi: spi,
          endpoint: ep,
          legacyEndpoint: legacyEndpointToRevoke,
          replacementToken: minted.token,
        );
      }
      unawaited(push());
      return;
    }
  }

  /// Persists a durable issuer record in `sync_state` for every unrevoked,
  /// unexpired legacy token omitted or replaced by [payload] (along with any
  /// replacement node/revision delivered in [payload]). Returns false if initial
  /// legacy discovery from the watch context has not yet succeeded or if SQLite
  /// persistence fails, deferring context overwrite while the context is still
  /// the only record of that legacy issuer.
  bool _persistPendingLegacyBeforeWrite(Map<String, dynamic> payload) {
    if (!_priorLegacyDiscovered) return false;
    if (_priorLegacyTokens.isEmpty && _pendingLegacyCleanups.isEmpty) {
      return true;
    }
    final stamp = switch (payload['ts']) {
      final num v => v.toInt(),
      _ => 0,
    };
    final nowSec = _now().millisecondsSinceEpoch ~/ 1000;
    final delivered = _extractDeliveredReplacementTokens(payload);
    final preservedLegacyEndpoints = _extractCarriedLegacyEndpoints(payload);

    final deliveredByServer =
        <String, (ScopedEndpointSlotKey, _PendingLegacyCleanup)>{};
    for (final entry in _pendingLegacyCleanups.entries) {
      final key = entry.key;
      final pending = entry.value;
      if (delivered[key] != pending.replacementToken) continue;
      deliveredByServer[key.$1] = (key, pending);
      final serverId = key.$1;
      final priorExp = _priorLegacyTokens[serverId]?.expiresAt ?? 0;
      final ok = _upsertPersistedPendingLegacy(
        serverId,
        pending.legacyEndpoint,
        priorExp,
        replacementNodeId: key.$2,
        deliveredStamp: pending.deliveredStamp ?? stamp,
      );
      if (!ok) return false;
    }

    for (final entry in _priorLegacyTokens.entries) {
      final serverId = entry.key;
      final legacyTok = entry.value;
      if (_handledLegacyServers.contains(serverId)) continue;
      if (legacyTok.expiresAt > 0 && nowSec >= legacyTok.expiresAt) continue;
      if (deliveredByServer.containsKey(serverId)) continue;
      final carried = preservedLegacyEndpoints[serverId];
      if (carried != null && carried.contains(legacyTok.endpoint)) continue;
      final ok = _upsertPersistedPendingLegacy(
        serverId,
        legacyTok.endpoint,
        legacyTok.expiresAt,
      );
      if (!ok) return false;
    }
    return true;
  }

  static Map<String, Set<String>> _extractCarriedLegacyEndpoints(
    Map<String, dynamic> payload,
  ) {
    final servers = payload['servers'];
    if (servers is! List) return const {};
    final carried = <String, Set<String>>{};
    for (final entry in servers.whereType<Map<Object?, Object?>>()) {
      final serverId = entry['id'];
      final eps = entry['endpoints'];
      if (serverId is! String || eps is! List) continue;
      for (final ep in eps.whereType<Map<Object?, Object?>>()) {
        if (ep['legacy'] != true) continue;
        final token = ep['token'];
        final addr = ep['addr'];
        if (token is String && token.isNotEmpty && addr is String) {
          final norm = normalizeAgentEndpoint(addr);
          if (norm.isNotEmpty) {
            (carried[serverId] ??= <String>{}).add(norm);
          }
        }
      }
    }
    return carried;
  }

  static Map<ScopedEndpointSlotKey, String> _extractDeliveredReplacementTokens(
    Map<String, dynamic> payload,
  ) {
    final servers = payload['servers'];
    if (servers is! List) return const {};
    final delivered = <ScopedEndpointSlotKey, String>{};
    for (final entry in servers.whereType<Map<Object?, Object?>>()) {
      final serverId = entry['id'];
      final eps = entry['endpoints'];
      if (serverId is! String || eps is! List) continue;
      for (final ep in eps.whereType<Map<Object?, Object?>>()) {
        final nodeId = ep['nodeId'];
        final token = ep['token'];
        if (nodeId is String && token is String && ep['legacy'] != true) {
          delivered[(serverId, nodeId)] = token;
        }
      }
    }
    return delivered;
  }

  void _markDeliveredLegacyCleanups(Map<String, dynamic> payload) {
    if (_pendingLegacyCleanups.isEmpty) return;
    final stamp = switch (payload['ts']) {
      final num v => v.toInt(),
      _ => 0,
    };
    final delivered = _extractDeliveredReplacementTokens(payload);
    for (final entry in List.of(_pendingLegacyCleanups.entries)) {
      final key = entry.key;
      final pending = entry.value;
      if (delivered[key] == pending.replacementToken) {
        pending.deliveredStamp ??= stamp;
        final ackStamp = _ackedEndpointStamps[key];
        final stampMatches =
            ackStamp != null &&
            (pending.deliveredStamp! <= 0 ||
                ackStamp >= pending.deliveredStamp!);
        if (stampMatches &&
            !pending.inFlight &&
            pending.retryTimer == null) {
          unawaited(_runLegacyCleanup(key, pending));
        }
      }
    }
  }

  /// Processes a watch-side `ackContext` confirming which structured
  /// `(serverId, nodeId)` endpoints (each carrying its own `ts`, or falling
  /// back to the top-level `ts`) the watch Keychain persisted, then starts
  /// legacy `watch:$serverId` revocation for those confirmed servers.
  ///
  /// Returns false when recovery could not read the SQLite journal so the
  /// watch keeps the ACK pending and retryable.
  @visibleForTesting
  bool handleWatchAck(Map<String, dynamic> ack) {
    if (_disposed || ack['action'] != 'ackContext') return false;
    _ensurePersistedLegacyLoaded();
    final ackStamp = switch (ack['ts']) {
      final num v => v.toInt(),
      _ => 0,
    };
    final rawEndpoints = ack['storedEndpoints'];
    if (rawEndpoints is! List) return false;
    final storedEndpoints = <ScopedEndpointSlotKey, int>{};
    for (final raw in rawEndpoints) {
      if (raw is! Map<Object?, Object?>) continue;
      final serverId = raw['serverId'];
      final nodeId = raw['nodeId'];
      if (serverId is String &&
          serverId.isNotEmpty &&
          nodeId is String &&
          nodeId.isNotEmpty) {
        final epStamp = switch (raw['ts']) {
          final num v => v.toInt(),
          _ => ackStamp,
        };
        final slotKey = (serverId, nodeId);
        final prev = storedEndpoints[slotKey];
        if (prev == null || epStamp > prev) {
          storedEndpoints[slotKey] = epStamp;
        }
      }
    }
    if (storedEndpoints.isEmpty) return false;
    for (final entry in storedEndpoints.entries) {
      final prev = _ackedEndpointStamps[entry.key];
      if (prev == null || entry.value > prev) {
        _ackedEndpointStamps[entry.key] = entry.value;
      }
    }

    final startedServers = <String>{};
    for (final entry in List.of(_pendingLegacyCleanups.entries)) {
      final key = entry.key;
      final pending = entry.value;
      final deliveredStamp = pending.deliveredStamp;
      if (deliveredStamp == null) continue;
      final epAckStamp = storedEndpoints[key];
      if (epAckStamp == null) continue;
      if (deliveredStamp > 0 && epAckStamp < deliveredStamp) continue;
      startedServers.add(key.$1);
      if (pending.inFlight || pending.retryTimer != null) continue;
      unawaited(_runLegacyCleanup(key, pending));
    }

    // Also flush persisted legacy revocations surviving a phone restart ONLY
    // when the replayed ACK matches the exact persisted replacement delivery
    // node ID and revision for that legacy issuer (never an older ACK from a
    // different agent previously bound to the same node ID).
    final persisted = _readPersistedPendingLegacy();
    if (persisted == null) return false;
    for (final entry in persisted.entries) {
      final serverId = entry.key;
      final record = entry.value;
      if (startedServers.contains(serverId) ||
          _handledLegacyServers.contains(serverId)) {
        continue;
      }
      final repNodeId = record.replacementNodeId;
      final deliveredStamp = record.deliveredStamp;
      final epAckStamp = repNodeId == null
          ? null
          : storedEndpoints[(serverId, repNodeId)];
      if (repNodeId == null ||
          deliveredStamp == null ||
          epAckStamp == null ||
          (deliveredStamp > 0 && epAckStamp < deliveredStamp)) {
        continue;
      }
      if (_slots[(serverId, repNodeId)]?.needsLegacyUpgrade == true) continue;
      final spi = Stores.server.fetchOneRaw(serverId);
      if (spi == null) continue;
      final eps = SpiRouteQuery.directMonitorEndpointsOf(spi);
      final repEp = eps.where((e) => e.nodeId == repNodeId).firstOrNull;
      if (repEp == null) continue;
      final hasLegacyPair =
          eps.length > 1 &&
          SpiRouteQuery.isLegacyMonitorFallbackPair(spi.id, eps[0], eps[1]);
      final pairMatchesLegacy =
          hasLegacyPair &&
          (eps[0].endpoint == record.endpoint ||
              eps[1].endpoint == record.endpoint);
      final sameAgent =
          repEp.endpoint == record.endpoint ||
          (pairMatchesLegacy &&
              (repEp.nodeId == eps[0].nodeId ||
                  repEp.nodeId == eps[1].nodeId));
      if (!sameAgent) continue;
      final credEp = _verifiedLegacyCredentialFor(spi, eps, record.endpoint);
      if (credEp == null) continue;
      final slotKey = (serverId, repNodeId);
      if (_pendingLegacyCleanups.containsKey(slotKey)) continue;
      final cleanup = _PendingLegacyCleanup(
        spi: spi,
        endpoint: credEp,
        legacyEndpoint: record.endpoint,
        replacementToken: '',
      )..deliveredStamp = deliveredStamp;
      _pendingLegacyCleanups[slotKey] = cleanup;
      unawaited(_runLegacyCleanup(slotKey, cleanup));
    }
    return true;
  }

  /// Runs bounded retries for post-upgrade legacy `watch:$serverId` revocation
  /// without clearing the working replacement token. Keeps the legacy issuer
  /// persisted in `sync_state` and [_priorLegacyTokens] if DELETE fails so a
  /// later exclusion, deletion, or restart still revokes the old credential.
  Future<void> _runLegacyCleanup(
    ScopedEndpointSlotKey key,
    _PendingLegacyCleanup pending,
  ) async {
    if (_disposed || !identical(_pendingLegacyCleanups[key], pending)) return;
    pending.inFlight = true;
    pending.deadline ??= _now().add(_revokeCredentialTtl);
    var succeeded = false;
    try {
      await _revokeEndpoint(
        pending.spi,
        pending.endpoint,
        clientId: legacyWatchClientId(pending.spi.id),
        endpointOverride: pending.legacyEndpoint,
      );
      succeeded = true;
    } catch (e, s) {
      Loggers.app.info(
        'Legacy watch token cleanup for ${pending.spi.id} failed',
        e,
        s,
      );
    }
    pending.inFlight = false;
    if (_disposed || !identical(_pendingLegacyCleanups[key], pending)) return;
    if (succeeded) {
      _pendingLegacyCleanups.remove(key);
      _priorLegacyTokens.remove(key.$1);
      _removePersistedPendingLegacy(key.$1);
      _handledLegacyServers.add(key.$1);
      return;
    }
    final now = _now();
    final deadline = pending.deadline!;
    if (pending.attempts < _maxRevokeRetries && now.isBefore(deadline)) {
      pending.attempts++;
      final remaining = deadline.difference(now);
      final delay = _revokeRetryDelay < remaining
          ? _revokeRetryDelay
          : remaining;
      pending.retryTimer = Timer(delay, () {
        pending.retryTimer = null;
        unawaited(_runLegacyCleanup(key, pending));
      });
      return;
    }
    // Exhausted background retries: release the pre-edit `Spi` snapshot, but
    // keep the legacy endpoint persisted (and NOT marked handled) so a later
    // exclusion, deletion, or restart still revokes `watch:$serverId`.
    _pendingLegacyCleanups.remove(key);
    final priorExp = _priorLegacyTokens[key.$1]?.expiresAt ?? 0;
    _priorLegacyTokens.putIfAbsent(
      key.$1,
      () => ScopedToken.held(
        endpoint: pending.legacyEndpoint,
        expiresAt: priorExp,
        legacySlot: true,
      ),
    );
    _upsertPersistedPendingLegacy(key.$1, pending.legacyEndpoint, priorExp);
  }

  Future<bool> _stepRevoke(_EndpointTokenSlot slot) async {
    final request = slot.pendingRevokes.first;
    if (request.attempts > 0 && !_now().isBefore(request.deadline)) {
      slot.pendingRevokes.removeAt(0);
      return false;
    }

    slot.clearActive();
    slot.phase = _SlotPhase.revoking;

    var succeeded = false;
    try {
      await _revokeEndpoint(
        request.spi,
        request.endpoint,
        clientId: request.clientId,
        endpointOverride: request.endpointOverride,
      );
      succeeded = true;
    } catch (e, s) {
      Loggers.app.warning(
        'Could not revoke watch token for ${slot.serverId}:${slot.nodeId}',
        e,
        s,
      );
    }

    if (_disposed || !identical(slot.pendingRevokes.first, request)) {
      return false;
    }

    if (succeeded && request.clientId == legacyWatchClientId(slot.serverId)) {
      _priorLegacyTokens.remove(slot.serverId);
      _removePersistedPendingLegacy(slot.serverId);
      _handledLegacyServers.add(slot.serverId);
    }

    final now = _now();
    final canRetry =
        !succeeded &&
        request.attempts < _maxRevokeRetries &&
        now.isBefore(request.deadline);
    if (canRetry) {
      request.attempts++;
      slot.phase = _SlotPhase.idle;
      final remaining = request.deadline.difference(now);
      final delay = _revokeRetryDelay < remaining
          ? _revokeRetryDelay
          : remaining;
      slot.retryTimer = Timer(delay, () {
        slot.retryTimer = null;
        if (!_disposed) _reconcileSlot(slot);
      });
      return true;
    }

    slot.pendingRevokes.removeAt(0);
    slot.phase = _SlotPhase.idle;
    if (_isEnabled && _paired) unawaited(push());
    return false;
  }

  Future<ScopedToken?> _mintToken(Spi spi, DirectMonitorEndpoint ep) async {
    final clientId = watchClientId(spi.id, ep.nodeId);
    try {
      if (_issueEndpointToken case final issue?) {
        return await issue(spi, ep, clientId);
      }
      if (_issueToken case final issueToken?) {
        return await issueToken(spi, ep.endpoint);
      }
      final client = MonitorHttpClient(
        _credentialFor(spi, ep),
        nodeId: ep.nodeId,
      );
      try {
        final issued = await client.issueWatchToken(clientId);
        return ScopedToken(
          token: issued.token,
          endpoint: ep.endpoint,
          expiresAt: issued.expiresAt,
        );
      } finally {
        client.dispose();
      }
    } catch (e, s) {
      Loggers.app.warning(
        'Failed to issue read-only watch token for ${spi.id}:${ep.nodeId}',
        e,
        s,
      );
      return null;
    }
  }

  /// Every server the watch is meant to show (those with at least one enabled
  /// direct `MonitorNode`), in a stable order.
  static List<String> syncedServerIds() {
    final excluded = Stores.setting.watchExcludedServerIds.fetch().toSet();
    final servers =
        Stores.server
            .fetch()
            .where(
              (e) =>
                  !excluded.contains(e.id) &&
                  SpiRouteQuery.directMonitorEndpointsOf(e).isNotEmpty,
            )
            .toList()
          ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return servers.map((e) => e.id).toList();
  }

  /// The agent-side `client_id` a watch token is scoped to (#2107).
  ///
  /// When [nodeId] is supplied, scopes to a compact deterministic `watch2:<hash>`
  /// identifier (39 bytes, well under the agent's 128-byte cap) so multiple
  /// direct URLs of one Monitor never revoke each other.
  static String watchClientId(String serverId, [String? nodeId]) =>
      scopedEndpointClientId('watch', serverId, nodeId);

  /// Legacy pre-#2107 single-slot `client_id` kept for upgrade revocation.
  static String legacyWatchClientId(String serverId) => 'watch:$serverId';

  /// The tokens the watch is currently holding, read back out of the context
  /// this app last delivered.
  Future<
    ({
      Map<ScopedEndpointSlotKey, ScopedToken> endpoints,
      Map<String, ScopedToken> legacy,
    })?
  >
  _existingTokens() async {
    final endpoints = <ScopedEndpointSlotKey, ScopedToken>{};
    final legacy = <String, ScopedToken>{};
    try {
      // No watch context source configured (e.g. pure in-memory unit tests):
      // treat as an empty discovery rather than a read failure.
      if (_readContext == null && _wc == null) {
        return (endpoints: endpoints, legacy: legacy);
      }
      final raw = _readContext != null
          ? await _readContext()
          : await _wc?.applicationContext;
      final servers = raw?['servers'];
      if (servers is! List) return (endpoints: endpoints, legacy: legacy);
      for (final entry in servers.whereType<Map<Object?, Object?>>()) {
        final id = entry['id'];
        if (id is! String || id.isEmpty) continue;
        final eps = entry['endpoints'];
        if (eps is List && eps.isNotEmpty) {
          for (final ep in eps.whereType<Map<Object?, Object?>>()) {
            final nodeId = ep['nodeId'];
            final addr = ep['addr'];
            final token = ep['token'];
            if (nodeId is String &&
                nodeId.isNotEmpty &&
                addr is String &&
                token is String) {
              final parsed = ScopedToken(
                token: token,
                endpoint: normalizeAgentEndpoint(addr),
                expiresAt: switch (ep['expiresAt']) {
                  final num v => v.toInt(),
                  _ => 0,
                },
                legacySlot: ep['legacy'] == true,
              );
              if (parsed.legacySlot) {
                legacy[id] = parsed;
              } else {
                endpoints[(id, nodeId)] = parsed;
              }
            }
          }
          continue;
        }
        // Legacy pre-#2107 single-endpoint entry (`watch:$serverId`).
        if (entry['addr'] is String && entry['token'] is String) {
          legacy[id] = ScopedToken(
            token: entry['token'] as String,
            endpoint: normalizeAgentEndpoint(entry['addr'] as String),
            expiresAt: switch (entry['expiresAt']) {
              final num v => v.toInt(),
              _ => 0,
            },
            legacySlot: true,
          );
        }
      }
      return (endpoints: endpoints, legacy: legacy);
    } catch (e, s) {
      Loggers.app.info('Could not reuse the current watch token context', e, s);
      return null;
    }
  }

  /// Holds [next] back from the watch, and syncs everything else.
  void updateExclusions(List<String> next) {
    final previously = Stores.setting.watchExcludedServerIds.fetch().toSet();
    final nowExcluded = next.toSet();
    final toRevoke = <Spi>[
      for (final id in nowExcluded.where((id) => !previously.contains(id)))
        ?Stores.server.fetchOneRaw(id),
    ];
    final newlyIncluded = previously.where((id) => !nowExcluded.contains(id));

    Stores.setting.watchExcludedServerIds.put(next);

    for (final spi in toRevoke) {
      _scheduleRevokeAll(spi);
    }
    for (final id in newlyIncluded) {
      final spi = Stores.server.fetchOneRaw(id);
      if (spi == null) continue;
      for (final ep in SpiRouteQuery.directMonitorEndpointsOf(spi)) {
        _reconcileSlot(_slot((id, ep.nodeId)));
      }
    }
    unawaited(push());
  }

  /// Hands every direct Monitor credential of [spi] back ahead of deletion.
  void revokeServer(Spi spi) {
    if (_disposed) return;
    _deletingServers.add(spi.id);
    for (final ep in SpiRouteQuery.directMonitorEndpointsOf(spi)) {
      _slot((spi.id, ep.nodeId)).deleting = true;
    }
    for (final entry in _slots.entries) {
      if (entry.key.$1 == spi.id) entry.value.deleting = true;
    }
    _scheduleRevokeAll(spi);
  }

  /// Releases the selection guard after the store deletion settles.
  void finishServerDeletion(String id) {
    _deletingServers.remove(id);
    if (Stores.server.fetchOneRaw(id) == null) {
      final excluded = Stores.setting.watchExcludedServerIds.fetch();
      if (excluded.contains(id)) {
        Stores.setting.watchExcludedServerIds.put(
          excluded.where((excludedId) => excludedId != id).toList(),
        );
      }
    }
    for (final entry in List.of(_slots.entries)) {
      if (entry.key.$1 != id) continue;
      entry.value.deleting = false;
      _reconcileSlot(entry.value);
    }
  }

  void _revokeSelectedServers() {
    for (final id in syncedServerIds()) {
      final spi = Stores.server.fetchOneRaw(id);
      if (spi == null) continue;
      _scheduleRevokeAll(spi);
    }
  }

  /// Builds a [MonitorHttpCredential] for [ep] (or [endpointOverride]),
  /// attaching `fallbackAddr` ONLY when [spi] carries a recognized legacy
  /// primary/fallback pair of that same agent so minting and revoking a
  /// specific `clientId` can fall back to the alternate URL without ever
  /// sharing credentials across independent Monitor nodes.
  static MonitorHttpCredential _credentialFor(
    Spi spi,
    DirectMonitorEndpoint ep, {
    String? endpointOverride,
  }) {
    final eps = SpiRouteQuery.directMonitorEndpointsOf(spi);
    final first = eps.isNotEmpty ? eps.first : null;
    final second = eps.length > 1 ? eps[1] : null;
    final hasLegacyPair =
        first != null &&
        second != null &&
        SpiRouteQuery.isLegacyMonitorFallbackPair(spi.id, first, second);
    final override = endpointOverride?.trim();
    final targetAddr = (override != null && override.isNotEmpty)
        ? normalizeAgentEndpoint(override)
        : ep.endpoint;
    String? fallbackAddr;
    if (hasLegacyPair) {
      if (targetAddr == first.endpoint) {
        fallbackAddr = second.endpoint;
      } else if (targetAddr == second.endpoint) {
        fallbackAddr = first.endpoint;
      }
    }
    return MonitorHttpCredential(
      addr: targetAddr,
      fallbackAddr: fallbackAddr,
      pwd: ep.pwd,
      legacyUser: ep.legacyUser,
      certSha256: ep.certSha256,
      allowInsecure: ep.allowInsecure,
    );
  }

  Future<void> _revokeEndpoint(
    Spi spi,
    DirectMonitorEndpoint ep, {
    required String clientId,
    String? endpointOverride,
  }) async {
    if (_revokeEndpointToken case final revoke?) {
      await revoke(spi, ep, clientId, endpointOverride);
      return;
    }
    if (_revokeToken case final revokeToken?) {
      await revokeToken(spi, endpointOverride ?? ep.endpoint);
      return;
    }
    final credential = _credentialFor(
      spi,
      ep,
      endpointOverride: endpointOverride,
    );
    final client = MonitorHttpClient(credential, nodeId: ep.nodeId);
    try {
      await client.revokeWatchToken(clientId);
    } catch (e, s) {
      Loggers.app.warning(
        'Failed to revoke watch token for ${spi.id}:${ep.nodeId}',
        e,
        s,
      );
      rethrow;
    } finally {
      client.dispose();
    }
  }

  /// The payload as a pure function of the selection.
  ///
  /// Carries an `endpoints` list (one entry per ready direct `MonitorNode`
  /// with its own URL, pin, and token) AND preserves the legacy top-level
  /// single-endpoint fields from the first ready endpoint for older watch
  /// builds (#2107).
  @visibleForTesting
  static Map<String, dynamic> payloadFrom({
    required List<String> selectedIds,
    required Spi? Function(String id) lookup,
    Map<String, ScopedToken> tokens = const {},
    Map<ScopedEndpointSlotKey, ScopedToken>? endpointTokens,
    required int stamp,
  }) {
    final servers = <Map<String, dynamic>>[];
    for (final id in selectedIds) {
      final spi = lookup(id);
      if (spi == null) continue;
      final directEndpoints = SpiRouteQuery.directMonitorEndpointsOf(spi);
      if (directEndpoints.isEmpty) continue;

      final ready = <(DirectMonitorEndpoint, ScopedToken)>[];
      for (var i = 0; i < directEndpoints.length; i++) {
        final ep = directEndpoints[i];
        final tok = endpointTokens != null
            ? endpointTokens[(id, ep.nodeId)]
            : (i == 0 ? tokens[id] : null);
        if (tok == null || tok.isEmpty) continue;
        ready.add((ep, tok));
      }
      if (ready.isEmpty) continue;

      final (firstEp, firstTok) = ready.first;
      // Identify a recognized legacy primary/fallback pair from the configured
      // direct routes so publishing either ready member preserves the other
      // address of that same agent (never pairing independent MonitorNodes).
      final hasLegacyPair =
          directEndpoints.length > 1 &&
          SpiRouteQuery.isLegacyMonitorFallbackPair(
            spi.id,
            directEndpoints[0],
            directEndpoints[1],
          );
      final String? legacyFallbackUrl;
      if (!hasLegacyPair) {
        legacyFallbackUrl = null;
      } else if (firstEp.nodeId == directEndpoints[0].nodeId) {
        legacyFallbackUrl = directEndpoints[1].url;
      } else if (firstEp.nodeId == directEndpoints[1].nodeId) {
        legacyFallbackUrl = directEndpoints[0].url;
      } else {
        legacyFallbackUrl = null;
      }
      servers.add({
        'id': spi.id,
        'name': spi.name,
        'addr': firstEp.url,
        'fallbackAddr': ?legacyFallbackUrl,
        'token': firstTok.token,
        'expiresAt': firstTok.expiresAt,
        'certSha256': ?firstEp.certSha256,
        'allowInsecure': firstEp.allowInsecure,
        'endpoints': [
          for (final (ep, tok) in ready)
            {
              'nodeId': ep.nodeId,
              'addr': ep.url,
              'token': tok.token,
              'expiresAt': tok.expiresAt,
              'certSha256': ?ep.certSha256,
              'allowInsecure': ep.allowInsecure,
              if (tok.legacySlot) 'legacy': true,
            },
        ],
      });
    }

    return {
      'v': _payloadVersion,
      'ts': stamp,
      'servers': servers,
    };
  }

  @visibleForTesting
  Future<Map<String, dynamic>> handleWatchMessage(
    Map<String, dynamic> msg,
  ) => _onWatchAsked(msg);

  @visibleForTesting
  bool hasPendingRevokeFor(String serverId, {String? nodeId}) => nodeId != null
      ? (_slots[(serverId, nodeId)]?.hasPendingRevoke ?? false)
      : _slots.entries.any(
          (e) => e.key.$1 == serverId && e.value.hasPendingRevoke,
        );

  @visibleForTesting
  bool hasSlotFor(String serverId, {String? nodeId}) => nodeId != null
      ? _slots.containsKey((serverId, nodeId))
      : _slots.keys.any((k) => k.$1 == serverId);

  Future<Map<String, dynamic>> _onWatchAsked(Map<String, dynamic> msg) async {
    if (msg['action'] == 'ackContext') {
      final ok = handleWatchAck(msg);
      return {'acked': ok};
    }
    if (msg['action'] != 'requestData') return const {};

    final payload = await buildPayload(waitForMints: _mintWait);
    if (!_persistPendingLegacyBeforeWrite(payload)) return const {};
    _markDeliveredLegacyCleanups(payload);
    if (_writeContext case final writeContext?) {
      unawaited(
        writeContext(payload).then(
          (_) {},
          onError: (Object e, StackTrace s) =>
              Loggers.app.warning('Watch context refresh', e, s),
        ),
      );
    } else if (_wc case final wc?) {
      unawaited(
        wc.updateApplicationContext(payload).then(
          (_) {},
          onError: (Object e, StackTrace s) =>
              Loggers.app.warning('Watch context refresh', e, s),
        ),
      );
    }
    return payload;
  }

  Future<void> _setupOnce() {
    final existing = _ready;
    if (existing != null) return existing;
    final setup = _setup();
    _ready = setup;
    setup.catchError((Object _, StackTrace _) {
      if (identical(_ready, setup)) _ready = null;
    });
    return setup;
  }

  Future<void> _setup() async {
    final wc = WatchConnectivity();
    if (!await wc.isSupported) {
      wc.dispose();
      return;
    }
    _wc = wc;

    wc.messageResponder = _onWatchAsked;
    _messageSub = wc.messageStream.listen(handleWatchAck);
    _contextSub = wc.contextStream.listen(handleWatchAck);
    try {
      for (final ctx in await wc.receivedApplicationContexts) {
        handleWatchAck(ctx);
      }
    } catch (_) {}
    _activationSub = wc.activationStream.listen((event) {
      if (event['isActivated'] == true) unawaited(push());
    });
    _serverStoreSub = Stores.server.watch().listen((_) => _schedulePush());
    if (getIt.isRegistered<NodeStore>()) {
      _nodeStoreSub = Stores.node.watch().listen((_) => _schedulePush());
    }
    if (getIt.isRegistered<CredentialStore>()) {
      _credStoreSub = Stores.credential.watch().listen((_) => _schedulePush());
    }
  }

  void _schedulePush() {
    _pushDebouncer?.cancel();
    _pushDebouncer = Timer(_pushDebounce, () => unawaited(push()));
  }

  void dispose() {
    _disposed = true;
    _pushDebouncer?.cancel();
    _pushDebouncer = null;
    _pushes.cancelPending();
    for (final slot in _slots.values) {
      slot.dispose();
    }
    _slots.clear();
    _deletingServers.clear();
    _priorLegacyTokens.clear();
    _handledLegacyServers.clear();
    _ackedEndpointStamps.clear();
    for (final pending in _pendingLegacyCleanups.values) {
      pending.cancelTimer();
    }
    _pendingLegacyCleanups.clear();
    _discoveryRetryTimer?.cancel();
    _discoveryRetryTimer = null;
    _contextSeed = null;
    unawaited(_activationSub?.cancel());
    _activationSub = null;
    unawaited(_messageSub?.cancel());
    _messageSub = null;
    unawaited(_contextSub?.cancel());
    _contextSub = null;
    unawaited(_serverStoreSub?.cancel());
    _serverStoreSub = null;
    unawaited(_nodeStoreSub?.cancel());
    _nodeStoreSub = null;
    unawaited(_credStoreSub?.cancel());
    _credStoreSub = null;
    _wc?.dispose();
    _wc = null;
    _ready = null;
  }
}

enum _SlotPhase { idle, minting, active, revoking }

typedef _PersistedWatchLegacy = ({
  String endpoint,
  int expiresAt,
  String? replacementNodeId,
  int? deliveredStamp,
});

final class _PendingLegacyCleanup {
  _PendingLegacyCleanup({
    required this.spi,
    required this.endpoint,
    required this.legacyEndpoint,
    required this.replacementToken,
  });

  final Spi spi;
  final DirectMonitorEndpoint endpoint;
  final String legacyEndpoint;
  final String replacementToken;
  int? deliveredStamp;
  int attempts = 0;
  DateTime? deadline;
  bool inFlight = false;
  Timer? retryTimer;

  void cancelTimer() {
    retryTimer?.cancel();
    retryTimer = null;
  }
}

final class _PendingRevoke {
  _PendingRevoke({
    required this.spi,
    required this.endpoint,
    required this.clientId,
    required this.endpointOverride,
    required this.deadline,
  });

  final Spi spi;
  final DirectMonitorEndpoint endpoint;
  final String clientId;
  final String? endpointOverride;
  final DateTime deadline;
  int attempts = 0;

  Object get key => (
    clientId,
    endpoint.issueKey,
    endpointOverride ?? endpoint.endpoint,
  );
}

/// Per-`(serverId, nodeId)` token lifecycle state machine.
final class _EndpointTokenSlot {
  _EndpointTokenSlot(this.serverId, this.nodeId);

  final String serverId;
  final String nodeId;
  ScopedEndpointSlotKey get key => (serverId, nodeId);

  _SlotPhase phase = _SlotPhase.idle;
  ScopedToken? activeToken;
  Object? activeKey;
  DirectMonitorEndpoint? activeEndpoint;

  /// When seeded from a legacy `watch:$serverId` payload, keeps serving that
  /// token until a new `watch:$serverId:$nodeId` token is minted, then revokes
  /// the legacy one at [legacyEndpointToRevoke].
  String? legacyEndpointToRevoke;
  bool get needsLegacyUpgrade => legacyEndpointToRevoke != null;

  int revokeGen = 0;
  final pendingRevokes = <_PendingRevoke>[];
  Timer? retryTimer;
  var deleting = false;

  Future<void>? running;
  var dirty = false;

  bool get hasPendingRevoke => pendingRevokes.isNotEmpty;

  bool get isSettled =>
      !hasPendingRevoke && !deleting && activeToken == null && running == null;

  ScopedToken? usableToken({
    required Object key,
    required String endpoint,
    required DateTime now,
  }) {
    if (hasPendingRevoke || phase == _SlotPhase.revoking) return null;
    final token = activeToken;
    if (token == null || activeKey != key) return null;
    if (!token.servesEndpoint(endpoint, now)) return null;
    return token;
  }

  void seed({
    required ScopedToken token,
    required Object key,
    required DirectMonitorEndpoint endpoint,
  }) {
    activeToken = token;
    activeKey = key;
    activeEndpoint = endpoint;
    legacyEndpointToRevoke = null;
    phase = _SlotPhase.active;
  }

  void seedLegacy({
    required ScopedToken token,
    required Object key,
    required DirectMonitorEndpoint endpoint,
    required String legacyEndpoint,
  }) {
    activeToken = token;
    activeKey = key;
    activeEndpoint = endpoint;
    legacyEndpointToRevoke = legacyEndpoint;
    phase = _SlotPhase.active;
  }

  void activate({
    required ScopedToken token,
    required Object key,
    required DirectMonitorEndpoint endpoint,
  }) {
    activeToken = token;
    activeKey = key;
    activeEndpoint = endpoint;
    legacyEndpointToRevoke = null;
    phase = _SlotPhase.active;
  }

  void clearActive() {
    activeToken = null;
    activeKey = null;
    activeEndpoint = null;
    legacyEndpointToRevoke = null;
  }

  void requestRevoke(_PendingRevoke request, {DateTime? reusePendingAt}) {
    final key = request.key;
    final index = pendingRevokes.indexWhere((pending) => pending.key == key);
    if (reusePendingAt != null &&
        index >= 0 &&
        reusePendingAt.isBefore(pendingRevokes[index].deadline)) {
      return;
    }
    revokeGen++;
    clearActive();
    if (index < 0) {
      pendingRevokes.add(request);
    } else {
      pendingRevokes[index] = request;
      if (index == 0) {
        retryTimer?.cancel();
        retryTimer = null;
      }
    }
  }

  void dispose() {
    clearActive();
    retryTimer?.cancel();
    retryTimer = null;
    pendingRevokes.clear();
    phase = _SlotPhase.idle;
    dirty = false;
  }
}
