import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/server/benchmark/yabs_options.dart';
import 'package:server_box/view/page/benchmark/estimate.dart';

void main() {
  group('BenchmarkEstimate', () {
    test('system-info-only run takes 1 minute, 0 traffic, and requires no disk space', () {
      const estimate = BenchmarkEstimate(
        YabsOptions(disk: false, network: false, cpu: false),
      );

      expect(estimate.minutes, 1);
      expect(estimate.trafficBytes, 0);
      expect(estimate.requiredFreeBytes, isNull);
    });

    test('default options (disk + reduced network, no cpu) match expected cost', () {
      const estimate = BenchmarkEstimate(YabsOptions());
      // 1 base + 3 disk + (3 locations * 0.6 * 2 families = 3.6) = 7.6 -> ceil 8
      expect(estimate.minutes, 8);
      // 3 * 2 * 2 * 15 * 1e9 / 8 = 22.5 GB
      expect(estimate.trafficBytes, 22.5e9);
      expect(estimate.requiredFreeBytes, BenchmarkEstimate.diskFreeBytes);
    });

    test('full run (disk + full network + cpu) computes expected minutes and traffic', () {
      const estimate = BenchmarkEstimate(
        YabsOptions(disk: true, network: true, reducedNetwork: false, cpu: true),
      );
      // 1 base + 3 disk + (7 * 0.6 * 2 = 8.4) + 6 cpu = 18.4 -> ceil 19
      expect(estimate.minutes, 19);
      // 7 * 2 * 2 * 15 * 1e9 / 8 = 52.5 GB
      expect(estimate.trafficBytes, 52.5e9);
      expect(estimate.requiredFreeBytes, BenchmarkEstimate.diskFreeBytes);
    });

    test('trafficBytesWith reports full vs reduced traffic regardless of options.network', () {
      const estimate = BenchmarkEstimate(
        YabsOptions(disk: false, network: false, cpu: false),
      );

      expect(estimate.trafficBytesWith(reduced: true), 22.5e9);
      expect(estimate.trafficBytesWith(reduced: false), 52.5e9);
      expect(
        estimate.trafficBytesWith(reduced: false),
        greaterThan(estimate.trafficBytesWith(reduced: true)),
      );
    });
  });
}
