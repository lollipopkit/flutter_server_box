import 'package:fl_lib/fl_lib.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/server/server.dart';
import 'package:server_box/data/model/server/status/status_history.dart';
import 'package:server_box/data/model/server/system.dart';
import 'package:server_box/data/provider/server/metric.dart';
import 'package:server_box/data/provider/server/reading_fmt.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/res/chart_palette.dart';
import 'package:server_box/view/page/server/chart.dart';

/// How far back the chart looks.
///
/// [live] is what this app has watched happen since it connected — the one
/// window every server has, because it is kept here. The rest are asked of a
/// monitor agent, which is the only thing that stores anything.
enum HistoryRange {
  live(null, 'live'),
  m5(5, '5m'),
  h1(60, '1h'),
  h6(360, '6h'),
  h24(1440, '24h'),
  d7(10080, '7d'),
  d30(43200, '30d');

  const HistoryRange(this.minutes, this._short);

  /// Null for [live]. The agent clamps this to 5 minutes … 7 days, which is
  /// what this list stays inside.
  final int? minutes;

  final String _short;

  String get label => this == live ? l10n.rangeLive : _short;

  /// The ones offered on the card itself. The rest are behind the picker,
  /// because a row of six chips is a row nobody reads.
  static const inline = [live, h1, h24];

  /// Why this window cannot be read from [srv], or null when it can: one rule
  /// for every control that offers a window and for the request itself.
  HistoryRangeBlock? blockOn(ServerState srv, {DateTime? now}) {
    final minutes = this.minutes;
    if (minutes == null) return null;
    if (!srv.capabilities.storedHistory) return HistoryRangeBlock.noStored;
    final caps = srv.agentCapabilities;
    // Beyond what the agent kept, rather than beyond what this app offers.
    final earliest = caps?.historyFrom;
    if (earliest != null &&
        (now ?? DateTime.now())
            .subtract(Duration(minutes: minutes))
            .isBefore(earliest)) {
      return HistoryRangeBlock.beyondRetention;
    }
    // A window past a week reaches the agent as `from`/`to`, and an agent
    // that did not report its retention is one that predates both — it would
    // clamp to a week and answer for a window nobody asked for.
    if (minutes > 7 * 24 * 60 && caps?.retention == null) {
      return HistoryRangeBlock.noStored;
    }
    return null;
  }
}

enum HistoryRangeBlock {
  noStored,
  beyondRetention;

  String get message => switch (this) {
    noStored => l10n.historyNoStored,
    beyondRetention => l10n.beyondRetention,
  };
}

/// One figure beside a metric's headline, and what it is of.
typedef MetricStat = ({String k, String v});

/// One metric: a value now, a line over time, and — when it is the one being
/// read — whatever else the machine says about it.
///
/// Everything the rows and the focus card draw, worked out once per build off
/// the same samples, so a row and the chart above it can never disagree.
///
/// What is here and what is a card below is one question: whether the machine
/// reports a value that can be read off a line. Everything that can is a row,
/// including the three the page used to draw as cards of their own (GPU load,
/// the hottest sensor, the battery); a table or a one-off reading cannot be,
/// and stays a card.
class DetailMetric {
  const DetailMetric({
    required this.kind,
    required this.label,
    required this.icon,
    required this.value,
    required this.note,
    required this.bigNote,
    required this.series,
    required this.format,
    this.sparkSamples,
    this.percent,
    this.stats = const [],
    this.binary = false,
    this.error,
  });

  final ServerMetricKind kind;
  final String label;
  final IconData icon;

  // No colour. Every reading is drawn in the same one, which is the theme's
  // and not the reading's — see [ChartPalette.accent]. The lines of [series]
  // are the exception, and carry their own.

  /// The reading now, as the row and the headline both show it.
  final String value;

  /// What the row says beside the value: what the percentage is of, or the
  /// peak of the window for a rate.
  final String note;

  /// Beside the headline in the focus card.
  final String bigNote;

  /// 0-1 for a percentage metric, null for a rate: only the first kind has a
  /// bar, because only it has a full.
  final double? percent;

  final List<MetricStat> stats;
  final List<HistorySeries> series;

  /// Host-aggregate samples for KPI sparklines when [series] splits into
  /// per-device lines (whose per-device history may be live-only).
  final List<double?>? sparkSamples;
  final String Function(double) format;

  /// Whether the axis should step in multiples of 1024.
  final bool binary;

  /// What this metric's section of the status said instead of a reading.
  ///
  /// Not a page-wide banner: the rest of the readings are fine, and a failure
  /// that takes the whole page with it hides the nine things that did work.
  final String? error;

  bool get hasChart => series.any((s) => s.hasSpots);

  /// Builds a detail row from a card [ServerMetric] so headline value, bigNote,
  /// percent, label, icon, and formatter stay identical between card and detail.
  factory DetailMetric.fromMetric(
    ServerMetric metric, {
    required List<HistorySeries> series,
    List<double?>? sparkSamples,
    String? note,
    List<MetricStat> stats = const [],
  }) => DetailMetric(
    kind: metric.kind,
    label: metric.label,
    icon: metric.icon,
    value: metric.value,
    note: note ?? metric.note,
    bigNote: metric.bigNote,
    percent: metric.percent,
    stats: stats,
    series: series,
    sparkSamples: sparkSamples,
    format: metric.format,
    binary: metric.binary,
  );

  /// The same metric, with what its section said instead of a reading.
  DetailMetric failing(String error) => DetailMetric(
    kind: kind,
    label: label,
    icon: icon,
        value: l10n.unavailable,
    note: error,
    bigNote: '',
    series: const [],
    format: format,
    error: error,
  );
}

/// What one range answered, and the instant it describes.
typedef HistoryRangeAnswer = ({List<StatusHistorySample> samples, DateTime at});

/// The values of every series over one window, whichever source they came
/// from: this app's rolling buffer, or the agent's store.
class MetricWindow {
  const MetricWindow({
    this.times = const [],
    this.cpu = const [],
    this.mem = const [],
    this.swap = const [],
    this.disk = const [],
    this.diskRead = const [],
    this.diskWrite = const [],
    this.netRx = const [],
    this.netTx = const [],
    this.gpu = const [],
    this.temp = const [],
    this.battery = const [],
    this.tempsByDevice = const {},
    this.swapsByDevice = const {},
    this.diskReadsByDevice = const {},
    this.diskWritesByDevice = const {},
    this.netRxByDevice = const {},
    this.netTxByDevice = const {},
    this.gpuUsagesByDevice = const {},
    this.mounts = const [],
    this.gpus = const [],
  });

  /// What this app has seen, which is every series it can measure.
  ///
  /// Snapshots mutable [StatusHistory] FIFOs into immutable lists so downstream
  /// painters and `BuiltFrom` keys observe every new poll sample.
  factory MetricWindow.live(StatusHistory h) => MetricWindow(
    times: h.time.toList(growable: false),
    cpu: h.cpu.toList(growable: false),
    mem: h.mem.toList(growable: false),
    swap: h.swap.toList(growable: false),
    disk: h.disk.toList(growable: false),
    diskRead: h.diskRead.toList(growable: false),
    diskWrite: h.diskWrite.toList(growable: false),
    netRx: h.netRx.toList(growable: false),
    netTx: h.netTx.toList(growable: false),
    gpu: h.gpu.toList(growable: false),
    temp: h.temp.toList(growable: false),
    battery: h.battery.toList(growable: false),
    tempsByDevice: {
      for (final e in h.tempsByDevice.entries)
        e.key: e.value.toList(growable: false),
    },
    swapsByDevice: {
      for (final e in h.swapsByDevice.entries)
        e.key: e.value.toList(growable: false),
    },
    diskReadsByDevice: {
      for (final e in h.diskReadsByDevice.entries)
        e.key: e.value.toList(growable: false),
    },
    diskWritesByDevice: {
      for (final e in h.diskWritesByDevice.entries)
        e.key: e.value.toList(growable: false),
    },
    netRxByDevice: {
      for (final e in h.netRxByDevice.entries)
        e.key: e.value.toList(growable: false),
    },
    netTxByDevice: {
      for (final e in h.netTxByDevice.entries)
        e.key: e.value.toList(growable: false),
    },
  );

  /// What the agent stored. An agent or older retention window without detail
  /// rows leaves per-device maps and lists empty — see [DetailMetric.hasChart],
  /// which is what the card asks before drawing.
  factory MetricWindow.of(List<StatusHistorySample> samples) => MetricWindow(
    times: [for (final s in samples) s.timeMs],
    cpu: [for (final s in samples) s.cpu],
    mem: [for (final s in samples) s.mem],
    swap: [for (final s in samples) s.swap],
    disk: [for (final s in samples) s.disk],
    diskRead: [for (final s in samples) s.diskRead],
    diskWrite: [for (final s in samples) s.diskWrite],
    netRx: [for (final s in samples) s.netRx],
    netTx: [for (final s in samples) s.netTx],
    gpu: [for (final s in samples) s.gpu],
    temp: [for (final s in samples) s.temp],
    battery: [for (final s in samples) s.battery],
    tempsByDevice: _deviceSeriesOf(samples, (s) => s.temps),
    netRxByDevice: _deviceSeriesOf(samples, (s) => s.netRxs),
    netTxByDevice: _deviceSeriesOf(samples, (s) => s.netTxs),
    gpuUsagesByDevice: _deviceSeriesOf(samples, (s) => switch (s.gpus) {
      null => null,
      final gpus => {
        for (final g in gpus) g.id: ?g.usagePercent,
      },
    }),
    mounts: _aggregateMounts(samples),
    gpus: _aggregateGpus(samples),
  );

  /// When each sample was taken, index-aligned with every series.
  final List<int> times;

  final List<double?> cpu;
  final List<double?> mem;
  final List<double?> swap;
  final List<double?> disk;
  final List<double?> diskRead;
  final List<double?> diskWrite;
  final List<double?> netRx;
  final List<double?> netTx;
  final List<double?> gpu;
  final List<double?> temp;
  final List<double?> battery;
  final Map<String, List<double?>> tempsByDevice;
  final Map<String, List<double?>> swapsByDevice;
  final Map<String, List<double?>> diskReadsByDevice;
  final Map<String, List<double?>> diskWritesByDevice;
  final Map<String, List<double?>> netRxByDevice;
  final Map<String, List<double?>> netTxByDevice;

  /// Each GPU's usage by id, from stored windows only.
  final Map<String, List<double?>> gpuUsagesByDevice;
  final List<StoredMountSample> mounts;
  final List<StoredGpuSample> gpus;
}

Map<String, List<double?>> _deviceSeriesOf(
  List<StatusHistorySample> samples,
  Map<String, double>? Function(StatusHistorySample) extract,
) {
  final keys = <String>{};
  for (final s in samples) {
    if (extract(s) case final map?) keys.addAll(map.keys);
  }
  if (keys.isEmpty) return const {};
  return {
    for (final k in keys) k: [for (final s in samples) extract(s)?[k]],
  };
}

List<StoredMountSample> _aggregateMounts(List<StatusHistorySample> samples) {
  // Used and total averaged over the same observations, so a capacity that
  // changed inside the window cannot pair one sample's usage with another's.
  final acc = <String, ({double sumUsed, double sumTotal, int count})>{};
  for (final s in samples) {
    final mounts = s.mounts;
    if (mounts == null) continue;
    for (final m in mounts) {
      if (m.mount.isEmpty || m.total <= 0) continue;
      final prev = acc[m.mount];
      acc[m.mount] = (
        sumUsed: (prev?.sumUsed ?? 0) + m.used,
        sumTotal: (prev?.sumTotal ?? 0) + m.total,
        count: (prev?.count ?? 0) + 1,
      );
    }
  }
  return [
    for (final MapEntry(key: mount, value: v) in acc.entries)
      (
        mount: mount,
        used: (v.sumUsed / v.count).round(),
        total: (v.sumTotal / v.count).round(),
      ),
  ];
}

List<StoredGpuSample> _aggregateGpus(List<StatusHistorySample> samples) {
  final acc =
      <
        String,
        ({
          String name,
          double sumUsage,
          int usageCount,
          int sumMemUsed,
          int memCount,
          int? memTotal,
        })
      >{};
  for (final s in samples) {
    final gpus = s.gpus;
    if (gpus == null) continue;
    for (final g in gpus) {
      final prev = acc[g.id];
      final u = g.usagePercent;
      final mu = g.memoryUsed;
      if (prev == null) {
        acc[g.id] = (
          name: g.name,
          sumUsage: u ?? 0.0,
          usageCount: u == null ? 0 : 1,
          sumMemUsed: mu ?? 0,
          memCount: mu == null ? 0 : 1,
          memTotal: g.memoryTotal,
        );
      } else {
        acc[g.id] = (
          name: g.name.isEmpty ? prev.name : g.name,
          sumUsage: prev.sumUsage + (u ?? 0.0),
          usageCount: prev.usageCount + (u == null ? 0 : 1),
          sumMemUsed: prev.sumMemUsed + (mu ?? 0),
          memCount: prev.memCount + (mu == null ? 0 : 1),
          memTotal: g.memoryTotal ?? prev.memTotal,
        );
      }
    }
  }
  return [
    for (final MapEntry(key: id, value: v) in acc.entries)
      (
        id: id,
        name: v.name,
        usagePercent: v.usageCount == 0 ? null : v.sumUsage / v.usageCount,
        memoryUsed: v.memCount == 0 ? null : (v.sumMemUsed / v.memCount).round(),
        memoryTotal: v.memTotal,
      ),
  ];
}

/// The status sections a metric's reading comes from, by the names both
/// mappers record failures under. A metric is broken when any of them is.
const _kMetricSections = <ServerMetricKind, List<String>>{
  ServerMetricKind.cpu: ['cpu'],
  ServerMetricKind.mem: ['mem'],
  ServerMetricKind.swap: ['swap'],
  ServerMetricKind.disk: ['disk'],
  ServerMetricKind.diskIo: ['diskio'],
  ServerMetricKind.netSpeed: ['net'],
  ServerMetricKind.netTraffic: ['net'],
  ServerMetricKind.gpu: ['gpu', 'gpus'],
  ServerMetricKind.temp: ['temps'],
  ServerMetricKind.battery: ['battery'],
};

/// What went wrong reading [kind], if anything did.
String? _sectionErr(ServerStatus ss, ServerMetricKind kind) {
  for (final section in _kMetricSections[kind] ?? const <String>[]) {
    if (ss.sectionErrs[section] case final err?) return err;
  }
  return null;
}

/// A row for one of the six every machine has, whose section could not be
/// read.
///
/// Absence is a claim about the machine — that it has no such hardware — and
/// for these six it is never the true one. So the row stays where it was and
/// says what happened to the reading, rather than leaving the reader to notice
/// that a line is gone.
DetailMetric _failedMetric(ServerMetricKind kind, String err) {
  final desc = serverMetricDescriptor(kind);
  return DetailMetric(
    kind: kind,
    label: desc.label,
    icon: desc.icon,
    value: '',
    note: '',
    bigNote: '',
    series: const [],
    format: ReadingFmt.pct,
  ).failing(err);
}

/// The rows a machine has before it has answered.
///
/// Every machine has these six, so they are drawn with dashes rather than
/// left out: what the page looks like while it waits is what it will look
/// like, and one that grows a row at a time as the first status lands moves
/// everything under each one. The first answer replaces them — and removes the
/// ones this machine does not report, which is the one shape change worth
/// making.
List<DetailMetric> _blankMetrics() {
  DetailMetric dash(ServerMetricKind kind) {
    final desc = serverMetricDescriptor(kind);
    return DetailMetric(
      kind: kind,
      label: desc.label,
      icon: desc.icon,
      value: ReadingFmt.pct(null),
      note: '',
      bigNote: '',
      series: const [],
      format: ReadingFmt.pct,
    );
  }

  return [
    dash(ServerMetricKind.cpu),
    dash(ServerMetricKind.mem),
    dash(ServerMetricKind.swap),
    dash(ServerMetricKind.disk),
    dash(ServerMetricKind.netSpeed),
    dash(ServerMetricKind.netTraffic),
  ];
}

/// How many lines a metric's devices are drawn as at most.
///
/// The palette's length, and about as many as a chart this size can be read
/// with. A host with more says so and opens the rest in the picker.
const kMaxDeviceLines = 6;

/// What the agent will answer with at most, and as many as a chart this wide
/// can draw.
const kHistoryRangePoints = 300;

// --- What the rows and the focus card are made of ---

/// Every metric this machine reports, in the order they are read in.
///
/// A metric the machine does not have is absent rather than dimmed: a row
/// still costs a line to scan past, and one that can never have a value
/// reads as broken. What is missing is said once, under the list.
///
/// [deviceSeries] is the line per device the page draws for a metric, and
/// null where the totals are what there is — see `_deviceSeries`.
/// Whether the `2×2` matrix is offered. Asked of the rows alone, never of the
/// window: a window without samples still draws the matrix, with its tiles
/// saying what is missing, so the mode a control shows is the one on screen.
bool detailCanMatrix(List<DetailMetric> views) => views.length >= 2;

/// [detailCanMatrix] for a control that has no window at hand: which rows
/// exist does not depend on the samples in it.
bool serverDetailCanMatrix(ServerState srv) => detailCanMatrix(
  serverDetailMetrics(
    srv,
    MetricWindow.of(const []),
    deviceSeries: (_) => null,
  ),
);

List<DetailMetric> serverDetailMetrics(
  ServerState srv,
  MetricWindow w, {
  required List<HistorySeries>? Function(ServerMetricKind kind) deviceSeries,
}) {
  final ss = srv.status;
  if (serverNeverSampled(srv)) return _blankMetrics();
  final base = {for (final m in serverMetrics(srv)) m.kind: m};
  final views = <DetailMetric>[];

  // Always a row, even before the first sample: every machine has a CPU, so
  // an absent row would say this one does not rather than that nothing has
  // been measured yet — which is what the dash says.
  if (base[ServerMetricKind.cpu] case final m?) {
    views.add(
      DetailMetric.fromMetric(
        m,
        // Not idle as well: the line beside the number already says it,
        // and these are read straight after that line.
        stats: [
          (k: 'user', v: ReadingFmt.pct(ss.cpu.user)),
          if (ss.system == SystemType.linux) ...[
            (k: 'sys', v: ReadingFmt.pct(ss.cpu.sys)),
            (k: 'io', v: ReadingFmt.pct(ss.cpu.iowait)),
          ],
        ],
        series: [HistorySeries(m.label, ChartPalette.accent, w.cpu)],
      ),
    );
  }

  if (base[ServerMetricKind.mem] case final m?) {
    final ratio = ss.mem.usedPercent!;
    views.add(
      DetailMetric.fromMetric(
        m,
        stats: [
          (k: 'free', v: ReadingFmt.pct(ss.mem.free / ss.mem.total * 100)),
          (k: 'avail', v: ReadingFmt.pct((1 - ratio) * 100)),
        ],
        series: [HistorySeries(m.label, ChartPalette.accent, w.mem)],
      ),
    );
  } else if (_sectionErr(ss, ServerMetricKind.mem) case final err?) {
    views.add(_failedMetric(ServerMetricKind.mem, err));
  }

  if (base[ServerMetricKind.swap] case final m?) {
    views.add(
      DetailMetric.fromMetric(
        m,
        stats: [
          (k: 'cached', v: ReadingFmt.pct(ss.swap.cached / ss.swap.total * 100)),
        ],
        series: [HistorySeries(m.label, ChartPalette.accent, w.swap)],
      ),
    );
  } else if (_sectionErr(ss, ServerMetricKind.swap) case final err?) {
    views.add(_failedMetric(ServerMetricKind.swap, err));
  }

  // `diskUsage` is the one reading the card's row, the chart's disk line and
  // the overview also draw — see [ServerStatus.diskUsage]. Null with no disks
  // or an unreadable list, and then there is no row.
  if (base[ServerMetricKind.disk] case final m?) {
    views.add(
      DetailMetric.fromMetric(
        m,
        series: [HistorySeries(m.label, ChartPalette.accent, w.disk)],
      ),
    );
  } else if (_sectionErr(ss, ServerMetricKind.disk) case final err?) {
    views.add(_failedMetric(ServerMetricKind.disk, err));
  }

  if (base[ServerMetricKind.diskIo] case final m?) {
    views.add(
      DetailMetric.fromMetric(
        m,
        // The one that is going to be a problem, not the average of them:
        // a machine with six disks is busy because one of them is.
        note: _busiestNote(
          ss.diskIO.devices.length,
          _busiest(ss.diskIO.devices, (dev) {
            final (r, wr) = ss.diskIO.speedBytes(dev);
            return (r ?? 0) + (wr ?? 0);
          }),
        ),
        stats: _rateStats(w.diskWrite),
        sparkSamples: w.diskWrite,
        // Per device where there is more than one, because that is the
        // question a machine with six disks raises. With one there is
        // nothing to tell apart and the two directions are worth more.
        series:
            deviceSeries(ServerMetricKind.diskIo) ??
            // The one the number above is of first, which is the line in
            // the theme colour — see [ChartPalette.lines].
            [
              HistorySeries(l10n.write, ChartPalette.lines[0], w.diskWrite),
              HistorySeries(l10n.read, ChartPalette.lines[1], w.diskRead),
            ],
      ),
    );
  }

  final ns = ss.netSpeed;
  if (base[ServerMetricKind.netSpeed] case final speedMetric?) {
    views.add(
      DetailMetric.fromMetric(
        speedMetric,
        note: _busiestNote(
          ns.realIfaces.length,
          _busiest(
            ns.realIfaces,
            (dev) =>
                (ns.speedInBytesOf(device: dev) ?? 0) +
                (ns.speedOutBytesOf(device: dev) ?? 0),
          ),
        ),
        stats: _rateStats(w.netTx, prefix: '↑ '),
        sparkSamples: w.netTx,
        series:
            deviceSeries(ServerMetricKind.netSpeed) ??
            [
              HistorySeries('↑', ChartPalette.lines[0], w.netTx),
              HistorySeries('↓', ChartPalette.lines[1], w.netRx),
            ],
      ),
    );

    if (base[ServerMetricKind.netTraffic] case final trafficMetric?) {
      // Since boot, which is what the counters are: the one figure here that
      // does not depend on how long this app has been watching. The chart is
      // the window's own, added up from the rates.
      final rxWindow = cumulativeBytes(w.times, w.netRx);
      final txWindow = cumulativeBytes(w.times, w.netTx);
      views.add(
        DetailMetric.fromMetric(
          trafficMetric,
          sparkSamples: txWindow,
          note: _busiestNote(
            ns.realIfaces.length,
            _busiest(
              ns.realIfaces,
              (dev) =>
                  ((ns.sizeInBytesOf(device: dev) ?? BigInt.zero) +
                          (ns.sizeOutBytesOf(device: dev) ?? BigInt.zero))
                      .toDouble(),
            ),
          ),
          stats: [
            if (_last(txWindow) case final v?)
              (k: l10n.inRange, v: '↑ ${ReadingFmt.size(v)}'),
            if (_last(rxWindow) case final v?)
              (k: l10n.inRange, v: '↓ ${ReadingFmt.size(v)}'),
          ],
          series:
              deviceSeries(ServerMetricKind.netTraffic) ??
              [
                HistorySeries('↑', ChartPalette.lines[0], txWindow),
                HistorySeries('↓', ChartPalette.lines[1], rxWindow),
              ],
        ),
      );
    }
  } else if (_sectionErr(ss, ServerMetricKind.netSpeed) case final err?) {
    views.add(_failedMetric(ServerMetricKind.netSpeed, err));
    views.add(_failedMetric(ServerMetricKind.netTraffic, err));
  }

  // A row rather than a card of its own, like the three above it: what a GPU
  // is doing is one percentage with a line behind it. What it cannot be read
  // off a line — the processes holding its memory, its clock and fans — is
  // the card below, which is what a card is for.
  if (base[ServerMetricKind.gpu] case final m?) {
    final gpu = busiestGpu(ss)!;
    final mem = gpu.memory;
    views.add(
      DetailMetric.fromMetric(
        m,
        note: ss.gpus.length > 1
            ? _busiestNote(ss.gpus.length, gpu.name)
            : gpu.name,
        stats: [
          if (mem != null)
            (k: libL10n.memory, v: '${mem.used} / ${mem.total} ${mem.unit}'),
          if (gpu.temperature case final t?)
            (k: libL10n.temperature, v: ReadingFmt.temp(t.toDouble())),
        ],
        series: [HistorySeries(m.label, ChartPalette.accent, w.gpu)],
      ),
    );
  } else if (_sectionErr(ss, ServerMetricKind.gpu) ?? ss.sectionErrs['nvidia']
      case final err?) {
    views.add(_failedMetric(ServerMetricKind.gpu, err));
  }

  if (base[ServerMetricKind.temp] case final m?) {
    final (sensor, _) = hottestSensor(ss)!;
    final tempSamples = _hottestTempSamples(w);
    views.add(
      DetailMetric.fromMetric(
        m,
        sparkSamples: tempSamples,
        note: ss.temps.devices.length > 1
            ? l10n.sensorsHottestFmt(ss.temps.devices.length, sensor)
            : sensor,
        series:
            deviceSeries(ServerMetricKind.temp) ??
            [HistorySeries(m.label, ChartPalette.accent, tempSamples)],
      ),
    );
  }

  // The first battery, not every one: a laptop has one and a host reporting
  // several is reporting its mouse and its keyboard, which the card below
  // lists in full.
  if (base[ServerMetricKind.battery] case final m?) {
    final battery = ss.batteries.first;
    views.add(
      DetailMetric.fromMetric(
        m,
        stats: [
          if (battery.cycle case final cycle?) (k: l10n.cycle, v: '$cycle'),
        ],
        series: [HistorySeries(m.label, ChartPalette.accent, w.battery)],
      ),
    );
  }

  return [
    for (final view in views)
      if (_sectionErr(ss, view.kind) case final err?)
        view.failing(err)
      else
        view,
  ];
}

/// The device carrying the most of this metric right now.
String? _busiest(Iterable<String> devices, double Function(String) of) {
  String? name;
  var top = 0.0;
  for (final device in devices) {
    final value = of(device);
    if (name == null || value > top) {
      name = device;
      top = value;
    }
  }
  return name;
}

/// The newest finite value of a series that has one.
double? _last(List<double?> values) =>
    values.lastWhereOrNull((v) => v != null && v.isFinite);

/// Hottest sensor temperature at each sample in [w], falling back to the
/// aggregate [MetricWindow.temp] series where per-sensor readings are absent.
List<double?> _hottestTempSamples(MetricWindow w) {
  if (w.tempsByDevice.isEmpty) return w.temp;
  var len = w.temp.length;
  for (final series in w.tempsByDevice.values) {
    if (series.length > len) len = series.length;
  }
  final out = List<double?>.filled(len, null);
  for (var i = 0; i < len; i++) {
    double? hottest;
    for (final series in w.tempsByDevice.values) {
      if (i >= series.length) continue;
      final v = series[i];
      if (v == null || !v.isFinite) continue;
      if (hottest == null || v > hottest) hottest = v;
    }
    out[i] = hottest ?? (i < w.temp.length ? w.temp[i] : null);
  }
  return out;
}

/// How many devices a rate is the sum of, and which of them is carrying it.
String _busiestNote(int count, String? busiest) {
  if (count == 0) return '';
  if (busiest == null || count == 1) return l10n.devicesFmt(count);
  return l10n.devicesBusiestFmt(count, busiest);
}

/// What a rate has in place of a full: how high it got in the window on
/// screen.
///
/// And nothing about the window itself. It said how long that was, which for
/// a preset is its name — "Live", under a header whose selected chip says
/// "Live". See `_buildFocusCard` for the one window whose length is not
/// already on screen.
List<MetricStat> _rateStats(List<double?> values, {String prefix = ''}) {
  double? peak;
  for (final v in values) {
    if (v == null || !v.isFinite) continue;
    if (peak == null || v > peak) peak = v;
  }
  return [if (peak != null) (k: l10n.peak, v: '$prefix${ReadingFmt.rate(peak)}')];
}
