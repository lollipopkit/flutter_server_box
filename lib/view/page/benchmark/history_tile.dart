import 'package:fl_lib/fl_lib.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/server/benchmark/benchmark_run.dart';
import 'package:server_box/data/res/chart_palette.dart';
import 'package:server_box/view/page/benchmark/metrics.dart';
import 'package:server_box/view/page/benchmark/phase.dart';

/// One past (or in-flight) run, in the cross-server history list.
class BenchmarkHistoryTile extends StatelessWidget {
  const BenchmarkHistoryTile({
    super.key,
    required this.run,
    required this.onTap,
    required this.onDelete,
    this.onCompare,
    this.serverName,
    this.selected = false,
  });

  final BenchmarkRun run;

  /// Which machine this was, since the list spans all of them.
  final String? serverName;

  final VoidCallback onTap;
  final VoidCallback onDelete;

  /// Optional quick-compare trigger, supplied when at least two completed runs
  /// exist.
  final VoidCallback? onCompare;

  /// Whether the column beside this one is showing it.
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (icon, color) = switch (run.status) {
      BenchmarkStatus.completed => (Icons.check_circle, StatePalette.running),
      BenchmarkStatus.failed => (Icons.error_outline, StatePalette.failed),
      BenchmarkStatus.cancelled => (Icons.cancel_outlined, StatePalette.warn),
      BenchmarkStatus.running => (Icons.timelapse, ChartPalette.cpu),
    };

    final pills = _buildMetricPills(scheme);

    return CardX(
      color: selected ? scheme.primary.withValues(alpha: 0.1) : null,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(11, 9, 5, 9),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, color: color, size: 17),
                  UIs.width7,
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          serverName ?? libL10n.unknown,
                          style: UIs.text13Bold,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          run.startedAt.toAgoStr(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: UIs.text12Grey,
                        ),
                      ],
                    ),
                  ),
                  if (onCompare != null &&
                      run.status == BenchmarkStatus.completed &&
                      run.result != null)
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      iconSize: 17,
                      tooltip: l10n.benchmarkCompare,
                      icon: const Icon(Icons.compare_arrows),
                      onPressed: onCompare,
                    ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    iconSize: 17,
                    tooltip: libL10n.delete,
                    icon: const Icon(Icons.delete_outline),
                    onPressed: onDelete,
                  ),
                ],
              ),
              if (pills.isNotEmpty) ...[
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.only(left: 24),
                  child: Wrap(spacing: 5, runSpacing: 4, children: pills),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildMetricPills(ColorScheme scheme) {
    if (run.status == BenchmarkStatus.running) {
      final phase = BenchmarkPhase.of(run.log);
      return [
        _pill(
          scheme,
          ChartPalette.cpu,
          '${phase.shortLabel} · ${fmtDuration(run.elapsed)}',
        ),
      ];
    }

    final result = run.result;
    if (result == null) {
      if (run.exitCode case final code? when code != 0) {
        return [_pill(scheme, StatePalette.failed, 'exit $code')];
      }
      return const [];
    }

    final m = BenchmarkSummaryMetrics.of(result);
    return [
      if (m.peakDiskBytesPerSec case final d?)
        _pill(scheme, ChartPalette.diskRead, fmtBytesRate(d)),
      if (m.bestRecvBitsPerSec case final n?)
        _pill(scheme, ChartPalette.netRx, fmtBitsRate(n)),
      if (m.geekbench case final gb?)
        _pill(
          scheme,
          ChartPalette.cpu,
          'GB${gb.version ?? ''} ${gb.single ?? '-'}/${gb.multi ?? '-'}',
        ),
    ];
  }

  Widget _pill(ColorScheme scheme, Color dotColor, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: selected
            ? scheme.surfaceContainerHighest
            : scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                color: scheme.onSurfaceVariant,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
