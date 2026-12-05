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

/// A part of the focus card that eases to the height of what is in it.
///
/// The page's own cards open and close at this pace — see
/// `ServerDetailReadoutCard`.
class ServerDetailEased extends StatelessWidget {
  const ServerDetailEased({
    super.key,
    required this.child,
    this.duration = Durations.short4,
  });

  final Widget child;
  final Duration duration;

  @override
  Widget build(BuildContext context) => AnimatedSize(
    duration: context.motion(duration),
    curve: Curves.easeOutCubic,
    alignment: Alignment.topCenter,
    child: child,
  );
}

/// Crossfades [child] while easing height changes from the top edge, reused
/// across Server / BMC / Uptimer detail sections for async loading and reveal.
class ServerDetailSwap extends StatelessWidget {
  const ServerDetailSwap({
    super.key,
    required this.child,
    this.duration = Durations.medium1,
  });

  final Widget child;
  final Duration duration;

  static Widget _topAlignedLayout(
    Widget? currentChild,
    List<Widget> previousChildren,
  ) => Stack(
    alignment: AlignmentDirectional.topStart,
    fit: StackFit.passthrough,
    children: [
      for (final prev in previousChildren)
        Positioned(top: 0, left: 0, right: 0, child: prev),
      ?currentChild,
    ],
  );

  @override
  Widget build(BuildContext context) => ServerDetailEased(
    duration: duration,
    child: AnimatedSwitcher(
      duration: context.motion(duration),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      layoutBuilder: _topAlignedLayout,
      child: child,
    ),
  );
}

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
                TextButton(
                  onPressed: () => Pfs.copy(error.trim()),
                  child: Text(libL10n.copy),
                ),
                TextButton(
                  onPressed: () => ctx.popSheet(),
                  child: Text(libL10n.close),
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

/// How busy each thread is, as a bar each, laid out in as many columns as
/// the width has room for.
///
/// No figures: a hundred of them is a table nobody reads, and what the bars
/// are for is the one that is full. The figure is a hover or a tap away.
class ServerCpuCoreBars extends StatelessWidget {
  const ServerCpuCoreBars({
    super.key,
    required this.cores,
    this.style = StatusLayoutStyle.bento,
  });

  /// Each thread's name and its busy share, 0-100, in the machine's order:
  /// a core that stays full is found by staying in its place.
  final List<({String id, double? used})> cores;

  final StatusLayoutStyle style;

  /// How narrow a cell may be before a column is dropped.
  static const minWidth = 40.0;
  static const _gap = 5.0;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final track = scheme.onSurface.withValues(alpha: 0.08);
    final hairline = scheme.outlineVariant.withValues(alpha: 0.45);
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    return LayoutBuilder(
      builder: (_, box) {
        final gap = style == StatusLayoutStyle.crisp ? 0.0 : _gap;
        final cellMin = style == StatusLayoutStyle.crisp
            ? math.max(56.0, 56.0 * scale)
            : math.max(minWidth, minWidth * math.min(scale, 1.35));
        final cols = math.max(
          1,
          ((box.maxWidth + gap) / (cellMin + gap)).floor(),
        );
        if (style == StatusLayoutStyle.crisp) {
          return Container(
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: hairline, width: 0.8),
                left: BorderSide(color: hairline, width: 0.8),
              ),
            ),
            child: Column(
              children: [
                for (var start = 0; start < cores.length; start += cols)
                  Row(
                    children: [
                      for (var i = start; i < start + cols; i++)
                        Expanded(
                          child: i < cores.length
                              ? _crispCell(cores[i], scheme, track, hairline)
                              : const SizedBox.shrink(),
                        ),
                    ],
                  ),
              ],
            ),
          );
        }
        return Column(
          children: [
            for (var start = 0; start < cores.length; start += cols) ...[
              if (start > 0) const SizedBox(height: _gap),
              Row(
                children: [
                  for (var i = start; i < start + cols; i++) ...[
                    if (i > start) const SizedBox(width: _gap),
                    Expanded(
                      child: i < cores.length
                          ? _bentoCell(cores[i], scheme, track)
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ],
          ],
        );
      },
    );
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

  static Color _toneOf(double? used, ColorScheme scheme) {
    final v = _finitePct(used) ?? 0;
    if (v >= 85) return const Color(0xFFF87171);
    if (v >= 60) return const Color(0xFFFBBF24);
    if (v >= 30) return ChartPalette.accent;
    return scheme.onSurface.withValues(alpha: 0.85);
  }

  Widget _bentoCell(
    ({String id, double? used}) core,
    ColorScheme scheme,
    Color track,
  ) {
    final valid = _finitePct(core.used);
    final v = valid ?? 0.0;
    final bg = v >= 85
        ? const Color(0xFFEF4444).withValues(alpha: 0.16)
        : v >= 60
        ? const Color(0xFFF59E0B).withValues(alpha: 0.15)
        : v >= 30
        ? ChartPalette.accent.withValues(alpha: 0.14)
        : scheme.onSurface.withValues(alpha: 0.045);
    final fg = _toneOf(valid, scheme);

    return Tooltip(
      message: '${core.id} · ${ReadingFmt.pct(valid)}',
      triggerMode: TooltipTriggerMode.tap,
      waitDuration: Duration.zero,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _shortCoreId(core.id),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 9.5,
                height: 1.15,
                color: scheme.outline,
                fontFeatures: kTabularFigures,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              valid == null ? '--' : '${v.round()}%',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                height: 1.15,
                fontWeight: FontWeight.w700,
                color: fg,
                fontFeatures: kTabularFigures,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _crispCell(
    ({String id, double? used}) core,
    ColorScheme scheme,
    Color track,
    Color hairline,
  ) {
    final valid = _finitePct(core.used);
    final v = valid ?? 0.0;
    final fillColor = v >= kServerAlertPercent
        ? StatePalette.warn
        : ChartPalette.accent;
    final fg = _toneOf(valid, scheme);

    return Tooltip(
      message: '${core.id} · ${ReadingFmt.pct(valid)}',
      triggerMode: TooltipTriggerMode.tap,
      waitDuration: Duration.zero,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 5),
        decoration: BoxDecoration(
          border: Border(
            right: BorderSide(color: hairline, width: 0.8),
            bottom: BorderSide(color: hairline, width: 0.8),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    _shortCoreId(core.id),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 9,
                      height: 1.1,
                      color: scheme.outline,
                      fontFeatures: kTabularFigures,
                    ),
                  ),
                ),
                const SizedBox(width: 2),
                Flexible(
                  child: Text(
                    valid == null ? '--' : '${v.round()}%',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10,
                      height: 1.1,
                      fontWeight: FontWeight.w600,
                      color: fg,
                      fontFeatures: kTabularFigures,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            SizedBox(
              height: 2,
              child: ColoredBox(
                color: track,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: v / 100,
                    heightFactor: 1,
                    child: ColoredBox(color: fillColor),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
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
