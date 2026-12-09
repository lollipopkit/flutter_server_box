import 'dart:math' as math;

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/provider/server/metric.dart';
import 'package:server_box/data/res/chart_palette.dart';
import 'package:server_box/data/store/setting.dart';
import 'package:server_box/data/store/stores.dart';

/// Visual layout preset for the Status tab (Cards, Rows, Grid, and Overview).
///
/// Stored by [name] in [Stores.setting.statusLayoutStyle].
enum StatusLayoutStyle {
  /// Telemetry Bento: inset chart well, persistent tri-metric cells on cards,
  /// grouped CardX row containers, and readable sparkline + tri-bar grid tiles.
  bento(Icons.dashboard_outlined),

  /// Swiss Crisp: flat high-contrast typography, split-horizon cards, hairline
  /// tables, and bottom-edged square grid tiles.
  crisp(Icons.view_stream_outlined);

  const StatusLayoutStyle(this.icon);

  final IconData icon;

  String get label => switch (this) {
    bento => l10n.layoutStyleBento,
    crisp => l10n.layoutStyleCrisp,
  };

  static StatusLayoutStyle fromName(String? raw) =>
      values.firstWhereOrNull((e) => e.name == raw) ?? bento;
}

/// Persistent accessor for [StatusLayoutStyle].
abstract final class StatusLayoutPref {
  static StatusLayoutStyle get current => getIt.isRegistered<SettingStore>()
      ? StatusLayoutStyle.fromName(Stores.setting.statusLayoutStyle.fetch())
      : StatusLayoutStyle.bento;

  static void put(StatusLayoutStyle style) {
    if (!getIt.isRegistered<SettingStore>()) return;
    Stores.setting.statusLayoutStyle.put(style.name);
  }
}

/// Riverpod provider synchronizing [StatusLayoutStyle] with
/// [Stores.setting.statusLayoutStyle] so views watch it declaratively without
/// manual `ValueListenableBuilder` boilerplate.
final statusLayoutStyleProvider =
    NotifierProvider<StatusLayoutStyleNotifier, StatusLayoutStyle>(
      StatusLayoutStyleNotifier.new,
    );

final class StatusLayoutStyleNotifier extends Notifier<StatusLayoutStyle> {
  @override
  StatusLayoutStyle build() {
    if (!getIt.isRegistered<SettingStore>()) return StatusLayoutStyle.bento;
    final listenable = Stores.setting.statusLayoutStyle.listenable();
    void sync() {
      final next = StatusLayoutStyle.fromName(listenable.value);
      if (state != next) state = next;
    }

    listenable.addListener(sync);
    ref.onDispose(() => listenable.removeListener(sync));
    return StatusLayoutStyle.fromName(listenable.value);
  }

  void setStyle(StatusLayoutStyle style) {
    StatusLayoutPref.put(style);
    state = style;
  }
}

/// Primary metric displayed as the headline readout on Status grid tiles.
enum ServerGridFocusKind {
  cpu(ServerMetricKind.cpu),
  mem(ServerMetricKind.mem),
  disk(ServerMetricKind.disk),
  temp(ServerMetricKind.temp);

  const ServerGridFocusKind(this.metricKind);

  final ServerMetricKind metricKind;

  String get label => switch (this) {
    cpu => 'CPU',
    mem => shortMetricName(libL10n.memory),
    disk => shortMetricName(libL10n.disk),
    temp => shortMetricName(libL10n.temperature),
  };

  static ServerGridFocusKind fromName(String? raw) =>
      values.firstWhereOrNull((e) => e.name == raw) ?? cpu;
}

abstract final class ServerGridFocusPref {
  static ServerGridFocusKind get current => getIt.isRegistered<SettingStore>()
      ? ServerGridFocusKind.fromName(Stores.setting.serverGridMetric.fetch())
      : ServerGridFocusKind.cpu;

  static void put(ServerGridFocusKind kind) {
    if (!getIt.isRegistered<SettingStore>()) return;
    Stores.setting.serverGridMetric.put(kind.name);
  }
}

/// Position of a row inside a contiguous rows-density group so adjacent rows
/// can merge visually into a single rounded [CardX] container (Bento) or render
/// clean hairline dividers (Crisp).
enum RowCardPosition {
  single,
  first,
  middle,
  last;

  static RowCardPosition of(int index, int length) {
    if (length <= 1) return single;
    if (index <= 0) return first;
    if (index >= length - 1) return last;
    return middle;
  }

  bool get isFirst => this == single || this == first;
  bool get isLast => this == single || this == last;

  BorderRadius get bentoRadius => switch (this) {
    single => CardX.borderRadius,
    first => const BorderRadius.vertical(top: Radius.circular(13)),
    middle => BorderRadius.zero,
    last => const BorderRadius.vertical(bottom: Radius.circular(13)),
  };
}

/// Lightweight single-hue rounded progress bar used across Bento and Crisp
/// overview, cards, rows, and grid tiles.
class MiniProgressBar extends StatelessWidget {
  const MiniProgressBar({
    super.key,
    required this.value,
    this.height = 3.5,
    this.color,
    this.backgroundColor,
    this.over = false,
    this.stale = false,
  });

  /// Fraction 0..1.
  final double value;
  final double height;
  final Color? color;
  final Color? backgroundColor;
  final bool over;
  final bool stale;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fill = stale
        ? StatePalette.idle
        : over
        ? StatePalette.warn
        : (color ?? ChartPalette.accent);
    final clamped = value.clamp(0.0, 1.0);

    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: Container(
        height: height,
        color: backgroundColor ?? scheme.surfaceContainerHighest,
        alignment: Alignment.centerLeft,
        child: clamped > 0
            ? FractionallySizedBox(
                widthFactor: clamped,
                child: Container(color: fill),
              )
            : null,
      ),
    );
  }
}

/// Compact vector sparkline painted directly on a [CustomPaint] canvas so dozens
/// of grid tiles and crisp rows stay cheap to lay out and repaint.
class MiniSparkline extends StatelessWidget {
  const MiniSparkline({
    super.key,
    required this.samples,
    required this.color,
    this.strokeWidth = 1.6,
    this.fill = false,
    this.showEndDot = false,
    this.maxSamples = 16,
    this.ceiling = 100.0,
  });

  final List<double?> samples;
  final Color color;
  final double strokeWidth;
  final bool fill;
  final bool showEndDot;
  final int maxSamples;
  final double? ceiling;

  /// Whether the tail slice actually painted by [MiniSparkline] contains at
  /// least one finite sample.
  static bool hasDrawableSamples(List<double?> samples, [int maxSamples = 16]) {
    if (maxSamples <= 0 || samples.isEmpty) return false;
    final start = math.max(0, samples.length - maxSamples);
    for (var i = start; i < samples.length; i++) {
      final v = samples[i];
      if (v != null && v.isFinite) return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        painter: _MiniSparklinePainter(
          samples: samples,
          color: color,
          strokeWidth: strokeWidth,
          fill: fill,
          showEndDot: showEndDot,
          maxSamples: maxSamples,
          ceiling: ceiling,
        ),
        size: Size.infinite,
      ),
    );
  }
}

class _MiniSparklinePainter extends CustomPainter {
  _MiniSparklinePainter({
    required List<double?> samples,
    required this.color,
    required this.strokeWidth,
    required this.fill,
    required this.showEndDot,
    required int maxSamples,
    required this.ceiling,
  }) : _tail = _extractTail(samples, maxSamples);

  /// The tail at its positions, a missing or non-finite poll kept as null so
  /// the line breaks there rather than joining the readings either side.
  final List<double?> _tail;
  final Color color;
  final double strokeWidth;
  final bool fill;
  final bool showEndDot;
  final double? ceiling;

  /// Snapshots the tail eagerly so in-place mutable buffers (such as
  /// `StatusHistory`'s `Fifo`) always trigger repaints when new polls land.
  static List<double?> _extractTail(List<double?> samples, int limit) {
    if (limit <= 0 || samples.isEmpty) return const [];
    final start = math.max(0, samples.length - limit);
    return [
      for (var i = start; i < samples.length; i++)
        if (samples[i] case final v? when v.isFinite) v else null,
    ];
  }

  @override
  void paint(Canvas canvas, Size size) {
    final valid = _tail.nonNulls.toList();
    if (size.width <= 0 || size.height <= 0 || valid.isEmpty) return;

    final minRaw = valid.reduce(math.min);
    final peak = valid.reduce(math.max);
    final double minVal;
    final double maxVal;
    if (ceiling != null && ceiling! > 0 && minRaw >= 0) {
      minVal = 0.0;
      maxVal = math.max(ceiling!, peak);
    } else if (minRaw >= 0) {
      minVal = 0.0;
      maxVal = math.max(peak * 1.25, 1.0);
    } else {
      final pad = math.max((peak - minRaw) * 0.15, 1.0);
      minVal = minRaw - pad;
      maxVal = peak + pad;
    }
    final range = maxVal - minVal;
    if (!range.isFinite || range <= 0) return;

    final padY = math.min(2.5, size.height / 4);
    final padRight = showEndDot ? math.min(3.0, size.width / 4) : 0.0;
    final plotW = math.max(1.0, size.width - padRight);
    final plotH = math.max(1.0, size.height - padY * 2);

    double yFor(double v) =>
        padY + (1 - ((v - minVal) / range).clamp(0.0, 1.0)) * plotH;

    final n = _tail.length;
    double xFor(int i) =>
        n == 1 ? (plotW - 2).clamp(0.0, size.width) : i * plotW / (n - 1);

    // Consecutive measured polls, each drawn on its own.
    final runs = <List<Offset>>[];
    var run = <Offset>[];
    for (var i = 0; i < n; i++) {
      final v = _tail[i];
      if (v == null) {
        if (run.isNotEmpty) runs.add(run);
        run = <Offset>[];
      } else {
        run.add(Offset(xFor(i), yFor(v)));
      }
    }
    if (run.isNotEmpty) runs.add(run);

    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final shader = fill
        ? LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              color.withValues(alpha: 0.20),
              color.withValues(alpha: 0.0),
            ],
          ).createShader(
            Rect.fromLTRB(
              0,
              runs.expand((r) => r).map((p) => p.dy).reduce(math.min),
              size.width,
              size.height,
            ),
          )
        : null;

    for (final points in runs) {
      if (points.length == 1) {
        canvas.drawCircle(points.first, 2.2, Paint()..color = color);
        continue;
      }
      final path = _monotoneCubicPath(points);
      if (shader != null) {
        final area = Path.from(path)
          ..lineTo(points.last.dx, size.height)
          ..lineTo(points.first.dx, size.height)
          ..close();
        canvas.drawPath(area, Paint()..shader = shader);
      }
      canvas.drawPath(path, stroke);
    }

    if (showEndDot && _tail.last != null) {
      canvas.drawCircle(runs.last.last, 2.5, Paint()..color = color);
    }
  }

  /// Harmonic-mean monotone cubic Hermite spline (Fritsch-Carlson): produces
  /// fluid C1 curves without stair-stepping or overshooting local extrema.
  static Path _monotoneCubicPath(List<Offset> pts) {
    final n = pts.length;
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    if (n == 2) {
      path.lineTo(pts[1].dx, pts[1].dy);
      return path;
    }

    final secants = List<double>.filled(n - 1, 0);
    for (var i = 0; i < n - 1; i++) {
      final dx = pts[i + 1].dx - pts[i].dx;
      secants[i] = dx == 0 ? 0 : (pts[i + 1].dy - pts[i].dy) / dx;
    }

    final tangents = List<double>.filled(n, 0);
    tangents[0] = secants[0];
    tangents[n - 1] = secants[n - 2];
    for (var i = 1; i < n - 1; i++) {
      final d0 = secants[i - 1];
      final d1 = secants[i];
      if (d0 * d1 <= 0) {
        tangents[i] = 0;
      } else {
        tangents[i] = (2 * d0 * d1) / (d0 + d1);
      }
    }

    for (var i = 0; i < n - 1; i++) {
      final p0 = pts[i];
      final p1 = pts[i + 1];
      final dx = p1.dx - p0.dx;
      path.cubicTo(
        p0.dx + dx / 3,
        p0.dy + tangents[i] * dx / 3,
        p1.dx - dx / 3,
        p1.dy - tangents[i + 1] * dx / 3,
        p1.dx,
        p1.dy,
      );
    }
    return path;
  }

  @override
  bool shouldRepaint(_MiniSparklinePainter old) =>
      old.color != color ||
      old.strokeWidth != strokeWidth ||
      old.fill != fill ||
      old.showEndDot != showEndDot ||
      old.ceiling != ceiling ||
      !_sameValues(old._tail, _tail);

  static bool _sameValues(List<double?> a, List<double?> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

final _tabularWidthCache = <Object, double>{};
final _tabularDigitRe = RegExp(r'[0-9]');
const _kTabularWidthCacheLimit = 192;

/// Measures single-line [text] width with a bounded cache shared across server
/// cards and overview meters.
///
/// When [style] enables tabular figures, digits 0–9 share identical advance
/// width and are normalized to `'0'` so live percentage/rate readouts hit the
/// cache instead of laying out a fresh [TextPainter] on every poll tick.
double cachedTabularTextWidth(
  String? text,
  TextStyle? style,
  TextScaler scaler,
) {
  if (text == null || text.isEmpty) return 0;
  final normalized =
      style?.fontFeatures != null && style!.fontFeatures!.isNotEmpty
      ? text.replaceAll(_tabularDigitRe, '0')
      : text;
  final fontSize = style?.fontSize ?? 14.0;
  final key = (
    normalized,
    fontSize,
    style?.fontWeight,
    style?.fontFamily,
    style?.letterSpacing,
    scaler.scale(fontSize),
  );
  if (_tabularWidthCache[key] case final cached?) return cached;
  final painter = TextPainter(
    text: TextSpan(text: normalized, style: style),
    textScaler: scaler,
    textDirection: TextDirection.ltr,
    maxLines: 1,
  )..layout();
  final width = painter.width;
  painter.dispose();
  if (_tabularWidthCache.length >= _kTabularWidthCacheLimit) {
    _tabularWidthCache.remove(_tabularWidthCache.keys.first);
  }
  _tabularWidthCache[key] = width;
  return width;
}
