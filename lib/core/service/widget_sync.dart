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
      _writePayload = null;

  @visibleForTesting
  WidgetSync.forTest({
    this._issueToken,
    this._revokeToken,
    this._issueEndpointToken,
    this._revokeEndpointToken,
    required Future<void> Function(String) this._writePayload,
  });

  static final instance = WidgetSync._();

  /// Non-secret metadata stored in `sync_state` recording which `nodeId` a
  /// single-endpoint native widget token (`widget:$serverId:$nodeId`) belongs
  /// to, so single-endpoint native builds (`widgetTokenState` without `nodeId`)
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

  final _deletions = <String, Future<void>>{};
  final _edits = <ScopedEndpointSlotKey, Future<void>>{};

  /// The endpoint an edit's revoke covered, so the backstop leaves it alone.
  final _editedFrom = <ScopedEndpointSlotKey, String>{};

  /// Bumped by each edit, so a token minted before one is not published.
  final _editGens = <ScopedEndpointSlotKey, int>{};
  final _deletedDuringPush = <String>{};
  final _invalidatedSlots = <ScopedEndpointSlotKey>{};
  final _invalidatedServers = <String>{};

  /// Non-secret metadata (`endpoint`, `expiresAt`, opaque placeholder) for
  /// per-endpoint slots successfully published in this run.
  final _publishedSlotMeta = <ScopedEndpointSlotKey, ScopedToken>{};

  /// Servers currently known to still hold an un-upgraded legacy
  /// `widget:$serverId` token on the native side, mapped to the normalized
  /// issuing endpoint so edits to another endpoint never revoke or clear the
  /// wrong marker.
  final _legacyEndpoints = <String, String>{};

  bool get _supported =>
      _issueToken != null || _issueEndpointToken != null || isIOS || isAndroid;

  bool _canPublishServer(Spi spi) =>
      !_deletions.containsKey(spi.id) &&
      !_deletedDuringPush.contains(spi.id) &&
      _currentEndpointsOf(spi.id).isNotEmpty;

  bool _canPublishSlot(Spi spi, String nodeId) =>
      !_deletions.containsKey(spi.id) &&
      !_deletedDuringPush.contains(spi.id) &&
      _currentEndpointOf(spi.id, nodeId) != null;

  List<DirectMonitorEndpoint> _currentEndpointsOf(String serverId) {
    final spi = Stores.server.fetchOneRaw(serverId);
    if (spi == null) return const [];
    return SpiRouteQuery.directMonitorEndpointsOf(spi);
  }

  DirectMonitorEndpoint? _currentEndpointOf(String serverId, String nodeId) {
    for (final ep in _currentEndpointsOf(serverId)) {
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
    final legacyRevokesAfterPublish = <(Spi, DirectMonitorEndpoint)>[];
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
    );

    for (final spi in servers) {
      if (!_canPublishServer(spi)) continue;
      final directEndpoints = SpiRouteQuery.directMonitorEndpointsOf(spi);
      for (final ep in directEndpoints) {
        final slotKey = (spi.id, ep.nodeId);
        if (!_canPublishSlot(spi, ep.nodeId)) continue;
        final existingTok = tokens[slotKey];
        final upgradingLegacy = existingTok?.legacySlot ?? false;
        if (existingTok != null && !upgradingLegacy) continue;
        if (_edits.containsKey(slotKey)) continue;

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
          if (upgradingLegacy) {
            // Defer revoking legacy `widget:$serverId` until `_writePayload`
            // persists the replacement token on the native side.
            legacyRevokesAfterPublish.add((
              spi,
              DirectMonitorEndpoint(
                nodeId: ep.nodeId,
                url: existingTok!.endpoint,
                pwd: ep.pwd,
                legacyUser: ep.legacyUser,
                certSha256: ep.certSha256,
                allowInsecure: ep.allowInsecure,
              ),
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

    final published = servers.where(_canPublishServer).toList();
    try {
      await (_writePayload ?? MethodChans.publishWidgetServers)(
        jsonEncode(
          payloadFrom(servers: published, endpointTokens: tokens),
        ),
      );
      final publishedSlots = <ScopedEndpointSlotKey>{
        for (final spi in published)
          for (final ep in SpiRouteQuery.directMonitorEndpointsOf(spi))
            (spi.id, ep.nodeId),
      };
      final publishedIds = published.map((spi) => spi.id).toSet();

      // Record non-secret slot metadata now that the native side persisted it.
      final upgradedForDisk = <String, ({String nodeId, String endpoint, int expiresAt})>{};
      for (final spi in published) {
        final eps = SpiRouteQuery.directMonitorEndpointsOf(spi);
        for (var i = 0; i < eps.length; i++) {
          final ep = eps[i];
          final slotKey = (spi.id, ep.nodeId);
          final tok = tokens[slotKey];
          if (tok == null || tok.isEmpty || tok.legacySlot) continue;
          _publishedSlotMeta[slotKey] = ScopedToken.held(
            endpoint: tok.endpoint,
            expiresAt: tok.expiresAt,
          );
          if (i == 0) {
            upgradedForDisk[spi.id] = (
              nodeId: ep.nodeId,
              endpoint: tok.endpoint,
              expiresAt: tok.expiresAt,
            );
            _legacyEndpoints.remove(spi.id);
          }
        }
      }
      _publishedSlotMeta.removeWhere((k, _) => !publishedSlots.contains(k));
      _writeUpgradedMeta(upgradedForDisk);

      // Now that the replacement token is persisted on the native side,
      // best-effort revoke any upgraded legacy `widget:$serverId` tokens.
      for (final (spi, ep) in legacyRevokesAfterPublish) {
        if (stale.contains((spi.id, ep.nodeId))) continue;
        unawaited(
          _revokeEndpoint(
            spi,
            ep,
            clientId: legacyWidgetClientId(spi.id),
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
    }
  }

  bool _movedSince(Spi spi, String nodeId, String endpoint) {
    final slotKey = (spi.id, nodeId);
    if (_edits.containsKey(slotKey)) return true;
    final latest = _currentEndpointOf(spi.id, nodeId);
    return latest == null || latest.endpoint != endpoint;
  }

  Future<ScopedToken> _issueAt(Spi spi, DirectMonitorEndpoint ep) async {
    final clientId = widgetClientId(spi.id, ep.nodeId);
    if (_issueEndpointToken case final issue?) {
      return issue(spi, ep, clientId);
    }
    if (_issueToken case final issue?) return issue(spi, ep.endpoint);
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
  }

  /// The agent-side `client_id` a widget token is scoped to (#2107).
  static String widgetClientId(String serverId, [String? nodeId]) =>
      (nodeId == null || nodeId.isEmpty)
      ? 'widget:$serverId'
      : 'widget:$serverId:$nodeId';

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
    try {
      final raw = await MethodChans.widgetTokenState();
      if (raw != null && raw.isNotEmpty) {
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
              _legacyEndpoints.remove(id);
            } else {
              // Single-endpoint native store confirmed a live credential for
              // `id` at `normalized`. If local metadata confirms it was already
              // minted under `widget:$id:$nodeId`, treat it as upgraded so
              // subsequent pushes do not re-mint or re-revoke `widget:$id`.
              final upgraded = upgradedMeta[id];
              if (upgraded != null && upgraded.endpoint == normalized) {
                endpoints[(id, upgraded.nodeId)] = ScopedToken.held(
                  endpoint: normalized,
                  expiresAt: expiresAt,
                );
                _legacyEndpoints.remove(id);
              } else {
                legacy[id] = ScopedToken.held(
                  endpoint: normalized,
                  expiresAt: expiresAt,
                  legacySlot: true,
                );
                _legacyEndpoints[id] = normalized;
              }
            }
          }
        }
      }
    } catch (e, s) {
      Loggers.app.info('Could not read the widget token state', e, s);
    }
    // Reuse secondary-endpoint tokens published in this process while single-
    // endpoint native stores only report the primary slot in widgetTokenState.
    for (final e in _publishedSlotMeta.entries) {
      if (endpoints.containsKey(e.key) || legacy.containsKey(e.key.$1)) {
        continue;
      }
      endpoints[e.key] = e.value;
    }
    return (endpoints: endpoints, legacy: legacy);
  }

  /// The payload as a pure function of its inputs.
  ///
  /// Carries an `endpoints` list (one entry per direct `MonitorNode`) AND
  /// preserves the legacy top-level single-endpoint fields from the first
  /// endpoint for older native widget builds (#2107).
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
      final firstToken = endpointTokens != null
          ? endpointTokens[(spi.id, firstEp.nodeId)]
          : tokens[spi.id];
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
          for (var i = 0; i < directEndpoints.length; i++)
            () {
              final ep = directEndpoints[i];
              final tok = endpointTokens != null
                  ? endpointTokens[(spi.id, ep.nodeId)]
                  : (i == 0 ? tokens[spi.id] : null);
              return {
                'nodeId': ep.nodeId,
                'addr': ep.endpoint,
                if (tok != null && !tok.isEmpty && !tok.opaque)
                  'token': tok.token,
                'expiresAt': tok?.expiresAt ?? 0,
                'certSha256': ?ep.certSha256,
                'allowInsecure': ep.allowInsecure,
              };
            }(),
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
    _publishedSlotMeta.remove(slotKey);
    _editedFrom[slotKey] = ep.endpoint;
    final revokeLegacy = _legacyEndpoints[old.id] == ep.endpoint;
    if (revokeLegacy) _legacyEndpoints.remove(old.id);
    late final Future<void> revoke;
    revoke = Future.wait<void>([
      ?_edits[slotKey],
      _revokeEndpoint(
        old,
        ep,
        clientId: widgetClientId(old.id, ep.nodeId),
      ),
      if (revokeLegacy)
        _revokeEndpoint(
          old,
          ep,
          clientId: legacyWidgetClientId(old.id),
        ),
    ]).then<void>((_) {
      if (!identical(_edits[slotKey], revoke)) return;
      _edits.remove(slotKey);
      if (_currentEndpointsOf(old.id).isNotEmpty) unawaited(push());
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
    final legacyEndpoint = _legacyEndpoints.remove(id);
    final endpoints = SpiRouteQuery.directMonitorEndpointsOf(spi);
    for (final ep in endpoints) {
      final slotKey = (id, ep.nodeId);
      _invalidatedSlots.add(slotKey);
      _publishedSlotMeta.remove(slotKey);
    }
    final legacyTarget = legacyEndpoint == null
        ? null
        : endpoints.where((e) => e.endpoint == legacyEndpoint).firstOrNull ??
            (endpoints.isEmpty
                ? null
                : DirectMonitorEndpoint(
                    nodeId: endpoints.first.nodeId,
                    url: legacyEndpoint,
                    pwd: endpoints.first.pwd,
                    legacyUser: endpoints.first.legacyUser,
                    certSha256: endpoints.first.certSha256,
                    allowInsecure: endpoints.first.allowInsecure,
                  ));
    final revoke = Future.wait<void>([
      ?_deletions[id],
      for (final ep in endpoints)
        _revokeEndpoint(
          spi,
          ep,
          clientId: widgetClientId(spi.id, ep.nodeId),
        ),
      if (legacyTarget != null)
        _revokeEndpoint(
          spi,
          legacyTarget,
          clientId: legacyWidgetClientId(spi.id),
        ),
    ]).then<void>((_) {});
    _deletions[id] = revoke;
    return () {
      unawaited(
        revoke.then((_) {
          if (!identical(_deletions[id], revoke)) return;
          _deletions.remove(id);
          if (_currentEndpointsOf(id).isNotEmpty) unawaited(push());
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
      client = MonitorHttpClient(ep.toLegacyCredential(), nodeId: ep.nodeId);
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
    _publishedSlotMeta.clear();
    _legacyEndpoints.clear();
    unawaited(_serverStoreSub?.cancel());
    _serverStoreSub = null;
    unawaited(_nodeStoreSub?.cancel());
    _nodeStoreSub = null;
    unawaited(_credStoreSub?.cancel());
    _credStoreSub = null;
  }
}
