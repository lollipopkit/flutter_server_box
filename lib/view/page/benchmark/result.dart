import 'dart:async';
import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/server/benchmark/benchmark_run.dart';
import 'package:server_box/data/model/server/benchmark/yabs_options.dart';
import 'package:server_box/data/model/server/benchmark/yabs_result.dart';
import 'package:server_box/data/res/chart_palette.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/view/page/benchmark/compare.dart';
import 'package:server_box/view/page/benchmark/log_view.dart';
import 'package:server_box/view/page/benchmark/metrics.dart';

const _unset = Object();

typedef _ResultKey = ({Object token, BenchmarkRun initial});

final _benchmarkResultProvider = NotifierProvider.autoDispose
    .family<_BenchmarkResultNotifier, _BenchmarkResultState, _ResultKey>(
      _BenchmarkResultNotifier.new,
    );

final class _BenchmarkResultState {
  const _BenchmarkResultState({
    required this.run,
    this.fioMetric = _FioMetric.throughput,
    this.netModeFilter,
    this.tick = 0,
  });

  final BenchmarkRun run;
  final _FioMetric fioMetric;
  final String? netModeFilter; // null means All
  final int tick;

  _BenchmarkResultState copyWith({
    BenchmarkRun? run,
    _FioMetric? fioMetric,
    Object? netModeFilter = _unset,
    int? tick,
  }) => _BenchmarkResultState(
    run: run ?? this.run,
    fioMetric: fioMetric ?? this.fioMetric,
    netModeFilter: identical(netModeFilter, _unset)
        ? this.netModeFilter
        : netModeFilter as String?,
    tick: tick ?? this.tick,
  );
}

final class _BenchmarkResultNotifier extends Notifier<_BenchmarkResultState> {
  _BenchmarkResultNotifier(this.key);

  final _ResultKey key;
  Timer? _tick;

  @override
  _BenchmarkResultState build() {
    ref.onDispose(() {
      _tick?.cancel();
      _tick = null;
    });
    if (key.initial.status == BenchmarkStatus.running) {
      _tick = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!ref.mounted) {
          _tick?.cancel();
          _tick = null;
          return;
        }
        final fresh = Stores.benchmark.get(key.initial.id);
        if (fresh == null) {
          _tick?.cancel();
          _tick = null;
          return;
        }
        state = state.copyWith(run: fresh, tick: state.tick + 1);
        if (fresh.status.isTerminal) {
          _tick?.cancel();
          _tick = null;
        }
      });
    }
    return _BenchmarkResultState(run: key.initial);
  }

  void setFioMetric(_FioMetric metric) {
    state = state.copyWith(fioMetric: metric);
  }

  void setNetModeFilter(String? mode) {
    state = state.copyWith(netModeFilter: mode);
  }
}

/// One benchmark's numbers.
///
/// Stateful because a run can still be going when this is opened: the history
/// lists a run from the moment it starts, so tapping one leads here while it is
/// three minutes into fio. The record handed in is a snapshot, and a snapshot
/// of a running benchmark has an empty log, no result, and an elapsed time that
/// stopped the instant the page was built.
class BenchmarkResultPage extends ConsumerStatefulWidget {
  const BenchmarkResultPage({
    super.key,
    required this.args,
    this.serverName,
    this.showCompare,
    this.onCompare,
    this.onRerun,
  });

  final BenchmarkRun args;
  final String? serverName;

  /// Explicit visibility override for the Compare action when hosted in a pane.
  final bool? showCompare;
  final ValueChanged<BenchmarkRun>? onCompare;
  final ValueChanged<BenchmarkRun>? onRerun;

  static const route = AppRouteArg<YabsOptions?, BenchmarkRun>(
    page: BenchmarkResultPage.new,
    path: '/benchmark/result',
  );

  @override
  ConsumerState<BenchmarkResultPage> createState() =>
      _BenchmarkResultPageState();
}

enum _FioMetric { throughput, iops }

class _BenchmarkResultPageState extends ConsumerState<BenchmarkResultPage> {
  late _ResultKey _stateKey = (token: Object(), initial: widget.args);

  _BenchmarkResultState get _st => ref.read(_benchmarkResultProvider(_stateKey));
  _BenchmarkResultNotifier get _notifier =>
      ref.read(_benchmarkResultProvider(_stateKey).notifier);

  BenchmarkRun get _run => _st.run;
  _FioMetric get _fioMetric => _st.fioMetric;
  String? get _netModeFilter => _st.netModeFilter;

  YabsResult? get _result => _run.result;

  String? get _resolvedServerName {
    if (widget.serverName != null) return widget.serverName;
    if (!getIt.isRegistered<ServerStore>()) return null;
    for (final s in Stores.server.fetch()) {
      if (s.id == _run.serverId) return s.name;
    }
    return null;
  }

  @override
  void didUpdateWidget(BenchmarkResultPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.args.id != widget.args.id) {
      _stateKey = (token: Object(), initial: widget.args);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(_benchmarkResultProvider(_stateKey));
    final serverName = _resolvedServerName;
    final canCompare =
        (widget.showCompare ?? true) &&
        _run.status == BenchmarkStatus.completed &&
        _result != null;
    final canRerun =
        widget.onRerun != null || (ModalRoute.canPopOf(context) ?? false);

    return Scaffold(
      appBar: CustomAppBar(
        title: Text(serverName ?? _run.startedAt.ymdhms()),
        actions: [
          if (canCompare)
            Btn.icon(
              icon: const Icon(Icons.compare_arrows, size: 19),
              text: l10n.benchmarkCompare,
              onTap: _onCompare,
            ),
          if (canRerun)
            Btn.icon(
              icon: const Icon(Icons.replay, size: 19),
              text: l10n.benchmarkRerun,
              onTap: _onRerun,
            ),
          Btn.icon(
            icon: const Icon(Icons.copy, size: 19),
            text: libL10n.copy,
            onTap: _onCopy,
          ),
        ],
      ),
      body: _buildBody(context),
    );
  }

  void _onRerun() {
    if (widget.onRerun case final cb?) {
      cb(_run);
      return;
    }
    Navigator.of(context).pop(_run.options);
  }

  Widget _buildBody(BuildContext context) {
    final result = _result;
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 780),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _statusBanner(context),
                if (_run.error.isNotEmpty) ...[
                  UIs.height13,
                  _errorCard(_run.error),
                ],
                if (result == null) ...[
                  UIs.height13,
                  _card(
                    title: l10n.benchmarkRawLog,
                    children: [
                      if (_run.hasResult) ...[
                        Text(
                          l10n.benchmarkResultUnreadable,
                          style: UIs.text12Grey,
                        ),
                        UIs.height7,
                        _mono(context, _run.resultJson!),
                      ] else
                        BenchmarkLogView(log: _run.log, height: 320),
                    ],
                  ),
                ] else ...[
                  UIs.height13,
                  _heroKpiGrid(context, result),
                  if (result.fio.isNotEmpty) ...[
                    UIs.height13,
                    _diskCard(context, result),
                  ],
                  if (result.iperf.isNotEmpty) ...[
                    UIs.height13,
                    _networkCard(context, result),
                  ],
                  if (result.geekbench.isNotEmpty) ...[
                    UIs.height13,
                    _cpuCard(context, result),
                  ],
                  UIs.height13,
                  _systemCard(context, result),
                  if (_run.log.isNotEmpty) ...[
                    UIs.height13,
                    _rawLogCard(),
                  ],
                ],
                UIs.height13,
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _onCompare() async {
    if (widget.onCompare case final cb?) {
      cb(_run);
      return;
    }
    final others = Stores.benchmark
        .all()
        .where(
          (r) =>
              r.status == BenchmarkStatus.completed &&
              r.result != null &&
              r.id != _run.id,
        )
        .toList();
    if (others.isEmpty) {
      Toast.show(l10n.benchmarkNoComparable);
      return;
    }
    final names = getIt.isRegistered<ServerStore>()
        ? {for (final s in Stores.server.fetch()) s.id: s.name}
        : <String, String>{};
    final picked = others.length == 1
        ? others.first
        : await showBenchmarkRunPickerSheet(
            context,
            runs: others,
            serverNames: names,
          );
    if (picked == null || !mounted) return;
    unawaited(
      BenchmarkComparePage.route.go(
        context,
        BenchmarkCompareArgs(initialA: _run, initialB: picked),
      ),
    );
  }

  Future<void> _onCopy() async {
    if (_result == null) {
      await _copyText(_run.resultJson ?? _run.log);
      return;
    }
    final choice = await context.showSheet<String>(
      title: libL10n.copy,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CardX(
              child: ListTile(
                leading: const Icon(Icons.description_outlined),
                title: Text(l10n.benchmarkCopySummary, style: UIs.text15),
                onTap: () => context.popSheet('md'),
              ),
            ),
            if (_run.hasResult)
              CardX(
                child: ListTile(
                  leading: const Icon(Icons.data_object),
                  title: Text(l10n.benchmarkCopyJson, style: UIs.text15),
                  onTap: () => context.popSheet('json'),
                ),
              ),
            if (_run.log.isNotEmpty)
              CardX(
                child: ListTile(
                  leading: const Icon(Icons.terminal),
                  title: Text(l10n.benchmarkRawLog, style: UIs.text15),
                  onTap: () => context.popSheet('log'),
                ),
              ),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    final text = switch (choice) {
      'md' => formatBenchmarkMarkdown(_run, serverName: _resolvedServerName),
      'json' => _run.resultJson ?? '',
      'log' => _run.log,
      _ => '',
    };
    if (text.isNotEmpty) await _copyText(text);
  }

  Future<void> _copyText(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    Toast.show(libL10n.copy);
  }
}

// --- Sections ---

extension _Sections on _BenchmarkResultPageState {
  Duration get _effectiveElapsed {
    final reported = _result?.runtime?.elapsed;
    return reported == null ? _run.elapsed : Duration(seconds: reported);
  }

  Widget _statusBanner(BuildContext context) {
    final (icon, color, label) = switch (_run.status) {
      BenchmarkStatus.completed => (
        Icons.check_circle,
        StatePalette.running,
        libL10n.success,
      ),
      BenchmarkStatus.failed => (
        Icons.error_outline,
        StatePalette.failed,
        libL10n.fail,
      ),
      BenchmarkStatus.cancelled => (
        Icons.cancel_outlined,
        StatePalette.warn,
        libL10n.cancelled,
      ),
      BenchmarkStatus.running => (
        Icons.timelapse,
        ChartPalette.cpu,
        l10n.benchmarkRunning,
      ),
    };

    return CardX(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
        child: Wrap(
          spacing: 11,
          runSpacing: 7,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, color: color, size: 15),
                      const SizedBox(width: 5),
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: color,
                        ),
                      ),
                    ],
                  ),
                ),
                UIs.width13,
                Text(
                  fmtDuration(_effectiveElapsed),
                  style: UIs.text15Bold.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (_run.status == BenchmarkStatus.running) ...[
                  UIs.width7,
                  const SizedLoading(
                    15,
                    padding: 0,
                    builder: SizedLoading.circularBuilder,
                  ),
                ],
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _run.startedAt.ymdhms(),
                  style: UIs.text12Grey.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (_run.exitCode case final code? when code != 0) ...[
                  UIs.width7,
                  Text(
                    'exit $code',
                    style: UIs.text12Grey.copyWith(
                      color: StatePalette.failed,
                      fontFamily: 'monospace',
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _heroKpiGrid(BuildContext context, YabsResult r) {
    final m = BenchmarkSummaryMetrics.of(r);

    final row4k = m.smallBlock4k;
    final iops4k = row4k == null
        ? null
        : (row4k.iopsRead != null || row4k.iopsWrite != null)
            ? (row4k.iopsRead ?? 0) + (row4k.iopsWrite ?? 0)
            : row4k.iopsTotal;
    final diskVal = m.peakDiskBytesPerSec == null
        ? '-'
        : fmtBytesRate(m.peakDiskBytesPerSec!);
    final diskSub = (iops4k != null && iops4k.isFinite && iops4k > 0)
        ? '4k ${fmtIops(iops4k)} ${l10n.benchmarkIops}'
        : (r.partition ?? '-');

    final netVal = m.bestRecvBitsPerSec == null
        ? '-'
        : fmtBitsRate(m.bestRecvBitsPerSec!);
    final netSub = [
      if (m.bestRecvLoc != null && m.bestRecvLoc!.isNotEmpty) m.bestRecvLoc!,
      if (m.bestRecvLatency != null && m.bestRecvLatency!.isNotEmpty)
        m.bestRecvLatency!,
    ].join(' · ');

    final gb = m.geekbench;
    final cpuVal = gb == null
        ? (r.cpu.cores == null ? '-' : '${r.cpu.cores}C')
        : '${gb.single ?? '-'} / ${gb.multi ?? '-'}';
    final cpuSub = gb == null
        ? r.os.arch
        : 'GB${gb.version ?? ''} · ${l10n.benchmarkSingleCore}/${l10n.benchmarkMultiCore}';

    final durSub = [
      if (r.os.vm.isNotEmpty) r.os.vm,
      if (r.mem.ramBytes != null) r.mem.ramBytes!.bytes2Str,
    ].join(' · ');

    final cards = [
      _kpiCard(
        dot: ChartPalette.diskRead,
        label: l10n.benchmarkPeakDisk,
        value: diskVal,
        subtitle: diskSub,
      ),
      _kpiCard(
        dot: ChartPalette.netRx,
        label: l10n.benchmarkBestDown,
        value: netVal,
        subtitle: netSub.isEmpty ? '-' : netSub,
      ),
      _kpiCard(
        dot: ChartPalette.cpu,
        label: gb != null ? 'Geekbench' : 'CPU',
        value: cpuVal,
        subtitle: cpuSub.isEmpty ? '-' : cpuSub,
      ),
      _kpiCard(
        dot: StatePalette.running,
        label: libL10n.duration,
        value: fmtDuration(_effectiveElapsed),
        subtitle: durSub.isEmpty ? '-' : durSub,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 560) {
          return Row(
            children: [
              for (var i = 0; i < cards.length; i++) ...[
                if (i > 0) UIs.width7,
                Expanded(child: cards[i]),
              ],
            ],
          );
        }
        return Column(
          children: [
            Row(
              children: [
                Expanded(child: cards[0]),
                UIs.width7,
                Expanded(child: cards[1]),
              ],
            ),
            UIs.height7,
            Row(
              children: [
                Expanded(child: cards[2]),
                UIs.width7,
                Expanded(child: cards[3]),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _kpiCard({
    required Color dot,
    required String label,
    required String value,
    required String subtitle,
  }) {
    return CardX(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    label,
                    style: UIs.text11Grey,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: UIs.text18.copyWith(
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: UIs.text11Grey,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _diskCard(BuildContext context, YabsResult r) {
    final scheme = Theme.of(context).colorScheme;
    final rows = r.fio;
    final isIops = _fioMetric == _FioMetric.iops;

    // Scale to the tallest plotted bar (read or write), not their sum —
    // scaling to `total` capped every bar below half of the chart height.
    final peakBar = maxOrZero(
      rows.expand(
        (e) => isIops
            ? [e.iopsRead, e.iopsWrite]
            : [e.readBytesPerSec, e.writeBytesPerSec],
      ),
    );
    final hasChartData = peakBar > 0;
    final maxY = hasChartData ? peakBar * 1.18 : 1.0;

    double barVal(double? v) =>
        (v == null || !v.isFinite) ? 0.0 : math.max(0.0, v);

    return _card(
      title: '${libL10n.disk} (fio)',
      subtitle: r.partition,
      trailing: SegmentedTabs<_FioMetric>(
        trackColor: scheme.surfaceContainerHigh,
        selected: _fioMetric,
        segments: [
          SegmentedTab(
            value: _FioMetric.throughput,
            label: l10n.benchmarkThroughput,
          ),
          SegmentedTab(value: _FioMetric.iops, label: l10n.benchmarkIops),
        ],
        onSelected: (v) => _notifier.setFioMetric(v),
      ),
      children: [
        if (hasChartData) ...[
          SizedBox(
            height: 184,
            child: BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                maxY: maxY,
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipItem: (group, _, rod, rodIdx) {
                      final font = Theme.of(context).textTheme.bodyMedium;
                      final dir = rodIdx == 0 ? libL10n.read : libL10n.write;
                      final val = isIops
                          ? '${fmtIops(rod.toY)} ${l10n.benchmarkIops}'
                          : fmtBytesRate(rod.toY);
                      return BarTooltipItem(
                        '${rows[group.x].bs} · $dir\n$val',
                        // Keep only font families: theme body metrics spread the
                        // two tooltip lines apart.
                        UIs.text12.copyWith(
                          fontFamily: font?.fontFamily,
                          fontFamilyFallback: font?.fontFamilyFallback,
                        ),
                      );
                    },
                  ),
                ),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(),
                  rightTitles: const AxisTitles(),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 58,
                      interval: maxY / 4,
                      getTitlesWidget: (value, meta) => SideTitleWidget(
                        meta: meta,
                        child: Text(
                          isIops ? fmtIops(value) : fmtAxisBytesRate(value),
                          style: UIs.text11Grey,
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.visible,
                        ),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (value, meta) {
                        final idx = value.toInt();
                        if (idx < 0 || idx >= rows.length) {
                          return UIs.placeholder;
                        }
                        return SideTitleWidget(
                          meta: meta,
                          child: Text(rows[idx].bs, style: UIs.text11Grey),
                        );
                      },
                    ),
                  ),
                ),
                gridData: const FlGridData(drawVerticalLine: false),
                borderData: FlBorderData(show: false),
                barGroups: [
                  for (var i = 0; i < rows.length; i++)
                    BarChartGroupData(
                      x: i,
                      barsSpace: 4,
                      barRods: [
                        BarChartRodData(
                          toY: barVal(
                            isIops ? rows[i].iopsRead : rows[i].readBytesPerSec,
                          ),
                          color: ChartPalette.diskRead,
                          width: 11,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(3),
                          ),
                        ),
                        BarChartRodData(
                          toY: barVal(
                            isIops
                                ? rows[i].iopsWrite
                                : rows[i].writeBytesPerSec,
                          ),
                          color: ChartPalette.diskWrite,
                          width: 11,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(3),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
          UIs.height13,
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _legend(ChartPalette.diskRead, libL10n.read),
              UIs.width13,
              _legend(ChartPalette.diskWrite, libL10n.write),
            ],
          ),
          UIs.height13,
        ],
        _fioMatrix(scheme, rows),
      ],
    );
  }

  Widget _fioMatrix(ColorScheme scheme, List<YabsFio> rows) {
    final hairline = Hairline.color(context);
    const tabular = [FontFeature.tabularFigures()];
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 5),
          child: Row(
            children: [
              SizedBox(
                width: 44,
                child: Text(
                  l10n.benchmarkBlockSize,
                  style: UIs.text11Grey,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  libL10n.read,
                  style: UIs.text11Grey,
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  libL10n.write,
                  style: UIs.text11Grey,
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  libL10n.total,
                  style: UIs.text11Grey,
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  l10n.benchmarkIops,
                  style: UIs.text11Grey,
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        Divider(
          height: Hairline.thickness,
          thickness: Hairline.thickness,
          color: hairline,
        ),
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0)
            Divider(
              height: Hairline.thickness,
              thickness: Hairline.thickness,
              color: hairline,
            ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                SizedBox(
                  width: 44,
                  child: Text(
                    rows[i].bs,
                    style: UIs.text12.copyWith(fontWeight: FontWeight.w600),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    rows[i].readBytesPerSec == null
                        ? '-'
                        : fmtBytesRate(rows[i].readBytesPerSec!),
                    style: UIs.text12.copyWith(fontFeatures: tabular),
                    textAlign: TextAlign.end,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    rows[i].writeBytesPerSec == null
                        ? '-'
                        : fmtBytesRate(rows[i].writeBytesPerSec!),
                    style: UIs.text12.copyWith(fontFeatures: tabular),
                    textAlign: TextAlign.end,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    rows[i].totalBytesPerSec == null
                        ? '-'
                        : fmtBytesRate(rows[i].totalBytesPerSec!),
                    style: UIs.text12.copyWith(
                      fontWeight: FontWeight.w600,
                      fontFeatures: tabular,
                    ),
                    textAlign: TextAlign.end,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    '${fmtIops(rows[i].iopsRead)}/${fmtIops(rows[i].iopsWrite)}',
                    style: UIs.text11Grey.copyWith(fontFeatures: tabular),
                    textAlign: TextAlign.end,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _networkCard(BuildContext context, YabsResult r) {
    final scheme = Theme.of(context).colorScheme;
    final modes = <String>{
      for (final row in r.iperf)
        if (row.mode.isNotEmpty) row.mode,
    }.toList();
    final activeFilter = modes.contains(_netModeFilter) ? _netModeFilter : null;

    final byMode = <String, List<YabsIperf>>{};
    for (final row in r.iperf) {
      if (activeFilter != null && row.mode != activeFilter) continue;
      byMode.putIfAbsent(row.mode, () => []).add(row);
    }

    final maxBits = maxOrZero(
      r.iperf.expand((e) => [e.sendBitsPerSec, e.recvBitsPerSec]),
    );
    const tabular = [FontFeature.tabularFigures()];

    return _card(
      title: '${libL10n.network} (iperf3)',
      trailing: modes.length > 1
          ? SegmentedTabs<String>(
              trackColor: scheme.surfaceContainerHigh,
              selected: activeFilter ?? '__all__',
              segments: [
                SegmentedTab(value: '__all__', label: libL10n.all),
                for (final m in modes) SegmentedTab(value: m, label: m),
              ],
              onSelected: (v) =>
                  _notifier.setNetModeFilter(v == '__all__' ? null : v),
            )
          : null,
      children: [
        for (final entry in byMode.entries) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Text(entry.key, style: UIs.text13Bold),
          ),
          Row(
            children: [
              const Expanded(flex: 3, child: SizedBox()),
              const SizedBox(width: 4),
              Expanded(
                flex: 2,
                child: Text(
                  l10n.benchmarkSend,
                  style: UIs.text11Grey,
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                flex: 2,
                child: Text(
                  l10n.benchmarkRecv,
                  style: UIs.text11Grey,
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 4),
              SizedBox(
                width: 64,
                child: Text(
                  l10n.benchmarkLatency,
                  style: UIs.text11Grey,
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          for (final row in entry.value)
            _iperfRow(scheme, row, maxBits, tabular),
        ],
      ],
    );
  }

  Widget _iperfRow(
    ColorScheme scheme,
    YabsIperf row,
    double maxBits,
    List<FontFeature> tabular,
  ) {
    final sendBps = row.sendBitsPerSec;
    final recvBps = row.recvBitsPerSec;
    final unreachable =
        (sendBps == null || sendBps <= 0) && (recvBps == null || recvBps <= 0);

    return Opacity(
      opacity: unreachable ? 0.55 : 1,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Expanded(
              flex: 3,
              child: Text(
                row.loc,
                style: UIs.text12,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              flex: 2,
              child: _rateCell(
                scheme,
                label: row.send,
                ratio: clampRatio(sendBps, maxBits),
                color: ChartPalette.netTx,
                showBar: !unreachable,
                tabular: tabular,
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              flex: 2,
              child: _rateCell(
                scheme,
                label: row.recv,
                ratio: clampRatio(recvBps, maxBits),
                color: ChartPalette.netRx,
                showBar: !unreachable,
                tabular: tabular,
              ),
            ),
            const SizedBox(width: 4),
            SizedBox(
              width: 64,
              child: Text(
                row.latency,
                style: UIs.text11Grey.copyWith(fontFeatures: tabular),
                textAlign: TextAlign.end,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _rateCell(
    ColorScheme scheme, {
    required String label,
    required double ratio,
    required Color color,
    required bool showBar,
    required List<FontFeature> tabular,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          label,
          style: UIs.text12.copyWith(fontFeatures: tabular),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        if (showBar) ...[
          const SizedBox(height: 3),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 52),
            child: SizedBox(
              width: double.infinity,
              height: 3,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: ColoredBox(
                  color: scheme.surfaceContainerHighest,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: ratio,
                      heightFactor: 1,
                      child: ColoredBox(color: color),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _cpuCard(BuildContext context, YabsResult r) {
    final scheme = Theme.of(context).colorScheme;
    final ver = r.geekbench.lastOrNull?.version;
    return _card(
      title: ver == null ? 'CPU (Geekbench)' : 'CPU (Geekbench $ver)',
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: StatePalette.warn.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(7),
        ),
        child: Text(
          l10n.benchmarkPublic,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: StatePalette.warn,
          ),
        ),
      ),
      children: [
        for (final gb in r.geekbench) ...[
          Row(
            children: [
              Expanded(
                child: _scoreBox(scheme, l10n.benchmarkSingleCore, gb.single),
              ),
              UIs.width13,
              Expanded(
                child: _scoreBox(scheme, l10n.benchmarkMultiCore, gb.multi),
              ),
            ],
          ),
          if (gb.url.isNotEmpty) ...[
            UIs.height7,
            Align(
              alignment: Alignment.centerLeft,
              child: Btn.row(
                icon: Icon(Icons.open_in_new, size: 15, color: scheme.primary),
                text: l10n.benchmarkViewOnGeekbench,
                textStyle: UIs.text13.copyWith(color: scheme.primary),
                mainAxisSize: MainAxisSize.min,
                onTap: () => gb.url.launchUrl(),
              ),
            ),
          ],
        ],
      ],
    );
  }

  Widget _scoreBox(ColorScheme scheme, String label, int? value) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: UIs.text12Grey),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value?.toString() ?? libL10n.notAvailable,
              maxLines: 1,
              style: UIs.text27.copyWith(
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _systemCard(BuildContext context, YabsResult r) {
    final mem = r.mem;
    final info = r.ipInfo;
    final entries = <(String, String)>[
      if (r.cpu.model.isNotEmpty) ('CPU', r.cpu.model),
      if (r.cpu.cores != null || r.cpu.freq.isNotEmpty)
        (
          libL10n.total,
          [
            if (r.cpu.cores case final c?) '$c core',
            if (r.cpu.freq.isNotEmpty) '${r.cpu.freq} MHz',
          ].join(' @ '),
        ),
      (
        libL10n.memory,
        (mem.swap ?? 0) > 0
            ? '${_size(mem.ramBytes)} (+${_size(mem.swapBytes)} swap)'
            : _size(mem.ramBytes),
      ),
      (libL10n.disk, _size(mem.diskBytes)),
      if (r.os.distro.isNotEmpty) ('OS', r.os.distro),
      if (r.os.kernel.isNotEmpty) ('Kernel', r.os.kernel),
      if (r.os.arch.isNotEmpty) ('Arch', r.os.arch),
      if (r.os.vm.isNotEmpty) (l10n.benchmarkVirt, r.os.vm),
      if (r.os.uptime case final u?)
        (libL10n.uptime, '${(u / 86400).toStringAsFixed(1)} d'),
      if (info != null && (info.isp.isNotEmpty || info.asn.isNotEmpty))
        (
          'ISP / ASN',
          [
            if (info.isp.isNotEmpty) info.isp,
            if (info.asn.isNotEmpty) info.asn,
          ].join(' · '),
        ),
      if (info != null)
        (
          libL10n.location,
          [info.city, info.region, info.country]
              .where((e) => e.isNotEmpty)
              .join(', '),
        ),
    ];

    return _card(
      title: libL10n.system,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final twoCol = constraints.maxWidth >= 520;
            if (!twoCol) {
              return Column(
                children: [for (final e in entries) _kv(e.$1, e.$2)],
              );
            }
            final left = <(String, String)>[];
            final right = <(String, String)>[];
            for (var i = 0; i < entries.length; i++) {
              (i.isEven ? left : right).add(entries[i]);
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    children: [for (final e in left) _kv(e.$1, e.$2)],
                  ),
                ),
                UIs.width13,
                Expanded(
                  child: Column(
                    children: [for (final e in right) _kv(e.$1, e.$2)],
                  ),
                ),
              ],
            );
          },
        ),
        UIs.height7,
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            _capChip('AES-NI', r.cpu.aes),
            _capChip(l10n.benchmarkVirt, r.cpu.virt),
            _capChip('IPv4', r.net.ipv4),
            _capChip('IPv6', r.net.ipv6),
          ],
        ),
      ],
    );
  }

  Widget _capChip(String label, bool enabled) {
    final scheme = Theme.of(context).colorScheme;
    final color = enabled
        ? StatePalette.running
        : scheme.onSurfaceVariant.withValues(alpha: 0.65);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: enabled
            ? StatePalette.running.withValues(alpha: 0.12)
            : scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        '${enabled ? '✓' : '✗'} $label',
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: color),
      ),
    );
  }

  Widget _rawLogCard() {
    return CardX(
      child: ExpandTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 13),
        childrenPadding: const EdgeInsets.fromLTRB(13, 0, 13, 13),
        initiallyExpanded: false,
        title: Text(l10n.benchmarkRawLog, style: UIs.text13Bold),
        children: [BenchmarkLogView(log: _run.log, height: 300)],
      ),
    );
  }
}

// --- Building blocks ---

extension _Parts on _BenchmarkResultPageState {
  Widget _card({
    required String title,
    String? subtitle,
    Widget? trailing,
    required List<Widget> children,
  }) {
    return CardX(
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 9,
                runSpacing: 7,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: UIs.text15Bold),
                      if (subtitle != null && subtitle.isNotEmpty)
                        Text(subtitle, style: UIs.text11Grey),
                    ],
                  ),
                  ?trailing,
                ],
              ),
            ),
            UIs.height7,
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _errorCard(String error) {
    final scheme = Theme.of(context).colorScheme;
    return CardX(
      color: scheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Row(
          children: [
            Icon(Icons.error_outline, color: scheme.onErrorContainer),
            UIs.width13,
            Expanded(
              child: Text(
                error,
                style: UIs.text13.copyWith(color: scheme.onErrorContainer),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _kv(String key, String value) {
    if (value.trim().isEmpty) return UIs.placeholder;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 2, child: Text(key, style: UIs.text12Grey)),
          Expanded(
            flex: 3,
            child: SelectableText(
              value,
              style: UIs.text12,
              textAlign: TextAlign.end,
            ),
          ),
        ],
      ),
    );
  }

  Widget _legend(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        UIs.width7,
        Text(label, style: UIs.text11Grey),
      ],
    );
  }

  Widget _mono(BuildContext context, String text) {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(maxHeight: 400),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(7),
      ),
      child: SingleChildScrollView(
        child: SelectableText(
          text,
          style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
        ),
      ),
    );
  }

  String _size(int? bytes) => bytes == null ? libL10n.unknown : bytes.bytes2Str;
}
