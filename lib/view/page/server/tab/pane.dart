part of 'tab.dart';

extension _Pane on _ServerPageState {
  Widget _buildPanes({
    required List<StatusCardItem> filtered,
    required StatusCardItem? openItem,
    required StatusCardItem? heroItem,
    required Widget Function() grid,
  }) {
    // Wrap the sidebar list in a RepaintBoundary so sliding it in/out does
    // not repaint every tile on every frame. Keep `heroItem` as the active
    // fallback during the closing animation so a closing BMC detail stays on
    // its single `bmcProvider` session instead of starting `bmcSummaryProvider`.
    final column = heroItem == null
        ? const SizedBox.shrink()
        : RepaintBoundary(
            child: _buildServerColumn(filtered, openItem ?? heroItem),
          );
    // Built once per pane build (not inside `surfaceBuilder`), wrapped in a
    // RepaintBoundary so animating the pane width never reconstructs the detail
    // tree or invalidates its cached GPU layer on every frame.
    final detailChild = heroItem == null
        ? null
        : RepaintBoundary(child: _buildOpenDetail(heroItem));
    // Cache the non-morphing grid by width alone so folding `ServerStrip`
    // (which changes height each frame) does not rebuild it.
    final staticCardsByWidth = <double, Widget>{};

    return LayoutBuilder(
      builder: (_, outer) => PaneSettings.listenAll((width, collapsed) {
        final splitEnabled = heroItem != null && _opensInPlace(context);
        // Mirror `AdaptivePanes`'s own `roomForTwo` breakpoint & width clamp
        // so `detailChild` is laid out at its final resting width from frame 0
        // (including on 800..872pt windows where the rail leaves < 800pt).
        final roomForTwo =
            splitEnabled && outer.maxWidth >= AdaptivePanes.kSplitWidth;
        final maxList = (outer.maxWidth / 2).clamp(160.0, 520.0);
        final restingInset = roomForTwo && !collapsed
            ? width.clamp(160.0, maxList) + Hairline.thickness
            : 0.0;

        return AdaptivePanes.surface(
          enabled: splitEnabled,
          presence: _open,
          listWidth: width,
          onListWidthChanged: PaneSettings.saveWidth,
          collapsed: collapsed,
          onCollapsedChanged: PaneSettings.saveCollapsed,
          collapseTooltip: libL10n.fold,
          expandTooltip: libL10n.open,
          listBuilder: (_, _) => column,
          surfaceBuilder: (_, _) => LayoutBuilder(
            builder: (_, inner) {
              final t = _open.value;
              // Guard tiny `t` (e.g. first frame of `easeInOutCubic` ≈ 4e-6)
              // against floating-point division amplification.
              final pageInset = t > 0.01
                  ? (outer.maxWidth - inner.maxWidth) / t
                  : restingInset;
              final detailWidth = t >= 1
                  ? inner.maxWidth
                  : (outer.maxWidth - pageInset).clamp(0.0, outer.maxWidth);

              final cardsChild = staticCardsByWidth.putIfAbsent(
                outer.maxWidth,
                () => KeyedSubtree(
                  key: const ValueKey('cards'),
                  child: ClipRect(
                    child: OverflowBox(
                      alignment: Alignment.centerRight,
                      minWidth: outer.maxWidth,
                      maxWidth: outer.maxWidth,
                      child: grid(),
                    ),
                  ),
                ),
              );

              // Unify Server, BMC, and Uptimer transitions under ONE Stack
              // with constant keyed wrapper chains so:
              // 1. Opening/closing never unmounts the Grid during flight.
              // 2. Switching Server ↔ BMC/Uptimer keeps `DirectionalSwap`
              //    alive without losing its directional slide.
              // 3. `detailChild` keeps its exact resting width from frame 0 so
              //    `StatusElementFlight` flies along a straight line with zero
              //    layout shift.
              final cardsSlot = IgnorePointer(
                key: const ValueKey('cards_slot'),
                ignoring: heroItem != null && t > 0.05,
                child: FadeTransition(
                  opacity: heroItem != null
                      ? _cardsFadeOut
                      : kAlwaysCompleteAnimation,
                  child: cardsChild,
                ),
              );

              final detailSlot = detailChild == null
                  ? null
                  : IgnorePointer(
                      key: const ValueKey('detail_slot'),
                      ignoring: t < 0.15,
                      child: FadeTransition(
                        opacity: _detailFadeIn,
                        child: ColoredBox(
                          color: Theme.of(context).scaffoldBackgroundColor,
                          child: ClipRect(
                            child: OverflowBox(
                              alignment: Alignment.topRight,
                              minWidth: detailWidth,
                              maxWidth: detailWidth,
                              minHeight: inner.maxHeight,
                              maxHeight: inner.maxHeight,
                              child: detailChild,
                            ),
                          ),
                        ),
                      ),
                    );

              final showCards = !_detailShowing || heroItem == null;

              return Stack(
                fit: StackFit.expand,
                children: [
                  if (showCards) cardsSlot,
                  ?detailSlot,
                  if (heroItem case ServerCardItem(:final id))
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 0,
                      child: ServerOpenFuncBar(
                        id: id,
                        open: _open,
                        visible: _funcBarVisible,
                        topStrip: true,
                      ),
                    ),
                ],
              );
            },
          ),
        );
      }),
    );
  }

  Widget _buildServerColumn(
    List<StatusCardItem> filtered,
    StatusCardItem? openItem,
  ) {
    Widget tile(StatusCardItem item) => switch (item) {
      ServerCardItem(:final id) => Consumer(
        key: ValueKey(item.cardKey),
        builder: (_, ref, _) {
          final srv = ref.watch(serverProvider(id));
          final isOpen = item.cardKey == openItem?.cardKey;
          final sub = _serverSideSubtitle(srv);
          return ServerSideTile(
            spi: srv.spi,
            state: serverStateDot(srv),
            subtitle: sub,
            rich: true,
            selected: isOpen,
            onTap: isOpen ? null : () => _openDetail(item),
          );
        },
      ),
      BmcCardItem(:final target) => Consumer(
        key: ValueKey(item.cardKey),
        builder: (_, ref, _) {
          final isOpen = item.cardKey == openItem?.cardKey;
          // Reuse the open detail page's session instead of polling the same
          // BMC concurrently via `bmcSummaryProvider`.
          final Color dotColor;
          String? sub;
          if (isOpen) {
            final bmc = ref.watch(bmcProvider(target.id));
            dotColor = BmcCard.statusDotColorFromBmc(bmc);
            if (bmc.hasData) {
              sub = 'Redfish · ${bmcPowerText(bmc.powerState)}';
            }
          } else {
            final summary = ref.watch(bmcSummaryProvider(target.id));
            dotColor = BmcCard.statusDotColor(summary);
            if (summary.hasData) {
              sub = 'Redfish · ${bmcPowerText(summary.powerState)}';
            }
          }
          return StatusSideTile(
            title: target.name,
            subtitle: sub,
            dotColor: dotColor,
            selected: isOpen,
            onTap: isOpen ? null : () => _openDetail(item),
          );
        },
      ),
      UptimerCardItem(:final monitor) => StatusSideTile(
        key: ValueKey(item.cardKey),
        title: monitor.name,
        subtitle: [
          monitor.type.shortLabel,
          if (monitor.lastLatencyMs case final ms?) '${ms}ms',
        ].join(' · '),
        dotColor: uptimerStatusColor(monitor.status),
        selected: item.cardKey == openItem?.cardKey,
        onTap: item.cardKey == openItem?.cardKey
            ? null
            : () => _openDetail(item),
      ),
    };

    final tagOrder = ref.watch(
      tagRegistryProvider(TagScope.server).select((s) => s.allNames),
    );
    final scheme = Theme.of(context).colorScheme;
    final entries = <Object>[
      const Object(), // Header sentinel at index 0
      for (final group in groupByTag(
        filtered,
        (i) => i.tags,
        tagOrder: tagOrder,
      )) ...[
        ?group.label,
        ...group.items,
      ],
    ];
    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
      child: ListView.builder(
        padding: EdgeInsets.only(
          top: 6,
          bottom: 8 + MediaQuery.paddingOf(context).bottom,
        ),
        itemCount: entries.length,
        itemBuilder: (_, index) {
          if (index == 0) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 14, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      libL10n.server.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                        color: scheme.outline,
                      ),
                    ),
                  ),
                  Consumer(
                    builder: (_, innerRef, _) {
                      var online = 0;
                      for (final item in filtered) {
                        switch (item) {
                          case ServerCardItem(:final id):
                            final conn = innerRef.watch(
                              serverProvider(id).select((s) => s.conn),
                            );
                            if (conn == ServerConn.finished) online++;
                          case BmcCardItem(:final target):
                            final isOpen = item.cardKey == openItem?.cardKey;
                            final ok = isOpen
                                ? innerRef.watch(
                                    bmcProvider(target.id).select(
                                      (b) => b.hasData && b.failure == null,
                                    ),
                                  )
                                : innerRef.watch(
                                    bmcSummaryProvider(target.id).select(
                                      (b) => b.hasData && b.failure == null,
                                    ),
                                  );
                            if (ok) online++;
                          case UptimerCardItem(:final monitor):
                            if (monitor.status == UptimerMonitorStatus.up) {
                              online++;
                            }
                        }
                      }
                      return Text(
                        '$online/${filtered.length}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: scheme.outline,
                          fontFeatures: kTabularFigures,
                        ),
                      );
                    },
                  ),
                ],
              ),
            );
          }
          final entry = entries[index];
          if (entry is String) return SideBarSection(entry);
          return tile(entry as StatusCardItem);
        },
      ),
    );
  }

  static String? _serverSideSubtitle(ServerState srv) {
    if (serverDetailHasContent(srv)) {
      final cpu = srv.status.cpu.usedPercent();
      final memRaw = srv.status.mem.total > 0
          ? srv.status.mem.usedPercent
          : null;
      final mem = memRaw != null && memRaw.isFinite ? memRaw * 100 : null;
      final parts = <String>[
        if (cpu != null && cpu.isFinite) 'CPU ${ReadingFmt.pct(cpu)}',
        if (mem != null) 'MEM ${ReadingFmt.pct(mem)}',
      ];
      if (parts.isNotEmpty) return parts.join(' · ');
    }
    return null;
  }
}
