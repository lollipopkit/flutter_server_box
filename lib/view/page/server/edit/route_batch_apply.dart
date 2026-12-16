import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/route/route_planner.dart';
import 'package:server_box/data/model/route/credential.dart' as rc;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/route_graph.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/provider/route/topology.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/tailscale_account.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/view/page/server/edit/route_draft.dart';
import 'package:server_box/view/widget/route_delete_confirm.dart';

/// How template routes from the canvas are merged onto each target server.
enum RouteBatchApplyMode { replace, append }

/// Why a target server cannot receive the batch-applied routes.
enum RouteBatchSkipReason {
  selfCycle,
  noMatchingEndpoint,
  invalidAfterApply,

  /// Every template route waits for something still syncing in.
  pendingReference,
}

/// Planned route mutation for one target server in a canvas batch apply
/// (#2107 Scenario S3).
final class RouteBatchTargetPlan {
  const RouteBatchTargetPlan({
    required this.target,
    this.nextSpi,
    this.expectedOwnedNodes = const {},
    this.expectedOwnedCredentials = const {},
    this.ownedNodes = const [],
    this.ownedCredentials = const [],
    this.pendingTailscaleNodes = const {},
    this.clearedPendingViaNodeIds = const {},
    this.validationErrors = const [],
    this.skipReason,
  });

  final Spi target;
  final Spi? nextSpi;
  final Map<String, Node> expectedOwnedNodes;
  final Map<String, rc.Credential> expectedOwnedCredentials;
  final List<Node> ownedNodes;
  final List<rc.Credential> ownedCredentials;
  final Map<String, TailscaleNode> pendingTailscaleNodes;
  final Set<String> clearedPendingViaNodeIds;
  final List<RouteValidationError> validationErrors;
  final RouteBatchSkipReason? skipReason;

  bool get canApply =>
      nextSpi != null && validationErrors.isEmpty && skipReason == null;
}

/// Computes validated per-server route plans for applying [sourceDraft] to
/// every server in [targetServers] (#2107 Scenario S3).
///
/// When [preserveTargetEndpoints] is true (default), template destination nodes
/// matching the source server's primary SSH host or Monitor URL are adapted to
/// each target server's own primary SSH host/port/credential or Monitor
/// URL/pin/credential while sharing the template's hop topology.
List<RouteBatchTargetPlan> buildRouteBatchPlans({
  required String sourceServerId,
  String? sourceServerName,
  required RouteDraftState sourceDraft,
  required List<Spi> targetServers,
  required Map<String, Node> storeNodes,
  required Map<String, rc.Credential> storeCreds,
  required RoutePlanner basePlanner,
  RouteBatchApplyMode mode = RouteBatchApplyMode.replace,
  bool preserveTargetEndpoints = true,
  String Function() idGenerator = RouteDraftState.newId,
}) {
  final rekeyedSource = sourceDraft
      .rekeyCollidingPendingTailscale(storeNodes)
      .draft
      .pruned(storeNodes);
  final sourceMerged = rekeyedSource.mergedMaps(
    serverId: sourceServerId,
    storeNodes: storeNodes,
    storeCreds: storeCreds,
  );

  // Locate the source server's primary owned SSH and Monitor destinations so
  // multi-route templates referencing that address (e.g. direct + bastion +
  // Tailscale to 10.0.0.1) substitute cleanly to each target's 10.0.0.x.
  SshNode? sourcePrimarySsh;
  MonitorNode? sourcePrimaryMonitor;
  for (final pass in const [true, false]) {
    for (final r in rekeyedSource.routes) {
      if (pass && !r.enabled) continue;
      final n = sourceMerged.nodesById[r.nodeId];
      if (sourcePrimarySsh == null &&
          n is SshNode &&
          n.ownerServerId == sourceServerId &&
          n.host != TailcatNode.displayHost &&
          sourceMerged.nodesById[n.via] is! TailcatNode) {
        sourcePrimarySsh = n;
      }
      if (sourcePrimaryMonitor == null &&
          n is MonitorNode &&
          n.ownerServerId == sourceServerId) {
        sourcePrimaryMonitor = n;
      }
    }
  }

  return [
    for (final target in targetServers)
      if (target.id != sourceServerId)
        _planOneTarget(
          sourceServerId: sourceServerId,
          sourceServerName: sourceServerName,
          rekeyedSource: rekeyedSource,
          sourceMerged: sourceMerged,
          sourcePrimarySsh: sourcePrimarySsh,
          sourcePrimaryMonitor: sourcePrimaryMonitor,
          target: target,
          storeNodes: storeNodes,
          storeCreds: storeCreds,
          basePlanner: basePlanner,
          mode: mode,
          preserveTargetEndpoints: preserveTargetEndpoints,
          idGenerator: idGenerator,
        ),
  ];
}

RouteBatchTargetPlan _planOneTarget({
  required String sourceServerId,
  required String? sourceServerName,
  required RouteDraftState rekeyedSource,
  required ({Map<String, Node> nodesById, Map<String, rc.Credential> credsById})
  sourceMerged,
  required SshNode? sourcePrimarySsh,
  required MonitorNode? sourcePrimaryMonitor,
  required Spi target,
  required Map<String, Node> storeNodes,
  required Map<String, rc.Credential> storeCreds,
  required RoutePlanner basePlanner,
  required RouteBatchApplyMode mode,
  required bool preserveTargetEndpoints,
  required String Function() idGenerator,
}) {
  final expectedOwnedNodes = {
    for (final n in storeNodes.values)
      if (n.ownerServerId == target.id) n.id: n,
  };
  final expectedOwnedCreds = {
    for (final c in storeCreds.values)
      if (c.ownerServerId == target.id) c.id: c,
  };

  // Discover target's existing primary SSH & Monitor endpoints/credentials.
  SshNode? targetPrimarySsh;
  MonitorNode? targetPrimaryMonitor;
  for (final pass in const [true, false]) {
    for (final r in target.routes) {
      if (pass && !r.enabled) continue;
      final n = storeNodes[r.nodeId];
      if (targetPrimarySsh == null &&
          n is SshNode &&
          n.host != TailcatNode.displayHost &&
          storeNodes[n.via] is! TailcatNode) {
        targetPrimarySsh = n;
      }
      if (targetPrimaryMonitor == null && n is MonitorNode) {
        targetPrimaryMonitor = n;
      }
    }
  }

  final targetOwnedNodes = <String, Node>{...expectedOwnedNodes};
  final targetOwnedCreds = <String, rc.Credential>{...expectedOwnedCreds};
  final targetPendingTs = <String, TailscaleNode>{};
  final clearedPendingViaIds = <String>{};
  final reusedTargetNodeIds = <String>{};

  // In replace mode, reuse target's existing owned destination node IDs when
  // matching kind + address (preferring exact via match) so host keys, Monitor
  // device registrations, and third-party jump references stay intact.
  String allocSshDestId(String host, int port, String? via) {
    if (mode != RouteBatchApplyMode.replace) return idGenerator();
    String? fallbackId;
    for (final r in target.routes) {
      if (reusedTargetNodeIds.contains(r.nodeId)) continue;
      final existing = expectedOwnedNodes[r.nodeId];
      if (existing is SshNode &&
          existing.host == host &&
          existing.port == port) {
        if (existing.via == via) {
          reusedTargetNodeIds.add(existing.id);
          clearedPendingViaIds.add(existing.id);
          return existing.id;
        }
        fallbackId ??= existing.id;
      }
    }
    if (fallbackId != null) {
      reusedTargetNodeIds.add(fallbackId);
      clearedPendingViaIds.add(fallbackId);
      return fallbackId;
    }
    return idGenerator();
  }

  String allocMonitorDestId(Uri url, String? via) {
    if (mode != RouteBatchApplyMode.replace) return idGenerator();
    String? fallbackId;
    for (final r in target.routes) {
      if (reusedTargetNodeIds.contains(r.nodeId)) continue;
      final existing = expectedOwnedNodes[r.nodeId];
      if (existing is MonitorNode && existing.url == url) {
        if (existing.via == via) {
          reusedTargetNodeIds.add(existing.id);
          clearedPendingViaIds.add(existing.id);
          return existing.id;
        }
        fallbackId ??= existing.id;
      }
    }
    if (fallbackId != null) {
      reusedTargetNodeIds.add(fallbackId);
      clearedPendingViaIds.add(fallbackId);
      return fallbackId;
    }
    return idGenerator();
  }

  // Memoize cloned source-owned hops & credentials per target so converging
  // routes keep converging after cloning.
  final clonedHopIds = <String, String>{};
  final clonedCredIds = <String, String>{};
  var sawSelfCycle = false;
  // A route left out because what it needs has not synced in yet.
  var sawPending = false;

  String? cloneCredIfOwned(String srcCredId) {
    final cred = sourceMerged.credsById[srcCredId];
    if (cred == null) return null;
    if (cred.isShared) return cred.id;
    final cached = clonedCredIds[cred.id];
    if (cached != null) return cached;
    final nextId = idGenerator();
    targetOwnedCreds[nextId] = cred
        .withId(nextId)
        .withOwnership(name: null, ownerServerId: target.id);
    clonedCredIds[cred.id] = nextId;
    return nextId;
  }

  bool reachesTargetOwned(String startId) {
    final seen = <String>{};
    String? cur = startId;
    while (cur != null && seen.add(cur)) {
      final n = sourceMerged.nodesById[cur] ?? storeNodes[cur];
      if (n == null) break;
      if (n.ownerServerId == target.id) return true;
      cur = n.via;
    }
    return false;
  }

  String? resolveHop(String hopId, Set<String> visiting) {
    if (!visiting.add(hopId)) {
      sawSelfCycle = true;
      return null;
    }
    try {
      final cached = clonedHopIds[hopId];
      if (cached != null) return cached;

      final hop = sourceMerged.nodesById[hopId];
      if (hop == null || hop is LocalNode) return null;
      if (hop.via == null &&
          !rekeyedSource.clearedPendingViaNodeIds.contains(hop.id) &&
          basePlanner.pendingNodeVias.containsKey(hop.id)) {
        sawPending = true;
        return null;
      }
      if (hop.kind.credentialOptional &&
          hop.credentialId == null &&
          basePlanner.pendingNodeCreds.containsKey(hop.id)) {
        sawPending = true;
        return null;
      }

      if (hop.isShared) {
        if (reachesTargetOwned(hop.id)) {
          sawSelfCycle = true;
          return null;
        }
        if (rekeyedSource.pendingTailscaleNodes[hop.id] case final pendingTs?) {
          // Reuse an already-persisted shared TailscaleNode for the same
          // account so append-mode deduplication matches existing routes.
          for (final existing in storeNodes.values) {
            if (existing is TailscaleNode &&
                existing.isShared &&
                existing.accountId == pendingTs.accountId) {
              return existing.id;
            }
          }
          targetPendingTs[hop.id] = pendingTs;
        }
        return hop.id;
      }

      if (hop.ownerServerId == target.id || reachesTargetOwned(hop.id)) {
        sawSelfCycle = true;
        return null;
      }

      if (hop.ownerServerId != sourceServerId) {
        // Owned by a third server (e.g. Bastion A in S3): reference directly.
        return hop.id;
      }

      // Owned by sourceServerId: clone hop + upstream closure for `target.id`.
      String? clonedVia;
      if (hop.via case final upstreamId?) {
        clonedVia = resolveHop(upstreamId, visiting);
        if (clonedVia == null) return null;
      }
      final nextId = idGenerator();
      final clonedNode = switch (hop) {
        SshNode n => () {
          final cid = cloneCredIfOwned(n.credentialId);
          if (cid == null) return null;
          return SshNode(
            id: nextId,
            ownerServerId: target.id,
            host: n.host,
            port: n.port,
            credentialId: cid,
            via: clonedVia,
            legacyAlgorithms: n.legacyAlgorithms,
            controlPath: clonedVia == null ? n.controlPath : null,
            alias: n.normalizedAlias ?? SshNode.normalizeAlias(sourceServerName),
          );
        }(),
        MonitorNode n => () {
          final cid = cloneCredIfOwned(n.credentialId);
          if (cid == null) return null;
          return MonitorNode(
            id: nextId,
            ownerServerId: target.id,
            url: n.url,
            credentialId: cid,
            certSha256: n.certSha256,
            allowInsecure: n.allowInsecure,
            via: clonedVia,
          );
        }(),
        ProxyNode n => () {
          String? cid;
          if (n.credentialId case final srcCid?) {
            cid = cloneCredIfOwned(srcCid);
            if (cid == null) return null;
          }
          return ProxyNode(
            id: nextId,
            ownerServerId: target.id,
            type: n.type,
            host: n.host,
            port: n.port,
            credentialId: cid,
            via: clonedVia,
          );
        }(),
        TailcatNode n => TailcatNode(
          id: nextId,
          ownerServerId: target.id,
          address: n.address,
          derpMapUrl: n.derpMapUrl,
        ),
        CommandNode n => CommandNode(
          id: nextId,
          ownerServerId: target.id,
          command: n.command,
        ),
        CloudflareNode n => () {
          String? cid;
          if (n.credentialId case final srcCid?) {
            cid = cloneCredIfOwned(srcCid);
            if (cid == null) return null;
          }
          return CloudflareNode(
            id: nextId,
            ownerServerId: target.id,
            hostname: n.hostname,
            credentialId: cid,
          );
        }(),
        TailscaleNode() || LocalNode() => null,
      };
      if (clonedNode == null) return null;
      targetOwnedNodes[nextId] = clonedNode;
      clonedHopIds[hopId] = nextId;
      return nextId;
    } finally {
      visiting.remove(hopId);
    }
  }

  final appliedRoutes = <ServerRoute>[];
  var skippedDueToMissingEndpoint = false;

  for (final r in rekeyedSource.routes) {
    final dest = sourceMerged.nodesById[r.nodeId];
    if (dest == null || dest is LocalNode) continue;

    if (dest.isShared) {
      if (reachesTargetOwned(dest.id)) {
        sawSelfCycle = true;
        continue;
      }
      appliedRoutes.add(ServerRoute(nodeId: dest.id, enabled: r.enabled));
      continue;
    }

    if (dest.ownerServerId != sourceServerId) {
      if (dest.ownerServerId == target.id || reachesTargetOwned(dest.id)) {
        sawSelfCycle = true;
        continue;
      }
      appliedRoutes.add(ServerRoute(nodeId: dest.id, enabled: r.enabled));
      continue;
    }

    if (dest.via == null &&
        !rekeyedSource.clearedPendingViaNodeIds.contains(dest.id) &&
        basePlanner.pendingNodeVias.containsKey(dest.id)) {
      sawPending = true;
      continue;
    }

    String? clonedVia;
    if (dest.via case final viaId?) {
      clonedVia = resolveHop(viaId, <String>{});
      if (clonedVia == null) continue;
    }

    final viaNode = clonedVia == null
        ? null
        : (targetOwnedNodes[clonedVia] ??
              targetPendingTs[clonedVia] ??
              storeNodes[clonedVia]);
    final isTailcatVia = viaNode is TailcatNode;

    switch (dest) {
      case final SshNode n:
        final matchesSourcePrimary =
            preserveTargetEndpoints &&
            !isTailcatVia &&
            sourcePrimarySsh != null &&
            n.host == sourcePrimarySsh.host;
        if (matchesSourcePrimary && targetPrimarySsh == null) {
          skippedDueToMissingEndpoint = true;
          continue;
        }
        final host = matchesSourcePrimary ? targetPrimarySsh!.host : n.host;
        final port =
            (matchesSourcePrimary && n.port == sourcePrimarySsh.port)
            ? targetPrimarySsh!.port
            : n.port;
        final srcCred = sourceMerged.credsById[n.credentialId];
        final String? credId;
        if (matchesSourcePrimary && targetPrimarySsh != null) {
          credId = targetPrimarySsh.credentialId;
        } else if (srcCred != null && srcCred.isShared) {
          credId = srcCred.id;
        } else {
          credId = cloneCredIfOwned(n.credentialId);
        }
        if (credId == null) continue;
        final nextId = allocSshDestId(host, port, clonedVia);
        targetOwnedNodes[nextId] = SshNode(
          id: nextId,
          ownerServerId: target.id,
          host: host,
          port: port,
          credentialId: credId,
          via: clonedVia,
          legacyAlgorithms: matchesSourcePrimary
              ? targetPrimarySsh!.legacyAlgorithms
              : n.legacyAlgorithms,
          controlPath: clonedVia != null
              ? null
              : (matchesSourcePrimary
                    ? targetPrimarySsh!.controlPath
                    : n.controlPath),
          alias: matchesSourcePrimary
              ? targetPrimarySsh!.normalizedAlias
              : n.normalizedAlias,
        );
        appliedRoutes.add(ServerRoute(nodeId: nextId, enabled: r.enabled));

      case final MonitorNode n:
        final matchesSourcePrimary =
            preserveTargetEndpoints &&
            sourcePrimaryMonitor != null &&
            n.url == sourcePrimaryMonitor.url;
        if (matchesSourcePrimary && targetPrimaryMonitor == null) {
          skippedDueToMissingEndpoint = true;
          continue;
        }
        final url = matchesSourcePrimary ? targetPrimaryMonitor!.url : n.url;
        final String? certSha256;
        if (matchesSourcePrimary) {
          final targetHasPendingVia =
              targetPrimaryMonitor!.via == null &&
              basePlanner.pendingNodeVias.containsKey(targetPrimaryMonitor.id);
          final oldHopScope = RouteDraftState.hopEndpointSnapshot(
            targetPrimaryMonitor.via,
            storeNodes,
          );
          final newHopScope = RouteDraftState.hopEndpointSnapshot(
            clonedVia,
            {...storeNodes, ...targetOwnedNodes, ...targetPendingTs},
          );
          // Carry the target's existing TLS pin only when both URL and
          // effective hop scope match; a new hop path requires fresh review.
          certSha256 = (!targetHasPendingVia && oldHopScope == newHopScope)
              ? targetPrimaryMonitor.certSha256
              : null;
        } else {
          final srcHopScope = RouteDraftState.hopEndpointSnapshot(
            n.via,
            sourceMerged.nodesById,
          );
          final newHopScope = RouteDraftState.hopEndpointSnapshot(
            clonedVia,
            {...storeNodes, ...targetOwnedNodes, ...targetPendingTs},
          );
          certSha256 = srcHopScope == newHopScope ? n.certSha256 : null;
        }
        final allowInsecure = matchesSourcePrimary
            ? targetPrimaryMonitor!.allowInsecure
            : n.allowInsecure;
        final srcCred = sourceMerged.credsById[n.credentialId];
        final String? credId;
        if (matchesSourcePrimary && targetPrimaryMonitor != null) {
          credId = targetPrimaryMonitor.credentialId;
        } else if (srcCred != null && srcCred.isShared) {
          credId = srcCred.id;
        } else {
          credId = cloneCredIfOwned(n.credentialId);
        }
        if (credId == null) continue;
        final nextId = allocMonitorDestId(url, clonedVia);
        targetOwnedNodes[nextId] = MonitorNode(
          id: nextId,
          ownerServerId: target.id,
          url: url,
          credentialId: credId,
          certSha256: certSha256,
          allowInsecure: allowInsecure,
          via: clonedVia,
        );
        appliedRoutes.add(ServerRoute(nodeId: nextId, enabled: r.enabled));

      default:
        continue;
    }
  }

  // If any template route would cycle through `target` (e.g. applying a
  // bastion-routed template onto the bastion itself), skip the whole target
  // rather than applying a partial subset that could delete the bastion node.
  if (sawSelfCycle) {
    return RouteBatchTargetPlan(
      target: target,
      expectedOwnedNodes: expectedOwnedNodes,
      expectedOwnedCredentials: expectedOwnedCreds,
      skipReason: RouteBatchSkipReason.selfCycle,
    );
  }

  // In replace mode, if any template route required a matching target endpoint
  // that does not exist (e.g. an SSH+Monitor template targeting an SSH-only
  // server), mark the target ineligible rather than silently dropping routes.
  if (appliedRoutes.isEmpty ||
      (mode == RouteBatchApplyMode.replace && skippedDueToMissingEndpoint)) {
    return RouteBatchTargetPlan(
      target: target,
      expectedOwnedNodes: expectedOwnedNodes,
      expectedOwnedCredentials: expectedOwnedCreds,
      skipReason: skippedDueToMissingEndpoint
          ? RouteBatchSkipReason.noMatchingEndpoint
          : appliedRoutes.isEmpty && sawPending
          ? RouteBatchSkipReason.pendingReference
          : RouteBatchSkipReason.invalidAfterApply,
    );
  }

  Object credSignature(String credId, Map<String, rc.Credential> creds) {
    final c = creds[credId];
    if (c == null) return ('missing_cred', credId);
    if (c.isShared) return ('shared_cred', c.id);
    return (
      'owned_cred',
      c.withId('').withOwnership(name: null, ownerServerId: null),
    );
  }

  Object routeSignature(
    ServerRoute r,
    Map<String, Node> nodes,
    Map<String, rc.Credential> creds, {
    Map<String, String> pendingVias = const {},
  }) {
    final n = nodes[r.nodeId];
    if (n == null) return ('missing', r.nodeId);
    final effectiveVia =
        n.via ??
        (pendingVias.containsKey(n.id) ? ('pending', pendingVias[n.id]) : null);
    return switch (n) {
      SshNode(:final host, :final port, :final credentialId) => (
        'ssh',
        host,
        port,
        credSignature(credentialId, creds),
        effectiveVia,
      ),
      MonitorNode(:final url, :final credentialId) => (
        'mon',
        url,
        credSignature(credentialId, creds),
        effectiveVia,
      ),
      LocalNode() => 'local',
      _ => (n.kind, n.id, effectiveVia),
    };
  }

  final List<ServerRoute> finalRoutes;
  if (mode == RouteBatchApplyMode.replace) {
    finalRoutes = appliedRoutes;
  } else {
    final mergedForSig = {...storeNodes, ...targetOwnedNodes};
    final mergedCredsForSig = {...storeCreds, ...targetOwnedCreds};
    // Key deduplication on `(signature, enabled)` so a disabled target route
    // stays intact without suppressing an enabled appended equivalent, while
    // distinct credentials remain separate login alternatives.
    final existingSigs = {
      for (final r in target.routes)
        (
          routeSignature(
            r,
            mergedForSig,
            mergedCredsForSig,
            pendingVias: basePlanner.pendingNodeVias,
          ),
          r.enabled,
        ),
    };
    finalRoutes = [
      ...target.routes,
      for (final r in appliedRoutes)
        if (existingSigs.add((
          routeSignature(
            r,
            mergedForSig,
            mergedCredsForSig,
            pendingVias: basePlanner.pendingNodeVias,
          ),
          r.enabled,
        )))
          r,
    ];
  }

  final targetDraft = RouteDraftState(
    routes: finalRoutes,
    ownedNodes: targetOwnedNodes,
    ownedCredentials: targetOwnedCreds,
    pendingTailscaleNodes: targetPendingTs,
    clearedPendingViaNodeIds: clearedPendingViaIds,
    dialMode: mode == RouteBatchApplyMode.replace
        ? rekeyedSource.dialMode
        : (target.dialMode ?? rekeyedSource.dialMode),
  ).rekeyCollidingPendingTailscale(storeNodes).draft.pruned(storeNodes);

  final nextSpi = target.copyWith(
    routes: targetDraft.routes,
    dialMode: targetDraft.dialMode,
  );
  final planner = targetDraft.buildPlanner(
    serverId: target.id,
    basePlanner: basePlanner,
  );
  final validation = planner.validate(nextSpi, requireEnabledDestination: true);
  if (!validation.isValid) {
    return RouteBatchTargetPlan(
      target: target,
      expectedOwnedNodes: expectedOwnedNodes,
      expectedOwnedCredentials: expectedOwnedCreds,
      validationErrors: validation.errors,
      skipReason: RouteBatchSkipReason.invalidAfterApply,
    );
  }

  return RouteBatchTargetPlan(
    target: target,
    nextSpi: nextSpi,
    expectedOwnedNodes: expectedOwnedNodes,
    expectedOwnedCredentials: expectedOwnedCreds,
    ownedNodes: targetDraft.ownedNodes.values.toList(),
    ownedCredentials: targetDraft.ownedCredentials.values.toList(),
    pendingTailscaleNodes: targetDraft.pendingTailscaleNodes,
    clearedPendingViaNodeIds: targetDraft.clearedPendingViaNodeIds,
  );
}

/// Opens the batch-apply sheet so the user can apply the current canvas routes
/// to other servers in one action (#2107 Scenario S3).
Future<void> showRouteBatchApplySheet(
  BuildContext context, {
  required WidgetRef ref,
  required String sourceServerId,
  required RouteDraftState sourceDraft,
}) async {
  final servers = ref.read(serversProvider).servers;
  final hasOther = servers.keys.any((id) => id != sourceServerId);
  if (!hasOther) {
    Toast.show(libL10n.empty);
    return;
  }

  await showResizableSheet<void>(
    context,
    restLimit: 0.85,
    builder: (sheetCtx) => _RouteBatchApplySheetBody(
      sourceServerId: sourceServerId,
      sourceDraft: sourceDraft,
    ),
  );
}

class _RouteBatchApplySheetBody extends ConsumerStatefulWidget {
  const _RouteBatchApplySheetBody({
    required this.sourceServerId,
    required this.sourceDraft,
  });

  final String sourceServerId;
  final RouteDraftState sourceDraft;

  @override
  ConsumerState<_RouteBatchApplySheetBody> createState() =>
      _RouteBatchApplySheetBodyState();
}

class _RouteBatchApplySheetBodyState
    extends ConsumerState<_RouteBatchApplySheetBody> {
  final _selectedIds = <String>{};
  RouteBatchApplyMode _mode = RouteBatchApplyMode.replace;
  bool _preserveEndpoints = true;
  bool _applying = false;
  bool _cancelRequested = false;

  @override
  void dispose() {
    _cancelRequested = true;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final storeNodes = {
      for (final n in ref.watch(routeNodesProvider)) n.id: n,
    };
    final storeCreds = {
      for (final c in ref.watch(routeCredentialsProvider)) c.id: c,
    };
    final tsAccounts = {
      for (final a in ref.watch(tailscaleAccountProvider).accounts) a.id: a,
    };
    final serversById = ref.watch(serversProvider).servers;
    final liveCandidates = serversById.values
        .where((s) => s.id != widget.sourceServerId)
        .toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    final basePlanner = Stores.server.routePlanner();
    final plans = buildRouteBatchPlans(
      sourceServerId: widget.sourceServerId,
      sourceServerName: serversById[widget.sourceServerId]?.name,
      sourceDraft: widget.sourceDraft,
      targetServers: liveCandidates,
      storeNodes: storeNodes,
      storeCreds: storeCreds,
      basePlanner: basePlanner,
      mode: _mode,
      preserveTargetEndpoints: _preserveEndpoints,
    );
    final planById = {for (final p in plans) p.target.id: p};
    final eligibleIds = {
      for (final p in plans)
        if (p.canApply) p.target.id,
    };
    final selectedEligible = _selectedIds.intersection(eligibleIds);
    final allSelected =
        eligibleIds.isNotEmpty && selectedEligible.length == eligibleIds.length;

    return PopScope(
      canPop: !_applying,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _applying) {
          setState(() => _cancelRequested = true);
        }
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(17, 4, 17, 17),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(l10n.routeBatchApply, style: UIs.text18),
                ),
                Btn.cancel(
                  onTap: _applying
                      ? () => setState(() => _cancelRequested = true)
                      : () => context.popSheet(),
                ),
                UIs.width7,
                FilledButton(
                  onPressed: (_applying || selectedEligible.isEmpty)
                      ? null
                      : () => _apply(
                            [
                              for (final id in selectedEligible) planById[id]!,
                            ],
                          ),
                  child: _applying
                      ? SizedLoading.small
                      : Text(
                          selectedEligible.isEmpty
                              ? libL10n.ok
                              : '${libL10n.ok} (${selectedEligible.length})',
                        ),
                ),
              ],
            ),
            UIs.height13,
            IgnorePointer(
              ignoring: _applying,
              child: Opacity(
                opacity: _applying ? 0.55 : 1.0,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SegmentedTabs<RouteBatchApplyMode>(
                      expand: true,
                      selected: _mode,
                      onSelected: (v) => setState(() => _mode = v),
                      segments: [
                        SegmentedTab(
                          value: RouteBatchApplyMode.replace,
                          label: l10n.routeBatchApplyReplace,
                        ),
                        SegmentedTab(
                          value: RouteBatchApplyMode.append,
                          label: l10n.routeBatchApplyAppend,
                        ),
                      ],
                    ),
                    UIs.height7,
                    ListTile(
                      leading: const Icon(Icons.dns_outlined),
                      title: Text(l10n.routeBatchKeepEndpoints),
                      trailing: SwitchX(
                        value: _preserveEndpoints,
                        onChanged: (v) =>
                            setState(() => _preserveEndpoints = v),
                      ),
                      onTap: () => setState(
                        () => _preserveEndpoints = !_preserveEndpoints,
                      ),
                    ).cardx,
                    UIs.height7,
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${selectedEligible.length} / ${eligibleIds.length}',
                            style: UIs.text12Grey,
                          ),
                        ),
                        Btn.text(
                          text: allSelected ? libL10n.clear : libL10n.all,
                          onTap: eligibleIds.isEmpty
                              ? null
                              : () => setState(() {
                                  if (allSelected) {
                                    _selectedIds.clear();
                                  } else {
                                    _selectedIds
                                      ..clear()
                                      ..addAll(eligibleIds);
                                  }
                                }),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            Flexible(
              child: IgnorePointer(
                ignoring: _applying,
                child: ListView.builder(
              shrinkWrap: true,
              itemCount: plans.length,
              itemBuilder: (ctx, index) {
                final plan = plans[index];
                final srv = plan.target;
                final canApply = plan.canApply;
                final checked = canApply && _selectedIds.contains(srv.id);
                final reasonText = switch (plan.skipReason) {
                  RouteBatchSkipReason.selfCycle => l10n.routeErrViaCycle,
                  RouteBatchSkipReason.pendingReference =>
                    l10n.routeErrPendingRef,
                  RouteBatchSkipReason.noMatchingEndpoint =>
                    l10n.routeErrMissingNode,
                  RouteBatchSkipReason.invalidAfterApply =>
                    plan.validationErrors.isNotEmpty
                        ? routeValidationErrorMessage(
                            plan.validationErrors.first,
                          )
                        : l10n.routeErrNoEnabled,
                  null => null,
                };
                final previewText = canApply
                    ? _previewRoutesText(
                        plan,
                        storeNodes: storeNodes,
                        storeCreds: storeCreds,
                        tsAccounts: tsAccounts,
                        serversById: serversById,
                      )
                    : reasonText;
                return ListTile(
                  enabled: canApply,
                  leading: Checkbox(
                    value: checked,
                    onChanged: canApply
                        ? (v) => setState(() {
                            if (v == true) {
                              _selectedIds.add(srv.id);
                            } else {
                              _selectedIds.remove(srv.id);
                            }
                          })
                        : null,
                  ),
                  title: Text(
                    srv.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: previewText == null || previewText.isEmpty
                      ? null
                      : Text(
                          previewText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: UIs.text12Grey,
                        ),
                  onTap: canApply
                      ? () => setState(() {
                          if (checked) {
                            _selectedIds.remove(srv.id);
                          } else {
                            _selectedIds.add(srv.id);
                          }
                        })
                      : null,
                ).cardx;
              },
            ),
          ),
        ),
        ],
      ),
      ),
    );
  }

  String _previewRoutesText(
    RouteBatchTargetPlan plan, {
    required Map<String, Node> storeNodes,
    required Map<String, rc.Credential> storeCreds,
    required Map<String, dynamic> tsAccounts,
    required Map<String, Spi> serversById,
  }) {
    final next = plan.nextSpi;
    if (next == null) return '';
    final mergedNodes = <String, Node>{
      ...storeNodes,
      ...plan.pendingTailscaleNodes,
      for (final n in plan.ownedNodes) n.id: n,
    };
    final mergedCreds = <String, rc.Credential>{
      ...storeCreds,
      for (final c in plan.ownedCredentials) c.id: c,
    };
    final parts = <String>[];
    for (final r in next.routes) {
      final n = mergedNodes[r.nodeId];
      if (n == null) continue;
      final endpoint = switch (n) {
        SshNode(:final host, :final port) => '$host:$port',
        MonitorNode(:final url) => url.toString(),
        _ => n.derivedLabel(),
      };
      final hop = RouteDraftState.hopChainSummary(
        n,
        allNodes: mergedNodes,
        allCreds: mergedCreds,
        tsAccounts: tsAccounts.cast(),
        serversById: serversById,
      );
      parts.add(hop == null ? endpoint : '$endpoint → $hop');
    }
    return parts.join(' · ');
  }

  Future<void> _apply(List<RouteBatchTargetPlan> selectedPlans) async {
    setState(() {
      _applying = true;
      _cancelRequested = false;
    });
    var applied = 0;
    var skipped = 0;
    final notifier = ref.read(serversProvider.notifier);
    try {
      for (var i = 0; i < selectedPlans.length; i++) {
        // Yield to the event queue so Cancel / back taps are processed between
        // same-ID saves whose continuations otherwise complete as microtasks.
        await Future<void>.delayed(Duration.zero);
        if (_cancelRequested) {
          skipped += selectedPlans.length - i;
          break;
        }
        final plan = selectedPlans[i];
        final next = plan.nextSpi;
        if (next == null) {
          skipped++;
          continue;
        }
        try {
          await notifier.saveRoutes(
            plan.target,
            next,
            expectedOwnedCredentials: plan.expectedOwnedCredentials,
            expectedOwnedNodes: plan.expectedOwnedNodes,
            ownedCredentials: plan.ownedCredentials,
            ownedNodes: plan.ownedNodes,
            pendingTailscaleNodes: plan.pendingTailscaleNodes,
            clearedPendingViaNodeIds: plan.clearedPendingViaNodeIds,
          );
          applied++;
        } catch (e, s) {
          Loggers.app.warning(
            'Batch route apply failed for server ${plan.target.id}',
            e,
            s,
          );
          skipped++;
        }
      }
    } finally {
      if (mounted) {
        setState(() {
          _applying = false;
          _cancelRequested = false;
        });
      }
    }

    if (applied > 0 && mounted) {
      ref.read(routeNodesProvider.notifier).reload();
      ref.read(routeCredentialsProvider.notifier).reload();
    }
    if (applied > 0 && skipped == 0) {
      Toast.success(l10n.routeBatchAppliedCount(applied));
    } else if (applied > 0) {
      Toast.warn(
        l10n.routeBatchAppliedCount(applied),
        body: l10n.routeBatchSkippedCount(skipped),
      );
    } else if (skipped > 0) {
      Toast.error(l10n.routeBatchSkippedCount(skipped));
    }
    if (!mounted) return;
    context.popSheet();
  }
}
