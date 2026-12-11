import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:server_box/data/model/route/credential.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/route_graph.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/provider/server/ssh_proxy.dart';
import 'package:server_box/data/provider/server/try_limiter.dart';
import 'package:server_box/data/store/pending_ref.dart';
import 'package:server_box/data/store/stores.dart';

/// Reactive view of all active (non-held) route [Credential]s.
final routeCredentialsProvider =
    NotifierProvider<RouteCredentialsNotifier, List<Credential>>(
      RouteCredentialsNotifier.new,
    );

class RouteCredentialsNotifier extends Notifier<List<Credential>> {
  @override
  List<Credential> build() => Stores.credential.fetch();

  void reload() {
    Stores.credential.dropCache();
    state = Stores.credential.fetch();
  }

  /// Creates or updates a shared [cred] and refreshes affected servers.
  void save(Credential cred) {
    final existing = Stores.credential.fetchOneRaw(cred.id);
    if (existing == null) {
      Stores.credential.put(cred);
    } else {
      Stores.credential.update(existing, cred);
    }
    state = Stores.credential.fetch();
    if (cred is ProxyCredential) {
      ref.read(sshProxyProvider.notifier).reload();
    }
    if (existing != null &&
        existing.withOwnership(name: null, ownerServerId: null) !=
            cred.withOwnership(name: null, ownerServerId: null)) {
      _refreshTopologyAffectedServers(ref, Stores.credential.dependantsOf(cred.id));
    }
  }

  /// Deletes an unreferenced shared credential. Throws
  /// `SharedObjectInUseException` if any node or server still references it.
  void delete(String id) {
    final existing = Stores.credential.fetchOneRaw(id);
    Stores.credential.deleteById(id);
    state = Stores.credential.fetch();
    if (existing is ProxyCredential) {
      ref.read(sshProxyProvider.notifier).reload();
    }
  }

  /// Promotes an owned credential to shared in place.
  Credential promote(String credId, {String? name}) {
    final promoted = Stores.credential.promoteToShared(credId, name: name);
    state = Stores.credential.fetch();
    if (promoted is ProxyCredential) {
      ref.read(sshProxyProvider.notifier).reload();
    }
    unawaited(
      ref.read(serversProvider.notifier).reloadRoutes(refreshConnections: false),
    );
    return promoted;
  }
}

/// Reactive view of all active (non-held) route [Node]s.
final routeNodesProvider = NotifierProvider<RouteNodesNotifier, List<Node>>(
  RouteNodesNotifier.new,
);

class RouteNodesNotifier extends Notifier<List<Node>> {
  @override
  List<Node> build() => Stores.node.fetch();

  void reload() {
    Stores.node.dropCache();
    state = Stores.node.fetch();
  }

  /// Creates or updates a shared [node] and refreshes affected servers.
  ///
  /// When [clearPendingVia] is false and [node.via] is null, any unresolved
  /// pending `via` reference in `sync_state` is preserved across unrelated edits
  /// (such as renaming the node). Likewise, when [clearPendingCred] is false
  /// and a [ProxyNode]'s `credentialId` is null, any unresolved pending proxy
  /// credential reference is preserved.
  void save(
    Node node, {
    bool clearPendingVia = false,
    bool clearPendingCred = false,
  }) {
    final existing = Stores.node.fetchOneRaw(node.id);
    _validateSharedNode(node, existing: existing);
    final hadPendingVia =
        PendingRefs.nodeViaOf(Stores.node.db, node.id) != null;
    final hadPendingCred =
        node is ProxyNode &&
        PendingRefs.allNodeCreds(Stores.node.db).containsKey(node.id);
    final preservePendingVia =
        existing != null &&
        node.via == null &&
        !clearPendingVia &&
        hadPendingVia;
    final preservePendingCred =
        existing != null &&
        node is ProxyNode &&
        node.credentialId == null &&
        !clearPendingCred &&
        hadPendingCred;
    if (existing == null) {
      Stores.node.put(node);
    } else if (preservePendingVia || preservePendingCred) {
      Stores.node.updatePreservingPendingLinks(
        node,
        preservePendingVia: preservePendingVia,
        preservePendingCred: preservePendingCred,
      );
    } else {
      Stores.node.update(existing, node);
    }
    state = Stores.node.fetch();
    if (node is ProxyNode) {
      ref.read(sshProxyProvider.notifier).reload();
    }
    final effectiveChanged =
        existing != null &&
        (existing.withOwnership(name: null, ownerServerId: null) !=
                node.withOwnership(name: null, ownerServerId: null) ||
            (clearPendingVia && hadPendingVia) ||
            (clearPendingCred && hadPendingCred));
    if (effectiveChanged) {
      _refreshTopologyAffectedServers(ref, Stores.node.dependantsOf(node.id));
    }
  }

  void _validateSharedNode(Node node, {Node? existing}) {
    final errors = <RouteValidationError>[];
    if (!node.isShared) {
      errors.add(
        RouteValidationError(
          kind: RouteValidationErrorKind.invalidOwnership,
          nodeId: node.id,
        ),
      );
    }
    if (node is LocalNode) {
      errors.add(
        RouteValidationError(
          kind: RouteValidationErrorKind.nonDestinationRoute,
          nodeId: node.id,
        ),
      );
    }
    if (node is TailscaleNode) {
      if (Stores.tailscaleAccount.fetchOne(node.accountId) == null) {
        errors.add(
          RouteValidationError(
            kind: RouteValidationErrorKind.missingTailscaleAccount,
            nodeId: node.id,
            relatedId: node.accountId,
          ),
        );
      }
    }
    if (node.credentialId case final cid?) {
      final cred = Stores.credential.fetchOneRaw(cid);
      if (cred == null) {
        errors.add(
          RouteValidationError(
            kind: RouteValidationErrorKind.missingCredential,
            nodeId: node.id,
            relatedId: cid,
          ),
        );
      } else {
        if (!cred.isShared) {
          errors.add(
            RouteValidationError(
              kind: RouteValidationErrorKind.invalidOwnership,
              nodeId: node.id,
              relatedId: cid,
            ),
          );
        }
        if (cred.kind != node.credentialKind) {
          errors.add(
            RouteValidationError(
              kind: RouteValidationErrorKind.credentialKindMismatch,
              nodeId: node.id,
              relatedId: cid,
            ),
          );
        }
      }
    }
    if (node.via case final viaId?) {
      if (node is TailscaleNode || node is TailcatNode || node is CommandNode) {
        errors.add(
          RouteValidationError(
            kind: RouteValidationErrorKind.deviceLocalNodeHasVia,
            nodeId: node.id,
            relatedId: viaId,
          ),
        );
      }
      final allNodes = {for (final n in Stores.node.fetch()) n.id: n}
        ..[node.id] = node;
      final viaNode = allNodes[viaId];
      if (viaNode == null) {
        errors.add(
          RouteValidationError(
            kind: RouteValidationErrorKind.missingNode,
            nodeId: node.id,
            relatedId: viaId,
          ),
        );
      } else {
        if (!viaNode.isShared) {
          errors.add(
            RouteValidationError(
              kind: RouteValidationErrorKind.invalidOwnership,
              nodeId: node.id,
              relatedId: viaId,
            ),
          );
        }
        if (viaNode is LocalNode) {
          errors.add(
            RouteValidationError(
              kind: RouteValidationErrorKind.localAsVia,
              nodeId: node.id,
              relatedId: viaId,
            ),
          );
        }
        if (viaNode is TailcatNode && node is! SshNode) {
          errors.add(
            RouteValidationError(
              kind: RouteValidationErrorKind.tailcatOnlyForSsh,
              nodeId: node.id,
              relatedId: viaId,
            ),
          );
        }
        if (viaNode is CommandNode && node is! SshNode) {
          errors.add(
            RouteValidationError(
              kind: RouteValidationErrorKind.commandOnlyForSsh,
              nodeId: node.id,
              relatedId: viaId,
            ),
          );
        }
        // Check for cycles and unresolved pending links along the `via` chain.
        final path = <String>[node.id];
        final seen = <String>{node.id};
        final pendingVias = PendingRefs.allNodeVias(Stores.node.db);
        var cur = viaId;
        while (true) {
          if (!seen.add(cur)) {
            errors.add(
              RouteValidationError(
                kind: RouteValidationErrorKind.viaCycle,
                nodeId: node.id,
                relatedId: cur,
                cyclePath: [...path, cur],
              ),
            );
            break;
          }
          path.add(cur);
          final next = allNodes[cur]?.via;
          if (next != null) {
            cur = next;
            continue;
          }
          final hopChainUnchanged = existing != null && existing.via == node.via;
          if (!hopChainUnchanged) {
            if (pendingVias[cur] case final pendingTarget?) {
              errors.add(
                RouteValidationError(
                  kind: RouteValidationErrorKind.pendingReference,
                  nodeId: node.id,
                  relatedId: pendingTarget,
                ),
              );
            }
          }
          break;
        }
      }
    }
    if (errors.isNotEmpty) {
      throw RouteValidationException(errors);
    }
  }

  /// Deletes an unreferenced shared node. Throws `SharedObjectInUseException`
  /// if any downstream node or server still references it.
  void delete(String id) {
    final existing = Stores.node.fetchOneRaw(id);
    Stores.node.deleteById(id);
    state = Stores.node.fetch();
    if (existing is ProxyNode) {
      ref.read(sshProxyProvider.notifier).reload();
    }
  }

  /// Promotes an owned node and its upstream closure to shared in one
  /// transaction.
  Node promote(String nodeId, {Map<String, String> names = const {}}) {
    final promoted = Stores.node.promoteToShared(nodeId, names: names);
    state = Stores.node.fetch();
    ref.read(routeCredentialsProvider.notifier).reload();
    ref.read(sshProxyProvider.notifier).reload();
    unawaited(
      ref.read(serversProvider.notifier).reloadRoutes(refreshConnections: false),
    );
    return promoted;
  }
}

void _refreshTopologyAffectedServers(Ref ref, Set<String> serverIds) {
  if (serverIds.isEmpty) return;
  unawaited(() async {
    try {
      await ref
          .read(serversProvider.notifier)
          .reloadRoutes(refreshConnections: false);
    } catch (e, s) {
      Loggers.app.warning('Reload routes after topology change', e, s);
    }
    if (!ref.mounted) return;
    final serversState = ref.read(serversProvider);
    for (final sid in serverIds) {
      if (!serversState.servers.containsKey(sid)) continue;
      if (serversState.manualDisconnectedIds.contains(sid)) continue;
      TryLimiter.reset(sid);
      final notifier = ref.read(serverProvider(sid).notifier);
      notifier.closeConnection();
      unawaited(notifier.refresh());
    }
  }());
}
