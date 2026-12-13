import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/data/model/app/scripts/cmd_types.dart';
import 'package:server_box/data/model/server/block_device.dart';
import 'package:server_box/data/model/server/dist.dart';
import 'package:server_box/data/model/server/status/battery.dart';
import 'package:server_box/data/model/server/status/conn.dart';
import 'package:server_box/data/model/server/status/cpu.dart';
import 'package:server_box/data/model/server/status/disk.dart';
import 'package:server_box/data/model/server/status/disk_smart.dart';
import 'package:server_box/data/model/server/status/gpu.dart';
import 'package:server_box/data/model/server/status/memory.dart';
import 'package:server_box/data/model/server/status/net_speed.dart';
import 'package:server_box/data/model/server/status/sensors.dart';
import 'package:server_box/data/model/server/status/status_history.dart';
import 'package:server_box/data/model/server/status/swap_area.dart';
import 'package:server_box/data/model/server/status/temp.dart';
import 'package:server_box/data/model/server/system.dart';
import 'package:server_box/src/rust/api/parser.dart' show ProcSample;

class ServerStatus {
  Cpus cpu;
  Memory mem;
  Swap swap;

  /// Each swap area [swap] adds up. Linux only.
  List<SwapArea> swapAreas = const [];
  List<Disk> disk;

  /// Every block device, mounted or not. Linux only.
  List<BlockDevice> blockDevices = const [];
  Conn tcp;
  NetSpeed netSpeed;
  Temperatures temps;
  SystemType system;
  Err? err;
  DiskIO diskIO;
  List<DiskSmart> diskSmart;

  /// When [diskSmart] was last read.
  ///
  /// SMART is on the extended cadence — minutes apart, because asking at poll
  /// frequency keeps a disk from spinning down — so a reading here is older
  /// than everything else on the page, and by an amount worth saying.
  DateTime? diskSmartAt;
  bool diskSmartNoPerm = false;
  List<GpuItem> gpus;
  final List<Battery> batteries = [];
  final Map<StatusCmdType, String> more = {};

  /// What a section of the status said instead of a reading, by the section
  /// name both mappers use.
  ///
  /// A status is a dozen independent readings, and one of them failing is not
  /// the page failing: a host with no `sensors` installed still has a CPU. The
  /// row that has no number says why it has none, and the rest are unaffected
  /// — which is only possible if the failure is recorded against the section
  /// it happened in rather than against the whole status.
  final Map<String, String> sectionErrs = {};
  final List<SensorItem> sensors = [];

  /// The disk total, as its source summed [disk]: `sbm_parser`'s
  /// `disk_usage` on the SSH path, the agent's own over its — the figure its
  /// history and alerts use — so the two say the same (#1669). Set with
  /// [disk] by both mappers; null with no reading.
  DiskUsage? diskUsage;

  final Map<String, String> customCmds = {};

  /// The machine's own interface addresses, as it reported them.
  ///
  /// Every address the `ip` command printed — loopback, LAN, and whatever
  /// netmask happened to parse as one. Which of them are reachable from
  /// outside is `SelfAddr`'s question, answered with `isPrivateAddress`, the
  /// one table this app has for it.
  ///
  /// Collected on the extended cadence rather than every poll: it changes when
  /// a machine moves, not between two samples. Both transports fill it — SSH
  /// from the shared script, a monitor agent from its own `/metrics` — which
  /// is the whole reason it is a manifest command rather than something the
  /// app runs on the side.
  List<String> ips = const [];

  /// 1m / 5m / 15m load averages, when reported by the host.
  List<double>? loadAvg;

  /// Average CPU clock frequency in MHz.
  double? cpuFreqMhz;

  /// Kernel release string (e.g. `6.8.0-51-generic`).
  String? kernel;

  /// Hardware architecture (e.g. `x86_64`, `aarch64`).
  String? arch;

  /// Top CPU-consuming processes (up to 5).
  List<TopProcessEntry> topProcs = const [];

  /// Linux over SSH: the last poll's process CPU times, which [topProcs] is
  /// worked out against on the next.
  ProcSample? procSample;

  /// TCP socket counts grouped by state (`ESTAB`, `LISTEN`, `TIME_WAIT`, ...).
  List<({String state, int count})> tcpStates = const [];

  /// Interface name → primary IP/CIDR address.
  Map<String, String> ifaceAddrs = const {};

  /// Interface name → physical link speed in Mbps (Linux sysfs).
  Map<String, int> ifaceSpeeds = const {};

  /// `/etc/os-release`'s `ID=`, when the far end has that file.
  ///
  /// Kept apart from [more] rather than filed under another [StatusCmdType]:
  /// that map is what the detail page lists, and this is an identifier for
  /// matching rather than anything to read. Linux only — the BSD and Windows
  /// `sys` commands report a version string with no such field.
  String? osId;

  /// `/etc/os-release`'s `ID_LIKE=`, closest base first. See [osId].
  List<String> osIdLike = const [];

  /// Which distribution this machine is running, or null if nothing said.
  ///
  /// Here rather than at each of the four places that draw a mark, so that all
  /// of them ask the same question of the same three fields — the answer moved
  /// from the prose to `ID=` once already.
  Dist? get dist => resolveDist(
    osId: osId,
    sysVersion: more[StatusCmdType.sys],
    osIdLike: osIdLike,
  );

  /// Local receipt time of the most recent live status sample.
  ///
  /// Kept apart from [history] because the Monitor path defers appending its
  /// baseline poll to [history] until counter deltas exist while
  /// [StatusHistory.seed] fills older agent buckets, and because a remote
  /// agent's clock may differ from this device's.
  DateTime? lastSampleAt;

  /// Trend data for the chart cards, appended to after every successful
  /// refresh. Lives here rather than in the UI so it survives navigation, and
  /// so both the SSH and the monitor HTTP path feed one buffer.
  ///
  /// A refresh builds a new [ServerStatus] around the same mutable sub-objects
  /// (`cpu`, `netSpeed`, ...); callers doing that must carry this over too, or
  /// the trend restarts from empty every cycle.
  final StatusHistory history;

  ServerStatus({
    required this.cpu,
    required this.mem,
    required this.disk,
    required this.tcp,
    required this.netSpeed,
    required this.swap,
    required this.temps,
    required this.system,
    required this.diskIO,
    this.diskSmart = const [],
    this.diskSmartAt,
    this.lastSampleAt,
    this.err,
    this.gpus = const [],
    StatusHistory? history,
  }) : history = history ?? StatusHistory();
}

enum ServerConn {
  failed,
  disconnected,
  connecting,

  /// Connected to server
  connected,

  /// Status parsing
  loading,

  /// Status parsing finished
  finished;

  /// On its way to a first answer: connecting, connected and being set up,
  /// or reading the status.
  ///
  /// One definition for everything that draws "busy" — the card's spinner, a
  /// line's progress bar, the detail page's placeholder — because each of them
  /// used to list the three states itself, and they have to agree.
  bool get busy => switch (this) {
    connecting || connected || loading => true,
    failed || disconnected || finished => false,
  };

  /// Orders by declaration index: failed < disconnected < connecting <
  /// connected < loading < finished. Do NOT reorder the enum values
  /// above without auditing all call sites that rely on this ordering.
  bool operator <(ServerConn other) => index < other.index;
}

/// One top CPU process row surfaced on the detail page under CPU Cores.
final class TopProcessEntry {
  final int pid;
  final String command;
  final double cpuPercent;
  final double memPercent;

  const TopProcessEntry({
    required this.pid,
    required this.command,
    required this.cpuPercent,
    required this.memPercent,
  });
}
