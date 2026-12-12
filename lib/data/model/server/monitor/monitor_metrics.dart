import 'package:json_annotation/json_annotation.dart';
import 'package:server_box/data/model/server/block_device.dart';
import 'package:server_box/data/model/server/status/swap_area.dart';

part 'monitor_metrics.g.dart';

/// Dart mirror of monitor's `SystemMetrics` (`monitor/src/monitoring/monitoring.rs`),
/// the JSON shape returned by `GET /api/v1/metrics`. Field names follow the
/// Rust struct's snake_case via [FieldRename.snake].
///
/// This is NOT 1:1 with the app's own `ServerStatus` (which mirrors
/// `sbm_parser::ServerStatus`, the raw SSH+shell-parsed shape) — see
/// `monitor_metrics_mapper.dart` for how the two are reconciled.
@JsonSerializable(fieldRename: FieldRename.snake)
class MonitorMetrics {
  final String timestamp;

  /// When the agent last ran its slower extended cycle.
  ///
  /// Null on agents predating the field. Optional for the reason the whole of
  /// this class is tolerant: the app and the agent are updated separately, and
  /// a required field on a newly added key made every response from an older
  /// agent fail to decode — losing the metrics that *were* there, before the
  /// mapper's per-section tolerance could keep any of them.
  final String? extendedUpdatedAt;
  final String serverName;
  final double cpuUsage;

  /// Per-core readings, preferred over [cpuUsage] where the agent sends them.
  ///
  /// Empty on agents predating the field, where [cpuUsage] is the whole of
  /// what is reported.
  final List<MonitorCpuCoreTime> cpuCores;
  final MonitorMemoryMetrics memory;
  final MonitorSwapMetrics swap;

  /// Empty on agents predating the field, and on Bsd/Windows agents.
  final List<SwapArea> swapAreas;
  final MonitorDiskMetrics disk;
  final MonitorNetworkMetrics network;
  final double? temperature;

  /// Every sensor the agent could read. Empty on agents predating the
  /// field, where [temperature] is the only reading available.
  final List<MonitorTempReading> temps;
  final String? sys;

  /// `/etc/os-release`'s `ID=` on the agent's own machine, which is what picks
  /// the distribution's mark. Null on Bsd/Windows agents, which have no such
  /// file, and on agents predating the field — where [sys] is all there is.
  final String? osId;

  /// `/etc/os-release`'s `ID_LIKE=`, closest base first. See [osId].
  final List<String> osIdLike;
  final String? cpuBrand;
  final List<MonitorGpuMetrics> gpus;
  final List<MonitorDiskDetail> diskDetails;

  /// Empty on agents predating the field, and on Bsd/Windows agents.
  final List<BlockDevice> blockDevices;
  final List<MonitorIfaceMetrics> ifaces;
  final String? uptime;
  final MonitorConn? conn;
  final List<MonitorDiskIoPiece> diskio;
  final List<MonitorBattery> batteries;
  final List<MonitorSensorItem> sensors;
  final List<MonitorSmartSummary> diskSmart;
  final bool diskSmartNoPerm;

  /// Output of the user's custom commands, in the order they run in. Empty on
  /// agents predating the field, and on any cycle before the first extended
  /// one — the same cadence as [sensors] and [diskSmart].
  final List<MonitorCustomCmd> customCmds;

  /// The machine's own interface addresses, as the agent read them.
  ///
  /// Empty on agents predating the field, and that is indistinguishable from a
  /// machine with no addresses to report — which is why the app leaves what it
  /// already knew alone rather than clearing it. Extended cadence, like
  /// [sensors] and [diskSmart].
  final List<String> ips;

  /// 1m / 5m / 15m load averages. Absent on agents predating this field.
  final List<double>? loadAvg;

  /// Average CPU clock frequency in MHz. Absent on agents predating this field.
  final double? cpuFreqMhz;

  /// Kernel release string (e.g. `6.8.0-51-generic`).
  final String? kernel;

  /// Hardware architecture (e.g. `x86_64`, `aarch64`).
  final String? arch;

  /// Top CPU-consuming processes (up to 5). Null on agents predating this field.
  final List<MonitorTopProcess>? topProcs;

  /// TCP socket counts grouped by state: `[["ESTAB", 248], ...]`. Null on
  /// agents predating this field.
  final List<List<dynamic>>? tcpStates;

  /// Interface name → primary IP/CIDR pairs: `[["eth0", "10.0.0.2/24"], ...]`.
  /// Null on agents predating this field.
  final List<List<String>>? ifaceAddrs;

  /// Interface name → physical link speed in Mbps: `[["eth0", 2500], ...]`.
  /// Null on agents predating this field.
  final List<List<dynamic>>? ifaceSpeeds;

  const MonitorMetrics({
    required this.timestamp,
    this.extendedUpdatedAt,
    this.ips = const [],
    this.loadAvg,
    this.cpuFreqMhz,
    this.kernel,
    this.arch,
    this.topProcs,
    this.tcpStates,
    this.ifaceAddrs,
    this.ifaceSpeeds,
    required this.serverName,
    required this.cpuUsage,
    this.cpuCores = const [],
    required this.memory,
    required this.swap,
    this.swapAreas = const [],
    required this.disk,
    required this.network,
    this.temperature,
    this.temps = const [],
    this.sys,
    this.osId,
    this.osIdLike = const [],
    this.cpuBrand,
    this.gpus = const [],
    this.diskDetails = const [],
    this.blockDevices = const [],
    this.ifaces = const [],
    this.uptime,
    this.conn,
    this.diskio = const [],
    this.batteries = const [],
    this.sensors = const [],
    this.diskSmart = const [],
    this.diskSmartNoPerm = false,
    this.customCmds = const [],
  });

  factory MonitorMetrics.fromJson(Map<String, dynamic> json) =>
      _$MonitorMetricsFromJson(json);

  Map<String, dynamic> toJson() => _$MonitorMetricsToJson(this);
}

@JsonSerializable(fieldRename: FieldRename.snake)
class MonitorCpuCoreTime {
  final int used;
  final int total;

  /// Usage over monitor's own sampling window, 0.0–100.0. Resolved agent-side
  /// (`adapt_cpu`), because what [used]/[total] mean depends on the platform
  /// the agent runs on: cumulative `/proc/stat` ticks on Linux, but a
  /// constant-scale one-shot percentage on Bsd/Windows/macOS. Deriving usage
  /// from the raw pair on this side would be wrong for one of the two.
  ///
  /// `null` on the agent's very first Linux cycle, before it has a baseline,
  /// and on monitor builds predating the field.
  final double? usagePercent;

  const MonitorCpuCoreTime({
    required this.used,
    required this.total,
    this.usagePercent,
  });

  factory MonitorCpuCoreTime.fromJson(Map<String, dynamic> json) =>
      _$MonitorCpuCoreTimeFromJson(json);

  Map<String, dynamic> toJson() => _$MonitorCpuCoreTimeToJson(this);
}

@JsonSerializable(fieldRename: FieldRename.snake)
class MonitorTempReading {
  final String device;

  /// Celsius
  final double value;

  const MonitorTempReading({required this.device, required this.value});

  factory MonitorTempReading.fromJson(Map<String, dynamic> json) =>
      _$MonitorTempReadingFromJson(json);

  Map<String, dynamic> toJson() => _$MonitorTempReadingToJson(this);
}

/// One custom command and what it printed on the agent's last extended cycle.
@JsonSerializable(fieldRename: FieldRename.snake)
class MonitorCustomCmd {
  final String name;
  final String output;

  const MonitorCustomCmd({required this.name, required this.output});

  factory MonitorCustomCmd.fromJson(Map<String, dynamic> json) =>
      _$MonitorCustomCmdFromJson(json);

  Map<String, dynamic> toJson() => _$MonitorCustomCmdToJson(this);
}

@JsonSerializable(fieldRename: FieldRename.snake)
class MonitorMemoryMetrics {
  final int total;
  final int used;
  final int free;
  final double usagePercent;

  const MonitorMemoryMetrics({
    required this.total,
    required this.used,
    required this.free,
    required this.usagePercent,
  });

  factory MonitorMemoryMetrics.fromJson(Map<String, dynamic> json) =>
      _$MonitorMemoryMetricsFromJson(json);

  Map<String, dynamic> toJson() => _$MonitorMemoryMetricsToJson(this);
}

@JsonSerializable(fieldRename: FieldRename.snake)
class MonitorSwapMetrics {
  final int total;
  final int used;
  final double usagePercent;

  const MonitorSwapMetrics({
    required this.total,
    required this.used,
    required this.usagePercent,
  });

  factory MonitorSwapMetrics.fromJson(Map<String, dynamic> json) =>
      _$MonitorSwapMetricsFromJson(json);

  Map<String, dynamic> toJson() => _$MonitorSwapMetricsToJson(this);
}

@JsonSerializable(fieldRename: FieldRename.snake)
class MonitorDiskMetrics {
  final int total;
  final int used;
  final int free;
  final double usagePercent;

  const MonitorDiskMetrics({
    required this.total,
    required this.used,
    required this.free,
    required this.usagePercent,
  });

  factory MonitorDiskMetrics.fromJson(Map<String, dynamic> json) =>
      _$MonitorDiskMetricsFromJson(json);

  Map<String, dynamic> toJson() => _$MonitorDiskMetricsToJson(this);
}

@JsonSerializable(fieldRename: FieldRename.snake)
class MonitorNetworkMetrics {
  final int rxBytes;
  final int txBytes;

  const MonitorNetworkMetrics({required this.rxBytes, required this.txBytes});

  factory MonitorNetworkMetrics.fromJson(Map<String, dynamic> json) =>
      _$MonitorNetworkMetricsFromJson(json);

  Map<String, dynamic> toJson() => _$MonitorNetworkMetricsToJson(this);
}

@JsonSerializable(fieldRename: FieldRename.snake)
class MonitorGpuMetrics {
  final String? id;
  final String name;
  final double? usagePercent;
  final int? temperature;
  final String? power;
  final int? memoryUsed;
  final int? memoryTotal;
  final String? memoryUnit;
  final int? fanSpeed;
  final int? clockSpeed;

  /// Lower-case vendor (`nvidia`, `amd` or `intel`).
  ///
  /// Null on agents predating the field; [resolvedVendor] falls back to the
  /// device name for those responses.
  final String? vendor;

  /// What holds the card's memory. Empty on agents predating the field and
  /// for drivers that list none.
  @JsonKey(defaultValue: <MonitorGpuProcess>[])
  final List<MonitorGpuProcess> processes;

  const MonitorGpuMetrics({
    this.id,
    required this.name,
    this.usagePercent,
    this.temperature,
    this.power,
    this.memoryUsed,
    this.memoryTotal,
    this.memoryUnit,
    this.fanSpeed,
    this.clockSpeed,
    this.vendor,
    this.processes = const [],
  });

  /// The name is the fallback for an agent that sends no [vendor]: `amd-smi`
  /// and `rocm-smi` name their cards "AMD ..." or "Radeon ...", while Intel
  /// devices conventionally include "Intel". Anything else is the legacy
  /// NVIDIA case.
  String get resolvedVendor {
    final v = vendor;
    if (v != null && v.isNotEmpty) return v.toLowerCase();
    final n = name.toLowerCase();
    if (n.contains('amd') || n.contains('radeon')) return 'amd';
    if (n.contains('intel')) return 'intel';
    return 'nvidia';
  }

  factory MonitorGpuMetrics.fromJson(Map<String, dynamic> json) =>
      _$MonitorGpuMetricsFromJson(json);

  Map<String, dynamic> toJson() => _$MonitorGpuMetricsToJson(this);
}

@JsonSerializable(fieldRename: FieldRename.snake)
class MonitorGpuProcess {
  final int pid;
  final String name;

  /// MiB; 0 where the driver does not report it (WDDM, WSL).
  final int memory;

  const MonitorGpuProcess({
    required this.pid,
    required this.name,
    required this.memory,
  });

  factory MonitorGpuProcess.fromJson(Map<String, dynamic> json) =>
      _$MonitorGpuProcessFromJson(json);

  Map<String, dynamic> toJson() => _$MonitorGpuProcessToJson(this);
}

@JsonSerializable(fieldRename: FieldRename.snake)
class MonitorDiskDetail {
  final String path;
  final String mount;
  final String? fsType;
  final int used;
  final int total;
  final double usagePercent;

  const MonitorDiskDetail({
    required this.path,
    required this.mount,
    this.fsType,
    required this.used,
    required this.total,
    required this.usagePercent,
  });

  factory MonitorDiskDetail.fromJson(Map<String, dynamic> json) =>
      _$MonitorDiskDetailFromJson(json);

  Map<String, dynamic> toJson() => _$MonitorDiskDetailToJson(this);
}

@JsonSerializable(fieldRename: FieldRename.snake)
class MonitorIfaceMetrics {
  final String name;
  final int rxBytes;
  final int txBytes;

  const MonitorIfaceMetrics({
    required this.name,
    required this.rxBytes,
    required this.txBytes,
  });

  factory MonitorIfaceMetrics.fromJson(Map<String, dynamic> json) =>
      _$MonitorIfaceMetricsFromJson(json);

  Map<String, dynamic> toJson() => _$MonitorIfaceMetricsToJson(this);
}

@JsonSerializable(fieldRename: FieldRename.snake)
class MonitorConn {
  final int maxConn;
  final int fail;

  const MonitorConn({required this.maxConn, required this.fail});

  factory MonitorConn.fromJson(Map<String, dynamic> json) =>
      _$MonitorConnFromJson(json);

  Map<String, dynamic> toJson() => _$MonitorConnToJson(this);
}

/// Cumulative per-device sector counters — same shape/semantics as
/// `sbm_parser::types::DiskIoPiece`, used to drive the app's existing
/// `DiskIO` (`TimeSeq`) delta computation. The monitor's additional
/// `diskio_rate` JSON field is intentionally ignored so the app's rolling
/// speed math stays the single source of truth.
@JsonSerializable(fieldRename: FieldRename.snake)
class MonitorDiskIoPiece {
  final String dev;
  final int sectorsRead;
  final int sectorsWrite;

  const MonitorDiskIoPiece({
    required this.dev,
    required this.sectorsRead,
    required this.sectorsWrite,
  });

  factory MonitorDiskIoPiece.fromJson(Map<String, dynamic> json) =>
      _$MonitorDiskIoPieceFromJson(json);

  Map<String, dynamic> toJson() => _$MonitorDiskIoPieceToJson(this);
}

@JsonSerializable(fieldRename: FieldRename.snake)
class MonitorBattery {
  final int? percent;
  final String status;
  final String? name;
  final int? cycle;
  final String? tech;

  const MonitorBattery({
    this.percent,
    required this.status,
    this.name,
    this.cycle,
    this.tech,
  });

  factory MonitorBattery.fromJson(Map<String, dynamic> json) =>
      _$MonitorBatteryFromJson(json);

  Map<String, dynamic> toJson() => _$MonitorBatteryToJson(this);
}

@JsonSerializable(fieldRename: FieldRename.snake)
class MonitorSensorItem {
  final String device;
  final String adapter;
  final List<List<String>> details;

  const MonitorSensorItem({
    required this.device,
    required this.adapter,
    required this.details,
  });

  factory MonitorSensorItem.fromJson(Map<String, dynamic> json) =>
      _$MonitorSensorItemFromJson(json);

  Map<String, dynamic> toJson() => _$MonitorSensorItemToJson(this);
}

/// Mirrors monitor's `SmartSummary` — a trimmed `sbm_parser::types::DiskSmart`
/// without `raw_data`/`smart_attributes` (monitor deliberately drops those to
/// avoid re-serializing a large SMART blob on every poll).
@JsonSerializable(fieldRename: FieldRename.snake)
class MonitorSmartSummary {
  final String device;
  final bool? healthy;
  final double? temperature;
  final String? model;
  final String? serial;
  final int? powerOnHours;
  final int? powerCycleCount;

  const MonitorSmartSummary({
    required this.device,
    this.healthy,
    this.temperature,
    this.model,
    this.serial,
    this.powerOnHours,
    this.powerCycleCount,
  });

  factory MonitorSmartSummary.fromJson(Map<String, dynamic> json) =>
      _$MonitorSmartSummaryFromJson(json);

  Map<String, dynamic> toJson() => _$MonitorSmartSummaryToJson(this);
}

/// One bucket from `GET /api/v1/metrics/history?minutes=N`
/// (monitor's `HistoryPoint`, `monitor/src/api/server/metrics.rs`). The aggregate
/// is always there; the per-device lists are absent on windows the Monitor kept
/// before it stored them, and on agents older than that.
@JsonSerializable(fieldRename: FieldRename.snake, explicitToJson: true)
class MonitorHistoryPoint {
  final String timestamp;
  final double cpu;
  final double memory;

  /// Percent, or null on a machine with no swap — and on an agent too old to
  /// report it, which is the same "nothing to draw" either way.
  final double? swap;
  final double disk;
  final double netRxSpeed;
  final double netTxSpeed;
  final double? temperature;
  final double diskioReadSpeed;
  final double diskioWriteSpeed;
  final double? batteryPercent;

  final List<MonitorHistoryMount> mounts;
  final List<MonitorHistoryIface> ifaces;
  final List<MonitorHistoryGpu> gpus;
  final List<MonitorHistoryTemp> temps;

  const MonitorHistoryPoint({
    required this.timestamp,
    required this.cpu,
    required this.memory,
    this.swap,
    required this.disk,
    required this.netRxSpeed,
    required this.netTxSpeed,
    this.temperature,
    required this.diskioReadSpeed,
    required this.diskioWriteSpeed,
    this.batteryPercent,
    this.mounts = const [],
    this.ifaces = const [],
    this.gpus = const [],
    this.temps = const [],
  });

  factory MonitorHistoryPoint.fromJson(Map<String, dynamic> json) =>
      _$MonitorHistoryPointFromJson(json);

  Map<String, dynamic> toJson() => _$MonitorHistoryPointToJson(this);
}

/// A mount's size over a bucket: bytes, as the Monitor wrote them.
@JsonSerializable(fieldRename: FieldRename.snake)
class MonitorHistoryMount {
  final String mount;
  final int used;
  final int total;

  const MonitorHistoryMount({
    required this.mount,
    required this.used,
    required this.total,
  });

  factory MonitorHistoryMount.fromJson(Map<String, dynamic> json) =>
      _$MonitorHistoryMountFromJson(json);

  Map<String, dynamic> toJson() => _$MonitorHistoryMountToJson(this);
}

/// An interface's rate over a stretch. The Monitor holds it as a rate, not a
/// counter: an idle link is absent rather than zero, and a counter could not
/// be merged across an idle stretch without losing what flowed then.
@JsonSerializable(fieldRename: FieldRename.snake)
class MonitorHistoryIface {
  final String name;
  final double rxBytesPerSec;
  final double txBytesPerSec;

  const MonitorHistoryIface({
    required this.name,
    required this.rxBytesPerSec,
    required this.txBytesPerSec,
  });

  factory MonitorHistoryIface.fromJson(Map<String, dynamic> json) =>
      _$MonitorHistoryIfaceFromJson(json);

  Map<String, dynamic> toJson() => _$MonitorHistoryIfaceToJson(this);
}

@JsonSerializable(fieldRename: FieldRename.snake)
class MonitorHistoryGpu {
  final String id;
  final String name;
  final double? usagePercent;
  final int? memoryUsed;
  final int? memoryTotal;

  const MonitorHistoryGpu({
    required this.id,
    required this.name,
    this.usagePercent,
    this.memoryUsed,
    this.memoryTotal,
  });

  factory MonitorHistoryGpu.fromJson(Map<String, dynamic> json) =>
      _$MonitorHistoryGpuFromJson(json);

  Map<String, dynamic> toJson() => _$MonitorHistoryGpuToJson(this);
}

@JsonSerializable(fieldRename: FieldRename.snake)
class MonitorHistoryTemp {
  final String device;
  final double celsius;

  const MonitorHistoryTemp({required this.device, required this.celsius});

  factory MonitorHistoryTemp.fromJson(Map<String, dynamic> json) =>
      _$MonitorHistoryTempFromJson(json);

  Map<String, dynamic> toJson() => _$MonitorHistoryTempToJson(this);
}

@JsonSerializable(fieldRename: FieldRename.snake)
class MonitorTopProcess {
  final int pid;
  final String command;
  final double cpuPercent;
  final double memPercent;

  const MonitorTopProcess({
    required this.pid,
    required this.command,
    required this.cpuPercent,
    required this.memPercent,
  });

  factory MonitorTopProcess.fromJson(Map<String, dynamic> json) =>
      _$MonitorTopProcessFromJson(json);

  Map<String, dynamic> toJson() => _$MonitorTopProcessToJson(this);
}
