part of 'tab.dart';

extension _Bar on _ServerPageState {
  /// The tag filter and the way to add a server, in the strip every other tab
  /// has: a switcher on the left that opens the rest in a sheet, buttons on
  /// the right.
  ///
  /// It was a pill floating over the grid, which withdrew on a timer and came
  /// back on a tap. That is one more thing to know about this tab than about
  /// any of the others, and the add button had to float with it — so the two
  /// controls this page has were both somewhere that had to be discovered.
  ///
  /// [SessionTabBar.height] rather than a bar of its own measurements: the
  /// strips are read as one line down the app, and a taller one here would
  /// shift the page contents by that much on every switch between tabs.
  PreferredSizeWidget _buildTagBar(
    StatusCardItem? openItem,
    List<StatusCardItem> filtered,
  ) {
    if (_selecting) return _buildSelectionBar(filtered);
    final narrow = !_opensInPlace(context);
    return PreferredSizeListenBuilder(
      listenable: Listenable.merge([
        _tags,
        _tag,
        _kinds,
        _sortVersion,
        _autoDensity,
      ]),
      preferSize: const Size.fromHeight(SwitcherBar.height),
      builder: () {
        if (narrow) {
          return SwitcherBar(
            leading: openItem == null
                ? null
                : SwitcherBar.back(onTap: _closeDetail),
            search: openItem == null ? _search : null,
            switcher: openItem == null
                ? _buildTagSwitcher()
                : _buildItemSwitcher(openItem, filtered),
            actions: openItem == null
                ? [_densityAction(filtered), ..._listActions()]
                : _openItemActions(openItem),
          );
        }
        if (openItem case final ServerCardItem serverItem) {
          return _buildWideServerDetailBar(
            serverItem,
            filtered,
            height: SessionTabBar.height,
          );
        }
        return WindowControlsInset(
          safeArea: true,
          child: SizedBox(
            height: SessionTabBar.height,
            child: InlineSearchBar(
              controller: _search,
              child: LayoutBuilder(
                builder: (_, cons) => Row(
                  children: [
                    if (openItem != null) SwitcherBar.back(onTap: _closeDetail),
                    Expanded(
                      child: openItem == null
                          ? _buildTagSwitcher()
                          : _buildItemSwitcher(openItem, filtered),
                    ),
                    if (openItem == null)
                      _buildDensityControl(filtered, room: cons.maxWidth),
                    for (final action in openItem == null
                        ? _listActions()
                        : _openItemActions(openItem))
                      action.button(),
                    const SizedBox(width: 7),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// Dedicated wide-screen top bar when a server detail view is open:
  /// back arrow, tinted OS mark, 2-line host identity (name + latency pill +
  /// OS/kernel/uptime summary), `Focus | 2×2` and `Live | 1h | 24h | 7d`
  /// segmented pills, refresh, and server actions.
  Widget _buildWideServerDetailBar(
    ServerCardItem openItem,
    List<StatusCardItem> filtered, {
    required double height,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final id = openItem.id;
    return WindowControlsInset(
      safeArea: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: scheme.outlineVariant.withValues(alpha: 0.3),
              width: 0.8,
            ),
          ),
        ),
        child: SizedBox(
          height: height,
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.12,
            child: Consumer(
              builder: (_, innerRef, _) {
                final srv = innerRef.watch(serverProvider(id));
                final mode = innerRef.watch(detailChartModeProvider(id));
                final range = innerRef.watch(detailRangeProvider(id));
                final ss = srv.status;
                final osName = ss.more[StatusCmdType.sys]?.trim();
                final kernel = ss.kernel?.trim();
                final uptime = ss.more[StatusCmdType.uptime]?.trim();
                final metaParts = <String>[
                  if (osName != null && osName.isNotEmpty) osName,
                  if (kernel != null && kernel.isNotEmpty) kernel,
                  if (uptime != null && uptime.isNotEmpty) 'Up $uptime',
                  if (srv.agentVersion case final v? when v.isNotEmpty)
                    'monitor v$v',
                ];
                final latency = srv.latencyMs;
                final latencyColor = latency != null && latency >= 250
                    ? StatePalette.warn
                    : StatePalette.running;
                final markColor = serverStateDot(srv);
                final distMark = distIcon(id, size: 17);
                final initial = (osName != null && osName.isNotEmpty
                        ? osName[0]
                        : openItem.name.isNotEmpty
                        ? openItem.name[0]
                        : 'S')
                    .toUpperCase();
                final showPills = _detailBarHostsControls;
                final canMatrix = serverDetailCanMatrix(srv);

                return Row(
                  children: [
                    SwitcherBar.back(onTap: _closeDetail),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () => _showItemSheet(filtered, openItem),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 28,
                                  height: 28,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: markColor.withValues(
                                      alpha: context.isDark ? 0.18 : 0.13,
                                    ),
                                    borderRadius: BorderRadius.circular(7),
                                  ),
                                  child: distMark ??
                                      Text(
                                        initial,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          color: markColor,
                                        ),
                                      ),
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Flexible(
                                            child: Text(
                                              openItem.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 13.5,
                                                height: 1.12,
                                                fontWeight: FontWeight.w700,
                                                color: scheme.onSurface,
                                              ),
                                            ),
                                          ),
                                          if (latency != null) ...[
                                            const SizedBox(width: 6),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 5.5,
                                                    vertical: 1,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: latencyColor.withValues(
                                                  alpha: 0.15,
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(5),
                                              ),
                                              child: Text(
                                                '${latency}ms',
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  height: 1.15,
                                                  fontWeight: FontWeight.w700,
                                                  color: latencyColor,
                                                  fontFeatures: kTabularFigures,
                                                ),
                                              ),
                                            ),
                                          ],
                                          const SizedBox(width: 4),
                                          Icon(
                                            Icons.expand_more,
                                            size: 15,
                                            color: scheme.outline,
                                          ),
                                        ],
                                      ),
                                      if (metaParts.isNotEmpty) ...[
                                        const SizedBox(height: 1),
                                        Text(
                                          metaParts.join(' · '),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: UIs.text11Grey.copyWith(
                                            fontSize: 10.5,
                                            height: 1.15,
                                            fontFeatures: kTabularFigures,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (showPills) ...[
                      if (canMatrix) ...[
                        const SizedBox(width: 8),
                        _TopBarSegmentedPill<DetailChartMode>(
                          items: [
                            (
                              value: DetailChartMode.focus,
                              label: 'Focus',
                              enabled: true,
                            ),
                            (
                              value: DetailChartMode.matrix,
                              label: '2×2',
                              enabled: true,
                            ),
                          ],
                          selected: mode,
                          onSelected: (next) => innerRef
                              .read(detailChartModeProvider(id).notifier)
                              .setMode(next),
                        ),
                      ],
                      const SizedBox(width: 8),
                      _TopBarSegmentedPill<HistoryRange?>(
                        items: [
                          for (final r in const [
                            HistoryRange.live,
                            HistoryRange.h1,
                            HistoryRange.h24,
                            HistoryRange.d7,
                          ])
                            (
                              value: r,
                              label: r.label,
                              enabled: r.blockOn(srv) == null,
                            ),
                        ],
                        selected: range,
                        onSelected: (next) {
                          if (next == null) return;
                          if (next.blockOn(srv) case final block?) {
                            Toast.show(block.message);
                            return;
                          }
                          innerRef
                              .read(detailRangeProvider(id).notifier)
                              .select(next);
                        },
                        trailing: Semantics(
                          button: true,
                          label: libL10n.custom,
                          child: Material(
                            color: range == null
                                ? scheme.primary.withValues(
                                    alpha: context.isDark ? 0.2 : 0.12,
                                  )
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(6.5),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(6.5),
                              onTap: () => innerRef
                                  .read(
                                    detailRangePickerRequestProvider(
                                      id,
                                    ).notifier,
                                  )
                                  .request(),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 3,
                                ),
                                child: Icon(
                                  Icons.date_range,
                                  size: 14,
                                  color: range == null
                                      ? scheme.primary
                                      : scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                    ],
                    BarAction(
                      icon: Icons.refresh,
                      label: libL10n.refresh,
                      onTap: () => unawaited(
                        innerRef
                            .read(serverConnectionsProvider)
                            .refresh(spi: srv.spi),
                      ),
                    ).button(),
                    for (final action in _openItemActions(openItem))
                      action.button(),
                    const SizedBox(width: 7),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  /// Whether the wide bar carries the detail's `Focus | 2×2` and range pills.
  /// Decided here once, for the bar and the detail under it, so the two never
  /// both hide them.
  bool get _detailBarHostsControls =>
      _opensInPlace(context) && serverDetailTopBarHasControls(context);

  List<BarAction> _openItemActions(StatusCardItem openItem) => switch (openItem) {
    ServerCardItem(:final spi) => [
      for (final action in ServerPageAction.of(
        context,
        spi,
        onDeleted: _closeDetail,
      ))
        BarAction(icon: action.icon, label: action.label, onTap: action.onTap),
    ],
    BmcCardItem(:final target) => [
      BarAction(
        icon: Icons.refresh,
        label: libL10n.refresh,
        onTap: () => unawaited(ref.read(bmcProvider(target.id).notifier).refresh()),
      ),
      BarAction(
        icon: Icons.edit_outlined,
        label: libL10n.edit,
        onTap: () => unawaited(
          BmcTargetEditPage.route.go(
            context,
            args: BmcTargetEditArgs(target: target),
          ),
        ),
      ),
      BarAction(
        icon: Icons.delete_outline,
        label: libL10n.delete,
        onTap: () => unawaited(_deleteBmcTarget(target)),
      ),
    ],
    UptimerCardItem(:final monitor) => [
      BarAction(
        icon: Icons.refresh,
        label: libL10n.refresh,
        onTap: () => unawaited(
          ref.read(uptimerDetailProvider(monitor.id).notifier).refresh(),
        ),
      ),
      BarAction(
        icon: Icons.edit_outlined,
        label: libL10n.edit,
        onTap: () => unawaited(
          UptimerEditPage.route.go(
            context,
            args: UptimerEditArgs(
              config: ref.read(uptimerProvider).configs[monitor.id],
              card: monitor,
            ),
          ),
        ),
      ),
      BarAction(
        icon: Icons.delete_outline,
        label: libL10n.delete,
        onTap: () => unawaited(_deleteUptimerMonitor(monitor)),
      ),
    ],
  };

  /// How much of each machine the list draws.
  ///
  /// A real control where the bar has room for one — four positions with the
  /// current one filled, so what the other three are is visible rather than
  /// something to go looking for. Where it has not, the same four are a sheet
  /// behind a button, which is what the tag and the sort already do.
  Widget _buildDensityControl(
    List<StatusCardItem> items, {
    required double room,
  }) {
    final stored = ServerDensityPref.of(_tag.value);

    // Room for four labelled positions, the switcher beside them and the four
    // buttons after them. Below it the labels are what would have to shrink,
    // and a segmented control with no labels is four unexplained icons.
    if (room < 820) return _densityAction(items).button();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 7),
      child: SegmentedTabs<ServerListDensity>(
        collapse: true,
        segments: [
          for (final density in ServerListDensity.values)
            SegmentedTab(
              value: density,
              label: density.label,
              icon: density.icon,
            ),
        ],
        selected: stored,
        onSelected: _setDensity,
      ),
    );
  }

  /// The density as a button that opens the four as a sheet, which is what
  /// the tag and the sort already do.
  BarAction _densityAction(List<StatusCardItem> items) {
    final resolved = _resolvedDensity(ServerDensityPref.of(_tag.value), items);
    return BarAction(
      icon: resolved.icon,
      label: resolved.label,
      onTap: () => _showDensitySheet(items),
    );
  }

  /// How much larger than drawn the list's text is, which is what rules a
  /// tile out: the page's own scale, asked of the size a tile's name is.
  ///
  /// The system's share counts. It was the setting alone, so a phone set to
  /// large text was still given tiles its names did not fit in.
  double get _textScale =>
      ServerTextScale.of(context).scale(ServerCardSizes.name) /
      ServerCardSizes.name;

  /// What [stored] comes to, for the bar — which is not where the list is
  /// measured.
  ///
  /// For [ServerListDensity.auto] that is the grid's own answer when it has
  /// given one, since it is decided by how big the list is and only the grid
  /// knows. Before that — the globe is up, so there has been no grid — the
  /// window stands in for the list: the same question of a box a bar or two
  /// taller.
  ServerListDensity _resolvedDensity(
    ServerListDensity stored,
    List<StatusCardItem> items,
  ) {
    if (stored == ServerListDensity.auto) {
      if (items.length <= 1) return ServerListDensity.cards;
      if (_autoDensity.value case final known?) return known;
    }
    final tagOrder = ref.read(tagRegistryProvider(TagScope.server)).allNames;
    final groups = ServerListGrouping.of(_tag.value) == ServerListGrouping.tag
        ? groupByTag(items, (item) => item.tags, tagOrder: tagOrder)
              .map((g) => g.items)
              .toList()
        : null;
    final folded = Stores.setting.collapseUIDefault.fetch();
    final unfolded = ServerCardExpanded.reader;
    final uptimer = ref.read(uptimerProvider);
    final textScale = _textScale;
    final viewport = _lastGridViewport ?? MediaQuery.sizeOf(context);
    return stored.resolveItems(
      items,
      groups: groups,
      textScale: textScale,
      viewport: viewport,
      rowsHeader: _rowsHeaderExtent(
        viewport.width,
        StatusLayoutPref.current,
        items,
      ),
      folded: folded,
      uptimerHasBanner: uptimer.hasBanner,
      heightOf: (item) => _cardHeightOf(
        item,
        folded: folded,
        unfolded: unfolded,
        textScale: textScale,
        uptimer: uptimer,
      ),
    );
  }

  /// Tells the bar what `auto` came to, once the frame that found out is over.
  ///
  /// Coalesces multiple layout passes in the same frame so an earlier callback
  /// never overwrites a newer result.
  void _publishAuto(ServerListDensity? auto) {
    _pendingAuto = auto;
    if (_autoPublishScheduled) return;
    if (_autoDensity.value == auto) return;
    _autoPublishScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _autoPublishScheduled = false;
      if (mounted && _autoDensity.value != _pendingAuto) {
        _autoDensity.value = _pendingAuto;
      }
    });
  }

  void _setDensity(ServerListDensity density) {
    ServerDensityPref.put(_tag.value, density);
    _sortVersion.notify();
  }

  Widget _buildTagSwitcher() {
    final tags = _tags.value;
    return tagSwitcherLabel(
      tags: tags,
      current: _tag.value,
      kinds: _kinds.value,
      // Opens even with no tags anywhere so the user can create or manage tags.
      onTap: _showTagSheet,
    );
  }

  /// Which machine is open, as the one control the detail needs of its own.
  ///
  /// The same shape the terminal tab's switcher has — position, name, chevron
  /// — because it answers the same question: this is one of several, and here
  /// is how to reach the others. The column beside the card is the same list;
  /// this is what is left of it where there is no room for one.
  Widget _buildItemSwitcher(
    StatusCardItem openItem,
    List<StatusCardItem> filtered,
  ) {
    final at = filtered.indexWhere((i) => i.cardKey == openItem.cardKey);

    return SessionSwitcherLabel(
      name: openItem.name,
      position: at < 0 ? null : at + 1,
      total: filtered.length,
      icon: switch (openItem) {
        ServerCardItem() => BoxIcons.bx_server,
        BmcCardItem() => Icons.developer_board,
        UptimerCardItem(:final monitor) => uptimerTypeIcon(monitor.type),
      },
      onTap: () => _showItemSheet(filtered, openItem),
    );
  }

  /// What acts on the list rather than on one server in it.
  ///
  /// Built by the tag bar alone, so the globe button carries [_globeBtnKey]
  /// for the guide to point at. A second caller drawing these while the bar is
  /// mounted would need its own key: two widgets holding one `GlobalKey` at
  /// the same time is an exception rather than a bad layout.
  List<BarAction> _listActions() => [
    BarAction(icon: Icons.search, label: libL10n.search, onTap: _search.start),
    BarAction(
      icon: ServerSortOrder.of(_tag.value).icon,
      label: libL10n.sort,
      onTap: _showSortSheet,
    ),
    // Absent, not disabled, when the feature is off: a button that explains
    // itself by doing nothing is worse than one that is not offered.
    if (Stores.setting.globeEnabled.fetch())
      BarAction.listen(
        key: _globeBtnKey,
        listenable: _globe,
        build: (context) => BarAction(
          icon: _globe.value ? Icons.grid_view_rounded : Icons.public,
          label: l10n.globe,
          color: _globe.value ? Theme.of(context).colorScheme.primary : null,
          onTap: _toggleGlobe,
        ),
      ),
    BarAction(
      icon: Icons.fullscreen,
      label: l10n.fullScreen,
      onTap: _enterFullScreen,
    ),
    BarAction.menu(
      icon: Icons.add,
      label: libL10n.add,
      menu: _addServerMenu,
    ),
  ];

  /// Starts the wait before [_maybeShowGlobeGuide], if there is anything to
  /// wait for.
  ///
  /// The two conditions checked here are the ones that do not change by
  /// waiting — the guide has been seen, or the feature is off — so a launch
  /// that fails either never arms a timer at all.
  void _scheduleGlobeGuide() {
    if (Stores.setting.globeGuided.fetch()) return;
    if (!Stores.setting.globeEnabled.fetch()) return;
    // Long enough for the launch notices to be up if there are any, so the
    // `isCurrent` check below has something to see. They are dialogs on the
    // root navigator and the guide draws above every route, so it would cover
    // one rather than wait for it.
    _globeGuideTimer = Timer(
      const Duration(seconds: 2),
      () => unawaited(_maybeShowGlobeGuide()),
    );
  }

  /// Points at the globe button, once per install.
  ///
  /// The server tab looks finished without it: a grid of cards with a row of
  /// icons over them, one of which happens to replace the whole list with a
  /// sphere. Nothing about the icon says that, and a view mode nobody presses
  /// is a view mode that does not exist.
  ///
  /// Every early return here leaves the guide for the *next launch* rather
  /// than retrying — the same rule the tab strip's guide follows, and the
  /// reason this runs once from [initState] rather than from a build.
  Future<void> _maybeShowGlobeGuide() async {
    final flag = Stores.setting.globeGuided;
    if (!mounted) return;
    // Already using it. Being shown where the button that is already pressed
    // is reads as the app not knowing what is on screen.
    if (_globe.value) return;
    // One walkthrough per launch, and the tab strip's comes first: it is about
    // how to reach anything at all. On a fresh install that puts this on the
    // second launch, which is also when there is something to look at.
    if (!Stores.setting.navTabMenuGuided.fetch()) return;
    // Nothing to place on a globe, and nothing worth interrupting a first run
    // with.
    if (ref.read(serversProvider).serverOrder.isEmpty) return;
    if (ModalRoute.of(context)?.isCurrent != true) return;
    // The tab is kept alive behind the others, so the wait above can finish
    // after the user has moved on — and the overlay draws above every route,
    // so it would point at a button on a page nobody is looking at. Null is
    // "nobody said", which is this widget mounted outside the home page.
    final tab = ref.read(currentHomeTabProvider);
    if (tab != null && tab != AppTab.server) return;

    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    // Null when the button is not built — the actions row is gone in full
    // screen landscape.
    final spot = rectInOverlay(_globeBtnKey.currentContext, overlay);
    if (spot == null) return;

    await GuideOverlay.show(context, [
      GuideStep(body: context.l10n.globeGuide, spot: spot),
    ]);
    // At most one per install, and the open half of a funnel `globe.open`
    // closes. The guide exists because an icon that replaces the list with a
    // sphere explains nothing about itself; whether it works is whether the
    // installs that saw it are the ones that later pressed the button, and
    // every early return above leaves an install that never saw it.
    Diag.crumb(SbDiag.globe, 'guide');
    // Written when it has been seen through, not when it was scheduled.
    flag.put(true);
  }

  void _toggleGlobe() {
    final hasServers = _lastFiltered.any((i) => i is ServerCardItem);
    if (!_globe.value && !hasServers) {
      Toast.show(l10n.serverTabEmpty);
      return;
    }
    final on = !_globe.value;
    _globe.value = on;
    Stores.setting.serverPageGlobe.put(on);
    Diag.crumb(SbDiag.globe, on ? 'open' : 'close');
  }

  Widget _buildGlobe(List<StatusCardItem> filtered, {bool immersive = false}) {
    final serverIds = [
      for (final item in filtered)
        if (item is ServerCardItem) item.id,
    ];
    return SafeArea(
      key: const ValueKey('globe'),
      top: false,
      child: ServerGlobe(
        ids: serverIds,
        onTapServer: (spi) =>
            _onTapCard(context, ref.read(serverProvider(spi.id))),
        onEditServer: (spi) =>
            ServerEditPage.route.go(context, args: ServerEditArgs(spi)),
        action: immersive ? _buildGlobeExit() : null,
      ),
    );
  }

  /// The way back to the list, over the globe itself.
  ///
  /// The same icon the bar's toggle wears while the globe is up, because it is
  /// the same control — what is offered is the grid, and the icon says so.
  ///
  /// On a surface of its own rather than a bare icon: it sits over a sphere,
  /// a coastline or a card, and none of those is a background an icon reads
  /// against on its own.
  Widget _buildGlobeExit() {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerHigh.withValues(alpha: 0.92),
      elevation: 3,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: IconButton(
        icon: const Icon(Icons.close, size: 18),
        tooltip: libL10n.close,
        onPressed: _toggleGlobe,
      ),
    );
  }

  /// Says whether the globe is filling this tab.
  ///
  /// Called from a build and applied after the frame, which is the same shape
  /// `_syncFullscreenSystemUi` on the home page has and for the same reason:
  /// the answer is only knowable while laying the page out — it depends on the
  /// split, the filter and the toggle — and a provider must not be written to
  /// during a build.
  void _publishImmersive(bool on) {
    if (_immersive == on) return;
    _immersive = on;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(immersiveTabProvider.notifier).update(AppTab.server, wants: on);
    });
  }
}

class _TopBarSegmentedPill<T> extends StatelessWidget {
  const _TopBarSegmentedPill({
    required this.items,
    required this.selected,
    required this.onSelected,
    this.trailing,
  });

  final List<({T value, String label, bool enabled})> items;
  final T selected;
  final ValueChanged<T> onSelected;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = context.isDark;
    return Container(
      padding: const EdgeInsets.all(2.5),
      decoration: BoxDecoration(
        color: dark
            ? scheme.onSurface.withValues(alpha: 0.04)
            : scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.42),
          width: 0.85,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final item in items)
            () {
              final active = item.value == selected;
              final radius = BorderRadius.circular(6.5);
              return Semantics(
                button: true,
                selected: active,
                enabled: item.enabled,
                child: Material(
                  color: active
                      ? scheme.primary.withValues(alpha: dark ? 0.2 : 0.12)
                      : Colors.transparent,
                  borderRadius: radius,
                  child: InkWell(
                    borderRadius: radius,
                    onTap: () => onSelected(item.value),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      child: Text(
                        item.label,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: active
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: active
                              ? scheme.primary
                              : item.enabled
                              ? scheme.onSurfaceVariant
                              : scheme.outline.withValues(alpha: 0.55),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }(),
          if (trailing case final tail?) ...[
            const SizedBox(width: 2),
            tail,
          ],
        ],
      ),
    );
  }
}
