import 'dart:math' as math;

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/local/server.dart';
import 'package:server_box/data/model/route/credential.dart' as rc;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_proxy.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/provider/route/topology.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/tailscale_account.dart';
import 'package:server_box/data/store/pending_ref.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/view/page/route/nodes_page.dart';
import 'package:server_box/view/page/server/edit/route_batch_apply.dart';
import 'package:server_box/view/page/server/edit/route_canvas_layout.dart';
import 'package:server_box/view/page/server/edit/route_draft.dart';
import 'package:server_box/view/page/server/edit/route_editor.dart';
import 'package:server_box/view/widget/route_delete_confirm.dart';

/// Interactive left-to-right route topology canvas (`This device` -> hops ->
/// destinations) used inline in `RouteEditorSection` and expanded in
/// [RouteCanvasPage] (#2107).
class RouteTopologyCanvas extends ConsumerStatefulWidget {
  const RouteTopologyCanvas({
    super.key,
    required this.serverId,
    required this.draft,
    required this.otherIsLocal,
    required this.tailcatAvailable,
    required this.persistedCredIdsWithPwd,
    required this.onChanged,
    required this.onPromoted,
    this.expanded = false,
    this.selectedVertexId,
    this.onSelectedVertexChanged,
    this.selectedRouteIndex,
    this.onSelectedRouteChanged,
    this.onExpand,
  });

  final String serverId;
  final RouteDraftState draft;
  final bool otherIsLocal;
  final bool tailcatAvailable;
  final Set<String> persistedCredIdsWithPwd;
  final ValueChanged<RouteDraftState> onChanged;
  final void Function(Set<String> promotedNodeIds, Set<String> promotedCredIds)
  onPromoted;
  final bool expanded;
  final String? selectedVertexId;
  final ValueChanged<String?>? onSelectedVertexChanged;
  final int? selectedRouteIndex;
  final ValueChanged<int?>? onSelectedRouteChanged;
  final VoidCallback? onExpand;

  @override
  ConsumerState<RouteTopologyCanvas> createState() =>
      _RouteTopologyCanvasState();
}

class _RouteTopologyCanvasState extends ConsumerState<RouteTopologyCanvas> {
  final _transformCtrl = TransformationController();
  final _zoomPercent = ValueNotifier<int>(100);
  String? _localSelectedVertexId;
  int? _localSelectedRouteIndex;
  Size? _lastViewportSize;
  Size? _lastLayoutSize;
  bool _hasFittedOnce = false;

  String? get _selectedVertexId =>
      widget.onSelectedVertexChanged != null
          ? widget.selectedVertexId
          : _localSelectedVertexId;

  int? get _selectedRouteIndex =>
      widget.onSelectedRouteChanged != null
          ? widget.selectedRouteIndex
          : _localSelectedRouteIndex;

  void _setSelectedVertex(String? id, {int? routeIndex}) {
    if (widget.onSelectedVertexChanged != null) {
      widget.onSelectedVertexChanged!(id);
    } else if (_localSelectedVertexId != id) {
      setState(() => _localSelectedVertexId = id);
    }
    if (widget.onSelectedRouteChanged != null) {
      widget.onSelectedRouteChanged!(routeIndex);
    } else if (_localSelectedRouteIndex != routeIndex) {
      setState(() => _localSelectedRouteIndex = routeIndex);
    }
  }

  @override
  void initState() {
    super.initState();
    _transformCtrl.addListener(_onTransformChanged);
  }

  void _onTransformChanged() {
    final scale = _transformCtrl.value.getMaxScaleOnAxis();
    final pct = (scale * 100).round().clamp(1, 400);
    if (_zoomPercent.value != pct) _zoomPercent.value = pct;
  }

  @override
  void dispose() {
    _transformCtrl.removeListener(_onTransformChanged);
    _transformCtrl.dispose();
    _zoomPercent.dispose();
    super.dispose();
  }

  double _computeFitScale(Size viewport, Size content) {
    if (viewport.width <= 0 ||
        viewport.height <= 0 ||
        content.width <= 0 ||
        content.height <= 0) {
      return 1.0;
    }
    final scaleX = viewport.width / content.width;
    final scaleY = viewport.height / content.height;
    return math.min(1.0, math.min(scaleX, scaleY));
  }

  void _fitToViewport(Size viewport, Size content) {
    if (viewport.width <= 0 ||
        viewport.height <= 0 ||
        content.width <= 0 ||
        content.height <= 0) {
      return;
    }
    final scale = _computeFitScale(viewport, content);
    final dx = (viewport.width - content.width * scale) / 2;
    final dy = (viewport.height - content.height * scale) / 2;
    final matrix = Matrix4.identity()
      ..translateByDouble(dx, dy, 0, 1)
      ..scaleByDouble(scale, scale, scale, 1);
    _transformCtrl.value = matrix;
  }

  void _scheduleAutoFit(Size viewport, Size content) {
    if (_hasFittedOnce &&
        _lastViewportSize == viewport &&
        _lastLayoutSize == content) {
      return;
    }
    _lastViewportSize = viewport;
    _lastLayoutSize = content;
    _hasFittedOnce = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _fitToViewport(viewport, content);
    });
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

    final rekeyed = widget.draft.rekeyCollidingPendingTailscale(storeNodes);
    final workingDraft = rekeyed.draft;
    final merged = workingDraft.mergedMaps(
      serverId: widget.serverId,
      storeNodes: storeNodes,
      storeCreds: storeCreds,
    );

    final pendingVias = Map<String, String>.from(
      PendingRefs.allNodeVias(Stores.node.db),
    );
    for (final entry in workingDraft.ownedNodes.entries) {
      if (entry.value.via != null ||
          workingDraft.clearedPendingViaNodeIds.contains(entry.key)) {
        pendingVias.remove(entry.key);
      }
    }
    final pendingCreds = PendingRefs.allNodeCreds(Stores.node.db);

    final layout = RouteCanvasLayout.compute(
      serverId: widget.serverId,
      routes: workingDraft.routes,
      nodesById: merged.nodesById,
      pendingNodeVias: pendingVias,
      pendingNodeCreds: pendingCreds,
    );

    final selectedId = _selectedVertexId;
    final selectedVertex =
        selectedId == null ? null : layout.vertexOf(selectedId);
    final rawSelectedRoute = _selectedRouteIndex;
    final activeRouteIndex =
        rawSelectedRoute != null &&
            rawSelectedRoute >= 0 &&
            rawSelectedRoute < workingDraft.routes.length
        ? rawSelectedRoute
        : null;
    final highlightedRoutes = activeRouteIndex != null
        ? <int>{activeRouteIndex}
        : selectedVertex == null
        ? const <int>{}
        : selectedVertex.traversedRouteIndices.toSet();
    final useDockedInspector =
        widget.expanded && MediaQuery.sizeOf(context).width >= 840;

    final canvasBody = LayoutBuilder(
      builder: (ctx, constraints) {
        final viewport = Size(
          constraints.maxWidth.isFinite ? constraints.maxWidth : 400,
          constraints.maxHeight.isFinite ? constraints.maxHeight : 240,
        );
        final fitScale = _computeFitScale(viewport, layout.size);
        final minScale = math.min(0.4, fitScale);
        // Ensure boundaryMargin covers the viewport on both axes at `minScale`
        // so InteractiveViewer does not clamp zoom-out above `fitScale`.
        final hMargin = math.max(
          80.0,
          (viewport.width / minScale - layout.size.width) / 2 + 80.0,
        );
        final vMargin = math.max(
          80.0,
          (viewport.height / minScale - layout.size.height) / 2 + 80.0,
        );
        _scheduleAutoFit(viewport, layout.size);
        final colorScheme = Theme.of(ctx).colorScheme;

        return DecoratedBox(
          decoration: BoxDecoration(color: colorScheme.surfaceContainerLowest),
          child: CustomPaint(
            painter: _CanvasDotGridPainter(
              dotColor: colorScheme.outline.withValues(alpha: 0.22),
            ),
            child: ClipRect(
              child: InteractiveViewer(
                key: const ValueKey('route_topology_canvas_viewer'),
                transformationController: _transformCtrl,
                constrained: false,
                minScale: minScale,
                maxScale: 2.0,
                boundaryMargin: EdgeInsets.symmetric(
                  horizontal: hMargin,
                  vertical: vMargin,
                ),
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: () {
                    if (selectedId != null) _setSelectedVertex(null);
                  },
                  child: SizedBox(
                    width: layout.size.width,
                    height: layout.size.height,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned.fill(
                          child: CustomPaint(
                            painter: _RouteTopologyEdgePainter(
                              layout: layout,
                              highlightedRoutes: highlightedRoutes,
                              primaryColor: colorScheme.primary,
                              outlineColor: colorScheme.outline,
                              errorColor: colorScheme.error,
                            ),
                          ),
                        ),
                        for (final vertex in layout.vertices)
                          Positioned.fromRect(
                            rect: vertex.rect,
                            child: _buildVertexCard(
                              ctx,
                              vertex: vertex,
                              workingDraft: workingDraft,
                              allNodes: merged.nodesById,
                              allCreds: merged.credsById,
                              tsAccounts: tsAccounts,
                              serversById: serversById,
                              storeNodes: storeNodes,
                              storeCreds: storeCreds,
                              layout: layout,
                              useDockedInspector: useDockedInspector,
                              highlighted:
                                  vertex.id == selectedVertex?.id ||
                                  (highlightedRoutes.isNotEmpty &&
                                      vertex.traversedRouteIndices.any(
                                        highlightedRoutes.contains,
                                      )),
                            ),
                          ),
                        for (final edge in layout.edges)
                          ..._buildConvergedEdgeBadge(
                            ctx,
                            edge: edge,
                            layout: layout,
                            highlightedRoutes: highlightedRoutes,
                            workingDraft: workingDraft,
                            allNodes: merged.nodesById,
                            allCreds: merged.credsById,
                            tsAccounts: tsAccounts,
                            serversById: serversById,
                            storeNodes: storeNodes,
                            storeCreds: storeCreds,
                            useDockedInspector: useDockedInspector,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );

    if (widget.expanded) {
      if (!useDockedInspector) return canvasBody;
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: canvasBody),
          _buildDockedInspector(
            context,
            vertex: selectedVertex,
            workingDraft: workingDraft,
            allNodes: merged.nodesById,
            allCreds: merged.credsById,
            tsAccounts: tsAccounts,
            serversById: serversById,
            storeNodes: storeNodes,
            storeCreds: storeCreds,
            layout: layout,
          ),
        ],
      );
    }

    final inlineHeight = layout.size.height.clamp(190.0, 300.0);
    return CardX(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: Hairline.color(context),
                  width: Hairline.thickness,
                ),
              ),
            ),
            padding: const EdgeInsets.fromLTRB(13, 4, 6, 4),
            child: Row(
              children: [
                Icon(
                  Icons.hub_outlined,
                  size: 16,
                  color: Theme.of(context).colorScheme.primary,
                ),
                UIs.width7,
                Expanded(
                  child: Text(l10n.routeCanvasTitle, style: UIs.text13Bold),
                ),
                _zoomPercent.listenVal(
                  (pct) => Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text('$pct%', style: UIs.text11Grey),
                  ),
                ),
                Btn.icon(
                  icon: const Icon(Icons.center_focus_strong_outlined, size: 18),
                  text: l10n.routeCanvasFitView,
                  onTap: () {
                    if (_lastViewportSize != null) {
                      _fitToViewport(_lastViewportSize!, layout.size);
                    }
                  },
                ),
                Btn.icon(
                  icon: const Icon(Icons.playlist_add_check_outlined, size: 18),
                  text: l10n.routeBatchApply,
                  onTap: workingDraft.routes.isEmpty
                      ? null
                      : () => showRouteBatchApplySheet(
                          context,
                          ref: ref,
                          sourceServerId: widget.serverId,
                          sourceDraft: workingDraft,
                        ),
                ),
                if (widget.onExpand != null)
                  Btn.icon(
                    icon: const Icon(Icons.open_in_full, size: 17),
                    text: l10n.routeCanvasTitle,
                    onTap: widget.onExpand,
                  ),
              ],
            ),
          ),
          SizedBox(height: inlineHeight, child: canvasBody),
        ],
      ),
    );
  }

  Widget _buildDockedInspector(
    BuildContext context, {
    required RouteCanvasVertex? vertex,
    required RouteDraftState workingDraft,
    required Map<String, Node> allNodes,
    required Map<String, rc.Credential> allCreds,
    required Map<String, TailscaleAccount> tsAccounts,
    required Map<String, Spi> serversById,
    required Map<String, Node> storeNodes,
    required Map<String, rc.Credential> storeCreds,
    required RouteCanvasLayout layout,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      key: const ValueKey('route_canvas_inspector'),
      width: 286,
      decoration: BoxDecoration(
        border: Border(
          left: BorderSide(
            color: Hairline.color(context),
            width: Hairline.thickness,
          ),
        ),
      ),
      child: vertex == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  l10n.routeCanvasTitle,
                  style: UIs.text12Grey,
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(12),
              children: [
                _buildInspectorHeader(
                  context,
                  vertex: vertex,
                  allCreds: allCreds,
                  tsAccounts: tsAccounts,
                  serversById: serversById,
                  scheme: scheme,
                ),
                UIs.height13,
                ..._buildVertexActionTiles(
                  context,
                  vertex: vertex,
                  workingDraft: workingDraft,
                  allNodes: allNodes,
                  allCreds: allCreds,
                  tsAccounts: tsAccounts,
                  serversById: serversById,
                  storeNodes: storeNodes,
                  storeCreds: storeCreds,
                  layout: layout,
                  onAction: (act) => _runVertexAction(
                    act,
                    vertex: vertex,
                    workingDraft: workingDraft,
                    allNodes: allNodes,
                    allCreds: allCreds,
                    tsAccounts: tsAccounts,
                    serversById: serversById,
                    storeNodes: storeNodes,
                    layout: layout,
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildInspectorHeader(
    BuildContext context, {
    required RouteCanvasVertex vertex,
    required Map<String, rc.Credential> allCreds,
    required Map<String, TailscaleAccount> tsAccounts,
    required Map<String, Spi> serversById,
    required ColorScheme scheme,
  }) {
    final node = vertex.node;
    final title = vertex.isDeviceAnchor
        ? l10n.thisDevice
        : node == null
        ? '?${vertex.id}'
        : RouteDraftState.describeNode(
            node,
            allCreds: allCreds,
            tsAccounts: tsAccounts,
            serversById: serversById,
          );
    final chips = <Widget>[];
    if (vertex.isDeviceAnchor) {
      chips.add(_metaChip(l10n.thisDevice, scheme: scheme, accent: true));
    } else if (node != null) {
      chips.add(_metaChip(nodeKindLabel(node.kind), scheme: scheme));
      chips.add(
        _metaChip(
          vertex.isShared ? l10n.routeSharedBadge : l10n.routePrivateBadge,
          scheme: scheme,
          accent: vertex.isShared,
        ),
      );
      if (vertex.isDeviceOnly) {
        chips.add(_metaChip(l10n.routeCanvasDeviceAnchored, scheme: scheme));
      }
      if (node.isShared) {
        final count = Stores.node.deleteImpact(node.id).affectedServerIds.length;
        if (count > 0) {
          chips.add(_metaChip(l10n.routeAffectedServers(count), scheme: scheme));
        }
      }
    } else {
      chips.add(
        _metaChip(
          vertex.isPending ? l10n.routeErrPendingRef : l10n.routeErrMissingNode,
          scheme: scheme,
          error: true,
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              vertex.isDeviceAnchor
                  ? Icons.computer
                  : node == null
                  ? Icons.help_outline
                  : nodeKindIcon(node.kind),
              size: 18,
            ),
            UIs.width7,
            Expanded(
              child: Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: UIs.text15Bold,
              ),
            ),
          ],
        ),
        UIs.height7,
        Wrap(spacing: 6, runSpacing: 6, children: chips),
      ],
    );
  }

  Widget _metaChip(
    String text, {
    required ColorScheme scheme,
    bool accent = false,
    bool error = false,
  }) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
    decoration: BoxDecoration(
      color: error
          ? scheme.errorContainer
          : accent
          ? scheme.primary.withValues(alpha: 0.14)
          : scheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      text,
      style: UIs.text11.copyWith(
        color: error
            ? scheme.onErrorContainer
            : accent
            ? scheme.primary
            : scheme.onSurfaceVariant,
      ),
    ),
  );

  Widget _buildVertexCard(
    BuildContext context, {
    required RouteCanvasVertex vertex,
    required RouteDraftState workingDraft,
    required Map<String, Node> allNodes,
    required Map<String, rc.Credential> allCreds,
    required Map<String, TailscaleAccount> tsAccounts,
    required Map<String, Spi> serversById,
    required Map<String, Node> storeNodes,
    required Map<String, rc.Credential> storeCreds,
    required RouteCanvasLayout layout,
    required bool useDockedInspector,
    required bool highlighted,
  }) {
    final scheme = Theme.of(context).colorScheme;
    if (vertex.isDeviceAnchor) {
      return Material(
        key: const ValueKey('canvas_node_this_device'),
        color: scheme.primaryContainer,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: highlighted
                ? scheme.primary
                : scheme.primary.withValues(alpha: 0.35),
            width: highlighted ? 1.8 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _openAddRoute(workingDraft, viaNodeId: null),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              children: [
                Icon(
                  Icons.computer,
                  size: 18,
                  color: scheme.onPrimaryContainer,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    l10n.thisDevice,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: UIs.text12Bold.copyWith(
                      color: scheme.onPrimaryContainer,
                    ),
                  ),
                ),
                Icon(
                  Icons.add_circle_outline,
                  size: 16,
                  color: scheme.onPrimaryContainer,
                ),
              ],
            ),
          ),
        ),
      );
    }

    final node = vertex.node;
    final hasError = vertex.isMissing || vertex.isPending || vertex.hasCycle;
    final title = node == null
        ? '?${vertex.id}'
        : RouteDraftState.describeNode(
            node,
            allCreds: allCreds,
            tsAccounts: tsAccounts,
            serversById: serversById,
          );
    final subtitle = _vertexSubtitle(vertex, serversById: serversById);
    final borderColor = hasError
        ? scheme.error
        : highlighted
        ? scheme.primary
        : vertex.isShared
        ? scheme.primary.withValues(alpha: 0.45)
        : scheme.outlineVariant;
    final bgColor = hasError
        ? scheme.errorContainer.withValues(alpha: 0.35)
        : vertex.isShared
        ? scheme.secondaryContainer.withValues(alpha: 0.42)
        : scheme.surfaceContainerHigh;

    final routeBadge = RouteCanvasLayout.formatRouteBadge(
      vertex.routeIndicesAtDestination,
    );

    return Opacity(
      opacity: vertex.enabled || hasError ? 1.0 : 0.55,
      child: Material(
        key: ValueKey('canvas_node_${vertex.id}'),
        color: bgColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: borderColor, width: highlighted ? 1.8 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            final singleRouteIdx = vertex.routeIndicesAtDestination.length == 1
                ? vertex.routeIndicesAtDestination.single
                : null;
            _setSelectedVertex(vertex.id, routeIndex: singleRouteIdx);
            if (!useDockedInspector) {
              _showVertexActions(
                context,
                vertex: vertex,
                workingDraft: workingDraft,
                allNodes: allNodes,
                allCreds: allCreds,
                tsAccounts: tsAccounts,
                serversById: serversById,
                storeNodes: storeNodes,
                storeCreds: storeCreds,
                layout: layout,
              );
            }
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  children: [
                    Icon(
                      node == null
                          ? Icons.help_outline
                          : nodeKindIcon(node.kind),
                      size: 16,
                      color: hasError ? scheme.error : scheme.onSurface,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: UIs.text12Bold,
                      ),
                    ),
                    if (routeBadge != null) ...[
                      const SizedBox(width: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.primary.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          routeBadge,
                          style: UIs.text11.copyWith(
                            color: scheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    if (vertex.isDeviceOnly) ...[
                      Tooltip(
                        message: l10n.routeCanvasDeviceAnchored,
                        child: Icon(
                          Icons.lock_outline,
                          size: 12,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(width: 4),
                    ],
                    if (vertex.isShared) ...[
                      Icon(
                        Icons.share_outlined,
                        size: 12,
                        color: scheme.primary,
                      ),
                      const SizedBox(width: 4),
                    ],
                    Expanded(
                      child: Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: UIs.text11Grey.copyWith(
                          color: hasError ? scheme.error : null,
                        ),
                      ),
                    ),
                    if (vertex.canSpawnDownstreamRoute)
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () =>
                            _openAddRoute(workingDraft, viaNodeId: vertex.id),
                        child: Tooltip(
                          message: l10n.routeCanvasAddRouteVia,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 2,
                            ),
                            child: Icon(
                              Icons.add_circle_outline,
                              size: 16,
                              color: scheme.primary,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildConvergedEdgeBadge(
    BuildContext context, {
    required RouteCanvasEdge edge,
    required RouteCanvasLayout layout,
    required Set<int> highlightedRoutes,
    required RouteDraftState workingDraft,
    required Map<String, Node> allNodes,
    required Map<String, rc.Credential> allCreds,
    required Map<String, TailscaleAccount> tsAccounts,
    required Map<String, Spi> serversById,
    required Map<String, Node> storeNodes,
    required Map<String, rc.Credential> storeCreds,
    required bool useDockedInspector,
  }) {
    if (edge.isCycle || edge.routeIndices.isEmpty) return const [];
    final to = layout.vertexOf(edge.toId);
    if (to == null || !to.isConverged) return const [];
    final badgeText = RouteCanvasLayout.formatRouteBadge(edge.routeIndices);
    if (badgeText == null) return const [];

    final scheme = Theme.of(context).colorScheme;
    final isHighlighted =
        highlightedRoutes.isNotEmpty &&
        edge.routeIndices.any(highlightedRoutes.contains);
    final isError = edge.isPending || edge.isCycle;
    final color = isError
        ? scheme.error
        : isHighlighted
        ? scheme.primary
        : edge.enabled
        ? scheme.primary
        : scheme.outline;

    final anchor = RouteCanvasLayout.edgeBadgeAnchor(edge);
    final gapWidth = math.max(24.0, anchor.maxX - anchor.minX);
    const badgeBoxHeight = 22.0;

    return [
      Positioned(
        left: anchor.minX,
        top: anchor.center.dy - badgeBoxHeight / 2,
        width: gapWidth,
        height: badgeBoxHeight,
        child: Center(
          child: Material(
            key: ValueKey('canvas_edge_badge_${edge.fromId}_${edge.toId}'),
            color: Color.alphaBlend(
              color.withValues(alpha: isHighlighted ? 0.2 : 0.12),
              scheme.surfaceContainerLowest,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(6),
              side: BorderSide(
                color: color.withValues(alpha: isHighlighted ? 0.85 : 0.45),
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () {
                final singleIdx = edge.routeIndices.length == 1
                    ? edge.routeIndices.single
                    : null;
                _setSelectedVertex(to.id, routeIndex: singleIdx);
                if (!useDockedInspector) {
                  _showVertexActions(
                    context,
                    vertex: to,
                    workingDraft: workingDraft,
                    allNodes: allNodes,
                    allCreds: allCreds,
                    tsAccounts: tsAccounts,
                    serversById: serversById,
                    storeNodes: storeNodes,
                    storeCreds: storeCreds,
                    layout: layout,
                    routeIndicesFilter: edge.routeIndices,
                  );
                }
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                child: Text(
                  badgeText,
                  maxLines: 1,
                  overflow: TextOverflow.clip,
                  style: TextStyle(
                    fontSize: 10.5,
                    height: 1.1,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ];
  }

  String _vertexSubtitle(
    RouteCanvasVertex vertex, {
    required Map<String, Spi> serversById,
  }) {
    if (vertex.hasCycle) return l10n.routeErrViaCycle;
    if (vertex.isPending) return l10n.routeErrPendingRef;
    if (vertex.isMissing) return l10n.routeErrMissingNode;
    final node = vertex.node;
    if (node == null) return '';
    if (node.isShared) {
      return '${nodeKindLabel(node.kind)} · ${l10n.routeSharedBadge}';
    }
    if (node.ownerServerId != null && node.ownerServerId != widget.serverId) {
      final ownerName = serversById[node.ownerServerId]?.name;
      if (ownerName != null && ownerName.isNotEmpty) {
        return '${nodeKindLabel(node.kind)} · $ownerName';
      }
    }
    return nodeKindLabel(node.kind);
  }

  List<Widget> _buildVertexActionTiles(
    BuildContext context, {
    required RouteCanvasVertex vertex,
    required RouteDraftState workingDraft,
    required Map<String, Node> allNodes,
    required Map<String, rc.Credential> allCreds,
    required Map<String, TailscaleAccount> tsAccounts,
    required Map<String, Spi> serversById,
    required Map<String, Node> storeNodes,
    required Map<String, rc.Credential> storeCreds,
    required RouteCanvasLayout layout,
    required ValueChanged<_CanvasVertexAction> onAction,
    List<int>? routeIndicesFilter,
  }) {
    final node = vertex.node;
    if (vertex.isDeviceAnchor) {
      return [
        SheetChoiceTile(
          icon: Icons.add,
          title: l10n.routeAddRoute,
          selected: false,
          onTap: () => onAction(
            const _CanvasVertexAction(_CanvasVertexActionKind.addRouteVia),
          ),
        ),
      ];
    }

    final scheme = Theme.of(context).colorScheme;
    final errorColor = scheme.error;
    final isEditableShared =
        node != null &&
        node.isShared &&
        !workingDraft.pendingTailscaleNodes.containsKey(node.id) &&
        node is! TailscaleNode;

    final visibleRouteIndices = routeIndicesFilter ?? vertex.routeIndicesAtDestination;

    // Converged (or multiply-referenced) destination card: expose per-route
    // controls for every route arriving at this card (#2156).
    if (vertex.routeIndicesAtDestination.length > 1) {
      final activeRoute = _selectedRouteIndex;
      return [
        for (final routeIdx in visibleRouteIndices)
          if (routeIdx >= 0 && routeIdx < workingDraft.routes.length)
            _buildConvergedRouteTile(
              context,
              routeIdx: routeIdx,
              route: workingDraft.routes[routeIdx],
              totalRoutes: workingDraft.routes.length,
              isPendingVertex: vertex.isPending,
              allNodes: allNodes,
              allCreds: allCreds,
              tsAccounts: tsAccounts,
              serversById: serversById,
              storeNodes: storeNodes,
              storeCreds: storeCreds,
              selected: activeRoute == routeIdx,
              scheme: scheme,
              onAction: onAction,
            ),
        if (!vertex.isConverged && isEditableShared)
          SheetChoiceTile(
            icon: Icons.edit_outlined,
            title: libL10n.edit,
            selected: false,
            onTap: () => onAction(
              const _CanvasVertexAction(_CanvasVertexActionKind.editSharedNode),
            ),
          ),
        if (!vertex.isConverged && vertex.canSpawnDownstreamRoute)
          SheetChoiceTile(
            icon: Icons.add_link,
            title: l10n.routeCanvasAddRouteVia,
            selected: false,
            onTap: () => onAction(
              const _CanvasVertexAction(_CanvasVertexActionKind.addRouteVia),
            ),
          ),
      ];
    }

    final primaryIdx = vertex.routeIndicesAtDestination.isEmpty
        ? null
        : vertex.routeIndicesAtDestination.first;
    final primaryRoute = primaryIdx == null
        ? null
        : workingDraft.routes[primaryIdx];

    final canPromote =
        node != null &&
        node.isOwned &&
        node is! LocalNode &&
        node.ownerServerId == widget.serverId &&
        _isOwnedClosureSyncedWithStore(
          node.id,
          allNodes: allNodes,
          allCreds: allCreds,
          storeNodes: storeNodes,
          storeCreds: storeCreds,
        );

    return [
      if (primaryIdx != null)
        SheetChoiceTile(
          icon: Icons.edit_outlined,
          title: libL10n.edit,
          selected: false,
          onTap: () => onAction(
            _CanvasVertexAction(
              _CanvasVertexActionKind.editRoute,
              routeIndex: primaryIdx,
            ),
          ),
        ),
      if (isEditableShared && primaryIdx == null)
        SheetChoiceTile(
          icon: Icons.edit_outlined,
          title: libL10n.edit,
          selected: false,
          onTap: () => onAction(
            const _CanvasVertexAction(_CanvasVertexActionKind.editSharedNode),
          ),
        ),
      if (vertex.canRewireVia)
        SheetChoiceTile(
          icon: Icons.alt_route,
          title: l10n.routeCanvasChangeHop,
          selected: false,
          onTap: () => onAction(
            _CanvasVertexAction(
              _CanvasVertexActionKind.rewireVia,
              routeIndex: primaryIdx,
            ),
          ),
        ),
      if (vertex.canSpawnDownstreamRoute)
        SheetChoiceTile(
          icon: Icons.add_link,
          title: l10n.routeCanvasAddRouteVia,
          selected: false,
          onTap: () => onAction(
            const _CanvasVertexAction(_CanvasVertexActionKind.addRouteVia),
          ),
        ),
      if (primaryRoute != null)
        SheetChoiceTile(
          icon: primaryRoute.enabled
              ? Icons.toggle_off_outlined
              : Icons.toggle_on_outlined,
          title: primaryRoute.enabled ? l10n.disable : l10n.enable,
          selected: false,
          onTap: () => onAction(
            _CanvasVertexAction(
              _CanvasVertexActionKind.toggleEnabled,
              routeIndex: primaryIdx,
            ),
          ),
        ),
      if (primaryIdx != null && primaryIdx > 0)
        SheetChoiceTile(
          icon: Icons.arrow_upward,
          title: libL10n.moveUp,
          selected: false,
          onTap: () => onAction(
            _CanvasVertexAction(
              _CanvasVertexActionKind.moveUp,
              routeIndex: primaryIdx,
            ),
          ),
        ),
      if (primaryIdx != null && primaryIdx < workingDraft.routes.length - 1)
        SheetChoiceTile(
          icon: Icons.arrow_downward,
          title: libL10n.moveDown,
          selected: false,
          onTap: () => onAction(
            _CanvasVertexAction(
              _CanvasVertexActionKind.moveDown,
              routeIndex: primaryIdx,
            ),
          ),
        ),
      if (canPromote)
        SheetChoiceTile(
          icon: Icons.ios_share,
          title: l10n.routePromoteToShared,
          selected: false,
          onTap: () => onAction(
            const _CanvasVertexAction(_CanvasVertexActionKind.promote),
          ),
        ),
      if (primaryIdx != null)
        ListTile(
          leading: Icon(Icons.delete_outline, color: errorColor),
          title: Text(libL10n.delete, style: TextStyle(color: errorColor)),
          onTap: () => onAction(
            _CanvasVertexAction(
              _CanvasVertexActionKind.deleteRoute,
              routeIndex: primaryIdx,
            ),
          ),
        ).cardx,
    ];
  }

  Widget _buildConvergedRouteTile(
    BuildContext context, {
    required int routeIdx,
    required ServerRoute route,
    required int totalRoutes,
    required bool isPendingVertex,
    required Map<String, Node> allNodes,
    required Map<String, rc.Credential> allCreds,
    required Map<String, TailscaleAccount> tsAccounts,
    required Map<String, Spi> serversById,
    required Map<String, Node> storeNodes,
    required Map<String, rc.Credential> storeCreds,
    required bool selected,
    required ColorScheme scheme,
    required ValueChanged<_CanvasVertexAction> onAction,
  }) {
    final routeNode = allNodes[route.nodeId];
    final hopChain = routeNode == null
        ? null
        : RouteDraftState.hopChainSummary(
            routeNode,
            allNodes: allNodes,
            allCreds: allCreds,
            tsAccounts: tsAccounts,
            serversById: serversById,
          );
    final pathLabel = routeNode == null
        ? l10n.routeErrMissingNode
        : hopChain == null
        ? l10n.sshRouteDirect
        : '→ $hopChain';
    final canRewire =
        !isPendingVertex &&
        routeNode != null &&
        !routeNode.isShared &&
        routeNode.ownerServerId == widget.serverId &&
        (routeNode is SshNode ||
            routeNode is MonitorNode ||
            routeNode is ProxyNode);
    final canPromote =
        routeNode != null &&
        routeNode.isOwned &&
        routeNode is! LocalNode &&
        routeNode.ownerServerId == widget.serverId &&
        _isOwnedClosureSyncedWithStore(
          routeNode.id,
          allNodes: allNodes,
          allCreds: allCreds,
          storeNodes: storeNodes,
          storeCreds: storeCreds,
        );

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: CardX(
        child: Container(
          decoration: selected
              ? BoxDecoration(
                  border: Border.all(
                    color: scheme.primary.withValues(alpha: 0.7),
                  ),
                  borderRadius: BorderRadius.circular(13),
                )
              : null,
          padding: const EdgeInsets.fromLTRB(10, 8, 6, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: (route.enabled ? scheme.primary : scheme.outline)
                          .withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '#${routeIdx + 1}',
                      style: UIs.text11.copyWith(
                        color: route.enabled ? scheme.primary : scheme.outline,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      pathLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: route.enabled ? UIs.text12Bold : UIs.text12Grey,
                    ),
                  ),
                  SwitchX(
                    value: route.enabled,
                    onChanged: (_) => onAction(
                      _CanvasVertexAction(
                        _CanvasVertexActionKind.toggleEnabled,
                        routeIndex: routeIdx,
                      ),
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Btn.icon(
                    icon: const Icon(Icons.edit_outlined, size: 17),
                    text: libL10n.edit,
                    onTap: () => onAction(
                      _CanvasVertexAction(
                        _CanvasVertexActionKind.editRoute,
                        routeIndex: routeIdx,
                      ),
                    ),
                  ),
                  if (canRewire)
                    Btn.icon(
                      icon: const Icon(Icons.alt_route, size: 17),
                      text: l10n.routeCanvasChangeHop,
                      onTap: () => onAction(
                        _CanvasVertexAction(
                          _CanvasVertexActionKind.rewireVia,
                          routeIndex: routeIdx,
                        ),
                      ),
                    ),
                  if (routeIdx > 0)
                    Btn.icon(
                      icon: const Icon(Icons.arrow_upward, size: 17),
                      text: libL10n.moveUp,
                      onTap: () => onAction(
                        _CanvasVertexAction(
                          _CanvasVertexActionKind.moveUp,
                          routeIndex: routeIdx,
                        ),
                      ),
                    ),
                  if (routeIdx < totalRoutes - 1)
                    Btn.icon(
                      icon: const Icon(Icons.arrow_downward, size: 17),
                      text: libL10n.moveDown,
                      onTap: () => onAction(
                        _CanvasVertexAction(
                          _CanvasVertexActionKind.moveDown,
                          routeIndex: routeIdx,
                        ),
                      ),
                    ),
                  if (canPromote)
                    Btn.icon(
                      icon: const Icon(Icons.ios_share, size: 17),
                      text: l10n.routePromoteToShared,
                      onTap: () => onAction(
                        _CanvasVertexAction(
                          _CanvasVertexActionKind.promote,
                          routeIndex: routeIdx,
                        ),
                      ),
                    ),
                  Btn.icon(
                    icon: Icon(
                      Icons.delete_outline,
                      size: 17,
                      color: scheme.error,
                    ),
                    text: libL10n.delete,
                    onTap: () => onAction(
                      _CanvasVertexAction(
                        _CanvasVertexActionKind.deleteRoute,
                        routeIndex: routeIdx,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showVertexActions(
    BuildContext context, {
    required RouteCanvasVertex vertex,
    required RouteDraftState workingDraft,
    required Map<String, Node> allNodes,
    required Map<String, rc.Credential> allCreds,
    required Map<String, TailscaleAccount> tsAccounts,
    required Map<String, Spi> serversById,
    required Map<String, Node> storeNodes,
    required Map<String, rc.Credential> storeCreds,
    required RouteCanvasLayout layout,
    List<int>? routeIndicesFilter,
  }) async {
    final node = vertex.node;
    final title = node == null
        ? '?${vertex.id}'
        : RouteDraftState.describeNode(
            node,
            allCreds: allCreds,
            tsAccounts: tsAccounts,
            serversById: serversById,
          );
    final action = await showRowsSheet<_CanvasVertexAction>(
      context,
      title: title,
      rows: (sheetCtx) => _buildVertexActionTiles(
        sheetCtx,
        vertex: vertex,
        workingDraft: workingDraft,
        allNodes: allNodes,
        allCreds: allCreds,
        tsAccounts: tsAccounts,
        serversById: serversById,
        storeNodes: storeNodes,
        storeCreds: storeCreds,
        layout: layout,
        onAction: sheetCtx.popSheet,
        routeIndicesFilter: routeIndicesFilter,
      ),
    );
    if (action == null || !mounted) return;
    await _runVertexAction(
      action,
      vertex: vertex,
      workingDraft: workingDraft,
      allNodes: allNodes,
      allCreds: allCreds,
      tsAccounts: tsAccounts,
      serversById: serversById,
      storeNodes: storeNodes,
      layout: layout,
    );
  }

  Future<void> _runVertexAction(
    _CanvasVertexAction action, {
    required RouteCanvasVertex vertex,
    required RouteDraftState workingDraft,
    required Map<String, Node> allNodes,
    required Map<String, rc.Credential> allCreds,
    required Map<String, TailscaleAccount> tsAccounts,
    required Map<String, Spi> serversById,
    required Map<String, Node> storeNodes,
    required RouteCanvasLayout layout,
  }) async {
    final node = vertex.node;
    final targetIdx = action.routeIndex ??
        (vertex.routeIndicesAtDestination.isEmpty
            ? null
            : vertex.routeIndicesAtDestination.first);
    final targetRoute =
        targetIdx != null &&
            targetIdx >= 0 &&
            targetIdx < workingDraft.routes.length
        ? workingDraft.routes[targetIdx]
        : null;
    final targetNode = targetRoute != null
        ? (allNodes[targetRoute.nodeId] ?? node)
        : node;

    switch (action.kind) {
      case _CanvasVertexActionKind.editRoute:
        if (targetIdx != null) await _openEditRoute(workingDraft, targetIdx);
      case _CanvasVertexActionKind.editSharedNode:
        if (node != null && node.isShared) {
          await SharedNodeEditPage.route.go(
            context,
            args: SharedNodeEditArgs(node: node),
          );
        }
      case _CanvasVertexActionKind.rewireVia:
        if (targetNode != null) {
          await _rewireNodeVia(
            targetNode,
            workingDraft: workingDraft,
            allNodes: allNodes,
            allCreds: allCreds,
            tsAccounts: tsAccounts,
            serversById: serversById,
            storeNodes: storeNodes,
            layout: layout,
          );
        }
      case _CanvasVertexActionKind.addRouteVia:
        await _openAddRoute(
          workingDraft,
          viaNodeId: vertex.isDeviceAnchor ? null : vertex.id,
        );
      case _CanvasVertexActionKind.toggleEnabled:
        if (targetIdx != null && targetRoute != null) {
          final next = List<ServerRoute>.from(workingDraft.routes);
          next[targetIdx] = ServerRoute(
            nodeId: targetRoute.nodeId,
            enabled: !targetRoute.enabled,
          );
          widget.onChanged(workingDraft.copyWith(routes: next));
        }
      case _CanvasVertexActionKind.moveUp:
        if (targetIdx != null && targetIdx > 0) {
          final next = List<ServerRoute>.from(workingDraft.routes);
          final moved = next.removeAt(targetIdx);
          next.insert(targetIdx - 1, moved);
          widget.onChanged(workingDraft.copyWith(routes: next));
          final sel = _selectedRouteIndex;
          if (sel == targetIdx) {
            _setSelectedVertex(vertex.id, routeIndex: targetIdx - 1);
          } else if (sel == targetIdx - 1) {
            _setSelectedVertex(vertex.id, routeIndex: targetIdx);
          }
        }
      case _CanvasVertexActionKind.moveDown:
        if (targetIdx != null && targetIdx < workingDraft.routes.length - 1) {
          final next = List<ServerRoute>.from(workingDraft.routes);
          final moved = next.removeAt(targetIdx);
          next.insert(targetIdx + 1, moved);
          widget.onChanged(workingDraft.copyWith(routes: next));
          final sel = _selectedRouteIndex;
          if (sel == targetIdx) {
            _setSelectedVertex(vertex.id, routeIndex: targetIdx + 1);
          } else if (sel == targetIdx + 1) {
            _setSelectedVertex(vertex.id, routeIndex: targetIdx);
          }
        }
      case _CanvasVertexActionKind.promote:
        if (targetNode != null) await _promoteNode(targetNode.id);
      case _CanvasVertexActionKind.deleteRoute:
        if (targetIdx != null) {
          final next = List<ServerRoute>.from(workingDraft.routes)
            ..removeAt(targetIdx);
          widget.onChanged(
            workingDraft.copyWith(routes: next).pruned(storeNodes),
          );
          _setSelectedVertex(null);
        }
    }
  }

  /// Rewires an owned `SshNode`, `MonitorNode`, or `ProxyNode` directly on the
  /// canvas to either `This device` (direct) or another valid non-cyclic hop.
  ///
  /// Device-local nodes (`TailscaleNode`, `TailcatNode`, `CommandNode`) never
  /// enter this path (`vertex.canRewireVia == false`), so they remain anchored
  /// directly to `This device` (#2107 UI).
  Future<void> _rewireNodeVia(
    Node node, {
    required RouteDraftState workingDraft,
    required Map<String, Node> allNodes,
    required Map<String, rc.Credential> allCreds,
    required Map<String, TailscaleAccount> tsAccounts,
    required Map<String, Spi> serversById,
    required Map<String, Node> storeNodes,
    required RouteCanvasLayout layout,
  }) async {
    bool wouldCycle(String candidateHopId) {
      final seen = <String>{node.id};
      String? cur = candidateHopId;
      while (cur != null && seen.add(cur)) {
        cur = allNodes[cur]?.via;
      }
      return cur != null;
    }

    final pendingVia =
        (node.via == null &&
            !workingDraft.clearedPendingViaNodeIds.contains(node.id))
        ? PendingRefs.nodeViaOf(Stores.node.db, node.id)
        : null;
    final effectiveCurrentVia = node.via ?? pendingVia;

    final canvasHops = <Node>[];
    final seenHopIds = <String>{};
    void tryAddHop(Node n) {
      if (n.id == node.id || !seenHopIds.add(n.id)) return;
      if (n is LocalNode) return;
      if (node is ProxyNode && (n is TailcatNode || n is CommandNode)) return;
      if ((node is SshNode || node is MonitorNode) &&
          !RouteCanvasLayout.canHopCarry(n.kind, node.kind)) {
        return;
      }
      if (wouldCycle(n.id)) return;
      canvasHops.add(n);
    }

    for (final v in layout.vertices) {
      if (v.isDeviceAnchor ||
          v.isMissing ||
          v.isPending ||
          v.hasCycle ||
          v.inCyclicChain) {
        continue;
      }
      if (v.isConverged) {
        // Keep the aggregate card unavailable as a hop while exposing each
        // eligible underlying member individually (#2156).
        for (final memberId in v.memberNodeIds) {
          final member = allNodes[memberId];
          if (member != null) tryAddHop(member);
        }
        continue;
      }
      final n = v.node;
      if (n == null || !v.canSpawnDownstreamRoute) continue;
      tryAddHop(n);
    }

    final choice = await showRowsSheet<_RewireChoice>(
      context,
      title: l10n.routeCanvasChangeHop,
      rows: (sheetCtx) => [
        SheetChoiceTile(
          icon: Icons.computer,
          title: l10n.thisDevice,
          subtitle: l10n.sshRouteDirect,
          selected: effectiveCurrentVia == null,
          onTap: () => sheetCtx.popSheet(const _RewireDirect()),
        ),
        for (final hop in canvasHops)
          SheetChoiceTile(
            icon: nodeKindIcon(hop.kind),
            title: RouteDraftState.describeNode(
              hop,
              allCreds: allCreds,
              tsAccounts: tsAccounts,
              serversById: serversById,
            ),
            subtitle: () {
              final base = hop.isShared
                  ? l10n.routeSharedBadge
                  : nodeKindLabel(hop.kind);
              final chain = RouteDraftState.hopChainSummary(
                hop,
                allNodes: allNodes,
                allCreds: allCreds,
                tsAccounts: tsAccounts,
                serversById: serversById,
              );
              return chain == null ? base : '$base · → $chain';
            }(),
            selected: effectiveCurrentVia == hop.id,
            onTap: () => sheetCtx.popSheet(_RewireToNode(hop.id)),
          ),
        SheetChoiceTile(
          icon: Icons.dns_outlined,
          title: l10n.routeHopThroughServer,
          selected: false,
          onTap: () => sheetCtx.popSheet(const _RewirePickServer()),
        ),
      ],
    );
    if (choice == null || !mounted) return;

    String? nextVia;
    switch (choice) {
      case _RewireDirect():
        nextVia = null;
      case _RewireToNode(:final nodeId):
        nextVia = nodeId;
      case _RewirePickServer():
        final picked = await pickThroughServerHopSheet(
          context,
          ref,
          excludeServerId: widget.serverId,
          currentViaId: effectiveCurrentVia,
        );
        if (picked == null || !mounted) return;
        if (wouldCycle(picked)) {
          Toast.error(l10n.routeErrViaCycle);
          return;
        }
        nextVia = picked;
    }

    final nextViaNode = nextVia == null
        ? null
        : (allNodes[nextVia] ?? storeNodes[nextVia]);
    final isNextTailcat = nextViaNode is TailcatNode;
    String? nextSshHost;
    if (node is SshNode) {
      final wasTailcat =
          allNodes[effectiveCurrentVia] is TailcatNode ||
          node.host == TailcatNode.displayHost;
      if (isNextTailcat) {
        nextSshHost = TailcatNode.displayHost;
      } else if (wasTailcat) {
        final hostCtrl = TextEditingController();
        final enteredHost = await context.showSheet<String>(
          title: libL10n.host,
          child: DisposeWith(
            notifiers: [hostCtrl],
            child: Input(
              controller: hostCtrl,
              label: libL10n.host,
              icon: Icons.dns_outlined,
            ),
          ),
          actions: [
            Btn.cancel(),
            Btn.ok(
              onTap: () {
                final h = hostCtrl.text.trim();
                if (h.isEmpty ||
                    !SshProxy.isValidHost(SshProxy.stripBrackets(h))) {
                  Toast.show(l10n.invalidHostFormat);
                  return;
                }
                context.popSheet(h);
              },
            ),
          ],
        );
        if (enteredHost == null || !mounted) return;
        nextSshHost = enteredHost;
      } else {
        nextSshHost = node.host;
      }
    }

    final viaChanged = nextVia != effectiveCurrentVia;
    final updatedNode = switch (node) {
      SshNode n => SshNode(
        id: n.id,
        name: n.name,
        ownerServerId: n.ownerServerId,
        host: nextSshHost ?? n.host,
        port: n.port,
        credentialId: n.credentialId,
        via: nextVia,
        legacyAlgorithms: n.legacyAlgorithms,
        controlPath: nextVia == null ? n.controlPath : null,
      ),
      MonitorNode n => MonitorNode(
        id: n.id,
        name: n.name,
        ownerServerId: n.ownerServerId,
        url: n.url,
        credentialId: n.credentialId,
        certSha256: viaChanged ? null : n.certSha256,
        allowInsecure: n.allowInsecure,
        via: nextVia,
      ),
      ProxyNode n => ProxyNode(
        id: n.id,
        name: n.name,
        ownerServerId: n.ownerServerId,
        type: n.type,
        host: n.host,
        port: n.port,
        credentialId: n.credentialId,
        via: nextVia,
      ),
      _ => node,
    };

    final nextOwned = Map<String, Node>.from(workingDraft.ownedNodes)
      ..[node.id] = updatedNode;
    // If an owned intermediate hop's upstream path changed, clear stale TLS
    // pins on any downstream owned MonitorNode traversing this hop.
    if (viaChanged) {
      bool traversesNode(String startId) {
        final seen = <String>{};
        String? cur = startId;
        while (cur != null && seen.add(cur)) {
          if (cur == node.id) return true;
          cur = (nextOwned[cur] ?? allNodes[cur])?.via;
        }
        return false;
      }

      for (final entry in nextOwned.entries.toList()) {
        final candidate = entry.value;
        if (candidate is MonitorNode &&
            candidate.id != node.id &&
            candidate.certSha256 != null &&
            candidate.via != null &&
            traversesNode(candidate.via!)) {
          nextOwned[entry.key] = MonitorNode(
            id: candidate.id,
            name: candidate.name,
            ownerServerId: candidate.ownerServerId,
            url: candidate.url,
            credentialId: candidate.credentialId,
            certSha256: null,
            allowInsecure: candidate.allowInsecure,
            via: candidate.via,
          );
        }
      }
    }
    final nextCleared = Set<String>.from(workingDraft.clearedPendingViaNodeIds)
      ..add(node.id);
    widget.onChanged(
      workingDraft
          .copyWith(
            ownedNodes: nextOwned,
            clearedPendingViaNodeIds: nextCleared,
          )
          .pruned(storeNodes),
    );
  }

  bool _isOwnedClosureSyncedWithStore(
    String startNodeId, {
    required Map<String, Node> allNodes,
    required Map<String, rc.Credential> allCreds,
    required Map<String, Node> storeNodes,
    required Map<String, rc.Credential> storeCreds,
  }) {
    final seen = <String>{};
    String? cur = startNodeId;
    while (cur != null && seen.add(cur)) {
      final draftNode = allNodes[cur];
      if (draftNode == null) return false;
      if (draftNode.isOwned) {
        final storedNode = storeNodes[cur];
        if (storedNode == null || storedNode != draftNode) return false;
      }
      if (draftNode.credentialId case final cid?) {
        final draftCred = allCreds[cid];
        if (draftCred == null) return false;
        if (draftCred.isOwned) {
          final storedCred = storeCreds[cid];
          if (storedCred == null || storedCred != draftCred) return false;
        }
      }
      cur = draftNode.via;
    }
    return true;
  }

  Future<void> _promoteNode(String nodeId) async {
    final preview = Stores.node.promotePreview(nodeId);
    final names = await showPromoteToSharedSheet(context, nodeId: nodeId);
    if (names == null || !mounted) return;
    try {
      ref.read(routeNodesProvider.notifier).promote(nodeId, names: names);
      final promotedNodeIds = {
        for (final item in preview)
          if (!item.isCredential) item.id,
      };
      final promotedCredIds = {
        for (final item in preview)
          if (item.isCredential) item.id,
      };
      widget.onPromoted(promotedNodeIds, promotedCredIds);
      Toast.success(libL10n.success);
    } catch (e, s) {
      if (mounted) context.showErrSheet(e, s);
    }
  }

  Future<void> _openAddRoute(
    RouteDraftState baseDraft, {
    required String? viaNodeId,
  }) async {
    final updated = await showRouteItemEditorSheet(
      context,
      ref: ref,
      serverId: widget.serverId,
      draft: baseDraft,
      routeIndex: null,
      initialViaNodeId: viaNodeId,
      allowLocal:
          viaNodeId == null && LocalServer.isSupported && !widget.otherIsLocal,
      tailcatAvailable: widget.tailcatAvailable,
      persistedCredIdsWithPwd: widget.persistedCredIdsWithPwd,
    );
    if (updated != null && mounted) widget.onChanged(updated);
  }

  Future<void> _openEditRoute(RouteDraftState baseDraft, int index) async {
    final updated = await showRouteItemEditorSheet(
      context,
      ref: ref,
      serverId: widget.serverId,
      draft: baseDraft,
      routeIndex: index,
      allowLocal: LocalServer.isSupported && !widget.otherIsLocal,
      tailcatAvailable: widget.tailcatAvailable,
      persistedCredIdsWithPwd: widget.persistedCredIdsWithPwd,
    );
    if (updated != null && mounted) {
      final previousNodeId = index < baseDraft.routes.length
          ? baseDraft.routes[index].nodeId
          : null;
      final newNodeId = index < updated.routes.length
          ? updated.routes[index].nodeId
          : null;
      final wasSelected =
          _selectedRouteIndex == index ||
          (previousNodeId != null && _selectedVertexId == previousNodeId);
      widget.onChanged(updated);
      if (wasSelected && newNodeId != null) {
        _setSelectedVertex(newNodeId, routeIndex: index);
      }
    }
  }
}

/// Full-screen interactive topology canvas editor pushed from
/// `RouteEditorSection` (#2107).
class RouteCanvasPage extends ConsumerStatefulWidget {
  const RouteCanvasPage({
    super.key,
    required this.serverId,
    required this.initialDraft,
    required this.otherIsLocal,
    required this.tailcatAvailable,
    required this.persistedCredIdsWithPwd,
    required this.onPromoted,
    this.onDraftChanged,
  });

  final String serverId;
  final RouteDraftState initialDraft;
  final bool otherIsLocal;
  final bool tailcatAvailable;
  final Set<String> persistedCredIdsWithPwd;
  final void Function(Set<String> promotedNodeIds, Set<String> promotedCredIds)
  onPromoted;
  final ValueChanged<RouteDraftState>? onDraftChanged;

  @override
  ConsumerState<RouteCanvasPage> createState() => _RouteCanvasPageState();
}

class _RouteCanvasPageState extends ConsumerState<RouteCanvasPage> {
  late RouteDraftState _draft;
  String? _selectedVertexId;
  int? _selectedRouteIndex;

  @override
  void initState() {
    super.initState();
    _draft = widget.initialDraft;
  }

  void _updateDraft(RouteDraftState next) {
    setState(() => _draft = next);
    widget.onDraftChanged?.call(next);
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
    final merged = _draft.mergedMaps(
      serverId: widget.serverId,
      storeNodes: storeNodes,
      storeCreds: storeCreds,
    );

    return Scaffold(
      appBar: CustomAppBar(
        title: Text(l10n.routeCanvasTitle),
        actions: [
          Btn.icon(
            icon: const Icon(Icons.playlist_add_check_outlined),
            text: l10n.routeBatchApply,
            onTap: _draft.routes.isEmpty
                ? null
                : () => showRouteBatchApplySheet(
                    context,
                    ref: ref,
                    sourceServerId: widget.serverId,
                    sourceDraft: _draft,
                  ),
          ),
          Btn.icon(
            icon: const Icon(Icons.add),
            text: l10n.routeAddRoute,
            onTap: () async {
              final updated = await showRouteItemEditorSheet(
                context,
                ref: ref,
                serverId: widget.serverId,
                draft: _draft,
                routeIndex: null,
                allowLocal: LocalServer.isSupported && !widget.otherIsLocal,
                tailcatAvailable: widget.tailcatAvailable,
                persistedCredIdsWithPwd: widget.persistedCredIdsWithPwd,
              );
              if (updated != null && mounted) {
                _updateDraft(updated);
              }
            },
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: RouteTopologyCanvas(
              serverId: widget.serverId,
              draft: _draft,
              otherIsLocal: widget.otherIsLocal,
              tailcatAvailable: widget.tailcatAvailable,
              persistedCredIdsWithPwd: widget.persistedCredIdsWithPwd,
              expanded: true,
              selectedVertexId: _selectedVertexId,
              onSelectedVertexChanged: (id) =>
                  setState(() => _selectedVertexId = id),
              selectedRouteIndex: _selectedRouteIndex,
              onSelectedRouteChanged: (idx) =>
                  setState(() => _selectedRouteIndex = idx),
              onChanged: _updateDraft,
              onPromoted: (promotedNodes, promotedCreds) {
                widget.onPromoted(promotedNodes, promotedCreds);
                final stripped = _draft.copyWith(
                  ownedNodes: {
                    for (final e in _draft.ownedNodes.entries)
                      if (!promotedNodes.contains(e.key)) e.key: e.value,
                  },
                  ownedCredentials: {
                    for (final e in _draft.ownedCredentials.entries)
                      if (!promotedCreds.contains(e.key)) e.key: e.value,
                  },
                );
                _updateDraft(stripped);
              },
            ),
          ),
          if (_draft.routes.isNotEmpty)
            SafeArea(
              top: false,
              child: Container(
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(
                      color: Hairline.color(context),
                      width: Hairline.thickness,
                    ),
                  ),
                ),
                height: 54,
                child: ReorderableListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  buildDefaultDragHandles: false,
                  itemCount: _draft.routes.length,
                  onReorderItem: (oldIndex, newIndex) {
                    final next = List<ServerRoute>.from(_draft.routes);
                    final moved = next.removeAt(oldIndex);
                    next.insert(newIndex, moved);
                    if (_selectedRouteIndex case final sel?) {
                      if (sel == oldIndex) {
                        _selectedRouteIndex = newIndex;
                      } else if (oldIndex < sel && newIndex >= sel) {
                        _selectedRouteIndex = sel - 1;
                      } else if (oldIndex > sel && newIndex <= sel) {
                        _selectedRouteIndex = sel + 1;
                      }
                    }
                    _updateDraft(_draft.copyWith(routes: next));
                  },
                  itemBuilder: (ctx, i) {
                    final r = _draft.routes[i];
                    final n = merged.nodesById[r.nodeId];
                    final baseLabel = n == null
                        ? r.nodeId
                        : RouteDraftState.describeNode(
                            n,
                            allCreds: merged.credsById,
                            tsAccounts: tsAccounts,
                            serversById: serversById,
                          );
                    final hopSummary = n == null
                        ? null
                        : RouteDraftState.hopChainSummary(
                            n,
                            allNodes: merged.nodesById,
                            allCreds: merged.credsById,
                            tsAccounts: tsAccounts,
                            serversById: serversById,
                          );
                    final label = hopSummary == null
                        ? baseLabel
                        : '$baseLabel · $hopSummary';
                    final isSelected = _selectedRouteIndex == i;
                    return Padding(
                      key: ValueKey('canvas-strip-$i-${r.nodeId}'),
                      padding: const EdgeInsets.only(right: 8),
                      child: ReorderableDragStartListener(
                        index: i,
                        child: InputChip(
                          avatar: Text('#${i + 1}', style: UIs.text11Bold),
                          label: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: r.enabled ? null : UIs.textGrey,
                          ),
                          selected: isSelected,
                          onPressed: () {
                            if (isSelected) {
                              final next = List<ServerRoute>.from(
                                _draft.routes,
                              );
                              next[i] = ServerRoute(
                                nodeId: r.nodeId,
                                enabled: !r.enabled,
                              );
                              _updateDraft(_draft.copyWith(routes: next));
                            } else {
                              setState(() {
                                _selectedVertexId = r.nodeId;
                                _selectedRouteIndex = i;
                              });
                            }
                          },
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CanvasDotGridPainter extends CustomPainter {
  const _CanvasDotGridPainter({required this.dotColor});

  final Color dotColor;

  @override
  void paint(Canvas canvas, Size size) {
    const spacing = 18.0;
    final paint = Paint()
      ..color = dotColor
      ..style = PaintingStyle.fill;
    for (var y = spacing / 2; y < size.height; y += spacing) {
      for (var x = spacing / 2; x < size.width; x += spacing) {
        canvas.drawCircle(Offset(x, y), 1.0, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CanvasDotGridPainter oldDelegate) =>
      oldDelegate.dotColor != dotColor;
}

class _RouteTopologyEdgePainter extends CustomPainter {
  const _RouteTopologyEdgePainter({
    required this.layout,
    required this.highlightedRoutes,
    required this.primaryColor,
    required this.outlineColor,
    required this.errorColor,
  });

  final RouteCanvasLayout layout;
  final Set<int> highlightedRoutes;
  final Color primaryColor;
  final Color outlineColor;
  final Color errorColor;

  @override
  void paint(Canvas canvas, Size size) {
    final byId = {for (final v in layout.vertices) v.id: v};

    for (final edge in layout.edges) {
      final from = byId[edge.fromId];
      final to = byId[edge.toId];
      if (from == null || to == null) continue;

      final isHighlighted =
          highlightedRoutes.isNotEmpty &&
          edge.routeIndices.any(highlightedRoutes.contains);
      final isError = edge.isPending || edge.isCycle;

      final color = isError
          ? errorColor
          : isHighlighted
          ? primaryColor
          : edge.enabled
          ? primaryColor.withValues(alpha: 0.58)
          : outlineColor.withValues(alpha: 0.42);
      final strokeWidth = isHighlighted ? 2.4 : 1.6;
      final dashed = isError || !edge.enabled;

      final path = RouteCanvasLayout.buildEdgePath(edge);
      final paint = Paint()
        ..color = color
        ..strokeWidth = strokeWidth
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;

      if (dashed) {
        _drawDashedPath(canvas, path, paint);
      } else {
        canvas.drawPath(path, paint);
      }

      final end = edge.end;
      final arrowPaint = Paint()
        ..color = color
        ..style = PaintingStyle.fill;
      const arrowLen = 7.0;
      const arrowHalf = 3.5;
      final arrow = Path()
        ..moveTo(end.dx, end.dy)
        ..lineTo(end.dx - arrowLen, end.dy - arrowHalf)
        ..lineTo(end.dx - arrowLen, end.dy + arrowHalf)
        ..close();
      canvas.drawPath(arrow, arrowPaint);
    }
  }

  void _drawDashedPath(Canvas canvas, Path path, Paint paint) {
    const dashLen = 6.0;
    const gapLen = 4.0;
    for (final metric in path.computeMetrics()) {
      var dist = 0.0;
      while (dist < metric.length) {
        final next = math.min(dist + dashLen, metric.length);
        canvas.drawPath(metric.extractPath(dist, next), paint);
        dist = next + gapLen;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RouteTopologyEdgePainter oldDelegate) =>
      oldDelegate.layout != layout ||
      oldDelegate.highlightedRoutes != highlightedRoutes ||
      oldDelegate.primaryColor != primaryColor ||
      oldDelegate.outlineColor != outlineColor ||
      oldDelegate.errorColor != errorColor;
}

final class _CanvasVertexAction {
  const _CanvasVertexAction(this.kind, {this.routeIndex});

  final _CanvasVertexActionKind kind;
  final int? routeIndex;
}

enum _CanvasVertexActionKind {
  editRoute,
  editSharedNode,
  rewireVia,
  addRouteVia,
  toggleEnabled,
  moveUp,
  moveDown,
  promote,
  deleteRoute,
}

sealed class _RewireChoice {
  const _RewireChoice();
}

final class _RewireDirect extends _RewireChoice {
  const _RewireDirect();
}

final class _RewireToNode extends _RewireChoice {
  const _RewireToNode(this.nodeId);
  final String nodeId;
}

final class _RewirePickServer extends _RewireChoice {
  const _RewirePickServer();
}
