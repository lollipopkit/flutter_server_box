import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/plugin/plugin_metrics.dart';
import 'package:server_box/core/plugin/plugin_service.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/app/scripts/cmd_types.dart';
import 'package:server_box/data/model/server/server.dart';
import 'package:server_box/data/model/server/status/conn.dart';
import 'package:server_box/data/model/server/status/cpu.dart';
import 'package:server_box/data/model/server/status/disk.dart';
import 'package:server_box/data/model/server/status/memory.dart';
import 'package:server_box/data/model/server/status/net_speed.dart';
import 'package:server_box/data/model/server/status/temp.dart';
import 'package:server_box/data/model/server/system.dart';
import 'package:server_box/data/provider/plugin/plugins.dart';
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
    ffi.PluginHookEvent event,
    FutureOr<ffi.PluginHostReply> Function(String pluginId, ffi.PluginHostCall)
    hostCall, {
    String? targetId,
    List<String>? excludedPlugins,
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

  test('resolveCanonicalServerOs distinguishes macos, freebsd, linux, and windows', () {
    final macStatus = _sampleStatus()
      ..system = SystemType.bsd
      ..kernel = 'Darwin 24.3.0'
      ..more[StatusCmdType.sys] = 'macOS 15.3'
      ..more[StatusCmdType.uptime] = '2 days';
    expect(resolveCanonicalServerOs(macStatus), 'macos');
    final macSamples = buildCoreServerMetricSamples(
      macStatus,
      serverName: 'studio',
      tsMs: 1,
    );
    final byKey = {for (final s in macSamples) s.key: s.value};
    expect(byKey['core.host.name'], const ffi.PluginMetricValue.text(value: 'studio'));
    expect(byKey['core.host.os'], const ffi.PluginMetricValue.text(value: 'macos'));
    expect(byKey['core.host.sys'], const ffi.PluginMetricValue.text(value: 'macOS 15.3'));
    expect(byKey['core.host.kernel'], const ffi.PluginMetricValue.text(value: 'Darwin 24.3.0'));
    expect(byKey['core.host.uptime'], const ffi.PluginMetricValue.text(value: '2 days'));
    expect(byKey['core.host.online'], const ffi.PluginMetricValue.state(value: 'online'));

    final bsdStatus = _sampleStatus()
      ..system = SystemType.bsd
      ..kernel = 'FreeBSD 14.2-RELEASE';
    expect(resolveCanonicalServerOs(bsdStatus), 'freebsd');

    final winStatus = _sampleStatus()..system = SystemType.windows;
    expect(resolveCanonicalServerOs(winStatus), 'windows');

    // Overlong UTF-8 host name is safely bounded to <= 256 UTF-8 bytes.
    final longName = '主' * 120; // 360 UTF-8 bytes
    final boundedSamples = buildCoreServerMetricSamples(
      winStatus,
      serverName: longName,
      tsMs: 2,
    );
    final nameVal = boundedSamples
        .firstWhere((s) => s.key == 'core.host.name')
        .value as ffi.PluginMetricValue_Text;
    expect(nameVal.value.length, lessThan(longName.length));
    expect(nameVal.value.codeUnits.length, greaterThan(0));
  });

  test('publishCoreServerMetrics publishes offline-only state when status has error', () {
    final backend = _InMemoryMetricsBackend();
    final container = ProviderContainer(
      overrides: [pluginMetricsBackendProvider.overrideWithValue(backend)],
    );
    addTearDown(container.dispose);

    final errStatus = _sampleStatus()
      ..err = SSHErr(type: SSHErrType.connect, message: 'down');
    final reader = Provider<void>((ref) {
      publishCoreServerMetrics(ref, 'srv-off', errStatus, serverName: 'alpha');
    });
    container.read(reader);

    final published = backend.lastPublished['srv-off'];
    expect(published, isNotNull);
    expect(published, hasLength(1));
    expect(published!.single.key, 'core.host.online');
    expect(
      published.single.value,
      const ffi.PluginMetricValue.state(value: 'offline'),
    );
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
      event: const ffi.PluginHookEvent.serverStatus(
        serverId: 'srv-99',
        transport: 'ssh',
      ),
      serverId: 'srv-99',
    );

    expect(ffiStub.hookTargets, ['srv-99']);
    expect(container.read(pluginMetricsRevisionProvider('srv-99')), 11);
  });

  test('PluginInfoX cardSlot parsing and effectiveCardPlacement overrides', () {
    ffi.PluginInfo mk(String id, {String? cardSlot}) => ffi.PluginInfo(
      id: id,
      version: '1.0.0',
      title: id,
      description: '',
      glyph: 'layers',
      tone: 'ok',
      cardSlot: cardSlot,
      permissions: const [],
      approvedPermissions: const [],
      pendingPermissions: const [],
      os: const [],
      enabled: true,
      isDev: false,
      generation: BigInt.one,
      wasmDigest: 'digest',
      hasNativeUi: true,
      hasServerCard: true,
      hasProbes: false,
      hasHooks: false,
      subscribedHooks: const [],
      hasWebUi: false,
      methods: const [],
      sourcePath: '/tmp/$id.fsba',
    );

    final sys = mk('serverbox.services', cardSlot: 'system');
    final standalone = mk('acme.custom', cardSlot: 'card');
    final none = mk('acme.legacy');

    expect(sys.declaredHostSlot, PluginHostSlot.system);
    expect(standalone.declaredHostSlot, isNull);
    expect(none.declaredHostSlot, isNull);

    // Defaults follow manifest cardSlot.
    expect(sys.effectiveCardPlacement(const {}), PluginCardPlacement.inline);
    expect(standalone.effectiveCardPlacement(const {}), PluginCardPlacement.card);
    expect(none.effectiveCardPlacement(const {}), PluginCardPlacement.card);

    // User overrides take precedence, except `inline` degrades to `card` when no host slot is declared.
    expect(
      sys.effectiveCardPlacement(const {'serverbox.services': 'card'}),
      PluginCardPlacement.card,
    );
    expect(
      sys.effectiveCardPlacement(const {'serverbox.services': 'hidden'}),
      PluginCardPlacement.hidden,
    );
    expect(
      standalone.effectiveCardPlacement(const {'acme.custom': 'inline'}),
      PluginCardPlacement.card,
    );
    expect(
      none.effectiveCardPlacement(const {'acme.legacy': 'hidden'}),
      PluginCardPlacement.hidden,
    );

    final container = ProviderContainer();
    addTearDown(container.dispose);
    final notifier = container.read(pluginCardPlacementsProvider.notifier);
    notifier.setPlacement('serverbox.services', PluginCardPlacement.card);
    expect(
      container.read(pluginCardPlacementsProvider),
      const {'serverbox.services': 'card'},
    );
    notifier.setPlacement('serverbox.services', null);
    expect(container.read(pluginCardPlacementsProvider), isEmpty);
  });

  test(
    'PluginMetricsRevisionsNotifier isolates core ticks and detects plugin gaps',
    () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      var allWakeups = 0;
      var pluginWakeups = 0;
      container.listen(
        pluginMetricsRevisionProvider('srv-iso'),
        (_, _) => allWakeups++,
      );
      container.listen(
        pluginOnlyMetricsRevisionProvider('srv-iso'),
        (_, _) => pluginWakeups++,
      );

      final notifier = container.read(pluginMetricsRevisionsProvider.notifier);

      // Sequential core ticks (+1) wake full subscribers but not plugin-only ones.
      notifier.recordCoreRevision('srv-iso', 1);
      expect(container.read(pluginMetricsRevisionProvider('srv-iso')), 1);
      expect(container.read(pluginOnlyMetricsRevisionProvider('srv-iso')), 0);
      notifier.recordCoreRevision('srv-iso', 2);
      expect(container.read(pluginMetricsRevisionProvider('srv-iso')), 2);
      expect(container.read(pluginOnlyMetricsRevisionProvider('srv-iso')), 0);
      expect(allWakeups, 2);
      expect(pluginWakeups, 0);

      // A gap (> +1) means a concurrent Rust plugin publish/revocation occurred.
      notifier.recordCoreRevision('srv-iso', 4);
      expect(container.read(pluginMetricsRevisionProvider('srv-iso')), 4);
      expect(container.read(pluginOnlyMetricsRevisionProvider('srv-iso')), 4);
      expect(allWakeups, 3);
      expect(pluginWakeups, 1);

      // Explicit plugin publish wakes both; stale older revisions never regress.
      notifier.setRevision('srv-iso', 5);
      expect(container.read(pluginMetricsRevisionProvider('srv-iso')), 5);
      expect(container.read(pluginOnlyMetricsRevisionProvider('srv-iso')), 5);
      notifier.setRevision('srv-iso', 3);
      expect(container.read(pluginMetricsRevisionProvider('srv-iso')), 5);
      expect(container.read(pluginOnlyMetricsRevisionProvider('srv-iso')), 5);
      expect(allWakeups, 4);
      expect(pluginWakeups, 2);
    },
  );
}
