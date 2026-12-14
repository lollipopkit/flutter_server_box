import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:fl_lib/fl_lib.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/data/model/server/server.dart';
import 'package:server_box/data/provider/server/metric.dart';
import 'package:server_box/data/provider/server/reading_fmt.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/res/chart_palette.dart';
import 'package:server_box/src/rust/api/bmc.dart';
import 'package:server_box/view/page/server/card/arrival.dart';
import 'package:server_box/view/page/server/card/chart_hero.dart';
import 'package:server_box/view/page/server/card/compact.dart';
import 'package:server_box/view/page/server/card/focus.dart';
import 'package:server_box/view/page/server/card/fold.dart';
import 'package:server_box/view/page/server/card/notices.dart';
import 'package:server_box/view/page/server/card/shape_cross.dart';
import 'package:server_box/view/page/server/card/style.dart';
import 'package:server_box/view/page/server/card/title.dart';
import 'package:server_box/view/page/server/chart.dart';
import 'package:server_box/view/page/server/state_ui.dart';
import 'package:server_box/view/widget/status/density.dart';
import 'package:server_box/view/widget/status/element_flight.dart';
import 'package:server_box/view/widget/status/metric_row.dart';
import 'package:server_box/view/widget/status/sizes.dart';

/// Over how much of the same movement a line, tile, or Crisp card becomes the
/// detail layout.
const _kShapeCross = Interval(0, 0.3, curve: Curves.easeOutCubic);

/// One server, as the Status home page draws it across Cards, Rows, and Grid
/// densities in both [StatusLayoutStyle.bento] and [StatusLayoutStyle.crisp].
class ServerCard extends StatelessWidget {
  const ServerCard({
    super.key,
    required this.srv,
    required this.promoted,
    required this.onPromote,
    required this.onToggleExpanded,
    required this.onTap,
    this.onLongPress,
    this.expanded = false,
    this.openness = 0,
    this.density = ServerListDensity.cards,
    this.style,
    this.rowPosition = RowCardPosition.single,
    this.gridFocus,
    this.selected,
    this.highlighted = false,
    this.pageWidth = 0,
    this.opensInPlace = false,
    this.bmcPower,
    this.bmcPowering = false,
    this.onBmcPowerOn,
    this.chartAnchor,
    this.hideChart = false,
  });

  final ServerState srv;
  final PowerState? bmcPower;
  final bool bmcPowering;
  final VoidCallback? onBmcPowerOn;
  final FlightAnchorBinding? chartAnchor;
  final bool hideChart;
  final ServerMetricKind? promoted;
  final ValueChanged<ServerMetricKind> onPromote;
  final bool expanded;
  final VoidCallback onToggleExpanded;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final double openness;
  final bool? selected;
  final bool highlighted;
  final double pageWidth;
  final bool opensInPlace;
  final ServerListDensity density;
  final StatusLayoutStyle? style;
  final RowCardPosition rowPosition;
  final ServerGridFocusKind? gridFocus;

  StatusLayoutStyle get _style => style ?? StatusLayoutPref.current;

  bool get _isBmcOff =>
      srv.conn == ServerConn.failed && bmcPower == PowerState.off;

  bool get _hasBody => serverCardHasBody(srv);

  /// Crisp cards use a split-horizon layout at rest and cross cleanly into
  /// [_full] via [ShapeCross] when opening in place, just like rows and tiles.
  bool get _usesShapeCross =>
      density != ServerListDensity.cards ||
      (_style == StatusLayoutStyle.crisp && _hasBody);

  @override
  Widget build(BuildContext context) {
    final layoutStyle = _style;
    final shaped = _usesShapeCross;
    final compact = shaped && openness <= 0;
    final cross = shaped ? _kShapeCross.transform(openness) : 1.0;
    final card = cardColorOf(context);
    final scheme = Theme.of(context).colorScheme;
    final isCrispRow =
        density == ServerListDensity.rows &&
        layoutStyle == StatusLayoutStyle.crisp;

    final restRadius = switch (density) {
      ServerListDensity.rows =>
        isCrispRow
            ? const BorderRadius.all(Radius.circular(7))
            : rowPosition.bentoRadius,
      ServerListDensity.grid => const BorderRadius.all(Radius.circular(11)),
      _ => CardX.borderRadius,
    };

    final restMargin = switch (density) {
      ServerListDensity.rows =>
        isCrispRow
            ? EdgeInsets.zero
            : EdgeInsets.fromLTRB(
                4,
                rowPosition.isFirst ? 4 : 0,
                4,
                rowPosition.isLast ? 4 : 0,
              ),
      ServerListDensity.grid => EdgeInsets.zero,
      _ => const EdgeInsets.all(4),
    };

    final restColor = switch ((isCrispRow, highlighted)) {
      (_, true) => scheme.secondaryContainer,
      (true, false) => Colors.transparent,
      (false, false) => null,
    };

    final color = openness > 0
        ? Color.lerp(
            Colors.transparent,
            isCrispRow
                ? Color.lerp(Colors.transparent, card, cross)
                : card,
            cardSurfaceAt(openness),
          )
        : restColor;

    final outline = switch ((openness > 0, isCrispRow)) {
      (true, true) => cardSurfaceAt(openness) * cross,
      (true, false) => cardSurfaceAt(openness),
      (false, true) => 0.0,
      (false, false) => 1.0,
    };

    final readings = _hasBody ? serverCardReadings(srv) : null;
    final hasAlert = readings?.all.any((m) => m.over) ?? false;
    final isFail =
        srv.conn == ServerConn.failed &&
        !_isBmcOff &&
        !srv.needsInteractiveAuth;
    final accentStripe =
        density == ServerListDensity.cards &&
            layoutStyle == StatusLayoutStyle.bento &&
            openness < 1 &&
            (hasAlert || isFail)
        ? (isFail ? StatePalette.failed : StatePalette.warn)
        : null;

    Widget content = ServerCardClocks(
      hasBody: _hasBody,
      expanded: expanded,
      duration: context.motion(kServerCardArrive),
      builder: (context, arrival, fold) => AnimatedSize(
        duration: openness > 0 || fold.isAnimating
            ? const Duration(milliseconds: 1)
            : context.motion(kServerCardArrive),
        curve: Curves.fastEaseInToSlowEaseOut,
        alignment: Alignment.topCenter,
        child: switch (shaped) {
          _ when compact => _restingAlternative(context, readings, fold),
          true => ShapeCross(
            t: cross,
            fromHeight: _restingAltHeight(context, readings, fold.value),
            from: cross < 1 ? _restingAlternative(context, readings, fold) : null,
            to: _full(context, arrival, fold, layoutStyle),
            minToWidth: UIs.columnWidth,
          ),
          false => _full(context, arrival, fold, layoutStyle),
        },
      ),
    );

    if (accentStripe != null) {
      content = DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(
              color: accentStripe.withValues(alpha: (1 - openness).clamp(0, 1)),
              width: 3,
            ),
          ),
        ),
        child: content,
      );
    }

    return FadingCard(
      outline: outline,
      color: color,
      radius: shaped
          ? BorderRadius.lerp(restRadius, CardX.borderRadius, cross)
          : null,
      margin: EdgeInsets.lerp(restMargin, EdgeInsets.zero, openness),
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        hoverColor: openness > 0 ? Colors.transparent : null,
        splashFactory: opensInPlace ? NoSplash.splashFactory : null,
        splashColor: openness > 0 ? Colors.transparent : null,
        highlightColor: openness > 0 ? Colors.transparent : null,
        focusColor: openness > 0 ? Colors.transparent : null,
        child: content,
      ),
    );
  }

  double _restingAltHeight(
    BuildContext context,
    ServerCardReadings? readings,
    double foldValue,
  ) {
    final layoutStyle = _style;
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    if (density == ServerListDensity.cards) {
      var h = 148.0 * scale;
      if (foldValue > 0 && readings != null) {
        final extraCount = (readings.shown.length - 1).clamp(0, 6);
        h += (18 + extraCount * (32.0 * scale)) * foldValue;
      }
      if (serverCardStaleSince(srv) != null) h += 34.0;
      if (ServerNotice.onCard(srv, bmcPower: bmcPower) != null) h += 64.0;
      return h;
    }
    if (density == ServerListDensity.grid) {
      if (readings == null || readings.all.isEmpty) {
        return ServerCardSizes.tileCompact;
      }
      return switch (layoutStyle) {
        StatusLayoutStyle.bento =>
          isMobile ? ServerCardSizes.tileTouch : ServerCardSizes.tile,
        StatusLayoutStyle.crisp => ServerCardSizes.tileCrispFor(scale),
      };
    }
    final innerWidth = pageWidth > 0
        ? pageWidth - (layoutStyle == StatusLayoutStyle.bento ? 8.0 : 0.0)
        : 0.0;
    final narrow =
        innerWidth > 0 && innerWidth < ServerCardSizes.rowNarrowBreakpoint;
    if (narrow) return ServerCardSizes.rowNarrow;
    return layoutStyle == StatusLayoutStyle.crisp
        ? ServerCardSizes.rowCrisp
        : ServerCardSizes.row;
  }

  Widget _restingAlternative(
    BuildContext context,
    ServerCardReadings? readings,
    Animation<double> fold,
  ) {
    final layoutStyle = _style;
    if (density == ServerListDensity.cards) {
      return _crispCard(context, readings, fold);
    }
    final focus = readings == null
        ? null
        : readings.all.firstWhereOrNull((m) => m.kind == promoted) ??
              readings.all.firstOrNull;
    final stale = readings == null ? null : serverStaleSince(srv);

    if (density == ServerListDensity.grid) {
      return ServerCardTile(
        srv: srv,
        readings: readings,
        focus: focus,
        gridFocus: gridFocus ?? ServerGridFocusPref.current,
        style: layoutStyle,
        stale: stale != null,
        selected: selected,
        heroName: !opensInPlace,
        bmcPower: bmcPower,
        bmcPowering: bmcPowering,
        onBmcPowerOn: onBmcPowerOn,
      );
    }
    return ServerCardLine(
      srv: srv,
      readings: readings,
      focus: focus,
      style: layoutStyle,
      rowPosition: rowPosition,
      stale: stale,
      selected: selected,
      heroName: !opensInPlace,
      bmcPower: bmcPower,
      bmcPowering: bmcPowering,
      onBmcPowerOn: onBmcPowerOn,
    );
  }

  /// Swiss Crisp card layout (resting `openness == 0`): split-horizon hero
  /// figure on the left, clean line sparkline on the right, hairline KV footer.
  Widget _crispCard(
    BuildContext context,
    ServerCardReadings? readings,
    Animation<double> fold,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final stale = serverCardStaleSince(srv);
    final notice = ServerNotice.onCard(srv, bmcPower: bmcPower);
    final hasContent = serverDetailHasContent(srv);
    final focus = readings == null
        ? null
        : readings.all.firstWhereOrNull((m) => m.kind == promoted) ??
              readings.all.firstOrNull;
    final others = readings == null
        ? const <ServerMetric>[]
        : [
            for (final m in readings.all)
              if (m.kind != focus?.kind) m,
          ];
    final quick = _crispFooterMetrics(readings, focus?.kind);
    final extraRows = readings == null
        ? const <ServerMetric>[]
        : [
            for (final m in readings.shown)
              if (m.kind != focus?.kind) m,
          ];
    final unseenUnfolded = readings == null
        ? 0
        : (readings.all.length - 1 - extraRows.length).clamp(0, 99);

    return Padding(
      padding: const EdgeInsets.fromLTRB(15, 13, 15, 11),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (stale != null) ServerCardStale(at: stale, spi: srv.spi),
          ServerCardTitle(
            srv: srv,
            openness: 0,
            style: StatusLayoutStyle.crisp,
            readings: readings,
            stale: stale,
            selected: selected,
            highlighted: highlighted,
            heroName: !opensInPlace,
            bmcPower: bmcPower,
            bmcPowering: bmcPowering,
            onBmcPowerOn: onBmcPowerOn,
          ),
          if (notice != null)
            ServerCardNotice(
              notice: notice,
              form: hasContent ? ServerNoticeForm.card : ServerNoticeForm.page,
            ),
          if (focus != null) ...[
            const SizedBox(height: 11),
            () {
              final hasChart = focus.samples.any((v) => v != null && v.isFinite);
              final heroColumn = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    focus.value,
                    style: TextStyle(
                      fontSize: 25,
                      height: 1,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.6,
                      color: focus.over ? StatePalette.warn : null,
                      fontFeatures: kTabularFigures,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 5),
                  if (others.isNotEmpty)
                    ServerCardSwitch(
                      lead: Text(
                        focus.bigNote.isEmpty
                            ? focus.label
                            : '${focus.label} · ${focus.bigNote}',
                        style: TextStyle(
                          fontSize: 11,
                          color: scheme.outline,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      others: others,
                      title: srv.spi.name,
                      selected: selected,
                      onTap: onTap,
                      onPromote: onPromote,
                    )
                  else
                    Text(
                      focus.label,
                      style: TextStyle(
                        fontSize: 11,
                        color: scheme.outline,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              );
              return Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (hasChart) ...[
                    ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: 92,
                        maxWidth: 156,
                      ),
                      child: heroColumn,
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: FlightAnchor(
                        binding: chartAnchor,
                        child: Visibility(
                          maintainSize: true,
                          maintainAnimation: true,
                          maintainState: true,
                          visible: !hideChart,
                          child: ServerChartHero(
                            id: srv.spi.id,
                            enabled: !opensInPlace,
                            child: SizedBox(
                              height: ServerCardSizes.chart,
                              child: RepaintBoundary(
                                child: MetricChart(
                                  ServerCardFocus.chartSpec(
                                    focus,
                                    stale: stale != null,
                                    staleAt: stale,
                                    height: ServerCardSizes.chart,
                                    areaFill: false,
                                    showEndDot: true,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ] else
                    Expanded(child: heroColumn),
                ],
              );
            }(),
            const SizedBox(height: 10),
            Divider(
              height: Hairline.thickness,
              thickness: Hairline.thickness,
              color: Hairline.color(context),
            ),
            const SizedBox(height: 7),
            if (extraRows.isNotEmpty)
              AnimatedBuilder(
                animation: fold,
                builder: (_, child) {
                  if (fold.value <= 0) return const SizedBox.shrink();
                  final v = fold.value.clamp(0.0, 1.0);
                  return ClipRect(
                    child: Align(
                      alignment: Alignment.topCenter,
                      heightFactor: v,
                      child: Opacity(opacity: v, child: child),
                    ),
                  );
                },
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, m) in extraRows.indexed) ...[
                      if (i > 0) const SizedBox(height: ServerCardSizes.rowGap),
                      _row(m),
                    ],
                    const SizedBox(height: 6),
                  ],
                ),
              ),
            Row(
              children: [
                Expanded(
                  child: AnimatedBuilder(
                    animation: fold,
                    builder: (_, child) {
                      if (fold.value >= 1 || quick.isEmpty) {
                        return const SizedBox.shrink();
                      }
                      final shown = (1 - fold.value).clamp(0.0, 1.0);
                      return IgnorePointer(
                        ignoring: fold.value > 0.5,
                        child: Opacity(opacity: shown, child: child),
                      );
                    },
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final (i, m) in quick.indexed) ...[
                            if (i > 0) const SizedBox(width: 11),
                            _CrispKvChip(
                              metric: m,
                              onTap: selected == null
                                  ? () => onPromote(m.kind)
                                  : onTap,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
                if (extraRows.isNotEmpty)
                  InkWell(
                    borderRadius: BorderRadius.circular(7),
                    onTap: selected == null ? onToggleExpanded : onTap,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 2,
                      ),
                      child: Semantics(
                        button: true,
                        label: expanded ? libL10n.fold : libL10n.more,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (unseenUnfolded > 0)
                              AnimatedBuilder(
                                animation: fold,
                                builder: (_, child) {
                                  if (fold.value <= 0) {
                                    return const SizedBox.shrink();
                                  }
                                  return Opacity(
                                    opacity: fold.value.clamp(0.0, 1.0),
                                    child: child,
                                  );
                                },
                                child: Padding(
                                  padding: const EdgeInsets.only(right: 2),
                                  child: Text(
                                    '+$unseenUnfolded ${libL10n.more}',
                                    style: const TextStyle(
                                      fontSize: 10,
                                      color: Colors.grey,
                                      fontFeatures: kTabularFigures,
                                    ),
                                  ),
                                ),
                              ),
                            RotationTransition(
                              turns: fold.drive(Tween(begin: 0.0, end: 0.5)),
                              child: const Icon(
                                Icons.expand_more,
                                size: 16,
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  List<ServerMetric> _crispFooterMetrics(
    ServerCardReadings? readings,
    ServerMetricKind? focusKind,
  ) {
    if (readings == null) return const [];
    final preferred = [
      ServerMetricKind.cpu,
      ServerMetricKind.mem,
      ServerMetricKind.disk,
      ServerMetricKind.netSpeed,
    ];
    final picked = <ServerMetric>[];
    for (final k in preferred) {
      if (k == focusKind) continue;
      final m = readings.all.firstWhereOrNull((e) => e.kind == k);
      if (m != null) picked.add(m);
      if (picked.length >= 3) break;
    }
    for (final m in readings.shown) {
      if (picked.length >= 3) break;
      if (m.kind == focusKind) continue;
      if (picked.every((e) => e.kind != m.kind)) picked.add(m);
    }
    // The title's dot turns amber for any reading over its line: one neither
    // the focus nor the footer shows takes the footer's last slot, so the
    // resting card names what the dot is about.
    if (focusKind == null ||
        !readings.all.any((m) => m.kind == focusKind && m.over)) {
      final hidden = readings.all.firstWhereOrNull(
        (m) =>
            m.over &&
            m.kind != focusKind &&
            picked.every((e) => e.kind != m.kind),
      );
      if (hidden != null && !picked.any((e) => e.over)) {
        if (picked.length >= 3) picked.removeLast();
        picked.add(hidden);
      }
    }
    return picked;
  }

  /// The Bento card, and the readings block of the detail page it morphs into.
  Widget _full(
    BuildContext context,
    Animation<double> arrival,
    Animation<double> fold,
    StatusLayoutStyle layoutStyle,
  ) {
    final t = openness;
    final notice = ServerNotice.onCard(srv, bmcPower: bmcPower);
    final hasContent = serverDetailHasContent(srv);
    final hasBody = _hasBody;
    final stale = serverCardStaleSince(srv);

    final readings = hasBody ? serverCardReadings(srv) : null;
    final focus = readings == null
        ? null
        : readings.all.firstWhereOrNull((m) => m.kind == promoted) ??
              readings.all.firstOrNull;

    final twoColumns = pageWidth >= ServerCardSizes.columnsWidth;
    final asideAtEnd = twoColumns && hasContent
        ? ServerCardSizes.aside + ServerCardSizes.asideGap
        : 0.0;

    final logoRoom =
        t > 0 && hasContent && !twoColumns && srv.getLogoUrl(context) != null
        ? (math.min(
                    (pageWidth - 2 * ServerCardSizes.pageSide) *
                        ServerCardSizes.logoHeightRatio,
                    ServerCardSizes.logoMaxHeight,
                  ) +
                  2 * ServerCardSizes.logoPad) *
              t
        : 0.0;

    final column = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: logoRoom),
        if (stale != null) ServerCardStale(at: stale, spi: srv.spi, openness: t),
        ServerCardTitle(
          srv: srv,
          openness: t,
          style: layoutStyle,
          readings: readings,
          stale: stale,
          selected: selected,
          highlighted: highlighted,
          heroName: !opensInPlace,
          bmcPower: bmcPower,
          bmcPowering: bmcPowering,
          onBmcPowerOn: onBmcPowerOn,
        ),
        if (notice != null)
          ServerCardNotice(
            notice: notice,
            openness: t,
            form: hasContent ? ServerNoticeForm.card : ServerNoticeForm.page,
          ),
        if (readings != null)
          _body(
            context,
            readings,
            focus: focus,
            stale: stale != null,
            staleAt: stale,
            twoColumns: twoColumns,
            layoutStyle: layoutStyle,
            arrival: arrival,
            fold: fold,
          ),
      ],
    );

    final reserved = asideAtEnd * t;
    final gutter = hasContent
        ? ServerCardSizes.contentGutter(pageWidth) * t
        : 0.0;

    return Padding(
      padding:
          EdgeInsets.lerp(
            const EdgeInsets.all(ServerCardSizes.pad),
            ServerCardSizes.openInset,
            t,
          )! +
          EdgeInsets.only(left: gutter, right: reserved + gutter),
      child: column,
    );
  }

  Widget _body(
    BuildContext context,
    ServerCardReadings readings, {
    required ServerMetric? focus,
    required bool stale,
    DateTime? staleAt,
    required bool twoColumns,
    required StatusLayoutStyle layoutStyle,
    required Animation<double> arrival,
    required Animation<double> fold,
  }) {
    final t = openness;
    final isBento = layoutStyle == StatusLayoutStyle.bento;
    final duration = context.motion(kServerCardArrive);
    final others = [
      for (final m in readings.all)
        if (m.kind != focus?.kind) m,
    ];
    final triMetrics = isBento
        ? _bentoTriMetrics(readings, focus?.kind)
        : const <ServerMetric>[];
    final unfolded = expanded || fold.value > 0;
    final rows = _rows(context, readings, focus: focus, unfolded: unfolded);
    final over = readings.all.firstWhereOrNull((m) => m.over);
    final foot = over == null ? null : ServerCardFoot(over: over);
    final foldable = focus != null && others.isNotEmpty;
    final atUnfolded = expanded ? fold.value >= 1 : fold.value > 0;
    final unseenFolded = others.length;
    final unseenUnfolded =
        others.length -
        readings.shown.where((m) => m.kind != focus?.kind).length;
    final sweep = (focus == null ? 0 : 1) + rows.length + (foot == null ? 0 : 1);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (focus != null)
          ServerCardArriving(
            clock: arrival,
            duration: duration,
            of: sweep,
            children: [
              Padding(
                padding: EdgeInsets.only(
                  top: lerpDouble(ServerCardSizes.gap, 0, t)!,
                ),
                child: ServerCardFocus(
                  metric: focus,
                  others: others,
                  name: srv.spi.name,
                  openness: t,
                  stale: stale,
                  staleAt: staleAt,
                  twoColumns: twoColumns,
                  selected: selected,
                  onTap: onTap,
                  onPromote: onPromote,
                  heroId: opensInPlace ? null : srv.spi.id,
                  chartAnchor: chartAnchor,
                  hideChart: hideChart,
                ),
              ),
            ],
          ),
        SizeTransition(
          alignment: Alignment.topCenter,
          sizeFactor: unfolded
              ? fold.drive(Tween(begin: t, end: 1))
              : kAlwaysCompleteAnimation,
          child: ServerCardArriving(
            clock: arrival,
            duration: duration,
            from: focus == null ? 0 : 1,
            of: sweep,
            children: rows,
          ),
        ),
        if ((triMetrics.isNotEmpty || foldable) && t < 1)
          ServerCardReveal(
            shown: 1 - t,
            child: Padding(
              padding: EdgeInsets.only(top: triMetrics.isNotEmpty ? 7 : 5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: triMetrics.isNotEmpty
                        ? AnimatedBuilder(
                            animation: fold,
                            builder: (_, child) {
                              if (fold.value >= 1) {
                                return const SizedBox.shrink();
                              }
                              final shown = (1 - fold.value).clamp(0.0, 1.0);
                              return ClipRect(
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  heightFactor: shown,
                                  child: Opacity(opacity: shown, child: child),
                                ),
                              );
                            },
                            child: _BentoTriStrip(
                              metrics: triMetrics,
                              stale: stale,
                              highlighted: highlighted,
                              onTapMetric: (kind) => selected == null
                                  ? onPromote(kind)
                                  : onTap(),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                  if (foldable)
                    ServerCardFold(
                      unseenFolded: unseenFolded,
                      unseenUnfolded: unseenUnfolded,
                      atUnfolded: atUnfolded,
                      fold: fold,
                      expanded: expanded,
                      openness: t,
                      onTap: selected == null ? onToggleExpanded : onTap,
                    ),
                ],
              ),
            ),
          ),
        if (foot != null && t < 1)
          ServerCardReveal(
            shown: 1 - t,
            child: Padding(
              padding: const EdgeInsets.only(top: 5),
              child: _compactAlertTag(over!),
            ),
          ),
      ],
    );
  }

  Widget _compactAlertTag(ServerMetric over) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: const BoxDecoration(
            color: StatePalette.warn,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            '${over.label} ${over.value}',
            style: const TextStyle(
              fontSize: 11,
              height: 1.2,
              fontWeight: FontWeight.w500,
              color: StatePalette.warn,
              fontFeatures: kTabularFigures,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  List<ServerMetric> _bentoTriMetrics(
    ServerCardReadings readings,
    ServerMetricKind? focusKind,
  ) {
    final priority = [
      ServerMetricKind.cpu,
      ServerMetricKind.mem,
      ServerMetricKind.disk,
      ServerMetricKind.netSpeed,
      ServerMetricKind.temp,
    ];
    final out = <ServerMetric>[];
    for (final k in priority) {
      if (k == focusKind) continue;
      final m = readings.all.firstWhereOrNull((e) => e.kind == k);
      if (m != null) out.add(m);
      if (out.length == 3) return out;
    }
    for (final m in readings.shown) {
      if (m.kind == focusKind || out.any((e) => e.kind == m.kind)) continue;
      out.add(m);
      if (out.length == 3) break;
    }
    return out;
  }

  List<Widget> _rows(
    BuildContext context,
    ServerCardReadings readings, {
    required ServerMetric? focus,
    required bool unfolded,
  }) {
    final t = openness;
    final resting = unfolded
        ? [
            for (final m in readings.shown)
              if (m.kind != focus?.kind) m,
          ]
        : const <ServerMetric>[];
    final onCard = {for (final m in resting) m.kind};
    final rows = t > 0 ? readings.all : resting;
    if (rows.isEmpty) return const [];

    return [
      SizedBox(
        height: lerpDouble(unfolded ? ServerCardSizes.gap : 0, 7, t),
      ),
      if (unfolded && t < 1)
        ServerCardReveal(
          shown: 1 - t,
          child: Padding(
            padding: const EdgeInsets.only(bottom: ServerCardSizes.gap),
            child: Divider(
              height: Hairline.thickness,
              thickness: Hairline.thickness,
              color: Hairline.color(context),
            ),
          ),
        ),
      ..._spaced(rows, onCard, focus: focus),
    ];
  }

  List<Widget> _spaced(
    List<ServerMetric> rows,
    Set<ServerMetricKind> onCard, {
    required ServerMetric? focus,
  }) {
    final t = openness;
    final gap = SizedBox(height: lerpDouble(ServerCardSizes.rowGap, 0, t));
    final out = <Widget>[];
    var cardRowAbove = false;
    for (final m in rows) {
      if (onCard.contains(m.kind)) {
        if (cardRowAbove) out.add(gap);
        out.add(_row(m));
        cardRowAbove = true;
        continue;
      }
      final row = _row(m, promoted: m.kind == focus?.kind);
      out.add(
        ServerCardReveal(
          shown: t,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: cardRowAbove ? [gap, row] : [row, gap],
          ),
        ),
      );
    }
    return out;
  }

  Widget _row(ServerMetric m, {bool promoted = false}) {
    return MetricRow(
      icon: m.icon,
      label: m.label,
      color: ChartPalette.accent,
      value: m.value,
      note: m.note,
      percent: m.percent,
      over: m.over,
      selected: promoted,
      openness: openness,
      barMax: pageWidth,
      onTap: selected == null ? () => onPromote(m.kind) : onTap,
    );
  }
}

class _BentoTriStrip extends StatelessWidget {
  const _BentoTriStrip({
    required this.metrics,
    required this.stale,
    required this.highlighted,
    required this.onTapMetric,
  });

  final List<ServerMetric> metrics;
  final bool stale;
  final bool highlighted;
  final ValueChanged<ServerMetricKind> onTapMetric;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final cellBg = highlighted
        ? scheme.onSecondaryContainer.withValues(alpha: 0.09)
        : scheme.surfaceContainer;

    return Row(
      children: [
        for (final (i, m) in metrics.indexed) ...[
          if (i > 0) const SizedBox(width: 4),
          Expanded(
            flex: m.percent == null ? 13 : 10,
            child: InkWell(
              borderRadius: BorderRadius.circular(7),
              onTap: () => onTapMetric(m.kind),
              child: Container(
                padding: const EdgeInsets.fromLTRB(7, 5, 7, 5),
                decoration: BoxDecoration(
                  color: cellBg,
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            shortMetricName(m.label),
                            style: TextStyle(
                              fontSize: 9.5,
                              height: 1,
                              fontWeight: FontWeight.w600,
                              color: scheme.outline,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 3),
                        Flexible(
                          flex: 2,
                          fit: FlexFit.tight,
                          child: Text(
                            m.value,
                            textAlign: TextAlign.end,
                            style: TextStyle(
                              fontSize: 11,
                              height: 1,
                              fontWeight: FontWeight.w600,
                              color: m.over ? StatePalette.warn : null,
                              fontFeatures: kTabularFigures,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    if (m.percent case final pct?)
                      MiniProgressBar(
                        value: pct,
                        height: 3,
                        over: m.over,
                        stale: stale,
                      )
                    else
                      Container(
                        height: 3,
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _CrispKvChip extends StatelessWidget {
  const _CrispKvChip({
    required this.metric,
    required this.onTap,
  });

  final ServerMetric metric;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(5),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              shortMetricName(metric.label),
              style: TextStyle(
                fontSize: 10,
                height: 1,
                fontWeight: FontWeight.w600,
                color: scheme.outline,
              ),
            ),
            const SizedBox(width: 4),
            Text(
              metric.value,
              style: TextStyle(
                fontSize: 11,
                height: 1,
                fontWeight: metric.over ? FontWeight.w600 : FontWeight.w400,
                color: metric.over ? StatePalette.warn : null,
                fontFeatures: kTabularFigures,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
