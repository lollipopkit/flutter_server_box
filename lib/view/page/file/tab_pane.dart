part of 'tab.dart';

/// Header for one visible pane in the wide multi-pane workspace.
///
/// Exact [CustomAppBar.appBarHeight] + 1px bottom [Hairline] so the top rule
/// runs continuously from the left rail across all open panes, while preserving
/// every backend action published through [FileSession.actions].
final class _FilePaneHeader extends ConsumerWidget {
  const _FilePaneHeader({
    required this.tab,
    required this.slot,
    required this.isActive,
    required this.showActiveRule,
    required this.canSplit,
    required this.canClosePane,
    required this.onTapHeader,
    required this.onSplitDuplicate,
    required this.onSplitLocal,
    required this.onSplitServer,
    required this.onClosePane,
  });

  final SessionTab<FileSession> tab;
  final int? slot;
  final bool isActive;
  final bool showActiveRule;
  final bool canSplit;
  final bool canClosePane;
  final VoidCallback onTapHeader;
  final VoidCallback onSplitDuplicate;
  final VoidCallback onSplitLocal;
  final void Function(Spi spi) onSplitServer;
  final VoidCallback onClosePane;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final hairline = Hairline.color(context);
    final servers = ref.watch(serversProvider);
    final browsable = [
      for (final id in servers.serverOrder)
        if (servers.servers[id] case final spi? when _canBrowse(ref, spi)) spi,
    ];

    final leadingMark = SideRowMark(
      selected: isActive,
      size: 22,
      child: switch (tab.data) {
        LocalFileSession() => const Icon(Icons.smartphone, size: 13),
        ServerFileSession(:final spi) =>
          distIcon(spi.id, size: 14) ?? SideInitialMark(label: spi.name),
      },
    );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTapHeader,
      child: SafeArea(
        bottom: false,
        child: WindowControlsInset(
          child: Stack(
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: CustomAppBar.appBarHeight,
                    child: LayoutBuilder(
                      builder: (context, cons) {
                        final maxInline = cons.maxWidth >= 440
                            ? 99
                            : cons.maxWidth >= 300
                            ? 2
                            : 0;
                        return Padding(
                          padding: const EdgeInsetsDirectional.fromSTEB(
                            11,
                            0,
                            6,
                            0,
                          ),
                          child: Row(
                            children: [
                              if (slot case final s?) ...[
                                _SlotPill(slot: s, active: isActive),
                                const SizedBox(width: 6),
                              ],
                              leadingMark,
                              const SizedBox(width: 7),
                              Expanded(
                                child: Text(
                                  tab.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: isActive
                                        ? FontWeight.w600
                                        : FontWeight.w500,
                                  ),
                                ),
                              ),
                              ListenBuilder(
                                listenable: tab.data.actions,
                                builder: () => _buildActionsRow(
                                  context,
                                  tab.data.actions.value,
                                  maxInline: maxInline,
                                ),
                              ),
                              if (canSplit)
                                ContextMenuButton(
                                  tooltip: l10n.workspaceSplitRight,
                                  actions: () => [
                                    ContextMenuAction(
                                      icon: Icons.vertical_split_outlined,
                                      text:
                                          '${l10n.workspaceNewPane} · ${tab.name}',
                                      note: tab.data.currentPath,
                                      onTap: onSplitDuplicate,
                                    ),
                                    ContextMenuAction(
                                      icon: Icons.smartphone,
                                      text: libL10n.device,
                                      onTap: onSplitLocal,
                                    ),
                                    for (final spi in browsable)
                                      ContextMenuAction(
                                        icon: Icons.dns_outlined,
                                        text: spi.name,
                                        onTap: () => onSplitServer(spi),
                                      ),
                                  ],
                                  child: Padding(
                                    padding: const EdgeInsets.all(6),
                                    child: Icon(
                                      Icons.vertical_split_outlined,
                                      size: 17,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              if (canClosePane)
                                Btn.icon(
                                  text: l10n.workspaceClosePane,
                                  icon: const Icon(Icons.close, size: 17),
                                  onTap: onClosePane,
                                ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  Divider(
                    height: Hairline.thickness,
                    thickness: Hairline.thickness,
                    color: hairline,
                  ),
                ],
              ),
              if (showActiveRule && isActive)
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  height: 2,
                  child: ColoredBox(color: scheme.primary),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActionsRow(
    BuildContext context,
    List<BarAction> rawActions, {
    required int maxInline,
  }) {
    // The transfer queue is global and sits once in the left rail bar; omit
    // per-pane duplicates so every pane bar carries only actions for itself.
    final actions = [
      for (final a in rawActions)
        if (a.key != kFileTransfersActionKey) a,
    ];
    if (actions.length <= maxInline) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [for (final action in actions) action.button()],
      );
    }

    final inline = actions.take(maxInline);
    final overflow = actions.skip(maxInline);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final action in inline) action.button(),
        ContextMenuButton(
          tooltip: libL10n.more,
          actions: () => [
            for (final action in overflow) ?action.menuItem(context),
          ],
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Icon(
              Icons.more_horiz,
              size: 18,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

/// Interactive 11px drag strip laid out in a [Stack] overlay directly over a
/// 1px pane seam so hit-testing works across the full 11px width without
/// adding any gap between panes.
final class _PaneSplitOverlayHandle extends StatefulWidget {
  const _PaneSplitOverlayHandle({
    super.key,
    required this.onActiveChanged,
    required this.onDragDelta,
  });

  final ValueChanged<bool> onActiveChanged;
  final ValueChanged<double> onDragDelta;

  @override
  State<_PaneSplitOverlayHandle> createState() =>
      _PaneSplitOverlayHandleState();
}

class _PaneSplitOverlayHandleState extends State<_PaneSplitOverlayHandle> {
  var _hovered = false;
  var _dragging = false;

  void _sync() => widget.onActiveChanged(_hovered || _dragging);

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.resizeColumn,
      onEnter: (_) {
        _hovered = true;
        _sync();
      },
      onExit: (_) {
        _hovered = false;
        _sync();
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragStart: (_) {
          _dragging = true;
          _sync();
        },
        onHorizontalDragUpdate: (d) => widget.onDragDelta(d.delta.dx),
        onHorizontalDragEnd: (_) {
          _dragging = false;
          _sync();
        },
        onHorizontalDragCancel: () {
          _dragging = false;
          _sync();
        },
      ),
    );
  }
}

final class _SlotPill extends StatelessWidget {
  const _SlotPill({required this.slot, required this.active});

  final int slot;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: active ? scheme.primaryContainer : scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        '#$slot',
        maxLines: 1,
        softWrap: false,
        style: TextStyle(
          fontFamily: 'monospace',
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
          color: active ? scheme.onPrimaryContainer : scheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
