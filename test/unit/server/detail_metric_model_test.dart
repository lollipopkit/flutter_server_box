import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/app/scripts/cmd_types.dart';
import 'package:server_box/data/model/server/server.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/status/conn.dart';
import 'package:server_box/data/model/server/status/cpu.dart';
import 'package:server_box/data/model/server/status/disk.dart';
import 'package:server_box/data/model/server/status/memory.dart';
import 'package:server_box/data/model/server/status/net_speed.dart';
import 'package:server_box/data/model/server/status/status_history.dart';
import 'package:server_box/data/model/server/status/temp.dart';
import 'package:server_box/data/model/server/system.dart';
import 'package:server_box/data/provider/server/data_source.dart';
import 'package:server_box/data/provider/server/metric.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/view/page/server/detail/metric_model.dart';

import '../../helpers/rust_lib_helper.dart';

ServerState _tempState(Temperatures temps) {
  final status = ServerStatus(
    cpu: Cpus(),
    mem: const Memory(total: 8 << 20, free: 2 << 20, avail: 4 << 20),
    disk: const [],
    tcp: const Conn(maxConn: 0, fail: 0),
    netSpeed: NetSpeed(),
    swap: const Swap(total: 0, free: 0, cached: 0),
    temps: temps,
    system: SystemType.linux,
    diskIO: DiskIO(),
  )..more[StatusCmdType.sys] = 'Debian 13';
  return ServerState(
    spi: const Spi(id: 'srv-temp', name: 'node'),
    status: status,
  );
}

void main() {
  setUpAll(initRustLibForTest);

  test('temperature sparkSamples reflects hottest sensor at every sample', () {
    final temps = Temperatures()..setAll(const {'cpu0': 41.0, 'nvme0': 58.0});
    final srv = _tempState(temps);

    final window = MetricWindow.of(const [
      StatusHistorySample(
        timeMs: 1000,
        temp: 39,
        temps: {'cpu0': 39, 'nvme0': 55},
      ),
      StatusHistorySample(
        timeMs: 2000,
        temp: 40,
        temps: {'cpu0': 62, 'nvme0': 54},
      ),
      StatusHistorySample(
        timeMs: 3000,
        temp: 41,
        // Per-sensor detail absent at this point: fall back to aggregate temp.
      ),
    ]);

    final metrics = serverDetailMetrics(
      srv,
      window,
      deviceSeries: (_) => null,
    );
    final tempMetric = metrics.singleWhere((m) => m.kind == ServerMetricKind.temp);

    expect(tempMetric.sparkSamples, [55.0, 62.0, 41.0]);
    expect(tempMetric.series.single.values, [55.0, 62.0, 41.0]);
  });

  test('temperature sparkSamples falls back to aggregate w.temp when per-device empty', () {
    final temps = Temperatures()..setAll(const {'cpu0': 44.0});
    final srv = _tempState(temps);

    final window = MetricWindow.of(const [
      StatusHistorySample(timeMs: 1000, temp: 42),
      StatusHistorySample(timeMs: 2000, temp: 44),
    ]);

    final metrics = serverDetailMetrics(
      srv,
      window,
      deviceSeries: (_) => null,
    );
    final tempMetric = metrics.singleWhere((m) => m.kind == ServerMetricKind.temp);

    expect(tempMetric.sparkSamples, [42.0, 44.0]);
  });

  test('recordSample stores hottest sensor reading in aggregate temp history', () {
    final temps = Temperatures()..setAll(const {'ambient': 32.0, 'cpu_pkg': 67.0});
    final srv = _tempState(temps);

    srv.status.recordSample(timeMs: 1000);

    expect(srv.status.history.temp.toList(), [67.0]);
    expect(srv.status.history.tempsByDevice['ambient'], [32.0]);
    expect(srv.status.history.tempsByDevice['cpu_pkg'], [67.0]);
  });
}
