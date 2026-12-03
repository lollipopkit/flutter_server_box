import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/server/benchmark/benchmark_run.dart';
import 'package:server_box/data/model/server/benchmark/yabs_options.dart';
import 'package:server_box/data/model/server/benchmark/yabs_result.dart';
import 'package:server_box/view/page/benchmark/metrics.dart';
import 'package:server_box/view/page/benchmark/phase.dart';

void main() {
  group('BenchmarkSummaryMetrics', () {
    test('extracts peak disk, 4k row, best download, and geekbench', () {
      final result = YabsResult.fromJson({
        'partition': '/dev/vda1',
        'fio': [
          {
            'bs': '4k',
            'speed_r': 100000,
            'speed_w': 100000,
            'speed_rw': 200000,
            'iops_r': 25000,
            'iops_w': 25000,
            'speed_units': 'KBps',
          },
          {
            'bs': '1m',
            'speed_r': 1200000,
            'speed_w': 1300000,
            'speed_rw': 2500000,
            'iops_r': 1200,
            'iops_w': 1300,
            'speed_units': 'KBps',
          },
        ],
        'iperf': [
          {
            'mode': 'IPv4',
            'loc': 'Frankfurt, DE',
            'send': '1.20 Gbits/sec',
            'recv': '2.40 Gbits/sec',
            'latency': '11.4 ms',
          },
          {
            'mode': 'IPv4',
            'loc': 'Tokyo, JP',
            'send': '300 Mbits/sec',
            'recv': '500 Mbits/sec',
            'latency': '180 ms',
          },
        ],
        'geekbench': [
          {'version': 6, 'single': 1842, 'multi': 6394},
        ],
      });

      final m = BenchmarkSummaryMetrics.of(result);
      expect(m.isEmpty, isFalse);
      expect(m.peakDiskBytesPerSec, 2.5e9);
      expect(m.smallBlock4k?.bs, '4k');
      expect(m.bestRecvBitsPerSec, 2.4e9);
      expect(m.bestRecvLoc, 'Frankfurt, DE');
      expect(m.bestRecvLatency, '11.4 ms');
      expect(m.geekbench?.single, 1842);
      expect(m.geekbench?.multi, 6394);
    });

    test('returns empty summary for system-info-only results', () {
      const result = YabsResult();
      final m = BenchmarkSummaryMetrics.of(result);
      expect(m.isEmpty, isTrue);
    });
  });

  group('formatting and comparison helpers', () {
    test('fmtBitsRate formats Gbps, Mbps, Kbps', () {
      expect(fmtBitsRate(2.45e9), '2.45 Gbps');
      expect(fmtBitsRate(612e6), '612 Mbps');
      expect(fmtBitsRate(512e3), '512 Kbps');
    });

    test('fmtIops formats compact counts', () {
      expect(fmtIops(null), '-');
      expect(fmtIops(844), '844');
      expect(fmtIops(46150), '46.1k');
      expect(fmtIops(1250000), '1.25M');
    });

    test('compareDelta computes winner and rounded advantage percentage', () {
      expect(compareDelta(null, 100), isNull);
      expect(compareDelta(0, 100), isNull);
      final aHigher = compareDelta(200, 100);
      expect(aHigher, (aWins: true, percent: 100));
      final bHigher = compareDelta(100, 150);
      expect(bHigher, (aWins: false, percent: 50));
      final tied = compareDelta(100, 100);
      expect(tied, (aWins: true, percent: 0));
      expect(compareDelta(double.nan, 100), isNull);
      expect(compareDelta(double.infinity, 100), isNull);
      expect(clampRatio(double.nan, 100), 0);
      expect(clampRatio(double.infinity, 100), 0);
      expect(maxOrZero([double.nan, double.infinity, 42, null]), 42);
    });

    test('BenchmarkPhase.plannedFor omits disabled phases', () {
      expect(
        BenchmarkPhase.plannedFor(
          const YabsOptions(disk: true, network: false, cpu: false),
        ),
        [
          BenchmarkPhase.starting,
          BenchmarkPhase.system,
          BenchmarkPhase.disk,
          BenchmarkPhase.finishing,
        ],
      );
      expect(
        BenchmarkPhase.plannedFor(
          const YabsOptions(disk: true, network: true, cpu: true),
        ),
        BenchmarkPhase.values,
      );
    });

    test('formatBenchmarkMarkdown includes system, disk, network and cpu', () {
      final run = BenchmarkRun(
        id: 'b1',
        serverId: 'srv1',
        startedAt: DateTime(2026, 12, 3, 16, 18),
        finishedAt: DateTime(2026, 12, 3, 16, 28),
        status: BenchmarkStatus.completed,
        options: const YabsOptions(),
        runDir: '/tmp/b',
        exitCode: 0,
        resultJson: json.encode({
          'cpu': {'model': 'AMD EPYC', 'cores': 4},
          'fio': [
            {
              'bs': '4k',
              'speed_r': 100000,
              'speed_w': 100000,
              'speed_rw': 200000,
              'iops_r': 25000,
              'iops_w': 25000,
            },
          ],
          'iperf': [
            {
              'mode': 'IPv4',
              'loc': 'Frankfurt',
              'send': '1 Gbits/sec',
              'recv': '2 Gbits/sec',
              'latency': '10 ms',
            },
          ],
          'geekbench': [
            {'version': 6, 'single': 1800, 'multi': 6200},
          ],
        }),
      );

      final md = formatBenchmarkMarkdown(run, serverName: 'vie-netcup');
      expect(md, contains('# Benchmark: vie-netcup'));
      expect(md, contains('AMD EPYC'));
      expect(md, contains('## Disk (fio)'));
      expect(md, contains('| 4k |'));
      expect(md, contains('## Network (iperf3)'));
      expect(md, contains('Frankfurt'));
      expect(md, contains('Geekbench v6: Single 1800 / Multi 6200'));
    });
  });
}
