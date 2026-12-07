import 'package:fl_lib/fl_lib.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/data/model/container/ps.dart';

class StatusDot extends StatelessWidget {
  final bool running;

  const StatusDot({required this.running, super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = context.theme.colorScheme;
    return Container(
      width: 7,
      height: 7,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: running ? scheme.primary : scheme.outline,
      ),
    );
  }
}

/// `Exited (0)` beside the name of a container that is not running, where the
/// table has taken its lifecycle text away to make the Uptime column line up.
class StateBadge extends StatelessWidget {
  final String label;

  const StateBadge({required this.label, super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: context.theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: UIs.text11Grey,
      ),
    );
  }
}

String _statusLabel(ContainerPs item) {
  final raw = item.rawStatus?.trim();
  return raw == null || raw.isEmpty ? item.status.displayName : raw;
}

/// `Up 11 days` → `11 d`, `Exited (0) 2 days ago` → `2 d ago`.
///
/// Both runtimes write this in English whatever the server's locale is, so
/// matching the unit word is safe. Anything unrecognised is returned as the
/// runtime wrote it: a status this cannot shorten is still a status worth
/// reading.
String containerUptimeLabel(ContainerPs item) {
  final raw = _statusLabel(item).trim();
  final match = RegExp(
    r'(\d+)\s+(second|minute|hour|day|week|month|year)s?(\s+ago)?',
    caseSensitive: false,
  ).firstMatch(raw);
  if (match == null) return raw;
  const units = {
    'second': 's',
    'minute': 'm',
    'hour': 'h',
    'day': 'd',
    'week': 'w',
    'month': 'mo',
    'year': 'y',
  };
  final unit = units[match.group(2)!.toLowerCase()];
  if (unit == null) return raw;
  return '${match.group(1)} $unit${match.group(3) == null ? '' : ' ago'}';
}

/// The lifecycle half of a stopped container's status, with the time part
/// [containerUptimeLabel] moved to its own column removed.
String? containerStateBadge(ContainerPs item) {
  if (item.status.isRunning) return null;
  final raw = _statusLabel(item).trim();
  final match = RegExp(
    r'\s*\d+\s+(second|minute|hour|day|week|month|year)s?(\s+ago)?\s*$',
    caseSensitive: false,
  ).firstMatch(raw);
  if (match == null) return raw.isEmpty ? null : raw;
  final prefix = raw.substring(0, match.start).trim();
  return prefix.isEmpty ? null : prefix;
}

class ContainerResourceData {
  final double? cpuPercent;
  final double? memoryPercent;
  final MetricPair? network;
  final MetricPair? disk;

  const ContainerResourceData({
    required this.cpuPercent,
    required this.memoryPercent,
    required this.network,
    required this.disk,
  });

  factory ContainerResourceData.from(ContainerPs item) {
    return ContainerResourceData(
      cpuPercent: _clampPercent(item.cpuPercent),
      memoryPercent: _clampPercent(item.memPercent),
      network: _metricPair(item.netDown, item.netUp),
      disk: _metricPair(item.diskRead, item.diskWrite),
    );
  }

  static double? _clampPercent(double? value) {
    if (value == null || !value.isFinite || value < 0) return null;
    return value.clamp(0.0, 100.0).toDouble();
  }

  static MetricPair? _metricPair(String? first, String? second) {
    final a = first?.trim();
    final b = second?.trim();
    if (a == null || a.isEmpty || b == null || b.isEmpty) return null;
    return MetricPair(first: a, second: b);
  }

  /// The metrics as one line, for a row too narrow to give each of them a
  /// column. Null when nothing was measured.
  ///
  /// Disk is left out. It is the least urgent of the four and the only one
  /// whose two values are both large enough to push the line past a phone's
  /// width, which turned every row's last metric into an ellipsis.
  String? compactLine() {
    final parts = [
      if (cpuPercent case final value?) 'CPU ${value.toStringAsFixed(1)}%',
      if (memoryPercent case final value?) 'Mem ${value.toStringAsFixed(1)}%',
      if (network case final values?)
        '↓ ${values.first}${values.second == null ? '' : ' ↑ ${values.second}'}',
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }
}

class MetricPair {
  final String first;
  final String? second;

  const MetricPair({required this.first, required this.second});
}

/// A percentage over its own bar, right-aligned under the column header.
///
/// The bar is the comparison: the number says what this container is doing,
/// and the bars down the column say which one to look at.
class PercentCell extends StatelessWidget {
  final double? percent;

  const PercentCell({required this.percent, super.key});

  @override
  Widget build(BuildContext context) {
    final value = percent;
    if (value == null) return const _MetricDash();

    final scheme = context.theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${value.toStringAsFixed(1)}%',
          maxLines: 1,
          textAlign: TextAlign.end,
          style: const TextStyle(
            fontSize: 13,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 3),
        ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: LinearProgressIndicator(
            value: (value / 100).clamp(0.0, 1.0),
            minHeight: 3,
            backgroundColor: scheme.surfaceContainerHighest,
            color: scheme.primary,
          ),
        ),
      ],
    );
  }
}

/// Two counters stacked, the second in grey: down over up, read over written.
class PairCell extends StatelessWidget {
  final MetricPair? values;

  const PairCell({required this.values, super.key});

  @override
  Widget build(BuildContext context) {
    final pair = values;
    if (pair == null) return const _MetricDash();

    final scheme = context.theme.colorScheme;
    TextStyle style(Color? color) => TextStyle(
      fontSize: 12,
      color: color,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          pair.first,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.end,
          style: style(scheme.onSurfaceVariant),
        ),
        if (pair.second case final second?)
          Text(
            second,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.end,
            style: style(UIs.textGrey.color),
          ),
      ],
    );
  }
}

/// Not measured. A dash rather than a blank, so the column still reads as a
/// column, and rather than a zero, which would be a measurement.
class _MetricDash extends StatelessWidget {
  const _MetricDash();

  @override
  Widget build(BuildContext context) {
    return Text('—', textAlign: TextAlign.end, style: UIs.textGrey);
  }
}
