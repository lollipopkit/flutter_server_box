part of 'tab.dart';

/// Scheme A left sidebar matching the Terminal and Snippet tabs: compact
/// `SearchPill` bar + 1px hairline, `Browsing` open-pane list with slot badges,
/// horizontal `TagOptionChip` strip, and `StatusSideTile` server list with
/// privacy-preserving hover address and 1-click split button.
final class _FileSideRail extends ConsumerWidget {
  const _FileSideRail({
    required this.sessions,
    required this.visiblePaneIds,
    required this.search,
    required this.tag,
    required this.canSplitMore,
    required this.transfersOpen,
    required this.onToggleTransfers,
    required this.onLocal,
    required this.onServer,
    required this.onFocusTab,
    required this.onShowInNewPane,
    required this.onClose,
  });

  final SessionTabsController<FileSession> sessions;
  final List<String> visiblePaneIds;
  final InlineSearchController search;
  final ValueNotifier<String> tag;
  final bool canSplitMore;
  final bool transfersOpen;
  final VoidCallback onToggleTransfers;
  final void Function(bool newPane) onLocal;
  final void Function(Spi spi, bool newPane) onServer;
  final void Function(int index) onFocusTab;
  final void Function(int index) onShowInNewPane;
  final void Function(int index) onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(serversProvider);
    final tagRegistry = ref.watch(tagRegistryProvider(TagScope.server));
    final transfers = ref.watch(fileTransferProvider).transfers;
    final activeTransferCount = transfers
        .where((t) => t.status != FileTransferStage.finished && t.error == null)
        .length;
    final hasTransferError = transfers.any((t) => t.error != null);
    final browsable = [
      for (final id in state.serverOrder)
        if (state.servers[id] case final spi? when _canBrowse(ref, spi)) spi,
    ];

    return ListenBuilder(
      listenable: Listenable.merge([sessions, search, tag]),
      builder: () {
        final needle = search.needle;
        final activeTag = tagRegistry.resolveFilter(tag.value);

        final tagCounts = <String, int>{};
        var ungroupedCount = 0;
        for (final spi in browsable) {
          final itemTags = spi.tags;
          if (itemTags == null || itemTags.isEmpty) {
            ungroupedCount++;
          } else {
            for (final t in itemTags.toSet()) {
              tagCounts[t] = (tagCounts[t] ?? 0) + 1;
            }
          }
        }
        final visibleTags = <String>[
          ...tagRegistry.enabledNames,
          for (final t in tagCounts.keys)
            if (tagRegistry.isEnabled(t) &&
                !tagRegistry.enabledNames.contains(t))
              t,
          if (!isAllTagFilter(activeTag) &&
              !isUngroupedTagFilter(activeTag) &&
              !tagRegistry.enabledNames.contains(activeTag) &&
              !tagCounts.containsKey(activeTag))
            activeTag,
        ];
        final showUngrouped =
            tagRegistry.hasUngroupedFilter &&
            (isUngroupedTagFilter(activeTag) ||
                (ungroupedCount > 0 &&
                    (visibleTags.isNotEmpty ||
                        ungroupedCount < browsable.length)));
        final showTagStrip =
            visibleTags.isNotEmpty ||
            showUngrouped ||
            tagRegistry.entries.isNotEmpty;

        final filtered = [
          for (final spi in browsable)
            if (matchesTagFilter(activeTag, spi.tags))
              if (needle.isEmpty ||
                  spi.name.toLowerCase().contains(needle) ||
                  SpiRouteQuery.displayAddrOf(spi).toLowerCase().contains(needle))
                spi,
        ];
        final scheme = Theme.of(context).colorScheme;
        final multiPane = visiblePaneIds.length > 1;
        final showDevice = needle.isEmpty && isAllTagFilter(activeTag);

        return Scaffold(
          appBar: CustomAppBar(
            title: SearchPill(
              controller: search.text,
              hint: libL10n.search,
              compact: true,
              onChanged: (v) => search.value = v.isEmpty ? null : v,
            ),
            actions: [
              if (!showTagStrip)
                Btn.icon(
                  text: l10n.tagManage,
                  icon: Icon(
                    Icons.tune_rounded,
                    size: 17,
                    color: scheme.onSurfaceVariant,
                  ),
                  onTap: () => unawaited(
                    showTagManagerSheet(context, scope: TagScope.server),
                  ),
                ),
              _GlobalTransfersButton(
                activeCount: activeTransferCount,
                hasError: hasTransferError,
                selected: transfersOpen,
                onTap: onToggleTransfers,
              ),
              const SizedBox(width: 4),
            ],
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(Hairline.thickness),
              child: Divider(
                height: Hairline.thickness,
                thickness: Hairline.thickness,
                color: Hairline.color(context),
              ),
            ),
          ),
          body: ListView(
            padding: context.padBottom(const EdgeInsets.fromLTRB(8, 8, 8, 16)),
            children: [
              if (sessions.tabs.isNotEmpty) ...[
                GroupTitle(
                  libL10n.browsing,
                  right: '${sessions.tabs.length}',
                  padding: const EdgeInsets.fromLTRB(8, 2, 8, 6),
                ),
                for (var i = 0; i < sessions.tabs.length; i++)
                  _buildOpenSessionTile(
                    context,
                    tab: sessions.tabs[i],
                    sessionIndex: i + 1,
                    multiPane: multiPane,
                  ),
              ],
              if (showDevice) ...[
                GroupTitle(
                  libL10n.device,
                  padding: EdgeInsets.fromLTRB(
                    8,
                    sessions.tabs.isEmpty ? 2 : 12,
                    8,
                    6,
                  ),
                ),
                StatusSideTile(
                  title: libL10n.device,
                  leadingWidth: 24,
                  leading: const SideRowMark(
                    child: Icon(Icons.smartphone, size: 14),
                  ),
                  trailingAction: canSplitMore
                      ? SideHoverButton(
                          icon: Icons.vertical_split_outlined,
                          tooltip: l10n.workspaceSplitRight,
                          onTap: () => onLocal(true),
                        )
                      : null,
                  showTrailingActionOnHover: true,
                  outerPadding: const EdgeInsets.only(bottom: 2),
                  contentPadding: const EdgeInsetsDirectional.fromSTEB(
                    9,
                    7,
                    6,
                    7,
                  ),
                  useSidebarTheme: true,
                  onTap: () => onLocal(false),
                  onMenu: (pos) => showContextMenu(
                    context,
                    [
                      ContextMenuAction(
                        icon: Icons.folder_open_outlined,
                        text: l10n.workspaceIntoFocused,
                        onTap: () => onLocal(false),
                      ),
                      if (canSplitMore)
                        ContextMenuAction(
                          icon: Icons.vertical_split_outlined,
                          text: l10n.workspaceNewPane,
                          onTap: () => onLocal(true),
                        ),
                    ],
                    title: pos == null ? libL10n.device : null,
                    at: pos,
                  ),
                ),
              ],
              GroupTitle(
                libL10n.servers,
                right: '${filtered.length}',
                padding: EdgeInsets.fromLTRB(
                  8,
                  (sessions.tabs.isEmpty && !showDevice) ? 2 : 12,
                  8,
                  6,
                ),
              ),
              if (showTagStrip)
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      spacing: 6,
                      children: [
                        TagOptionChip(
                          label: libL10n.all,
                          showHashPrefix: false,
                          compact: true,
                          selected: isAllTagFilter(activeTag),
                          onTap: () => tag.value = TagSwitcher.kDefaultTag,
                        ),
                        for (final t in visibleTags)
                          TagOptionChip(
                            label: t,
                            showHashPrefix: false,
                            compact: true,
                            selected: t == activeTag,
                            onTap: () => tag.value = t,
                          ),
                        if (showUngrouped)
                          TagOptionChip(
                            label: l10n.ungrouped,
                            leadingIcon: Icons.label_off_outlined,
                            showHashPrefix: false,
                            compact: true,
                            selected: isUngroupedTagFilter(activeTag),
                            onTap: () => tag.value = kUngroupedTag,
                          ),
                        Btn.icon(
                          text: l10n.tagManage,
                          icon: Icon(
                            Icons.tune_rounded,
                            size: 15,
                            color: scheme.onSurfaceVariant,
                          ),
                          onTap: () => unawaited(
                            showTagManagerSheet(
                              context,
                              scope: TagScope.server,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              if (filtered.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: EmptyPane(
                    icon: needle.isEmpty ? Icons.dns_outlined : Icons.search_off,
                    label: needle.isEmpty ? null : needle,
                  ),
                )
              else
                for (final spi in filtered) _buildServerRow(context, spi),
            ],
          ),
        );
      },
    );
  }

  Widget _buildOpenSessionTile(
    BuildContext context, {
    required SessionTab<FileSession> tab,
    required int sessionIndex,
    required bool multiPane,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final selected = sessions.index == sessionIndex;
    final slotIdx = visiblePaneIds.indexOf(tab.id);
    final isVisible = slotIdx >= 0;

    final mark = switch (tab.data) {
      LocalFileSession() => const Icon(Icons.smartphone, size: 14),
      ServerFileSession(:final spi) =>
        distIcon(spi.id, size: 15) ?? SideInitialMark(label: spi.name),
    };
    final ok = scheme.brightness == Brightness.dark
        ? const Color(0xFF34D399)
        : const Color(0xFF15803D);

    return ValBuilder(
      listenable: tab.data.pathNotifier,
      builder: (path) => StatusSideTile(
        key: ValueKey('open-${tab.id}'),
        title: tab.name,
        subtitle: path,
        monoSubtitle: true,
        leadingWidth: 24,
        leading: SideRowMark(
          selected: selected,
          badge: SideMarkDot(color: ok, ringed: false),
          child: mark,
        ),
        inlineBadge: multiPane && isVisible
            ? _SlotPill(slot: slotIdx + 1, active: selected)
            : null,
        trailingAction: SideHoverButton(
          icon: Icons.close,
          tooltip: libL10n.close,
          destructive: true,
          onTap: () => onClose(sessionIndex),
        ),
        showTrailingActionOnHover: true,
        showTrailingActionWhenSelected: true,
        liveBarColor: selected ? scheme.primary : null,
        outerPadding: const EdgeInsets.only(bottom: 2),
        contentPadding: const EdgeInsetsDirectional.fromSTEB(9, 7, 6, 7),
        useSidebarTheme: true,
        selected: selected,
        onTap: () => onFocusTab(sessionIndex),
        onMenu: (pos) => showContextMenu(
          context,
          [
            if (!isVisible && canSplitMore)
              ContextMenuAction(
                icon: Icons.vertical_split_outlined,
                text: l10n.workspaceNewPane,
                onTap: () => onShowInNewPane(sessionIndex),
              ),
            ContextMenuAction(
              icon: Icons.close,
              text: libL10n.close,
              destructive: true,
              onTap: () => onClose(sessionIndex),
            ),
          ],
          title: pos == null ? tab.name : null,
          at: pos,
        ),
      ),
    );
  }

  Widget _buildServerRow(BuildContext context, Spi spi) {
    return StatusSideTile(
      key: ValueKey('srv-${spi.id}'),
      title: spi.name,
      subtitle: SpiRouteQuery.displayAddrOf(spi),
      monoSubtitle: true,
      revealSubtitleOnHover: !SpiRouteQuery.isLocalServer(spi),
      leadingWidth: 24,
      leading: SideRowMark(
        child: distIcon(spi.id, size: 15) ?? SideInitialMark(label: spi.name),
      ),
      trailingAction: canSplitMore
          ? SideHoverButton(
              icon: Icons.vertical_split_outlined,
              tooltip: l10n.workspaceSplitRight,
              onTap: () => onServer(spi, true),
            )
          : null,
      showTrailingActionOnHover: true,
      outerPadding: const EdgeInsets.only(bottom: 2),
      contentPadding: const EdgeInsetsDirectional.fromSTEB(9, 7, 6, 7),
      useSidebarTheme: true,
      onTap: () => onServer(spi, false),
      onMenu: (pos) => showContextMenu(
        context,
        [
          ContextMenuAction(
            icon: Icons.folder_open_outlined,
            text: l10n.workspaceIntoFocused,
            onTap: () => onServer(spi, false),
          ),
          if (canSplitMore)
            ContextMenuAction(
              icon: Icons.vertical_split_outlined,
              text: l10n.workspaceNewPane,
              onTap: () => onServer(spi, true),
            ),
        ],
        title: pos == null ? spi.name : null,
        at: pos,
      ),
    );
  }
}
