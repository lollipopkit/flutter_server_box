part of 'tab.dart';

extension _Grid on _ServerPageState {
  /// What a row has between the list's padding (and Bento's card inset).
  double _rowInnerWidth(double width, StatusLayoutStyle style) =>
      width -
      MasonryList.kPadding.horizontal -
      (style == StatusLayoutStyle.bento ? 8.0 : 0.0);

  /// Height the column headings over `rows` take, or 0 where there are none:
  /// too narrow for columns, or no server rows for CPU / memory / disk to be
  /// the headings of.
  double _rowsHeaderExtent(
    double width,
    StatusLayoutStyle style,
    List<StatusCardItem> items,
  ) {
    if (_rowInnerWidth(width, style) < ServerCardSizes.rowNarrowBreakpoint) {
      return 0;
    }
    if (!items.any((i) => i is ServerCardItem)) return 0;
    // Its padding (4 + 2), the 28 row and the Crisp hairline.
    return 35;
  }

  EdgeInsets _scrollPadding(BuildContext context) =>
      MasonryList.kPadding.copyWith(
        bottom:
            MasonryList.kPadding.bottom + MediaQuery.paddingOf(context).bottom,
      );

  Widget _buildGrid(List<StatusCardItem> filtered, StatusCardItem? openItem) {
    final open = openItem != null;
    final heroKey = _heroId;
    final heroItem = heroKey == null
        ? null
        : filtered.firstWhereOrNull((i) => i.cardKey == heroKey);
    final tagOrder = ref.watch(
      tagRegistryProvider(TagScope.server).select((s) => s.allNames),
    );
    final groups = ServerListGrouping.of(_tag.value) == ServerListGrouping.tag
        ? groupByTag(filtered, (item) => item.tags, tagOrder: tagOrder)
        : null;
    final rowPositions = <String, RowCardPosition>{};
    if (groups == null) {
      for (var i = 0; i < filtered.length; i++) {
        rowPositions[filtered[i].cardKey] = RowCardPosition.of(
          i,
          filtered.length,
        );
      }
    } else {
      for (final g in groups) {
        for (var i = 0; i < g.items.length; i++) {
          rowPositions[g.items[i].cardKey] = RowCardPosition.of(
            i,
            g.items.length,
          );
        }
      }
    }
    ref.watch(
      uptimerProvider.select((s) => (s.signedIn, s.error, s.isLoading, s.page)),
    );
    final uptimer = ref.read(uptimerProvider);

    final spec = _GridSpec(
      filtered: filtered,
      heroItem: heroItem,
      stored: ServerDensityPref.of(_tag.value),
      style: StatusLayoutPref.current,
      gridFocus: ServerGridFocusPref.current,
      textScale: _textScale,
      folded: Stores.setting.collapseUIDefault.fetch(),
      groups: groups,
      itemGroups: groups?.map((g) => g.items).toList(),
      rowPositions: rowPositions,
      unfolded: ServerCardExpanded.reader,
      uptimer: uptimer,
      others: {},
    );

    final serverIds = [
      for (final item in filtered)
        if (item is ServerCardItem) item.id,
    ];
    final showUptimerErr =
        openItem == null && uptimer.signedIn && uptimer.error != null;

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (serverIds.isNotEmpty)
          ValBuilder(
            listenable: Stores.setting.serverOverview.listenable(),
            builder: (shown) => shown
                ? ServerStrip(
                    ids: serverIds,
                    openId: openItem?.cardKey,
                    open: _open,
                    style: spec.style,
                  )
                : UIs.placeholder,
          ),
        if (showUptimerErr)
          UptimerSyncErrorBanner(
            error: uptimer.error!,
            loading: uptimer.isLoading,
            onRetry: () => unawaited(
              ref.read(uptimerProvider.notifier).refresh(force: true),
            ),
          ),
        Expanded(
          child: _buildPanes(
            filtered: filtered,
            openItem: openItem,
            heroItem: heroItem,
            grid: () => _buildGridLayout(spec),
          ),
        ),
      ],
    );

    if (!isMobile) return body;
    return RefreshIndicator(
      onRefresh: _refreshAll,
      notificationPredicate: open
          ? (_) => false
          : defaultScrollNotificationPredicate,
      child: body,
    );
  }

  Widget _buildGridLayout(_GridSpec spec) {
    final hero = spec.heroItem != null;
    return LayoutBuilder(
      builder: (_, cons) {
        _heightCache.syncLayout(cons.biggest, spec.textScale);
        if (hero ? _heightCache.heroDensity : null case final held?) {
          return _buildGridContent(cons, held, spec);
        }
        final auto = _resolveDensityFor(
          ServerListDensity.auto,
          spec.filtered,
          groups: spec.itemGroups,
          viewport: cons.biggest,
          style: spec.style,
          textScale: spec.textScale,
          folded: spec.folded,
          unfolded: spec.unfolded,
          uptimer: spec.uptimer,
        );
        _heightCache.publishAuto(auto);
        final density = spec.stored == ServerListDensity.auto
            ? auto
            : _resolveDensityFor(
                spec.stored,
                spec.filtered,
                groups: spec.itemGroups,
                viewport: cons.biggest,
                style: spec.style,
                textScale: spec.textScale,
                folded: spec.folded,
                unfolded: spec.unfolded,
                uptimer: spec.uptimer,
              );
        _heightCache.heroDensity = hero ? density : null;
        return _buildGridContent(cons, density, spec);
      },
    );
  }

  Widget _buildGridContent(
    BoxConstraints cons,
    ServerListDensity density,
    _GridSpec spec,
  ) {
    final epoch = _heightCache.epoch;
    // Widgets of an earlier epoch report heights to a cache since invalidated.
    spec.others.removeWhere((k, _) => k.$3 != epoch);
    final rest = spec.others.putIfAbsent(
      (cons.maxWidth, density, epoch),
      () => {
        for (final item in spec.filtered)
          item.cardKey: _buildItemConsumer(
            item,
            density: density,
            style: spec.style,
            rowPosition:
                spec.rowPositions[item.cardKey] ?? RowCardPosition.single,
            gridFocus: spec.gridFocus,
            pageWidth: cons.maxWidth,
            expanded: spec.unfolded(item.id),
          ),
      },
    );

    final hasServers = spec.filtered.any((i) => i is ServerCardItem);
    final rowInnerWidth = _rowInnerWidth(cons.maxWidth, spec.style);
    final showRowsHeader =
        density == ServerListDensity.rows &&
        _rowsHeaderExtent(cons.maxWidth, spec.style, spec.filtered) > 0;
    final showGridFocusBar = density == ServerListDensity.grid && hasServers;

    Widget? topChrome;
    if (showRowsHeader) {
      topChrome = Padding(
        padding: EdgeInsets.fromLTRB(
          MasonryList.kPadding.left,
          4,
          MasonryList.kPadding.right,
          2,
        ),
        child: _StatusRowsHeader(
          style: spec.style,
          tag: _tag.value,
          availableWidth: rowInnerWidth,
          selecting: _selecting,
          onSortChanged: _sortVersion.notify,
        ),
      );
    } else if (showGridFocusBar) {
      topChrome = Padding(
        padding: EdgeInsets.fromLTRB(
          MasonryList.kPadding.left + 2,
          4,
          MasonryList.kPadding.right + 2,
          4,
        ),
        child: _GridFocusBar(
          style: spec.style,
          current: spec.gridFocus,
          onPick: ServerGridFocusPref.put,
        ),
      );
    }

    Widget buildList() {
      final groups = spec.groups;
      if (groups == null) {
        return _buildMasonry(
          spec.filtered,
          scrollable: true,
          rest: rest,
          cons: cons,
          density: density,
          spec: spec,
        );
      }
      return SingleChildScrollView(
        controller: _scrollController,
        padding: _scrollPadding(context),
        physics: const AlwaysScrollableScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (at, group) in groups.indexed) ...[
              ServerGroupHeading(
                label: group.label,
                items: group.items,
                first: at == 0,
              ),
              _buildMasonry(
                group.items,
                scrollable: false,
                rest: rest,
                cons: cons,
                density: density,
                spec: spec,
              ),
            ],
          ],
        ),
      );
    }

    if (topChrome == null) return buildList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        topChrome,
        Expanded(child: buildList()),
      ],
    );
  }

  Widget _buildGridCard(
    StatusCardItem item, {
    required Map<String, Widget> rest,
    required BoxConstraints cons,
    required ServerListDensity density,
    required _GridSpec spec,
  }) =>
      rest[item.cardKey] ??
      _buildItemConsumer(
        item,
        density: density,
        style: spec.style,
        rowPosition: spec.rowPositions[item.cardKey] ?? RowCardPosition.single,
        gridFocus: spec.gridFocus,
        pageWidth: cons.maxWidth,
        expanded: spec.unfolded(item.id),
      );

  AnimatedMasonry _buildMasonry(
    List<StatusCardItem> items, {
    required bool scrollable,
    required Map<String, Widget> rest,
    required BoxConstraints cons,
    required ServerListDensity density,
    required _GridSpec spec,
  }) => AnimatedMasonry(
    controller: scrollable ? _scrollController : null,
    scrollable: scrollable,
    padding: scrollable ? _scrollPadding(context) : EdgeInsets.zero,
    moveDuration: context.motion(_kOpenDuration),
    changeDuration: context.motion(Durations.medium2),
    columnWidth: switch (density) {
      ServerListDensity.grid =>
        spec.style == StatusLayoutStyle.crisp
            ? ServerCardSizes.gridColumnCrisp
            : ServerCardSizes.gridColumnBento,
      ServerListDensity.rows => double.infinity,
      _ => UIs.columnWidth,
    },
    spacing: switch (density) {
      ServerListDensity.grid => 7.0,
      ServerListDensity.rows => 0.0,
      _ => MasonryList.kSpacing,
    },
    memory: _gridMemory,
    children: [
      for (final item in items)
        _buildGridCard(
          item,
          rest: rest,
          cons: cons,
          density: density,
          spec: spec,
        ),
    ],
  );

  ServerListDensity _resolveDensityFor(
    ServerListDensity pref,
    List<StatusCardItem> items, {
    required List<List<StatusCardItem>>? groups,
    required Size viewport,
    required StatusLayoutStyle style,
    required double textScale,
    required bool folded,
    required bool Function(String id) unfolded,
    required UptimerState uptimer,
  }) => pref.resolveItems(
    items,
    groups: groups,
    textScale: textScale,
    viewport: viewport,
    rowsHeader: _rowsHeaderExtent(viewport.width, style, items),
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

  PowerState? _linkedBmcPower(ServerState srv) {
    if (srv.conn != ServerConn.failed) return null;
    final linked = ref.read(bmcTargetsProvider).forServer(srv.spi.id);
    if (linked == null || !linked.isComplete) return null;
    final summary = ref.read(bmcSummaryProvider(linked.id));
    return summary.failure == null && summary.hasData
        ? summary.powerState
        : null;
  }

  Object _cardHeightState(
    StatusCardItem item, {
    required bool folded,
    required bool Function(String id) unfolded,
    required UptimerState uptimer,
  }) => switch (item) {
    ServerCardItem(:final id) => () {
      final srv = ref.read(serverProvider(id));
      final notice = ServerNotice.onCard(
        srv,
        bmcPower: _linkedBmcPower(srv),
      );
      if (notice != null) {
        return ('notice', notice.kind, notice.mono.isNotEmpty);
      }
      final hasBody = serverCardHasBody(srv);
      if (!hasBody) return 'compact';
      final stale = serverCardStaleSince(srv) != null;
      final expanded = !folded && unfolded(id);
      final foot = serverHasOverMetric(srv.status);
      return ('body', stale, expanded, foot);
    }(),
    BmcCardItem(:final target) => () {
      final s = ref.read(bmcSummaryProvider(target.id));
      if (s.failure case final failure?) {
        final isCert = s.needsCertReview;
        final title = isCert ? l10n.bmcCert : bmcFailureText(failure, null);
        final detail = isCert
            ? bmcFailureText(failure, s.failureDetail)
            : s.failureDetail;
        final hasDetail =
            detail != null && detail.isNotEmpty && detail != title;
        return ('err', isCert, hasDetail);
      }
      if (!s.hasData) return 'compact';
      final model = s.topology?.system?.model?.trim();
      final hasModel = model != null && model.isNotEmpty;
      final health = s.topology?.system?.health;
      final healthAlert =
          health != null && health.isNotEmpty && health != 'OK';
      final isOff = s.powerState == PowerState.off;
      if (s.watts != null) {
        return ('watts', (isOff && hasModel) || healthAlert);
      }
      if (hasModel || healthAlert) return ('sub', hasModel, healthAlert);
      return 'compact';
    }(),
    UptimerCardItem(:final monitor) => uptimer.hasBanner(monitor.id),
  };

  double? _cardHeightOf(
    StatusCardItem item, {
    required bool folded,
    required bool Function(String id) unfolded,
    required double textScale,
    required UptimerState uptimer,
  }) {
    final factor = 1.0 + math.max(0.0, textScale - 1.0) * 0.35;
    final manuallyUnfolded =
        item is ServerCardItem && folded && unfolded(item.id);
    if (!manuallyUnfolded) {
      final state = _cardHeightState(
        item,
        folded: folded,
        unfolded: unfolded,
        uptimer: uptimer,
      );
      if (_heightCache.lookup(item.cardKey, state) case final cachedHeight?) {
        return cachedHeight;
      }
    }
    final base = switch (item) {
      ServerCardItem(:final id) => () {
        final srv = ref.read(serverProvider(id));
        if (ServerNotice.onCard(srv, bmcPower: _linkedBmcPower(srv)) != null) {
          return ServerListDensity.cardServerFailed;
        }
        if (!serverCardHasBody(srv)) {
          return ServerListDensity.cardCompact;
        }
        return (manuallyUnfolded || !unfolded(id))
            ? (StatusLayoutPref.current == StatusLayoutStyle.crisp
                  ? ServerListDensity.cardFoldedCrisp
                  : ServerListDensity.cardFolded)
            : ServerListDensity.cardUnfolded;
      }(),
      BmcCardItem(:final target) => () {
        final s = ref.read(bmcSummaryProvider(target.id));
        if (s.failure != null) return ServerListDensity.cardBmcFailed;
        if (s.watts != null) return ServerListDensity.cardBmc;
        if (s.hasData) {
          final model = s.topology?.system?.model?.trim();
          final health = s.topology?.system?.health;
          final hasSub =
              (model != null && model.isNotEmpty) ||
              (health != null && health.isNotEmpty && health != 'OK');
          if (hasSub) return ServerListDensity.cardBmc;
        }
        return ServerListDensity.cardCompact;
      }(),
      UptimerCardItem(:final monitor) =>
        uptimer.hasBanner(monitor.id)
            ? ServerListDensity.cardUptimerAlert
            : ServerListDensity.cardUptimer,
    };
    return base * factor;
  }

  void _recordCardHeight(StatusCardItem item, double height) {
    final folded = Stores.setting.collapseUIDefault.fetch();
    final state = _cardHeightState(
      item,
      folded: folded,
      unfolded: ServerCardExpanded.reader,
      uptimer: ref.read(uptimerProvider),
    );
    _heightCache.record(item.cardKey, state: state, height: height);
  }

  void _commitPendingCardHeights() {
    final folded = Stores.setting.collapseUIDefault.fetch();
    final unfolded = ServerCardExpanded.reader;
    final uptimer = ref.read(uptimerProvider);
    final itemsByKey = {for (final item in _lastFiltered) item.cardKey: item};
    _heightCache.commitPending(
      itemsByKey,
      (item) => _cardHeightState(
        item,
        folded: folded,
        unfolded: unfolded,
        uptimer: uptimer,
      ),
    );
    if (_heroId != null) return;
    final viewport = _heightCache.lastViewport;
    if (viewport == null || _lastFiltered.isEmpty) return;
    final tagOrder = ref.read(tagRegistryProvider(TagScope.server)).allNames;
    final groups = ServerListGrouping.of(_tag.value) == ServerListGrouping.tag
        ? groupByTag(_lastFiltered, (item) => item.tags, tagOrder: tagOrder)
              .map((g) => g.items)
              .toList()
        : null;
    final next = _resolveDensityFor(
      ServerListDensity.auto,
      _lastFiltered,
      groups: groups,
      viewport: viewport,
      style: StatusLayoutPref.current,
      textScale: _textScale,
      folded: folded,
      unfolded: unfolded,
      uptimer: uptimer,
    );
    if (next != _heightCache.autoDensity.value) {
      _heightCache.autoDensity.value = next;
      if (ServerDensityPref.of(_tag.value) == ServerListDensity.auto) {
        _sortVersion.notify();
      }
    }
  }

  Widget _buildItemConsumer(
    StatusCardItem item, {
    ServerListDensity density = ServerListDensity.cards,
    StatusLayoutStyle style = StatusLayoutStyle.bento,
    RowCardPosition rowPosition = RowCardPosition.single,
    ServerGridFocusKind gridFocus = ServerGridFocusKind.cpu,
    double pageWidth = 0,
    bool expanded = false,
  }) {
    final child = switch (item) {
      ServerCardItem(:final id) => Consumer(
        builder: (_, ref, _) {
          final srv = ref.watch(serverProvider(id));
          final linkedBmc = srv.conn == ServerConn.failed
              ? ref.watch(
                  bmcTargetsProvider.select((s) => s.forServer(srv.spi.id)),
                )
              : null;
          final bmcSummary = linkedBmc != null && linkedBmc.isComplete
              ? ref.watch(bmcSummaryProvider(linkedBmc.id))
              : null;
          final bmcHealthy = bmcSummary != null && bmcSummary.failure == null;
          final bmcPower =
              bmcHealthy && bmcSummary.hasData ? bmcSummary.powerState : null;
          final bmcSystem = bmcHealthy ? bmcSummary.topology?.system : null;
          final canBmcPowerOn =
              linkedBmc != null &&
              bmcSystem != null &&
              bmcPlan(system: bmcSystem, intent: PowerIntent.on_) != null;
          return _buildEachServerCard(
            srv,
            density: density,
            style: style,
            rowPosition: rowPosition,
            gridFocus: gridFocus,
            pageWidth: pageWidth,
            expanded: expanded,
            bmcPower: bmcPower,
            bmcPowering: bmcSummary?.isPowering ?? false,
            onBmcPowerOn: canBmcPowerOn
                ? () => _onTapLinkedBmcPowerOn(srv.spi.id)
                : null,
          );
        },
      ),
      BmcCardItem(:final target) => _buildEachBmcCard(
        target,
        density: density,
        style: style,
        rowPosition: rowPosition,
      ),
      UptimerCardItem(:final monitor) => _buildEachUptimerCard(
        monitor,
        density: density,
        style: style,
        rowPosition: rowPosition,
      ),
    };
    final manuallyUnfolded =
        item is ServerCardItem &&
        expanded &&
        Stores.setting.collapseUIDefault.fetch();
    return _ReportCardHeight(
      key: ValueKey(item.cardKey),
      enabled: density == ServerListDensity.cards && !manuallyUnfolded,
      epoch: _heightCache.epoch,
      onHeight: (h) => _recordCardHeight(item, h),
      child: RepaintBoundary(child: child),
    );
  }

  Future<void> _onTapLinkedBmcPowerOn(String serverId) async {
    final target = ref.read(bmcTargetsProvider).forServer(serverId);
    if (target == null) return;
    await confirmAndRunBmcPowerOn(
      context: context,
      ref: ref,
      target: target,
      run: () {
        if (!mounted) return Future.value(BmcPowerResult.failed);
        return ref
            .read(bmcSummaryProvider(target.id).notifier)
            .power(PowerIntent.on_);
      },
    );
  }

  Future<void> _refreshAll() async {
    final futures = <Future<void>>[
      ref.read(serverConnectionsProvider).refresh(),
      for (final item in _lastFiltered)
        if (item case BmcCardItem(:final target))
          ref.read(bmcSummaryProvider(target.id).notifier).refresh(force: true),
      if (ref.read(uptimerProvider).signedIn)
        ref.read(uptimerProvider.notifier).refresh(force: true),
    ];
    await Future.wait(futures);
  }

  Widget _buildEachServerCard(
    ServerState srv, {
    ServerListDensity density = ServerListDensity.cards,
    StatusLayoutStyle style = StatusLayoutStyle.bento,
    RowCardPosition rowPosition = RowCardPosition.single,
    ServerGridFocusKind gridFocus = ServerGridFocusKind.cpu,
    double pageWidth = 0,
    bool expanded = false,
    PowerState? bmcPower,
    bool bmcPowering = false,
    VoidCallback? onBmcPowerOn,
  }) {
    final cardKey = ServerCardItem.keyOf(srv.spi.id);
    final card = Builder(
      builder: (context) {
        return ServerCard(
          key: ValueKey(srv.spi.id),
          srv: srv,
          promoted: _promotedOf(srv.spi.id),
          onPromote: (kind) => _promote(srv.spi.id, kind),
          expanded: expanded,
          onToggleExpanded: () => _toggleExpanded(srv.spi.id),
          onTap: () => _selecting
              ? _toggleSelected(cardKey)
              : _onTapCard(context, srv),
          onLongPress: () => _onLongPressCard(context, srv, density: density),
          density: density,
          style: style,
          rowPosition: rowPosition,
          gridFocus: gridFocus,
          pageWidth: pageWidth,
          opensInPlace: _opensInPlace(context),
          selected: _selecting ? _selected.contains(cardKey) : null,
          highlighted: cardKey == _menuId,
          bmcPower: bmcPower,
          bmcPowering: bmcPowering,
          onBmcPowerOn: onBmcPowerOn,
          chartAnchor: _elementFlight.cardBinding(cardKey),
          hideChart: _elementFlight.isFlying(cardKey),
        ).onSecondary(
          (at) => _onLongPressCard(context, srv, at: at, density: density),
        );
      },
    );

    return RepaintBoundary(child: card);
  }

  Widget _buildEachBmcCard(
    BmcTarget target, {
    ServerListDensity density = ServerListDensity.cards,
    StatusLayoutStyle style = StatusLayoutStyle.bento,
    RowCardPosition rowPosition = RowCardPosition.single,
  }) {
    final cardKey = BmcCardItem.keyOf(target.id);
    final card = Builder(
      builder: (context) {
        return BmcCard(
          key: ValueKey(target.id),
          target: target,
          density: density,
          style: style,
          rowPosition: rowPosition,
          onTap: () => _selecting
              ? _toggleSelected(cardKey)
              : _onTapBmcCard(context, target),
          onLongPress: () => _onLongPressBmcCard(context, target),
          selected: _selecting ? _selected.contains(cardKey) : null,
          highlighted: cardKey == _menuId,
          markAnchor: _elementFlight.cardBinding(cardKey),
          hideMark: _elementFlight.isFlying(cardKey),
          opensInPlace: _opensInPlace(context),
        ).onSecondary((at) => _onLongPressBmcCard(context, target, at: at));
      },
    );

    return RepaintBoundary(child: card);
  }

  Widget _buildEachUptimerCard(
    UptimerMonitorCard monitor, {
    ServerListDensity density = ServerListDensity.cards,
    StatusLayoutStyle style = StatusLayoutStyle.bento,
    RowCardPosition rowPosition = RowCardPosition.single,
  }) {
    final cardKey = UptimerCardItem.keyOf(monitor.id);
    final card = Builder(
      builder: (context) {
        return UptimerCard(
          key: ValueKey(cardKey),
          monitor: monitor,
          density: density,
          style: style,
          rowPosition: rowPosition,
          onTap: () => _selecting
              ? _toggleSelected(cardKey)
              : _onTapUptimerCard(context, monitor),
          onLongPress: () => _onLongPressUptimerCard(context, monitor),
          selected: _selecting ? _selected.contains(cardKey) : null,
          highlighted: cardKey == _menuId,
          stripAnchor: _elementFlight.cardBinding(cardKey),
          hideStrip: _elementFlight.isFlying(cardKey),
          opensInPlace: _opensInPlace(context),
        ).onSecondary(
          (at) => _onLongPressUptimerCard(context, monitor, at: at),
        );
      },
    );

    return RepaintBoundary(child: card);
  }
}

/// Clickable column header for wide `rows` density, aligned with
/// [ServerCardLine]'s columns.
class _StatusRowsHeader extends StatelessWidget {
  const _StatusRowsHeader({
    required this.style,
    required this.tag,
    required this.availableWidth,
    required this.selecting,
    required this.onSortChanged,
  });

  final StatusLayoutStyle style;
  final String tag;
  final double availableWidth;
  final bool selecting;
  final VoidCallback onSortChanged;

  void _toggleSort(ServerSortField field) {
    final current = ServerSortOrder.of(tag);
    final nextAsc = current.field == field
        ? !current.ascending
        : field == ServerSortField.name;
    ServerSortOrder(field, ascending: nextAsc).save(tag);
    onSortChanged();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isCrisp = style == StatusLayoutStyle.crisp;
    final sort = ServerSortOrder.of(tag);
    final cols = ServerCardSizes.rowLayout(availableWidth, isCrisp: isCrisp);

    Widget colLabel(
      String text, {
      ServerSortField? field,
      TextAlign align = TextAlign.start,
    }) {
      final active = field != null && sort.field == field;
      final suffix = active ? (sort.ascending ? ' ↑' : ' ↓') : '';
      final label = Text(
        '${text.toUpperCase()}$suffix',
        textAlign: align,
        style: TextStyle(
          fontSize: 10,
          height: 1,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.4,
          color: active ? scheme.primary : scheme.outline,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );
      if (field == null) return label;
      return InkWell(
        borderRadius: BorderRadius.circular(5),
        onTap: () => _toggleSort(field),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: label,
        ),
      );
    }

    final row = SizedBox(
      height: 28,
      child: Row(
        children: [
          if (selecting) const SizedBox(width: 28),
          SizedBox(
            width: cols.nameWidth,
            child: colLabel(libL10n.server, field: ServerSortField.name),
          ),
          const SizedBox(width: 11),
          if (cols.showSpark) ...[
            const SizedBox(width: 52),
            const SizedBox(width: 11),
          ],
          Expanded(
            child: Row(
              children: [
                Expanded(
                  child: colLabel('CPU', field: ServerSortField.cpu),
                ),
                SizedBox(width: cols.meterGap),
                Expanded(child: colLabel(shortMetricName(libL10n.memory))),
                SizedBox(width: cols.meterGap),
                Expanded(child: colLabel(shortMetricName(libL10n.disk))),
              ],
            ),
          ),
          if (cols.showNet) ...[
            const SizedBox(width: 11),
            SizedBox(
              width: cols.netWidth,
              child: colLabel(
                shortMetricName(libL10n.network),
                align: TextAlign.end,
              ),
            ),
          ],
          const SizedBox(width: 11),
          SizedBox(
            width: cols.statusWidth,
            child: colLabel(
              libL10n.uptime,
              field: ServerSortField.uptime,
              align: TextAlign.end,
            ),
          ),
          const SizedBox(width: 5 + ServerCardSizes.action),
        ],
      ),
    );

    if (isCrisp) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 7),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: Hairline.color(context))),
        ),
        child: row,
      );
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 4),
      padding: const EdgeInsets.symmetric(horizontal: 13),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(9),
      ),
      child: row,
    );
  }
}

/// Compact focus-metric selector shown above `grid` density tiles.
class _GridFocusBar extends StatelessWidget {
  const _GridFocusBar({
    required this.style,
    required this.current,
    required this.onPick,
  });

  final StatusLayoutStyle style;
  final ServerGridFocusKind current;
  final ValueChanged<ServerGridFocusKind> onPick;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, cons) {
        final showLegend =
            style == StatusLayoutStyle.bento && cons.maxWidth >= 460;
        return Row(
          children: [
            Flexible(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final kind in ServerGridFocusKind.values)
                        Semantics(
                          button: true,
                          selected: kind == current,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(7),
                            onTap: () => onPick(kind),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: kind == current
                                    ? scheme.secondaryContainer
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(7),
                              ),
                              child: Text(
                                kind.label,
                                style: TextStyle(
                                  fontSize: 11,
                                  height: 1.1,
                                  fontWeight: kind == current
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                  color: kind == current
                                      ? scheme.onSecondaryContainer
                                      : scheme.outline,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            if (showLegend) ...[
              const SizedBox(width: 9),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _swatch(context, ChartPalette.accent, 'CPU'),
                  const SizedBox(width: 9),
                  _swatch(
                    context,
                    ChartPalette.mem,
                    shortMetricName(libL10n.memory),
                  ),
                  const SizedBox(width: 9),
                  _swatch(
                    context,
                    ChartPalette.diskRead,
                    shortMetricName(libL10n.disk),
                  ),
                ],
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _swatch(BuildContext context, Color color, String label) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 3,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(fontSize: 10.5, height: 1, color: scheme.outline),
        ),
      ],
    );
  }
}

/// Reports a card's actual laid-out height while [enabled] (resting `cards`
/// density) without wrapping or rebuilding its child subtree.
final class _ReportCardHeight extends SingleChildRenderObjectWidget {
  final bool enabled;
  final int epoch;
  final ValueChanged<double> onHeight;

  const _ReportCardHeight({
    super.key,
    required this.enabled,
    required this.epoch,
    required this.onHeight,
    required super.child,
  });

  @override
  _RenderReportCardHeight createRenderObject(BuildContext context) =>
      _RenderReportCardHeight(
        enabled: enabled,
        epoch: epoch,
        onHeight: onHeight,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderReportCardHeight renderObject,
  ) {
    renderObject
      ..enabled = enabled
      ..epoch = epoch
      ..onHeight = onHeight;
  }
}

final class _RenderReportCardHeight extends RenderProxyBox {
  bool _enabled;
  int _epoch;
  ValueChanged<double> _onHeight;
  double _reported = -1;

  _RenderReportCardHeight({
    required this._enabled,
    required this._epoch,
    required this._onHeight,
  });

  set enabled(bool value) {
    if (_enabled == value) return;
    _enabled = value;
    if (_enabled) {
      _reported = -1;
      markNeedsLayout();
    }
  }

  set epoch(int value) {
    if (_epoch == value) return;
    _epoch = value;
    if (_enabled) {
      _reported = -1;
      markNeedsLayout();
    }
  }

  set onHeight(ValueChanged<double> value) {
    _onHeight = value;
  }

  @override
  void performLayout() {
    super.performLayout();
    if (!_enabled) return;
    final h = size.height;
    if (h > 0 && (h - _reported).abs() > 1.0) {
      _reported = h;
      _onHeight(h);
    }
  }
}

final class _GridSpec {
  const _GridSpec({
    required this.filtered,
    required this.heroItem,
    required this.stored,
    required this.style,
    required this.gridFocus,
    required this.textScale,
    required this.folded,
    required this.groups,
    required this.itemGroups,
    required this.rowPositions,
    required this.unfolded,
    required this.uptimer,
    required this.others,
  });

  final List<StatusCardItem> filtered;
  final StatusCardItem? heroItem;
  final ServerListDensity stored;
  final StatusLayoutStyle style;
  final ServerGridFocusKind gridFocus;
  final double textScale;
  final bool folded;
  final List<TagGroup<StatusCardItem>>? groups;
  final List<List<StatusCardItem>>? itemGroups;
  final Map<String, RowCardPosition> rowPositions;
  final bool Function(String id) unfolded;
  final UptimerState uptimer;
  final Map<(double, ServerListDensity, int), Map<String, Widget>> others;
}
