import 'dart:convert';

import 'package:meta/meta.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/utils/blake3.dart';
import 'package:server_box/data/model/server/monitor/agent_endpoint.dart';
import 'package:server_box/data/model/server/server_private_info.dart';

/// Deterministic compact `client_id` for a scoped Watch or Widget token.
///
/// When [nodeId] is supplied:
/// - Without [installationId], hashes `(serverId, nodeId)` with BLAKE3 into a
///   fixed-width `${prefix}2:<32-hex>` identifier (39–40 bytes).
/// - With [installationId], hashes `(installationId, serverId, nodeId)` with
///   BLAKE3 into a fixed-width `${prefix}3:<32-hex>` identifier (39–40 bytes),
///   giving each app installation its own credential slot while retaining one
///   isolated slot per direct `MonitorNode`.
///
/// All forms stay well under the agent's 128-byte `client_id` cap, keep
/// namespaces distinct (`watch*:` vs `widget*:`), and never collide with
/// legacy `$prefix:$serverId` IDs.
String scopedEndpointClientId(
  String prefix,
  String serverId, [
  String? nodeId,
  String? installationId,
]) {
  if (nodeId == null || nodeId.isEmpty) return '$prefix:$serverId';
  if (installationId != null && installationId.isNotEmpty) {
    final installBytes = utf8.encode(installationId);
    final serverBytes = utf8.encode(serverId);
    final nodeBytes = utf8.encode(nodeId);
    final digest = blake3HexDart([
      ...utf8.encode('${installBytes.length}:'),
      ...installBytes,
      ...utf8.encode('${serverBytes.length}:'),
      ...serverBytes,
      ...nodeBytes,
    ]).substring(0, 32);
    return '${prefix}3:$digest';
  }
  final digest = blake3HexDart(
    utf8.encode('$serverId\x00$nodeId'),
  ).substring(0, 32);
  return '${prefix}2:$digest';
}

/// A read-only credential this app obtained from one `monitor` agent on behalf
/// of a second surface — an Apple Watch, or a home-screen widget.
///
/// The agent mints these at `POST /api/v1/watch-token`, scoped to a
/// `client_id` and independently revocable, and they reach exactly three
/// endpoints: `/status`, `/metrics` and `/metrics/history`. That limit is the
/// agent's route table rather than anything carried in the token, and is
/// locked there by `monitor/tests/watch_token_scope.rs`.
///
/// [endpoint] travels with the token because the token is only meaningful
/// against the agent that issued it: point a server at a different address and
/// the stored credential is not stale, it is *wrong*, and reusing it would
/// send one agent's token to another.
@immutable
class ScopedToken {
  const ScopedToken({
    required this.token,
    required this.endpoint,
    this.expiresAt = 0,
    this.opaque = false,
    this.legacySlot = false,
    this.clientId,
  });

  /// A credential this side knows *about* but cannot read.
  ///
  /// The home widgets keep theirs in the platform credential store, and the
  /// channel answers with the endpoint and the deadline only — everything the
  /// renewal decision needs, without carrying the bytes back across. [token]
  /// is then a placeholder.
  const ScopedToken.held({
    required String endpoint,
    required int expiresAt,
    bool legacySlot = false,
    String? clientId,
  }) : this(
         token: _heldPlaceholder,
         endpoint: endpoint,
         expiresAt: expiresAt,
         opaque: true,
         legacySlot: legacySlot,
         clientId: clientId,
       );

  static const _heldPlaceholder = 'held';

  final String token;

  /// Whether [token] is a placeholder rather than the credential.
  ///
  /// Publishing one of these would overwrite the real credential with the
  /// word "held", and every request after it answers 401 — which is exactly
  /// what happened: the first push issued a real token, and the next one found
  /// it reusable and wrote the placeholder over it.
  final bool opaque;

  /// Whether this token came from a legacy single-slot `watch:$serverId` /
  /// `widget:$serverId` payload (pre-#2107) and should be kept for the first
  /// endpoint until that endpoint mints its own per-node token, then revoked.
  final bool legacySlot;

  /// Non-secret agent `client_id` under which this credential was minted, when
  /// known (e.g. `widget3:<hash>`).
  final String? clientId;

  /// The normalized agent address this was issued by — see
  /// [normalizeAgentEndpoint].
  final String endpoint;

  /// Seconds since epoch, as the agent reported it.
  ///
  /// Zero means "not known", which is what a token minted by a build that
  /// discarded the agent's `expires_at` looks like. Treated as due for
  /// renewal rather than as valid forever: the agent's lifetime is 90 days,
  /// and an install carrying one of those has no other way back to a known
  /// expiry.
  final int expiresAt;

  /// How long before expiry a token is replaced.
  ///
  /// Renewal only happens when something asks for the token set to be
  /// rebuilt — a launch, a server edit, a watch reconnecting — so the window
  /// has to be wide enough that one of those is likely to fall inside it.
  /// Two weeks against the agent's ninety is generous in the direction that
  /// costs one HTTP request and stingy in the direction that costs a silent
  /// 401 on a device with no way to report it.
  static const renewBefore = Duration(days: 14);

  bool get isEmpty => token.isEmpty;

  ScopedToken copyWith({bool? legacySlot, String? clientId}) => ScopedToken(
    token: token,
    endpoint: endpoint,
    expiresAt: expiresAt,
    opaque: opaque,
    legacySlot: legacySlot ?? this.legacySlot,
    clientId: clientId ?? this.clientId,
  );

  /// Whether this can be handed over again as-is for [endpoint].
  ///
  /// [now] is passed in rather than read here so the decision stays a pure
  /// function of its inputs.
  bool servesEndpoint(String endpoint, DateTime now) {
    if (isEmpty) return false;
    if (this.endpoint != normalizeAgentEndpoint(endpoint)) return false;
    if (expiresAt <= 0) return false;
    final remaining = DateTime.fromMillisecondsSinceEpoch(
      expiresAt * 1000,
      isUtc: true,
    ).difference(now.toUtc());
    return remaining > renewBefore;
  }

  @override
  bool operator ==(Object other) =>
      other is ScopedToken &&
      other.token == token &&
      other.endpoint == endpoint &&
      other.expiresAt == expiresAt &&
      other.opaque == opaque &&
      other.legacySlot == legacySlot &&
      other.clientId == clientId;

  @override
  int get hashCode =>
      Object.hash(token, endpoint, expiresAt, opaque, legacySlot, clientId);

  @override
  String toString() => 'ScopedToken($endpoint, expires $expiresAt)';
}

/// Slot key identifying one direct `MonitorNode` endpoint on a server (#2107).
typedef ScopedEndpointSlotKey = (String serverId, String nodeId);

/// Which of [serverIds]'s direct `MonitorNode` endpoints already hold a token
/// that can be handed over again, and which have to be issued a fresh one
/// (#2107).
///
/// [existing] holds per-endpoint tokens keyed by `(serverId, nodeId)`.
/// [legacyExisting] holds pre-#2107 single-slot tokens keyed by `serverId`;
/// when present and valid for a server's **first** direct endpoint, it is
/// returned with `legacySlot: true` so the endpoint keeps working until it
/// mints its own `watch:$serverId:$nodeId` token and revokes the legacy one.
Map<ScopedEndpointSlotKey, ScopedToken> reusableEndpointTokens({
  required List<String> serverIds,
  required Spi? Function(String id) lookup,
  required Map<ScopedEndpointSlotKey, ScopedToken> existing,
  required DateTime now,
  Map<String, ScopedToken> legacyExisting = const {},
  Set<ScopedEndpointSlotKey> invalidatedSlots = const {},
  Set<String> invalidatedServerIds = const {},
  List<DirectMonitorEndpoint> Function(Spi spi)? endpointsOf,
}) {
  final resolveEndpoints = endpointsOf ?? SpiRouteQuery.directMonitorEndpointsOf;
  final reusable = <ScopedEndpointSlotKey, ScopedToken>{};
  for (final id in serverIds) {
    if (invalidatedServerIds.contains(id)) continue;
    final spi = lookup(id);
    if (spi == null) continue;
    final endpoints = resolveEndpoints(spi);
    for (var i = 0; i < endpoints.length; i++) {
      final ep = endpoints[i];
      final slotKey = (id, ep.nodeId);
      if (invalidatedSlots.contains(slotKey)) continue;
      final held = existing[slotKey];
      if (held != null && held.servesEndpoint(ep.endpoint, now)) {
        reusable[slotKey] = held;
        continue;
      }
      if (i == 0) {
        final legacy = legacyExisting[id];
        if (legacy != null && legacy.servesEndpoint(ep.endpoint, now)) {
          reusable[slotKey] = legacy.copyWith(legacySlot: true);
        }
      }
    }
  }
  return reusable;
}

/// Which of [serverIds] already hold a token that can be handed over again,
/// and which have to be issued a fresh one.
///
/// Pure, and separate from the issuing, because every interesting case here is
/// a decision rather than a request: an address that changed, an expiry that
/// crept up, a server that lost its monitor configuration between two pushes.
/// The IO around it is one `POST` per id this does not return.
Map<String, ScopedToken> reusableScopedTokens({
  required List<String> serverIds,
  required Spi? Function(String id) lookup,
  required Map<String, ScopedToken> existing,
  required DateTime now,
  Set<String> invalidatedIds = const {},
}) {
  final reusable = <String, ScopedToken>{};
  for (final id in serverIds) {
    if (invalidatedIds.contains(id)) continue;
    final spi = lookup(id);
    if (spi == null) continue;
    final endpoints = SpiRouteQuery.directMonitorEndpointsOf(spi);
    final held = existing[id];
    if (endpoints.isEmpty || held == null) continue;
    if (held.servesEndpoint(endpoints.first.endpoint, now)) reusable[id] = held;
  }
  return reusable;
}

/// Computes the direct Monitor endpoints that [old] had and [next] no longer
/// uses (removed, disabled, moved behind a `via` hop, changed URL, or server
/// renamed).
List<DirectMonitorEndpoint> directMonitorEndpointsLeftBehind(
  Spi old,
  Spi next, {
  List<DirectMonitorEndpoint>? oldEndpoints,
  List<DirectMonitorEndpoint>? nextEndpoints,
}) {
  final previous = oldEndpoints ?? SpiRouteQuery.directMonitorEndpointsOf(old);
  if (previous.isEmpty) return const [];
  if (old.id != next.id) return previous;
  final current = nextEndpoints ?? SpiRouteQuery.directMonitorEndpointsOf(next);
  final currentByNodeId = {for (final ep in current) ep.nodeId: ep.endpoint};
  return [
    for (final ep in previous)
      if (currentByNodeId[ep.nodeId] != ep.endpoint) ep,
  ];
}

/// Hands back the credentials any agent the server is *moving away from* still
/// holds.
///
/// This is the only moment they can be revoked. Once the record has been
/// edited, the old address and the old login are gone — and a scoped token is
/// revoked by an authenticated call to the agent that issued it, so nothing
/// later has anything to authenticate with. A rebuild of the token set can
/// only ever stop *handing out* a credential; the agent-side row stays valid
/// for up to ninety days.
///
/// Compares direct `MonitorNode` endpoints per `nodeId` so removing or moving
/// one URL revokes only that endpoint's scoped token and leaves every other
/// direct URL on the server working (#2107).
void revokeScopedTokensLeftBehind(
  Spi old,
  Spi next, {
  void Function(Spi)? queueWatchRevoke,
  void Function(Spi)? queueWidgetRevoke,
  void Function(Spi, DirectMonitorEndpoint)? queueWatchEndpointRevoke,
  void Function(Spi, DirectMonitorEndpoint)? queueWidgetEndpointRevoke,
  List<DirectMonitorEndpoint>? oldEndpoints,
  List<DirectMonitorEndpoint>? nextEndpoints,
}) {
  final leftBehind = directMonitorEndpointsLeftBehind(
    old,
    next,
    oldEndpoints: oldEndpoints,
    nextEndpoints: nextEndpoints,
  );
  if (leftBehind.isEmpty) return;

  if (queueWatchEndpointRevoke != null) {
    for (final ep in leftBehind) {
      queueWatchEndpointRevoke(old, ep);
    }
  } else {
    queueWatchRevoke?.call(old);
  }

  if (queueWidgetEndpointRevoke != null) {
    for (final ep in leftBehind) {
      queueWidgetEndpointRevoke(old, ep);
    }
  } else {
    queueWidgetRevoke?.call(old);
  }
}
