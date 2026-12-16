import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/legacy_spi.dart' show isTailnetHost;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/route_graph.dart';
import 'package:server_box/data/model/server/private_key_info.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_proxy.dart' show SshProxy;
import 'package:server_box/data/model/server/tailscale_account.dart';

/// Pure-Dart topology validator, candidate planner, and isolate snapshot
/// builder for `Spi.routes` (#2107).
///
/// Runs on save and again on dial (synced records may arrive without having
/// passed this device's save validation).
final class RoutePlanner {
  const RoutePlanner({
    required this.nodesById,
    required this.credentialsById,
    required this.tailscaleAccountsById,
    this.heldNodeIds = const {},
    this.heldCredentialIds = const {},
    this.heldTailscaleAccountIds = const {},
    this.pendingNodeVias = const {},
    this.pendingNodeCreds = const {},
    this.tailscalePeersByAccountId,
  });

  /// Warning threshold for hop depth along `via` (depth > 8 warns).
  static const maxRecommendedViaDepth = 8;

  final Map<String, Node> nodesById;
  final Map<String, route.Credential> credentialsById;
  final Map<String, TailscaleAccount> tailscaleAccountsById;

  /// Locally held (tombstoned-while-referenced) object IDs. References to held
  /// objects fail closed as [RouteValidationErrorKind.pendingReference].
  final Set<String> heldNodeIds;
  final Set<String> heldCredentialIds;
  final Set<String> heldTailscaleAccountIds;

  /// Unresolved `via` target IDs per node (stored in `sync_state` when an
  /// upstream hop has not yet arrived locally).
  final Map<String, String> pendingNodeVias;

  /// Unresolved optional `credentialId` targets per proxy node (stored in
  /// `sync_state` when the proxy's credential has not yet arrived locally).
  final Map<String, String> pendingNodeCreds;

  /// Optional peer address/DNS-name sets keyed by `TailscaleAccount.id`.
  /// When provided for an account, any hop immediately carried by a
  /// [TailscaleNode] for that account whose host is not in the set triggers
  /// [RouteValidationWarningKind.tailscaleTargetNotInPeers].
  final Map<String, Set<String>>? tailscalePeersByAccountId;

  /// Validates [spi]'s routes, referenced nodes, credentials, ownership rules,
  /// cycle freedom, and save-time warnings.
  RouteValidationResult validate(
    Spi spi, {
    bool requireEnabledDestination = true,
  }) {
    final errors = <RouteValidationError>[];
    final warnings = <RouteValidationWarning>[];

    if (spi.routes.isEmpty) {
      errors.add(
        const RouteValidationError(kind: RouteValidationErrorKind.emptyRoutes),
      );
      return RouteValidationResult(errors: errors, warnings: warnings);
    }

    final enabledRoutes = <ServerRoute>[
      for (final r in spi.routes)
        if (r.enabled) r,
    ];
    if (requireEnabledDestination && enabledRoutes.isEmpty) {
      errors.add(
        const RouteValidationError(
          kind: RouteValidationErrorKind.noEnabledDestination,
        ),
      );
    }

    var enabledLocalCount = 0;
    for (final r in enabledRoutes) {
      final node = nodesById[r.nodeId];
      if (node is LocalNode && !heldNodeIds.contains(r.nodeId)) {
        enabledLocalCount++;
      }
    }
    if (enabledLocalCount > 0 && enabledRoutes.length > 1) {
      for (final r in enabledRoutes) {
        if (nodesById[r.nodeId] is LocalNode) {
          errors.add(
            RouteValidationError(
              kind: RouteValidationErrorKind.localMustBeSoleEnabled,
              nodeId: r.nodeId,
            ),
          );
        }
      }
    }

    final checkedNodes = <String>{};

    for (final r in spi.routes) {
      final destId = r.nodeId;
      if (heldNodeIds.contains(destId)) {
        errors.add(
          RouteValidationError(
            kind: RouteValidationErrorKind.pendingReference,
            nodeId: destId,
          ),
        );
        continue;
      }
      final dest = nodesById[destId];
      if (dest == null) {
        errors.add(
          RouteValidationError(
            kind: RouteValidationErrorKind.missingNode,
            nodeId: destId,
          ),
        );
        continue;
      }

      if (!dest.kind.isDestination) {
        errors.add(
          RouteValidationError(
            kind: RouteValidationErrorKind.nonDestinationRoute,
            nodeId: dest.id,
          ),
        );
      }

      // Route destination ownership: must be shared or owned by this server.
      if (!_hasValidOwnershipShape(dest.name, dest.ownerServerId) ||
          (dest.isOwned && dest.ownerServerId != spi.id)) {
        errors.add(
          RouteValidationError(
            kind: RouteValidationErrorKind.invalidOwnership,
            nodeId: dest.id,
          ),
        );
      }

      _validateChain(
        dest,
        serverId: spi.id,
        errors: errors,
        warnings: warnings,
        checkedNodes: checkedNodes,
      );
    }

    return RouteValidationResult(errors: errors, warnings: warnings);
  }

  void _validateChain(
    Node destination, {
    required String serverId,
    required List<RouteValidationError> errors,
    required List<RouteValidationWarning> warnings,
    required Set<String> checkedNodes,
  }) {
    final chain = <Node>[];
    final visited = <String>[];
    Node? current = destination;
    var depth = 0;

    while (current != null) {
      chain.add(current);
      visited.add(current.id);

      if (checkedNodes.add(current.id)) {
        _validateNodeSelf(current, errors);
      }

      final pendingCred =
          current is ProxyNode && current.credentialId == null
          ? pendingNodeCreds[current.id]
          : null;
      if (pendingCred != null) {
        errors.add(
          RouteValidationError(
            kind: RouteValidationErrorKind.pendingReference,
            nodeId: current.id,
            relatedId: pendingCred,
          ),
        );
      }

      final pendingVia = pendingNodeVias[current.id];
      if (pendingVia != null) {
        errors.add(
          RouteValidationError(
            kind: RouteValidationErrorKind.pendingReference,
            nodeId: current.id,
            relatedId: pendingVia,
          ),
        );
        break;
      }

      final viaId = current.via;
      if (viaId == null) break;

      if (current.kind.isDeviceLocalHop || current is LocalNode) {
        errors.add(
          RouteValidationError(
            kind: RouteValidationErrorKind.deviceLocalNodeHasVia,
            nodeId: current.id,
            relatedId: viaId,
          ),
        );
        break;
      }

      final cycleStart = visited.indexOf(viaId);
      if (cycleStart >= 0) {
        errors.add(
          RouteValidationError(
            kind: RouteValidationErrorKind.viaCycle,
            nodeId: current.id,
            relatedId: viaId,
            cyclePath: [...visited.sublist(cycleStart), viaId],
          ),
        );
        break;
      }

      if (heldNodeIds.contains(viaId)) {
        errors.add(
          RouteValidationError(
            kind: RouteValidationErrorKind.pendingReference,
            nodeId: current.id,
            relatedId: viaId,
          ),
        );
        break;
      }

      final hop = nodesById[viaId];
      if (hop == null) {
        errors.add(
          RouteValidationError(
            kind: RouteValidationErrorKind.missingNode,
            nodeId: current.id,
            relatedId: viaId,
          ),
        );
        break;
      }

      if (hop is LocalNode) {
        errors.add(
          RouteValidationError(
            kind: RouteValidationErrorKind.localAsVia,
            nodeId: current.id,
            relatedId: hop.id,
          ),
        );
      }

      if (hop is TailcatNode && current is! SshNode) {
        errors.add(
          RouteValidationError(
            kind: RouteValidationErrorKind.tailcatOnlyForSsh,
            nodeId: current.id,
            relatedId: hop.id,
          ),
        );
      }

      if (hop is CommandNode && current is! SshNode) {
        errors.add(
          RouteValidationError(
            kind: RouteValidationErrorKind.commandOnlyForSsh,
            nodeId: current.id,
            relatedId: hop.id,
          ),
        );
      }

      if (hop is CloudflareNode && current is! SshNode) {
        errors.add(
          RouteValidationError(
            kind: RouteValidationErrorKind.cloudflareOnlyForSsh,
            nodeId: current.id,
            relatedId: hop.id,
          ),
        );
      }

      // Ownership rule along `via`:
      // - Shared nodes never reference owned nodes.
      // - Owned nodes may reference shared nodes, same-server owned nodes, or
      //   another server's owned destination node (SSH / Monitor only).
      if (!_hasValidOwnershipShape(hop.name, hop.ownerServerId)) {
        errors.add(
          RouteValidationError(
            kind: RouteValidationErrorKind.invalidOwnership,
            nodeId: hop.id,
          ),
        );
      } else if (current.isShared && hop.isOwned) {
        errors.add(
          RouteValidationError(
            kind: RouteValidationErrorKind.invalidOwnership,
            nodeId: current.id,
            relatedId: hop.id,
          ),
        );
      } else if (current.isOwned &&
          hop.isOwned &&
          hop.ownerServerId != current.ownerServerId &&
          hop is! SshNode &&
          hop is! MonitorNode) {
        errors.add(
          RouteValidationError(
            kind: RouteValidationErrorKind.invalidOwnership,
            nodeId: current.id,
            relatedId: hop.id,
          ),
        );
      }

      depth++;
      current = hop;
    }

    if (depth > maxRecommendedViaDepth) {
      warnings.add(
        RouteValidationWarning(
          kind: RouteValidationWarningKind.excessiveViaDepth,
          nodeId: destination.id,
          depth: depth,
        ),
      );
    }

    // Tailnet destination with neither a TailscaleNode nor any hop.
    if (chain.length == 1 &&
        destination.via == null &&
        !pendingNodeVias.containsKey(destination.id)) {
      final host = _hostOf(destination);
      if (host != null && isTailnetHost(host)) {
        warnings.add(
          RouteValidationWarning(
            kind: RouteValidationWarningKind.tailnetWithoutTailscaleOrHop,
            nodeId: destination.id,
          ),
        );
      }
    }

    // TailscaleNode(t) whose immediate carried node's host is not among t's peers.
    final peersMap = tailscalePeersByAccountId;
    if (peersMap != null && chain.length >= 2) {
      final last = chain.last;
      if (last is TailscaleNode) {
        final peers = peersMap[last.accountId];
        if (peers != null) {
          final carried = chain[chain.length - 2];
          final host = _hostOf(carried);
          if (host != null && !_matchesPeer(host, peers)) {
            warnings.add(
              RouteValidationWarning(
                kind: RouteValidationWarningKind.tailscaleTargetNotInPeers,
                nodeId: carried.id,
                relatedId: last.accountId,
              ),
            );
          }
        }
      }
    }
  }

  void _validateNodeSelf(Node node, List<RouteValidationError> errors) {
    if (!_hasValidOwnershipShape(node.name, node.ownerServerId)) {
      errors.add(
        RouteValidationError(
          kind: RouteValidationErrorKind.invalidOwnership,
          nodeId: node.id,
        ),
      );
    }

    final credId = node.credentialId;
    final expectedKind = node.kind.credentialKind;
    if (credId != null) {
      if (heldCredentialIds.contains(credId)) {
        errors.add(
          RouteValidationError(
            kind: RouteValidationErrorKind.pendingReference,
            nodeId: node.id,
            relatedId: credId,
          ),
        );
      } else {
        final cred = credentialsById[credId];
        if (cred == null) {
          errors.add(
            RouteValidationError(
              kind: RouteValidationErrorKind.missingCredential,
              nodeId: node.id,
              relatedId: credId,
            ),
          );
        } else {
          if (expectedKind != null && cred.kind != expectedKind) {
            errors.add(
              RouteValidationError(
                kind: RouteValidationErrorKind.credentialKindMismatch,
                nodeId: node.id,
                relatedId: cred.id,
              ),
            );
          }
          if (!_hasValidOwnershipShape(cred.name, cred.ownerServerId)) {
            errors.add(
              RouteValidationError(
                kind: RouteValidationErrorKind.invalidOwnership,
                nodeId: node.id,
                relatedId: cred.id,
              ),
            );
          } else if (node.isShared && cred.isOwned) {
            errors.add(
              RouteValidationError(
                kind: RouteValidationErrorKind.invalidOwnership,
                nodeId: node.id,
                relatedId: cred.id,
              ),
            );
          } else if (node.isOwned &&
              cred.isOwned &&
              cred.ownerServerId != node.ownerServerId) {
            errors.add(
              RouteValidationError(
                kind: RouteValidationErrorKind.invalidOwnership,
                nodeId: node.id,
                relatedId: cred.id,
              ),
            );
          }
        }
      }
    }

    if (node is TailscaleNode) {
      if (heldTailscaleAccountIds.contains(node.accountId)) {
        errors.add(
          RouteValidationError(
            kind: RouteValidationErrorKind.pendingReference,
            nodeId: node.id,
            relatedId: node.accountId,
          ),
        );
      } else if (!tailscaleAccountsById.containsKey(node.accountId)) {
        errors.add(
          RouteValidationError(
            kind: RouteValidationErrorKind.missingTailscaleAccount,
            nodeId: node.id,
            relatedId: node.accountId,
          ),
        );
      }
    }

    if (node is CloudflareNode &&
        !CloudflareNode.isValidServiceToken(
          node.serviceTokenId,
          node.serviceTokenSecret,
        )) {
      errors.add(
        RouteValidationError(
          kind: RouteValidationErrorKind.incompleteCloudflareServiceToken,
          nodeId: node.id,
        ),
      );
    }
  }

  /// Resolves enabled routes of [spi] into ordered [RouteCandidate] chains.
  ///
  /// - [preferNodeId]: when matching an enabled candidate, moves it to the
  ///   front (analogous to #2106's `prefer:` active transport).
  /// - [allowed]: restricts destinations to the named [NodeKind]s.
  List<RouteCandidate> candidates(
    Spi spi, {
    String? preferNodeId,
    Set<NodeKind>? allowed,
  }) {
    final out = <RouteCandidate>[];
    for (final r in spi.routes) {
      if (!r.enabled) continue;
      if (heldNodeIds.contains(r.nodeId) || !nodesById.containsKey(r.nodeId)) {
        // Fail closed: surface held/missing destinations as pending candidates
        // rather than silently skipping them and falling back to a later route.
        out.add(
          RouteCandidate(
            route: r,
            chain: const [],
            credentialsById: const {},
            tailscaleAccountsById: const {},
            pendingRefNodeId: r.nodeId,
          ),
        );
        continue;
      }
      final dest = nodesById[r.nodeId]!;
      // Only filter valid other-kind destinations; a synced route pointing to
      // a non-destination hop node fails closed regardless of [allowed].
      if (allowed != null &&
          dest.kind.isDestination &&
          !allowed.contains(dest.kind)) {
        continue;
      }

      final chain = <Node>[];
      final creds = <String, route.Credential>{};
      final accounts = <String, TailscaleAccount>{};
      final visited = <String>{};
      // A synced record never passed this device's validation: what it
      // refuses (a route to a hop, a `via` cycle) fails closed here too,
      // rather than leaving the dial to the next route.
      String? pendingRef = dest.kind.isDestination ? null : dest.id;

      Node? cur = dest;
      while (cur != null) {
        if (!visited.add(cur.id)) {
          pendingRef ??= cur.id;
          break;
        }
        chain.add(cur);

        if (cur.credentialId case final cid?) {
          if (heldCredentialIds.contains(cid)) {
            pendingRef ??= cid;
          } else {
            final cred = credentialsById[cid];
            if (cred == null) {
              pendingRef ??= cid;
            } else {
              creds[cid] = cred;
            }
          }
        }
        if (cur is TailscaleNode) {
          if (heldTailscaleAccountIds.contains(cur.accountId)) {
            pendingRef ??= cur.accountId;
          } else {
            final acc = tailscaleAccountsById[cur.accountId];
            if (acc == null) {
              pendingRef ??= cur.accountId;
            } else {
              accounts[cur.accountId] = acc;
            }
          }
        }

        if (cur is ProxyNode && cur.credentialId == null) {
          if (pendingNodeCreds[cur.id] case final pendingCred?) {
            pendingRef ??= pendingCred;
            break;
          }
        }

        if (pendingNodeVias[cur.id] case final pendingTarget?) {
          pendingRef ??= pendingTarget;
          break;
        }

        final viaId = cur.via;
        if (viaId == null) break;
        if (cur.kind.isDeviceLocalHop || cur is LocalNode) {
          pendingRef ??= viaId;
          break;
        }
        if (heldNodeIds.contains(viaId)) {
          pendingRef ??= viaId;
          break;
        }
        final next = nodesById[viaId];
        if (next == null) {
          pendingRef ??= viaId;
          break;
        }
        if (next is LocalNode ||
            (next is TailcatNode && cur is! SshNode) ||
            (next is CommandNode && cur is! SshNode) ||
            (next is CloudflareNode && cur is! SshNode)) {
          pendingRef ??= next.id;
          break;
        }
        cur = next;
      }

      if (chain.isEmpty) continue;
      out.add(
        RouteCandidate(
          route: r,
          chain: List.unmodifiable(chain),
          credentialsById: Map.unmodifiable(creds),
          tailscaleAccountsById: Map.unmodifiable(accounts),
          pendingRefNodeId: pendingRef,
        ),
      );
    }

    if (preferNodeId != null) {
      final idx = out.indexWhere((c) => c.route.nodeId == preferNodeId);
      if (idx > 0) {
        final chosen = out.removeAt(idx);
        out.insert(0, chosen);
      }
    }
    return out;
  }

  /// Builds a self-contained [RouteGraph] snapshot for [spi] containing every
  /// node, credential, Tailscale account, private key, and host key reachable
  /// from [spi.routes], suitable for transfer workers running in another
  /// isolate.
  RouteGraph snapshot(
    Spi spi, {
    Map<String, PrivateKeyInfo> privateKeysById = const {},
    Map<String, String> knownHostFingerprints = const {},
    Map<String, String> serverNamesById = const {},
    String? Function(String host)? cloudflareTokenOf,
  }) {
    final nodes = <String, Node>{};
    final credentials = <String, route.Credential>{};
    final accounts = <String, TailscaleAccount>{};
    final keys = <String, PrivateKeyInfo>{};
    final pendingVias = <String, String>{};
    final pendingCreds = <String, String>{};
    final hostKeys = <String, String>{};
    final serverNames = <String, String>{};
    final cloudflareTokens = <String, String>{};

    void captureCloudflareToken(CloudflareNode cf, String? carriedHost) {
      if (cloudflareTokenOf == null || cf.hasServiceToken) return;
      final target = cf.effectiveHostname(carriedHost ?? '');
      if (target.isEmpty) return;
      final norm = CloudflareNode.normalizeHostname(target);
      if (norm.isEmpty || cloudflareTokens.containsKey(norm)) return;
      final token = cloudflareTokenOf(target);
      if (token != null && token.isNotEmpty) {
        cloudflareTokens[norm] = token;
      }
    }

    void visitNode(String nodeId, {String? carriedHost}) {
      if (heldNodeIds.contains(nodeId)) return;
      if (nodes.containsKey(nodeId)) {
        if (nodes[nodeId] case final CloudflareNode cf) {
          captureCloudflareToken(cf, carriedHost);
        }
        return;
      }
      final node = nodesById[nodeId];
      if (node == null) return;
      nodes[nodeId] = node;
      if (node is CloudflareNode) {
        captureCloudflareToken(node, carriedHost);
      }
      if (node.ownerServerId case final oid?) {
        if (serverNamesById[oid] case final name?) serverNames[oid] = name;
      }

      if (node.credentialId case final cid? when !heldCredentialIds.contains(cid)) {
        final cred = credentialsById[cid];
        if (cred != null) {
          credentials[cid] = cred;
          if (cred is route.SshCredential) {
            for (final keyId in cred.keyIds) {
              final key = privateKeysById[keyId];
              if (key != null) keys[keyId] = key;
            }
          }
        }
      }
      if (node is TailscaleNode &&
          !heldTailscaleAccountIds.contains(node.accountId)) {
        final acc = tailscaleAccountsById[node.accountId];
        if (acc != null) accounts[node.accountId] = acc;
      }
      if (pendingNodeVias[nodeId] case final pendingTarget?) {
        pendingVias[nodeId] = pendingTarget;
      }
      if (node is ProxyNode && node.credentialId == null) {
        if (pendingNodeCreds[nodeId] case final pendingCred?) {
          pendingCreds[nodeId] = pendingCred;
        }
      }
      if (node is SshNode) {
        // The id is everything before the last `::` (an id may hold one).
        for (final entry in knownHostFingerprints.entries) {
          final at = entry.key.lastIndexOf('::');
          if (at >= 0 && entry.key.substring(0, at) == node.id) {
            hostKeys[entry.key] = entry.value;
          }
        }
      }
      if (node.via case final viaId?) {
        visitNode(
          viaId,
          carriedHost: node is SshNode ? node.host : carriedHost,
        );
      }
    }

    for (final r in spi.routes) {
      visitNode(r.nodeId);
    }

    return RouteGraph(
      serverId: spi.id,
      serverName: spi.name,
      routes: List.unmodifiable(spi.routes),
      nodes: Map.unmodifiable(nodes),
      credentials: Map.unmodifiable(credentials),
      tailscaleAccounts: Map.unmodifiable(accounts),
      dialMode: spi.dialMode,
      sshUsage: spi.sshUsage,
      privateKeys: Map.unmodifiable(keys),
      knownHostFingerprints: Map.unmodifiable(hostKeys),
      pendingNodeVias: Map.unmodifiable(pendingVias),
      pendingNodeCreds: Map.unmodifiable(pendingCreds),
      serverNames: Map.unmodifiable(serverNames),
      cloudflareTokens: Map.unmodifiable(cloudflareTokens),
    );
  }

  static bool _hasValidOwnershipShape(String? name, String? ownerServerId) =>
      (name == null && ownerServerId != null && ownerServerId.isNotEmpty) ||
      (name != null && name.isNotEmpty && ownerServerId == null);

  static String? _hostOf(Node node) => switch (node) {
    SshNode(:final host) => host,
    MonitorNode(:final url) => url.host,
    ProxyNode(:final host) => host,
    TailscaleNode() ||
    TailcatNode() ||
    CommandNode() ||
    CloudflareNode() ||
    LocalNode() => null,
  };

  static bool _matchesPeer(String rawHost, Set<String> peers) {
    final normalized = ProxyNode.stripBrackets(rawHost).toLowerCase();
    final trimmedDot = normalized.endsWith('.')
        ? normalized.substring(0, normalized.length - 1)
        : normalized;
    for (final peer in peers) {
      final p = SshProxy.stripBrackets(peer).toLowerCase();
      final pTrimmed = p.endsWith('.') ? p.substring(0, p.length - 1) : p;
      if (pTrimmed == trimmedDot) return true;
    }
    return false;
  }
}
