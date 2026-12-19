import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui';

import 'package:server_box/data/model/route/credential.dart' as rc;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/server_route.dart';

/// Deterministic left-to-right DAG layout for the server route topology canvas
/// (`This device` -> deduplicated hops -> ordered/converged destinations)
/// (#2107, #2155, #2156).
///
/// Pure Dart + `dart:ui` geometry so layout, destination convergence,
/// cross-column edge bypass lanes, cycle handling, and device-only attachment
/// rules can be unit-tested directly.
final class RouteCanvasLayout {
  const RouteCanvasLayout({
    required this.vertices,
    required this.edges,
    required this.size,
  });

  static const String deviceNodeId = '__this_device__';

  static const double deviceWidth = 132;
  static const double deviceHeight = 56;
  static const double nodeWidth = 212;
  static const double nodeHeight = 76;
  static const double columnGap = 68;
  static const double rowGap = 20;
  static const double waypointHeight = 16;
  static const double waypointRowGap = 12;
  static const double padding = 28;
  static const double arrowTipInset = 5;

  final List<RouteCanvasVertex> vertices;
  final List<RouteCanvasEdge> edges;
  final Size size;

  /// Looks up a vertex by its canonical [id] or any converged member node ID.
  RouteCanvasVertex? vertexOf(String id) {
    for (final v in vertices) {
      if (v.id == id) return v;
    }
    for (final v in vertices) {
      if (v.memberNodeIds.contains(id)) return v;
    }
    return null;
  }

  /// Builds the drawable [Path] for [edge] stopping just before the arrowhead.
  ///
  /// Adjacent-column edges use a single horizontal cubic Bezier. Cross-column
  /// edges route through horizontal bypass lanes (`edge.waypoints`, paired as
  /// `(colLeft, laneY), (colRight, laneY)` per skipped column) so curves stay
  /// strictly inside inter-column gaps and straight segments traverse reserved
  /// unobstructed lanes.
  static Path buildEdgePath(RouteCanvasEdge edge) {
    final start = edge.start;
    final end = edge.end;
    final endTip = Offset(end.dx - arrowTipInset, end.dy);
    final path = Path()..moveTo(start.dx, start.dy);

    if (edge.waypoints.isEmpty) {
      final dx = math.max(24.0, (endTip.dx - start.dx).abs() * 0.48);
      path.cubicTo(
        start.dx + dx,
        start.dy,
        endTip.dx - dx,
        endTip.dy,
        endTip.dx,
        endTip.dy,
      );
      return path;
    }

    var prev = start;
    // Waypoints are emitted in (laneEntry, laneExit) pairs for each skipped
    // intermediate column.
    for (var i = 0; i < edge.waypoints.length; i += 2) {
      final entry = edge.waypoints[i];
      final exit = i + 1 < edge.waypoints.length ? edge.waypoints[i + 1] : entry;
      final gapDx = math.max(16.0, (entry.dx - prev.dx).abs() * 0.48);
      path.cubicTo(
        prev.dx + gapDx,
        prev.dy,
        entry.dx - gapDx,
        entry.dy,
        entry.dx,
        entry.dy,
      );
      if (exit != entry) {
        path.lineTo(exit.dx, exit.dy);
      }
      prev = exit;
    }

    final finalDx = math.max(16.0, (endTip.dx - prev.dx).abs() * 0.48);
    path.cubicTo(
      prev.dx + finalDx,
      prev.dy,
      endTip.dx - finalDx,
      endTip.dy,
      endTip.dx,
      endTip.dy,
    );
    return path;
  }

  /// Computes the anchor center and horizontal gap bounds for a route priority
  /// badge rendered on the final inter-column segment of [edge] (#2156).
  static ({Offset center, double minX, double maxX}) edgeBadgeAnchor(
    RouteCanvasEdge edge,
  ) {
    final segStart = edge.waypoints.isNotEmpty
        ? edge.waypoints.last
        : edge.start;
    final endTip = Offset(edge.end.dx - arrowTipInset, edge.end.dy);
    final segDx = math.max(16.0, (endTip.dx - segStart.dx).abs() * 0.48);
    const t = 0.45;
    const u = 1 - t;
    const tt = t * t;
    const uu = u * u;
    const uuu = uu * u;
    const ttt = tt * t;
    final p1 = Offset(segStart.dx + segDx, segStart.dy);
    final p2 = Offset(endTip.dx - segDx, endTip.dy);
    final center = Offset(
      uuu * segStart.dx + 3 * uu * t * p1.dx + 3 * u * tt * p2.dx + ttt * endTip.dx,
      uuu * segStart.dy + 3 * uu * t * p1.dy + 3 * u * tt * p2.dy + ttt * endTip.dy,
    );
    return (
      center: center,
      minX: segStart.dx + 4,
      maxX: endTip.dx - 11,
    );
  }

  /// Whether [node] is a device-local transport that may only attach directly
  /// to "This device" (never downstream of another server or hop) (#2107 UI).
  static bool isDeviceOnlyNode(Node? node) =>
      node is TailscaleNode ||
      node is TailcatNode ||
      node is CommandNode ||
      node is CloudflareNode;

  /// Whether a hop node of [hopKind] can carry a destination of [destKind].
  static bool canHopCarry(NodeKind hopKind, NodeKind destKind) =>
      switch (hopKind) {
        NodeKind.local => false,
        NodeKind.tailcat ||
        NodeKind.command ||
        NodeKind.cloudflare => destKind == NodeKind.ssh,
        NodeKind.ssh ||
        NodeKind.monitor ||
        NodeKind.proxy ||
        NodeKind.tailscale =>
          destKind == NodeKind.ssh || destKind == NodeKind.monitor,
      };

  /// Formats 0-based route indices into a compact priority badge (`#1`,
  /// `#1–#4` for contiguous ranges, or `#1,#3`).
  static String? formatRouteBadge(List<int> indices) {
    if (indices.isEmpty) return null;
    if (indices.length == 1) return '#${indices.first + 1}';
    var contiguous = true;
    for (var i = 1; i < indices.length; i++) {
      if (indices[i] != indices[i - 1] + 1) {
        contiguous = false;
        break;
      }
    }
    if (contiguous) {
      return '#${indices.first + 1}–#${indices.last + 1}';
    }
    return indices.map((i) => '#${i + 1}').join(',');
  }

  static String _normalizeHost(String raw) {
    final trimmed = raw.trim();
    if (trimmed.startsWith('[') && trimmed.endsWith(']') && trimmed.length > 2) {
      return trimmed.substring(1, trimmed.length - 1).toLowerCase();
    }
    return trimmed.toLowerCase();
  }

  static String _credentialGroupKey(
    String? credentialId, {
    required String serverId,
    required Map<String, rc.Credential> credsById,
  }) {
    if (credentialId == null) return 'none';
    final cred = credsById[credentialId];
    if (cred == null || !cred.isOwned || cred.ownerServerId != serverId) {
      return 'id:$credentialId';
    }
    return switch (cred) {
      rc.SshCredential c =>
        'ssh-cred:${jsonEncode([c.user, c.pwd ?? '', c.keyIds, c.identityFiles, c.identityAgent ?? '', c.forwardAgent])}',
      rc.MonitorCredential c => 'mon-cred:${jsonEncode([c.pwd ?? ''])}',
      _ => 'id:$credentialId',
    };
  }

  /// Computes a canonical endpoint identity key for visually converging
  /// identical owned pure destination nodes onto a single canvas card (#2156).
  static String _endpointGroupKey(
    Node node, {
    required String serverId,
    required Map<String, Node> nodesById,
    required Map<String, rc.Credential> credsById,
  }) =>
      switch (node) {
        SshNode n => () {
          final host = _normalizeHost(n.host);
          final viaNode = n.via == null ? null : nodesById[n.via];
          final addrKey =
              host == TailcatNode.displayHost && viaNode is TailcatNode
              ? 'tailcat:${viaNode.address.trim()}:${n.port}|${viaNode.derpMapUrl?.trim() ?? ''}'
              : 'tcp:$host:${n.port}';
          final credKey = _credentialGroupKey(
            n.credentialId,
            serverId: serverId,
            credsById: credsById,
          );
          final controlPath = n.controlPath?.trim() ?? '';
          final alias = n.normalizedAlias ?? '';
          return 'ssh|$addrKey|$credKey|${n.legacyAlgorithms}|${jsonEncode([controlPath, alias])}';
        }(),
        MonitorNode n =>
          'monitor|${n.url.scheme.toLowerCase()}://'
              '${n.url.userInfo.isEmpty ? '' : '${n.url.userInfo}@'}'
              '${n.url.host.toLowerCase()}:${n.url.port}${n.url.path}'
              '${n.url.hasQuery ? '?${n.url.query}' : ''}|'
              '${_credentialGroupKey(n.credentialId, serverId: serverId, credsById: credsById)}|'
              '${n.allowInsecure}|${n.certSha256?.trim().toLowerCase() ?? ''}',
        LocalNode _ => 'local',
        _ => 'node:${node.id}',
      };

  /// Computes the deduplicated topology graph and positions for [routes].
  factory RouteCanvasLayout.compute({
    required String serverId,
    required List<ServerRoute> routes,
    required Map<String, Node> nodesById,
    Map<String, rc.Credential> credsById = const {},
    Map<String, String> pendingNodeVias = const {},
    Map<String, String> pendingNodeCreds = const {},
  }) {
    final rawDestRouteIndices = <String, List<int>>{};
    final rawTraversedByNode = <String, Set<int>>{};
    final rawEnabledByNode = <String, bool>{};
    final rawPendingByNode = <String, bool>{};
    final rawMissingByNode = <String, bool>{};
    final rawCycleNodes = <String>{};
    final rawCyclicChainNodes = <String>{};
    final rawEdges = <_RawEdge>[];

    void touchRaw(String id, int routeIdx, bool routeEnabled) {
      (rawTraversedByNode[id] ??= <int>{}).add(routeIdx);
      if (routeEnabled) {
        rawEnabledByNode[id] = true;
      } else {
        rawEnabledByNode.putIfAbsent(id, () => false);
      }
    }

    // Pass 1: Walk every route chain to discover raw topology, hops, cycles,
    // missing nodes, and pending references.
    rawEnabledByNode[deviceNodeId] = routes.any((r) => r.enabled);
    rawTraversedByNode[deviceNodeId] = {
      for (var i = 0; i < routes.length; i++) i,
    };

    for (var i = 0; i < routes.length; i++) {
      final route = routes[i];
      (rawDestRouteIndices[route.nodeId] ??= <int>[]).add(i);

      final walkVisited = <String>{};
      final walkPath = <String>[];
      String? curId = route.nodeId;
      while (curId != null) {
        if (!walkVisited.add(curId)) {
          rawCyclicChainNodes.addAll(walkPath);
          final startIdx = walkPath.indexOf(curId);
          if (startIdx >= 0) {
            rawCycleNodes.addAll(walkPath.sublist(startIdx));
          } else {
            rawCycleNodes.add(curId);
          }
          break;
        }
        walkPath.add(curId);
        touchRaw(curId, i, route.enabled);
        final node = nodesById[curId];
        if (node == null) {
          rawMissingByNode[curId] = true;
          rawEdges.add(
            _RawEdge(
              fromId: deviceNodeId,
              toId: curId,
              routeIdx: i,
              routeEnabled: route.enabled,
              isPending: true,
              isCycle: false,
            ),
          );
          break;
        }
        if (node.kind.credentialOptional &&
            node.credentialId == null &&
            pendingNodeCreds.containsKey(node.id)) {
          rawPendingByNode[curId] = true;
        }

        final explicitVia = node.via;
        final pendingVia = explicitVia == null ? pendingNodeVias[curId] : null;
        final parentId = explicitVia ?? pendingVia;

        if (parentId == null) {
          rawEdges.add(
            _RawEdge(
              fromId: deviceNodeId,
              toId: curId,
              routeIdx: i,
              routeEnabled: route.enabled,
              isPending: false,
              isCycle: false,
            ),
          );
          break;
        }

        if (walkVisited.contains(parentId)) {
          rawCyclicChainNodes.addAll(walkPath);
          final startIdx = walkPath.indexOf(parentId);
          if (startIdx >= 0) {
            rawCycleNodes.addAll(walkPath.sublist(startIdx));
          } else {
            rawCycleNodes
              ..add(curId)
              ..add(parentId);
          }
          rawEdges.add(
            _RawEdge(
              fromId: parentId,
              toId: curId,
              routeIdx: i,
              routeEnabled: route.enabled,
              isPending: false,
              isCycle: true,
            ),
          );
          break;
        }

        final parentMissing = !nodesById.containsKey(parentId);
        final isPendingLink = pendingVia != null;
        if (isPendingLink) {
          rawPendingByNode[parentId] = true;
        }
        rawEdges.add(
          _RawEdge(
            fromId: parentId,
            toId: curId,
            routeIdx: i,
            routeEnabled: route.enabled,
            isPending: isPendingLink || parentMissing,
            isCycle: false,
          ),
        );
        if (parentMissing) {
          touchRaw(parentId, i, route.enabled);
          rawMissingByNode[parentId] = true;
          rawEdges.add(
            _RawEdge(
              fromId: deviceNodeId,
              toId: parentId,
              routeIdx: i,
              routeEnabled: route.enabled,
              isPending: true,
              isCycle: false,
            ),
          );
          break;
        }
        curId = parentId;
      }
    }

    // Identify raw hops (nodes with any non-cycle outgoing child).
    final rawHopIds = <String>{
      for (final e in rawEdges)
        if (!e.isCycle && e.fromId != deviceNodeId) e.fromId,
    };

    // Pass 2 (#2156): Visually converge owned pure destinations that share the
    // same protocol, address, and credential onto a single canvas card while
    // keeping shared/foreign nodes, hops, missing/pending, and cyclic nodes
    // independent.
    bool isConvergeablePureDest(String id) {
      if (!rawDestRouteIndices.containsKey(id)) return false;
      if (rawHopIds.contains(id)) return false;
      if (rawMissingByNode[id] == true || rawPendingByNode[id] == true) {
        return false;
      }
      if (rawCycleNodes.contains(id) || rawCyclicChainNodes.contains(id)) {
        return false;
      }
      final node = nodesById[id];
      if (node == null) return false;
      if (node.isShared || node.ownerServerId != serverId) return false;
      if (node.via == null && pendingNodeVias.containsKey(id)) return false;
      return true;
    }

    final canonicalByEndpointKey = <String, String>{};
    final canonicalOf = <String, String>{};
    final membersOf = <String, List<String>>{};

    for (final route in routes) {
      final id = route.nodeId;
      if (canonicalOf.containsKey(id)) continue;
      if (!isConvergeablePureDest(id)) {
        canonicalOf[id] = id;
        membersOf.putIfAbsent(id, () => <String>[]).add(id);
        continue;
      }
      final key = _endpointGroupKey(
        nodesById[id]!,
        serverId: serverId,
        nodesById: nodesById,
        credsById: credsById,
      );
      final canonical = canonicalByEndpointKey.putIfAbsent(key, () => id);
      canonicalOf[id] = canonical;
      final members = membersOf.putIfAbsent(canonical, () => <String>[]);
      if (!members.contains(id)) members.add(id);
    }

    String mapId(String id) => canonicalOf[id] ?? id;

    // Remap metadata and deduplicate directed edges using canonical vertex IDs.
    final destRouteIndices = <String, List<int>>{};
    for (var i = 0; i < routes.length; i++) {
      final cid = mapId(routes[i].nodeId);
      (destRouteIndices[cid] ??= <int>[]).add(i);
    }

    final traversedRoutesByNode = <String, Set<int>>{};
    final enabledByNode = <String, bool>{};
    final pendingByNode = <String, bool>{};
    final missingByNode = <String, bool>{};
    final cycleNodes = <String>{};
    final cyclicChainNodes = <String>{};

    for (final entry in rawTraversedByNode.entries) {
      final cid = mapId(entry.key);
      (traversedRoutesByNode[cid] ??= <int>{}).addAll(entry.value);
      if (rawEnabledByNode[entry.key] == true) {
        enabledByNode[cid] = true;
      } else {
        enabledByNode.putIfAbsent(cid, () => false);
      }
      if (rawPendingByNode[entry.key] == true) pendingByNode[cid] = true;
      if (rawMissingByNode[entry.key] == true) missingByNode[cid] = true;
      if (rawCycleNodes.contains(entry.key)) cycleNodes.add(cid);
      if (rawCyclicChainNodes.contains(entry.key)) cyclicChainNodes.add(cid);
    }

    final edgeData = <(String, String), _EdgeAcc>{};
    for (final re in rawEdges) {
      final from = mapId(re.fromId);
      final to = mapId(re.toId);
      final key = (from, to);
      final acc = edgeData.putIfAbsent(key, () => _EdgeAcc(from, to));
      acc.routeIndices.add(re.routeIdx);
      if (re.routeEnabled) acc.enabled = true;
      if (re.isPending) acc.isPending = true;
      if (re.isCycle) acc.isCycle = true;
    }

    final allNodeIds = <String>{
      for (final id in traversedRoutesByNode.keys)
        if (id != deviceNodeId) id,
    };

    // Pass 3: Assign topological columns (longest path from `deviceNodeId`).
    final colOf = <String, int>{deviceNodeId: 0};
    for (final id in allNodeIds) {
      colOf[id] = 1;
    }
    final nonCycleEdges = [
      for (final e in edgeData.values)
        if (!e.isCycle) e,
    ];
    final outgoing = <String, Set<String>>{};
    for (final e in nonCycleEdges) {
      (outgoing[e.fromId] ??= <String>{}).add(e.toId);
    }
    final maxRelax = allNodeIds.length + 1;
    for (var iter = 0; iter < maxRelax; iter++) {
      var changed = false;
      for (final e in nonCycleEdges) {
        final fromCol = colOf[e.fromId] ?? 0;
        final curTo = colOf[e.toId] ?? 1;
        if (fromCol + 1 > curTo) {
          colOf[e.toId] = fromCol + 1;
          changed = true;
        }
      }
      if (!changed) break;
    }

    // Pure destinations (no outgoing hop children) align in the rightmost
    // column so route priority order reads cleanly top-to-bottom.
    bool isHop(String id) => outgoing[id]?.isNotEmpty ?? false;
    var maxHopCol = 0;
    for (final id in allNodeIds) {
      if (isHop(id)) {
        maxHopCol = math.max(maxHopCol, colOf[id]!);
      }
    }
    final destCol = allNodeIds.isEmpty ? 0 : math.max(1, maxHopCol + 1);
    for (final id in allNodeIds) {
      if (destRouteIndices.containsKey(id) && !isHop(id)) {
        colOf[id] = destCol;
      }
    }

    // Group real vertices by column.
    final maxCol = colOf.values.fold<int>(0, math.max);
    final byCol = <int, List<String>>{
      for (var c = 0; c <= maxCol; c++) c: <String>[],
    };
    byCol[0]!.add(deviceNodeId);
    for (final id in allNodeIds) {
      byCol[colOf[id]!]!.add(id);
    }

    // Pass 4 (#2155): Insert Sugiyama dummy waypoints into every skipped
    // intermediate column for cross-column edges (`toCol - fromCol > 1`) so
    // bypass lanes reserve vertical corridors and never pass behind cards.
    final dummyIds = <String>{};
    final dummyFirstRoute = <String, int>{};
    final edgeDummyIds = <_EdgeAcc, List<String>>{};
    final layoutOutgoing = <String, List<String>>{};
    final layoutIncoming = <String, List<String>>{};

    void linkLayout(String a, String b) {
      (layoutOutgoing[a] ??= <String>[]).add(b);
      (layoutIncoming[b] ??= <String>[]).add(a);
    }

    var wpCounter = 0;
    for (final e in nonCycleEdges) {
      final fromCol = colOf[e.fromId] ?? 0;
      final toCol = colOf[e.toId] ?? 1;
      if (toCol - fromCol <= 1) {
        linkLayout(e.fromId, e.toId);
        continue;
      }
      final firstRoute = e.routeIndices.reduce(math.min);
      final chain = <String>[];
      var prev = e.fromId;
      for (var c = fromCol + 1; c < toCol; c++) {
        final wpId = '__wp_${wpCounter++}_$c';
        dummyIds.add(wpId);
        dummyFirstRoute[wpId] = firstRoute;
        colOf[wpId] = c;
        byCol[c]!.add(wpId);
        chain.add(wpId);
        linkLayout(prev, wpId);
        prev = wpId;
      }
      linkLayout(prev, e.toId);
      edgeDummyIds[e] = chain;
    }

    int firstRouteOf(String id) {
      final dummyR = dummyFirstRoute[id];
      if (dummyR != null) return dummyR;
      final atDest = destRouteIndices[id];
      if (atDest != null && atDest.isNotEmpty) return atDest.first;
      final trav = traversedRoutesByNode[id];
      if (trav == null || trav.isEmpty) return 1 << 20;
      return trav.reduce(math.min);
    }

    // Compute x coordinate per column.
    final colX = <int, double>{};
    var cursorX = padding;
    for (var c = 0; c <= maxCol; c++) {
      colX[c] = cursorX;
      cursorX += (c == 0 ? deviceWidth : nodeWidth) + columnGap;
    }

    double heightOf(String id) {
      if (id == deviceNodeId) return deviceHeight;
      if (dummyIds.contains(id)) return waypointHeight;
      return nodeHeight;
    }

    double widthOf(String id) => id == deviceNodeId ? deviceWidth : nodeWidth;

    double gapBetween(String prevId, String nextId) =>
        dummyIds.contains(prevId) && dummyIds.contains(nextId)
        ? waypointRowGap
        : rowGap;

    // Position columns right-to-left using barycenter of downstream neighbors
    // (including dummy waypoints) so converging and bypass edges avoid
    // crossings and card collisions.
    final centerY = <String, double>{};

    if (maxCol > 0) {
      final rightList = byCol[maxCol]!;
      rightList.sort((a, b) {
        final cmp = firstRouteOf(a).compareTo(firstRouteOf(b));
        return cmp != 0 ? cmp : a.compareTo(b);
      });
      var y = padding;
      for (var idx = 0; idx < rightList.length; idx++) {
        final id = rightList[idx];
        if (idx > 0) y += gapBetween(rightList[idx - 1], id);
        final h = heightOf(id);
        centerY[id] = y + h / 2;
        y += h;
      }

      for (var c = maxCol - 1; c >= 0; c--) {
        final ids = byCol[c]!;
        if (ids.isEmpty) continue;
        final desired = <String, double>{};
        for (final id in ids) {
          final children = layoutOutgoing[id];
          if (children != null && children.isNotEmpty) {
            final ys = [
              for (final ch in children)
                if (centerY.containsKey(ch)) centerY[ch]!,
            ];
            if (ys.isNotEmpty) {
              desired[id] = ys.reduce((a, b) => a + b) / ys.length;
              continue;
            }
          }
          desired[id] = padding + firstRouteOf(id) * (nodeHeight + rowGap);
        }
        ids.sort((a, b) {
          final cmp = desired[a]!.compareTo(desired[b]!);
          if (cmp != 0) return cmp;
          final rCmp = firstRouteOf(a).compareTo(firstRouteOf(b));
          return rCmp != 0 ? rCmp : a.compareTo(b);
        });

        var minTop = padding;
        for (var idx = 0; idx < ids.length; idx++) {
          final id = ids[idx];
          if (idx > 0) {
            minTop += gapBetween(ids[idx - 1], id) - rowGap;
          }
          final h = heightOf(id);
          final top = math.max(minTop, desired[id]! - h / 2);
          centerY[id] = top + h / 2;
          minTop = top + h + rowGap;
        }
      }

      // Left-to-right centering pass for the rightmost column so a converged
      // destination card centers vertically against all incoming routes while
      // preserving priority order and non-overlapping vertical spacing.
      final destIds = byCol[maxCol]!;
      if (destIds.isNotEmpty) {
        final desiredDest = <String, double>{};
        for (final id in destIds) {
          final parents = layoutIncoming[id];
          if (parents != null && parents.isNotEmpty) {
            final ys = [
              for (final p in parents)
                if (centerY.containsKey(p)) centerY[p]!,
            ];
            if (ys.isNotEmpty) {
              desiredDest[id] = ys.reduce((a, b) => a + b) / ys.length;
              continue;
            }
          }
          desiredDest[id] = centerY[id]!;
        }
        var minTop = padding;
        for (var idx = 0; idx < destIds.length; idx++) {
          final id = destIds[idx];
          if (idx > 0) {
            minTop += gapBetween(destIds[idx - 1], id) - rowGap;
          }
          final h = heightOf(id);
          final top = math.max(minTop, desiredDest[id]! - h / 2);
          centerY[id] = top + h / 2;
          minTop = top + h + rowGap;
        }
      }
    } else {
      centerY[deviceNodeId] = padding + deviceHeight / 2;
    }

    // Normalize Y across ALL vertices AND dummy waypoints so nothing clips
    // above `padding` or below `totalHeight`.
    var minY = double.infinity;
    for (final entry in centerY.entries) {
      final h = heightOf(entry.key);
      minY = math.min(minY, entry.value - h / 2);
    }
    final shiftY = minY.isFinite ? (padding - minY) : 0.0;

    final vertices = <RouteCanvasVertex>[];
    final rectById = <String, Rect>{};
    var totalWidth = 0.0;
    var totalHeight = 0.0;

    for (var c = 0; c <= maxCol; c++) {
      for (final id in byCol[c]!) {
        final h = heightOf(id);
        final cy = centerY[id]! + shiftY;
        totalHeight = math.max(totalHeight, cy + h / 2 + padding);

        if (dummyIds.contains(id)) continue;

        final w = widthOf(id);
        final left = colX[c]!;
        final top = cy - h / 2;
        final rect = Rect.fromLTWH(left, top, w, h);
        rectById[id] = rect;
        totalWidth = math.max(totalWidth, rect.right + padding);
        totalHeight = math.max(totalHeight, rect.bottom + padding);

        final node = id == deviceNodeId ? null : nodesById[id];
        final atDest = List<int>.unmodifiable(
          destRouteIndices[id] ?? const <int>[],
        );
        final trav = (traversedRoutesByNode[id]?.toList() ?? <int>[])..sort();
        final members = id == deviceNodeId
            ? const <String>[]
            : List<String>.unmodifiable(membersOf[id] ?? <String>[id]);
        vertices.add(
          RouteCanvasVertex(
            id: id,
            serverId: serverId,
            column: c,
            rect: rect,
            node: node,
            memberNodeIds: members,
            isDeviceAnchor: id == deviceNodeId,
            isHop: isHop(id),
            routeIndicesAtDestination: atDest,
            traversedRouteIndices: List<int>.unmodifiable(trav),
            enabled: enabledByNode[id] ?? false,
            isMissing: missingByNode[id] ?? false,
            isPending: pendingByNode[id] ?? false,
            hasCycle: cycleNodes.contains(id),
            inCyclicChain: cyclicChainNodes.contains(id),
          ),
        );
      }
    }

    // Build concrete waypoints and distributed arrival ports per destination
    // when multiple non-cycle edges converge onto the same card.
    final waypointsByEdge = <_EdgeAcc, List<Offset>>{};
    for (final acc in edgeData.values) {
      final chain = edgeDummyIds[acc];
      if (chain == null || chain.isEmpty) {
        waypointsByEdge[acc] = const <Offset>[];
        continue;
      }
      final pts = <Offset>[];
      for (final wpId in chain) {
        final col = colOf[wpId]!;
        final laneY = centerY[wpId]! + shiftY;
        final left = colX[col]!;
        pts
          ..add(Offset(left, laneY))
          ..add(Offset(left + nodeWidth, laneY));
      }
      waypointsByEdge[acc] = List<Offset>.unmodifiable(pts);
    }

    // Group non-cycle incoming edges per target vertex so multiple converging
    // edges spread cleanly down the card's left edge without overlapping.
    final incomingByTo = <String, List<_EdgeAcc>>{};
    for (final acc in edgeData.values) {
      if (acc.isCycle) continue;
      (incomingByTo[acc.toId] ??= <_EdgeAcc>[]).add(acc);
    }
    final endPortByEdge = <_EdgeAcc, Offset>{};
    for (final entry in incomingByTo.entries) {
      final toRect = rectById[entry.key];
      if (toRect == null) continue;
      final list = entry.value;
      if (list.length == 1) {
        endPortByEdge[list.single] = toRect.centerLeft;
        continue;
      }
      double approachY(_EdgeAcc acc) {
        final wps = waypointsByEdge[acc]!;
        if (wps.isNotEmpty) return wps.last.dy;
        return rectById[acc.fromId]?.center.dy ?? toRect.center.dy;
      }

      list.sort((a, b) {
        final cmp = approachY(a).compareTo(approachY(b));
        if (cmp != 0) return cmp;
        final rA = a.routeIndices.reduce(math.min);
        final rB = b.routeIndices.reduce(math.min);
        return rA.compareTo(rB);
      });
      const portInset = 14.0;
      final minPortY = toRect.top + portInset;
      final maxPortY = toRect.bottom - portInset;
      final span = math.max(0.0, maxPortY - minPortY);
      for (var i = 0; i < list.length; i++) {
        final y = minPortY + span * i / (list.length - 1);
        endPortByEdge[list[i]] = Offset(toRect.left, y);
      }
    }

    final edges = <RouteCanvasEdge>[];
    for (final acc in edgeData.values) {
      final fromRect = rectById[acc.fromId];
      final toRect = rectById[acc.toId];
      if (fromRect == null || toRect == null) continue;
      edges.add(
        RouteCanvasEdge(
          fromId: acc.fromId,
          toId: acc.toId,
          routeIndices: List<int>.unmodifiable(acc.routeIndices.toList()..sort()),
          enabled: acc.enabled,
          isPending: acc.isPending,
          isCycle: acc.isCycle,
          start: fromRect.centerRight,
          end: endPortByEdge[acc] ?? toRect.centerLeft,
          waypoints: waypointsByEdge[acc] ?? const <Offset>[],
        ),
      );
    }

    return RouteCanvasLayout(
      vertices: List<RouteCanvasVertex>.unmodifiable(vertices),
      edges: List<RouteCanvasEdge>.unmodifiable(edges),
      size: Size(
        math.max(totalWidth, deviceWidth + padding * 2),
        math.max(totalHeight, deviceHeight + padding * 2),
      ),
    );
  }
}

final class RouteCanvasVertex {
  const RouteCanvasVertex({
    required this.id,
    required this.serverId,
    required this.column,
    required this.rect,
    required this.node,
    this.memberNodeIds = const [],
    required this.isDeviceAnchor,
    required this.isHop,
    required this.routeIndicesAtDestination,
    required this.traversedRouteIndices,
    required this.enabled,
    required this.isMissing,
    required this.isPending,
    required this.hasCycle,
    this.inCyclicChain = false,
  });

  final String id;
  final String serverId;
  final int column;
  final Rect rect;
  final Node? node;

  /// All underlying `Node.id`s represented by this card (single element for
  /// regular cards; multiple when identical pure destinations converge).
  final List<String> memberNodeIds;
  final bool isDeviceAnchor;
  final bool isHop;

  /// Route indices (`0`-based) whose destination maps to this vertex.
  final List<int> routeIndicesAtDestination;

  /// All route indices (`0`-based) whose chain passes through this vertex.
  final List<int> traversedRouteIndices;

  final bool enabled;
  final bool isMissing;
  final bool isPending;
  final bool hasCycle;

  /// True for vertices on a cycle and lead-in vertices whose upstream `via`
  /// enters a cycle; prevents spawning new downstream routes onto broken loops.
  final bool inCyclicChain;

  bool get isDestination => routeIndicesAtDestination.isNotEmpty;
  bool get isConverged => memberNodeIds.length > 1;
  bool get isShared => node?.isShared ?? false;
  bool get isDeviceOnly => RouteCanvasLayout.isDeviceOnlyNode(node);

  /// Whether this vertex can be used as an upstream `via` hop for a new route
  /// owned by [serverId] (respecting `RoutePlanner` ownership rules: another
  /// server's private non-SSH/Monitor hops cannot be referenced directly).
  ///
  /// Converged destination cards represent multiple distinct `via` chains, so
  /// spawning a downstream hop directly from them would be ambiguous.
  bool get canSpawnDownstreamRoute {
    if (isDeviceAnchor) return true;
    if (isConverged) return false;
    if (isMissing || isPending || hasCycle || inCyclicChain) return false;
    final n = node;
    if (n == null || n is LocalNode) return false;
    if (n.isShared || n.ownerServerId == serverId) return true;
    return n is SshNode || n is MonitorNode;
  }

  /// Whether this vertex's own upstream `via` can be rewired on the canvas
  /// (must be owned by [serverId] and not a device-local node).
  bool get canRewireVia {
    if (isDeviceAnchor || isMissing || isPending) return false;
    final n = node;
    if (n == null || n.isShared || n.ownerServerId != serverId) return false;
    return n is SshNode || n is MonitorNode || n is ProxyNode;
  }
}

final class RouteCanvasEdge {
  const RouteCanvasEdge({
    required this.fromId,
    required this.toId,
    required this.routeIndices,
    required this.enabled,
    required this.isPending,
    required this.isCycle,
    required this.start,
    required this.end,
    this.waypoints = const [],
  });

  final String fromId;
  final String toId;
  final List<int> routeIndices;
  final bool enabled;
  final bool isPending;
  final bool isCycle;
  final Offset start;
  final Offset end;

  /// Pairs of `(colLeft, laneY), (colRight, laneY)` for each skipped column.
  final List<Offset> waypoints;
}

final class _RawEdge {
  const _RawEdge({
    required this.fromId,
    required this.toId,
    required this.routeIdx,
    required this.routeEnabled,
    required this.isPending,
    required this.isCycle,
  });

  final String fromId;
  final String toId;
  final int routeIdx;
  final bool routeEnabled;
  final bool isPending;
  final bool isCycle;
}

final class _EdgeAcc {
  _EdgeAcc(this.fromId, this.toId);
  final String fromId;
  final String toId;
  final Set<int> routeIndices = <int>{};
  bool enabled = false;
  bool isPending = false;
  bool isCycle = false;
}
