import 'dart:async';
import 'dart:math' as math;

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/plugin/plugin_metrics.dart';
import 'package:server_box/core/route/dial_cancel.dart';
import 'package:server_box/core/route/route_dial_service.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/data/model/plugin/ui_node.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/reading_fmt.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/res/chart_palette.dart';
import 'package:server_box/src/rust/api/plugin.dart' as ffi;
import 'package:server_box/view/page/server/card/style.dart';
import 'package:server_box/view/page/server/chart.dart';
import 'package:server_box/view/widget/plugin_ui.dart' show resolvePluginUiTone;
import 'package:server_box/view/widget/surface_widgets.dart'
    show LoadingRing, kSurfaceCardRadius;

const _kMaxChartPoints = 300;
const _kMaxHeatCells = 256;
const _kMaxWindowSecs = 86400 * 30;
const _kMaxChartMagnitude = 1e15;

double _safeClamp(double? v, double lo, double hi, double fallback) {
  if (v == null || !v.isFinite) return fallback;
  return v.clamp(lo, hi);
}

int _safeWindowSecs(int? raw) => (raw ?? 300).clamp(0, _kMaxWindowSecs);

String _formatNumber(double v) {
  if (!v.isFinite) return '--';
  if (v.abs() < 1e15 && v == v.roundToDouble()) {
    return v.toInt().toString();
  }
  return v.toStringAsFixed(1);
}

bool _isChartSafe(double v) => v.isFinite && v.abs() <= _kMaxChartMagnitude;

List<double> _tailPoints(List<double> src) {
  final finite = [
    for (final v in src)
      if (_isChartSafe(v)) v,
  ];
  if (finite.length <= _kMaxChartPoints) return finite;
  return finite.sublist(finite.length - _kMaxChartPoints);
}

Color _seriesColor(BuildContext context, PluginUiTone? tone, int index) {
  if (tone != null) return resolvePluginUiTone(context, tone);
  final cs = Theme.of(context).colorScheme;
  final palette = <Color>[
    ChartPalette.accent,
    cs.tertiary,
    Colors.teal,
    Colors.orange,
    Colors.purple,
    Colors.pink,
  ];
  return palette[index % palette.length];
}

({String Function(double) format, bool binaryScale}) _chartFormatter(
  String? unit,
) {
  return switch (unit) {
    '%' => (format: ReadingFmt.pct, binaryScale: false),
    'B/s' => (format: ReadingFmt.rateAxis, binaryScale: true),
    'B' => (format: ReadingFmt.sizeAxis, binaryScale: true),
    'C' || '°C' => (format: ReadingFmt.temp, binaryScale: false),
    null || '' => (format: _formatNumber, binaryScale: false),
    final u => (format: (v) => '${_formatNumber(v)} $u', binaryScale: false),
  };
}

/// Zero-copy sparkline primitive reusing ServerBox's native [MiniSparkline].
class PluginSparklineWidget extends ConsumerWidget {
  final PluginUiSparkline node;
  final String? serverId;
  final List<double>? storeValues;
  final bool compact;

  const PluginSparklineWidget({
    super.key,
    required this.node,
    this.serverId,
    this.storeValues,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final target = serverId;
    final metricKey = node.metricKey;
    List<double> points = const [];
    if (target != null &&
        target.isNotEmpty &&
        metricKey != null &&
        metricKey.isNotEmpty) {
      ref.watch(
        metricKey.startsWith('core.')
            ? pluginMetricsRevisionProvider(target)
            : pluginOnlyMetricsRevisionProvider(target),
      );
      final series = ref
          .read(pluginMetricsBackendProvider)
          .querySeries(
            target,
            metricKey,
            labels: node.labels,
            windowSecs: _safeWindowSecs(node.windowSecs),
          );
      if (series.isNotEmpty) {
        points = _tailPoints([for (final p in series) p.value]);
      }
    }
    if (points.isEmpty && storeValues != null && storeValues!.isNotEmpty) {
      points = _tailPoints(storeValues!);
    }
    if (points.isEmpty) {
      points = _tailPoints(node.values);
    }

    final height = _safeClamp(
      node.height,
      12.0,
      120.0,
      compact ? 22.0 : 28.0,
    );
    final color = _seriesColor(context, node.tone, 0);
    final samples = <double?>[for (final v in points) v];
    final maxPoints = math.max(16, points.length);
    final hasData = MiniSparkline.hasDrawableSamples(samples, maxPoints);

    return LayoutBuilder(
      builder: (context, constraints) {
        final bounded = constraints.hasBoundedWidth;
        final hasLabel = node.label != null && node.label!.isNotEmpty;
        final spark = RepaintBoundary(
          child: SizedBox(
            width: bounded ? null : 140.0,
            height: height,
            child: hasData
                ? MiniSparkline(
                    samples: samples,
                    color: color,
                    strokeWidth: compact ? 1.5 : 1.8,
                    fill: !compact,
                    showEndDot: !compact,
                    maxSamples: maxPoints,
                    ceiling: null,
                  )
                : Center(child: Text('--', style: UIs.text12Grey)),
          ),
        );

        if (!hasLabel) return spark;

        final latest = points.isNotEmpty ? points.last : null;
        final row = Row(
          mainAxisSize: bounded ? MainAxisSize.max : MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          spacing: 10,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 120),
              child: Text(
                node.label!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: compact ? UIs.text12Grey : UIs.text13Grey,
              ),
            ),
            if (bounded) Expanded(child: spark) else spark,
            if (latest != null)
              Text(
                _formatNumber(latest),
                style: TextStyle(
                  fontSize: compact ? 12 : 13,
                  fontWeight: FontWeight.w600,
                  color: color,
                  fontFeatures: kTabularFigures,
                ),
              ),
          ],
        );
        return bounded ? row : SizedBox(width: 240, child: row);
      },
    );
  }
}

/// Preset time windows offered on Monitor-backed plugin time-series charts.
/// SSH and local servers only retain in-memory live points and never show
/// historical range selectors.
const _kMonitorWindowPresets = <({String label, int secs})>[
  (label: 'Live', secs: 300),
  (label: '1h', secs: 3600),
  (label: '24h', secs: 86400),
  (label: '7d', secs: 86400 * 7),
];

/// Zero-copy multi-series chart primitive reusing ServerBox's native [MetricChart].
///
/// - On SSH/local targets: reads live in-memory points directly from local
///   `MetricStore` (no persistent history).
/// - On Monitor targets: reads live and persisted multi-day (`1h` / `24h` /
///   `7d`) history from Monitor's `GET /api/v1/apps/metrics/series`.
class PluginTimeSeriesChartWidget extends ConsumerStatefulWidget {
  final PluginUiTimeSeriesChart node;
  final String? serverId;
  final List<List<double>?>? storeSeriesValues;
  final bool compact;

  const PluginTimeSeriesChartWidget({
    super.key,
    required this.node,
    this.serverId,
    this.storeSeriesValues,
    this.compact = false,
  });

  @override
  ConsumerState<PluginTimeSeriesChartWidget> createState() =>
      _PluginTimeSeriesChartWidgetState();
}

class _PluginTimeSeriesChartWidgetState
    extends ConsumerState<PluginTimeSeriesChartWidget>
    with WidgetsBindingObserver {
  int? _selectedWindowSecs;
  List<List<({int tsMs, double value})>>? _monitorSeries;
  bool _loadingMonitor = false;
  int _bindingSeq = 0;
  int _reqSeq = 0;
  Timer? _pollTimer;
  DialCancel? _activeCancel;
  String _lastMonitorSig = '';
  bool _syncScheduled = false;
  Spi? _pendingMonitorSpi;
  bool _appBackgrounded = false;
  bool _tickersEnabled = true;

  bool get _paused => _appBackgrounded || !_tickersEnabled;

  static bool _isBackgroundState(AppLifecycleState? state) =>
      state == AppLifecycleState.hidden ||
      state == AppLifecycleState.paused ||
      state == AppLifecycleState.detached;

  @override
  void initState() {
    super.initState();
    _appBackgrounded = _isBackgroundState(
      WidgetsBinding.instance.lifecycleState,
    );
    WidgetsBinding.instance.addObserver(this);
  }

  void _syncPauseState() {
    if (_paused) {
      _pollTimer?.cancel();
      _pollTimer = null;
      _activeCancel?.cancel();
      _activeCancel = null;
    } else if (mounted && _pendingMonitorSpi != null) {
      final nextReq = ++_reqSeq;
      unawaited(_pollLoop(_pendingMonitorSpi!, _bindingSeq, nextReq));
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final tickers = TickerMode.valuesOf(context).enabled;
    if (tickers != _tickersEnabled) {
      _tickersEnabled = tickers;
      _syncPauseState();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final backgrounded = _isBackgroundState(state);
    if (backgrounded == _appBackgrounded) return;
    _appBackgrounded = backgrounded;
    _syncPauseState();
  }

  bool get _hasPluginMetricBinding => widget.node.series.any(
    (s) => s.metricKey != null && s.metricKey!.startsWith('plugin.'),
  );

  int get _effectiveWindowSecs =>
      _selectedWindowSecs ?? _safeWindowSecs(widget.node.windowSecs);

  Spi? _watchMonitorSpi() {
    final target = widget.serverId;
    if (target == null || target.isEmpty || !_hasPluginMetricBinding) {
      return null;
    }
    try {
      final spi = ref.watch(serversProvider.select((s) => s.servers[target]));
      if (spi == null) return null;
      final transport = ref.watch(
        serverProvider(target).select((s) => s.effectiveTransport),
      );
      if (transport != ServerTransport.monitorHttp) return null;
      if (SpiRouteQuery.enabledMonitorNodesOf(spi).isEmpty) return null;
      return spi;
    } catch (_) {
      return null;
    }
  }

  String _monitorSignature(Spi? spi) {
    if (spi == null) return '';
    final keys = [
      for (final s in widget.node.series)
        '${s.metricKey ?? ""}:${s.labels.map((e) => "${e.$1}=${e.$2}").join(",")}',
    ].join('|');
    return '${spi.id}|$_effectiveWindowSecs|$keys';
  }

  void _scheduleMonitorSync(Spi? spi) {
    _pendingMonitorSpi = spi;
    final sig = _monitorSignature(spi);
    if (sig == _lastMonitorSig || _syncScheduled) return;
    _syncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncScheduled = false;
      if (!mounted) return;
      _applyMonitorSync(_pendingMonitorSpi);
    });
  }

  void _applyMonitorSync(Spi? spi) {
    final sig = _monitorSignature(spi);
    if (sig == _lastMonitorSig) return;
    _lastMonitorSig = sig;
    _pollTimer?.cancel();
    _pollTimer = null;
    _activeCancel?.cancel();
    _activeCancel = null;
    _bindingSeq++;
    _reqSeq++;

    if (spi == null) {
      if (_monitorSeries != null || _loadingMonitor) {
        setState(() {
          _monitorSeries = null;
          _loadingMonitor = false;
        });
      }
      return;
    }

    setState(() {
      _monitorSeries = null;
      _loadingMonitor = true;
    });
    unawaited(_pollLoop(spi, _bindingSeq, _reqSeq));
  }

  Future<void> _pollLoop(Spi spi, int bindingSeq, int reqSeq) async {
    if (_paused) return;
    final seriesSnapshot = [
      for (final s in widget.node.series)
        (metricKey: s.metricKey, labels: List<(String, String)>.of(s.labels)),
    ];
    final windowSecs = _effectiveWindowSecs;
    final preferNodeId = ref.read(
      serverProvider(spi.id).select((s) => s.activeRouteNodeId),
    );
    final cancel = DialCancel();
    _activeCancel = cancel;
    RouteMonitorLease? lease;
    try {
      lease = await RouteDialService.acquireMonitor(
        spi,
        preferNodeId: preferNodeId,
        cancel: cancel,
      );
      if (!mounted || bindingSeq != _bindingSeq || reqSeq != _reqSeq) return;
      final client = lease.client;
      var transportErr = false;
      Object? firstTransportErr;
      final fetched = await Future.wait([
        for (var idx = 0; idx < seriesSnapshot.length; idx++)
          () async {
            final s = seriesSnapshot[idx];
            if (s.metricKey == null || s.metricKey!.isEmpty) {
              return (ok: false, pts: const <({int tsMs, double value})>[]);
            }
            try {
              final pts = await client.pluginMetricSeries(
                key: s.metricKey!,
                labels: s.labels,
                windowSecs: windowSecs,
              );
              return (ok: true, pts: pts);
            } catch (e) {
              if (RouteDialService.isMonitorTransportError(e)) {
                transportErr = true;
                firstTransportErr ??= e;
                return (ok: false, pts: const <({int tsMs, double value})>[]);
              }
              final prev =
                  (_monitorSeries != null && idx < _monitorSeries!.length)
                  ? _monitorSeries![idx]
                  : const <({int tsMs, double value})>[];
              return (ok: false, pts: prev);
            }
          }(),
      ]);
      if (transportErr) {
        lease.invalidate();
        throw firstTransportErr!;
      }
      final results = [for (final item in fetched) item.pts];
      final anyOk = fetched.any((item) => item.ok);
      if (!mounted || bindingSeq != _bindingSeq || reqSeq != _reqSeq) return;
      setState(() {
        if (anyOk) {
          _monitorSeries = results;
        }
        _loadingMonitor = false;
      });
    } catch (e) {
      if (lease != null && RouteDialService.isMonitorTransportError(e)) {
        lease.invalidate();
      }
      if (!mounted || bindingSeq != _bindingSeq || reqSeq != _reqSeq) return;
      // Preserve last valid `_monitorSeries` on transient poll failures.
      setState(() => _loadingMonitor = false);
    } finally {
      lease?.release();
      if (identical(_activeCancel, cancel)) {
        _activeCancel = null;
      }
      if (mounted &&
          bindingSeq == _bindingSeq &&
          reqSeq == _reqSeq &&
          !_paused) {
        final interval = windowSecs <= 900
            ? const Duration(seconds: 5)
            : const Duration(seconds: 30);
        _pollTimer?.cancel();
        _pollTimer = Timer(interval, () {
          if (!mounted || bindingSeq != _bindingSeq || _paused) return;
          final nextReq = ++_reqSeq;
          unawaited(_pollLoop(spi, bindingSeq, nextReq));
        });
      }
    }
  }

  @override
  void didUpdateWidget(covariant PluginTimeSeriesChartWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.serverId != oldWidget.serverId) {
      _selectedWindowSecs = null;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pollTimer?.cancel();
    _activeCancel?.cancel();
    _bindingSeq++;
    _reqSeq++;
    super.dispose();
  }

  Widget _buildWindowSelector(BuildContext context) {
    final active = _effectiveWindowSecs;
    var selected = _kMonitorWindowPresets.first.secs;
    var bestDiff = (active - selected).abs();
    for (final preset in _kMonitorWindowPresets) {
      final diff = (active - preset.secs).abs();
      if (diff < bestDiff) {
        bestDiff = diff;
        selected = preset.secs;
      }
    }
    return SegmentedTabs<int>(
      selected: selected,
      onSelected: (secs) {
        if (_selectedWindowSecs == secs) return;
        setState(() => _selectedWindowSecs = secs);
      },
      segments: [
        for (final preset in _kMonitorWindowPresets)
          SegmentedTab(value: preset.secs, label: preset.label),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final node = widget.node;
    final target = widget.serverId;
    final monitorSpi = _watchMonitorSpi();
    _scheduleMonitorSync(monitorSpi);

    final hasMetricBinding =
        target != null &&
        target.isNotEmpty &&
        node.series.any((s) => s.metricKey != null && s.metricKey!.isNotEmpty);
    final monitorHasData =
        _monitorSeries != null && _monitorSeries!.any((s) => s.isNotEmpty);
    final windowSecs = _effectiveWindowSecs;
    final useLocalFallback =
        hasMetricBinding &&
        (monitorSpi == null || (!monitorHasData && windowSecs <= 900));
    if (useLocalFallback) {
      final readsCore = node.series.any(
        (s) => s.metricKey != null && s.metricKey!.startsWith('core.'),
      );
      ref.watch(
        readsCore
            ? pluginMetricsRevisionProvider(target)
            : pluginOnlyMetricsRevisionProvider(target),
      );
    }

    final backend = useLocalFallback
        ? ref.read(pluginMetricsBackendProvider)
        : null;
    final rawMetricSeries = <List<({int tsMs, double value})>>[];
    final allTimestamps = <int>{};

    for (var i = 0; i < node.series.length; i++) {
      final s = node.series[i];
      if (monitorSpi != null && monitorHasData) {
        final pts = i < _monitorSeries!.length
            ? _monitorSeries![i]
            : const <({int tsMs, double value})>[];
        final trimmed = pts.length > _kMaxChartPoints
            ? pts.sublist(pts.length - _kMaxChartPoints)
            : pts;
        rawMetricSeries.add(trimmed);
        for (final p in trimmed) {
          allTimestamps.add(p.tsMs);
        }
      } else if (backend != null &&
          target != null &&
          s.metricKey != null &&
          s.metricKey!.isNotEmpty) {
        final pts = backend.querySeries(
          target,
          s.metricKey!,
          labels: s.labels,
          windowSecs: windowSecs,
        );
        final trimmed = pts.length > _kMaxChartPoints
            ? pts.sublist(pts.length - _kMaxChartPoints)
            : pts;
        final mapped = [
          for (final p in trimmed) (tsMs: p.tsMs.toInt(), value: p.value),
        ];
        rawMetricSeries.add(mapped);
        for (final p in mapped) {
          allTimestamps.add(p.tsMs);
        }
      } else {
        rawMetricSeries.add(const []);
      }
    }

    final useTimestamps = allTimestamps.isNotEmpty;
    final times = useTimestamps
        ? (allTimestamps.toList()..sort())
        : const <int>[];
    final historySeries = <HistorySeries>[];

    for (var i = 0; i < node.series.length; i++) {
      final s = node.series[i];
      final color = _seriesColor(context, s.tone, i);
      final metricPts = rawMetricSeries[i];
      List<double?> values;
      if (useTimestamps && metricPts.isNotEmpty) {
        final byTs = <int, double>{
          for (final p in metricPts)
            if (_isChartSafe(p.value)) p.tsMs: p.value,
        };
        values = [for (final t in times) byTs[t]];
      } else {
        final storeVals =
            (widget.storeSeriesValues != null &&
                i < widget.storeSeriesValues!.length)
            ? widget.storeSeriesValues![i]
            : null;
        final src = _tailPoints(
          (storeVals != null && storeVals.isNotEmpty) ? storeVals : s.values,
        );
        if (useTimestamps && src.isNotEmpty) {
          // Right-align fallback/inline series onto the shared timestamp axis so
          // mixed MetricStore + inline charts never silently drop series.
          final pad = times.length - src.length;
          if (pad >= 0) {
            values = [
              for (var k = 0; k < pad; k++) null,
              for (final v in src) v,
            ];
          } else {
            final tail = src.sublist(src.length - times.length);
            values = [for (final v in tail) v];
          }
        } else {
          values = [for (final v in src) v];
        }
      }
      historySeries.add(HistorySeries(s.label, color, values));
    }

    final fmt = _chartFormatter(node.unit);
    final height = _safeClamp(
      node.height,
      80.0,
      360.0,
      widget.compact ? 110.0 : 160.0,
    );
    final yMax = node.yMax != null && node.yMax!.isFinite && node.yMax! > 0
        ? node.yMax
        : null;
    final spec = MetricChartSpec(
      series: historySeries,
      format: fmt.format,
      times: times,
      binaryScale: fmt.binaryScale,
      height: height,
      axis: widget.compact ? 0.5 : 1.0,
      areaFill: node.areaFill,
      showEndDot: true,
      yMax: yMax,
      animate: false,
    );

    final showRangeSelector = !widget.compact && monitorSpi != null;

    return LayoutBuilder(
      builder: (context, constraints) {
        final chartBody = spec.hasData
            ? RepaintBoundary(child: MetricChart(spec))
            : SizedBox(
                height: height,
                child: Center(
                  child: _loadingMonitor
                      ? LoadingRing.small
                      : Text('--', style: UIs.text13Grey),
                ),
              );
        final hasTitle = node.title != null && node.title!.isNotEmpty;
        final singleSeries = historySeries.length == 1;
        final latestVal = singleSeries
            ? historySeries.first.values.lastWhere(
                (v) => v != null,
                orElse: () => null,
              )
            : null;
        final latestText = latestVal != null ? fmt.format(latestVal) : null;
        final leadColor = singleSeries
            ? historySeries.first.color
            : Theme.of(context).colorScheme.primary;
        final Widget inner;
        if (!hasTitle && !showRangeSelector && (widget.compact || latestText == null)) {
          inner = chartBody;
        } else {
          inner = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            spacing: widget.compact ? 6 : 8,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: [
                  if (hasTitle || (!widget.compact && latestText != null))
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (hasTitle)
                          Text(
                            node.title!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: widget.compact
                                ? UIs.text12Grey
                                : const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                          ),
                        if (!widget.compact && latestText != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            latestText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 20,
                              height: 1.15,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.3,
                              color: leadColor,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  if (showRangeSelector) _buildWindowSelector(context),
                ],
              ),
              chartBody,
            ],
          );
        }
        final content = widget.compact
            ? inner
            : CardX(
                radius: kSurfaceCardRadius,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 13, 16, 12),
                  child: inner,
                ),
              );
        return constraints.hasBoundedWidth
            ? content
            : SizedBox(width: 320, child: content);
      },
    );
  }
}

/// Compact color-ramped tile grid bound to `MetricStore` prefix or inline/store cells.
class PluginHeatGridWidget extends ConsumerWidget {
  final PluginUiHeatGrid node;
  final String? serverId;
  final List<PluginUiHeatCell>? storeCells;
  final bool compact;

  const PluginHeatGridWidget({
    super.key,
    required this.node,
    this.serverId,
    this.storeCells,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final target = serverId;
    final prefix = node.metricPrefix;
    List<PluginUiHeatCell> cells = const [];

    if (target != null &&
        target.isNotEmpty &&
        prefix != null &&
        prefix.isNotEmpty) {
      ref.watch(
        prefix.startsWith('core.')
            ? pluginMetricsRevisionProvider(target)
            : pluginOnlyMetricsRevisionProvider(target),
      );
      final samples = ref
          .read(pluginMetricsBackendProvider)
          .queryLatest(target, prefix);
      if (samples.isNotEmpty) {
        final rawMax = node.maxValue;
        final maxVal = (rawMax != null && rawMax.isFinite && rawMax > 0)
            ? rawMax
            : 100.0;
        cells = [
          for (final s in samples.take(_kMaxHeatCells))
            _cellFromMetricSample(s, maxVal),
        ];
      }
    }
    if (cells.isEmpty && storeCells != null && storeCells!.isNotEmpty) {
      cells = storeCells!.length > _kMaxHeatCells
          ? storeCells!.sublist(0, _kMaxHeatCells)
          : storeCells!;
    }
    if (cells.isEmpty) {
      cells = node.cells.length > _kMaxHeatCells
          ? node.cells.sublist(0, _kMaxHeatCells)
          : node.cells;
    }

    final scheme = Theme.of(context).colorScheme;
    final body = cells.isEmpty
        ? Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Center(child: Text('--', style: UIs.text12Grey)),
          )
        : LayoutBuilder(
            builder: (_, constraints) {
              final maxW = constraints.hasBoundedWidth
                  ? constraints.maxWidth
                  : 360.0;
              final cols = (node.columns ?? (maxW >= 480 ? 4 : 3)).clamp(1, 8);
              const gap = 6.0;
              final tileW = math.max(
                0.0,
                (maxW - gap * (cols - 1)) / cols - 0.5,
              );
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final cell in cells)
                    SizedBox(
                      width: tileW,
                      child: _HeatTile(cell: cell, scheme: scheme),
                    ),
                ],
              );
            },
          );

    final Widget inner;
    if (node.title == null || node.title!.isEmpty) {
      inner = body;
    } else {
      inner = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          Text(
            node.title!,
            style: compact
                ? UIs.text12Grey
                : const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
          ),
          body,
        ],
      );
    }
    return RepaintBoundary(
      child: compact
          ? inner
          : CardX(
              radius: kSurfaceCardRadius,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 13, 16, 13),
                child: inner,
              ),
            ),
    );
  }

  static PluginUiHeatCell _cellFromMetricSample(
    ffi.PluginMetricSample s,
    double maxVal,
  ) {
    final label = s.labels.isNotEmpty
        ? s.labels.first.$2
        : s.key.split('.').last;
    return switch (s.value) {
      ffi.PluginMetricValue_Ratio(:final value) => PluginUiHeatCell(
        label: label,
        value: _safeClamp(value, 0.0, 1.0, 0.0),
        display: ReadingFmt.pct(_safeClamp(value, 0.0, 1.0, 0.0) * 100.0),
      ),
      ffi.PluginMetricValue_Gauge(:final value) => PluginUiHeatCell(
        label: label,
        value: _safeClamp(value / maxVal, 0.0, 1.0, 0.0),
        display: s.unit == '%'
            ? ReadingFmt.pct(value)
            : (s.unit == 'C' || s.unit == '°C')
            ? ReadingFmt.temp(value)
            : '${_formatNumber(value)}${s.unit != null ? ' ${s.unit}' : ''}',
      ),
      ffi.PluginMetricValue_Counter(:final value) => PluginUiHeatCell(
        label: label,
        value: _safeClamp(value.toDouble() / maxVal, 0.0, 1.0, 0.0),
        display: value.toString(),
      ),
      ffi.PluginMetricValue_State(:final value) => PluginUiHeatCell(
        label: label,
        value: value == 'ok' ? 0.25 : 0.95,
        display: value,
        tone: value == 'ok' ? PluginUiTone.success : PluginUiTone.danger,
      ),
      ffi.PluginMetricValue_Text(:final value) => PluginUiHeatCell(
        label: label,
        value: 0.2,
        display: value,
      ),
    };
  }
}

final class _HeatTile extends StatelessWidget {
  final PluginUiHeatCell cell;
  final ColorScheme scheme;

  const _HeatTile({required this.cell, required this.scheme});

  @override
  Widget build(BuildContext context) {
    final v = _safeClamp(cell.value, 0.0, 1.0, 0.0);
    final accent = cell.tone != null
        ? resolvePluginUiTone(context, cell.tone)
        : v >= 0.85
        ? StatePalette.failed
        : v >= 0.65
        ? StatePalette.warn
        : ChartPalette.accent;
    final bgAlpha = (0.10 + v * 0.22).clamp(0.10, 0.34);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: bgAlpha),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: accent.withValues(alpha: 0.35),
          width: 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        spacing: 2,
        children: [
          Text(
            cell.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
          ),
          Text(
            cell.display ?? ReadingFmt.pct(v * 100.0),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: accent,
              fontFeatures: kTabularFigures,
            ),
          ),
        ],
      ),
    );
  }
}
