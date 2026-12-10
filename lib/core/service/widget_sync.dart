import 'dart:async';
import 'dart:convert';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/foundation.dart';
import 'package:server_box/core/chan.dart';
import 'package:server_box/core/monitor/http.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/service/scoped_token.dart';
import 'package:server_box/core/utils/coalesced.dart';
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
    if (!_supported) return Future.value();
    return _pushes();
  }

  Future<void> _pushOnce() async {
    _deletedDuringPush.clear();
    final mintedAt = <ScopedEndpointSlotKey, int>{};
    final legacyRevokesAfterPublish =
        <({Spi spi, DirectMonitorEndpoint endpoint, String replacementToken})>[];
    final servers = monitorServers();
    final (:endpoints, :legacy) = await _heldTokens();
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
            // acknowledges persistence of a payload carrying this replacement.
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
      final payloadMap = payloadFrom(
        servers: published,
        endpointTokens: tokens,
      );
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
      if (!persisted) {
        Loggers.app.warning(
          'Native widget store did not confirm persistence; skipping upgrade '
          'metadata update and legacy token revocation',
        );
        return;
      }

      // Extract the exact per-slot plaintext tokens that were actually emitted
      // in the acknowledged payload so a concurrent primary reorder never
      // revokes a legacy token whose replacement was not persisted.
      final persistedTokens = <ScopedEndpointSlotKey, String>{};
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
              persistedTokens[(serverId, nodeId)] = token;
            }
          }
        }
      }

      final publishedSlots = <ScopedEndpointSlotKey>{
        for (final spi in published)
          for (final ep in _widgetEndpointsOf(spi)) (spi.id, ep.nodeId),
      };
      final publishedIds = published.map((spi) => spi.id).toSet();

      // Record non-secret slot metadata now that native storage confirmed it.
      final upgradedForDisk =
          <String, ({String nodeId, String endpoint, int expiresAt})>{};
      for (final spi in published) {
        final eps = _widgetEndpointsOf(spi);
        if (eps.isEmpty) continue;
        final ep = eps.first;
        final slotKey = (spi.id, ep.nodeId);
        final tok = tokens[slotKey];
        if (tok == null ||
            tok.isEmpty ||
            tok.legacySlot ||
            tok.endpoint != ep.endpoint) {
          continue;
        }
        upgradedForDisk[spi.id] = (
          nodeId: ep.nodeId,
          endpoint: tok.endpoint,
          expiresAt: tok.expiresAt,
        );
      }
      _writeUpgradedMeta(upgradedForDisk);

      // Now that the replacement token is persisted on the native side,
      // best-effort revoke only those legacy `widget:$serverId` tokens whose
      // replacement was actually carried in the acknowledged payload.
      for (final item in legacyRevokesAfterPublish) {
        final slotKey = (item.spi.id, item.endpoint.nodeId);
        if (stale.contains(slotKey)) continue;
        if (persistedTokens[slotKey] != item.replacementToken) continue;
        unawaited(
          _revokeEndpoint(
            item.spi,
            item.endpoint,
            clientId: legacyWidgetClientId(item.spi.id),
          ),
        );
      }

      bool slotSettled(ScopedEndpointSlotKey slotKey) =>
          !_deletedDuringPush.contains(slotKey.$1) &&
          !_edits.containsKey(slotKey) &&
          !stale.contains(slotKey) &&
          (!publishedSlots.contains(slotKey) ||
              tokens[slotKey]?.opaque == false);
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

  Future<String?> _readNativeTokenState() async {
    try {
      if (_readTokenState case final reader?) return await reader();
      return await MethodChans.widgetTokenState();
    } catch (e, s) {
      Loggers.app.info('Could not read the widget token state', e, s);
      return null;
    }
  }

  /// Resolves whether native widget storage currently holds an un-upgraded
  /// legacy `widget:$serverId` token, returning its normalized issuing
  /// endpoint or null.
  Future<String?> _liveLegacyEndpointFor(String serverId) async {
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
    })
  >
  _heldTokens() async {
    final endpoints = <ScopedEndpointSlotKey, ScopedToken>{};
    final legacy = <String, ScopedToken>{};
    final upgradedMeta = _readUpgradedMeta();
    final raw = await _readNativeTokenState();
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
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
              }
            }
          }
        }
      } catch (e, s) {
        Loggers.app.info('Could not decode the widget token state', e, s);
      }
    }
    return (endpoints: endpoints, legacy: legacy);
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
          await _revokeEndpoint(
            old,
            ep,
            clientId: legacyWidgetClientId(old.id),
          );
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
        final match = endpoints
            .where((e) => e.endpoint == legacyEp)
            .firstOrNull;
        if (match == null) return;
        await _revokeEndpoint(
          spi,
          match,
          clientId: legacyWidgetClientId(spi.id),
        );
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

  Future<void> _revokeEndpoint(
    Spi spi,
    DirectMonitorEndpoint ep, {
    required String clientId,
  }) async {
    MonitorHttpClient? client;
    try {
      if (_revokeEndpointToken case final revoke?) {
        await revoke(spi, ep, clientId);
        return;
      }
      if (_revokeToken case final revoke?) {
        await revoke(spi, ep.toLegacyCredential());
        return;
      }
      client = MonitorHttpClient(_credentialFor(spi, ep), nodeId: ep.nodeId);
      await client.revokeWatchToken(clientId);
    } catch (e, s) {
      Loggers.app.warning(
        'Revoke widget token for ${spi.id}:${ep.nodeId}',
        e,
        s,
      );
    } finally {
      client?.dispose();
    }
  }

  void dispose() {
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
