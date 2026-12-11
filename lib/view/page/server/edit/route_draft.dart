import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/core/route/route_planner.dart';
import 'package:server_box/data/model/route/credential.dart' as rc;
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
  }) {
    if (spi.routes.isEmpty && spi.hasLegacyConnectionFields) {
      return _fromLegacyInMemory(spi);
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

  static RouteDraftState _fromLegacyInMemory(Spi spi) {
    final ownedNodes = <String, Node>{};
    final ownedCreds = <String, rc.Credential>{};
    final routes = <ServerRoute>[];

    if (spi.local) {
      final lid = newId();
      ownedNodes[lid] = LocalNode(id: lid, ownerServerId: spi.id);
      routes.add(ServerRoute(nodeId: lid, enabled: true));
    }

    ServerRoute? sshRoute;
    if (spi.ssh case final ssh?) {
      final cid = newId();
      final nid = newId();
      ownedCreds[cid] = rc.SshCredential(
        id: cid,
        ownerServerId: spi.id,
        user: ssh.user,
        pwd: ssh.pwd,
        keyIds: ssh.resolvedKeyIds,
        identityFiles: ssh.resolvedIdentityFiles,
        identityAgent: ssh.identityAgent,
        forwardAgent: ssh.forwardAgent,
      );
      String? viaId;
      if (ssh.tailcatAddress case final addr? when addr.trim().isNotEmpty) {
        final tcId = newId();
        ownedNodes[tcId] = TailcatNode(
          id: tcId,
          ownerServerId: spi.id,
          address: addr.trim(),
          derpMapUrl: ssh.tailcatDerpMapUrl?.trim().selfNotEmptyOrNull,
        );
        viaId = tcId;
      } else if (ssh.proxyCommand case final cmd? when cmd.trim().isNotEmpty) {
        final cmdId = newId();
        ownedNodes[cmdId] = CommandNode(
          id: cmdId,
          ownerServerId: spi.id,
          command: cmd.trim(),
        );
        viaId = cmdId;
      } else if (ssh.proxyId case final pid? when pid.trim().isNotEmpty) {
        viaId = pid.trim();
      }
      final host = viaId != null && ownedNodes[viaId] is TailcatNode
          ? legacy.SshCredential.tailcatDisplayHost
          : ssh.ip;
      ownedNodes[nid] = SshNode(
        id: nid,
        ownerServerId: spi.id,
        host: host,
        port: ssh.port,
        credentialId: cid,
        via: viaId,
        legacyAlgorithms: ssh.allowLegacyAlgorithms,
        controlPath: ssh.controlPath,
      );
      sshRoute = ServerRoute(
        nodeId: nid,
        enabled: !spi.local && spi.sshEnabled,
      );
    }

    ServerRoute? monitorRoute;
    if (spi.monitorHttp case final mon?) {
      final uri = Uri.tryParse(mon.addr.trim());
      if (uri != null && uri.host.isNotEmpty) {
        final cid = newId();
        final nid = newId();
        ownedCreds[cid] = rc.MonitorCredential(
          id: cid,
          ownerServerId: spi.id,
          pwd: mon.pwd,
        );
        ownedNodes[nid] = MonitorNode(
          id: nid,
          ownerServerId: spi.id,
          url: uri,
          credentialId: cid,
          certSha256: mon.certSha256,
          allowInsecure: mon.allowInsecure,
        );
        monitorRoute = ServerRoute(
          nodeId: nid,
          enabled: !spi.local && spi.monitorEnabled,
        );
      }
    }

    final preferMonitor = spi.preferredTransport == ServerTransport.monitorHttp;
    if (preferMonitor) {
      if (monitorRoute != null) routes.add(monitorRoute);
      if (sshRoute != null) routes.add(sshRoute);
    } else {
      if (sshRoute != null) routes.add(sshRoute);
      if (monitorRoute != null) routes.add(monitorRoute);
    }

    return RouteDraftState(
      routes: routes,
      ownedNodes: ownedNodes,
      ownedCredentials: ownedCreds,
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
          // once, nor multiple identity files, without dropping one on save.
          if (cred.keyIds.isNotEmpty && cred.identityFiles.isNotEmpty) {
            return false;
          }
          if (cred.identityFiles.length > 1) return false;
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
    for (final e in pendingTailscaleNodes.entries) {
      nodes.putIfAbsent(e.key, () => e.value);
    }
    nodes.addAll(ownedNodes);
    final creds = Map<String, rc.Credential>.from(storeCreds)
      ..removeWhere((_, c) => c.ownerServerId == serverId)
      ..addAll(ownedCredentials);
    return (nodesById: nodes, credsById: creds);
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

  /// First enabled SSH route's credential (for PVE password / user defaults).
  rc.SshCredential? primarySshCredential({
    required Map<String, Node> allNodes,
    required Map<String, rc.Credential> allCreds,
  }) {
    for (final r in routes) {
      if (!r.enabled) continue;
      final n = ownedNodes[r.nodeId] ?? allNodes[r.nodeId];
      if (n is SshNode) {
        final c = ownedCredentials[n.credentialId] ?? allCreds[n.credentialId];
        if (c is rc.SshCredential) return c;
      }
    }
    return null;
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
