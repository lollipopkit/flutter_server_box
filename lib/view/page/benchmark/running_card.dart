import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/server/benchmark/benchmark_run.dart';
import 'package:server_box/data/res/chart_palette.dart';
import 'package:server_box/view/page/benchmark/estimate.dart';
import 'package:server_box/view/page/benchmark/log_view.dart';
import 'package:server_box/view/page/benchmark/phase.dart';
import 'package:server_box/view/widget/progress_line.dart';

/// A run in flight.
class BenchmarkRunningCard extends StatelessWidget {
  const BenchmarkRunningCard({
    super.key,
    required this.run,
    required this.onCancel,
    this.busy = false,
  });

  final BenchmarkRun run;
  final VoidCallback onCancel;

  /// A cancel is in flight. Not "a run is in flight" — that is the whole card.
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final phase = BenchmarkPhase.of(run.log);
    final planned = [
      for (final p in BenchmarkPhase.values)
        if (BenchmarkPhase.plannedFor(run.options).contains(p) || p == phase) p,
    ];
    final currentIdx = planned.indexOf(phase);
    final estMinutes = BenchmarkEstimate(run.options).minutes;

    return CardX(
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(phase.label, style: UIs.text15Bold),
                      const SizedBox(height: 3),
                      Text(
                        l10n.benchmarkEstimatedTime(estMinutes),
                        style: UIs.text12Grey,
                      ),
                    ],
                  ),
                ),
                Text(
                  fmtDuration(run.elapsed),
                  style: UIs.text18.copyWith(
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            UIs.height13,
            const ProgressLine(),
            UIs.height13,
            _buildStepper(scheme, planned, currentIdx),
            if (run.pollError.isNotEmpty) ...[
              UIs.height13,
              _warnBanner(Icons.sync_problem, run.pollError),
            ],
            if (phase == BenchmarkPhase.starting &&
                run.elapsed > const Duration(seconds: 20)) ...[
              UIs.height13,
              _warnBanner(Icons.schedule, l10n.benchmarkNoOutputYet),
              if (run.processes.isNotEmpty) ...[
                UIs.height7,
                Container(
                  width: double.infinity,
                  constraints: const BoxConstraints(maxHeight: 140),
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: SingleChildScrollView(
                    child: SelectableText(
                      run.processes,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11,
                      ),
                    ),
                  ),
                ),
              ],
            ],
            if (run.log.isNotEmpty) ...[
              UIs.height13,
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                initiallyExpanded: true,
                shape: const Border(),
                collapsedShape: const Border(),
                title: Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.benchmarkRawLog,
                        style: UIs.text13Grey,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      iconSize: 16,
                      tooltip: libL10n.copy,
                      icon: const Icon(Icons.copy),
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: run.log));
                        Toast.show(libL10n.copy);
                      },
                    ),
                  ],
                ),
                children: [BenchmarkLogView(log: run.log)],
              ),
            ],
            UIs.height13,
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: scheme.error),
                  onPressed: busy ? null : onCancel,
                  icon: const Icon(Icons.stop_circle_outlined),
                  label: Text(libL10n.stop),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStepper(
    ColorScheme scheme,
    List<BenchmarkPhase> planned,
    int currentIdx,
  ) {
    return Wrap(
      spacing: 5,
      runSpacing: 5,
      children: [
        for (var i = 0; i < planned.length; i++)
          _stepChip(
            scheme,
            label: planned[i].shortLabel,
            done: currentIdx >= 0 && i < currentIdx,
            current: i == currentIdx,
          ),
      ],
    );
  }

  Widget _stepChip(
    ColorScheme scheme, {
    required String label,
    required bool done,
    required bool current,
  }) {
    final Color bg;
    final Color fg;
    if (done) {
      bg = StatePalette.running.withValues(alpha: 0.14);
      fg = StatePalette.running;
    } else if (current) {
      bg = scheme.primaryContainer;
      fg = scheme.onPrimaryContainer;
    } else {
      bg = scheme.surfaceContainerHigh;
      fg = scheme.onSurfaceVariant.withValues(alpha: 0.7);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (done) ...[
            Icon(Icons.check, size: 12, color: fg),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: current ? FontWeight.w600 : FontWeight.w500,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _warnBanner(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: StatePalette.warn.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 15, color: StatePalette.warn),
          UIs.width7,
          Expanded(
            child: Text(
              text,
              style: UIs.text12Grey.copyWith(color: StatePalette.warn),
            ),
          ),
        ],
      ),
    );
  }
}
