import 'dart:convert';

import 'package:meta/meta.dart';
import 'package:server_box/core/monitor/monitor_login_devices.dart';
import 'package:server_box/core/utils/blake3.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/route_graph.dart';
import 'package:server_box/data/model/server/monitor/agent_endpoint.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/store/credential.dart';
import 'package:server_box/data/store/node.dart';
import 'package:server_box/data/store/pending_ref.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/data/store/tailscale_account.dart';

/// A direct (no `via` hop, no pending `via`) enabled `MonitorNode` endpoint
/// resolved from a server's `routes` for surfaces that speak straight to the
/// agent (Apple Watch, home-screen widgets) (#2107).
@immutable
final class DirectMonitorEndpoint {
  DirectMonitorEndpoint({
    required this.nodeId,
    required String url,
    this.pwd,
    this.certSha256,
    this.allowInsecure = false,
    int? deviceGeneration,
    this.legacyPeer,
  }) : url = url.trim(),
       endpoint = normalizeAgentEndpoint(url),
       deviceGeneration =
           deviceGeneration ?? MonitorLoginDevices.generationOf(nodeId);

  final String nodeId;
  final String url;

  /// Normalized agent endpoint (`normalizeAgentEndpoint(url)`).
  final String endpoint;
  final String? pwd;
  final String? certSha256;
  final bool allowInsecure;

  /// [nodeId]'s `MonitorLoginDevices.generationOf` when this was read: a
  /// client made from it later stores no device token once the node has
  /// been edited since. Not part of equality.
  final int deviceGeneration;

  /// The other half of the legacy primary/fallback pair this is one of
  /// (two `MonitorNode`s one legacy credential became), read with it: the same
  /// agent at another address. Not part of equality.
  final DirectMonitorEndpoint? legacyPeer;

  /// The addresses this agent is tried at, in order: this, then [legacyPeer].
  List<DirectMonitorEndpoint> get withLegacyPeer => [
    this,
    if (legacyPeer case final peer? when peer.endpoint != endpoint) peer,
  ];

  /// Key capturing every property that requires re-minting a scoped token when
  /// changed.
  Object get issueKey =>
      (nodeId, endpoint, pwd, certSha256, allowInsecure);

  /// The node a client connects to for this endpoint. Its credential is
  /// [pwd], read here: the node names none.
  MonitorNode get node => MonitorNode(
    id: nodeId,
    url: Uri.parse(url),
    credentialId: '',
    certSha256: certSha256,
    allowInsecure: allowInsecure,
  );

  /// The same node at [url]: where a token was minted before an edit moved it.
  DirectMonitorEndpoint at(String url) => DirectMonitorEndpoint(
    nodeId: nodeId,
    url: url,
    pwd: pwd,
    certSha256: certSha256,
    allowInsecure: allowInsecure,
    deviceGeneration: deviceGeneration,
    legacyPeer: legacyPeer,
  );

  /// Where to reach this agent for a token minted at [url]: [url], then the
  /// rest of the legacy pair when [url] is one of its addresses. Any other
  /// [url] is that address alone, never another agent's.
  List<DirectMonitorEndpoint> withLegacyPeerAt(String url) {
    final at = this.at(url);
    final pair = withLegacyPeer;
    if (!pair.any((e) => e.endpoint == at.endpoint)) return [at];
    return [at, for (final e in pair) if (e.endpoint != at.endpoint) e];
  }

  DirectMonitorEndpoint _pairedWith(DirectMonitorEndpoint peer) =>
      DirectMonitorEndpoint(
        nodeId: nodeId,
        url: url,
        pwd: pwd,
        certSha256: certSha256,
        allowInsecure: allowInsecure,
        deviceGeneration: deviceGeneration,
        legacyPeer: peer,
      );

  @override
  bool operator ==(Object other) =>
      other is DirectMonitorEndpoint &&
      other.nodeId == nodeId &&
      other.url == url &&
      other.endpoint == endpoint &&
      other.pwd == pwd &&
      other.certSha256 == certSha256 &&
      other.allowInsecure == allowInsecure;

  @override
  int get hashCode =>
      Object.hash(nodeId, url, endpoint, pwd, certSha256, allowInsecure);

  @override
  String toString() => 'DirectMonitorEndpoint($nodeId, $endpoint)';
}

/// Shared route-backed queries over [Spi.routes], [Stores.node], and
/// [Stores.credential] (#2107).
///
/// Centralizes route inspection so feature callers do not duplicate store
/// lookups.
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

  /// Distinct destination [NodeKind]s reachable via enabled routes of [spi].
  static Set<NodeKind> enabledKindsOf(
    Spi spi, {
    Map<String, Node>? nodesById,
  }) => {
    for (final n in enabledDestinationsOf(spi, nodesById: nodesById)) n.kind,
  };

  static bool hasEnabledKind(
    Spi spi,
    NodeKind kind, {
    Map<String, Node>? nodesById,
  }) => enabledKindsOf(spi, nodesById: nodesById).contains(kind);

  /// Builds a node lookup map from [snapshot], falling back to [Stores.node]
  /// for any enabled route node of [servers] missing from [snapshot].
  static Map<String, Node> nodesByIdFor(
    Iterable<Spi> servers,
    Iterable<Node> snapshot,
  ) {
    final byId = {for (final n in snapshot) n.id: n};
    if (!getIt.isRegistered<NodeStore>()) return byId;
    for (final s in servers) {
      for (final r in s.routes) {
        if (!r.enabled || byId.containsKey(r.nodeId)) continue;
        final stored = Stores.node.fetchOne(r.nodeId);
        if (stored != null) byId[r.nodeId] = stored;
      }
    }
    return byId;
  }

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
    for (final node in enabledDestinationsOf(spi, nodesById: nodesById)) {
      final t = switch (node.kind) {
        NodeKind.ssh => ServerTransport.ssh,
        NodeKind.monitor => ServerTransport.monitorHttp,
        NodeKind.local => ServerTransport.local,
        NodeKind.proxy ||
        NodeKind.tailscale ||
        NodeKind.tailcat ||
        NodeKind.command ||
        NodeKind.cloudflare => null,
      };
      if (t == null) continue;
      if (allowed != null && !allowed.contains(t)) continue;
      if (!ordered.contains(t)) ordered.add(t);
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
  /// defaulting to [ServerTransport.ssh] when no routes are enabled.
  static ServerTransport primaryTransportOf(
    Spi spi, {
    Map<String, Node>? nodesById,
  }) =>
      orderedTransportsOf(spi, nodesById: nodesById).firstOrNull ??
      ServerTransport.ssh;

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
  }) => primarySshCredentialOf(
    spi,
    nodesById: nodesById,
    credentialsById: credentialsById,
  )?.user;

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
    final nodes = enabledMonitorNodesOf(spi, nodesById: nodesById);
    for (var i = 0; i < nodes.length; i++) {
      final node = nodes[i];
      if (node.needsInsecureOptIn) {
        return (addr: node.url.toString(), isPrimary: i == 0);
      }
    }
    return null;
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
    if (spi.routes.isEmpty) return const [];
    final hasNodeStore =
        nodesById == null && getIt.isRegistered<NodeStore>();
    if (nodesById == null && !hasNodeStore) return const [];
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
    // At most one pair: its node ids are derived from [spi]'s.
    for (var i = 0; i < out.length; i++) {
      for (var j = 0; j < out.length; j++) {
        if (i == j || !_isLegacyMonitorFallbackPair(spi.id, out[i], out[j])) {
          continue;
        }
        final (primary, fallback) = (out[i], out[j]);
        out[i] = primary._pairedWith(fallback);
        out[j] = fallback._pairedWith(primary);
        return out;
      }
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
  static bool _isLegacyMonitorFallbackPair(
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
  /// [_isLegacyMonitorFallbackPair] holds. Independent Monitor nodes are never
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
    final anchor = directMonitorEndpointsOf(
      effectiveSpi,
      nodesById: graph?.nodes,
      credentialsById: graph?.credentials,
    ).where((ep) => ep.nodeId == nodeId).firstOrNull;
    if (anchor?.legacyPeer case final peer?) ids.add(peer.nodeId);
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
        case ProxyNode() ||
            TailscaleNode() ||
            TailcatNode() ||
            CommandNode() ||
            CloudflareNode():
          break;
      }
    }
    return spi.name;
  }

  /// Canonical connection-topology signature for [spi] (covering `routes`,
  /// `dialMode`, and all reachable `Node`, `Credential`, `TailscaleAccount`,
  /// and pending reference state).
  ///
  /// Used by `ServerNotifier.updateSpi` to decide whether an in-place edit to
  /// a node, credential, or route list requires tearing down and reconnecting
  /// the active session, while leaving metadata-only edits (`name`, `tags`,
  /// `autoConnect`, `custom`, `wolCfg`, `envs`, `sshUsage`) untouched (#2107).
  static String routeSignatureOf(
    Spi spi, {
    Map<String, Node>? nodesById,
    Map<String, route.Credential>? credentialsById,
  }) {
    final hasNodeStore = nodesById == null && getIt.isRegistered<NodeStore>();
    final hasCredStore =
        credentialsById == null && getIt.isRegistered<CredentialStore>();
    final hasTsStore = getIt.isRegistered<TailscaleAccountStore>();
    final pendingVias =
        hasNodeStore ? PendingRefs.allNodeVias(Stores.node.db) : const <String, String>{};
    final pendingCreds =
        hasNodeStore ? PendingRefs.allNodeCreds(Stores.node.db) : const <String, String>{};

    final visitedNodes = <String>{};
    final serializedNodes = <String, Object?>{};
    final serializedCreds = <String, Object?>{};
    final serializedTs = <String, Object?>{};

    void visitNode(String nodeId) {
      if (!visitedNodes.add(nodeId)) return;
      final node = _lookupNode(
        nodeId,
        nodesById: nodesById,
        hasNodeStore: hasNodeStore,
      );
      if (node == null) {
        serializedNodes[nodeId] = null;
        return;
      }
      final nodeJson = node.toJson()
        ..remove('name')
        ..remove('ownerServerId');
      serializedNodes[nodeId] = {
        'node': nodeJson,
        'pendingVia': ?pendingVias[nodeId],
        'pendingCred': ?pendingCreds[nodeId],
      };
      final credId = node.credentialId;
      if (credId != null && !serializedCreds.containsKey(credId)) {
        final cred = _lookupCredential(
          credId,
          credentialsById: credentialsById,
          hasCredStore: hasCredStore,
        );
        serializedCreds[credId] = cred == null
            ? null
            : (cred.toJson()
                ..remove('name')
                ..remove('ownerServerId'));
      }
      if (node is TailscaleNode &&
          hasTsStore &&
          !serializedTs.containsKey(node.accountId)) {
        final account = Stores.tailscaleAccount.fetchOne(node.accountId);
        serializedTs[node.accountId] =
            account == null ? null : (account.toJson()..remove('name'));
      }
      if (node.via case final nextVia?) {
        visitNode(nextVia);
      }
    }

    for (final r in spi.routes) {
      visitNode(r.nodeId);
    }

    final payload = {
      'id': spi.id,
      'dialMode': spi.dialMode?.name,
      'routes': [
        for (final r in spi.routes) {'n': r.nodeId, 'e': r.enabled},
      ],
      'nodes': serializedNodes,
      'creds': serializedCreds,
      'ts': serializedTs,
    };
    return blake3HexDart(utf8.encode(jsonEncode(payload)));
  }
}
