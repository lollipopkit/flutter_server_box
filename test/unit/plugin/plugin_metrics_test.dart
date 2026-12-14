import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/plugin/plugin_metrics.dart';
import 'package:server_box/core/plugin/plugin_service.dart';
import 'package:server_box/data/model/server/server.dart';
import 'package:server_box/data/model/server/status/conn.dart';
import 'package:server_box/data/model/server/status/cpu.dart';
import 'package:server_box/data/model/server/status/disk.dart';
import 'package:server_box/data/model/server/status/disk_smart.dart';
import 'package:server_box/data/model/server/status/gpu.dart';
import 'package:server_box/data/model/server/status/memory.dart';
import 'package:server_box/data/model/server/status/net_speed.dart';
import 'package:server_box/data/model/server/status/temp.dart';
import 'package:server_box/data/model/server/system.dart';
import 'package:server_box/src/rust/api/plugin.dart' as ffi;

final class _InMemoryMetricsBackend implements PluginMetricsBackend {
  final Map<String, int> revisions = {};
  final Map<String, List<ffi.PluginMetricSample>> lastPublished = {};
  final List<String> removedTargets = [];

  @override
  int publishCore(String targetId, List<ffi.PluginMetricSample> samples) {
    lastPublished[targetId] = samples;
    final next = (revisions[targetId] ?? 0) + 1;
    revisions[targetId] = next;
    return next;
  }

  @override
  List<ffi.PluginMetricSample> queryLatest(String targetId, String prefix) =>
      (lastPublished[targetId] ?? const [])
          .where((s) => s.key.startsWith(prefix))
          .toList();

  @override
  List<ffi.PluginSeriesPoint> querySeries(
    String targetId,
    String key, {
    List<(String, String)> labels = const [],
    int windowSecs = 0,
  }) => const [];

  @override
  int revision(String targetId) => revisions[targetId] ?? 0;

  @override
  void removeTarget(String targetId) {
    removedTargets.add(targetId);
    revisions.remove(targetId);
    lastPublished.remove(targetId);
  }
}

final class _StubInvokeFfiAdapter implements PluginFfiAdapter {
  final List<ffi.PluginInvokeRequest> requests = [];
  final List<String?> hookTargets = [];
  final void Function(ffi.PluginInvokeRequest)? onInvoke;
  final void Function(String? targetId)? onHook;

  _StubInvokeFfiAdapter({this.onInvoke, this.onHook});

  @override
  Future<String> invoke(
    ffi.PluginInvokeRequest req,
    FutureOr<ffi.PluginHostReply> Function(ffi.PluginHostCall) hostCall,
  ) async {
    requests.add(req);
    onInvoke?.call(req);
    return '{}';
  }

  @override
  Future<List<String>> dispatchHook(
    String hookName,
    String argsJson,
    FutureOr<ffi.PluginHostReply> Function(String pluginId, ffi.PluginHostCall)
    hostCall, {
    String? targetId,
  }) async {
    hookTargets.add(targetId);
    onHook?.call(targetId);
    return const ['acme.probe'];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

ServerStatus _sampleStatus() {
  final cpus = Cpus();
  cpus.update([
    SingleCpuCore('cpu', 100, 50, 0, 850, 0, 0, 0),
  ]);
  cpus.update([
    SingleCpuCore('cpu', 140, 70, 0, 890, 0, 0, 0),
  ]); // delta total = 100, idle = 40 -> 60%

  final net = NetSpeed();
  net.update([
    NetSpeedPart('eth0', BigInt.from(1000), BigInt.from(2000), 100),
  ]);
  net.update([
    NetSpeedPart('eth0', BigInt.from(3000), BigInt.from(5000), 102),
  ]); // dt = 2s -> rx 1000 B/s, tx 1500 B/s

  final temps = Temperatures()..setAll({'coretemp': 54.5});

  final status = ServerStatus(
    cpu: cpus,
    mem: const Memory(total: 1000, free: 200, avail: 400),
    swap: const Swap(total: 500, free: 300, cached: 50),
    disk: [
      Disk(
        path: '/dev/nvme0n1',
        mount: '',
        usedPercent: 0,
        used: BigInt.zero,
        size: BigInt.from(220),
        avail: BigInt.from(220),
        children: [
          Disk(
            path: '/dev/nvme0n1p2',
            mount: '/',
            usedPercent: 45,
            used: BigInt.from(100),
            size: BigInt.from(220),
            avail: BigInt.from(120),
          ),
          Disk(
            path: '/dev/nvme0n1p3',
            mount:
                '/var/lib/docker/overlay2/aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa/merged',
            usedPercent: 30,
            used: BigInt.from(30),
            size: BigInt.from(100),
            avail: BigInt.from(70),
          ),
          Disk(
            path: '/dev/nvme0n1p4',
            mount:
                '/var/lib/docker/overlay2/aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa/diff',
            usedPercent: 50,
            used: BigInt.from(50),
            size: BigInt.from(100),
            avail: BigInt.from(50),
          ),
        ],
      ),
    ],
    tcp: const Conn(maxConn: 0, fail: 0),
    netSpeed: net,
    temps: temps,
    system: SystemType.linux,
    diskIO: DiskIO(),
    diskSmart: const [
      DiskSmart(
        device: '/dev/nvme0n1',
        healthy: true,
        temperature: 38.0,
        smartAttributes: {},
      ),
    ],
    gpus: const [
      GpuItem(
        id: 'gpu0',
        vendor: 'nvidia',
        name: 'RTX',
        utilization: 72.0,
        temperature: 65,
      ),
    ],
  );
  status.loadAvg = const [1.2, 0.8, 0.5];
  status.cpuFreqMhz = 3600.0;
  status.diskUsage = DiskUsage(used: BigInt.from(100), size: BigInt.from(200));
  return status;
}

void main() {
  test('buildCoreServerMetricSamples normalizes KiB units and core keys', () {
    final samples = buildCoreServerMetricSamples(_sampleStatus(), tsMs: 123456);
    final byKey = <(String, String), ffi.PluginMetricSample>{
      for (final s in samples)
        (s.key, s.labels.map((e) => '${e.$1}=${e.$2}').join(',')): s,
    };

    expect(
      byKey[('core.cpu.total', '')]?.value,
      const ffi.PluginMetricValue.gauge(value: 60.0),
    );
    expect(
      byKey[('core.mem.used_bytes', '')]?.value,
      const ffi.PluginMetricValue.gauge(value: 600 * 1024.0),
    );
    expect(
      byKey[('core.mem.total_bytes', '')]?.value,
      const ffi.PluginMetricValue.gauge(value: 1000 * 1024.0),
    );
    expect(
      byKey[('core.mem.usage', '')]?.value,
      const ffi.PluginMetricValue.ratio(value: 0.6),
    );
    expect(
      byKey[('core.swap.used_bytes', '')]?.value,
      const ffi.PluginMetricValue.gauge(value: 200 * 1024.0),
    );
    expect(
      byKey[('core.disk.used_bytes', '')]?.value,
      const ffi.PluginMetricValue.gauge(value: 100 * 1024.0),
    );
    expect(
      byKey[('core.disk.usage', 'mount=/')]?.value,
      const ffi.PluginMetricValue.ratio(value: 0.45),
    );
    expect(
      byKey[('core.net.rx_bps', '')]?.value,
      const ffi.PluginMetricValue.gauge(value: 1000.0),
    );
    expect(
      byKey[('core.net.tx_bps', '')]?.value,
      const ffi.PluginMetricValue.gauge(value: 1500.0),
    );
    expect(
      byKey[('core.temp.cpu', '')]?.value,
      const ffi.PluginMetricValue.gauge(value: 54.5),
    );
    expect(
      byKey[('core.smart.health', 'dev=/dev/nvme0n1')]?.value,
      const ffi.PluginMetricValue.state(value: 'ok'),
    );
    expect(
      byKey[('core.smart.temp', 'dev=/dev/nvme0n1')]?.value,
      const ffi.PluginMetricValue.gauge(value: 38.0),
    );
    expect(
      byKey[('core.gpu.usage', 'gpu=gpu0')]?.value,
      const ffi.PluginMetricValue.gauge(value: 72.0),
    );
    expect(
      byKey[('core.load.1m', '')]?.value,
      const ffi.PluginMetricValue.gauge(value: 1.2),
    );
    // Distinct long mount paths sharing a >64-byte prefix remain distinct via hash suffix.
    final mountUsages = samples
        .where((s) => s.key == 'core.disk.usage' && s.labels.isNotEmpty)
        .toList();
    expect(mountUsages.length, 3);
    expect(
      mountUsages.map((s) => s.labels.single.$2).toSet().length,
      3,
    );
  });

  test('pluginMetricsRevisionProvider isolates updates per target', () {
    final backend = _InMemoryMetricsBackend();
    final container = ProviderContainer(
      overrides: [pluginMetricsBackendProvider.overrideWithValue(backend)],
    );
    addTearDown(container.dispose);

    var aNotifies = 0;
    var bNotifies = 0;
    container.listen(pluginMetricsRevisionProvider('srv-a'), (_, _) {
      aNotifies++;
    });
    container.listen(pluginMetricsRevisionProvider('srv-b'), (_, _) {
      bNotifies++;
    });

    final notifier = container.read(pluginMetricsRevisionsProvider.notifier);
    notifier.setRevision('srv-a', 1);
    expect(container.read(pluginMetricsRevisionProvider('srv-a')), 1);
    expect(container.read(pluginMetricsRevisionProvider('srv-b')), 0);
    expect(aNotifies, 1);
    expect(bNotifies, 0);

    notifier.removeTarget('srv-a');
    expect(backend.removedTargets, ['srv-a']);
    expect(container.read(pluginMetricsRevisionProvider('srv-a')), 0);
  });

  test('PluginService.invoke forwards targetId and syncs metric revision', () async {
    final backend = _InMemoryMetricsBackend();
    final ffiStub = _StubInvokeFfiAdapter(
      onInvoke: (req) {
        if (req.targetId case final target?) {
          backend.revisions[target] = 7;
        }
      },
    );
    final service = PluginService(ffiAdapter: ffiStub);
    final container = ProviderContainer(
      overrides: [pluginMetricsBackendProvider.overrideWithValue(backend)],
    );
    addTearDown(container.dispose);

    await service.invoke(
      container: container,
      pluginId: 'acme.probe',
      kind: ffi.PluginExportKind.api,
      method: 'ping',
      serverId: 'srv-42',
    );

    expect(ffiStub.requests.single.targetId, 'srv-42');
    expect(container.read(pluginMetricsRevisionProvider('srv-42')), 7);
  });

  test('PluginService.dispatchHook forwards targetId and syncs metric revision', () async {
    final backend = _InMemoryMetricsBackend();
    final ffiStub = _StubInvokeFfiAdapter(
      onHook: (target) {
        if (target != null) backend.revisions[target] = 11;
      },
    );
    final service = PluginService(ffiAdapter: ffiStub);
    final container = ProviderContainer(
      overrides: [pluginMetricsBackendProvider.overrideWithValue(backend)],
    );
    addTearDown(container.dispose);

    await service.dispatchHook(
      container: container,
      hookName: 'onServerStatus',
      serverId: 'srv-99',
    );

    expect(ffiStub.hookTargets, ['srv-99']);
    expect(container.read(pluginMetricsRevisionProvider('srv-99')), 11);
  });
}
