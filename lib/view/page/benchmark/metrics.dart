import 'dart:math' as math;

import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/data/model/server/benchmark/benchmark_run.dart';
import 'package:server_box/data/model/server/benchmark/yabs_result.dart';

/// Key headline measurements extracted from a [YabsResult] for history pills,
/// result KPI cards, and cross-server comparisons.
final class BenchmarkSummaryMetrics {
  const BenchmarkSummaryMetrics({
    this.peakDiskBytesPerSec,
    this.smallBlock4k,
    this.bestRecvBitsPerSec,
    this.bestRecvLoc,
    this.bestRecvLatency,
    this.geekbench,
  });

  /// Highest combined R/W throughput across all fio block sizes.
  final double? peakDiskBytesPerSec;

  /// The 4k fio row, when present — captures random IOPS alongside peak seq.
  final YabsFio? smallBlock4k;

  /// Highest iperf3 download rate across all tested locations and families.
  final double? bestRecvBitsPerSec;
  final String? bestRecvLoc;
  final String? bestRecvLatency;

  /// Latest Geekbench entry in the run.
  final YabsGeekbench? geekbench;

  bool get isEmpty =>
      peakDiskBytesPerSec == null &&
      bestRecvBitsPerSec == null &&
      geekbench == null;

  factory BenchmarkSummaryMetrics.of(YabsResult r) {
    double? peakDisk;
    YabsFio? row4k;
    for (final row in r.fio) {
      final total = row.totalBytesPerSec ??
          ((row.readBytesPerSec ?? 0) + (row.writeBytesPerSec ?? 0));
      if (total > 0 && (peakDisk == null || total > peakDisk)) {
        peakDisk = total;
      }
      if (row.bs.toLowerCase() == '4k') row4k = row;
    }

    double? bestRecv;
    String? bestLoc;
    String? bestLatency;
    for (final row in r.iperf) {
      final bps = row.recvBitsPerSec;
      if (bps != null && bps > 0 && (bestRecv == null || bps > bestRecv)) {
        bestRecv = bps;
        bestLoc = row.loc;
        bestLatency = row.latency;
      }
    }

    YabsGeekbench? gb;
    for (final entry in r.geekbench) {
      if (entry.single != null || entry.multi != null) {
        gb = entry;
      }
    }

    return BenchmarkSummaryMetrics(
      peakDiskBytesPerSec: peakDisk,
      smallBlock4k: row4k,
      bestRecvBitsPerSec: bestRecv,
      bestRecvLoc: bestLoc,
      bestRecvLatency: bestLatency,
      geekbench: gb,
    );
  }
}

/// Bytes per second in full, for tables and tooltips.
String fmtBytesRate(double bytesPerSec) => '${bytesPerSec.bytes2Str}/s';

/// Shortened bytes/s label for chart axis ticks.
String fmtAxisBytesRate(double bytesPerSec) {
  final full = bytesPerSec.bytes2Str;
  final parts = RegExp(r'^([\d.]+) (\w+)$').firstMatch(full);
  if (parts == null) return '$full/s';
  final value = double.tryParse(parts.group(1)!) ?? 0;
  final shown = value >= 10 ? value.round().toString() : parts.group(1)!;
  return '$shown ${parts.group(2)}/s';
}

/// Compact bits/s string (decimal multipliers, matching iperf3).
String fmtBitsRate(double bitsPerSec) {
  if (bitsPerSec >= 1e9) return '${(bitsPerSec / 1e9).toStringAsFixed(2)} Gbps';
  if (bitsPerSec >= 1e6) return '${(bitsPerSec / 1e6).toStringAsFixed(0)} Mbps';
  if (bitsPerSec >= 1e3) return '${(bitsPerSec / 1e3).toStringAsFixed(0)} Kbps';
  return '${bitsPerSec.round()} bps';
}

/// Compact IOPS string (`46.1k` / `844`).
String fmtIops(double? value) {
  if (value == null) return '-';
  if (value >= 1e6) return '${(value / 1e6).toStringAsFixed(2)}M';
  if (value >= 1e3) return '${(value / 1e3).toStringAsFixed(1)}k';
  return value.round().toString();
}

/// Computes the relative advantage between A and B.
///
/// Returns `(aWins: true, percent: N)` when A is at least B, or
/// `(aWins: false, percent: N)` when B is higher. Returns null when either
/// side is missing, non-finite, or non-positive.
({bool aWins, int percent})? compareDelta(double? a, double? b) {
  if (a == null || b == null || !a.isFinite || !b.isFinite || a <= 0 || b <= 0) {
    return null;
  }
  if (a >= b) {
    final pct = (((a - b) / b) * 100).round();
    return (aWins: true, percent: pct);
  }
  final pct = (((b - a) / a) * 100).round();
  return (aWins: false, percent: pct);
}

/// Maximum finite value across a list of nullable numbers, defaulting to 0.
double maxOrZero(Iterable<double?> values) {
  var maxVal = 0.0;
  for (final v in values) {
    if (v != null && v.isFinite && v > maxVal) maxVal = v;
  }
  return maxVal;
}

/// Builds a concise Markdown summary suitable for pasting into notes or issues.
String formatBenchmarkMarkdown(BenchmarkRun run, {String? serverName}) {
  final buf = StringBuffer();
  final title = serverName ?? run.serverId;
  buf.writeln('# Benchmark: $title');
  buf.writeln();
  final reported = run.result?.runtime?.elapsed;
  final elapsed = reported == null ? run.elapsed : Duration(seconds: reported);
  buf.writeln(
    '- Date: ${run.startedAt.ymdhms()} · Status: ${run.status.name} · '
    'Duration: ${fmtDuration(elapsed)}',
  );

  final r = run.result;
  if (r == null) {
    if (run.error.isNotEmpty) buf.writeln('- Error: ${run.error}');
    return buf.toString().trimRight();
  }

  final sysParts = [
    if (r.cpu.model.isNotEmpty) r.cpu.model,
    if (r.cpu.cores != null) '${r.cpu.cores} cores',
    if (r.mem.ramBytes != null) '${r.mem.ramBytes!.bytes2Str} RAM',
    if (r.os.distro.isNotEmpty) r.os.distro,
    if (r.os.vm.isNotEmpty) r.os.vm,
  ];
  if (sysParts.isNotEmpty) {
    buf.writeln('- System: ${sysParts.join(' · ')}');
  }

  if (r.fio.isNotEmpty) {
    buf.writeln();
    buf.writeln('## Disk (fio${r.partition != null ? ' · ${r.partition}' : ''})');
    buf.writeln('| Block | Read | Write | Total | IOPS (R/W) |');
    buf.writeln('| --- | ---: | ---: | ---: | ---: |');
    for (final row in r.fio) {
      final read = row.readBytesPerSec == null
          ? '-'
          : fmtBytesRate(row.readBytesPerSec!);
      final write = row.writeBytesPerSec == null
          ? '-'
          : fmtBytesRate(row.writeBytesPerSec!);
      final total = row.totalBytesPerSec == null
          ? '-'
          : fmtBytesRate(row.totalBytesPerSec!);
      buf.writeln(
        '| ${row.bs} | $read | $write | $total | '
        '${fmtIops(row.iopsRead)} / ${fmtIops(row.iopsWrite)} |',
      );
    }
  }

  if (r.iperf.isNotEmpty) {
    buf.writeln();
    buf.writeln('## Network (iperf3)');
    buf.writeln('| Mode | Location | Send | Recv | Latency |');
    buf.writeln('| --- | --- | ---: | ---: | ---: |');
    for (final row in r.iperf) {
      buf.writeln(
        '| ${row.mode} | ${row.loc} | ${row.send} | ${row.recv} | '
        '${row.latency} |',
      );
    }
  }

  if (r.geekbench.isNotEmpty) {
    buf.writeln();
    buf.writeln('## CPU (Geekbench)');
    for (final gb in r.geekbench) {
      final ver = gb.version == null ? '' : ' v${gb.version}';
      final link = gb.url.isEmpty ? '' : ' (${gb.url})';
      buf.writeln(
        '- Geekbench$ver: Single ${gb.single ?? '-'} / '
        'Multi ${gb.multi ?? '-'}$link',
      );
    }
  }

  return buf.toString().trimRight();
}

/// Safe finite ratio in `[0, 1]`.
double clampRatio(double? value, double maxVal) {
  if (value == null ||
      !value.isFinite ||
      !maxVal.isFinite ||
      value <= 0 ||
      maxVal <= 0) {
    return 0;
  }
  final ratio = value / maxVal;
  if (!ratio.isFinite) return 0;
  return math.min(1.0, math.max(0.0, ratio));
}
