import 'dart:convert';

import 'package:meta/meta.dart';
import 'package:server_box/core/utils/blake3.dart';
import 'package:server_box/core/utils/secure_endpoint.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/legacy_spi.dart' show RouteIds;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/route_graph.dart';
import 'package:server_box/data/model/server/monitor/agent_endpoint.dart';
import 'package:server_box/data/model/server/monitor/monitor_http_credential.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/store/credential.dart';
import 'package:server_box/data/store/node.dart';
import 'package:server_box/data/store/pending_ref.dart';
import 'package:server_box/data/store/stores.dart';

/// A direct (no `via` hop, no pending `via`) enabled `MonitorNode` endpoint
/// resolved from a server's `routes` for surfaces that speak straight to the
/// agent (Apple Watch, home-screen widgets) (#2107).
@immutable
final class DirectMonitorEndpoint {
  DirectMonitorEndpoint({
    required this.nodeId,
    required String url,
    this.pwd,
    this.legacyUser,
    this.certSha256,
    this.allowInsecure = false,
  }) : url = url.trim(),
       endpoint = normalizeAgentEndpoint(url);

  final String nodeId;
  final String url;

  /// Normalized agent endpoint (`normalizeAgentEndpoint(url)`).
  final String endpoint;
  final String? pwd;
  final String? legacyUser;
  final String? certSha256;
  final bool allowInsecure;

  /// Key capturing every property that requires re-minting a scoped token when
  /// changed.
  Object get issueKey =>
      (nodeId, endpoint, pwd, legacyUser, certSha256, allowInsecure);

  /// Temporary bridge for constructing an ad-hoc `MonitorHttpClient` for a
  /// single mint/revoke call.
  MonitorHttpCredential toLegacyCredential() => MonitorHttpCredential(
    addr: url,
    pwd: pwd,
    legacyUser: legacyUser,
    certSha256: certSha256,
    allowInsecure: allowInsecure,
  );

  @override
  bool operator ==(Object other) =>
      other is DirectMonitorEndpoint &&
      other.nodeId == nodeId &&
      other.url == url &&
      other.endpoint == endpoint &&
      other.pwd == pwd &&
      other.legacyUser == legacyUser &&
      other.certSha256 == certSha256 &&
      other.allowInsecure == allowInsecure;

  @override
  int get hashCode =>
      Object.hash(nodeId, url, endpoint, pwd, legacyUser, certSha256, allowInsecure);

  @override
  String toString() => 'DirectMonitorEndpoint($nodeId, $endpoint)';
}

/// Shared route-backed queries over [Spi.routes], [Stores.node], and
/// [Stores.credential] (#2107 PR 4).
///
/// Centralizes route inspection so feature callers do not duplicate store
/// lookups or read legacy `Spi` connection fields directly. Falls back to
/// legacy fields only when `spi.routes` is empty (unmigrated in-memory fixtures).
abstract final class SpiRouteQuery {
  static Node? _lookupNode(
    String nodeId, {
    Map<String, Node>? nodesById,
    required bool hasNodeStore,
  }) {
    if (nodesById != null) return nodesById[nodeId];
    if (!hasNodeStore) return null;
    return Stores.node.fetchOne(nodeId);
  }

  static route.Credential? _lookupCredential(
    String credentialId, {
    Map<String, route.Credential>? credentialsById,
    required bool hasCredStore,
  }) {
    if (credentialsById != null) return credentialsById[credentialId];
    if (!hasCredStore) return null;
    return Stores.credential.fetchOne(credentialId);
  }

  /// Enabled destination [Node]s of [spi] in route priority order.
  static List<Node> enabledDestinationsOf(
    Spi spi, {
    Map<String, Node>? nodesById,
  }) {
    if (spi.routes.isEmpty) return const [];
    final hasNodeStore = nodesById == null && getIt.isRegistered<NodeStore>();
    if (nodesById == null && !hasNodeStore) return const [];
    final out = <Node>[];
    for (final r in spi.routes) {
      if (!r.enabled) continue;
      final node = _lookupNode(
        r.nodeId,
        nodesById: nodesById,
        hasNodeStore: hasNodeStore,
      );
      if (node != null) out.add(node);
    }
    return out;
  }

  static bool _usesRoutes(Spi spi, Map<String, Node>? nodesById) =>
      spi.routes.isNotEmpty &&
      (nodesById != null || getIt.isRegistered<NodeStore>());

  /// Distinct destination [NodeKind]s reachable via enabled routes of [spi].
  static Set<NodeKind> enabledKindsOf(
    Spi spi, {
    Map<String, Node>? nodesById,
  }) {
    if (_usesRoutes(spi, nodesById)) {
      return {
        for (final n in enabledDestinationsOf(spi, nodesById: nodesById)) n.kind,
      };
    }
    // Fallback for in-memory legacy Spi instances without populated routes.
    // TODO(#2107): remove fallback once legacy Spi fields are deleted (PR 7).
    final kinds = <NodeKind>{};
    if (spi.local) kinds.add(NodeKind.local);
    if (spi.sshOn != null) kinds.add(NodeKind.ssh);
    if (spi.monitorOn != null) kinds.add(NodeKind.monitor);
    return kinds;
  }

  static bool hasEnabledKind(
    Spi spi,
    NodeKind kind, {
    Map<String, Node>? nodesById,
  }) => enabledKindsOf(spi, nodesById: nodesById).contains(kind);

  /// Whether [spi] represents a local-host server (an enabled [LocalNode]).
  static bool isLocalServer(
    Spi spi, {
    Map<String, Node>? nodesById,
  }) => hasEnabledKind(spi, NodeKind.local, nodesById: nodesById);

  /// Enabled [ServerTransport]s of [spi] in route priority order, optionally
  /// prioritizing [prefer] and filtering by [allowed].
  static List<ServerTransport> orderedTransportsOf(
    Spi spi, {
    ServerTransport? prefer,
    Set<ServerTransport>? allowed,
    Map<String, Node>? nodesById,
  }) {
    final ordered = <ServerTransport>[];
    if (_usesRoutes(spi, nodesById)) {
      for (final node in enabledDestinationsOf(spi, nodesById: nodesById)) {
        final t = switch (node.kind) {
          NodeKind.ssh => ServerTransport.ssh,
          NodeKind.monitor => ServerTransport.monitorHttp,
          NodeKind.local => ServerTransport.local,
          NodeKind.proxy ||
          NodeKind.tailscale ||
          NodeKind.tailcat ||
          NodeKind.command => null,
        };
        if (t == null) continue;
        if (allowed != null && !allowed.contains(t)) continue;
        if (!ordered.contains(t)) ordered.add(t);
      }
    } else {
      // TODO(#2107): remove legacy fallback in PR 7c.
      void add(ServerTransport t) {
        if (allowed != null && !allowed.contains(t)) return;
        if (!ordered.contains(t)) ordered.add(t);
      }
      if (spi.local) {
        add(ServerTransport.local);
      } else {
        final hasSsh = spi.sshOn != null;
        final hasMon = spi.monitorOn != null;
        if (spi.preferredTransport == ServerTransport.monitorHttp) {
          if (hasMon) add(ServerTransport.monitorHttp);
          if (hasSsh) add(ServerTransport.ssh);
        } else {
          if (hasSsh) add(ServerTransport.ssh);
          if (hasMon) add(ServerTransport.monitorHttp);
        }
      }
    }
    if (prefer != null) {
      final idx = ordered.indexOf(prefer);
      if (idx > 0) {
        ordered.removeAt(idx);
        ordered.insert(0, prefer);
      }
    }
    return ordered;
  }

  /// Leading enabled [ServerTransport] of [spi] in route priority order,
  /// falling back to `spi.transport` when no routes are enabled.
  static ServerTransport primaryTransportOf(
    Spi spi, {
    Map<String, Node>? nodesById,
  }) =>
      orderedTransportsOf(spi, nodesById: nodesById).firstOrNull ??
      spi.transport;

  /// Second enabled [ServerTransport] of [spi] in route priority order, or
  /// null when only one transport is configured.
  static ServerTransport? fallbackTransportOf(
    Spi spi, {
    Map<String, Node>? nodesById,
  }) {
    final ordered = orderedTransportsOf(spi, nodesById: nodesById);
    return ordered.length > 1 ? ordered[1] : null;
  }

  /// First enabled [SshNode] in [spi.routes], if any.
  ///
  /// When [includeDisabled] is true, falls back to the first disabled [SshNode]
  /// if no enabled [SshNode] exists.
  static SshNode? primarySshNodeOf(
    Spi spi, {
    Map<String, Node>? nodesById,
    bool includeDisabled = false,
  }) {
    if (spi.routes.isEmpty) return null;
    final hasNodeStore = nodesById == null && getIt.isRegistered<NodeStore>();
    if (nodesById == null && !hasNodeStore) return null;
    SshNode? firstDisabled;
    for (final r in spi.routes) {
      if (!r.enabled && (!includeDisabled || firstDisabled != null)) continue;
      final node = _lookupNode(
        r.nodeId,
        nodesById: nodesById,
        hasNodeStore: hasNodeStore,
      );
      if (node is! SshNode) continue;
      if (r.enabled) return node;
      firstDisabled ??= node;
    }
    return firstDisabled;
  }

  /// Credential of the first enabled [SshNode] in [spi.routes] whose
  /// credential resolves to a [route.SshCredential], if any.
  ///
  /// When [includeDisabled] is true, falls back to the first disabled
  /// [SshNode] with a resolvable [route.SshCredential] if no enabled one
  /// resolves. Matches `RouteDraftState.primarySshCredential`.
  static route.SshCredential? primarySshCredentialOf(
    Spi spi, {
    Map<String, Node>? nodesById,
    Map<String, route.Credential>? credentialsById,
    bool includeDisabled = false,
  }) {
    if (spi.routes.isEmpty) return null;
    final hasNodeStore = nodesById == null && getIt.isRegistered<NodeStore>();
    if (nodesById == null && !hasNodeStore) return null;
    final hasCredStore =
        credentialsById == null && getIt.isRegistered<CredentialStore>();
    if (credentialsById == null && !hasCredStore) return null;
    route.SshCredential? firstDisabled;
    for (final r in spi.routes) {
      if (!r.enabled && (!includeDisabled || firstDisabled != null)) continue;
      final node = _lookupNode(
        r.nodeId,
        nodesById: nodesById,
        hasNodeStore: hasNodeStore,
      );
      if (node is! SshNode) continue;
      final cred = _lookupCredential(
        node.credentialId,
        credentialsById: credentialsById,
        hasCredStore: hasCredStore,
      );
      if (cred is! route.SshCredential) continue;
      if (r.enabled) return cred;
      firstDisabled ??= cred;
    }
    return firstDisabled;
  }

  /// Effective SSH username of [spi]'s leading enabled SSH route.
  static String? primarySshUserOf(
    Spi spi, {
    Map<String, Node>? nodesById,
    Map<String, route.Credential>? credentialsById,
  }) {
    if (_usesRoutes(spi, nodesById)) {
      return primarySshCredentialOf(
        spi,
        nodesById: nodesById,
        credentialsById: credentialsById,
      )?.user;
    }
    // TODO(#2107): remove legacy fallback in PR 7.
    return spi.ssh?.user;
  }

  /// Whether [spi]'s leading SSH user is `root`.
  static bool isRootUserOf(
    Spi spi, {
    Map<String, Node>? nodesById,
    Map<String, route.Credential>? credentialsById,
  }) => primarySshUserOf(
        spi,
        nodesById: nodesById,
        credentialsById: credentialsById,
      ) ==
      'root';

  /// Enabled [MonitorNode]s of [spi] in route order.
  static List<MonitorNode> enabledMonitorNodesOf(
    Spi spi, {
    Map<String, Node>? nodesById,
  }) => [
    for (final node in enabledDestinationsOf(spi, nodesById: nodesById))
      if (node is MonitorNode) node,
  ];

  /// First enabled [MonitorNode] of [spi] whose URL is plaintext HTTP without
  /// `allowInsecure`, along with whether it is the leading Monitor route.
  static ({String addr, bool isPrimary})? insecureMonitorEndpointOf(
    Spi spi, {
    Map<String, Node>? nodesById,
  }) {
    if (_usesRoutes(spi, nodesById)) {
      final nodes = enabledMonitorNodesOf(spi, nodesById: nodesById);
      for (var i = 0; i < nodes.length; i++) {
        final node = nodes[i];
        if (node.allowInsecure) continue;
        if (!isSecureRemoteEndpoint(node.url)) {
          return (addr: node.url.toString(), isPrimary: i == 0);
        }
      }
      return null;
    }
    // TODO(#2107): remove legacy fallback in PR 7.
    final legacy = spi.monitorOn;
    final plain = legacy?.insecureAddr;
    if (plain == null) return null;
    return (addr: plain, isPrimary: plain == legacy!.addr);
  }

  /// Enabled direct (`via == null` and not pending a `via`) `MonitorNode`
  /// endpoints of [spi], in route order, deduplicated by `nodeId`.
  ///
  /// Used by Watch and home-screen widgets (#2107): those surfaces run outside
  /// the main app's dial layer and can reach only direct HTTP(S) Monitor URLs.
  static List<DirectMonitorEndpoint> directMonitorEndpointsOf(
    Spi spi, {
    Map<String, Node>? nodesById,
    Map<String, route.Credential>? credentialsById,
    Map<String, String>? pendingNodeVias,
  }) {
    if (spi.routes.isNotEmpty) {
      final hasNodeStore =
          nodesById == null && getIt.isRegistered<NodeStore>();
      if (nodesById != null || hasNodeStore) {
        final hasCredStore =
            credentialsById == null && getIt.isRegistered<CredentialStore>();
        final pending =
            pendingNodeVias ??
            (hasNodeStore ? PendingRefs.allNodeVias(Stores.node.db) : const {});
        final out = <DirectMonitorEndpoint>[];
        final seenNodeIds = <String>{};
        for (final r in spi.routes) {
          if (!r.enabled) continue;
          final node = _lookupNode(
            r.nodeId,
            nodesById: nodesById,
            hasNodeStore: hasNodeStore,
          );
          if (node is! MonitorNode) continue;
          if (node.via != null || pending.containsKey(node.id)) continue;
          if (!seenNodeIds.add(node.id)) continue;
          final cred = _lookupCredential(
            node.credentialId,
            credentialsById: credentialsById,
            hasCredStore: hasCredStore,
          );
          if (cred is! route.MonitorCredential) continue;
          final rawUrl = node.url.toString().trim();
          if (rawUrl.isEmpty) continue;
          out.add(
            DirectMonitorEndpoint(
              nodeId: node.id,
              url: rawUrl,
              pwd: cred.pwd,
              certSha256: node.certSha256,
              allowInsecure: node.allowInsecure,
            ),
          );
        }
        return out;
      }
    }

    // Fallback for in-memory legacy Spi instances without routes.
    // TODO(#2107): remove fallback in PR 7.
    final legacy = spi.monitorDirect;
    if (legacy == null) return const [];
    final out = <DirectMonitorEndpoint>[
      DirectMonitorEndpoint(
        nodeId: RouteIds.monitorNode(spi.id),
        url: legacy.addr,
        pwd: legacy.pwd,
        legacyUser: legacy.legacyUser,
        certSha256: legacy.certSha256,
        allowInsecure: legacy.allowInsecure,
      ),
    ];
    final fb = legacy.fallbackAddr?.trim();
    if (fb != null && fb.isNotEmpty) {
      out.add(
        DirectMonitorEndpoint(
          nodeId: RouteIds.monitorNodeAlt(spi.id),
          url: fb,
          pwd: legacy.pwd,
          legacyUser: legacy.legacyUser,
          certSha256: legacy.certSha256,
          allowInsecure: legacy.allowInsecure,
        ),
      );
    }
    return out;
  }

  static String _pureRouteHash(List<String> parts) {
    final bytes = <int>[];
    for (var i = 0; i < parts.length; i++) {
      if (i > 0) bytes.add(0);
      bytes.addAll(utf8.encode(parts[i]));
    }
    return blake3HexDart(bytes);
  }

  /// Whether [primary] and [secondary] are the derived primary/fallback pair
  /// of one legacy `MonitorHttpCredential` (same Monitor agent at two URLs,
  /// sharing one token store). Independent `MonitorNode`s return false so one
  /// agent's scoped token is never sent to a different agent as `fallbackAddr`.
  static bool isLegacyMonitorFallbackPair(
    String serverId,
    DirectMonitorEndpoint primary,
    DirectMonitorEndpoint secondary,
  ) {
    if (secondary.endpoint.isEmpty || secondary.endpoint == primary.endpoint) {
      return false;
    }
    if (primary.nodeId != _pureRouteHash([serverId, 'monitor-node', '']) ||
        secondary.nodeId !=
            _pureRouteHash([serverId, 'monitor-node-alt', ''])) {
      return false;
    }
    return secondary.pwd == primary.pwd &&
        secondary.certSha256 == primary.certSha256 &&
        secondary.allowInsecure == primary.allowInsecure;
  }

  /// Monitor node IDs on [spi] that address the same agent as [nodeId]:
  /// always includes [nodeId], plus its derived legacy fallback peer when
  /// [isLegacyMonitorFallbackPair] holds. Independent Monitor nodes are never
  /// grouped together.
  ///
  /// When [graph] is supplied, equivalence is computed strictly from [graph]'s
  /// frozen routes, nodes, and credentials rather than live stores.
  static Set<String> equivalentMonitorAgentNodeIds(
    Spi spi,
    String nodeId, {
    RouteGraph? graph,
  }) {
    final ids = <String>{nodeId};
    final effectiveSpi = graph == null
        ? spi
        : Spi(
            id: graph.serverId,
            name: graph.serverName,
            routes: graph.routes,
            dialMode: graph.dialMode,
            sshUsage: graph.sshUsage,
          );
    final eps = directMonitorEndpointsOf(
      effectiveSpi,
      nodesById: graph?.nodes,
      credentialsById: graph?.credentials,
    );
    DirectMonitorEndpoint? anchor;
    for (final ep in eps) {
      if (ep.nodeId == nodeId) {
        anchor = ep;
        break;
      }
    }
    if (anchor == null) return ids;
    for (final other in eps) {
      if (other.nodeId == nodeId) continue;
      if (isLegacyMonitorFallbackPair(effectiveSpi.id, anchor, other) ||
          isLegacyMonitorFallbackPair(effectiveSpi.id, other, anchor)) {
        ids.add(other.nodeId);
      }
    }
    return ids;
  }

  /// Human-readable primary address of [spi] derived from its enabled routes.
  static String displayAddrOf(
    Spi spi, {
    Map<String, Node>? nodesById,
    Map<String, route.Credential>? credentialsById,
  }) {
    final destinations = enabledDestinationsOf(spi, nodesById: nodesById);
    if (destinations.isNotEmpty) {
      final first = destinations.first;
      switch (first) {
        case LocalNode():
          return 'localhost';
        case MonitorNode():
          return first.url.toString();
        case SshNode():
          final hasNodeStore =
              nodesById == null && getIt.isRegistered<NodeStore>();
          final viaNode = first.via == null
              ? null
              : _lookupNode(
                  first.via!,
                  nodesById: nodesById,
                  hasNodeStore: hasNodeStore,
                );
          final hasCredStore =
              credentialsById == null && getIt.isRegistered<CredentialStore>();
          final cred = _lookupCredential(
            first.credentialId,
            credentialsById: credentialsById,
            hasCredStore: hasCredStore,
          );
          final user = cred is route.SshCredential ? cred.user : null;
          final trimmedHost = first.host.trim();
          final host = (viaNode is TailcatNode || trimmedHost.isEmpty)
              ? 'tailcat'
              : (trimmedHost.contains(':') && !trimmedHost.startsWith('[')
                    ? '[$trimmedHost]'
                    : trimmedHost);
          final hostPort = '$host:${first.port}';
          return user == null || user.isEmpty ? hostPort : '$user@$hostPort';
        case ProxyNode() || TailscaleNode() || TailcatNode() || CommandNode():
          break;
      }
    }
    // TODO(#2107): remove fallback in PR 7.
    return spi.displayAddr;
  }
}
