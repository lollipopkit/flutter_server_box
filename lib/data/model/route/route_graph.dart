import 'dart:convert';

import 'package:server_box/data/model/route/credential.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/server_route.dart';
import 'package:server_box/data/model/server/private_key_info.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';

/// Structured validation error returned by `RoutePlanner.validate`.
enum RouteValidationErrorKind {
  emptyRoutes,
  noEnabledDestination,
  nonDestinationRoute,
  localMustBeSoleEnabled,
  localAsVia,
  deviceLocalNodeHasVia,
  tailcatOnlyForSsh,
  commandOnlyForSsh,
  viaCycle,
  missingNode,
  missingCredential,
  missingTailscaleAccount,
  pendingReference,
  credentialKindMismatch,
  invalidOwnership,
}

/// One validation error found in a server's route graph.
final class RouteValidationError {
  const RouteValidationError({
    required this.kind,
    this.nodeId,
    this.relatedId,
    this.cyclePath = const [],
  });

  final RouteValidationErrorKind kind;
  final String? nodeId;
  final String? relatedId;
  final List<String> cyclePath;

  @override
  bool operator ==(Object other) =>
      other is RouteValidationError &&
      other.kind == kind &&
      other.nodeId == nodeId &&
      other.relatedId == relatedId &&
      _listEq(other.cyclePath, cyclePath);

  @override
  int get hashCode =>
      Object.hash(kind, nodeId, relatedId, Object.hashAll(cyclePath));

  @override
  String toString() =>
      'RouteValidationError(${kind.name}, node=$nodeId, related=$relatedId)';
}

/// Non-fatal warning raised on save by `RoutePlanner.validate`.
enum RouteValidationWarningKind {
  /// Hop chain length exceeds [RoutePlanner.maxRecommendedViaDepth] (8).
  excessiveViaDepth,

  /// Destination address is a tailnet IP/domain (`100.64.0.0/10`,
  /// `fd7a:115c:a1e0::/48`, `*.ts.net`) with neither a `TailscaleNode` nor any
  /// upstream hop.
  tailnetWithoutTailscaleOrHop,

  /// A `TailscaleNode`'s next address is not among that account's known peers.
  tailscaleTargetNotInPeers,
}

final class RouteValidationWarning {
  const RouteValidationWarning({
    required this.kind,
    required this.nodeId,
    this.relatedId,
    this.depth,
  });

  final RouteValidationWarningKind kind;
  final String nodeId;
  final String? relatedId;
  final int? depth;

  @override
  bool operator ==(Object other) =>
      other is RouteValidationWarning &&
      other.kind == kind &&
      other.nodeId == nodeId &&
      other.relatedId == relatedId &&
      other.depth == depth;

  @override
  int get hashCode => Object.hash(kind, nodeId, relatedId, depth);

  @override
  String toString() =>
      'RouteValidationWarning(${kind.name}, node=$nodeId, related=$relatedId, depth=$depth)';
}

/// Result of validating a server's routes and referenced topology.
final class RouteValidationResult {
  const RouteValidationResult({
    this.errors = const [],
    this.warnings = const [],
  });

  final List<RouteValidationError> errors;
  final List<RouteValidationWarning> warnings;

  bool get isValid => errors.isEmpty;
  bool get hasPendingReference =>
      errors.any((e) => e.kind == RouteValidationErrorKind.pendingReference);
}

/// Thrown when persisting a route-backed server whose topology fails
/// [RoutePlanner.validate].
final class RouteValidationException implements Exception {
  const RouteValidationException(this.errors);

  final List<RouteValidationError> errors;

  @override
  String toString() =>
      'RouteValidationException(${errors.map((e) => e.kind.name).join(', ')})';
}

/// One resolved candidate chain for dialing a destination, ordered from the
/// destination node back toward this device (`chain.first == destination`).
final class RouteCandidate {
  const RouteCandidate({
    required this.route,
    required this.chain,
    required this.credentialsById,
    required this.tailscaleAccountsById,
    this.pendingRefNodeId,
  });

  final ServerRoute route;

  /// `[destination, hop1, hop2, ...]`, ordered from destination toward this
  /// device.
  final List<Node> chain;

  final Map<String, Credential> credentialsById;
  final Map<String, TailscaleAccount> tailscaleAccountsById;

  /// Non-null when this candidate cannot be dialed: the node, credential or
  /// Tailscale account it references that is missing, held or pending sync,
  /// or the node closing a `via` cycle, or a destination that is not one.
  final String? pendingRefNodeId;

  Node get destination => chain.first;
  Node? get destinationOrNull => chain.isEmpty ? null : chain.first;
  List<Node> get hops => chain.length <= 1 ? const [] : chain.sublist(1);
  bool get hasVia => chain.length > 1;
  bool get isPending => pendingRefNodeId != null;

  Credential? credentialOf(Node node) {
    final id = node.credentialId;
    return id == null ? null : credentialsById[id];
  }

  TailscaleAccount? accountOf(TailscaleNode node) =>
      tailscaleAccountsById[node.accountId];
}

/// Self-contained, isolate-safe snapshot of everything needed to dial a server
/// without touching any SQLite store (used by background transfer workers).
final class RouteGraph {
  const RouteGraph({
    required this.serverId,
    required this.serverName,
    required this.routes,
    required this.nodes,
    required this.credentials,
    required this.tailscaleAccounts,
    this.dialMode,
    this.sshUsage,
    this.privateKeys = const {},
    this.knownHostFingerprints = const {},
    this.pendingNodeVias = const {},
    this.pendingNodeCreds = const {},
    this.serverNames = const {},
    this.legacyMonitorUser,
  });

  final String serverId;
  final String serverName;
  final List<ServerRoute> routes;
  final Map<String, Node> nodes;
  final Map<String, Credential> credentials;
  final Map<String, TailscaleAccount> tailscaleAccounts;
  final DialMode? dialMode;
  final SshUsage? sshUsage;
  final Map<String, PrivateKeyInfo> privateKeys;
  final Map<String, String> knownHostFingerprints;

  /// Nodes whose `via` target has not yet arrived locally (or is held).
  final Map<String, String> pendingNodeVias;

  /// Proxy nodes whose optional `credentialId` has not yet arrived locally.
  final Map<String, String> pendingNodeCreds;

  /// Names of the servers owning [nodes], by id: what `%n` expands to for a
  /// hop another server owns (ProxyCommand, IdentityFile, ControlPath).
  final Map<String, String> serverNames;

  /// Legacy pre-v2 Monitor basic-auth username carried for isolate workers.
  // TODO(#2107): remove once legacy Monitor basic-auth agents are dropped.
  final String? legacyMonitorUser;

  /// Canonical value key capturing the server's route topology, endpoints,
  /// credentials, and pending hops so queued transfers with the same `Spi.id`
  /// remain distinct after a route or endpoint edit.
  String get endpointKey => jsonEncode({
    'serverId': serverId,
    'routes': [for (final r in routes) r.toJson()],
    'nodes': {
      for (final k in nodes.keys.toList()..sort()) k: nodes[k]!.toJson(),
    },
    'credentials': {
      for (final k in credentials.keys.toList()..sort())
        k: credentials[k]!.toJson(),
    },
    'tailscaleAccounts': {
      for (final k in tailscaleAccounts.keys.toList()..sort())
        k: tailscaleAccounts[k]!.toJson(),
    },
    if (dialMode != null) 'dialMode': dialMode!.name,
    if (sshUsage != null && !sshUsage!.isDefault)
      'sshUsage': sshUsage!.toJson(),
    if (pendingNodeVias.isNotEmpty)
      'pendingNodeVias': {
        for (final k in pendingNodeVias.keys.toList()..sort())
          k: pendingNodeVias[k],
      },
    if (pendingNodeCreds.isNotEmpty)
      'pendingNodeCreds': {
        for (final k in pendingNodeCreds.keys.toList()..sort())
          k: pendingNodeCreds[k],
      },
    if (serverNames.isNotEmpty)
      'serverNames': {
        for (final k in serverNames.keys.toList()..sort()) k: serverNames[k],
      },
    if (legacyMonitorUser != null && legacyMonitorUser!.isNotEmpty)
      'legacyMonitorUser': legacyMonitorUser,
  });

  RouteGraph copyWith({
    List<ServerRoute>? routes,
    Map<String, PrivateKeyInfo>? privateKeys,
  }) => RouteGraph(
    serverId: serverId,
    serverName: serverName,
    routes: routes ?? this.routes,
    nodes: nodes,
    credentials: credentials,
    tailscaleAccounts: tailscaleAccounts,
    dialMode: dialMode,
    sshUsage: sshUsage,
    privateKeys: privateKeys ?? this.privateKeys,
    knownHostFingerprints: knownHostFingerprints,
    pendingNodeVias: pendingNodeVias,
    pendingNodeCreds: pendingNodeCreds,
    serverNames: serverNames,
    legacyMonitorUser: legacyMonitorUser,
  );

  Map<String, dynamic> toJson() => {
    'serverId': serverId,
    'serverName': serverName,
    'routes': [for (final r in routes) r.toJson()],
    'nodes': {for (final e in nodes.entries) e.key: e.value.toJson()},
    'credentials': {
      for (final e in credentials.entries) e.key: e.value.toJson(),
    },
    'tailscaleAccounts': {
      for (final e in tailscaleAccounts.entries) e.key: e.value.toJson(),
    },
    if (dialMode != null) 'dialMode': dialMode!.name,
    if (sshUsage != null && !sshUsage!.isDefault)
      'sshUsage': sshUsage!.toJson(),
    if (privateKeys.isNotEmpty)
      'privateKeys': {
        for (final e in privateKeys.entries) e.key: e.value.toJson(),
      },
    if (knownHostFingerprints.isNotEmpty)
      'knownHostFingerprints': knownHostFingerprints,
    if (pendingNodeVias.isNotEmpty) 'pendingNodeVias': pendingNodeVias,
    if (pendingNodeCreds.isNotEmpty) 'pendingNodeCreds': pendingNodeCreds,
    if (serverNames.isNotEmpty) 'serverNames': serverNames,
    if (legacyMonitorUser != null && legacyMonitorUser!.isNotEmpty)
      'legacyMonitorUser': legacyMonitorUser,
  };

  factory RouteGraph.fromJson(Map<String, dynamic> json) => RouteGraph(
    serverId: json['serverId'] as String,
    serverName: json['serverName'] as String,
    routes: [
      for (final r in (json['routes'] as List? ?? const []))
        ServerRoute.fromJson(Map<String, dynamic>.from(r as Map)),
    ],
    nodes: {
      for (final e
          in (json['nodes'] as Map? ?? const <String, dynamic>{}).entries)
        e.key as String: Node.fromJson(
          Map<String, dynamic>.from(e.value as Map),
        ),
    },
    credentials: {
      for (final e
          in (json['credentials'] as Map? ?? const <String, dynamic>{}).entries)
        e.key as String: Credential.fromJson(
          Map<String, dynamic>.from(e.value as Map),
        ),
    },
    tailscaleAccounts: {
      for (final e
          in (json['tailscaleAccounts'] as Map? ?? const <String, dynamic>{})
              .entries)
        e.key as String: TailscaleAccount.fromJson(
          Map<String, dynamic>.from(e.value as Map),
        ),
    },
    dialMode: DialMode.tryFromName(json['dialMode']),
    sshUsage: json['sshUsage'] is Map
        ? SshUsage.fromJson(Map<String, dynamic>.from(json['sshUsage'] as Map))
        : null,
    privateKeys: {
      for (final e
          in (json['privateKeys'] as Map? ?? const <String, dynamic>{}).entries)
        e.key as String: PrivateKeyInfo.fromJson(
          Map<String, dynamic>.from(e.value as Map),
        ),
    },
    knownHostFingerprints: {
      for (final e
          in (json['knownHostFingerprints'] as Map? ??
                  const <String, dynamic>{})
              .entries)
        e.key as String: e.value as String,
    },
    pendingNodeVias: {
      for (final e
          in (json['pendingNodeVias'] as Map? ?? const <String, dynamic>{})
              .entries)
        e.key as String: e.value as String,
    },
    pendingNodeCreds: {
      for (final e
          in (json['pendingNodeCreds'] as Map? ?? const <String, dynamic>{})
              .entries)
        e.key as String: e.value as String,
    },
    serverNames: {
      for (final e
          in (json['serverNames'] as Map? ?? const <String, dynamic>{}).entries)
        e.key as String: e.value as String,
    },
    legacyMonitorUser: json['legacyMonitorUser'] as String?,
  );
}

bool _listEq(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
