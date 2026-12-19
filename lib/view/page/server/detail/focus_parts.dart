import 'dart:async';
import 'dart:math' as math;

import 'package:fl_lib/fl_lib.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/server/block_device.dart';
import 'package:server_box/data/model/server/server.dart';
import 'package:server_box/data/model/server/status/disk.dart';
import 'package:server_box/data/provider/server/metric.dart';
import 'package:server_box/data/provider/server/reading_fmt.dart';
import 'package:server_box/data/res/chart_palette.dart';
import 'package:server_box/view/page/server/card/style.dart';
import 'package:server_box/view/page/server/detail/metric_model.dart';
import 'package:server_box/view/widget/status/detail_transition.dart';

export 'package:server_box/view/widget/status/detail_transition.dart';

/// What the chart's place holds when the reading's section of the status
/// failed: that it did, what the machine said, what to do about it, and the
/// way to all of what it said.
///
/// Not a banner over the page — the other readings are fine, and a failure
/// that takes the page with it hides everything that worked. And not the
/// height of the chart it replaces: it was a line of grey monospace centred
/// in 216 points of nothing, which read as a chart that had not loaded yet
/// rather than as something having gone wrong.
///
/// What the machine said is cut to a few lines here. A missing command is
/// one line and a Python traceback is forty, and the card is for knowing
/// which; the whole of it is a press away, where it can be selected.
class ServerDetailReadingFailed extends StatelessWidget {
  const ServerDetailReadingFailed({
    super.key,
    required this.label,
    required this.error,
    required this.wide,
  });

  /// The reading's name, which is what the whole of [error] is shown under.
  final String label;

  /// What the reading's section of the status said instead of a reading.
  final String error;

  final bool wide;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const mono = TextStyle(fontSize: 12, height: 1.5, fontFamily: 'monospace');

    return Padding(
      padding: EdgeInsets.only(top: wide ? 17 : 13, bottom: wide ? 9 : 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error, size: 18, color: scheme.error),
              UIs.width7,
              Text(
                libL10n.fail,
                style: TextStyle(
                  fontSize: 13,
                  height: 1,
                  fontWeight: FontWeight.w500,
                  color: scheme.error,
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Container(
            // As wide as what it says where there is room, and the card's
            // width on a phone, where what it says is wider than that anyway.
            width: wide ? null : double.infinity,
            padding: wide
                ? const EdgeInsets.symmetric(horizontal: 13, vertical: 9)
                : const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: UIs.halfAlpha,
              borderRadius: BorderRadius.circular(7),
            ),
            child: Text(
              error.trim(),
              style: mono,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(height: 9),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Text(l10n.metricUnavailableTip, style: UIs.text13Grey),
          ),
          const SizedBox(height: 9),
          Btn.row(
            icon: const Icon(Icons.bug_report_outlined, size: 17),
            text: l10n.viewError,
            mainAxisSize: MainAxisSize.min,
            onTap: () => context.showSheet(
              title: label,
              child: SingleChildScrollView(
                child: SelectableText(error.trim(), style: mono),
              ),
              // Closed through the dialog's own context rather than this
              // card's: a poll that brings the reading back replaces the card
              // with the chart while the dialog is still open, and a context
              // that is no longer mounted has no navigator to pop.
              actionsBuilder: (ctx) => [
                Btn.text(
                  onTap: () => Pfs.copy(error.trim()),
                  text: libL10n.copy,
                ),
                Btn.text(
                  onTap: () => ctx.popSheet(),
                  text: libL10n.close,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The chart's place, holding a sentence instead of a chart.
///
/// The same block either way — a request in flight and a metric with nothing
/// stored are both "no line yet", and the card is one height whatever it is
/// showing. [waiting] adds the progress line: an indeterminate 3pt rule
/// rather than a spinner, because what is waiting is this strip and not the
/// page.
class ServerDetailChartNotice extends StatelessWidget {
  const ServerDetailChartNotice({
    super.key,
    required this.height,
    required this.text,
    this.waiting = false,
  });

  final double height;
  final String text;
  final bool waiting;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: Column(
        children: [
          if (waiting)
            const LinearProgressIndicator(minHeight: 3, backgroundColor: Colors.transparent),
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 17),
                child: Text(
                  text,
                  textAlign: TextAlign.center,
                  style: UIs.text12Grey,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// What goes with the headline where there is one column: what the number
/// is out of, then each of [stats], all written the way the first is.
///
/// Wrapped rather than cut short. A rate's line is a rate, its direction,
/// the other direction, a peak and a window, which is more than a phone is
/// wide — and the last of those is the one that says what the chart under
/// it covers. The number is about two of these lines tall, so a second run
/// still ends level with it.
class ServerDetailFacts extends StatelessWidget {
  const ServerDetailFacts({super.key, required this.note, required this.stats});

  final String note;
  final List<MetricStat> stats;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 13,
      runSpacing: 1,
      crossAxisAlignment: WrapCrossAlignment.end,
      children: [
        for (final fact in [
          if (note.isNotEmpty) note,
          for (final s in stats) '${s.v} ${s.k}',
        ])
          Text(
            fact,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: UIs.text13Grey,
          ),
      ],
    );
  }
}

/// What [ServerDetailFacts] says, where there is room to set each number over
/// its name.
class ServerDetailStats extends StatelessWidget {
  const ServerDetailStats({super.key, required this.stats});

  final List<MetricStat> stats;

  @override
  Widget build(BuildContext context) {
    if (stats.isEmpty) return UIs.placeholder;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, s) in stats.indexed) ...[
          if (i > 0) const SizedBox(width: 17),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                s.v,
                style: const TextStyle(
                  fontSize: 15,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              Text(s.k, style: UIs.text11Grey),
            ],
          ),
        ],
      ],
    );
  }
}

/// The control in the focus card's header that says how many devices a
/// metric has, and opens them.
class ServerDetailDeviceButton extends StatelessWidget {
  const ServerDetailDeviceButton({
    super.key,
    required this.label,
    required this.onTap,
    this.open,
  });

  final String label;
  final VoidCallback onTap;

  /// Whether what it opens is open, for one that unfolds in place rather
  /// than opening a sheet. Null for a sheet.
  final bool? open;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(7),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.list, size: 15, color: UIs.textGrey.color),
            UIs.width7,
            // The count is as long as the language makes it, and everything
            // in this header is competing for one line.
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: UIs.text12Grey,
              ),
            ),
            if (open case final open?)
              Icon(
                open ? Icons.expand_less : Icons.expand_more,
                size: 15,
                color: UIs.textGrey.color,
              ),
          ],
        ),
      ),
    );
  }
}

/// Computed grid geometry for [ServerCpuCoreBars], shared by painting,
/// pointer hit-testing, and tests.
final class CpuCoreGridLayout {
  const CpuCoreGridLayout({
    required this.style,
    required this.maxWidth,
    required this.cols,
    required this.rows,
    required this.totalRows,
    required this.collapsedRows,
    required this.visibleCount,
    required this.totalCount,
    required this.cellWidth,
    required this.cellHeight,
    required this.gap,
    required this.leftOffset,
    required this.topOffset,
    required this.totalHeight,
    required this.textDirection,
  });

  final StatusLayoutStyle style;
  final double maxWidth;
  final int cols;
  final int rows;
  final int totalRows;
  final int collapsedRows;
  final int visibleCount;
  final int totalCount;
  final double cellWidth;
  final double cellHeight;
  final double gap;
  final double leftOffset;
  final double topOffset;
  final double totalHeight;
  final TextDirection textDirection;

  bool get canCollapse => totalRows > collapsedRows;

  Rect cellRect(int index) {
    final row = index ~/ cols;
    final logicalCol = index % cols;
    final visualCol =
        textDirection == TextDirection.rtl ? cols - 1 - logicalCol : logicalCol;
    return Rect.fromLTWH(
      leftOffset + visualCol * (cellWidth + gap),
      topOffset + row * (cellHeight + gap),
      cellWidth,
      cellHeight,
    );
  }

  /// Vertical offset of [row] within the full grid.
  double rowTop(int row) => topOffset + row * (cellHeight + gap);

  int? hitTest(Offset position) {
    if (visibleCount <= 0 || cols <= 0 || rows <= 0) return null;
    if (!position.dx.isFinite || !position.dy.isFinite) return null;
    if (position.dx < leftOffset ||
        position.dx >= maxWidth ||
        position.dy < topOffset ||
        position.dy >= totalHeight) {
      return null;
    }
    final strideX = cellWidth + gap;
    final strideY = cellHeight + gap;
    if (strideX <= 0 || strideY <= 0) return null;
    final visualCol = ((position.dx - leftOffset) / strideX).floor();
    final row = ((position.dy - topOffset) / strideY).floor();
    if (visualCol < 0 || visualCol >= cols || row < 0 || row >= rows) {
      return null;
    }
    final inCellX = (position.dx - leftOffset) - visualCol * strideX;
    final inCellY = (position.dy - topOffset) - row * strideY;
    if (inCellX > cellWidth || inCellY > cellHeight) return null;
    final logicalCol =
        textDirection == TextDirection.rtl ? cols - 1 - visualCol : visualCol;
    final index = row * cols + logicalCol;
    return index >= 0 && index < visibleCount ? index : null;
  }

  @override
  bool operator ==(Object other) =>
      other is CpuCoreGridLayout &&
      other.style == style &&
      other.maxWidth == maxWidth &&
      other.cols == cols &&
      other.rows == rows &&
      other.totalRows == totalRows &&
      other.collapsedRows == collapsedRows &&
      other.visibleCount == visibleCount &&
      other.totalCount == totalCount &&
      other.cellWidth == cellWidth &&
      other.cellHeight == cellHeight &&
      other.gap == gap &&
      other.leftOffset == leftOffset &&
      other.topOffset == topOffset &&
      other.totalHeight == totalHeight &&
      other.textDirection == textDirection;

  @override
  int get hashCode => Object.hash(
    style,
    maxWidth,
    cols,
    rows,
    totalRows,
    collapsedRows,
    visibleCount,
    totalCount,
    cellWidth,
    cellHeight,
    gap,
    leftOffset,
    topOffset,
    totalHeight,
    textDirection,
  );
}

/// How busy each thread is, as a compact cell grid laid out in as many columns
/// as the width has room for.
///
/// Rendered with chunked [CustomPaint] strips (each bounded by a
/// [RepaintBoundary] of at most [_rowsPerChunk] rows) and a single shared
/// pointer/overlay controller so high-core hosts (e.g. 128–384+ threads) stay
/// responsive during initial mount, polling refreshes, and scrolling without
/// oversized offscreen textures. Grids taller than [defaultVisibleRows] fold by
/// default behind a toggle control.
class ServerCpuCoreBars extends StatefulWidget {
  const ServerCpuCoreBars({
    super.key,
    required this.cores,
    this.style = StatusLayoutStyle.bento,
    this.expanded,
    this.onToggleExpand,
    this.collapsedRows = defaultVisibleRows,
    this.alwaysShowFoldWhenExpanded = false,
  });

  /// Each thread's name and its busy share, 0-100, in the machine's order:
  /// a core that stays full is found by staying in its place.
  final List<({String id, double? used})> cores;

  final StatusLayoutStyle style;

  /// Whether every thread is shown when the grid exceeds [collapsedRows].
  /// When null, collapse state is kept locally on this widget.
  final bool? expanded;

  /// Called when the user toggles between collapsed and full core grids.
  final VoidCallback? onToggleExpand;

  /// Maximum visible rows when collapsed.
  final int collapsedRows;

  /// Keeps the fold button visible while [expanded] is true even if a wider
  /// container currently fits all cores within [collapsedRows] (e.g. a
  /// promoted full-width Bento panel whose fold action returns it to the side
  /// Hero column).
  final bool alwaysShowFoldWhenExpanded;

  /// How narrow a cell may be before a column is dropped.
  static const minWidth = 40.0;

  /// How many rows stay visible before folding behind a "Show all" control.
  static const defaultVisibleRows = 4;

  static const _rowsPerChunk = 8;
  static const _gap = 5.0;
  static const _hairlineWidth = 0.8;

  static Object? _cachedMetricsKey;
  static ({double minWidth, double height})? _cachedCellMetrics;

  /// Computes grid dimensions for [maxWidth] and [coreCount].
  static CpuCoreGridLayout computeLayout({
    required double maxWidth,
    required int coreCount,
    required StatusLayoutStyle style,
    required bool expanded,
    required TextScaler textScaler,
    required TextDirection textDirection,
    required TextStyle baseTextStyle,
    int collapsedRows = defaultVisibleRows,
  }) {
    final safeCollapsedRows = math.max(1, collapsedRows);
    if (maxWidth.isFinite && maxWidth <= 0) {
      return CpuCoreGridLayout(
        style: style,
        maxWidth: 0,
        cols: 0,
        rows: 0,
        totalRows: 0,
        collapsedRows: safeCollapsedRows,
        visibleCount: 0,
        totalCount: math.max(0, coreCount),
        cellWidth: 0,
        cellHeight: 0,
        gap: style == StatusLayoutStyle.crisp ? 0.0 : _gap,
        leftOffset: 0,
        topOffset: 0,
        totalHeight: 0,
        textDirection: textDirection,
      );
    }

    final safeWidth = maxWidth.isFinite ? maxWidth : minWidth;
    final safeCount = coreCount <= 0 ? 0 : coreCount;
    final isCrisp = style == StatusLayoutStyle.crisp;
    final gap = isCrisp ? 0.0 : _gap;
    final leftOffset = isCrisp ? _hairlineWidth : 0.0;
    final topOffset = isCrisp ? _hairlineWidth : 0.0;
    final contentWidth = math.max(0.0, safeWidth - leftOffset);
    final metrics = _cellMetricsFor(
      style: style,
      textScaler: textScaler,
      textDirection: textDirection,
      baseTextStyle: baseTextStyle,
    );
    final cols = math.max(
      1,
      ((contentWidth + gap) / (metrics.minWidth + gap)).floor(),
    );
    final totalRows = safeCount == 0 ? 0 : (safeCount + cols - 1) ~/ cols;
    final collapsed = !expanded && totalRows > safeCollapsedRows;
    final rows = collapsed ? safeCollapsedRows : totalRows;
    final visibleCount = collapsed
        ? math.min(safeCount, cols * safeCollapsedRows)
        : safeCount;
    final cellWidth = math.max(0.0, (contentWidth - gap * (cols - 1)) / cols);
    final cellHeight = metrics.height;
    final totalHeight = rows == 0
        ? 0.0
        : topOffset + rows * cellHeight + math.max(0, rows - 1) * gap;

    return CpuCoreGridLayout(
      style: style,
      maxWidth: safeWidth,
      cols: cols,
      rows: rows,
      totalRows: totalRows,
      collapsedRows: safeCollapsedRows,
      visibleCount: visibleCount,
      totalCount: safeCount,
      cellWidth: cellWidth,
      cellHeight: cellHeight,
      gap: gap,
      leftOffset: leftOffset,
      topOffset: topOffset,
      totalHeight: totalHeight,
      textDirection: textDirection,
    );
  }

  static ({double minWidth, double height}) _cellMetricsFor({
    required StatusLayoutStyle style,
    required TextScaler textScaler,
    required TextDirection textDirection,
    required TextStyle baseTextStyle,
  }) {
    final key = (style, textScaler, textDirection, baseTextStyle);
    if (_cachedMetricsKey == key && _cachedCellMetrics != null) {
      return _cachedCellMetrics!;
    }
    final scale = textScaler.scale(14) / 14;
    final ({double minWidth, double height}) metrics;
    if (style == StatusLayoutStyle.crisp) {
      final idSize = _measureText(
        'C99',
        baseTextStyle.copyWith(
          fontSize: 9,
          height: 1.1,
          fontFeatures: kTabularFigures,
        ),
        textScaler,
        textDirection,
      );
      final valSize = _measureText(
        '100%',
        baseTextStyle.copyWith(
          fontSize: 10,
          height: 1.1,
          fontWeight: FontWeight.w600,
          fontFeatures: kTabularFigures,
        ),
        textScaler,
        textDirection,
      );
      final height =
          (5.0 +
                  math.max(idSize.height, valSize.height) +
                  4.0 +
                  2.0 +
                  5.0 +
                  _hairlineWidth)
              .ceilToDouble();
      final fittedMinW =
          (idSize.width + 2.0 + valSize.width + 10.0 + _hairlineWidth)
              .ceilToDouble();
      metrics = (
        minWidth: math.max(math.max(56.0, 56.0 * scale), fittedMinW),
        height: height,
      );
    } else {
      final idSize = _measureText(
        'C999',
        baseTextStyle.copyWith(
          fontSize: 9.5,
          height: 1.15,
          fontFeatures: kTabularFigures,
        ),
        textScaler,
        textDirection,
      );
      final valSize = _measureText(
        '100%',
        baseTextStyle.copyWith(
          fontSize: 11,
          height: 1.15,
          fontWeight: FontWeight.w700,
          fontFeatures: kTabularFigures,
        ),
        textScaler,
        textDirection,
      );
      final height = (6.0 + idSize.height + 2.0 + valSize.height + 6.0)
          .ceilToDouble();
      final fittedMinW = (math.max(idSize.width, valSize.width) + 8.0)
          .ceilToDouble();
      metrics = (
        minWidth: math.max(
          math.max(minWidth, minWidth * math.min(scale, 1.35)),
          fittedMinW,
        ),
        height: height,
      );
    }
    _cachedMetricsKey = key;
    _cachedCellMetrics = metrics;
    return metrics;
  }

  static Size _measureText(
    String sample,
    TextStyle style,
    TextScaler textScaler,
    TextDirection textDirection,
  ) {
    final tp = TextPainter(
      text: TextSpan(text: sample, style: style),
      maxLines: 1,
      textDirection: textDirection,
      textScaler: textScaler,
    )..layout();
    final size = tp.size;
    tp.dispose();
    return size;
  }

  static String _shortCoreId(String id) {
    final lower = id.toLowerCase();
    if (lower.startsWith('cpu') && lower.length > 3) {
      return 'C${id.substring(3)}';
    }
    return id;
  }

  static double? _finitePct(double? used) =>
      used != null && used.isFinite ? used.clamp(0.0, 100.0) : null;

  static Color _toneOf(double? used, ColorScheme scheme, Color accent) {
    final v = _finitePct(used) ?? 0;
    if (v >= 85) return const Color(0xFFF87171);
    if (v >= 60) return const Color(0xFFFBBF24);
    if (v >= 30) return accent;
    return scheme.onSurface.withValues(alpha: 0.85);
  }

  /// Discrete bucket covering every color/visibility threshold in [_toneOf]
  /// and the progress bar fill so threshold crossings always trigger repaint.
  static int _toneBucket(double? used) {
    final v = _finitePct(used);
    if (v == null) return -1;
    if (v >= 85) return 5;
    if (v >= kServerAlertPercent) return 4;
    if (v >= 60) return 3;
    if (v >= 30) return 2;
    if (v > 0) return 1;
    return 0;
  }

  @override
  State<ServerCpuCoreBars> createState() => _ServerCpuCoreBarsState();
}

class _ServerCpuCoreBarsState extends State<ServerCpuCoreBars> {
  final _gridKey = GlobalKey();
  final _layerLink = LayerLink();
  final _overlayCtrl = OverlayPortalController();
  final _textCache = _CpuCoreTextCache();

  ScrollPosition? _scrollPosition;
  bool _localExpanded = false;
  int? _activeIndex;
  bool _fromHover = false;
  Timer? _hideTimer;
  CpuCoreGridLayout? _lastLayout;
  bool _hideScheduled = false;

  bool get _isExpanded => widget.expanded ?? _localExpanded;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final nextPos = Scrollable.maybeOf(context)?.position;
    if (nextPos != _scrollPosition) {
      _scrollPosition?.removeListener(_onScroll);
      _scrollPosition = nextPos;
      _scrollPosition?.addListener(_onScroll);
    }
  }

  @override
  void dispose() {
    _scrollPosition?.removeListener(_onScroll);
    _scrollPosition = null;
    _hideTimer?.cancel();
    _hideTimer = null;
    _textCache.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(ServerCpuCoreBars oldWidget) {
    super.didUpdateWidget(oldWidget);
    final active = _activeIndex;
    final invalidated =
        widget.expanded != oldWidget.expanded ||
        widget.style != oldWidget.style ||
        (active != null && active >= widget.cores.length);
    if (invalidated && (active != null || _overlayCtrl.isShowing)) {
      _activeIndex = null;
      _fromHover = false;
      _hideTimer?.cancel();
      _hideTimer = null;
      _scheduleOverlayHide();
    }
  }

  void _scheduleOverlayHide() {
    if (!_overlayCtrl.isShowing || _hideScheduled) return;
    _hideScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _hideScheduled = false;
      if (!mounted) return;
      if (_activeIndex == null && _overlayCtrl.isShowing) {
        _overlayCtrl.hide();
      }
    });
  }

  void _onScroll() {
    if (_activeIndex != null || _overlayCtrl.isShowing) {
      _hideTip();
    }
  }

  void _toggleExpand() {
    _hideTip();
    final cb = widget.onToggleExpand;
    if (cb != null) {
      cb();
    } else {
      setState(() => _localExpanded = !_localExpanded);
    }
  }

  void _showTip(int index, {required bool hover}) {
    _hideTimer?.cancel();
    _hideTimer = null;
    if (!hover) {
      _hideTimer = Timer(const Duration(milliseconds: 1500), _hideTip);
    }
    if (_activeIndex != index || _fromHover != hover) {
      setState(() {
        _activeIndex = index;
        _fromHover = hover;
      });
    }
    if (!_overlayCtrl.isShowing) {
      _overlayCtrl.show();
    }
  }

  void _hideTip() {
    _hideTimer?.cancel();
    _hideTimer = null;
    if (!mounted) return;
    if (_activeIndex != null || _fromHover) {
      setState(() {
        _activeIndex = null;
        _fromHover = false;
      });
    }
    if (_overlayCtrl.isShowing) {
      _overlayCtrl.hide();
    }
  }

  void _onTapUp(TapUpDetails details) {
    final layout = _lastLayout;
    if (layout == null) return;
    final hit = layout.hitTest(details.localPosition);
    if (hit == null) {
      _hideTip();
      return;
    }
    if (!_fromHover && _activeIndex == hit) {
      _hideTip();
      return;
    }
    _showTip(hit, hover: false);
  }

  void _onHover(PointerEvent event) {
    final layout = _lastLayout;
    if (layout == null) return;
    final hit = layout.hitTest(event.localPosition);
    if (hit == null) {
      if (_fromHover) _hideTip();
      return;
    }
    _showTip(hit, hover: true);
  }

  void _onExit(PointerEvent _) {
    if (_fromHover) _hideTip();
  }

  Widget _buildTooltipOverlay(BuildContext context) {
    final idx = _activeIndex;
    final layout = _lastLayout;
    if (idx == null ||
        layout == null ||
        idx < 0 ||
        idx >= layout.visibleCount ||
        idx >= widget.cores.length) {
      return const SizedBox.shrink();
    }
    final core = widget.cores[idx];
    final valid = ServerCpuCoreBars._finitePct(core.used);
    final label = '${core.id} · ${ReadingFmt.pct(valid)}';
    final cell = layout.cellRect(idx);
    final media = MediaQuery.of(context);
    final scheme = Theme.of(context).colorScheme;

    // Determine viewport clearance using global coordinates when attached so
    // scrolled grids still flip below near the AppBar.
    var placeBelow = cell.top < 44;
    final gridBox = _gridKey.currentContext?.findRenderObject() as RenderBox?;
    if (gridBox != null && gridBox.hasSize) {
      final globalTop = gridBox.localToGlobal(cell.topLeft).dy;
      final safeTop = media.padding.top + kToolbarHeight;
      placeBelow = globalTop - safeTop < 44;
    }

    // Snap anchor to left/center/right edge based on column zone so long labels
    // under high text scaling never clip past the grid edges.
    final Alignment followerAnchor;
    final double dx;
    if (layout.maxWidth <= 0 || cell.center.dx < layout.maxWidth * 0.25) {
      followerAnchor = placeBelow ? Alignment.topLeft : Alignment.bottomLeft;
      dx = cell.left.clamp(0.0, layout.maxWidth).toDouble();
    } else if (cell.center.dx > layout.maxWidth * 0.75) {
      followerAnchor = placeBelow ? Alignment.topRight : Alignment.bottomRight;
      dx = cell.right.clamp(0.0, layout.maxWidth).toDouble();
    } else {
      followerAnchor = placeBelow
          ? Alignment.topCenter
          : Alignment.bottomCenter;
      dx = cell.center.dx;
    }
    final dy = placeBelow ? cell.bottom + 6 : cell.top - 6;

    return Align(
      alignment: Alignment.topLeft,
      child: CompositedTransformFollower(
        link: _layerLink,
        showWhenUnlinked: false,
        targetAnchor: Alignment.topLeft,
        followerAnchor: followerAnchor,
        offset: Offset(dx, dy),
        child: IgnorePointer(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: math.max(120.0, media.size.width - 24),
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: scheme.inverseSurface,
                borderRadius: BorderRadius.circular(6),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x33000000),
                    blurRadius: 8,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.2,
                    color: scheme.onInverseSurface,
                    fontFeatures: kTabularFigures,
                    decoration: TextDecoration.none,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildToggleButton(ColorScheme scheme, {required bool expanded}) {
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: _toggleExpand,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                expanded
                    ? libL10n.fold
                    : l10n.showAllFmt(widget.cores.length),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.2,
                  color: scheme.primary,
                ),
              ),
            ),
            const SizedBox(width: 2),
            Icon(
              expanded ? Icons.expand_less : Icons.expand_more,
              size: 15,
              color: scheme.primary,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = ChartPalette.accent;
    final textScaler = MediaQuery.textScalerOf(context);
    final textDirection = Directionality.of(context);
    final baseTextStyle = DefaultTextStyle.of(context).style;
    final expanded = _isExpanded;

    return LayoutBuilder(
      builder: (_, box) {
        final layout = ServerCpuCoreBars.computeLayout(
          maxWidth: box.maxWidth,
          coreCount: widget.cores.length,
          style: widget.style,
          expanded: expanded,
          textScaler: textScaler,
          textDirection: textDirection,
          baseTextStyle: baseTextStyle,
          collapsedRows: widget.collapsedRows,
        );
        _lastLayout = layout;
        final active = _activeIndex;
        final int? effectiveActive;
        if (active != null && active < layout.visibleCount) {
          effectiveActive = active;
        } else {
          effectiveActive = null;
          if (active != null) {
            _activeIndex = null;
            _fromHover = false;
            _hideTimer?.cancel();
            _hideTimer = null;
            _scheduleOverlayHide();
          }
        }

        if (layout.rows == 0 || layout.maxWidth <= 0) {
          return const SizedBox.shrink();
        }

        final chunks = <Widget>[];
        for (
          var startRow = 0;
          startRow < layout.rows;
          startRow += ServerCpuCoreBars._rowsPerChunk
        ) {
          if (startRow > 0 && layout.gap > 0) {
            chunks.add(SizedBox(height: layout.gap));
          }
          final endRow = math.min(
            layout.rows,
            startRow + ServerCpuCoreBars._rowsPerChunk,
          );
          final chunkRows = endRow - startRow;
          final chunkTopOffset = startRow == 0 ? layout.topOffset : 0.0;
          final chunkHeight =
              chunkTopOffset +
              chunkRows * layout.cellHeight +
              math.max(0, chunkRows - 1) * layout.gap;
          chunks.add(
            RepaintBoundary(
              child: CustomPaint(
                size: Size(layout.maxWidth, chunkHeight),
                painter: _ServerCpuCoreBarsPainter(
                  cores: widget.cores,
                  layout: layout,
                  startRow: startRow,
                  endRow: endRow,
                  scheme: scheme,
                  accent: accent,
                  baseTextStyle: baseTextStyle,
                  textScaler: textScaler,
                  activeIndex: effectiveActive,
                  textCache: _textCache,
                ),
              ),
            ),
          );
        }

        final grid = OverlayPortal(
          controller: _overlayCtrl,
          overlayChildBuilder: _buildTooltipOverlay,
          child: CompositedTransformTarget(
            key: _gridKey,
            link: _layerLink,
            child: MouseRegion(
              onHover: _onHover,
              onExit: _onExit,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: _onTapUp,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: chunks,
                ),
              ),
            ),
          ),
        );

        final animatedGrid = ServerDetailEased(
          duration: Durations.medium1,
          child: grid,
        );

        final showToggle =
            layout.canCollapse ||
            (expanded && widget.alwaysShowFoldWhenExpanded);
        if (!showToggle) return animatedGrid;

        final showTopFold = expanded && layout.rows > layout.collapsedRows * 2;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showTopFold) ...[
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: _buildToggleButton(scheme, expanded: true),
              ),
              const SizedBox(height: 2),
            ],
            animatedGrid,
            const SizedBox(height: 4),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: _buildToggleButton(scheme, expanded: expanded),
            ),
          ],
        );
      },
    );
  }
}

final class _CpuCoreTextCache {
  static const _minIdEntries = 1024;
  static const _maxValEntries = 256;

  Object? _signature;
  int _idLimit = _minIdEntries;
  final _idPainters = <Object, TextPainter>{};
  final _valPainters = <Object, TextPainter>{};

  void syncSignature(Object signature, {int coreCount = 0}) {
    _idLimit = math.max(_minIdEntries, coreCount * 4);
    if (_signature == signature) return;
    dispose();
    _signature = signature;
  }

  TextPainter obtainId({
    required String shortId,
    required TextStyle style,
    required double maxWidth,
    required TextScaler textScaler,
    required TextDirection textDirection,
  }) {
    final widthBucket = (maxWidth * 2).round();
    final key = (shortId, widthBucket);
    final existing = _idPainters.remove(key);
    if (existing != null) {
      _idPainters[key] = existing;
      return existing;
    }
    if (_idPainters.length >= _idLimit) {
      final oldestKey = _idPainters.keys.first;
      _idPainters.remove(oldestKey)?.dispose();
    }
    final tp = TextPainter(
      text: TextSpan(text: shortId, style: style),
      maxLines: 1,
      ellipsis: '…',
      textDirection: textDirection,
      textScaler: textScaler,
    )..layout(maxWidth: maxWidth);
    _idPainters[key] = tp;
    return tp;
  }

  TextPainter obtainVal({
    required String valText,
    required Color color,
    required TextStyle style,
    required double maxWidth,
    required TextScaler textScaler,
    required TextDirection textDirection,
  }) {
    final key = (valText, color.toARGB32(), (maxWidth * 2).round());
    final existing = _valPainters.remove(key);
    if (existing != null) {
      _valPainters[key] = existing;
      return existing;
    }
    if (_valPainters.length >= _maxValEntries) {
      final oldestKey = _valPainters.keys.first;
      _valPainters.remove(oldestKey)?.dispose();
    }
    final tp = TextPainter(
      text: TextSpan(text: valText, style: style.copyWith(color: color)),
      maxLines: 1,
      ellipsis: '…',
      textDirection: textDirection,
      textScaler: textScaler,
    )..layout(maxWidth: maxWidth);
    _valPainters[key] = tp;
    return tp;
  }

  void dispose() {
    for (final tp in _idPainters.values) {
      tp.dispose();
    }
    _idPainters.clear();
    for (final tp in _valPainters.values) {
      tp.dispose();
    }
    _valPainters.clear();
  }
}

final class _ServerCpuCoreBarsPainter extends CustomPainter {
  _ServerCpuCoreBarsPainter({
    required this.cores,
    required this.layout,
    required this.startRow,
    required this.endRow,
    required this.scheme,
    required this.accent,
    required this.baseTextStyle,
    required this.textScaler,
    required this.activeIndex,
    required this.textCache,
  });

  final List<({String id, double? used})> cores;
  final CpuCoreGridLayout layout;
  final int startRow;
  final int endRow;
  final ColorScheme scheme;
  final Color accent;
  final TextStyle baseTextStyle;
  final TextScaler textScaler;
  final int? activeIndex;
  final _CpuCoreTextCache textCache;

  int get _startIndex => startRow * layout.cols;
  int get _endIndex => math.min(endRow * layout.cols, layout.visibleCount);

  double get _chunkOriginY => startRow == 0 ? 0.0 : layout.rowTop(startRow);

  @override
  void paint(Canvas canvas, Size size) {
    if (layout.visibleCount <= 0 ||
        layout.rows <= 0 ||
        startRow >= endRow ||
        size.width <= 0 ||
        size.height <= 0) {
      return;
    }

    final track = scheme.onSurface.withValues(alpha: 0.08);
    final hairline = scheme.outlineVariant.withValues(alpha: 0.45);
    final isCrisp = layout.style == StatusLayoutStyle.crisp;

    textCache.syncSignature((
      layout.style,
      textScaler,
      layout.textDirection,
      baseTextStyle,
      scheme.outline.toARGB32(),
      scheme.onSurface.toARGB32(),
      accent.toARGB32(),
      (layout.cellWidth * 2).round(),
    ), coreCount: layout.visibleCount);

    if (isCrisp) {
      _paintCrisp(canvas, track, hairline);
    } else {
      _paintBento(canvas);
    }
  }

  void _paintBento(Canvas canvas) {
    final originY = _chunkOriginY;
    final bgPaint = Paint()..style = PaintingStyle.fill;
    final activeBorderPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = scheme.primary;
    final idStyle = baseTextStyle.copyWith(
      fontSize: 9.5,
      height: 1.15,
      color: scheme.outline,
      fontFeatures: kTabularFigures,
    );
    final valBaseStyle = baseTextStyle.copyWith(
      fontSize: 11,
      height: 1.15,
      fontWeight: FontWeight.w700,
      fontFeatures: kTabularFigures,
    );
    final maxTextWidth = math.max(0.0, layout.cellWidth - 8.0);
    const radius = Radius.circular(6);

    for (var row = startRow; row < endRow; row++) {
      final rowStart = row * layout.cols;
      final rowEnd = math.min(rowStart + layout.cols, layout.visibleCount);
      for (var i = rowStart; i < rowEnd; i++) {
        final core = cores[i];
        final rect = layout.cellRect(i).shift(Offset(0, -originY));
        final valid = ServerCpuCoreBars._finitePct(core.used);
        final v = valid ?? 0.0;
        bgPaint.color = v >= 85
            ? const Color(0xFFEF4444).withValues(alpha: 0.16)
            : v >= 60
            ? const Color(0xFFF59E0B).withValues(alpha: 0.15)
            : v >= 30
            ? accent.withValues(alpha: 0.14)
            : scheme.onSurface.withValues(alpha: 0.045);

        final rrect = RRect.fromRectAndRadius(rect, radius);
        canvas.drawRRect(rrect, bgPaint);

        if (activeIndex == i) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(rect.deflate(0.6), radius),
            activeBorderPaint,
          );
        }

        if (maxTextWidth <= 0) continue;

        final idTp = textCache.obtainId(
          shortId: ServerCpuCoreBars._shortCoreId(core.id),
          style: idStyle,
          maxWidth: maxTextWidth,
          textScaler: textScaler,
          textDirection: layout.textDirection,
        );
        final valText = valid == null ? '--' : '${v.round()}%';
        final valTp = textCache.obtainVal(
          valText: valText,
          color: ServerCpuCoreBars._toneOf(valid, scheme, accent),
          style: valBaseStyle,
          maxWidth: maxTextWidth,
          textScaler: textScaler,
          textDirection: layout.textDirection,
        );

        final contentHeight = idTp.height + 2.0 + valTp.height;
        final startY = rect.top + (rect.height - contentHeight) / 2;
        idTp.paint(
          canvas,
          Offset(rect.left + (rect.width - idTp.width) / 2, startY),
        );
        valTp.paint(
          canvas,
          Offset(
            rect.left + (rect.width - valTp.width) / 2,
            startY + idTp.height + 2.0,
          ),
        );
      }
    }
  }

  void _paintCrisp(Canvas canvas, Color track, Color hairline) {
    final originY = _chunkOriginY;
    const hw = ServerCpuCoreBars._hairlineWidth;
    final linePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = hw
      ..color = hairline;
    final trackPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = track;
    final fillPaint = Paint()..style = PaintingStyle.fill;
    final activeBorderPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = scheme.primary;

    final idStyle = baseTextStyle.copyWith(
      fontSize: 9,
      height: 1.1,
      color: scheme.outline,
      fontFeatures: kTabularFigures,
    );
    final valBaseStyle = baseTextStyle.copyWith(
      fontSize: 10,
      height: 1.1,
      fontWeight: FontWeight.w600,
      fontFeatures: kTabularFigures,
    );
    final isRtl = layout.textDirection == TextDirection.rtl;
    final innerW = math.max(0.0, layout.cellWidth - 10.0 - hw);

    for (var row = startRow; row < endRow; row++) {
      final rowStart = row * layout.cols;
      final rowEnd = math.min(rowStart + layout.cols, layout.visibleCount);
      for (var i = rowStart; i < rowEnd; i++) {
        final core = cores[i];
        final logicalCol = i % layout.cols;
        final visualCol = isRtl ? layout.cols - 1 - logicalCol : logicalCol;
        final rect = layout.cellRect(i).shift(Offset(0, -originY));
        final valid = ServerCpuCoreBars._finitePct(core.used);
        final v = valid ?? 0.0;

        // Top hairline on the first row; left hairline on the leftmost cell of
        // each row (including a partial last row in RTL).
        if (row == 0) {
          final topLeft = visualCol == 0 ? rect.left - hw : rect.left;
          canvas.drawLine(
            Offset(topLeft, hw / 2),
            Offset(rect.right, hw / 2),
            linePaint,
          );
        }
        final isLeftmostCell =
            visualCol == 0 || (isRtl && i == rowEnd - 1);
        if (isLeftmostCell) {
          final leftX = rect.left - hw / 2;
          canvas.drawLine(
            Offset(leftX, row == 0 ? 0.0 : rect.top),
            Offset(leftX, rect.bottom),
            linePaint,
          );
        }

        // Right and bottom hairlines per cell.
        final rightX = rect.right - hw / 2;
        final bottomY = rect.bottom - hw / 2;
        canvas.drawLine(
          Offset(rightX, rect.top),
          Offset(rightX, rect.bottom),
          linePaint,
        );
        canvas.drawLine(
          Offset(rect.left, bottomY),
          Offset(rect.right, bottomY),
          linePaint,
        );

        if (activeIndex == i) {
          canvas.drawRect(rect.deflate(1.0), activeBorderPaint);
        }

        if (innerW <= 0) continue;

        final valText = valid == null ? '--' : '${v.round()}%';
        final valTp = textCache.obtainVal(
          valText: valText,
          color: ServerCpuCoreBars._toneOf(valid, scheme, accent),
          style: valBaseStyle,
          maxWidth: innerW,
          textScaler: textScaler,
          textDirection: layout.textDirection,
        );
        final idMaxW = math.max(0.0, innerW - valTp.width - 2.0);
        final idTp = idMaxW > 0
            ? textCache.obtainId(
                shortId: ServerCpuCoreBars._shortCoreId(core.id),
                style: idStyle,
                maxWidth: idMaxW,
                textScaler: textScaler,
                textDirection: layout.textDirection,
              )
            : null;

        final topRowH = math.max(idTp?.height ?? 0.0, valTp.height);
        final textTop = rect.top + 5.0;
        final innerLeft = rect.left + 5.0;
        final innerRight = rect.right - 5.0 - hw;
        if (isRtl) {
          valTp.paint(
            canvas,
            Offset(innerLeft, textTop + (topRowH - valTp.height) / 2),
          );
          if (idTp != null) {
            idTp.paint(
              canvas,
              Offset(
                innerRight - idTp.width,
                textTop + (topRowH - idTp.height) / 2,
              ),
            );
          }
        } else {
          if (idTp != null) {
            idTp.paint(
              canvas,
              Offset(innerLeft, textTop + (topRowH - idTp.height) / 2),
            );
          }
          valTp.paint(
            canvas,
            Offset(
              innerRight - valTp.width,
              textTop + (topRowH - valTp.height) / 2,
            ),
          );
        }

        final barTop = textTop + topRowH + 4.0;
        final barWidth = math.max(0.0, innerRight - innerLeft);
        final trackRect = Rect.fromLTWH(innerLeft, barTop, barWidth, 2.0);
        canvas.drawRect(trackRect, trackPaint);

        final fillW = barWidth * (v / 100.0);
        if (fillW > 0) {
          fillPaint.color = v >= kServerAlertPercent
              ? StatePalette.warn
              : accent;
          final fillLeft = isRtl ? innerRight - fillW : innerLeft;
          canvas.drawRect(
            Rect.fromLTWH(fillLeft, barTop, fillW, 2.0),
            fillPaint,
          );
        }
      }
    }
  }

  int? _localActive(int? index) =>
      index != null && index >= _startIndex && index < _endIndex ? index : null;

  @override
  bool shouldRepaint(_ServerCpuCoreBarsPainter oldDelegate) {
    if (oldDelegate.layout != layout ||
        oldDelegate.startRow != startRow ||
        oldDelegate.endRow != endRow ||
        oldDelegate._localActive(oldDelegate.activeIndex) !=
            _localActive(activeIndex) ||
        oldDelegate.scheme != scheme ||
        oldDelegate.accent != accent ||
        oldDelegate.baseTextStyle != baseTextStyle ||
        oldDelegate.textScaler != textScaler) {
      return true;
    }
    if (identical(oldDelegate.cores, cores)) return false;
    final start = _startIndex;
    final end = _endIndex;
    if (oldDelegate.cores.length < end || cores.length < end) return true;
    for (var i = start; i < end; i++) {
      final a = oldDelegate.cores[i];
      final b = cores[i];
      if (a.id != b.id ||
          ServerCpuCoreBars._finitePct(a.used)?.round() !=
              ServerCpuCoreBars._finitePct(b.used)?.round() ||
          ServerCpuCoreBars._toneBucket(a.used) !=
              ServerCpuCoreBars._toneBucket(b.used)) {
        return true;
      }
    }
    return false;
  }
}

/// A disk and what it is at, with the disks under it a step further in.
class ServerDetailDiskItem extends StatelessWidget {
  const ServerDetailDiskItem({
    super.key,
    required this.disk,
    required this.status,
    this.depth = 0,
  });

  final Disk disk;

  /// What each disk's read and write rates are looked up in.
  final ServerStatus status;

  /// How many disks this one is under.
  final int depth;

  @override
  Widget build(BuildContext context) {
    final items = <Widget>[];

    items.add(_row());

    // Flatten the subtree while preserving its depth for indentation.
    if (disk.children.isNotEmpty) {
      for (final childDisk in disk.children) {
        items.add(
          ServerDetailDiskItem(
            disk: childDisk,
            status: status,
            depth: depth + 1,
          ),
        );
      }
    }

    return Column(children: items);
  }

  Widget _row() {
    final (read, write) = status.diskIO.getSpeed(disk.path);
    final text = () {
      final use = '${l10n.used} ${disk.used.kb2Str} / ${disk.size.kb2Str}';
      if (read == null || write == null) return use;
      return '$use\n${l10n.read} $read | ${l10n.write} $write';
    }();

    return Padding(
      padding: EdgeInsets.only(
        left: 17.0 + (depth * 15.0), // Indent based on depth
        right: 17.0,
        top: 5.0,
        bottom: 5.0,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  disk.mount.isEmpty
                      ? disk.path
                      : '${disk.path} (${disk.mount})',
                  style: UIs.text12,
                ),
                Text(text, style: UIs.text12Grey),
              ],
            ),
          ),
          if (disk.size > BigInt.zero)
            SizedBox(
              height: 41,
              width: 41,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CircularProgressIndicator(
                    value: disk.usedPercent / 100,
                    strokeWidth: 5,
                    backgroundColor: UIs.halfAlpha,
                    color: UIs.primaryColor,
                  ),
                  Text('${disk.usedPercent}%', style: UIs.text12Grey),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// A block device and, indented under it, what it is split into.
///
/// What a disk is and whether it is in use: the model and transport of a whole
/// disk, the filesystem and mount point of a part, and what nothing uses
/// (#1829). Whether a device is in use is the parser's answer, which also
/// counts what is built on it and LVM, RAID and LUKS members.
class ServerDetailBlockDeviceItem extends StatelessWidget {
  const ServerDetailBlockDeviceItem({
    super.key,
    required this.device,
    this.depth = 0,
  });

  final BlockDevice device;
  final int depth;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _row(),
        for (final child in device.children)
          ServerDetailBlockDeviceItem(device: child, depth: depth + 1),
      ],
    );
  }

  Widget _row() {
    final d = device;
    final facts = [d.size.bytes2Str, d.kind, ?d.tran, ?d.fsType].join(' · ');
    final mount = d.mount ?? (d.inUse ? null : l10n.notMounted);
    return Padding(
      padding: EdgeInsets.only(
        left: 17.0 + (depth * 15.0),
        right: 17.0,
        top: 5.0,
        bottom: 5.0,
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              d.model == null ? d.name : '${d.name} (${d.model})',
              style: UIs.text12,
            ),
            Text(
              mount == null ? facts : '$facts\n$mount',
              style: UIs.text12Grey,
            ),
          ],
        ),
      ),
    );
  }
}
