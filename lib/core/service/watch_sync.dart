import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/foundation.dart';
import 'package:server_box/core/diag.dart';
import 'package:server_box/core/monitor/http.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/service/scoped_token.dart';
import 'package:server_box/core/utils/coalesced.dart';
import 'package:server_box/data/model/server/monitor/agent_endpoint.dart';
import 'package:server_box/data/model/server/monitor/monitor_http_credential.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/store/credential.dart';
import 'package:server_box/data/store/node.dart';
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

  /// One instance for the whole app: [MethodChannel.setMethodCallHandler] keeps
  /// a single handler, so a second `WatchConnectivity` would silently take the
  /// callbacks over — including the responder the watch depends on.
  WatchConnectivity? _wc;

  StreamSubscription<Map<String, dynamic>>? _activationSub;
  StreamSubscription<dynamic>? _serverStoreSub;
  StreamSubscription<dynamic>? _nodeStoreSub;
  StreamSubscription<dynamic>? _credStoreSub;
  Timer? _pushDebouncer;
  late final _pushes = Coalesced(_pushOnce);

  /// Per-`(serverId, nodeId)` token state machines.
  final Map<ScopedEndpointSlotKey, _EndpointTokenSlot> _slots = {};

  /// Servers currently undergoing deletion; blocks mints across all their slots.
  final Set<String> _deletingServers = {};

  /// Legacy `watch:$serverId` revocations deferred until a context write
  /// containing the replacement per-node token succeeds durably, and kept
  /// active through bounded retries until DELETE succeeds.
  final Map<ScopedEndpointSlotKey, _PendingLegacyCleanup>
  _pendingLegacyCleanups = {};

  /// Legacy `watch:$serverId` tokens observed in prior delivered watch context
  /// (retained independently of exclusion so excluding a server before seeding
  /// or after a failed background cleanup DELETE still revokes its legacy
  /// token at the issuing endpoint).
  final Map<String, ScopedToken> _priorLegacyTokens = {};

  /// Server IDs whose legacy `watch:$serverId` token has been confirmed
  /// revoked by a successful DELETE in this run.
  final Set<String> _handledLegacyServers = {};
  var _priorContextRead = false;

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
    await _setupOnce();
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
      await writeContext(payload);
      if (!_disposed) _flushDeliveredLegacyCleanups(payload);
      return;
    }

    try {
      await _setupOnce();
    } catch (e, s) {
      Loggers.app.warning('Watch sync setup failed', e, s);
      return;
    }

    final wc = _wc;
    if (wc == null) return;
    final bool paired;
    try {
      paired = await wc.isPaired;
    } catch (e, s) {
      Loggers.app.warning('Watch paired check failed', e, s);
      return;
    }
    _paired = paired;
    if (!paired) {
      _revokeSelectedServers();
      return;
    }

    final payload = await buildPayload();
    if (_disposed) return;

    Diag.crumb(SbDiag.sync, 'watch push');
    try {
      await wc.updateApplicationContext(payload);
    } catch (e, s) {
      Loggers.app.warning('Failed to update watch application context', e, s);
      return;
    }
    if (!_disposed) _flushDeliveredLegacyCleanups(payload);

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

    if (waitForMints != null) {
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
        reconcile: waitForMints == null,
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
    return _contextSeed ??= _seedFromContext();
  }

  Future<void> _seedFromContext() async {
    final (:endpoints, :legacy) = await _existingTokens();
    if (_disposed) return;
    _priorContextRead = true;
    final activeLegacy = <String, ScopedToken>{
      for (final entry in legacy.entries)
        if (!_handledLegacyServers.contains(entry.key) &&
            !_hasActiveLegacyRevokeFor(entry.key))
          entry.key: entry.value,
    };
    for (final entry in activeLegacy.entries) {
      _priorLegacyTokens.putIfAbsent(entry.key, () => entry.value);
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
          legacyEndpoint: entry.value.endpoint,
        );
      } else {
        slot.seed(token: entry.value, key: ep.issueKey);
      }
    }

    // Track legacy cleanup targets even when the prior legacy token is expired
    // or inside its renewal window (so it must NOT be republished, yet must
    // still be revoked once the replacement per-node token is durably written).
    // Only bind to an endpoint that actually matches the legacy issuer URL so
    // an unrelated node's credentials are never sent to the old endpoint.
    final selectedSet = selectedIds.toSet();
    for (final entry in activeLegacy.entries) {
      final serverId = entry.key;
      if (!selectedSet.contains(serverId) ||
          _deletingServers.contains(serverId)) {
        continue;
      }
      final spi = Stores.server.fetchOneRaw(serverId);
      if (spi == null) continue;
      final eps = SpiRouteQuery.directMonitorEndpointsOf(spi);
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
    } else if (_priorContextRead) {
      if (_priorLegacyTokens[spi.id]?.endpoint == endpoint.endpoint) {
        _queueRevoke(
          slot,
          spi,
          endpoint,
          clientId: legacyWatchClientId(spi.id),
          endpointOverride: endpoint.endpoint,
        );
      }
    } else {
      // Context has not been seeded yet: inspect prior context to check if
      // this edited endpoint is the legacy `watch:$serverId` issuer, revoking
      // only on exact endpoint match so unrelated nodes are untouched.
      unawaited(_revokeLegacyEndpointFromPriorContext(spi, endpoint));
    }
    _reconcileSlot(slot);
  }

  Future<void> _revokeLegacyEndpointFromPriorContext(
    Spi spi,
    DirectMonitorEndpoint endpoint,
  ) async {
    final (endpoints: _, :legacy) = await _existingTokens();
    if (_disposed) return;
    _priorContextRead = true;
    for (final entry in legacy.entries) {
      if (_handledLegacyServers.contains(entry.key)) continue;
      _priorLegacyTokens.putIfAbsent(entry.key, () => entry.value);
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
        final fallbackEp = DirectMonitorEndpoint(
          nodeId: slot.nodeId,
          url: activeTok.endpoint,
          pwd: spi.monitor?.pwd,
          legacyUser: spi.monitor?.legacyUser,
          certSha256: spi.monitor?.certSha256,
          allowInsecure: spi.monitor?.allowInsecure ?? false,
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
      if (_priorContextRead) {
        final priorLegacy = _priorLegacyTokens[spi.id];
        if (priorLegacy != null) {
          _queuePriorLegacyRevoke(spi, endpoints, priorLegacy);
        }
      } else {
        // Context has not been seeded yet (e.g. server excluded immediately
        // after upgrade): read prior context independently of reuse
        // eligibility so any legacy `watch:$serverId` token is still revoked.
        unawaited(_revokeLegacyFromPriorContext(spi, endpoints));
      }
    }
  }

  void _queuePriorLegacyRevoke(
    Spi spi,
    List<DirectMonitorEndpoint> endpoints,
    ScopedToken legacyToken,
  ) {
    final matching = endpoints
        .where((e) => e.endpoint == legacyToken.endpoint)
        .firstOrNull;
    final target =
        matching ??
        endpoints.firstOrNull ??
        DirectMonitorEndpoint(
          nodeId: '',
          url: legacyToken.endpoint,
          pwd: spi.monitor?.pwd,
          legacyUser: spi.monitor?.legacyUser,
          certSha256: spi.monitor?.certSha256,
          allowInsecure: spi.monitor?.allowInsecure ?? false,
        );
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
    final (endpoints: _, :legacy) = await _existingTokens();
    if (_disposed) return;
    _priorContextRead = true;
    for (final entry in legacy.entries) {
      if (_handledLegacyServers.contains(entry.key)) continue;
      _priorLegacyTokens.putIfAbsent(entry.key, () => entry.value);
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

      slot.activate(token: minted.copyWith(legacySlot: false), key: key);

      // Defer revoking the pre-#2107 `watch:$serverId` token until a context
      // write containing this replacement per-node token succeeds durably, so
      // a failed delivery never leaves the watch with a 401 token.
      if (upgradingLegacy && legacyEndpointToRevoke != null) {
        final key = (spi.id, ep.nodeId);
        _pendingLegacyCleanups.remove(key)?.cancelTimer();
        _pendingLegacyCleanups[key] = _PendingLegacyCleanup(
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

  void _flushDeliveredLegacyCleanups(Map<String, dynamic> payload) {
    if (_pendingLegacyCleanups.isEmpty) return;
    final servers = payload['servers'];
    if (servers is! List) return;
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
    for (final entry in List.of(_pendingLegacyCleanups.entries)) {
      final key = entry.key;
      final pending = entry.value;
      if (delivered[key] != pending.replacementToken) continue;
      if (pending.inFlight || pending.retryTimer != null) continue;
      unawaited(_runLegacyCleanup(key, pending));
    }
  }

  /// Runs bounded retries for post-upgrade legacy `watch:$serverId` revocation
  /// without clearing the working replacement token. Keeps the legacy issuer
  /// tracked in [_priorLegacyTokens] if DELETE fails so excluding/deleting the
  /// server later still revokes the old credential.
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
    // keep the legacy endpoint recorded (and NOT marked handled) so a later
    // exclusion or deletion still revokes `watch:$serverId` once reachable.
    _pendingLegacyCleanups.remove(key);
    _priorLegacyTokens.putIfAbsent(
      key.$1,
      () => ScopedToken.held(
        endpoint: pending.legacyEndpoint,
        expiresAt: 0,
        legacySlot: true,
      ),
    );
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
        ep.toLegacyCredential(),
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
    })
  >
  _existingTokens() async {
    final endpoints = <ScopedEndpointSlotKey, ScopedToken>{};
    final legacy = <String, ScopedToken>{};
    try {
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
      return (endpoints: endpoints, legacy: legacy);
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
    final revocationEndpoint = endpointOverride?.trim();
    final credential = revocationEndpoint == null ||
            revocationEndpoint.isEmpty ||
            revocationEndpoint == ep.endpoint
        ? ep.toLegacyCredential()
        : MonitorHttpCredential(
            addr: revocationEndpoint,
            pwd: ep.pwd,
            legacyUser: ep.legacyUser,
            certSha256: ep.certSha256,
            allowInsecure: ep.allowInsecure,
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
      // Only expose a second direct endpoint in the legacy top-level
      // `fallbackAddr` field when both URLs are the derived primary/fallback
      // pair of the same legacy Monitor agent (never an independent second
      // MonitorNode, which does not share `firstEp`'s token store).
      final secondEp = directEndpoints.length > 1 ? directEndpoints[1] : null;
      final canShareLegacyFallback =
          secondEp != null &&
          SpiRouteQuery.isLegacyMonitorFallbackPair(spi.id, firstEp, secondEp);
      servers.add({
        'id': spi.id,
        'name': spi.name,
        'addr': firstEp.url,
        if (canShareLegacyFallback) 'fallbackAddr': secondEp.url,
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
    if (msg['action'] != 'requestData') return const {};

    final payload = await buildPayload(waitForMints: _mintWait);
    if (_writeContext case final writeContext?) {
      unawaited(
        writeContext(payload).then(
          (_) {
            if (!_disposed) _flushDeliveredLegacyCleanups(payload);
          },
          onError: (Object e, StackTrace s) =>
              Loggers.app.warning('Watch context refresh', e, s),
        ),
      );
    } else if (_wc case final wc?) {
      unawaited(
        wc.updateApplicationContext(payload).then(
          (_) {
            if (!_disposed) _flushDeliveredLegacyCleanups(payload);
          },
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
    for (final pending in _pendingLegacyCleanups.values) {
      pending.cancelTimer();
    }
    _pendingLegacyCleanups.clear();
    _contextSeed = null;
    unawaited(_activationSub?.cancel());
    _activationSub = null;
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

  void seed({required ScopedToken token, required Object key}) {
    activeToken = token;
    activeKey = key;
    legacyEndpointToRevoke = null;
    phase = _SlotPhase.active;
  }

  void seedLegacy({
    required ScopedToken token,
    required Object key,
    required String legacyEndpoint,
  }) {
    activeToken = token;
    activeKey = key;
    legacyEndpointToRevoke = legacyEndpoint;
    phase = _SlotPhase.active;
  }

  void activate({required ScopedToken token, required Object key}) {
    activeToken = token;
    activeKey = key;
    legacyEndpointToRevoke = null;
    phase = _SlotPhase.active;
  }

  void clearActive() {
    activeToken = null;
    activeKey = null;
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
