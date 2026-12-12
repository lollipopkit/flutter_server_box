import 'dart:math' as math;
import 'dart:ui';

import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/server_route.dart';

/// Deterministic left-to-right DAG layout for the server route topology canvas
/// (`This device` -> deduplicated hops -> ordered destinations) (#2107 PR 6).
///
/// Pure Dart + `dart:ui` geometry so layout, convergence, cycle handling, and
/// device-only attachment rules can be unit-tested directly.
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
  static const double padding = 28;

  final List<RouteCanvasVertex> vertices;
  final List<RouteCanvasEdge> edges;
  final Size size;

  RouteCanvasVertex? vertexOf(String id) {
    for (final v in vertices) {
      if (v.id == id) return v;
    }
    return null;
  }

  /// Whether [node] is a device-local transport that may only attach directly
  /// to "This device" (never downstream of another server or hop) (#2107 UI).
  static bool isDeviceOnlyNode(Node? node) =>
      node is TailscaleNode || node is TailcatNode || node is CommandNode;

  /// Whether a hop node of [hopKind] can carry a destination of [destKind].
  static bool canHopCarry(NodeKind hopKind, NodeKind destKind) =>
      switch (hopKind) {
        NodeKind.local => false,
        NodeKind.tailcat || NodeKind.command => destKind == NodeKind.ssh,
        NodeKind.ssh ||
        NodeKind.monitor ||
        NodeKind.proxy ||
        NodeKind.tailscale =>
          destKind == NodeKind.ssh || destKind == NodeKind.monitor,
      };

  /// Computes the deduplicated topology graph and positions for [routes].
  factory RouteCanvasLayout.compute({
    required String serverId,
    required List<ServerRoute> routes,
    required Map<String, Node> nodesById,
    Map<String, String> pendingNodeVias = const {},
    Map<String, String> pendingNodeCreds = const {},
  }) {
    final destRouteIndices = <String, List<int>>{};
    final traversedRoutesByNode = <String, Set<int>>{};
    final enabledByNode = <String, bool>{};
    final pendingByNode = <String, bool>{};
    final missingByNode = <String, bool>{};
    final cycleNodes = <String>{};
    final cyclicChainNodes = <String>{};

    // Directed edges keyed by (fromId, toId) — deduplicated so converging
    // routes through a shared hop draw each hop and edge once.
    final edgeData = <(String, String), _EdgeAcc>{};

    void touchNode(String id, int routeIdx, bool routeEnabled) {
      (traversedRoutesByNode[id] ??= <int>{}).add(routeIdx);
      if (routeEnabled) {
        enabledByNode[id] = true;
      } else {
        enabledByNode.putIfAbsent(id, () => false);
      }
    }

    void addEdge(
      String fromId,
      String toId, {
      required int routeIdx,
      required bool routeEnabled,
      bool isPending = false,
      bool isCycle = false,
    }) {
      final key = (fromId, toId);
      final acc = edgeData.putIfAbsent(key, () => _EdgeAcc(fromId, toId));
      acc.routeIndices.add(routeIdx);
      if (routeEnabled) acc.enabled = true;
      if (isPending) acc.isPending = true;
      if (isCycle) acc.isCycle = true;
    }

    // Device anchor always exists, even when there are no routes yet.
    enabledByNode[deviceNodeId] = routes.any((r) => r.enabled);
    traversedRoutesByNode[deviceNodeId] = {
      for (var i = 0; i < routes.length; i++) i,
    };

    for (var i = 0; i < routes.length; i++) {
      final route = routes[i];
      (destRouteIndices[route.nodeId] ??= <int>[]).add(i);

      final walkVisited = <String>{};
      final walkPath = <String>[];
      String? curId = route.nodeId;
      while (curId != null) {
        if (!walkVisited.add(curId)) {
          cyclicChainNodes.addAll(walkPath);
          final startIdx = walkPath.indexOf(curId);
          if (startIdx >= 0) {
            cycleNodes.addAll(walkPath.sublist(startIdx));
          } else {
            cycleNodes.add(curId);
          }
          break;
        }
        walkPath.add(curId);
        touchNode(curId, i, route.enabled);
        final node = nodesById[curId];
        if (node == null) {
          missingByNode[curId] = true;
          addEdge(
            deviceNodeId,
            curId,
            routeIdx: i,
            routeEnabled: route.enabled,
            isPending: true,
          );
          break;
        }
        if (node is ProxyNode &&
            node.credentialId == null &&
            pendingNodeCreds.containsKey(node.id)) {
          pendingByNode[curId] = true;
        }

        final explicitVia = node.via;
        final pendingVia = explicitVia == null ? pendingNodeVias[curId] : null;
        final parentId = explicitVia ?? pendingVia;

        if (parentId == null) {
          addEdge(
            deviceNodeId,
            curId,
            routeIdx: i,
            routeEnabled: route.enabled,
          );
          break;
        }

        if (walkVisited.contains(parentId)) {
          cyclicChainNodes.addAll(walkPath);
          final startIdx = walkPath.indexOf(parentId);
          if (startIdx >= 0) {
            cycleNodes.addAll(walkPath.sublist(startIdx));
          } else {
            cycleNodes
              ..add(curId)
              ..add(parentId);
          }
          addEdge(
            parentId,
            curId,
            routeIdx: i,
            routeEnabled: route.enabled,
            isCycle: true,
          );
          break;
        }

        final parentMissing = !nodesById.containsKey(parentId);
        final isPendingLink = pendingVia != null;
        if (isPendingLink) {
          pendingByNode[parentId] = true;
        }
        addEdge(
          parentId,
          curId,
          routeIdx: i,
          routeEnabled: route.enabled,
          isPending: isPendingLink || parentMissing,
        );
        if (parentMissing) {
          touchNode(parentId, i, route.enabled);
          missingByNode[parentId] = true;
          addEdge(
            deviceNodeId,
            parentId,
            routeIdx: i,
            routeEnabled: route.enabled,
            isPending: true,
          );
          break;
        }
        curId = parentId;
      }
    }

    // Collect every non-device node present in the graph.
    final allNodeIds = <String>{
      for (final id in traversedRoutesByNode.keys)
        if (id != deviceNodeId) id,
    };

    // Assign topological columns (longest path from `deviceNodeId`).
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

    // Group vertices by column.
    final maxCol = colOf.values.fold<int>(0, math.max);
    final byCol = <int, List<String>>{
      for (var c = 0; c <= maxCol; c++) c: <String>[],
    };
    byCol[0]!.add(deviceNodeId);
    for (final id in allNodeIds) {
      byCol[colOf[id]!]!.add(id);
    }

    int firstRouteOf(String id) {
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

    // Position columns from right to left using barycenter of downstream
    // children so converging edges have minimal crossings.
    final centerY = <String, double>{};
    double heightOf(String id) =>
        id == deviceNodeId ? deviceHeight : nodeHeight;
    double widthOf(String id) => id == deviceNodeId ? deviceWidth : nodeWidth;

    if (maxCol > 0) {
      final rightList = byCol[maxCol]!;
      rightList.sort((a, b) {
        final cmp = firstRouteOf(a).compareTo(firstRouteOf(b));
        return cmp != 0 ? cmp : a.compareTo(b);
      });
      var y = padding;
      for (final id in rightList) {
        final h = heightOf(id);
        centerY[id] = y + h / 2;
        y += h + rowGap;
      }

      for (var c = maxCol - 1; c >= 0; c--) {
        final ids = byCol[c]!;
        if (ids.isEmpty) continue;
        final desired = <String, double>{};
        for (final id in ids) {
          final children = outgoing[id];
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

        // Place at desired Y while preventing vertical overlaps.
        var minTop = padding;
        for (final id in ids) {
          final h = heightOf(id);
          final top = math.max(minTop, desired[id]! - h / 2);
          centerY[id] = top + h / 2;
          minTop = top + h + rowGap;
        }
      }
    } else {
      centerY[deviceNodeId] = padding + deviceHeight / 2;
    }

    // Normalize Y so the topmost vertex sits exactly at `padding`.
    var minY = double.infinity;
    for (final entry in centerY.entries) {
      final h = heightOf(entry.key);
      minY = math.min(minY, entry.value - h / 2);
    }
    final shiftY = minY.isFinite ? (padding - minY) : 0.0;

    final vertices = <RouteCanvasVertex>[];
    var totalWidth = 0.0;
    var totalHeight = 0.0;
    for (var c = 0; c <= maxCol; c++) {
      for (final id in byCol[c]!) {
        final w = widthOf(id);
        final h = heightOf(id);
        final left = colX[c]!;
        final top = (centerY[id]! + shiftY) - h / 2;
        final rect = Rect.fromLTWH(left, top, w, h);
        totalWidth = math.max(totalWidth, rect.right + padding);
        totalHeight = math.max(totalHeight, rect.bottom + padding);

        final node = id == deviceNodeId ? null : nodesById[id];
        final atDest = List<int>.unmodifiable(
          destRouteIndices[id] ?? const <int>[],
        );
        final trav = (traversedRoutesByNode[id]?.toList() ?? <int>[])..sort();
        vertices.add(
          RouteCanvasVertex(
            id: id,
            serverId: serverId,
            column: c,
            rect: rect,
            node: node,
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

    final edges = [
      for (final acc in edgeData.values)
        RouteCanvasEdge(
          fromId: acc.fromId,
          toId: acc.toId,
          routeIndices: List<int>.unmodifiable(acc.routeIndices.toList()..sort()),
          enabled: acc.enabled,
          isPending: acc.isPending,
          isCycle: acc.isCycle,
        ),
    ];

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
  final bool isDeviceAnchor;
  final bool isHop;

  /// Route indices (`0`-based) whose destination `ServerRoute.nodeId == id`.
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
  bool get isShared => node?.isShared ?? false;
  bool get isDeviceOnly => RouteCanvasLayout.isDeviceOnlyNode(node);

  /// Whether this vertex can be used as an upstream `via` hop for a new route
  /// owned by [serverId] (respecting `RoutePlanner` ownership rules: another
  /// server's private non-SSH/Monitor hops cannot be referenced directly).
  bool get canSpawnDownstreamRoute {
    if (isDeviceAnchor) return true;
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
  });

  final String fromId;
  final String toId;
  final List<int> routeIndices;
  final bool enabled;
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
