import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/core/route/route_planner.dart';
import 'package:server_box/data/model/route/credential.dart' as rc;
import 'package:server_box/data/model/route/legacy_spi.dart' show LegacySpi;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart' as legacy;
import 'package:server_box/data/model/server/tailscale_account.dart';

/// Pure in-memory draft of one server's routes and server-owned nodes and
/// credentials inside `ServerEditPage` (#2107 Phase 5).
final class RouteDraftState {
  const RouteDraftState({
    this.routes = const [],
    this.ownedNodes = const {},
    this.ownedCredentials = const {},
    this.pendingTailscaleNodes = const {},
    this.clearedPendingViaNodeIds = const {},
    this.dialMode,
  });

  final List<ServerRoute> routes;
  final Map<String, Node> ownedNodes;
  final Map<String, rc.Credential> ownedCredentials;

  /// Shared [TailscaleNode]s needed by this draft that have not yet been
  /// persisted in `Stores.node` (created lazily on Save so opening/cancelling
  /// `ServerEditPage` never mutates SQLite).
  final Map<String, TailscaleNode> pendingTailscaleNodes;

  /// Owned node IDs whose `via` link was explicitly edited/cleared by the user,
  /// overriding any stale pending `via` reference in `sync_state`.
  final Set<String> clearedPendingViaNodeIds;
  final DialMode? dialMode;

  RouteDraftState copyWith({
    List<ServerRoute>? routes,
    Map<String, Node>? ownedNodes,
    Map<String, rc.Credential>? ownedCredentials,
    Map<String, TailscaleNode>? pendingTailscaleNodes,
    Set<String>? clearedPendingViaNodeIds,
    DialMode? Function()? dialMode,
  }) => RouteDraftState(
    routes: routes ?? this.routes,
    ownedNodes: ownedNodes ?? this.ownedNodes,
    ownedCredentials: ownedCredentials ?? this.ownedCredentials,
    pendingTailscaleNodes: pendingTailscaleNodes ?? this.pendingTailscaleNodes,
    clearedPendingViaNodeIds:
        clearedPendingViaNodeIds ?? this.clearedPendingViaNodeIds,
    dialMode: dialMode != null ? dialMode() : this.dialMode,
  );

  /// Loads an existing persisted server's route graph into an editable draft.
  ///
  /// Falls back to lifting legacy connection fields in memory when given an
  /// unpersisted legacy-shaped [Spi] (e.g. from tests or pre-migration callers).
  /// TODO(#2107): remove legacy fallback once PR 7 drops `Spi` legacy fields.
  factory RouteDraftState.fromStored(
    Spi spi, {
    required Map<String, Node> allNodes,
    required Map<String, rc.Credential> allCreds,
    Map<String, TailscaleAccount> tailscaleAccounts = const {},
    List<String> Function(String jumpServerId)? resolveJumpNodes,
  }) {
    if (spi.routes.isEmpty && spi.hasLegacyConnectionFields) {
      return _fromLegacyInMemory(
        spi,
        allNodes: allNodes,
        tailscaleAccounts: tailscaleAccounts,
        resolveJumpNodes: resolveJumpNodes,
      );
    }
    final ownedNodes = <String, Node>{
      for (final n in allNodes.values)
        if (n.ownerServerId == spi.id) n.id: n,
    };
    final ownedCreds = <String, rc.Credential>{
      for (final c in allCreds.values)
        if (c.ownerServerId == spi.id) c.id: c,
    };
    return RouteDraftState(
      routes: List<ServerRoute>.from(spi.routes),
      ownedNodes: ownedNodes,
      ownedCredentials: ownedCreds,
      dialMode: spi.dialMode,
    );
  }

  static RouteDraftState _fromLegacyInMemory(
    Spi spi, {
    required Map<String, Node> allNodes,
    required Map<String, TailscaleAccount> tailscaleAccounts,
    List<String> Function(String jumpServerId)? resolveJumpNodes,
  }) {
    final ownedNodes = <String, Node>{};
    final ownedCreds = <String, rc.Credential>{};
    final pendingTs = <String, TailscaleNode>{};
    final routes = <ServerRoute>[];

    String resolveTailscaleVia(String accountId) {
      final existing = allNodes.values.firstWhereOrNull(
        (n) => n is TailscaleNode && n.isShared && n.accountId == accountId,
      );
      if (existing != null) return existing.id;
      final acc = tailscaleAccounts[accountId];
      if (acc != null) {
        final existingPending = pendingTs.values.firstWhereOrNull(
          (n) => n.accountId == accountId,
        );
        if (existingPending != null) return existingPending.id;
        final stagedId = uniquePendingTailscaleAlias(accountId, {
          ...allNodes,
          ...ownedNodes,
          ...pendingTs,
        });
        pendingTs[stagedId] = TailscaleNode(
          id: stagedId,
          name: acc.name,
          accountId: acc.id,
        );
        return stagedId;
      }
      // Keep the unresolved hop visible in Advanced mode instead of silently
      // falling back to direct connections.
      return '__missing_ts_$accountId';
    }

    if (spi.local) {
      final lid = newId();
      ownedNodes[lid] = LocalNode(id: lid, ownerServerId: spi.id);
      routes.add(ServerRoute(nodeId: lid, enabled: true));
    }

    final sshRoutes = <ServerRoute>[];
    if (spi.ssh case final ssh?) {
      final primaryCredId = newId();
      ownedCreds[primaryCredId] = rc.SshCredential(
        id: primaryCredId,
        ownerServerId: spi.id,
        user: ssh.user,
        pwd: ssh.pwd,
        keyIds: ssh.resolvedKeyIds,
        identityFiles: ssh.resolvedIdentityFiles,
        identityAgent: ssh.identityAgent,
        forwardAgent: ssh.forwardAgent,
      );
      final parsedAlter = LegacySpi.parseAlterUrlStrict(ssh.alterUrl);
      var altCredId = primaryCredId;
      if (parsedAlter != null && parsedAlter.user != ssh.user) {
        altCredId = newId();
        ownedCreds[altCredId] = rc.SshCredential(
          id: altCredId,
          ownerServerId: spi.id,
          user: parsedAlter.user,
          pwd: ssh.pwd,
          keyIds: ssh.resolvedKeyIds,
          identityFiles: ssh.resolvedIdentityFiles,
          identityAgent: ssh.identityAgent,
          forwardAgent: ssh.forwardAgent,
        );
      }

      final sshEnabled = !spi.local && spi.sshEnabled;

      void addSshPair({
        required String? primaryVia,
        required String? altVia,
        required bool altEnabled,
      }) {
        final host = primaryVia != null && ownedNodes[primaryVia] is TailcatNode
            ? legacy.SshCredential.tailcatDisplayHost
            : ssh.ip;
        final nid = newId();
        ownedNodes[nid] = SshNode(
          id: nid,
          ownerServerId: spi.id,
          host: host,
          port: ssh.port,
          credentialId: primaryCredId,
          via: primaryVia,
          legacyAlgorithms: ssh.allowLegacyAlgorithms,
          controlPath: primaryVia == null ? ssh.controlPath : null,
        );
        sshRoutes.add(ServerRoute(nodeId: nid, enabled: sshEnabled));
        if (parsedAlter != null) {
          final altId = newId();
          ownedNodes[altId] = SshNode(
            id: altId,
            ownerServerId: spi.id,
            host: parsedAlter.host,
            port: parsedAlter.port,
            credentialId: altCredId,
            via: altVia,
            legacyAlgorithms: ssh.allowLegacyAlgorithms,
            controlPath: altVia == null ? ssh.controlPath : null,
          );
          sshRoutes.add(ServerRoute(nodeId: altId, enabled: altEnabled));
        }
      }

      // Priority matches LegacySpi.lift: jump -> proxy -> tailscale -> command -> tailcat -> direct.
      final otherJumpIds = [
        for (final jid in ssh.resolvedJumpIds)
          if (jid != spi.id) jid,
      ];
      final resolvedJumpNodes = <String>[];
      if (resolveJumpNodes != null) {
        for (final jid in otherJumpIds) {
          for (final jn in resolveJumpNodes(jid)) {
            if (!resolvedJumpNodes.contains(jn)) resolvedJumpNodes.add(jn);
          }
        }
      }

      if (otherJumpIds.isNotEmpty) {
        if (resolvedJumpNodes.isNotEmpty) {
          for (final jn in resolvedJumpNodes) {
            addSshPair(primaryVia: jn, altVia: jn, altEnabled: sshEnabled);
          }
        } else {
          final missing = '__missing_jump_${otherJumpIds.first}';
          addSshPair(
            primaryVia: missing,
            altVia: missing,
            altEnabled: sshEnabled,
          );
        }
      } else if (ssh.proxyId case final pid? when pid.trim().isNotEmpty) {
        final via = pid.trim();
        addSshPair(primaryVia: via, altVia: via, altEnabled: sshEnabled);
      } else if (ssh.tailscaleAccountId case final tsId?
          when tsId.trim().isNotEmpty) {
        final via = resolveTailscaleVia(tsId.trim());
        addSshPair(primaryVia: via, altVia: via, altEnabled: sshEnabled);
      } else if (ssh.proxyCommand case final cmd? when cmd.trim().isNotEmpty) {
        final cmdId = newId();
        ownedNodes[cmdId] = CommandNode(
          id: cmdId,
          ownerServerId: spi.id,
          command: cmd.trim(),
        );
        // Matches LegacySpi.lift: ProxyCommand dials primary ip only; alterUrl
        // stays as a disabled direct route.
        addSshPair(primaryVia: cmdId, altVia: null, altEnabled: false);
      } else if (ssh.tailcatAddress case final addr? when addr.trim().isNotEmpty) {
        final tcId = newId();
        ownedNodes[tcId] = TailcatNode(
          id: tcId,
          ownerServerId: spi.id,
          address: addr.trim(),
          derpMapUrl: ssh.tailcatDerpMapUrl?.trim().selfNotEmptyOrNull,
        );
        // Matches LegacySpi.lift: primary uses Tailcat; alterUrl stays as an
        // enabled direct fallback route after it.
        addSshPair(primaryVia: tcId, altVia: null, altEnabled: sshEnabled);
      } else {
        addSshPair(primaryVia: null, altVia: null, altEnabled: sshEnabled);
      }
    }

    final monitorRoutes = <ServerRoute>[];
    if (spi.monitorHttp case final mon?) {
      final primaryUri = LegacySpi.parseMonitorUri(mon.addr);
      final fallbackUri = LegacySpi.parseMonitorUri(mon.fallbackAddr);
      final validPrimary =
          primaryUri != null &&
          (primaryUri.scheme == 'http' || primaryUri.scheme == 'https');
      final validFallback =
          fallbackUri != null &&
          (fallbackUri.scheme == 'http' || fallbackUri.scheme == 'https');
      if (validPrimary || validFallback) {
        final cid = newId();
        ownedCreds[cid] = rc.MonitorCredential(
          id: cid,
          ownerServerId: spi.id,
          pwd: mon.pwd,
        );
        final monTsId = mon.tailscaleAccountId?.trim();
        final monVia = (monTsId != null && monTsId.isNotEmpty)
            ? resolveTailscaleVia(monTsId)
            : null;
        final monEnabled = !spi.local && spi.monitorEnabled;
        if (validPrimary) {
          final nid = newId();
          ownedNodes[nid] = MonitorNode(
            id: nid,
            ownerServerId: spi.id,
            url: primaryUri,
            credentialId: cid,
            certSha256: mon.certSha256,
            allowInsecure: mon.allowInsecure,
            via: monVia,
          );
          monitorRoutes.add(ServerRoute(nodeId: nid, enabled: monEnabled));
        }
        if (validFallback) {
          final nid = newId();
          ownedNodes[nid] = MonitorNode(
            id: nid,
            ownerServerId: spi.id,
            url: fallbackUri,
            credentialId: cid,
            certSha256: mon.certSha256,
            allowInsecure: mon.allowInsecure,
            via: monVia,
          );
          monitorRoutes.add(ServerRoute(nodeId: nid, enabled: monEnabled));
        }
      }
    }

    final preferMonitor = spi.preferredTransport == ServerTransport.monitorHttp;
    if (preferMonitor) {
      routes
        ..addAll(monitorRoutes)
        ..addAll(sshRoutes);
    } else {
      routes
        ..addAll(sshRoutes)
        ..addAll(monitorRoutes);
    }

    return RouteDraftState(
      routes: routes,
      ownedNodes: ownedNodes,
      ownedCredentials: ownedCreds,
      pendingTailscaleNodes: pendingTs,
      dialMode: spi.dialMode,
    );
  }

  /// Whether [routes] + [allNodes] + [allCreds] fits the Simple Form shape
  /// (#2107 UI):
  /// - No custom `dialMode`
  /// - Either a single enabled owned `LocalNode` (with no SSH/Monitor routes),
  ///   OR at most one plain owned direct `SshNode` (enabled or parked disabled,
  ///   no `via`, no `legacyAlgorithms`, no `controlPath`, owned credential)
  ///   and/or at most one plain owned direct `MonitorNode` (enabled or parked
  ///   disabled, no `via`, owned credential).
  static bool isSimple({
    required String serverId,
    required List<ServerRoute> routes,
    required DialMode? dialMode,
    required Map<String, Node> allNodes,
    required Map<String, rc.Credential> allCreds,
  }) {
    if (dialMode != null) return false;
    if (routes.isEmpty) return true;
    var sshCount = 0;
    var enabledSshCount = 0;
    var monitorCount = 0;
    var enabledMonitorCount = 0;
    var localCount = 0;
    for (final r in routes) {
      final node = allNodes[r.nodeId];
      if (node == null || node.ownerServerId != serverId) return false;
      switch (node) {
        case LocalNode():
          if (!r.enabled) return false;
          localCount++;
        case SshNode(
          :final via,
          :final credentialId,
          :final legacyAlgorithms,
          :final controlPath,
        ):
          if (via != null || legacyAlgorithms || controlPath != null) {
            return false;
          }
          final cred = allCreds[credentialId];
          if (cred is! rc.SshCredential || cred.ownerServerId != serverId) {
            return false;
          }
          // Simple mode cannot display both stored keys and identity files at
          // once, nor multiple identity files, nor `forwardAgent` without an
          // `identityAgent`, without dropping them on save.
          if (cred.keyIds.isNotEmpty && cred.identityFiles.isNotEmpty) {
            return false;
          }
          if (cred.identityFiles.length > 1) return false;
          if (cred.identityAgent == null && cred.forwardAgent) return false;
          sshCount++;
          if (r.enabled) enabledSshCount++;
        case MonitorNode(:final via, :final credentialId):
          if (via != null) return false;
          final cred = allCreds[credentialId];
          if (cred is! rc.MonitorCredential || cred.ownerServerId != serverId) {
            return false;
          }
          monitorCount++;
          if (r.enabled) enabledMonitorCount++;
        case ProxyNode():
        case TailscaleNode():
        case TailcatNode():
        case CommandNode():
          return false;
      }
    }
    if (localCount > 0) {
      return localCount == 1 &&
          enabledSshCount == 0 &&
          enabledMonitorCount == 0 &&
          sshCount <= 1 &&
          monitorCount <= 1;
    }
    return sshCount <= 1 && monitorCount <= 1;
  }

  /// Merges [storeNodes] and [storeCreds] with this draft's owned objects
  /// (replacing any previously persisted owned objects of [serverId]).
  ({Map<String, Node> nodesById, Map<String, rc.Credential> credsById})
  mergedMaps({
    required String serverId,
    required Map<String, Node> storeNodes,
    required Map<String, rc.Credential> storeCreds,
  }) {
    final nodes = Map<String, Node>.from(storeNodes)
      ..removeWhere((_, n) => n.ownerServerId == serverId);
    final rekeyed = rekeyCollidingPendingTailscale(nodes);
    nodes
      ..addAll(rekeyed.draft.pendingTailscaleNodes)
      ..addAll(rekeyed.draft.ownedNodes);
    final creds = Map<String, rc.Credential>.from(storeCreds)
      ..removeWhere((_, c) => c.ownerServerId == serverId)
      ..addAll(ownedCredentials);
    return (nodesById: nodes, credsById: creds);
  }

  /// Re-keys any entry in [pendingTailscaleNodes] whose key collides with a
  /// non-matching node in [storeNodes] (or [ownedNodes]) to a collision-free
  /// draft alias and updates all [ownedNodes] `via` references to match.
  ///
  /// Calling this before hydrating an editor or pruning guarantees that
  /// `ownedNodes.via`, `pendingTailscaleNodes` keys, and `mergedMaps` always
  /// agree even if a concurrent sync inserts a stored node with the same key.
  ({RouteDraftState draft, Map<String, String> keyRemap})
  rekeyCollidingPendingTailscale(Map<String, Node> storeNodes) {
    if (pendingTailscaleNodes.isEmpty) {
      return (draft: this, keyRemap: const {});
    }
    final occupied = <String, Node>{...storeNodes, ...ownedNodes};
    final nextPending = <String, TailscaleNode>{};
    final remap = <String, String>{};
    for (final e in pendingTailscaleNodes.entries) {
      final existing = occupied[e.key];
      if (existing is TailscaleNode &&
          existing.isShared &&
          existing.accountId == e.value.accountId) {
        // Matching shared node now exists in store; no pending entry needed.
        continue;
      }
      if (existing == null && !nextPending.containsKey(e.key)) {
        nextPending[e.key] = e.value;
        occupied[e.key] = e.value;
      } else {
        final aliasId = uniquePendingTailscaleAlias(e.value.accountId, {
          ...occupied,
          ...nextPending,
        });
        final rekeyed = TailscaleNode(
          id: aliasId,
          name: e.value.name,
          accountId: e.value.accountId,
        );
        nextPending[aliasId] = rekeyed;
        occupied[aliasId] = rekeyed;
        remap[e.key] = aliasId;
      }
    }
    if (remap.isEmpty && nextPending.length == pendingTailscaleNodes.length) {
      return (draft: this, keyRemap: const {});
    }
    final nextOwned = remap.isEmpty
        ? ownedNodes
        : {
            for (final e in ownedNodes.entries)
              e.key: _remapVia(e.value, remap),
          };
    return (
      draft: copyWith(
        ownedNodes: nextOwned,
        pendingTailscaleNodes: nextPending,
      ),
      keyRemap: remap,
    );
  }

  /// Picks a draft-local Tailscale alias ID guaranteed to be absent from
  /// [occupiedNodes] (including both stored nodes and aliases created earlier
  /// in the same merge).
  static String uniquePendingTailscaleAlias(
    String accountId,
    Map<String, Node> occupiedNodes,
  ) {
    var candidate = '__pending_ts_$accountId';
    var suffix = 1;
    while (occupiedNodes.containsKey(candidate)) {
      candidate = '__pending_ts_${accountId}_$suffix';
      suffix++;
    }
    return candidate;
  }

  static Node _remapVia(Node node, Map<String, String> remap) {
    final via = node.via;
    if (via == null) return node;
    final mapped = remap[via];
    if (mapped == null) return node;
    return switch (node) {
      SshNode n => SshNode(
        id: n.id,
        name: n.name,
        ownerServerId: n.ownerServerId,
        host: n.host,
        port: n.port,
        credentialId: n.credentialId,
        via: mapped,
        legacyAlgorithms: n.legacyAlgorithms,
        controlPath: n.controlPath,
      ),
      MonitorNode n => MonitorNode(
        id: n.id,
        name: n.name,
        ownerServerId: n.ownerServerId,
        url: n.url,
        credentialId: n.credentialId,
        certSha256: n.certSha256,
        allowInsecure: n.allowInsecure,
        via: mapped,
      ),
      ProxyNode n => ProxyNode(
        id: n.id,
        name: n.name,
        ownerServerId: n.ownerServerId,
        type: n.type,
        host: n.host,
        port: n.port,
        credentialId: n.credentialId,
        via: mapped,
      ),
      TailscaleNode() || TailcatNode() || CommandNode() || LocalNode() => node,
    };
  }

  /// Deterministic snapshot of the upstream hop chain starting at [viaNodeId],
  /// covering hop IDs and endpoint details so TLS certificate review detects
  /// both hop switches and concurrent edits to a hop's host/port.
  static String hopEndpointSnapshot(
    String? viaNodeId,
    Map<String, Node> nodesById,
  ) {
    if (viaNodeId == null) return '';
    final parts = <String>[];
    final seen = <String>{};
    String? cur = viaNodeId;
    while (cur != null && seen.add(cur)) {
      final n = nodesById[cur];
      if (n == null) {
        parts.add('missing:$cur');
        break;
      }
      parts.add(switch (n) {
        SshNode(:final id, :final host, :final port) => 'ssh:$id:$host:$port',
        MonitorNode(:final id, :final url) => 'mon:$id:$url',
        ProxyNode(:final id, :final type, :final host, :final port) =>
          'proxy:$id:${type.name}:$host:$port',
        TailscaleNode(:final id, :final accountId) => 'ts:$id:$accountId',
        TailcatNode(:final id, :final address, :final derpMapUrl) =>
          'tc:$id:$address:${derpMapUrl ?? ''}',
        CommandNode(:final id, :final command) => 'cmd:$id:$command',
        LocalNode(:final id) => 'local:$id',
      });
      cur = n.via;
    }
    return parts.join('>');
  }

  /// Builds a [RoutePlanner] against the merged draft + store topology.
  RoutePlanner buildPlanner({
    required String serverId,
    required RoutePlanner basePlanner,
    Map<String, Set<String>>? tailscalePeersByAccountId,
  }) {
    final merged = mergedMaps(
      serverId: serverId,
      storeNodes: basePlanner.nodesById,
      storeCreds: basePlanner.credentialsById,
    );
    final pendingVias = Map<String, String>.from(basePlanner.pendingNodeVias);
    for (final entry in ownedNodes.entries) {
      if (entry.value.via != null ||
          clearedPendingViaNodeIds.contains(entry.key)) {
        pendingVias.remove(entry.key);
      }
    }
    return RoutePlanner(
      nodesById: merged.nodesById,
      credentialsById: merged.credsById,
      tailscaleAccountsById: basePlanner.tailscaleAccountsById,
      heldNodeIds: basePlanner.heldNodeIds,
      heldCredentialIds: basePlanner.heldCredentialIds,
      heldTailscaleAccountIds: basePlanner.heldTailscaleAccountIds,
      pendingNodeVias: pendingVias,
      pendingNodeCreds: basePlanner.pendingNodeCreds,
      tailscalePeersByAccountId: tailscalePeersByAccountId,
    );
  }

  /// Returns only owned objects still reachable from [routes], pruning stale
  /// draft nodes/credentials before validation and persistence.
  RouteDraftState pruned(Map<String, Node> storeNodes) {
    final reachableNodes = <String>{};
    final reachableCreds = <String>{};

    void walk(String nodeId) {
      if (!reachableNodes.add(nodeId)) return;
      final n =
          ownedNodes[nodeId] ??
          pendingTailscaleNodes[nodeId] ??
          storeNodes[nodeId];
      if (n == null) return;
      if (n.credentialId case final cid?) reachableCreds.add(cid);
      if (n.via case final viaId?) walk(viaId);
    }

    for (final r in routes) {
      walk(r.nodeId);
    }
    return copyWith(
      ownedNodes: {
        for (final e in ownedNodes.entries)
          if (reachableNodes.contains(e.key)) e.key: e.value,
      },
      ownedCredentials: {
        for (final e in ownedCredentials.entries)
          if (reachableCreds.contains(e.key)) e.key: e.value,
      },
      pendingTailscaleNodes: {
        for (final e in pendingTailscaleNodes.entries)
          if (reachableNodes.contains(e.key)) e.key: e.value,
      },
      clearedPendingViaNodeIds: {
        for (final id in clearedPendingViaNodeIds)
          if (reachableNodes.contains(id)) id,
      },
    );
  }

  /// Whether at least one enabled route is a direct `SshNode` (`via == null`),
  /// which is required for Mosh.
  bool hasDirectSshRoute(Map<String, Node> allNodes) {
    for (final r in routes) {
      if (!r.enabled) continue;
      final n = ownedNodes[r.nodeId] ?? allNodes[r.nodeId];
      if (n is SshNode && n.via == null) return true;
    }
    return false;
  }

  /// First enabled SSH route's credential.
  ///
  /// When [includeDisabled] is true, falls back to the first disabled SSH
  /// route's credential if no enabled SSH route exists (for PVE password / user
  /// defaults on Monitor-only servers with a parked SSH route).
  rc.SshCredential? primarySshCredential({
    required Map<String, Node> allNodes,
    required Map<String, rc.Credential> allCreds,
    bool includeDisabled = false,
  }) {
    rc.SshCredential? firstDisabled;
    for (final r in routes) {
      if (!r.enabled && (!includeDisabled || firstDisabled != null)) continue;
      final n = ownedNodes[r.nodeId] ?? allNodes[r.nodeId];
      if (n is SshNode) {
        final c = ownedCredentials[n.credentialId] ?? allCreds[n.credentialId];
        if (c is rc.SshCredential) {
          if (r.enabled) return c;
          firstDisabled ??= c;
        }
      }
    }
    return firstDisabled;
  }

  /// All distinct `TailscaleAccount` IDs referenced anywhere in [routes].
  Set<String> referencedTailscaleAccountIds(Map<String, Node> allNodes) {
    final ids = <String>{};
    final seen = <String>{};
    void walk(String nodeId) {
      if (!seen.add(nodeId)) return;
      final n = ownedNodes[nodeId] ?? allNodes[nodeId];
      if (n == null) return;
      if (n is TailscaleNode) ids.add(n.accountId);
      if (n.via case final viaId?) walk(viaId);
    }

    for (final r in routes) {
      walk(r.nodeId);
    }
    return ids;
  }

  /// Default server display name when the user leaves the Name field blank.
  String defaultServerName({
    required Map<String, Node> allNodes,
    required String localHostname,
  }) {
    for (final r in routes) {
      if (!r.enabled) continue;
      final n = ownedNodes[r.nodeId] ?? allNodes[r.nodeId];
      switch (n) {
        case LocalNode():
          return localHostname;
        case SshNode(:final host):
          if (host.trim().isNotEmpty) return host.trim();
        case MonitorNode(:final url):
          if (url.host.isNotEmpty) return url.host;
        default:
          break;
      }
    }
    return '';
  }

  /// Builds a concise hop-chain summary (`via A → B`) for one route row.
  static String? hopChainSummary(
    Node destination, {
    required Map<String, Node> allNodes,
    required Map<String, rc.Credential> allCreds,
    required Map<String, TailscaleAccount> tsAccounts,
    required Map<String, Spi> serversById,
  }) {
    final hops = <String>[];
    final seen = <String>{destination.id};
    var nextId = destination.via;
    while (nextId != null && seen.add(nextId)) {
      final hop = allNodes[nextId];
      if (hop == null) {
        hops.add('?$nextId');
        break;
      }
      hops.add(
        describeNode(
          hop,
          allCreds: allCreds,
          tsAccounts: tsAccounts,
          serversById: serversById,
        ),
      );
      nextId = hop.via;
    }
    return hops.isEmpty ? null : hops.join(' → ');
  }

  static String describeNode(
    Node node, {
    required Map<String, rc.Credential> allCreds,
    required Map<String, TailscaleAccount> tsAccounts,
    required Map<String, Spi> serversById,
  }) {
    if (node.name case final name? when name.trim().isNotEmpty) return name;
    final ownerName = node.ownerServerId == null
        ? null
        : serversById[node.ownerServerId]?.name;
    final sshUser = switch (node.credentialId) {
      final cid? => switch (allCreds[cid]) {
        rc.SshCredential(:final user) => user,
        _ => null,
      },
      null => null,
    };
    final tsName = switch (node) {
      TailscaleNode(:final accountId) => tsAccounts[accountId]?.name,
      _ => null,
    };
    final label = node.derivedLabel(
      sshUser: sshUser,
      tailscaleAccountName: tsName,
    );
    if (ownerName != null && ownerName.isNotEmpty) {
      return '$ownerName ($label)';
    }
    return label;
  }

  /// Generates a fresh opaque ID for a new owned node or credential.
  static String newId() => ShortId.generate();
}
