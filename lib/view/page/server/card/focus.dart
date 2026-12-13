import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:fl_lib/fl_lib.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/data/provider/server/metric.dart';
import 'package:server_box/data/provider/server/reading_fmt.dart';
import 'package:server_box/data/res/chart_palette.dart';
import 'package:server_box/view/page/server/card/arrival.dart';
import 'package:server_box/view/page/server/card/chart_hero.dart';
import 'package:server_box/view/page/server/card/style.dart';
import 'package:server_box/view/page/server/chart.dart';
import 'package:server_box/view/widget/status/element_flight.dart';
import 'package:server_box/view/widget/status/metric_row.dart';
import 'package:server_box/view/widget/status/sizes.dart';

/// When the chart's scale arrives, over the movement that takes the card to
/// the page.
const _kChartAxis = Interval(0.5, 1);

/// One reading drawn in full at rest directly on the card surface, morphing
/// seamlessly into the detail page's own focus card (`openness: 0..1`).
class ServerCardFocus extends StatelessWidget {
  const ServerCardFocus({
    super.key,
    required this.metric,
    required this.others,
    required this.name,
    required this.openness,
    required this.stale,
    this.staleAt,
    required this.twoColumns,
    required this.onTap,
    required this.onPromote,
    this.selected,
    this.heroId,
    this.chartAnchor,
    this.hideChart = false,
  });

  final ServerMetric metric;
  final List<ServerMetric> others;
  final String name;
  final double openness;
  final bool stale;
  final DateTime? staleAt;
  final bool twoColumns;
  final bool? selected;
  final VoidCallback onTap;
  final ValueChanged<ServerMetricKind> onPromote;
  final String? heroId;
  final FlightAnchorBinding? chartAnchor;
  final bool hideChart;

  @override
  Widget build(BuildContext context) {
    final m = metric;
    final t = openness.clamp(0.0, 1.0);
    final scheme = Theme.of(context).colorScheme;
    final drawn = m.samples.any((v) => v != null && v.isFinite);
    final height = lerpDouble(
      drawn ? ServerCardSizes.chart : 0,
      twoColumns
          ? ServerCardSizes.openChart
          : ServerCardSizes.openChartNarrow,
      t,
    )!;

    // At rest (`t == 0`) the Bento well leads with the big figure + compact
    // metric pill on the left and the note on the right. As `t -> 1`, the row
    // morphs into the detail page's exact head row (`icon + label` at `openHead`
    // height) while `_headline` grows beneath it — so the handover to
    // `ServerDetailPage` shifts by zero pixels.
    final valueStyle = TextStyle(
      fontSize: ServerCardSizes.big,
      height: 1,
      fontWeight: FontWeight.w600,
      color: m.over ? StatePalette.warn : null,
      fontFeatures: kTabularFigures,
    );
    final labelStyle = TextStyle(
      fontSize: lerpDouble(11.5, 13, t),
      fontWeight: FontWeight.w600,
      color: Color.lerp(ChartPalette.accent, scheme.onSurface, t),
    );
    // Shared by natural width: two `Flexible`s at one flex each get half the
    // row apiece, and a long figure was cut beside a short label with room to
    // spare. Measured here rather than in a LayoutBuilder, which the card's
    // intrinsic sizing (ShapeCross) cannot ask.
    final scaler = MediaQuery.textScalerOf(context);
    int flexOf(String text, TextStyle style, {double pad = 0}) => math.max(
      1,
      (cachedTabularTextWidth(text, style, scaler) + pad).ceil(),
    );

    final detailLead = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (t > 0) ...[
          Opacity(
            opacity: t,
            child: SizedBox(
              width: 18 * t,
              child: Icon(m.icon, size: 18, color: ChartPalette.accent),
            ),
          ),
          SizedBox(width: 9 * t),
        ],
        if (t < 1)
          Flexible(
            flex: flexOf(m.value, valueStyle, pad: 6),
            child: ClipRect(
              child: Align(
                alignment: Alignment.centerLeft,
                widthFactor: 1 - t,
                child: Opacity(
                  opacity: 1 - t,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Text(
                      m.value,
                      style: valueStyle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
            ),
          ),
        Flexible(
          flex: flexOf(m.label, labelStyle),
          child: Text(
            m.label,
            style: labelStyle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );

    final body = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: t <= 0
                ? 0
                : lerpDouble(ServerCardSizes.big, ServerCardSizes.openHead, t)!,
          ),
          child: LayoutBuilder(
            builder: (_, cons) => Row(
              children: [
                // Its natural width, short of the gap after it: the lead
                // ellipsizes before the row overflows.
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: math.max(0, cons.maxWidth - 7),
                  ),
                  child: others.isNotEmpty
                      ? ServerCardSwitch(
                          lead: detailLead,
                          others: others,
                          title: name,
                          moving: t > 0,
                          selected: selected,
                          onTap: onTap,
                          onPromote: onPromote,
                          glyph: 1 - t,
                        )
                      : detailLead,
                ),
                const SizedBox(width: 7),
                if (t < 1 && m.note.isNotEmpty)
                  Expanded(
                    child: Opacity(
                      opacity: 1 - t,
                      child: Text(
                        m.note,
                        textAlign: TextAlign.end,
                        style: TextStyle(
                          fontSize: 11,
                          height: 1.2,
                          color: scheme.outline,
                          fontFeatures: kTabularFigures,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                else
                  const Spacer(),
              ],
            ),
          ),
        ),
        if (t > 0) _headline(m, t),
        if (drawn) SizedBox(height: lerpDouble(ServerCardSizes.gap, 0, t)),
        if (drawn || t > 0) _chart(m, stale: stale, height: height, t: t),
      ],
    );

    return _surface(context, t, child: body, padding: ServerCardSizes.focusPad);
  }

  /// Shared chart spec builder for both Bento and Crisp server cards so card
  /// curves match the detail page's time window, scale, and styling.
  static MetricChartSpec chartSpec(
    ServerMetric m, {
    required bool stale,
    DateTime? staleAt,
    required double height,
    double axis = 0,
    bool areaFill = true,
    bool showEndDot = false,
  }) {
    final lineColor = stale
        ? StatePalette.idle
        : m.over
        ? StatePalette.warn
        : ChartPalette.accent;
    final series = [HistorySeries(m.label, lineColor, m.samples)];
    final until = stale
        ? (staleAt != null && m.times.isNotEmpty
              ? serverStaleChartUntil(m.times.last, staleAt)
              : DateTime.now().millisecondsSinceEpoch)
        : null;
    return MetricChartSpec(
      series: series,
      format: m.format,
      times: m.times,
      window: watchedWindow(m.times, series, until: until),
      binaryScale: m.binary,
      height: height,
      fill: true,
      axis: axis,
      areaFill: areaFill,
      showEndDot: showEndDot,
    );
  }

  Widget _chart(
    ServerMetric m, {
    required bool stale,
    required double height,
    required double t,
  }) {
    final axis = _kChartAxis.transform(t);
    return FlightAnchor(
      binding: chartAnchor,
      child: Visibility(
        maintainSize: true,
        maintainAnimation: true,
        maintainState: true,
        visible: !hideChart,
        child: ServerChartHero(
          id: heroId ?? '',
          enabled: heroId != null,
          child: SizedBox(
            height: height,
            child: RepaintBoundary(
              child: Held(
                hold: t > 0 && axis <= 0,
                child: MetricChart(
                  chartSpec(
                    m,
                    stale: stale,
                    staleAt: staleAt,
                    height: height,
                    axis: axis,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _headline(ServerMetric m, double t) {
    return ServerCardReveal(
      shown: t,
      child: Padding(
        padding: const EdgeInsets.only(top: 7),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              m.value,
              style: const TextStyle(
                fontSize: 27,
                fontFeatures: kTabularFigures,
              ),
            ),
            const SizedBox(width: 9),
            Flexible(
              child: Text(
                m.bigNote,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, color: Colors.grey),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _surface(
    BuildContext context,
    double t, {
    required Widget child,
    required EdgeInsets padding,
  }) {
    if (t <= 0) return child;
    return FadingCard(
      outline: blockOutlineAt(t),
      color: cardColorOf(context).withValues(alpha: blockSurfaceAt(t)),
      margin: EdgeInsets.lerp(EdgeInsets.zero, const EdgeInsets.all(4), t),
      child: Padding(
        padding: EdgeInsets.lerp(EdgeInsets.zero, padding, t)!,
        child: child,
      ),
    );
  }
}

/// The name of the reading drawn in full, and the way to draw another.
class ServerCardSwitch extends StatelessWidget {
  const ServerCardSwitch({
    super.key,
    required this.lead,
    required this.others,
    required this.title,
    required this.onTap,
    required this.onPromote,
    this.moving = false,
    this.selected,
    this.glyph = 1,
  });

  final Widget lead;
  final double glyph;
  final List<ServerMetric> others;
  final String title;
  final bool moving;
  final bool? selected;
  final VoidCallback onTap;
  final ValueChanged<ServerMetricKind> onPromote;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: moving,
      child: Builder(
        builder: (context) => Semantics(
          button: true,
          label: libL10n.switch_,
          child: InkWell(
            borderRadius: BorderRadius.circular(7),
            onTap: selected == null
                ? () => _pickReading(context, others)
                : onTap,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(child: lead),
                SizedBox(
                  width: 18,
                  height: ServerCardSizes.big,
                  child: Opacity(
                    opacity: glyph.clamp(0.0, 1.0),
                    child: const Icon(
                      Icons.unfold_more,
                      size: 14,
                      color: Colors.grey,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _pickReading(BuildContext context, List<ServerMetric> others) {
    final at = contextMenuAnchorBelow(context);
    showContextMenu(
      context,
      [
        for (final m in others)
          ContextMenuAction(
            icon: m.icon,
            text: m.label,
            note: m.value,
            onTap: () => onPromote(m.kind),
          ),
      ],
      title: title,
      at: at,
    );
  }
}
