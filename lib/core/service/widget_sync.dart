import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/foundation.dart';
import 'package:server_box/core/chan.dart';
import 'package:server_box/core/route/node_dialers.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/service/scoped_token.dart';
import 'package:server_box/core/utils/coalesced.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/monitor/agent_endpoint.dart';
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
/// `(installationId, serverId, nodeId)` endpoint gets its own `widget3:<hash>`
/// token so multiple direct URLs on one server and multiple synced
/// installations (e.g. iPhone + Mac) never revoke each other. Legacy
/// single-slot `widget:$serverId` and superseded per-installation `widget3:`
/// slots held locally are migrated to the current `widget3:` and revoked once
/// native persistence is confirmed; shared cross-device `widget2:<hash>` slots
/// are left to expire naturally so staggered upgrades never revoke another
/// installation's live credential. Legacy top-level single-endpoint fields
/// continue to carry the first endpoint for older native widget builds.
typedef _UpgradedSlotMeta = ({
  String nodeId,
  String endpoint,
  int expiresAt,
  String? installationId,
});

typedef _PendingLegacyKey = (String serverId, String clientId);

typedef _PendingLegacyMeta = ({
  String serverId,
  String clientId,
  String? legacyNodeId,
  String endpoint,
  int expiresAt,
  bool confirmed,
  String? replacementNodeId,
});

final class WidgetSync {
  WidgetSync._()
    : _issueToken = null,
      _revokeToken = null,
      _issueEndpointToken = null,
      _revokeEndpointToken = null,
      _writePayload = null,
      _writePayloadAck = null,
      _readTokenState = null,
      _installationIdOverride = null;

  @visibleForTesting
  WidgetSync.forTest({
    this._issueToken,
    this._revokeToken,
    this._issueEndpointToken,
    this._revokeEndpointToken,
    this._writePayload,
    this._writePayloadAck,
    this._readTokenState,
    String? installationId,
  }) : _installationIdOverride = installationId;

  static final instance = WidgetSync._();

  /// Per-installation identifier stored locally in `sync_state` (never synced)
  /// so synced devices (e.g. iPhone + Mac) mint disjoint `widget3:` slots.
  static const _installationIdKey = 'local:widget_installation_id';

  /// Non-secret metadata stored in `sync_state` recording which `(nodeId,
  /// installationId)` a stored widget token belongs to, so single-endpoint
  /// native builds and per-node builds can distinguish current `widget3:`
  /// slots from legacy `widget:` and `widget2:` slots without re-minting or
  /// re-revoking on every push.
  static const _upgradedMetaKey = 'local:widget_upgraded_slots';

  /// Non-secret metadata persisted in `sync_state` recording unrevoked legacy
  /// `widget:$serverId` / `widget2:<hash>` issuers across failed DELETEs and
  /// restarts until revocation succeeds or the token expires.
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
  final Future<void> Function(Spi, DirectMonitorEndpoint)? _revokeToken;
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
  final String? _installationIdOverride;
  String? _persistedInstallationId;
  String? _ephemeralInstallationId;

  final _deletionGuards = <String, Set<Object>>{};
  final _guardedDuringPush = <String>{};
  final _deletionSnapshots =
      <
        String,
        ({
          List<DirectMonitorEndpoint> directEndpoints,
          List<DirectMonitorEndpoint> allMonitorEndpoints,
        })
      >{};
  final _deletions = <String, Future<void>>{};
  final _edits = <ScopedEndpointSlotKey, Future<void>>{};

  /// The revokes in flight, settled: for a test that must not tear its
  /// stores down under one. Loops until no newly queued slot revokes remain.
  @visibleForTesting
  Future<void> get editsSettledForTest async {
    while (_edits.isNotEmpty) {
      await Future.wait(_edits.values.toList());
    }
  }

  /// The endpoint an edit's revoke covered, so the backstop leaves it alone.
  final _editedFrom = <ScopedEndpointSlotKey, String>{};

  /// Bumped by each edit, so a token minted before one is not published.
  final _editGens = <ScopedEndpointSlotKey, int>{};
  final _deletedDuringPush = <String>{};
  final _invalidatedSlots = <ScopedEndpointSlotKey>{};
  final _invalidatedServers = <String>{};

  bool get _supported =>
      _issueToken != null ||
      _issueEndpointToken != null ||
      _revokeToken != null ||
      _revokeEndpointToken != null ||
      isIOS ||
      isMacOS ||
      isAndroid;

  bool _isDeleting(String serverId) =>
      _deletionGuards.containsKey(serverId) || _deletions.containsKey(serverId);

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
      !_isDeleting(spi.id) &&
      !_deletedDuringPush.contains(spi.id) &&
      _currentWidgetEndpointsOf(spi.id).isNotEmpty;

  bool _canPublishSlot(Spi spi, String nodeId) =>
      !_isDeleting(spi.id) &&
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
  Timer? _publishRetryTimer;
  var _publishRetryAttempts = 0;
  var _disposed = false;
  static const _maxTokenStateRetries = 5;
  static const _maxPublishRetries = 5;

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

  void _schedulePublishRetry() {
    if (_disposed ||
        _publishRetryTimer != null ||
        _publishRetryAttempts >= _maxPublishRetries) {
      return;
    }
    final delaySec = 2 << _publishRetryAttempts;
    _publishRetryAttempts++;
    _publishRetryTimer = Timer(Duration(seconds: delaySec), () {
      _publishRetryTimer = null;
      if (_disposed) return;
      unawaited(push());
    });
  }

  Future<void> _pushOnce() async {
    if (_disposed) return;
    _deletedDuringPush.clear();
    final mintedAt = <ScopedEndpointSlotKey, int>{};
    final mintedInstallIds = <ScopedEndpointSlotKey, String>{};
    final legacyRevokesAfterPublish =
        <({
          Spi spi,
          DirectMonitorEndpoint endpoint,
          String replacementToken,
          String legacyClientId,
          String? legacyNodeId,
          int legacyExpiresAt,
        })>[];
    final servers = monitorServers();
    final (
      :endpoints,
      :rawNativeEndpoints,
      :legacy,
      :legacyClientIds,
      :legacyNodeIds,
      :legacyRawAddrs,
      :installId,
      :readOk,
    ) = await _heldTokens();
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
      if (!_canPublishServer(spi)) {
        if (_deletionGuards.containsKey(spi.id)) {
          _guardedDuringPush.add(spi.id);
        }
        continue;
      }
      final directEndpoints = _widgetEndpointsOf(spi);
      for (final ep in directEndpoints) {
        final slotKey = (spi.id, ep.nodeId);
        if (!_canPublishSlot(spi, ep.nodeId)) continue;
        final existingTok = tokens[slotKey];
        final upgradingLegacy = existingTok?.legacySlot ?? false;
        if (existingTok != null && !upgradingLegacy) continue;
        if (_edits.containsKey(slotKey)) continue;
        // Also track legacy `widget:$serverId` / superseded `widget3:<hash>`
        // revocation when the native store holds a due-for-renewal (within
        // 14-day window) legacy token that was intentionally excluded from
        // `reusableEndpointTokens`. Shared cross-device `widget2:` slots are
        // never revoked remotely so staggered upgrades cannot disrupt other
        // installations.
        final heldLegacy = legacy[spi.id];
        final legacyEndpointToRevoke = upgradingLegacy
            ? existingTok!.endpoint
            : (heldLegacy != null && heldLegacy.endpoint == ep.endpoint
                  ? heldLegacy.endpoint
                  : null);
        final legacyClientIdToRevoke =
            legacyClientIds[spi.id] ?? legacyWidgetClientId(spi.id);

        final previous = endpoints[slotKey];
        if (previous != null &&
            previous.endpoint != ep.endpoint &&
            previous.endpoint != _editedFrom[slotKey]) {
          final previousClientId = previous.clientId ?? _clientIdFor(spi.id, ep.nodeId);
          if (!isSharedLegacyWidgetClientId(previousClientId)) {
            await _revokeEndpoint(
              spi,
              DirectMonitorEndpoint(
                nodeId: ep.nodeId,
                url: previous.endpoint,
                pwd: ep.pwd,
                certSha256: ep.certSha256,
                allowInsecure: ep.allowInsecure,
              ),
              clientId: previousClientId,
            );
          }
          if (!_canPublishSlot(spi, ep.nodeId)) continue;
        }
        // Capture the exact issuer identity before starting the HTTP request
        // so confirmation, persistence metadata, and failure rollback always
        // reference the slot that was actually minted even if `sync_state`
        // readability changes mid-request.
        final mintInstallId = installationId;
        final mintClientId = widgetClientId(spi.id, ep.nodeId, mintInstallId);
        try {
          final gen = _editGens[slotKey] ?? 0;
          final issued = await _issueAt(spi, ep, clientId: mintClientId);
          tokens[slotKey] = issued;
          mintedAt[slotKey] = gen;
          mintedInstallIds[slotKey] = mintInstallId;
          if (legacyEndpointToRevoke != null &&
              legacyClientIdToRevoke != mintClientId &&
              !isSharedLegacyWidgetClientId(legacyClientIdToRevoke)) {
            // Defer revoking the displaced legacy slot until native storage
            // confirms persistence of a payload carrying this replacement.
            legacyRevokesAfterPublish.add((
              spi: spi,
              endpoint: DirectMonitorEndpoint(
                nodeId: ep.nodeId,
                url: legacyEndpointToRevoke,
                pwd: ep.pwd,
                certSha256: ep.certSha256,
                allowInsecure: ep.allowInsecure,
              ),
              replacementToken: issued.token,
              legacyClientId: legacyClientIdToRevoke,
              legacyNodeId: legacyNodeIds[spi.id],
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
            mintedInstallIds.remove(slotKey);
            await _revokeEndpoint(
              spi,
              ep,
              clientId: mintClientId,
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
      if (!_canPublishServer(spi)) {
        if (_deletionGuards.containsKey(spi.id)) {
          _guardedDuringPush.add(spi.id);
        }
        continue;
      }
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
              String legacyClientId,
              String? legacyNodeId,
              String legacyEndpoint,
              int legacyExpiresAt,
              String? replacementNodeId,
            })
          >[];
      final removedLegacyAfterPublish =
          <
            ({
              String serverId,
              String legacyClientId,
              String? legacyNodeId,
              String legacyEndpoint,
              int legacyExpiresAt,
            })
          >[];
      final journaledLegacyKeys = <_PendingLegacyKey>{};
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
        final legacyClientId =
            legacyClientIds[spi.id] ?? legacyWidgetClientId(spi.id);
        if (isSharedLegacyWidgetClientId(legacyClientId)) continue;
        final legacyNodeId = legacyNodeIds[spi.id];
        final tok = tokens[slotKey];
        final hasReplacement =
            !stale.contains(slotKey) &&
            tok != null &&
            !tok.isEmpty &&
            !tok.legacySlot;
        final changesEndpoint = ep.endpoint != heldLegacy.endpoint;
        if (!hasReplacement && !changesEndpoint) continue;
        // If `sync_state` recovered mid-push and the replacement minted under
        // the exact same `clientId` that native already held, overwriting the
        // agent slot replaced it in-place — never schedule a DELETE for it.
        if (!changesEndpoint &&
            hasReplacement &&
            tok.clientId == legacyClientId) {
          continue;
        }
        final journaled = _upsertPendingLegacyMeta(
          spi.id,
          legacyClientId,
          heldLegacy.endpoint,
          heldLegacy.expiresAt,
          confirmed: false,
          legacyNodeId: legacyNodeId,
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
          journaledLegacyKeys.add((spi.id, legacyClientId));
          if (changesEndpoint) {
            displacedLegacyAfterPublish.add((
              spi: spi,
              legacyClientId: legacyClientId,
              legacyNodeId: legacyNodeId,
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
            _isDeleting(serverId) ||
            _deletedDuringPush.contains(serverId)) {
          continue;
        }
        if (heldLegacy.expiresAt > 0 && nowSec >= heldLegacy.expiresAt) {
          continue;
        }
        final legacyClientId =
            legacyClientIds[serverId] ?? legacyWidgetClientId(serverId);
        if (isSharedLegacyWidgetClientId(legacyClientId)) continue;
        final legacyNodeId = legacyNodeIds[serverId];
        final journaled = _upsertPendingLegacyMeta(
          serverId,
          legacyClientId,
          heldLegacy.endpoint,
          heldLegacy.expiresAt,
          confirmed: false,
          legacyNodeId: legacyNodeId,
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
          journaledLegacyKeys.add((serverId, legacyClientId));
          removedLegacyAfterPublish.add((
            serverId: serverId,
            legacyClientId: legacyClientId,
            legacyNodeId: legacyNodeId,
            legacyEndpoint: heldLegacy.endpoint,
            legacyExpiresAt: heldLegacy.expiresAt,
          ));
        }
      }
      for (final item in legacyRevokesAfterPublish) {
        final slotKey = (item.spi.id, item.endpoint.nodeId);
        if (stale.contains(slotKey)) continue;
        if (journaledLegacyKeys.contains((item.spi.id, item.legacyClientId))) {
          continue;
        }
        if (publishedPrimaryNodes[item.spi.id] != item.endpoint.nodeId) {
          continue;
        }
        final tok = tokens[slotKey];
        if (tok == null || tok.token != item.replacementToken) continue;
        final journaled = _upsertPendingLegacyMeta(
          item.spi.id,
          item.legacyClientId,
          item.endpoint.endpoint,
          item.legacyExpiresAt,
          confirmed: false,
          legacyNodeId: item.legacyNodeId,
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
      final emittedClientIds = <ScopedEndpointSlotKey, String>{};
      final rawEntries = payloadMap['servers'];
      if (rawEntries is List) {
        for (final entry in rawEntries.whereType<Map<Object?, Object?>>()) {
          final serverId = entry['id'];
          final eps = entry['endpoints'];
          if (serverId is! String || eps is! List) continue;
          for (final ep in eps.whereType<Map<Object?, Object?>>()) {
            final nodeId = ep['nodeId'];
            final token = ep['token'];
            final clientId = ep['clientId'];
            if (nodeId is String && token is String && token.isNotEmpty) {
              emittedTokens[(serverId, nodeId)] = token;
              if (clientId is String && clientId.isNotEmpty) {
                emittedClientIds[(serverId, nodeId)] = clientId;
              }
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

      if (persisted) {
        _publishRetryAttempts = 0;
        _publishRetryTimer?.cancel();
        _publishRetryTimer = null;
      } else {
        // Retain a bounded retry whenever native reports partial persistence
        // or failed stale-Keychain cleanup so local cleanup/writes converge.
        _schedulePublishRetry();
      }

      // When native reports partial persistence (`persisted == false`), consult
      // `widgetTokenState()` per slot so slots whose replacement token + nodeId
      // actually persisted on disk are recorded without re-minting (which would
      // invalidate their stored token on the agent), and servers already
      // removed from the native list still get their remote legacy credential
      // revoked while local Keychain cleanup retries.
      final confirmedSlots = <ScopedEndpointSlotKey>{};
      final confirmedRemovedLegacy =
          <
            ({
              String serverId,
              String legacyClientId,
              String? legacyNodeId,
              String legacyEndpoint,
              int legacyExpiresAt,
            })
          >[];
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
        confirmedRemovedLegacy.addAll(removedLegacyAfterPublish);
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
          final stored = nativeNow.rawNativeEndpoints[slotKey];
          if (stored == null || stored.endpoint != ep.endpoint) continue;
          final tok = tokens[slotKey];
          final emittedNew = emittedTokens.containsKey(slotKey);
          final priorRaw = rawNativeEndpoints[slotKey];
          if (!emittedNew && endpoints[slotKey] == null) continue;
          if (emittedNew && priorRaw != null) {
            // Native already carried a token for this `(id, nodeId)` before
            // this push; native preserves prior metadata on same-endpoint
            // write failure, so only treat this write as confirmed if the
            // stored clientId, endpoint, or expiry actually advanced.
            final newExp = tok?.expiresAt ?? 0;
            final newClientId = emittedClientIds[slotKey];
            final clientIdAdvanced =
                newClientId != null &&
                stored.clientId == newClientId &&
                priorRaw.clientId != newClientId;
            final advanced =
                clientIdAdvanced ||
                (priorRaw.endpoint != ep.endpoint) ||
                (newExp > 0 &&
                    newExp != priorRaw.expiresAt &&
                    stored.expiresAt == newExp);
            if (!advanced) continue;
          }
          confirmedSlots.add(slotKey);
        }
        if (nativeNow.readOk) {
          for (final item in removedLegacyAfterPublish) {
            final stillHeld =
                nativeNow.legacy.containsKey(item.serverId) ||
                nativeNow.endpoints.keys.any((k) => k.$1 == item.serverId) ||
                nativeNow.rawNativeEndpoints.keys.any(
                  (k) => k.$1 == item.serverId,
                );
            if (!stillHeld) {
              confirmedRemovedLegacy.add(item);
            }
          }
        }
      }

      if (!persisted &&
          confirmedSlots.isEmpty &&
          confirmedRemovedLegacy.isEmpty) {
        // Complete failure (or native build without per-slot confirmation):
        // skip upgrade metadata updates and legacy token revocations while
        // leaving the bounded publish retry scheduled.
        return;
      }

      final publishedSlots = <ScopedEndpointSlotKey>{
        for (final spi in published)
          for (final ep in _widgetEndpointsOf(spi)) (spi.id, ep.nodeId),
      };
      final publishedIds = published.map((spi) => spi.id).toSet();

      // Record non-secret slot metadata for slots confirmed persisted. Preserve
      // prior metadata whenever native keeps the existing credential in place
      // (partial failure, `preserveStored: true`, or same-endpoint publish with
      // no replacement token such as an offline renewal attempt).
      final existingMeta = _readUpgradedMeta();
      final upgradedForDisk = <String, _UpgradedSlotMeta>{};
      for (final spi in published) {
        final eps = _widgetEndpointsOf(spi);
        if (eps.isEmpty) continue;
        final ep = eps.first;
        final slotKey = (spi.id, ep.nodeId);
        final existing = existingMeta[spi.id];
        if (confirmedSlots.contains(slotKey)) {
          final tok = tokens[slotKey];
          final slotInstallId = mintedInstallIds[slotKey] ?? installId;
          upgradedForDisk[spi.id] = (
            nodeId: ep.nodeId,
            endpoint: ep.endpoint,
            expiresAt:
                tok?.expiresAt ??
                endpoints[slotKey]?.expiresAt ??
                existing?.expiresAt ??
                0,
            installationId: slotInstallId,
          );
        } else if (existing != null &&
            (!persisted ||
                preservedLegacyRows.containsKey(spi.id) ||
                (existing.endpoint == ep.endpoint &&
                    !emittedTokens.containsKey(slotKey)))) {
          upgradedForDisk[spi.id] = existing;
        }
      }
      for (final id in preservedLegacyRows.keys) {
        if (!upgradedForDisk.containsKey(id)) {
          if (existingMeta[id] case final existing?) {
            upgradedForDisk[id] = existing;
          }
        }
      }
      _writeUpgradedMeta(upgradedForDisk);

      // Promote confirmed legacy issuers in the write-ahead journal and fire
      // DELETE; unconfirmed entries stay ineligible for background DELETE until
      // native persistence is verified.
      final attemptedLegacyThisPass = <_PendingLegacyKey>{};
      for (final item in legacyRevokesAfterPublish) {
        final slotKey = (item.spi.id, item.endpoint.nodeId);
        if (stale.contains(slotKey)) continue;
        if (!confirmedSlots.contains(slotKey)) continue;
        if (emittedTokens[slotKey] != item.replacementToken) continue;
        attemptedLegacyThisPass.add((item.spi.id, item.legacyClientId));
        _upsertPendingLegacyMeta(
          item.spi.id,
          item.legacyClientId,
          item.endpoint.endpoint,
          item.legacyExpiresAt,
          confirmed: true,
          legacyNodeId: item.legacyNodeId,
          replacementNodeId: item.endpoint.nodeId,
        );
        unawaited(
          _revokeLegacyAndClearPending(
            item.spi,
            item.endpoint,
            clientId: item.legacyClientId,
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
        final legacyKey = (item.spi.id, item.legacyClientId);
        if (attemptedLegacyThisPass.contains(legacyKey)) continue;
        final repNodeId = item.replacementNodeId;
        if (repNodeId == null ||
            !confirmedSlots.contains((item.spi.id, repNodeId))) {
          continue;
        }
        attemptedLegacyThisPass.add(legacyKey);
        _upsertPendingLegacyMeta(
          item.spi.id,
          item.legacyClientId,
          item.legacyEndpoint,
          item.legacyExpiresAt,
          confirmed: true,
          legacyNodeId: item.legacyNodeId,
          replacementNodeId: repNodeId,
        );
        final match = _legacyRevokeTargetFor(item.spi, item.legacyEndpoint);
        if (match != null) {
          unawaited(
            _revokeLegacyAndClearPending(
              item.spi,
              match,
              clientId: item.legacyClientId,
            ),
          );
        }
      }
      // Confirm and revoke legacy issuers for servers that left `published`
      // once native persisted the updated server list without them (confirmed
      // either by full ack or by readback when stale Keychain cleanup failed).
      for (final item in confirmedRemovedLegacy) {
        final legacyKey = (item.serverId, item.legacyClientId);
        if (attemptedLegacyThisPass.contains(legacyKey)) continue;
        if (isSharedLegacyWidgetClientId(item.legacyClientId)) continue;
        attemptedLegacyThisPass.add(legacyKey);
        _upsertPendingLegacyMeta(
          item.serverId,
          item.legacyClientId,
          item.legacyEndpoint,
          item.legacyExpiresAt,
          confirmed: true,
          legacyNodeId: item.legacyNodeId,
        );
        final spi = Stores.server.fetchOneRaw(item.serverId);
        if (spi == null) continue;
        final match = _legacyRevokeTargetFor(spi, item.legacyEndpoint);
        if (match != null) {
          unawaited(
            _revokeLegacyAndClearPending(
              spi,
              match,
              clientId: item.legacyClientId,
            ),
          );
        }
      }

      // Retry any confirmed (or post-crash native-verified) pending legacy
      // revocations without touching active working widget tokens.
      unawaited(
        _retryPendingLegacyCleanups(
          published,
          skipKeys: attemptedLegacyThisPass,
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

  Future<ScopedToken> _issueAt(
    Spi spi,
    DirectMonitorEndpoint ep, {
    required String clientId,
  }) async {
    if (_issueEndpointToken case final issue?) {
      final tok = await issue(spi, ep, clientId);
      return tok.copyWith(clientId: clientId);
    }
    if (_issueToken case final issue?) {
      final tok = await issue(spi, ep.endpoint);
      return tok.copyWith(clientId: clientId);
    }
    final issued = await withDirectMonitor(
      ep.withLegacyPeer,
      (client) => client.issueWatchToken(clientId),
    );
    return ScopedToken(
      token: issued.token,
      endpoint: ep.endpoint,
      expiresAt: issued.expiresAt,
      clientId: clientId,
    );
  }

  /// Stable, device-local installation identifier stored in `sync_state`
  /// (never synced) so each device holds an independent `widget3:` credential
  /// slot on shared monitor agents.
  @visibleForTesting
  String get installationId {
    if (_installationIdOverride case final id? when id.isNotEmpty) return id;
    if (_persistedInstallationId case final id? when id.isNotEmpty) return id;
    if (getIt.isRegistered<ServerStore>()) {
      try {
        final existing = Stores.server.db
            .select('SELECT v FROM sync_state WHERE k = ? LIMIT 1;', [
              _installationIdKey,
            ])
            .firstOrNull;
        final existingVal = existing?['v'];
        if (existingVal is String && existingVal.isNotEmpty) {
          _persistedInstallationId = existingVal;
          return existingVal;
        }
        final candidate = _ephemeralInstallationId ?? _generateInstallationId();
        Stores.server.db.execute(
          'INSERT INTO sync_state (k, v) VALUES (?, ?) '
          'ON CONFLICT (k) DO NOTHING;',
          [_installationIdKey, candidate],
        );
        final persisted = Stores.server.db
            .select('SELECT v FROM sync_state WHERE k = ? LIMIT 1;', [
              _installationIdKey,
            ])
            .firstOrNull?['v'];
        if (persisted is String && persisted.isNotEmpty) {
          _persistedInstallationId = persisted;
          return persisted;
        }
      } on SqliteException {
        // Historical fixtures may not have `sync_state`.
      } catch (_) {}
    }
    return _ephemeralInstallationId ??= _generateInstallationId();
  }

  static String _generateInstallationId() {
    final rng = Random.secure();
    final buf = StringBuffer();
    for (var i = 0; i < 16; i++) {
      buf.write(rng.nextInt(256).toRadixString(16).padLeft(2, '0'));
    }
    return buf.toString();
  }

  String _clientIdFor(String serverId, String nodeId) =>
      widgetClientId(serverId, nodeId, installationId);

  /// The agent-side `client_id` a widget token is scoped to (#2107).
  ///
  /// - Without [nodeId]: legacy single-slot `widget:$serverId`.
  /// - With [nodeId] only: legacy cross-device `widget2:<hash>`.
  /// - With [nodeId] and [installationId]: per-installation `widget3:<hash>`
  ///   (40 bytes, well under the agent's 128-byte cap), distinct from
  ///   WatchSync's `watch2:` namespace and isolated across devices.
  static String widgetClientId(
    String serverId, [
    String? nodeId,
    String? installationId,
  ]) => scopedEndpointClientId('widget', serverId, nodeId, installationId);

  /// Legacy pre-#2107 single-slot `client_id` kept for upgrade revocation.
  static String legacyWidgetClientId(String serverId) => 'widget:$serverId';

  /// Legacy pre-installation-scoped per-node `client_id` (`widget2:<hash>`).
  ///
  /// Shared across synced installations on older builds, so it is left to
  /// expire naturally rather than revoked remotely during staggered upgrades.
  static String legacyScopedWidgetClientId(String serverId, String nodeId) =>
      scopedEndpointClientId('widget', serverId, nodeId);

  /// Whether [clientId] identifies a cross-device shared `widget2:` slot whose
  /// live agent row may belong to another synced installation.
  static bool isSharedLegacyWidgetClientId(String clientId) =>
      clientId.startsWith('widget2:');

  static String _legacyClientIdForUpgraded(
    String serverId,
    _UpgradedSlotMeta upgraded,
  ) {
    if (upgraded.installationId case final oldInstall?
        when oldInstall.isNotEmpty) {
      return widgetClientId(serverId, upgraded.nodeId, oldInstall);
    }
    return legacyScopedWidgetClientId(serverId, upgraded.nodeId);
  }

  /// Servers a widget can show: those with at least one enabled direct
  /// `MonitorNode` (`via == null`).
  static List<Spi> monitorServers() => Stores.server
      .fetch()
      .where((e) => SpiRouteQuery.directMonitorEndpointsOf(e).isNotEmpty)
      .toList();

  Map<String, _UpgradedSlotMeta> _readUpgradedMeta() {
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
      final out = <String, _UpgradedSlotMeta>{};
      for (final e in decoded.entries) {
        if (e.key is! String || e.value is! Map) continue;
        final m = e.value as Map;
        final nodeId = m['nodeId'];
        final endpoint = m['endpoint'];
        if (nodeId is! String || endpoint is! String) continue;
        final installId = m['installationId'];
        out[e.key as String] = (
          nodeId: nodeId,
          endpoint: normalizeAgentEndpoint(endpoint),
          expiresAt: switch (m['expiresAt']) {
            final num v => v.toInt(),
            _ => 0,
          },
          installationId: installId is String && installId.isNotEmpty
              ? installId
              : null,
        );
      }
      return out;
    } on SqliteException {
      return const {};
    } catch (_) {
      return const {};
    }
  }

  void _writeUpgradedMeta(Map<String, _UpgradedSlotMeta> meta) {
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
                'installationId': ?e.value.installationId,
              },
          }),
        ],
      );
    } on SqliteException {
      // Historical fixtures may not have `sync_state`.
    }
  }

  Map<_PendingLegacyKey, _PendingLegacyMeta>? _readPendingLegacyMeta() {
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
      final out = <_PendingLegacyKey, _PendingLegacyMeta>{};
      var pruned = false;
      for (final e in decoded.entries) {
        if (e.key is! String || e.value is! Map) continue;
        final m = e.value as Map;
        final endpoint = m['endpoint'];
        if (endpoint is! String || endpoint.isEmpty) continue;
        final rawServerId = m['serverId'];
        final serverId = rawServerId is String && rawServerId.isNotEmpty
            ? rawServerId
            : e.key as String;
        final rawClientId = m['clientId'];
        final clientId = rawClientId is String && rawClientId.isNotEmpty
            ? rawClientId
            : legacyWidgetClientId(serverId);
        final expiresAt = switch (m['expiresAt']) {
          final num v => v.toInt(),
          _ => 0,
        };
        final serverExists =
            !getIt.isRegistered<ServerStore>() ||
            Stores.server.fetchOneRaw(serverId) != null;
        if ((!serverExists && !_isDeleting(serverId)) ||
            (expiresAt > 0 && nowSec >= expiresAt) ||
            isSharedLegacyWidgetClientId(clientId)) {
          pruned = true;
          continue;
        }
        final repNodeId = m['replacementNodeId'];
        final rawLegacyNodeId = m['legacyNodeId'];
        out[(serverId, clientId)] = (
          serverId: serverId,
          clientId: clientId,
          legacyNodeId:
              rawLegacyNodeId is String && rawLegacyNodeId.isNotEmpty
              ? rawLegacyNodeId
              : null,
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

  bool _writePendingLegacyMeta(Map<_PendingLegacyKey, _PendingLegacyMeta> meta) {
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
              '${e.key.$1}\u0000${e.key.$2}': {
                'serverId': e.value.serverId,
                'clientId': e.value.clientId,
                'legacyNodeId': ?e.value.legacyNodeId,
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
    String clientId,
    String endpoint,
    int expiresAt, {
    required bool confirmed,
    String? legacyNodeId,
    String? replacementNodeId,
    bool clearReplacementNodeId = false,
  }) {
    final read = _readPendingLegacyMeta();
    if (read == null) return false;
    final normalized = normalizeAgentEndpoint(endpoint);
    final existing = Map.of(read);
    final key = (serverId, clientId);
    final prev = existing[key];
    final next = (
      serverId: serverId,
      clientId: clientId,
      legacyNodeId: legacyNodeId ?? prev?.legacyNodeId,
      endpoint: normalized,
      expiresAt: expiresAt,
      confirmed: confirmed || (prev?.confirmed ?? false),
      replacementNodeId: clearReplacementNodeId
          ? null
          : (replacementNodeId ?? prev?.replacementNodeId),
    );
    if (prev == next) return true;
    existing[key] = next;
    return _writePendingLegacyMeta(existing);
  }

  void _removePendingLegacyMeta(String serverId, String clientId) {
    final read = _readPendingLegacyMeta();
    if (read == null) return;
    final existing = Map.of(read);
    if (existing.remove((serverId, clientId)) != null) {
      _writePendingLegacyMeta(existing);
    }
  }

  final _legacyCleanupInFlight = <_PendingLegacyKey>{};

  Future<void> _revokeLegacyAndClearPending(
    Spi spi,
    DirectMonitorEndpoint ep, {
    required String clientId,
  }) async {
    final key = (spi.id, clientId);
    if (!_legacyCleanupInFlight.add(key)) return;
    try {
      final ok = await _revokeEndpoint(spi, ep, clientId: clientId);
      if (ok) _removePendingLegacyMeta(spi.id, clientId);
    } finally {
      _legacyCleanupInFlight.remove(key);
    }
  }

  Future<void> _retryPendingLegacyCleanups(
    List<Spi> servers, {
    Set<_PendingLegacyKey> skipKeys = const {},
  }) async {
    final pending = _readPendingLegacyMeta();
    if (pending == null || pending.isEmpty) return;
    final hasUnconfirmed = pending.values.any((e) => !e.confirmed);
    final nativeHeld = hasUnconfirmed ? await _heldTokens() : null;
    final byId = {for (final s in servers) s.id: s};
    for (final entry in pending.entries) {
      final key = entry.key;
      final serverId = key.$1;
      final clientId = key.$2;
      final record = entry.value;
      if (skipKeys.contains(key) ||
          _legacyCleanupInFlight.contains(key) ||
          _isDeleting(serverId) ||
          isSharedLegacyWidgetClientId(clientId)) {
        continue;
      }
      var eligible = record.confirmed;
      if (!eligible && nativeHeld != null) {
        final repNodeId = record.replacementNodeId;
        final isV1Legacy = clientId == legacyWidgetClientId(serverId);
        final confirmedV3 = repNodeId != null
            ? nativeHeld.endpoints[(serverId, repNodeId)]
            : nativeHeld.endpoints.entries
                  .where((e) => e.key.$1 == serverId)
                  .map((e) => e.value)
                  .firstOrNull;
        final rawStored = repNodeId != null
            ? nativeHeld.rawNativeEndpoints[(serverId, repNodeId)]
            : nativeHeld.rawNativeEndpoints.entries
                  .where((e) => e.key.$1 == serverId)
                  .map((e) => e.value)
                  .firstOrNull;
        final replacementVerified =
            confirmedV3 != null ||
            (isV1Legacy && rawStored != null) ||
            (rawStored != null &&
                ((rawStored.clientId != null &&
                        rawStored.clientId != clientId) ||
                    rawStored.endpoint != record.endpoint ||
                    (record.expiresAt > 0 &&
                        rawStored.expiresAt > record.expiresAt)));
        final removedFromNative =
            nativeHeld.readOk &&
            !byId.containsKey(serverId) &&
            !nativeHeld.legacy.containsKey(serverId) &&
            !nativeHeld.endpoints.keys.any((k) => k.$1 == serverId) &&
            !nativeHeld.rawNativeEndpoints.keys.any((k) => k.$1 == serverId);
        if (replacementVerified || removedFromNative) {
          eligible = true;
          _upsertPendingLegacyMeta(
            serverId,
            clientId,
            record.endpoint,
            record.expiresAt,
            confirmed: true,
            replacementNodeId: replacementVerified ? repNodeId : null,
            clearReplacementNodeId: !replacementVerified,
          );
        }
      }
      if (!eligible) continue;
      final spi = byId[serverId] ?? Stores.server.fetchOneRaw(serverId);
      if (spi == null) continue;
      final match = _legacyRevokeTargetFor(spi, record.endpoint);
      if (match == null) continue;
      unawaited(
        _revokeLegacyAndClearPending(spi, match, clientId: clientId),
      );
    }
  }

  /// Resolves credentials for revoking a legacy `widget:$serverId` token at
  /// [legacyEndpoint], supporting servers whose direct Monitor route was
  /// switched to proxied or disabled (without borrowing unrelated nodes'
  /// credentials).
  static DirectMonitorEndpoint? _legacyRevokeTargetFor(
    Spi spi,
    String legacyEndpoint, {
    List<DirectMonitorEndpoint>? preDeleteSnapshot,
  }) {
    if (preDeleteSnapshot != null) {
      for (final ep in preDeleteSnapshot) {
        if (ep.endpoint == legacyEndpoint) return ep;
      }
    }
    final direct = SpiRouteQuery.directMonitorEndpointsOf(spi)
        .where((e) => e.endpoint == legacyEndpoint)
        .firstOrNull;
    if (direct != null) return direct;
    for (final ep in _allMonitorEndpointsOf(spi)) {
      if (ep.endpoint == legacyEndpoint) return ep;
    }
    return null;
  }

  static List<DirectMonitorEndpoint> _allMonitorEndpointsOf(Spi spi) {
    final out = <DirectMonitorEndpoint>[];
    final direct = SpiRouteQuery.directMonitorEndpointsOf(spi);
    out.addAll(direct);
    final seenNodeIds = {for (final ep in direct) ep.nodeId};
    if (spi.routes.isNotEmpty &&
        getIt.isRegistered<NodeStore>() &&
        getIt.isRegistered<CredentialStore>()) {
      for (final r in spi.routes) {
        if (!seenNodeIds.add(r.nodeId)) continue;
        final node = Stores.node.fetchOne(r.nodeId);
        if (node is! MonitorNode) continue;
        final cred = Stores.credential.fetchOne(node.credentialId);
        if (cred is! route.MonitorCredential) continue;
        out.add(
          DirectMonitorEndpoint(
            nodeId: node.id,
            url: normalizeAgentEndpoint(node.url.toString()),
            pwd: cred.pwd,
            certSha256: node.certSha256,
            allowInsecure: node.allowInsecure,
          ),
        );
      }
    }
    return out;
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
  /// metadata holds unrevoked, installation-owned legacy `widget:$serverId` or
  /// non-excluded `widget3:<hash>` tokens for [serverId], returning each
  /// `(endpoint, clientId, nodeId)` tuple. Shared cross-device `widget2:`
  /// slots are excluded so one installation cannot revoke another's live token.
  Future<List<({String endpoint, String clientId, String? nodeId})>>
  _liveLegacyTargetsFor(
    String serverId, {
    Set<String> excludeClientIds = const {},
  }) async {
    final targets = <({String endpoint, String clientId, String? nodeId})>[];
    final seen = <(String, String)>{};
    void add(String endpoint, String clientId, {String? nodeId}) {
      if (isSharedLegacyWidgetClientId(clientId) ||
          excludeClientIds.contains(clientId)) {
        return;
      }
      if (seen.add((endpoint, clientId))) {
        targets.add((endpoint: endpoint, clientId: clientId, nodeId: nodeId));
      }
    }

    final pending = _readPendingLegacyMeta();
    if (pending != null) {
      for (final record in pending.values) {
        if (record.serverId == serverId) {
          add(
            record.endpoint,
            record.clientId,
            nodeId: record.legacyNodeId,
          );
        }
      }
    }

    final raw = await _readNativeTokenState();
    if (raw == null || raw.isEmpty) return targets;
    final upgradedMeta = _readUpgradedMeta();
    final currentInstallId = installationId;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return targets;
      for (final entry in decoded.whereType<Map<Object?, Object?>>()) {
        final id = entry['id'];
        final endpoint = entry['endpoint'];
        if (id != serverId || endpoint is! String) continue;
        final normalized = normalizeAgentEndpoint(endpoint);
        final upgraded = upgradedMeta[serverId];
        final nodeId = entry['nodeId'];
        final nativeClientId = entry['clientId'];
        if (nativeClientId is String && nativeClientId.isNotEmpty) {
          add(
            normalized,
            nativeClientId,
            nodeId: nodeId is String && nodeId.isNotEmpty ? nodeId : null,
          );
          continue;
        }
        if (nodeId is String && nodeId.isNotEmpty) {
          if (upgraded != null &&
              upgraded.nodeId == nodeId &&
              upgraded.endpoint == normalized) {
            if (upgraded.installationId != currentInstallId) {
              add(
                normalized,
                _legacyClientIdForUpgraded(serverId, upgraded),
                nodeId: nodeId,
              );
            } else {
              add(
                normalized,
                widgetClientId(serverId, nodeId, currentInstallId),
                nodeId: nodeId,
              );
            }
          }
          // Older publisher with `nodeId` and no matching `upgradedMeta`:
          // that is a shared `widget2:` slot, never revoked remotely.
        } else if (upgraded != null && upgraded.endpoint == normalized) {
          if (upgraded.installationId != currentInstallId) {
            add(
              normalized,
              _legacyClientIdForUpgraded(serverId, upgraded),
              nodeId: upgraded.nodeId,
            );
          } else {
            add(
              normalized,
              widgetClientId(serverId, upgraded.nodeId, currentInstallId),
              nodeId: upgraded.nodeId,
            );
          }
        } else {
          add(normalized, legacyWidgetClientId(serverId));
        }
      }
    } catch (_) {}
    return targets;
  }

  Future<
    ({
      Map<ScopedEndpointSlotKey, ScopedToken> endpoints,
      Map<ScopedEndpointSlotKey, ScopedToken> rawNativeEndpoints,
      Map<String, ScopedToken> legacy,
      Map<String, String> legacyClientIds,
      Map<String, String?> legacyNodeIds,
      Map<String, String> legacyRawAddrs,
      String installId,
      bool readOk,
    })
  >
  _heldTokens({bool useUpgradedMetaFallback = true}) async {
    final endpoints = <ScopedEndpointSlotKey, ScopedToken>{};
    final rawNativeEndpoints = <ScopedEndpointSlotKey, ScopedToken>{};
    final legacy = <String, ScopedToken>{};
    final legacyClientIds = <String, String>{};
    final legacyNodeIds = <String, String?>{};
    final legacyRawAddrs = <String, String>{};
    final currentInstallId = installationId;
    final upgradedMeta = useUpgradedMetaFallback
        ? _readUpgradedMeta()
        : const <String, _UpgradedSlotMeta>{};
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
              final nativeClientId = entry['clientId'];
              final upgraded = upgradedMeta[id];
              if (nativeClientId is String && nativeClientId.isNotEmpty) {
                if (nodeId is String && nodeId.isNotEmpty) {
                  rawNativeEndpoints[(id, nodeId)] = ScopedToken.held(
                    endpoint: normalized,
                    expiresAt: expiresAt,
                    clientId: nativeClientId,
                  );
                  if (nativeClientId ==
                      widgetClientId(id, nodeId, currentInstallId)) {
                    endpoints[(id, nodeId)] = ScopedToken.held(
                      endpoint: normalized,
                      expiresAt: expiresAt,
                      clientId: nativeClientId,
                    );
                  } else {
                    legacy[id] = ScopedToken.held(
                      endpoint: normalized,
                      expiresAt: expiresAt,
                      legacySlot: true,
                      clientId: nativeClientId,
                    );
                    legacyClientIds[id] = nativeClientId;
                    legacyNodeIds[id] = nodeId;
                    legacyRawAddrs[id] = endpoint;
                  }
                } else {
                  String? matchedNodeId;
                  if (upgraded != null &&
                      upgraded.endpoint == normalized &&
                      nativeClientId ==
                          widgetClientId(
                            id,
                            upgraded.nodeId,
                            currentInstallId,
                          )) {
                    matchedNodeId = upgraded.nodeId;
                  } else if (getIt.isRegistered<ServerStore>()) {
                    final spi = Stores.server.fetchOneRaw(id);
                    if (spi != null) {
                      for (final ep in _widgetEndpointsOf(spi)) {
                        if (ep.endpoint == normalized &&
                            nativeClientId ==
                                widgetClientId(
                                  id,
                                  ep.nodeId,
                                  currentInstallId,
                                )) {
                          matchedNodeId = ep.nodeId;
                          break;
                        }
                      }
                    }
                  }
                  if (matchedNodeId != null) {
                    endpoints[(id, matchedNodeId)] = ScopedToken.held(
                      endpoint: normalized,
                      expiresAt: expiresAt,
                      clientId: nativeClientId,
                    );
                  } else {
                    legacy[id] = ScopedToken.held(
                      endpoint: normalized,
                      expiresAt: expiresAt,
                      legacySlot: true,
                      clientId: nativeClientId,
                    );
                    legacyClientIds[id] = nativeClientId;
                    legacyNodeIds[id] = upgraded?.nodeId;
                    legacyRawAddrs[id] = endpoint;
                  }
                }
                continue;
              }
              if (nodeId is String && nodeId.isNotEmpty) {
                rawNativeEndpoints[(id, nodeId)] = ScopedToken.held(
                  endpoint: normalized,
                  expiresAt: expiresAt,
                );
                if (useUpgradedMetaFallback &&
                    upgraded != null &&
                    upgraded.nodeId == nodeId &&
                    upgraded.endpoint == normalized) {
                  if (upgraded.installationId == currentInstallId) {
                    endpoints[(id, nodeId)] = ScopedToken.held(
                      endpoint: normalized,
                      expiresAt: expiresAt,
                      clientId: widgetClientId(id, nodeId, currentInstallId),
                    );
                  } else {
                    legacy[id] = ScopedToken.held(
                      endpoint: normalized,
                      expiresAt: expiresAt,
                      legacySlot: true,
                    );
                    legacyClientIds[id] = _legacyClientIdForUpgraded(
                      id,
                      upgraded,
                    );
                    legacyNodeIds[id] = nodeId;
                    legacyRawAddrs[id] = endpoint;
                  }
                } else {
                  // Legacy record written by an older publisher without
                  // `clientId` — treat it as a shared `widget2:` slot so it
                  // stays working until replaced by this installation's
                  // `widget3:` token (without revoking the shared slot).
                  legacy[id] = ScopedToken.held(
                    endpoint: normalized,
                    expiresAt: expiresAt,
                    legacySlot: true,
                  );
                  legacyClientIds[id] = legacyScopedWidgetClientId(id, nodeId);
                  legacyNodeIds[id] = nodeId;
                  legacyRawAddrs[id] = endpoint;
                }
              } else {
                // Single-endpoint native store confirmed a live credential for
                // `id` at `normalized`. Local metadata distinguishes current
                // `widget3:` slots from legacy `widget2:` and `widget:` slots.
                if (upgraded != null && upgraded.endpoint == normalized) {
                  if (upgraded.installationId == currentInstallId) {
                    endpoints[(id, upgraded.nodeId)] = ScopedToken.held(
                      endpoint: normalized,
                      expiresAt: expiresAt,
                      clientId: widgetClientId(
                        id,
                        upgraded.nodeId,
                        currentInstallId,
                      ),
                    );
                  } else {
                    legacy[id] = ScopedToken.held(
                      endpoint: normalized,
                      expiresAt: expiresAt,
                      legacySlot: true,
                    );
                    legacyClientIds[id] = _legacyClientIdForUpgraded(
                      id,
                      upgraded,
                    );
                    legacyNodeIds[id] = upgraded.nodeId;
                    legacyRawAddrs[id] = endpoint;
                  }
                } else {
                  legacy[id] = ScopedToken.held(
                    endpoint: normalized,
                    expiresAt: expiresAt,
                    legacySlot: true,
                  );
                  legacyClientIds[id] = legacyWidgetClientId(id);
                  legacyNodeIds[id] = null;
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
      rawNativeEndpoints: rawNativeEndpoints,
      legacy: legacy,
      legacyClientIds: legacyClientIds,
      legacyNodeIds: legacyNodeIds,
      legacyRawAddrs: legacyRawAddrs,
      installId: currentInstallId,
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
      entries.add({
        'id': spi.id,
        'name': spi.name,
        'addr': firstEp.endpoint,
        'fallbackAddr': ?firstEp.legacyPeer?.endpoint,
        if (firstToken != null && !firstToken.isEmpty && !firstToken.opaque) ...{
          'token': firstToken.token,
          if (firstToken.clientId != null && firstToken.clientId!.isNotEmpty)
            'clientId': firstToken.clientId,
        },
        'expiresAt': firstToken?.expiresAt ?? 0,
        'certSha256': ?firstEp.certSha256,
        'allowInsecure': firstEp.allowInsecure,
        'endpoints': [
          {
            'nodeId': firstEp.nodeId,
            'addr': firstEp.endpoint,
            if (firstToken != null &&
                !firstToken.isEmpty &&
                !firstToken.opaque) ...{
              'token': firstToken.token,
              if (firstToken.clientId != null &&
                  firstToken.clientId!.isNotEmpty)
                'clientId': firstToken.clientId,
            },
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
    final directClientId = _clientIdFor(old.id, ep.nodeId);
    final legacyCheck = _liveLegacyTargetsFor(
      old.id,
      excludeClientIds: {directClientId},
    );
    late final Future<void> revoke;
    revoke = Future.wait<void>([
      ?_edits[slotKey],
      _revokeEndpoint(
        old,
        ep,
        clientId: directClientId,
      ),
      () async {
        final legacyTargets = await legacyCheck;
        final v1Id = legacyWidgetClientId(old.id);
        for (final target in legacyTargets) {
          if (isSharedLegacyWidgetClientId(target.clientId)) continue;
          if (target.endpoint != ep.endpoint) continue;
          final matchesNode =
              target.clientId == v1Id || target.nodeId == ep.nodeId;
          if (!matchesNode) continue;
          final ok = await _revokeEndpoint(
            old,
            ep,
            clientId: target.clientId,
          );
          if (ok) _removePendingLegacyMeta(old.id, target.clientId);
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

  /// Guards current and future pushes while a server deletion transaction is
  /// being validated and committed, without revoking remote credentials yet.
  ///
  /// Snapshots the server's Monitor endpoints before SQLite cascades owned
  /// nodes/credentials so [revokeServer] can still authenticate its DELETEs
  /// after commit, while leaving live credentials untouched if the deletion
  /// impact check rejects the transaction.
  void Function() beginServerDeletion(Spi spi) {
    if (!_supported) return () {};
    final id = spi.id;
    final guardToken = Object();
    (_deletionGuards[id] ??= <Object>{}).add(guardToken);
    _deletedDuringPush.add(id);
    _deletionSnapshots[id] = (
      directEndpoints: SpiRouteQuery.directMonitorEndpointsOf(spi),
      allMonitorEndpoints: _allMonitorEndpointsOf(spi),
    );
    return () {
      final guards = _deletionGuards[id];
      if (guards != null) {
        guards.remove(guardToken);
        if (guards.isEmpty) _deletionGuards.remove(id);
      }
      final activeRevoke = _deletions[id];
      if (activeRevoke != null) {
        unawaited(
          activeRevoke.then((_) {
            if (!identical(_deletions[id], activeRevoke)) return;
            _deletions.remove(id);
            if (!_isDeleting(id)) {
              _deletionSnapshots.remove(id);
              if (_currentWidgetEndpointsOf(id).isNotEmpty) {
                unawaited(push());
              }
            }
          }),
        );
      } else if (!_isDeleting(id)) {
        _deletionSnapshots.remove(id);
        final skippedPush = _guardedDuringPush.remove(id);
        _deletedDuringPush.remove(id);
        if (skippedPush && _currentWidgetEndpointsOf(id).isNotEmpty) {
          unawaited(push());
        }
      }
    };
  }

  /// Revokes this installation's widget credentials for a deleted [spi] after
  /// the database deletion commits.
  void revokeServer(Spi spi) {
    if (!_supported) return;
    final id = spi.id;
    _deletedDuringPush.add(id);
    _guardedDuringPush.remove(id);
    _invalidatedServers.add(id);
    final snapshot = _deletionSnapshots[id];
    final endpoints =
        snapshot?.directEndpoints ?? SpiRouteQuery.directMonitorEndpointsOf(spi);
    final allEndpoints =
        snapshot?.allMonitorEndpoints ?? _allMonitorEndpointsOf(spi);
    final directClientIds = <String, String>{};
    for (final ep in endpoints) {
      _invalidatedSlots.add((id, ep.nodeId));
      directClientIds[ep.nodeId] = _clientIdFor(spi.id, ep.nodeId);
    }
    final legacyCheck = _liveLegacyTargetsFor(
      id,
      excludeClientIds: directClientIds.values.toSet(),
    );
    late final Future<void> revoke;
    revoke = Future.wait<void>([
      ?_deletions[id],
      for (final ep in endpoints)
        _revokeEndpoint(
          spi,
          ep,
          clientId: directClientIds[ep.nodeId]!,
        ),
      () async {
        final legacyTargets = await legacyCheck;
        for (final target in legacyTargets) {
          if (isSharedLegacyWidgetClientId(target.clientId)) continue;
          final match = _legacyRevokeTargetFor(
            spi,
            target.endpoint,
            preDeleteSnapshot: allEndpoints,
          );
          if (match == null) continue;
          final ok = await _revokeEndpoint(
            spi,
            match,
            clientId: target.clientId,
          );
          if (ok) _removePendingLegacyMeta(spi.id, target.clientId);
        }
      }(),
    ]).then<void>((_) {
      if (!_deletionGuards.containsKey(id) &&
          identical(_deletions[id], revoke)) {
        _deletions.remove(id);
        _deletionSnapshots.remove(id);
        if (_currentWidgetEndpointsOf(id).isNotEmpty) {
          unawaited(push());
        }
      }
    });
    _deletions[id] = revoke;
  }

  Future<bool> _revokeEndpoint(
    Spi spi,
    DirectMonitorEndpoint ep, {
    required String clientId,
  }) async {
    try {
      if (_revokeEndpointToken case final revoke?) {
        await revoke(spi, ep, clientId);
        return true;
      }
      if (_revokeToken case final revoke?) {
        await revoke(spi, ep);
        return true;
      }
      await withDirectMonitor(
        ep.withLegacyPeer,
        (client) => client.revokeWatchToken(clientId),
      );
      return true;
    } catch (e, s) {
      Loggers.app.warning(
        'Revoke widget token for ${spi.id}:${ep.nodeId}',
        e,
        s,
      );
      return false;
    }
  }

  void dispose() {
    _disposed = true;
    _tokenStateRetryTimer?.cancel();
    _tokenStateRetryTimer = null;
    _publishRetryTimer?.cancel();
    _publishRetryTimer = null;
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
