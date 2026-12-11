import 'dart:async';
import 'dart:convert';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/foundation.dart';
import 'package:server_box/core/chan.dart';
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
import 'package:sqlite3/sqlite3.dart';

/// Keeps the home-screen widgets' idea of the server list in step with this
/// app's, and gives them per-endpoint credentials to fetch with (#2107).
///
/// Only enabled direct `MonitorNode`s (`via == null`) are published; each
/// `(serverId, nodeId)` endpoint gets its own `widget:$serverId:$nodeId` token
/// so multiple direct URLs on one server never revoke each other. Legacy
/// top-level single-endpoint fields continue to carry the first endpoint for
/// older native widget builds.
final class WidgetSync {
  WidgetSync._()
    : _issueToken = null,
      _revokeToken = null,
      _issueEndpointToken = null,
      _revokeEndpointToken = null,
      _writePayload = null,
      _writePayloadAck = null,
      _readTokenState = null;

  @visibleForTesting
  WidgetSync.forTest({
    this._issueToken,
    this._revokeToken,
    this._issueEndpointToken,
    this._revokeEndpointToken,
    this._writePayload,
    this._writePayloadAck,
    this._readTokenState,
  });

  static final instance = WidgetSync._();

  /// Non-secret metadata stored in `sync_state` recording which `nodeId` a
  /// single-endpoint native widget token (`widget2:<hash>`) belongs to, so
  /// single-endpoint native builds (`widgetTokenState` without `nodeId`)
  /// do not re-mint or re-revoke `widget:$serverId` on every push.
  static const _upgradedMetaKey = 'local:widget_upgraded_slots';

  /// Non-secret metadata persisted in `sync_state` recording unrevoked legacy
  /// `widget:$serverId` issuers across failed DELETEs and restarts until
  /// revocation succeeds or the token expires.
  static const _pendingLegacyMetaKey = 'local:widget_pending_legacy_revokes';

  /// Bumped when the payload shape changes in a way the native side cannot
  /// read. Additive changes (such as `endpoints`) do not need it — both sides
  /// ignore keys they do not know.
  static const payloadVersion = 1;

  /// Coalesces the burst of store events one server/node edit produces.
  static const _pushDebounce = Duration(milliseconds: 500);

  StreamSubscription<dynamic>? _serverStoreSub;
  StreamSubscription<dynamic>? _nodeStoreSub;
  StreamSubscription<dynamic>? _credStoreSub;
  Timer? _pushDebouncer;
  late final _pushes = Coalesced(_pushOnce);

  final Future<ScopedToken> Function(Spi, String)? _issueToken;
  final Future<void> Function(Spi, MonitorHttpCredential)? _revokeToken;
  final Future<ScopedToken> Function(
    Spi,
    DirectMonitorEndpoint,
    String clientId,
  )?
  _issueEndpointToken;
  final Future<void> Function(
    Spi,
    DirectMonitorEndpoint,
    String clientId,
  )?
  _revokeEndpointToken;
  final Future<void> Function(String)? _writePayload;
  final Future<bool> Function(String)? _writePayloadAck;
  final Future<String?> Function()? _readTokenState;

  final _deletions = <String, Future<void>>{};
  final _edits = <ScopedEndpointSlotKey, Future<void>>{};

  /// The endpoint an edit's revoke covered, so the backstop leaves it alone.
  final _editedFrom = <ScopedEndpointSlotKey, String>{};

  /// Bumped by each edit, so a token minted before one is not published.
  final _editGens = <ScopedEndpointSlotKey, int>{};
  final _deletedDuringPush = <String>{};
  final _invalidatedSlots = <ScopedEndpointSlotKey>{};
  final _invalidatedServers = <String>{};

  bool get _supported =>
      _issueToken != null || _issueEndpointToken != null || isIOS || isAndroid;

  /// Direct Monitor endpoints consumed by native widget stores.
  ///
  /// Both Android and iOS widget stores persist a single primary endpoint per
  /// server (plus `fallbackAddr` when it is the derived legacy pair of that
  /// same agent), so issuing credentials only for the leading direct endpoint
  /// avoids minting unstored secondary tokens.
  static List<DirectMonitorEndpoint> _widgetEndpointsOf(Spi spi) {
    final eps = SpiRouteQuery.directMonitorEndpointsOf(spi);
    return eps.isEmpty ? const [] : [eps.first];
  }

  bool _canPublishServer(Spi spi) =>
      !_deletions.containsKey(spi.id) &&
      !_deletedDuringPush.contains(spi.id) &&
      _currentWidgetEndpointsOf(spi.id).isNotEmpty;

  bool _canPublishSlot(Spi spi, String nodeId) =>
      !_deletions.containsKey(spi.id) &&
      !_deletedDuringPush.contains(spi.id) &&
      _currentWidgetEndpointOf(spi.id, nodeId) != null;

  List<DirectMonitorEndpoint> _currentWidgetEndpointsOf(String serverId) {
    final spi = Stores.server.fetchOneRaw(serverId);
    if (spi == null) return const [];
    return _widgetEndpointsOf(spi);
  }

  DirectMonitorEndpoint? _currentWidgetEndpointOf(
    String serverId,
    String nodeId,
  ) {
    for (final ep in _currentWidgetEndpointsOf(serverId)) {
      if (ep.nodeId == nodeId) return ep;
    }
    return null;
  }

  Future<void> init() async {
    if (!_supported) return;
    _serverStoreSub ??= Stores.server.watch().listen((_) => _schedulePush());
    if (getIt.isRegistered<NodeStore>()) {
      _nodeStoreSub ??= Stores.node.watch().listen((_) => _schedulePush());
    }
    if (getIt.isRegistered<CredentialStore>()) {
      _credStoreSub ??= Stores.credential.watch().listen((_) => _schedulePush());
    }
    await push();
  }

  Future<void> push() {
    if (!_supported || _disposed) return Future.value();
    return _pushes();
  }

  Timer? _tokenStateRetryTimer;
  var _tokenStateRetryAttempts = 0;
  var _disposed = false;
  static const _maxTokenStateRetries = 5;

  void _scheduleTokenStateRetry() {
    if (_disposed ||
        _tokenStateRetryTimer != null ||
        _tokenStateRetryAttempts >= _maxTokenStateRetries) {
      return;
    }
    final delaySec = 2 << _tokenStateRetryAttempts;
    _tokenStateRetryAttempts++;
    _tokenStateRetryTimer = Timer(Duration(seconds: delaySec), () {
      _tokenStateRetryTimer = null;
      if (_disposed) return;
      unawaited(push());
    });
  }

  Future<void> _pushOnce() async {
    if (_disposed) return;
    _deletedDuringPush.clear();
    final mintedAt = <ScopedEndpointSlotKey, int>{};
    final legacyRevokesAfterPublish =
        <({
          Spi spi,
          DirectMonitorEndpoint endpoint,
          String replacementToken,
          int legacyExpiresAt,
        })>[];
    final servers = monitorServers();
    final (:endpoints, :legacy, :legacyRawAddrs, :readOk) =
        await _heldTokens();
    if (_disposed) return;
    if (!readOk) {
      // Never publish a replacement server list when native token state could
      // not be read: dropping or overwriting a server whose legacy issuer was
      // not discovered would permanently strand its `widget:<id>` token on the
      // agent. Retry with bounded backoff instead.
      _scheduleTokenStateRetry();
      return;
    }
    _tokenStateRetryAttempts = 0;
    _tokenStateRetryTimer?.cancel();
    _tokenStateRetryTimer = null;
    final tokens = reusableEndpointTokens(
      serverIds: servers.map((e) => e.id).toList(),
      lookup: Stores.server.fetchOneRaw,
      existing: endpoints,
      legacyExisting: legacy,
      now: DateTime.now(),
      invalidatedSlots: _invalidatedSlots,
      invalidatedServerIds: _invalidatedServers,
      endpointsOf: _widgetEndpointsOf,
    );

    for (final spi in servers) {
      if (!_canPublishServer(spi)) continue;
      final directEndpoints = _widgetEndpointsOf(spi);
      for (final ep in directEndpoints) {
        final slotKey = (spi.id, ep.nodeId);
        if (!_canPublishSlot(spi, ep.nodeId)) continue;
        final existingTok = tokens[slotKey];
        final upgradingLegacy = existingTok?.legacySlot ?? false;
        if (existingTok != null && !upgradingLegacy) continue;
        if (_edits.containsKey(slotKey)) continue;
        // Also track legacy `widget:$serverId` revocation when the native store
        // holds a due-for-renewal (within 14-day window) legacy token that was
        // intentionally excluded from `reusableEndpointTokens`.
        final heldLegacy = legacy[spi.id];
        final legacyEndpointToRevoke = upgradingLegacy
            ? existingTok!.endpoint
            : (heldLegacy != null && heldLegacy.endpoint == ep.endpoint
                  ? heldLegacy.endpoint
                  : null);

        final previous = endpoints[slotKey];
        if (previous != null &&
            previous.endpoint != ep.endpoint &&
            previous.endpoint != _editedFrom[slotKey]) {
          await _revokeEndpoint(
            spi,
            DirectMonitorEndpoint(
              nodeId: ep.nodeId,
              url: previous.endpoint,
              pwd: ep.pwd,
              legacyUser: ep.legacyUser,
              certSha256: ep.certSha256,
              allowInsecure: ep.allowInsecure,
            ),
            clientId: widgetClientId(spi.id, ep.nodeId),
          );
          if (!_canPublishSlot(spi, ep.nodeId)) continue;
        }
        try {
          final gen = _editGens[slotKey] ?? 0;
          final issued = await _issueAt(spi, ep);
          tokens[slotKey] = issued;
          mintedAt[slotKey] = gen;
          if (legacyEndpointToRevoke != null) {
            // Defer revoking legacy `widget:$serverId` until native storage
            // confirms persistence of a payload carrying this replacement.
            legacyRevokesAfterPublish.add((
              spi: spi,
              endpoint: DirectMonitorEndpoint(
                nodeId: ep.nodeId,
                url: legacyEndpointToRevoke,
                pwd: ep.pwd,
                legacyUser: ep.legacyUser,
                certSha256: ep.certSha256,
                allowInsecure: ep.allowInsecure,
              ),
              replacementToken: issued.token,
              legacyExpiresAt:
                  existingTok?.expiresAt ?? heldLegacy?.expiresAt ?? 0,
            ));
          }
        } catch (e, s) {
          Loggers.app.warning(
            'Issue widget token for ${spi.id}:${ep.nodeId}',
            e,
            s,
          );
        } finally {
          if (!_canPublishSlot(spi, ep.nodeId) ||
              _movedSince(spi, ep.nodeId, ep.endpoint)) {
            tokens.remove(slotKey);
            await _revokeEndpoint(
              spi,
              ep,
              clientId: widgetClientId(spi.id, ep.nodeId),
            );
          }
        }
      }
    }

    final stale = <ScopedEndpointSlotKey>{
      for (final MapEntry(:key, :value) in mintedAt.entries)
        if ((_editGens[key] ?? 0) != value) key,
    };
    stale.forEach(tokens.remove);

    // Re-read current server/endpoint state and revalidate every token against
    // the exact address about to be published, omitting any mismatched token
    // and scheduling a follow-up pass without blocking unchanged servers.
    final published = <Spi>[];
    var needsRefreshPass = false;
    for (final spi in servers) {
      if (!_canPublishServer(spi)) continue;
      final latest = Stores.server.fetchOneRaw(spi.id);
      if (latest == null) continue;
      final latestEps = _widgetEndpointsOf(latest);
      if (latestEps.isEmpty) continue;
      final ep = latestEps.first;
      final slotKey = (latest.id, ep.nodeId);
      final priorPrimaryNodeId = _widgetEndpointsOf(spi).firstOrNull?.nodeId;
      final tok = tokens[slotKey];
      if (tok != null && !tok.isEmpty && tok.endpoint != ep.endpoint) {
        tokens.remove(slotKey);
        stale.add(slotKey);
        needsRefreshPass = true;
      } else if (priorPrimaryNodeId != null &&
          priorPrimaryNodeId != ep.nodeId &&
          tok == null &&
          !_edits.containsKey(slotKey)) {
        // Primary direct Monitor node switched during this push: publish the
        // remaining servers now and schedule an immediate follow-up pass to
        // mint for the new primary node.
        needsRefreshPass = true;
      }
      published.add(latest);
    }

    try {
      // Write-ahead journal every native legacy issuer that this outgoing
      // payload will displace — whether by writing a replacement per-node
      // token OR by changing the primary endpoint address (e.g. reordering
      // routes from A,B to B,A). If journaling fails for a server, preserve
      // that server's existing native row (same address, no token) while
      // continuing to publish all unaffected servers.
      final nowSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      final preservedLegacyRows = <String, Map<String, dynamic>>{};
      final displacedLegacyAfterPublish =
          <
            ({
              Spi spi,
              String legacyEndpoint,
              int legacyExpiresAt,
              String? replacementNodeId,
            })
          >[];
      final removedLegacyAfterPublish =
          <({String serverId, String legacyEndpoint, int legacyExpiresAt})>[];
      final journaledLegacyServers = <String>{};
      final publishedPrimaryNodes = <String, String>{
        for (final spi in published)
          if (_widgetEndpointsOf(spi).firstOrNull case final ep?)
            spi.id: ep.nodeId,
      };
      for (final spi in published) {
        final eps = _widgetEndpointsOf(spi);
        if (eps.isEmpty) continue;
        final ep = eps.first;
        final slotKey = (spi.id, ep.nodeId);
        final heldLegacy = legacy[spi.id];
        if (heldLegacy == null) continue;
        if (heldLegacy.expiresAt > 0 && nowSec >= heldLegacy.expiresAt) {
          continue;
        }
        final tok = tokens[slotKey];
        final hasReplacement =
            !stale.contains(slotKey) &&
            tok != null &&
            !tok.isEmpty &&
            !tok.legacySlot;
        final changesEndpoint = ep.endpoint != heldLegacy.endpoint;
        if (!hasReplacement && !changesEndpoint) continue;
        final journaled = _upsertPendingLegacyMeta(
          spi.id,
          heldLegacy.endpoint,
          heldLegacy.expiresAt,
          confirmed: false,
          replacementNodeId: hasReplacement ? ep.nodeId : null,
          clearReplacementNodeId: !hasReplacement,
        );
        if (!journaled) {
          tokens.remove(slotKey);
          stale.add(slotKey);
          if (changesEndpoint) {
            final preservedAddr =
                legacyRawAddrs[spi.id] ?? heldLegacy.endpoint;
            preservedLegacyRows[spi.id] = {
              'id': spi.id,
              'name': spi.name,
              'addr': preservedAddr,
              'preserveStored': true,
              'expiresAt': 0,
              'endpoints': const <Map<String, dynamic>>[],
            };
          }
        } else {
          journaledLegacyServers.add(spi.id);
          if (changesEndpoint) {
            displacedLegacyAfterPublish.add((
              spi: spi,
              legacyEndpoint: heldLegacy.endpoint,
              legacyExpiresAt: heldLegacy.expiresAt,
              replacementNodeId: hasReplacement ? ep.nodeId : null,
            ));
          }
        }
      }
      // Also journal every native legacy issuer whose server is leaving
      // `published` (for example because its only direct Monitor route became
      // proxied or disabled) before native removes the row from disk.
      final publishedIdSet = published.map((s) => s.id).toSet();
      for (final entry in legacy.entries) {
        final serverId = entry.key;
        final heldLegacy = entry.value;
        if (publishedIdSet.contains(serverId) ||
            _deletions.containsKey(serverId) ||
            _deletedDuringPush.contains(serverId)) {
          continue;
        }
        if (heldLegacy.expiresAt > 0 && nowSec >= heldLegacy.expiresAt) {
          continue;
        }
        final journaled = _upsertPendingLegacyMeta(
          serverId,
          heldLegacy.endpoint,
          heldLegacy.expiresAt,
          confirmed: false,
          clearReplacementNodeId: true,
        );
        if (!journaled) {
          final preservedAddr = legacyRawAddrs[serverId] ?? heldLegacy.endpoint;
          final existingSpi = Stores.server.fetchOneRaw(serverId);
          preservedLegacyRows[serverId] = {
            'id': serverId,
            'name': existingSpi?.name ?? preservedAddr,
            'addr': preservedAddr,
            'preserveStored': true,
            'expiresAt': 0,
            'endpoints': const <Map<String, dynamic>>[],
          };
        } else {
          journaledLegacyServers.add(serverId);
          removedLegacyAfterPublish.add((
            serverId: serverId,
            legacyEndpoint: heldLegacy.endpoint,
            legacyExpiresAt: heldLegacy.expiresAt,
          ));
        }
      }
      for (final item in legacyRevokesAfterPublish) {
        final slotKey = (item.spi.id, item.endpoint.nodeId);
        if (stale.contains(slotKey)) continue;
        if (journaledLegacyServers.contains(item.spi.id)) continue;
        if (publishedPrimaryNodes[item.spi.id] != item.endpoint.nodeId) {
          continue;
        }
        final tok = tokens[slotKey];
        if (tok == null || tok.token != item.replacementToken) continue;
        final journaled = _upsertPendingLegacyMeta(
          item.spi.id,
          item.endpoint.endpoint,
          item.legacyExpiresAt,
          confirmed: false,
          replacementNodeId: item.endpoint.nodeId,
        );
        if (!journaled) {
          tokens.remove(slotKey);
          stale.add(slotKey);
        }
      }

      final payloadMap = payloadFrom(
        servers: published,
        endpointTokens: tokens,
      );
      if (preservedLegacyRows.isNotEmpty && payloadMap['servers'] is List) {
        final list = payloadMap['servers'] as List;
        final replacedIds = <String>{};
        for (var i = 0; i < list.length; i++) {
          final entry = list[i];
          if (entry is Map && preservedLegacyRows.containsKey(entry['id'])) {
            final id = entry['id'] as String;
            list[i] = preservedLegacyRows[id]!;
            replacedIds.add(id);
          }
        }
        for (final entry in preservedLegacyRows.entries) {
          if (!replacedIds.contains(entry.key)) {
            list.add(entry.value);
          }
        }
      }
      final emittedTokens = <ScopedEndpointSlotKey, String>{};
      final rawEntries = payloadMap['servers'];
      if (rawEntries is List) {
        for (final entry in rawEntries.whereType<Map<Object?, Object?>>()) {
          final serverId = entry['id'];
          final eps = entry['endpoints'];
          if (serverId is! String || eps is! List) continue;
          for (final ep in eps.whereType<Map<Object?, Object?>>()) {
            final nodeId = ep['nodeId'];
            final token = ep['token'];
            if (nodeId is String && token is String && token.isNotEmpty) {
              emittedTokens[(serverId, nodeId)] = token;
            }
          }
        }
      }
      final encoded = jsonEncode(payloadMap);
      final bool persisted;
      if (_writePayloadAck != null) {
        persisted = await _writePayloadAck(encoded);
      } else if (_writePayload != null) {
        await _writePayload(encoded);
        persisted = true;
      } else {
        persisted = await MethodChans.publishWidgetServers(encoded);
      }

      // When native reports partial persistence (`persisted == false`), consult
      // `widgetTokenState()` per slot so slots whose replacement token + nodeId
      // actually persisted on disk are recorded without re-minting (which would
      // invalidate their stored token on the agent), while failed slots stay
      // pending.
      final confirmedSlots = <ScopedEndpointSlotKey>{};
      if (persisted) {
        for (final spi in published) {
          final eps = _widgetEndpointsOf(spi);
          if (eps.isEmpty) continue;
          final ep = eps.first;
          final slotKey = (spi.id, ep.nodeId);
          final tok = tokens[slotKey];
          if (tok != null &&
              !tok.isEmpty &&
              !tok.legacySlot &&
              tok.endpoint == ep.endpoint) {
            confirmedSlots.add(slotKey);
          }
        }
      } else {
        Loggers.app.warning(
          'Native widget store reported partial or failed persistence; '
          'reconciling per-slot stored state',
        );
        final nativeNow = await _heldTokens(useUpgradedMetaFallback: false);
        for (final spi in published) {
          final eps = _widgetEndpointsOf(spi);
          if (eps.isEmpty) continue;
          final ep = eps.first;
          final slotKey = (spi.id, ep.nodeId);
          final stored = nativeNow.endpoints[slotKey];
          if (stored == null || stored.endpoint != ep.endpoint) continue;
          final tok = tokens[slotKey];
          final emittedNew = emittedTokens.containsKey(slotKey);
          final priorStored = endpoints[slotKey];
          if (emittedNew && priorStored != null) {
            // Slot was already upgraded before this push; native preserves the
            // prior nodeId + expiresAt on same-endpoint write failure, so only
            // treat this renewal/re-issue as confirmed if native's stored
            // expiry or endpoint actually advanced to match the new token.
            final newExp = tok?.expiresAt ?? 0;
            final advanced =
                (priorStored.endpoint != ep.endpoint) ||
                (newExp > 0 &&
                    newExp != priorStored.expiresAt &&
                    stored.expiresAt == newExp);
            if (!advanced) continue;
          }
          confirmedSlots.add(slotKey);
        }
      }

      if (!persisted && confirmedSlots.isEmpty) {
        // Complete failure (or native build without per-slot nodeId reporting):
        // skip upgrade metadata updates and legacy token revocations.
        return;
      }

      final publishedSlots = <ScopedEndpointSlotKey>{
        for (final spi in published)
          for (final ep in _widgetEndpointsOf(spi)) (spi.id, ep.nodeId),
      };
      final publishedIds = published.map((spi) => spi.id).toSet();

      // Record non-secret slot metadata for slots confirmed persisted.
      final existingMeta = _readUpgradedMeta();
      final upgradedForDisk =
          <String, ({String nodeId, String endpoint, int expiresAt})>{};
      for (final spi in published) {
        final eps = _widgetEndpointsOf(spi);
        if (eps.isEmpty) continue;
        final ep = eps.first;
        final slotKey = (spi.id, ep.nodeId);
        if (confirmedSlots.contains(slotKey)) {
          final tok = tokens[slotKey];
          upgradedForDisk[spi.id] = (
            nodeId: ep.nodeId,
            endpoint: ep.endpoint,
            expiresAt: tok?.expiresAt ?? existingMeta[spi.id]?.expiresAt ?? 0,
          );
        } else if (!persisted && existingMeta[spi.id] != null) {
          upgradedForDisk[spi.id] = existingMeta[spi.id]!;
        }
      }
      _writeUpgradedMeta(upgradedForDisk);

      // Promote confirmed legacy issuers in the write-ahead journal and fire
      // DELETE; unconfirmed entries stay ineligible for background DELETE until
      // native persistence is verified.
      final attemptedLegacyThisPass = <String>{};
      for (final item in legacyRevokesAfterPublish) {
        final slotKey = (item.spi.id, item.endpoint.nodeId);
        if (stale.contains(slotKey)) continue;
        if (!confirmedSlots.contains(slotKey)) continue;
        if (emittedTokens[slotKey] != item.replacementToken) continue;
        attemptedLegacyThisPass.add(item.spi.id);
        _upsertPendingLegacyMeta(
          item.spi.id,
          item.endpoint.endpoint,
          item.legacyExpiresAt,
          confirmed: true,
          replacementNodeId: item.endpoint.nodeId,
        );
        unawaited(
          _revokeLegacyAndClearPending(
            item.spi,
            item.endpoint,
          ),
        );
      }
      // Also confirm and revoke legacy issuers displaced by a primary endpoint
      // change (e.g. routes reordered from A,B to B,A) ONLY once a replacement
      // token for the new primary actually persisted on disk. When the new
      // primary was published without a token yet, keep the journaled legacy
      // issuer unconfirmed so deletion/edit still discovers it without revoking
      // the old token prematurely.
      for (final item in displacedLegacyAfterPublish) {
        if (attemptedLegacyThisPass.contains(item.spi.id)) continue;
        final repNodeId = item.replacementNodeId;
        if (repNodeId == null ||
            !confirmedSlots.contains((item.spi.id, repNodeId))) {
          continue;
        }
        attemptedLegacyThisPass.add(item.spi.id);
        _upsertPendingLegacyMeta(
          item.spi.id,
          item.legacyEndpoint,
          item.legacyExpiresAt,
          confirmed: true,
          replacementNodeId: repNodeId,
        );
        final match = _legacyRevokeTargetFor(item.spi, item.legacyEndpoint);
        if (match != null) {
          unawaited(_revokeLegacyAndClearPending(item.spi, match));
        }
      }
      // Confirm and revoke legacy issuers for servers that left `published`
      // once native persisted the updated server list without them.
      if (persisted) {
        for (final item in removedLegacyAfterPublish) {
          if (attemptedLegacyThisPass.contains(item.serverId)) continue;
          attemptedLegacyThisPass.add(item.serverId);
          _upsertPendingLegacyMeta(
            item.serverId,
            item.legacyEndpoint,
            item.legacyExpiresAt,
            confirmed: true,
          );
          final spi = Stores.server.fetchOneRaw(item.serverId);
          if (spi == null) continue;
          final match = _legacyRevokeTargetFor(spi, item.legacyEndpoint);
          if (match != null) {
            unawaited(_revokeLegacyAndClearPending(spi, match));
          }
        }
      }

      // Retry any confirmed (or post-crash native-verified) pending legacy
      // revocations without touching active working widget tokens.
      unawaited(
        _retryPendingLegacyCleanups(
          published,
          skipServerIds: attemptedLegacyThisPass,
        ),
      );

      bool slotSettled(ScopedEndpointSlotKey slotKey) =>
          !_deletedDuringPush.contains(slotKey.$1) &&
          !_edits.containsKey(slotKey) &&
          !stale.contains(slotKey) &&
          (!publishedSlots.contains(slotKey) ||
              (confirmedSlots.contains(slotKey) &&
                  tokens[slotKey]?.opaque == false));
      _invalidatedSlots.removeWhere(slotSettled);
      _editedFrom.removeWhere((slotKey, _) => slotSettled(slotKey));
      _invalidatedServers.removeWhere((id) {
        if (_deletedDuringPush.contains(id)) return false;
        if (!publishedIds.contains(id)) return true;
        final serverSlots = publishedSlots.where((k) => k.$1 == id);
        return serverSlots.isNotEmpty && serverSlots.every(slotSettled);
      });
    } catch (e, s) {
      Loggers.app.warning('Publish widget servers', e, s);
    } finally {
      if (needsRefreshPass) unawaited(push());
    }
  }

  bool _movedSince(Spi spi, String nodeId, String endpoint) {
    final slotKey = (spi.id, nodeId);
    if (_edits.containsKey(slotKey)) return true;
    final latest = _currentWidgetEndpointOf(spi.id, nodeId);
    return latest == null || latest.endpoint != endpoint;
  }

  /// Builds a [MonitorHttpCredential] for [ep], attaching `fallbackAddr` only
  /// when [spi] carries a recognized legacy primary/fallback pair of the same
  /// agent so fresh widget minting and revocation still succeed away from LAN
  /// without ever sharing credentials across independent Monitor nodes.
  static MonitorHttpCredential _credentialFor(
    Spi spi,
    DirectMonitorEndpoint ep,
  ) {
    final eps = SpiRouteQuery.directMonitorEndpointsOf(spi);
    final first = eps.isNotEmpty ? eps.first : null;
    final second = eps.length > 1 ? eps[1] : null;
    final fallbackAddr =
        first != null &&
            second != null &&
            first.nodeId == ep.nodeId &&
            first.endpoint == ep.endpoint &&
            SpiRouteQuery.isLegacyMonitorFallbackPair(spi.id, ep, second)
        ? second.endpoint
        : null;
    return MonitorHttpCredential(
      addr: ep.endpoint,
      fallbackAddr: fallbackAddr,
      pwd: ep.pwd,
      legacyUser: ep.legacyUser,
      certSha256: ep.certSha256,
      allowInsecure: ep.allowInsecure,
    );
  }

  Future<ScopedToken> _issueAt(Spi spi, DirectMonitorEndpoint ep) async {
    final clientId = widgetClientId(spi.id, ep.nodeId);
    if (_issueEndpointToken case final issue?) {
      return issue(spi, ep, clientId);
    }
    if (_issueToken case final issue?) return issue(spi, ep.endpoint);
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
  }

  /// The agent-side `client_id` a widget token is scoped to (#2107).
  ///
  /// When [nodeId] is supplied, scopes to a compact deterministic
  /// `widget2:<hash>` identifier (40 bytes, well under the agent's 128-byte
  /// cap), distinct from WatchSync's `watch2:` namespace.
  static String widgetClientId(String serverId, [String? nodeId]) =>
      scopedEndpointClientId('widget', serverId, nodeId);

  /// Legacy pre-#2107 single-slot `client_id` kept for upgrade revocation.
  static String legacyWidgetClientId(String serverId) => 'widget:$serverId';

  /// Servers a widget can show: those with at least one enabled direct
  /// `MonitorNode` (`via == null`).
  static List<Spi> monitorServers() => Stores.server
      .fetch()
      .where((e) => SpiRouteQuery.directMonitorEndpointsOf(e).isNotEmpty)
      .toList();

  Map<String, ({String nodeId, String endpoint, int expiresAt})>
  _readUpgradedMeta() {
    if (!getIt.isRegistered<ServerStore>()) return const {};
    try {
      final row = Stores.server.db
          .select('SELECT v FROM sync_state WHERE k = ? LIMIT 1;', [
            _upgradedMetaKey,
          ])
          .firstOrNull;
      if (row == null) return const {};
      final decoded = jsonDecode(row['v'] as String);
      if (decoded is! Map) return const {};
      final out = <String, ({String nodeId, String endpoint, int expiresAt})>{};
      for (final e in decoded.entries) {
        if (e.key is! String || e.value is! Map) continue;
        final m = e.value as Map;
        final nodeId = m['nodeId'];
        final endpoint = m['endpoint'];
        if (nodeId is! String || endpoint is! String) continue;
        out[e.key as String] = (
          nodeId: nodeId,
          endpoint: normalizeAgentEndpoint(endpoint),
          expiresAt: switch (m['expiresAt']) {
            final num v => v.toInt(),
            _ => 0,
          },
        );
      }
      return out;
    } on SqliteException {
      return const {};
    } catch (_) {
      return const {};
    }
  }

  void _writeUpgradedMeta(
    Map<String, ({String nodeId, String endpoint, int expiresAt})> meta,
  ) {
    if (!getIt.isRegistered<ServerStore>()) return;
    try {
      Stores.server.db.execute(
        'INSERT INTO sync_state (k, v) VALUES (?, ?) '
        'ON CONFLICT (k) DO UPDATE SET v = excluded.v;',
        [
          _upgradedMetaKey,
          jsonEncode({
            for (final e in meta.entries)
              e.key: {
                'nodeId': e.value.nodeId,
                'endpoint': e.value.endpoint,
                'expiresAt': e.value.expiresAt,
              },
          }),
        ],
      );
    } on SqliteException {
      // Historical fixtures may not have `sync_state`.
    }
  }

  Map<
    String,
    ({
      String endpoint,
      int expiresAt,
      bool confirmed,
      String? replacementNodeId,
    })
  >?
  _readPendingLegacyMeta() {
    if (!getIt.isRegistered<ServerStore>()) return const {};
    try {
      final row = Stores.server.db
          .select('SELECT v FROM sync_state WHERE k = ? LIMIT 1;', [
            _pendingLegacyMetaKey,
          ])
          .firstOrNull;
      if (row == null) return const {};
      final decoded = jsonDecode(row['v'] as String);
      if (decoded is! Map) return const {};
      final nowSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      final out =
          <
            String,
            ({
              String endpoint,
              int expiresAt,
              bool confirmed,
              String? replacementNodeId,
            })
          >{};
      var pruned = false;
      for (final e in decoded.entries) {
        if (e.key is! String || e.value is! Map) continue;
        final m = e.value as Map;
        final endpoint = m['endpoint'];
        if (endpoint is! String || endpoint.isEmpty) continue;
        final expiresAt = switch (m['expiresAt']) {
          final num v => v.toInt(),
          _ => 0,
        };
        final serverExists =
            !getIt.isRegistered<ServerStore>() ||
            Stores.server.fetchOneRaw(e.key as String) != null;
        if ((!serverExists && !_deletions.containsKey(e.key)) ||
            (expiresAt > 0 && nowSec >= expiresAt)) {
          pruned = true;
          continue;
        }
        final repNodeId = m['replacementNodeId'];
        out[e.key as String] = (
          endpoint: normalizeAgentEndpoint(endpoint),
          expiresAt: expiresAt,
          confirmed: m['confirmed'] != false,
          replacementNodeId: repNodeId is String && repNodeId.isNotEmpty
              ? repNodeId
              : null,
        );
      }
      if (pruned) _writePendingLegacyMeta(out);
      return out;
    } catch (e, s) {
      Loggers.app.warning('Failed to read pending widget legacy meta', e, s);
      return null;
    }
  }

  bool _writePendingLegacyMeta(
    Map<
      String,
      ({
        String endpoint,
        int expiresAt,
        bool confirmed,
        String? replacementNodeId,
      })
    >
    meta,
  ) {
    if (!getIt.isRegistered<ServerStore>()) return true;
    try {
      if (meta.isEmpty) {
        Stores.server.db.execute(
          'DELETE FROM sync_state WHERE k = ?;',
          [_pendingLegacyMetaKey],
        );
        return true;
      }
      Stores.server.db.execute(
        'INSERT INTO sync_state (k, v) VALUES (?, ?) '
        'ON CONFLICT (k) DO UPDATE SET v = excluded.v;',
        [
          _pendingLegacyMetaKey,
          jsonEncode({
            for (final e in meta.entries)
              e.key: {
                'endpoint': e.value.endpoint,
                'expiresAt': e.value.expiresAt,
                'confirmed': e.value.confirmed,
                'replacementNodeId': ?e.value.replacementNodeId,
              },
          }),
        ],
      );
      return true;
    } catch (e, s) {
      Loggers.app.warning('Failed to persist pending widget legacy meta', e, s);
      return false;
    }
  }

  bool _upsertPendingLegacyMeta(
    String serverId,
    String endpoint,
    int expiresAt, {
    required bool confirmed,
    String? replacementNodeId,
    bool clearReplacementNodeId = false,
  }) {
    final read = _readPendingLegacyMeta();
    if (read == null) return false;
    final normalized = normalizeAgentEndpoint(endpoint);
    final existing = Map.of(read);
    final prev = existing[serverId];
    final next = (
      endpoint: normalized,
      expiresAt: expiresAt,
      confirmed: confirmed || (prev?.confirmed ?? false),
      replacementNodeId: clearReplacementNodeId
          ? null
          : (replacementNodeId ?? prev?.replacementNodeId),
    );
    if (prev == next) return true;
    existing[serverId] = next;
    return _writePendingLegacyMeta(existing);
  }

  void _removePendingLegacyMeta(String serverId) {
    final read = _readPendingLegacyMeta();
    if (read == null) return;
    final existing = Map.of(read);
    if (existing.remove(serverId) != null) {
      _writePendingLegacyMeta(existing);
    }
  }

  final _legacyCleanupInFlight = <String>{};

  Future<void> _revokeLegacyAndClearPending(
    Spi spi,
    DirectMonitorEndpoint ep,
  ) async {
    if (!_legacyCleanupInFlight.add(spi.id)) return;
    try {
      final ok = await _revokeEndpoint(
        spi,
        ep,
        clientId: legacyWidgetClientId(spi.id),
      );
      if (ok) _removePendingLegacyMeta(spi.id);
    } finally {
      _legacyCleanupInFlight.remove(spi.id);
    }
  }

  Future<void> _retryPendingLegacyCleanups(
    List<Spi> servers, {
    Set<String> skipServerIds = const {},
  }) async {
    final pending = _readPendingLegacyMeta();
    if (pending == null || pending.isEmpty) return;
    final hasUnconfirmed = pending.values.any((e) => !e.confirmed);
    final nativeHeld = hasUnconfirmed
        ? await _heldTokens(useUpgradedMetaFallback: false)
        : null;
    final byId = {for (final s in servers) s.id: s};
    for (final entry in pending.entries) {
      final serverId = entry.key;
      final record = entry.value;
      if (skipServerIds.contains(serverId) ||
          _legacyCleanupInFlight.contains(serverId) ||
          _deletions.containsKey(serverId)) {
        continue;
      }
      var eligible = record.confirmed;
      if (!eligible && nativeHeld != null) {
        final repNodeId = record.replacementNodeId;
        final stored = repNodeId != null
            ? nativeHeld.endpoints[(serverId, repNodeId)]
            : nativeHeld.endpoints.entries
                  .where((e) => e.key.$1 == serverId)
                  .map((e) => e.value)
                  .firstOrNull;
        final removedFromNative =
            nativeHeld.readOk &&
            !byId.containsKey(serverId) &&
            !nativeHeld.legacy.containsKey(serverId) &&
            !nativeHeld.endpoints.keys.any((k) => k.$1 == serverId);
        if (stored != null || removedFromNative) {
          eligible = true;
          _upsertPendingLegacyMeta(
            serverId,
            record.endpoint,
            record.expiresAt,
            confirmed: true,
            replacementNodeId: stored != null ? repNodeId : null,
            clearReplacementNodeId: stored == null,
          );
        }
      }
      if (!eligible) continue;
      final spi = byId[serverId] ?? Stores.server.fetchOneRaw(serverId);
      if (spi == null) continue;
      final match = _legacyRevokeTargetFor(spi, record.endpoint);
      if (match == null) continue;
      unawaited(_revokeLegacyAndClearPending(spi, match));
    }
  }

  /// Resolves credentials for revoking a legacy `widget:$serverId` token at
  /// [legacyEndpoint], supporting servers whose direct Monitor route was
  /// switched to proxied or disabled (without borrowing unrelated nodes'
  /// credentials).
  static DirectMonitorEndpoint? _legacyRevokeTargetFor(
    Spi spi,
    String legacyEndpoint,
  ) {
    final direct = SpiRouteQuery.directMonitorEndpointsOf(spi)
        .where((e) => e.endpoint == legacyEndpoint)
        .firstOrNull;
    if (direct != null) return direct;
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
          legacyUser: spi.monitorHttp?.legacyUser,
          certSha256: node.certSha256,
          allowInsecure: node.allowInsecure,
        );
      }
    }
    final legacyMon = spi.monitor;
    if (legacyMon != null) {
      final normAddr = normalizeAgentEndpoint(legacyMon.addr);
      final normFb = legacyMon.fallbackAddr != null
          ? normalizeAgentEndpoint(legacyMon.fallbackAddr!)
          : '';
      if (normAddr == legacyEndpoint || normFb == legacyEndpoint) {
        return DirectMonitorEndpoint(
          nodeId: '',
          url: legacyEndpoint,
          pwd: legacyMon.pwd,
          legacyUser: legacyMon.legacyUser,
          certSha256: legacyMon.certSha256,
          allowInsecure: legacyMon.allowInsecure,
        );
      }
    }
    return null;
  }

  Future<String?> _readNativeTokenState() async {
    try {
      if (_readTokenState case final reader?) return await reader();
      if (_writePayload != null || _writePayloadAck != null) {
        // Pure in-memory test harness with no native channel reader configured.
        return '[]';
      }
      return await MethodChans.widgetTokenState();
    } catch (e, s) {
      Loggers.app.info('Could not read the widget token state', e, s);
      return null;
    }
  }

  /// Resolves whether native widget storage or persisted pending cleanup
  /// metadata holds an unrevoked legacy `widget:$serverId` token, returning
  /// its normalized issuing endpoint or null.
  Future<String?> _liveLegacyEndpointFor(String serverId) async {
    final pending = _readPendingLegacyMeta()?[serverId];
    if (pending != null) return pending.endpoint;
    final raw = await _readNativeTokenState();
    if (raw == null || raw.isEmpty) return null;
    final upgradedMeta = _readUpgradedMeta();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return null;
      for (final entry in decoded.whereType<Map<Object?, Object?>>()) {
        final id = entry['id'];
        final endpoint = entry['endpoint'];
        if (id != serverId || endpoint is! String) continue;
        final nodeId = entry['nodeId'];
        if (nodeId is String && nodeId.isNotEmpty) return null;
        final normalized = normalizeAgentEndpoint(endpoint);
        final upgraded = upgradedMeta[serverId];
        if (upgraded != null && upgraded.endpoint == normalized) return null;
        return normalized;
      }
    } catch (_) {}
    return null;
  }

  Future<
    ({
      Map<ScopedEndpointSlotKey, ScopedToken> endpoints,
      Map<String, ScopedToken> legacy,
      Map<String, String> legacyRawAddrs,
      bool readOk,
    })
  >
  _heldTokens({bool useUpgradedMetaFallback = true}) async {
    final endpoints = <ScopedEndpointSlotKey, ScopedToken>{};
    final legacy = <String, ScopedToken>{};
    final legacyRawAddrs = <String, String>{};
    final upgradedMeta = useUpgradedMetaFallback
        ? _readUpgradedMeta()
        : const <String, ({String nodeId, String endpoint, int expiresAt})>{};
    final raw = await _readNativeTokenState();
    var readOk = false;
    if (raw != null) {
      if (raw.isEmpty) {
        readOk = true;
      } else {
        try {
          final decoded = jsonDecode(raw);
          if (decoded is List) {
            readOk = true;
            for (final entry in decoded.whereType<Map<Object?, Object?>>()) {
              final id = entry['id'];
              final endpoint = entry['endpoint'];
              if (id is! String || endpoint is! String) continue;
              final normalized = normalizeAgentEndpoint(endpoint);
              final expiresAt = switch (entry['expiresAt']) {
                final num v => v.toInt(),
                _ => 0,
              };
              final nodeId = entry['nodeId'];
              if (nodeId is String && nodeId.isNotEmpty) {
                endpoints[(id, nodeId)] = ScopedToken.held(
                  endpoint: normalized,
                  expiresAt: expiresAt,
                );
              } else {
                // Single-endpoint native store confirmed a live credential for
                // `id` at `normalized`. If local metadata confirms it was already
                // minted under `widget2:...`, treat it as upgraded so subsequent
                // pushes do not re-mint or re-revoke `widget:$id`.
                final upgraded = upgradedMeta[id];
                if (upgraded != null && upgraded.endpoint == normalized) {
                  endpoints[(id, upgraded.nodeId)] = ScopedToken.held(
                    endpoint: normalized,
                    expiresAt: expiresAt,
                  );
                } else {
                  legacy[id] = ScopedToken.held(
                    endpoint: normalized,
                    expiresAt: expiresAt,
                    legacySlot: true,
                  );
                  legacyRawAddrs[id] = endpoint;
                }
              }
            }
          }
        } catch (e, s) {
          Loggers.app.info('Could not decode the widget token state', e, s);
        }
      }
    }
    return (
      endpoints: endpoints,
      legacy: legacy,
      legacyRawAddrs: legacyRawAddrs,
      readOk: readOk,
    );
  }

  /// The payload as a pure function of its inputs.
  ///
  /// Publishes the primary direct `MonitorNode` consumed by native widget
  /// stores (plus `fallbackAddr` when the second endpoint is the derived legacy
  /// pair of the same agent). Every token is revalidated against the resolved
  /// endpoint immediately before serialization so a token minted for an older
  /// address is never emitted for a different endpoint (#2107).
  @visibleForTesting
  static Map<String, dynamic> payloadFrom({
    required List<Spi> servers,
    Map<String, ScopedToken> tokens = const {},
    Map<ScopedEndpointSlotKey, ScopedToken>? endpointTokens,
  }) {
    final ordered = [...servers]
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final entries = <Map<String, dynamic>>[];
    for (final spi in ordered) {
      final directEndpoints = SpiRouteQuery.directMonitorEndpointsOf(spi);
      if (directEndpoints.isEmpty) continue;
      final firstEp = directEndpoints.first;
      final rawFirstToken = endpointTokens != null
          ? endpointTokens[(spi.id, firstEp.nodeId)]
          : tokens[spi.id];
      final firstToken =
          rawFirstToken != null && rawFirstToken.endpoint == firstEp.endpoint
          ? rawFirstToken
          : null;
      final secondEp = directEndpoints.length > 1 ? directEndpoints[1] : null;
      final canShareLegacyFallback =
          secondEp != null &&
          SpiRouteQuery.isLegacyMonitorFallbackPair(spi.id, firstEp, secondEp);
      entries.add({
        'id': spi.id,
        'name': spi.name,
        'addr': firstEp.endpoint,
        if (canShareLegacyFallback) 'fallbackAddr': secondEp.endpoint,
        if (firstToken != null && !firstToken.isEmpty && !firstToken.opaque)
          'token': firstToken.token,
        'expiresAt': firstToken?.expiresAt ?? 0,
        'certSha256': ?firstEp.certSha256,
        'allowInsecure': firstEp.allowInsecure,
        'endpoints': [
          {
            'nodeId': firstEp.nodeId,
            'addr': firstEp.endpoint,
            if (firstToken != null && !firstToken.isEmpty && !firstToken.opaque)
              'token': firstToken.token,
            'expiresAt': firstToken?.expiresAt ?? 0,
            'certSha256': ?firstEp.certSha256,
            'allowInsecure': firstEp.allowInsecure,
          },
        ],
      });
    }

    return {'v': payloadVersion, 'servers': entries};
  }

  void _schedulePush() {
    _pushDebouncer?.cancel();
    _pushDebouncer = Timer(_pushDebounce, () => unawaited(push()));
  }

  /// Revokes a single `(old.id, ep.nodeId)` widget token ahead of the next
  /// mint for that endpoint without disrupting other endpoints on [old].
  void revokeEndpoint(Spi old, DirectMonitorEndpoint ep) {
    if (!_supported) return;
    final slotKey = (old.id, ep.nodeId);
    _editGens.update(slotKey, (gen) => gen + 1, ifAbsent: () => 1);
    _invalidatedSlots.add(slotKey);
    _editedFrom[slotKey] = ep.endpoint;
    final legacyCheck = _liveLegacyEndpointFor(old.id);
    late final Future<void> revoke;
    revoke = Future.wait<void>([
      ?_edits[slotKey],
      _revokeEndpoint(
        old,
        ep,
        clientId: widgetClientId(old.id, ep.nodeId),
      ),
      () async {
        final legacyEp = await legacyCheck;
        if (legacyEp == ep.endpoint) {
          final ok = await _revokeEndpoint(
            old,
            ep,
            clientId: legacyWidgetClientId(old.id),
          );
          if (ok) _removePendingLegacyMeta(old.id);
        }
      }(),
    ]).then<void>((_) {
      if (!identical(_edits[slotKey], revoke)) return;
      _edits.remove(slotKey);
      if (_currentWidgetEndpointsOf(old.id).isNotEmpty) unawaited(push());
    });
    _edits[slotKey] = revoke;
  }

  /// Revokes every direct Monitor endpoint of [old] ahead of the next mint.
  void revokeEditedServer(Spi old) {
    if (!_supported) return;
    final endpoints = SpiRouteQuery.directMonitorEndpointsOf(old);
    for (final ep in endpoints) {
      revokeEndpoint(old, ep);
    }
  }

  /// Guards current and future pushes and starts revocation in the background.
  void Function() beginServerDeletion(Spi spi) {
    if (!_supported) return () {};
    final id = spi.id;
    _deletedDuringPush.add(id);
    _invalidatedServers.add(id);
    final endpoints = SpiRouteQuery.directMonitorEndpointsOf(spi);
    for (final ep in endpoints) {
      _invalidatedSlots.add((id, ep.nodeId));
    }
    final legacyCheck = _liveLegacyEndpointFor(id);
    final revoke = Future.wait<void>([
      ?_deletions[id],
      for (final ep in endpoints)
        _revokeEndpoint(
          spi,
          ep,
          clientId: widgetClientId(spi.id, ep.nodeId),
        ),
      () async {
        final legacyEp = await legacyCheck;
        if (legacyEp == null) return;
        final match = _legacyRevokeTargetFor(spi, legacyEp);
        if (match == null) return;
        final ok = await _revokeEndpoint(
          spi,
          match,
          clientId: legacyWidgetClientId(spi.id),
        );
        if (ok) _removePendingLegacyMeta(spi.id);
      }(),
    ]).then<void>((_) {});
    _deletions[id] = revoke;
    return () {
      unawaited(
        revoke.then((_) {
          if (!identical(_deletions[id], revoke)) return;
          _deletions.remove(id);
          if (_currentWidgetEndpointsOf(id).isNotEmpty) unawaited(push());
        }),
      );
    };
  }

  Future<bool> _revokeEndpoint(
    Spi spi,
    DirectMonitorEndpoint ep, {
    required String clientId,
  }) async {
    MonitorHttpClient? client;
    try {
      if (_revokeEndpointToken case final revoke?) {
        await revoke(spi, ep, clientId);
        return true;
      }
      if (_revokeToken case final revoke?) {
        await revoke(spi, ep.toLegacyCredential());
        return true;
      }
      client = MonitorHttpClient(_credentialFor(spi, ep), nodeId: ep.nodeId);
      await client.revokeWatchToken(clientId);
      return true;
    } catch (e, s) {
      Loggers.app.warning(
        'Revoke widget token for ${spi.id}:${ep.nodeId}',
        e,
        s,
      );
      return false;
    } finally {
      client?.dispose();
    }
  }

  void dispose() {
    _disposed = true;
    _tokenStateRetryTimer?.cancel();
    _tokenStateRetryTimer = null;
    _pushDebouncer?.cancel();
    _pushDebouncer = null;
    _pushes.cancelPending();
    unawaited(_serverStoreSub?.cancel());
    _serverStoreSub = null;
    unawaited(_nodeStoreSub?.cancel());
    _nodeStoreSub = null;
    unawaited(_credStoreSub?.cancel());
    _credStoreSub = null;
  }
}
