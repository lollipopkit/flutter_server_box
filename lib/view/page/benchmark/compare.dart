import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/server/benchmark/benchmark_run.dart';
import 'package:server_box/data/model/server/benchmark/yabs_result.dart';
import 'package:server_box/data/res/chart_palette.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/view/page/benchmark/metrics.dart';

/// Arguments for opening [BenchmarkComparePage].
final class BenchmarkCompareArgs {
  const BenchmarkCompareArgs({
    required this.initialA,
    required this.initialB,
  });

  final BenchmarkRun initialA;
  final BenchmarkRun initialB;
}

typedef _CompareKey = ({
  Object token,
  BenchmarkRun initialA,
  BenchmarkRun initialB,
});

final _benchmarkCompareProvider = NotifierProvider.autoDispose
    .family<_BenchmarkCompareNotifier, _BenchmarkCompareState, _CompareKey>(
      _BenchmarkCompareNotifier.new,
    );

final class _BenchmarkCompareState {
  const _BenchmarkCompareState({
    required this.runA,
    required this.runB,
    this.diskMetric = _CompareDiskMetric.throughput,
  });

  final BenchmarkRun runA;
  final BenchmarkRun runB;
  final _CompareDiskMetric diskMetric;

  _BenchmarkCompareState copyWith({
    BenchmarkRun? runA,
    BenchmarkRun? runB,
    _CompareDiskMetric? diskMetric,
  }) => _BenchmarkCompareState(
    runA: runA ?? this.runA,
    runB: runB ?? this.runB,
    diskMetric: diskMetric ?? this.diskMetric,
  );
}

final class _BenchmarkCompareNotifier extends Notifier<_BenchmarkCompareState> {
  _BenchmarkCompareNotifier(this.key);

  final _CompareKey key;

  @override
  _BenchmarkCompareState build() =>
      _BenchmarkCompareState(runA: key.initialA, runB: key.initialB);

  void setDiskMetric(_CompareDiskMetric metric) {
    state = state.copyWith(diskMetric: metric);
  }

  void setSlot({required bool isA, required BenchmarkRun run}) {
    state = isA ? state.copyWith(runA: run) : state.copyWith(runB: run);
  }

  void syncInitial({BenchmarkRun? runA, BenchmarkRun? runB}) {
    state = state.copyWith(runA: runA, runB: runB);
  }
}

/// Side-by-side comparison of two completed benchmark runs.
class BenchmarkComparePage extends ConsumerStatefulWidget {
  const BenchmarkComparePage({
    super.key,
    required this.args,
    this.onChanged,
  });

  final BenchmarkCompareArgs args;

  /// Notifies a split-pane host when the user picks a different run for slot A
  /// or B so deletions stay in sync.
  final void Function(String aId, String bId)? onChanged;

  static const route = AppRouteArg<void, BenchmarkCompareArgs>(
    page: BenchmarkComparePage.new,
    path: '/benchmark/compare',
  );

  @override
  ConsumerState<BenchmarkComparePage> createState() =>
      _BenchmarkComparePageState();
}

enum _CompareDiskMetric { throughput, iops }

class _BenchmarkComparePageState extends ConsumerState<BenchmarkComparePage> {
  late final _CompareKey _stateKey = (
    token: Object(),
    initialA: widget.args.initialA,
    initialB: widget.args.initialB,
  );

  @override
  void didUpdateWidget(BenchmarkComparePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final aChanged = oldWidget.args.initialA.id != widget.args.initialA.id;
    final bChanged = oldWidget.args.initialB.id != widget.args.initialB.id;
    if (aChanged || bChanged) {
      Future.microtask(() {
        if (!mounted) return;
        ref
            .read(_benchmarkCompareProvider(_stateKey).notifier)
            .syncInitial(
              runA: aChanged ? widget.args.initialA : null,
              runB: bChanged ? widget.args.initialB : null,
            );
      });
    }
  }

  Map<String, String> get _serverNames {
    if (!getIt.isRegistered<ServerStore>()) return const {};
    return {for (final s in Stores.server.fetch()) s.id: s.name};
  }

  String _nameOf(BenchmarkRun run, Map<String, String> names) =>
      names[run.serverId] ?? libL10n.unknown;

  @override
  Widget build(BuildContext context) {
    final st = ref.watch(_benchmarkCompareProvider(_stateKey));
    final names = _serverNames;
    final rA = st.runA.result;
    final rB = st.runB.result;

    return Scaffold(
      appBar: CustomAppBar(title: Text(l10n.benchmarkCompare)),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 780),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildSelectorHeader(st, names),
                  UIs.height13,
                  if (rA != null && rB != null) ...[
                    if (rA.fio.isNotEmpty || rB.fio.isNotEmpty) ...[
                      _buildDiskCompare(rA, rB, st.diskMetric),
                      UIs.height13,
                    ],
                    if (rA.geekbench.isNotEmpty || rB.geekbench.isNotEmpty) ...[
                      _buildCpuCompare(rA, rB),
                      UIs.height13,
                    ],
                    if (rA.iperf.isNotEmpty || rB.iperf.isNotEmpty) ...[
                      _buildNetworkCompare(rA, rB),
                      UIs.height13,
                    ],
                    _buildSystemCompare(rA, rB),
                  ] else
                    CardX(
                      child: Padding(
                        padding: const EdgeInsets.all(17),
                        child: Text(
                          l10n.benchmarkNoComparable,
                          style: UIs.text13Grey,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  UIs.height13,
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSelectorHeader(
    _BenchmarkCompareState st,
    Map<String, String> names,
  ) {
    return Row(
      children: [
        Expanded(
          child: _selectorPill(
            tag: 'A',
            color: ChartPalette.cpu,
            name: _nameOf(st.runA, names),
            time: st.runA.startedAt.toAgoStr(),
            onTap: () => _pickSlot(isA: true),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 7),
          child: Text('VS', style: UIs.text12Grey),
        ),
        Expanded(
          child: _selectorPill(
            tag: 'B',
            color: ChartPalette.netTx,
            name: _nameOf(st.runB, names),
            time: st.runB.startedAt.toAgoStr(),
            onTap: () => _pickSlot(isA: false),
          ),
        ),
      ],
    );
  }

  Widget _selectorPill({
    required String tag,
    required Color color,
    required String name,
    required String time,
    required VoidCallback onTap,
  }) {
    return CardX(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
          child: Row(
            children: [
              _slotBadge(tag, color),
              UIs.width7,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: UIs.text13Bold,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      time,
                      style: UIs.text11Grey,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const Icon(Icons.expand_more, size: 17),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDiskCompare(
    YabsResult rA,
    YabsResult rB,
    _CompareDiskMetric diskMetric,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final isIops = diskMetric == _CompareDiskMetric.iops;
    final blockSizes = <String>{
      for (final f in rA.fio) f.bs,
      for (final f in rB.fio) f.bs,
    }.toList();

    double? readMetric(YabsResult r, String bs) {
      final row = r.fio.firstWhereOrNull((f) => f.bs == bs);
      if (row == null) return null;
      if (isIops) {
        final sum = (row.iopsRead ?? 0) + (row.iopsWrite ?? 0);
        return sum > 0 ? sum : row.iopsTotal;
      }
      return row.totalBytesPerSec ??
          ((row.readBytesPerSec ?? 0) + (row.writeBytesPerSec ?? 0));
    }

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
                  Text(
                    '${libL10n.disk} (fio · ${isIops ? l10n.benchmarkIops : libL10n.total})',
                    style: UIs.text15Bold,
                  ),
                  SegmentedTabs<_CompareDiskMetric>(
                    trackColor: scheme.surfaceContainerHigh,
                    selected: diskMetric,
                    segments: [
                      SegmentedTab(
                        value: _CompareDiskMetric.throughput,
                        label: l10n.benchmarkThroughput,
                      ),
                      SegmentedTab(
                        value: _CompareDiskMetric.iops,
                        label: l10n.benchmarkIops,
                      ),
                    ],
                    onSelected: (v) => ref
                        .read(_benchmarkCompareProvider(_stateKey).notifier)
                        .setDiskMetric(v),
                  ),
                ],
              ),
            ),
            UIs.height7,
            for (var i = 0; i < blockSizes.length; i++) ...[
              if (i > 0) _hairline(),
              _barPairRow(
                scheme,
                label: blockSizes[i],
                valA: readMetric(rA, blockSizes[i]),
                valB: readMetric(rB, blockSizes[i]),
                fmt: (v) => isIops ? fmtIops(v) : fmtBytesRate(v),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildCpuCompare(YabsResult rA, YabsResult rB) {
    final scheme = Theme.of(context).colorScheme;
    final gbA = BenchmarkSummaryMetrics.of(rA).geekbench;
    final gbB = BenchmarkSummaryMetrics.of(rB).geekbench;
    final verMismatch =
        gbA?.version != null &&
        gbB?.version != null &&
        gbA!.version != gbB!.version;
    final title = verMismatch
        ? 'CPU (Geekbench v${gbA.version} vs v${gbB.version})'
        : (gbA?.version ?? gbB?.version) != null
            ? 'CPU (Geekbench v${gbA?.version ?? gbB?.version})'
            : 'CPU (Geekbench)';
    return CardX(
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: UIs.text15Bold),
            UIs.height7,
            _barPairRow(
              scheme,
              label: l10n.benchmarkSingleCore,
              valA: gbA?.single?.toDouble(),
              valB: gbB?.single?.toDouble(),
              fmt: (v) => v.round().toString(),
              showDelta: !verMismatch,
            ),
            _hairline(),
            _barPairRow(
              scheme,
              label: l10n.benchmarkMultiCore,
              valA: gbA?.multi?.toDouble(),
              valB: gbB?.multi?.toDouble(),
              fmt: (v) => v.round().toString(),
              showDelta: !verMismatch,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNetworkCompare(YabsResult rA, YabsResult rB) {
    final scheme = Theme.of(context).colorScheme;
    final keys = <(String, String)>[];
    final seen = <(String, String)>{};
    for (final row in [...rA.iperf, ...rB.iperf]) {
      final k = (row.mode, row.loc);
      if (seen.add(k)) keys.add(k);
    }

    double? recvOf(YabsResult r, String mode, String loc) {
      final row = r.iperf.firstWhereOrNull(
        (e) => e.mode == mode && e.loc == loc,
      );
      return row?.recvBitsPerSec;
    }

    return CardX(
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${libL10n.network} (iperf3 · ${l10n.benchmarkRecv})',
              style: UIs.text15Bold,
            ),
            UIs.height7,
            for (var i = 0; i < keys.length; i++) ...[
              if (i > 0) _hairline(),
              _barPairRow(
                scheme,
                label: '${keys[i].$1} · ${keys[i].$2}',
                valA: recvOf(rA, keys[i].$1, keys[i].$2),
                valB: recvOf(rB, keys[i].$1, keys[i].$2),
                fmt: fmtBitsRate,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSystemCompare(YabsResult rA, YabsResult rB) {
    final rows = <(String, String, String)>[
      ('CPU', rA.cpu.model, rB.cpu.model),
      (
        libL10n.total,
        rA.cpu.cores == null ? '-' : '${rA.cpu.cores} core',
        rB.cpu.cores == null ? '-' : '${rB.cpu.cores} core',
      ),
      (
        libL10n.memory,
        rA.mem.ramBytes?.bytes2Str ?? '-',
        rB.mem.ramBytes?.bytes2Str ?? '-',
      ),
      (
        libL10n.disk,
        rA.mem.diskBytes?.bytes2Str ?? '-',
        rB.mem.diskBytes?.bytes2Str ?? '-',
      ),
      ('OS', rA.os.distro, rB.os.distro),
      ('Arch', rA.os.arch, rB.os.arch),
    ];

    return CardX(
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(libL10n.system, style: UIs.text15Bold),
            UIs.height7,
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0) _hairline(),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 68,
                      child: Text(rows[i].$1, style: UIs.text12Grey),
                    ),
                    Expanded(
                      child: Text(
                        rows[i].$2.isEmpty ? '-' : rows[i].$2,
                        style: UIs.text12,
                      ),
                    ),
                    UIs.width7,
                    Expanded(
                      child: Text(
                        rows[i].$3.isEmpty ? '-' : rows[i].$3,
                        style: UIs.text12,
                        textAlign: TextAlign.end,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _barPairRow(
    ColorScheme scheme, {
    required String label,
    required double? valA,
    required double? valB,
    required String Function(double) fmt,
    bool showDelta = true,
  }) {
    final maxVal = maxOrZero([valA, valB]);
    final delta = showDelta ? compareDelta(valA, valB) : null;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: UIs.text12.copyWith(fontWeight: FontWeight.w600),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (delta != null)
                Text(
                  delta.percent == 0
                      ? '~0%'
                      : '${delta.aWins ? 'A' : 'B'} +${delta.percent}%',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: delta.percent == 0
                        ? UIs.textGrey.color
                        : (delta.aWins
                              ? StatePalette.running
                              : StatePalette.warn),
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          _singleBar(
            scheme,
            tag: 'A',
            color: ChartPalette.cpu,
            ratio: clampRatio(valA, maxVal),
            text: valA != null && valA > 0 ? fmt(valA) : '-',
          ),
          const SizedBox(height: 4),
          _singleBar(
            scheme,
            tag: 'B',
            color: ChartPalette.netTx,
            ratio: clampRatio(valB, maxVal),
            text: valB != null && valB > 0 ? fmt(valB) : '-',
          ),
        ],
      ),
    );
  }

  Widget _singleBar(
    ColorScheme scheme, {
    required String tag,
    required Color color,
    required double ratio,
    required String text,
  }) {
    return Row(
      children: [
        _slotBadge(tag, color),
        UIs.width7,
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: SizedBox(
              height: 7,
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
        UIs.width7,
        SizedBox(
          width: 82,
          child: Text(
            text,
            textAlign: TextAlign.end,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: UIs.text12.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }

  Widget _slotBadge(String tag, Color color) {
    return Container(
      width: 18,
      height: 18,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      child: Text(
        tag,
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
    );
  }

  Widget _hairline() => Divider(
    height: Hairline.thickness,
    thickness: Hairline.thickness,
    color: Hairline.color(context),
  );

  Future<void> _pickSlot({required bool isA}) async {
    final completed = Stores.benchmark
        .all()
        .where((r) => r.status == BenchmarkStatus.completed && r.result != null)
        .toList();
    if (completed.isEmpty) return;
    final names = _serverNames;
    final cur = ref.read(_benchmarkCompareProvider(_stateKey));
    final currentId = isA ? cur.runA.id : cur.runB.id;

    final picked = await showBenchmarkRunPickerSheet(
      context,
      runs: completed,
      serverNames: names,
      selectedId: currentId,
    );
    if (picked == null || !mounted) return;
    ref
        .read(_benchmarkCompareProvider(_stateKey).notifier)
        .setSlot(isA: isA, run: picked);
    final updated = ref.read(_benchmarkCompareProvider(_stateKey));
    widget.onChanged?.call(updated.runA.id, updated.runB.id);
  }
}

/// Bottom sheet to choose a completed [BenchmarkRun] for comparison.
Future<BenchmarkRun?> showBenchmarkRunPickerSheet(
  BuildContext context, {
  required List<BenchmarkRun> runs,
  required Map<String, String> serverNames,
  String? selectedId,
}) {
  return context.showSheet<BenchmarkRun>(
    title: l10n.benchmarkPickCompare,
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final run in runs)
            _ComparePickTile(
              run: run,
              serverName: serverNames[run.serverId] ?? libL10n.unknown,
              selected: run.id == selectedId,
              onTap: () => context.popSheet(run),
            ),
        ],
      ),
    ),
  );
}

class _ComparePickTile extends StatelessWidget {
  const _ComparePickTile({
    required this.run,
    required this.serverName,
    required this.selected,
    required this.onTap,
  });

  final BenchmarkRun run;
  final String serverName;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final m = run.result == null
        ? null
        : BenchmarkSummaryMetrics.of(run.result!);
    final summary = [
      run.startedAt.toAgoStr(),
      if (m?.peakDiskBytesPerSec case final d?) fmtBytesRate(d),
      if (m?.bestRecvBitsPerSec case final n?) fmtBitsRate(n),
      if (m?.geekbench case final gb?) 'GB${gb.version ?? ''} ${gb.single ?? '-'}',
    ].join(' · ');

    return CardX(
      color: selected ? scheme.primary.withValues(alpha: 0.1) : null,
      child: ListTile(
        dense: true,
        title: Text(serverName, style: UIs.text13Bold),
        subtitle: Text(
          summary,
          style: UIs.text12Grey,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: selected
            ? Icon(Icons.check, size: 17, color: scheme.primary)
            : null,
        onTap: onTap,
      ),
    );
  }
}
