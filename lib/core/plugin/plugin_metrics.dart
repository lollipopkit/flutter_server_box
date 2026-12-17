import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';
import 'package:server_box/data/model/app/scripts/cmd_types.dart';
import 'package:server_box/data/model/server/server.dart';
import 'package:server_box/data/model/server/status/disk.dart';
import 'package:server_box/data/model/server/system.dart';
import 'package:server_box/src/rust/api/plugin.dart' as ffi;
import 'package:server_box/src/rust/frb_generated.dart' show RustLib;

final _log = Logger('PluginMetrics');

const _kMaxLabelBytes = 64;
const _kMaxTextBytes = 256;
const _kMaxPerCategory = 32;
final _kMaxU64 = (BigInt.one << 64) - BigInt.one;

/// Abstraction over the synchronous Rust `MetricStore` FFI bridge so unit
/// tests can inject an in-memory implementation without loading native libs.
abstract interface class PluginMetricsBackend {
  int publishCore(String targetId, List<ffi.PluginMetricSample> samples);

  List<ffi.PluginMetricSample> queryLatest(String targetId, String prefix);

  List<ffi.PluginSeriesPoint> querySeries(
    String targetId,
    String key, {
    List<(String, String)> labels = const [],
    int windowSecs = 0,
  });

  int revision(String targetId);

  void removeTarget(String targetId);
}

final class _FfiPluginMetricsBackend implements PluginMetricsBackend {
  const _FfiPluginMetricsBackend();

  @override
  int publishCore(String targetId, List<ffi.PluginMetricSample> samples) {
    if (!RustLib.instance.initialized) return 0;
    return ffi
        .pluginMetricsPublishCore(targetId: targetId, samples: samples)
        .toInt();
  }

  @override
  List<ffi.PluginMetricSample> queryLatest(String targetId, String prefix) {
    if (!RustLib.instance.initialized) return const [];
    return ffi.pluginMetricsQueryLatest(targetId: targetId, prefix: prefix);
  }

  @override
  List<ffi.PluginSeriesPoint> querySeries(
    String targetId,
    String key, {
    List<(String, String)> labels = const [],
    int windowSecs = 0,
  }) {
    if (!RustLib.instance.initialized) return const [];
    return ffi.pluginMetricsQuerySeries(
      targetId: targetId,
      key: key,
      labels: labels,
      windowSecs: windowSecs,
    );
  }

  @override
  int revision(String targetId) {
    if (!RustLib.instance.initialized) return 0;
    return ffi.pluginMetricsRevision(targetId: targetId).toInt();
  }

  @override
  void removeTarget(String targetId) {
    if (!RustLib.instance.initialized) return;
    ffi.pluginMetricsRemoveTarget(targetId: targetId);
  }
}

final pluginMetricsBackendProvider = Provider<PluginMetricsBackend>(
  (ref) => const _FfiPluginMetricsBackend(),
);

/// Tracks the latest monotonic metric revision per target server ID so chart
/// widgets can subscribe narrowly to one server without polling.
final class PluginMetricsRevisionsNotifier extends Notifier<Map<String, int>> {
  @override
  Map<String, int> build() => const {};

  void setRevision(String targetId, int revision) {
    if (targetId.isEmpty || state[targetId] == revision) return;
    state = {...state, targetId: revision};
  }

  void syncFromBackend(String targetId) {
    if (targetId.isEmpty) return;
    final rev = ref.read(pluginMetricsBackendProvider).revision(targetId);
    setRevision(targetId, rev);
  }

  /// Re-reads monotonic revisions for every tracked target so plugin disable,
  /// removal, or permission revocation propagates to offline/paused views.
  void syncAllFromBackend() {
    if (state.isEmpty) return;
    final backend = ref.read(pluginMetricsBackendProvider);
    Map<String, int>? updated;
    for (final entry in state.entries) {
      final rev = backend.revision(entry.key);
      if (rev != entry.value) {
        updated ??= Map<String, int>.from(state);
        updated[entry.key] = rev;
      }
    }
    if (updated != null) {
      state = updated;
    }
  }

  void removeTarget(String targetId) {
    if (targetId.isEmpty) return;
    ref.read(pluginMetricsBackendProvider).removeTarget(targetId);
    if (!state.containsKey(targetId)) return;
    final next = Map<String, int>.from(state)..remove(targetId);
    state = next;
  }
}

final pluginMetricsRevisionsProvider =
    NotifierProvider<PluginMetricsRevisionsNotifier, Map<String, int>>(
      PluginMetricsRevisionsNotifier.new,
    );

/// Monotonic revision counter for [targetId]'s metrics in the shared Rust
/// `MetricStore`. Watch this from chart widgets and read series synchronously
/// via [PluginMetricsBackend.querySeries].
final pluginMetricsRevisionProvider = Provider.family<int, String>(
  (ref, targetId) =>
      ref.watch(pluginMetricsRevisionsProvider.select((m) => m[targetId] ?? 0)),
);

String _truncateLabel(String value) {
  final encoded = utf8.encode(value);
  if (encoded.length <= _kMaxLabelBytes) return value;
  // Deterministic 32-bit FNV-1a suffix (`~xxxxxxxx`, 9 bytes) matching Monitor
  // so distinct long paths sharing a 64-byte prefix remain distinguishable.
  var hash = 0x811c9dc5;
  for (final b in encoded) {
    hash ^= b;
    hash = (hash * 0x01000193) & 0xffffffff;
  }
  final suffix = '~${hash.toRadixString(16).padLeft(8, '0')}';
  var end = _kMaxLabelBytes - suffix.length;
  while (end > 0 && (encoded[end] & 0xC0) == 0x80) {
    end--;
  }
  return '${utf8.decode(encoded.sublist(0, end), allowMalformed: false)}$suffix';
}

Iterable<Disk> _flattenDisks(List<Disk> disks) sync* {
  for (final disk in disks) {
    yield disk;
    if (disk.children.isNotEmpty) {
      yield* _flattenDisks(disk.children);
    }
  }
}

String _truncateUtf8Bytes(String value, int maxBytes) {
  final encoded = utf8.encode(value);
  if (encoded.length <= maxBytes) return value;
  var end = maxBytes;
  while (end > 0 && (encoded[end] & 0xC0) == 0x80) {
    end--;
  }
  return utf8.decode(encoded.sublist(0, end), allowMalformed: false);
}

/// Resolves a canonical OS identifier (`linux`, `macos`, `freebsd`, `windows`,
/// or `bsd`) matching Monitor's `std::env::consts::OS` and `TargetOs::from_str_lossy`.
/// [resolveCanonicalServerOs] once a status has actually reported the OS
/// (or for the local device); null while unknown so plugin OS filters stay
/// permissive instead of matching the default [SystemType].
String? knownServerOs(ServerStatus status, {bool isLocal = false}) {
  if (!isLocal &&
      status.system != SystemType.windows &&
      status.more.isEmpty &&
      status.kernel == null) {
    return null;
  }
  return resolveCanonicalServerOs(status, isLocal: isLocal);
}

String resolveCanonicalServerOs(ServerStatus status, {bool isLocal = false}) {
  if (isLocal) {
    return switch (Platform.operatingSystem) {
      'macos' => 'macos',
      'linux' => 'linux',
      'windows' => 'windows',
      'freebsd' => 'freebsd',
      final other => other,
    };
  }
  return switch (status.system) {
    SystemType.linux => 'linux',
    SystemType.windows => 'windows',
    SystemType.bsd => () {
      final sys = (status.more[StatusCmdType.sys] ?? '').toLowerCase();
      final kernel = (status.kernel ?? '').toLowerCase();
      if (sys.contains('darwin') ||
          sys.contains('macos') ||
          sys.contains('mac os') ||
          kernel.contains('darwin')) {
        return 'macos';
      }
      if (sys.contains('freebsd') || kernel.contains('freebsd')) {
        return 'freebsd';
      }
      return 'bsd';
    }(),
  };
}

/// Converts a [ServerStatus] snapshot into normalized `core.*` metric samples
/// matching ServerBox Monitor's schema and units.
List<ffi.PluginMetricSample> buildCoreServerMetricSamples(
  ServerStatus status, {
  int? tsMs,
  String? serverName,
  bool isLocal = false,
}) {
  final timestamp = BigInt.from(
    tsMs ?? DateTime.now().millisecondsSinceEpoch,
  );
  final samples = <ffi.PluginMetricSample>[];

  void addText(String key, String value) {
    if (value.isEmpty) return;
    final bounded = _truncateUtf8Bytes(value, _kMaxTextBytes);
    if (bounded.isEmpty) return;
    samples.add(
      ffi.PluginMetricSample(
        key: key,
        labels: const [],
        value: ffi.PluginMetricValue.text(value: bounded),
        tsMs: timestamp,
      ),
    );
  }

  void addState(String key, String value) {
    if (value.isEmpty) return;
    samples.add(
      ffi.PluginMetricSample(
        key: key,
        labels: const [],
        value: ffi.PluginMetricValue.state(value: value),
        tsMs: timestamp,
      ),
    );
  }

  if (serverName != null && serverName.isNotEmpty) {
    addText('core.host.name', serverName);
  }
  addText('core.host.os', resolveCanonicalServerOs(status, isLocal: isLocal));
  if (status.more[StatusCmdType.sys] case final sys? when sys.isNotEmpty) {
    addText('core.host.sys', sys);
  }
  if (status.kernel case final k? when k.isNotEmpty) {
    addText('core.host.kernel', k);
  }
  if (status.more[StatusCmdType.uptime] case final up? when up.isNotEmpty) {
    addText('core.host.uptime', up);
  }
  addState('core.host.online', status.err == null ? 'online' : 'offline');

  void addGauge(
    String key,
    double value, {
    List<(String, String)> labels = const [],
    String? unit,
  }) {
    if (!value.isFinite) return;
    samples.add(
      ffi.PluginMetricSample(
        key: key,
        labels: labels,
        value: ffi.PluginMetricValue.gauge(value: value),
        tsMs: timestamp,
        unit: unit,
      ),
    );
  }

  void addRatio(
    String key,
    double ratio, {
    List<(String, String)> labels = const [],
  }) {
    if (!ratio.isFinite) return;
    samples.add(
      ffi.PluginMetricSample(
        key: key,
        labels: labels,
        value: ffi.PluginMetricValue.ratio(value: ratio.clamp(0.0, 1.0)),
        tsMs: timestamp,
      ),
    );
  }

  void addCounter(
    String key,
    BigInt value, {
    List<(String, String)> labels = const [],
    String? unit,
  }) {
    if (value < BigInt.zero || value > _kMaxU64) return;
    samples.add(
      ffi.PluginMetricSample(
        key: key,
        labels: labels,
        value: ffi.PluginMetricValue.counter(value: value),
        tsMs: timestamp,
        unit: unit,
      ),
    );
  }

  final cpuPct = status.cpu.usedPercent();
  if (cpuPct != null) {
    addGauge('core.cpu.total', cpuPct, unit: '%');
  }
  if (status.cpuFreqMhz case final freq?) {
    addGauge('core.cpu.freq_mhz', freq, unit: 'MHz');
  }
  if (status.loadAvg case final load? when load.length >= 3) {
    addGauge('core.load.1m', load[0]);
    addGauge('core.load.5m', load[1]);
    addGauge('core.load.15m', load[2]);
  }

  if (status.mem.total > 0) {
    final memUsedKib = status.mem.used.clamp(0, status.mem.total);
    addGauge('core.mem.used_bytes', memUsedKib * 1024.0, unit: 'B');
    addGauge('core.mem.total_bytes', status.mem.total * 1024.0, unit: 'B');
    if (status.mem.usedPercent case final ratio?) {
      addRatio('core.mem.usage', ratio);
    }
  }

  if (status.swap.total > 0) {
    final swapUsedKib = (status.swap.total - status.swap.free).clamp(
      0,
      status.swap.total,
    );
    addGauge('core.swap.used_bytes', swapUsedKib * 1024.0, unit: 'B');
    addGauge('core.swap.total_bytes', status.swap.total * 1024.0, unit: 'B');
    addRatio('core.swap.usage', status.swap.usedPercent);
  }

  if (status.diskUsage case final usage? when usage.size > BigInt.zero) {
    addGauge(
      'core.disk.used_bytes',
      usage.used.toDouble() * 1024.0,
      unit: 'B',
    );
    addGauge(
      'core.disk.total_bytes',
      usage.size.toDouble() * 1024.0,
      unit: 'B',
    );
    addRatio('core.disk.usage', usage.usedPercent / 100.0);
  }

  if (status.netSpeed.sizeInBytesOf() case final rxBytes?) {
    addCounter('core.net.rx_bytes', rxBytes, unit: 'B');
  }
  if (status.netSpeed.sizeOutBytesOf() case final txBytes?) {
    addCounter('core.net.tx_bytes', txBytes, unit: 'B');
  }
  if (status.netSpeed.speedInBytesOf() case final rxBps?) {
    addGauge('core.net.rx_bps', rxBps, unit: 'B/s');
  }
  if (status.netSpeed.speedOutBytesOf() case final txBps?) {
    addGauge('core.net.tx_bps', txBps, unit: 'B/s');
  }

  if (status.temps.first case final temp?) {
    addGauge('core.temp.cpu', temp, unit: 'C');
  }

  final seenMounts = <String>{};
  for (final disk in _flattenDisks(status.disk)) {
    if (seenMounts.length >= _kMaxPerCategory) break;
    if (disk.mount.isEmpty) continue;
    final mount = _truncateLabel(disk.mount);
    if (!seenMounts.add(mount)) continue;
    final labels = [('mount', mount)];
    addRatio('core.disk.usage', disk.usedPercent / 100.0, labels: labels);
    addGauge(
      'core.disk.used_bytes',
      disk.used.toDouble() * 1024.0,
      labels: labels,
      unit: 'B',
    );
  }

  final seenIo = <String>{};
  for (final dev in status.diskIO.devices) {
    if (seenIo.length >= _kMaxPerCategory) break;
    if (dev.isEmpty) continue;
    final (read, write) = status.diskIO.speedBytes(dev);
    if (read == null && write == null) continue;
    final devLabel = _truncateLabel(dev);
    if (!seenIo.add(devLabel)) continue;
    final labels = [('dev', devLabel)];
    if (read != null) {
      addGauge('core.disk.read_bps', read, labels: labels, unit: 'B/s');
    }
    if (write != null) {
      addGauge('core.disk.write_bps', write, labels: labels, unit: 'B/s');
    }
  }

  return samples;
}

/// Bridges a [ServerStatus] reading into the shared Rust `MetricStore` and
/// bumps [pluginMetricsRevisionProvider] for [serverId].
///
/// Errored readings publish only `core.host.online = "offline"` so subscribers
/// observe the offline transition without recording stale numeric samples.
void publishCoreServerMetrics(
  Ref ref,
  String serverId,
  ServerStatus status, {
  String? serverName,
  bool isLocal = false,
}) {
  if (serverId.isEmpty) return;
  final List<ffi.PluginMetricSample> samples;
  if (status.err != null) {
    samples = [
      ffi.PluginMetricSample(
        key: 'core.host.online',
        labels: const [],
        value: const ffi.PluginMetricValue.state(value: 'offline'),
        tsMs: BigInt.from(DateTime.now().millisecondsSinceEpoch),
      ),
    ];
  } else {
    samples = buildCoreServerMetricSamples(
      status,
      serverName: serverName,
      isLocal: isLocal,
    );
  }
  if (samples.isEmpty) return;
  try {
    final rev = ref
        .read(pluginMetricsBackendProvider)
        .publishCore(serverId, samples);
    if (rev > 0) {
      ref
          .read(pluginMetricsRevisionsProvider.notifier)
          .setRevision(serverId, rev);
    }
  } catch (e, s) {
    _log.warning('Failed to publish core metrics for $serverId: $e', e, s);
  }
}
