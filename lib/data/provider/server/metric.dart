import 'package:fl_lib/fl_lib.dart';
import 'package:icons_plus/icons_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/utils/refresh_interval.dart';
import 'package:server_box/data/model/app/server_detail_card.dart';
import 'package:server_box/data/model/server/server.dart';
import 'package:server_box/data/model/server/status/battery.dart';
import 'package:server_box/data/model/server/status/gpu.dart';
import 'package:server_box/data/provider/server/reading_fmt.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/res/chart_palette.dart';
import 'package:server_box/data/store/stores.dart';

/// A metric's name where only a few letters fit, upper-cased: whole up to four
/// letters, else its first three.
String shortMetricName(String name) => name.length <= 4
    ? name.toUpperCase()
    : name.substring(0, 3).toUpperCase();

/// Which reading a row, or the chart above the rows, is showing.
enum ServerMetricKind {
  cpu,
  mem,
  swap,
  disk,
  diskIo,
  netSpeed,
  netTraffic,
  gpu,
  temp,
  battery,
}

/// The bytes a rate moved over a window, added up sample by sample: index `i`
/// is what moved from the window's start to `times[i]`.
///
/// A rate is the average since the sample before it, so each one is weighed by
/// the gap it covers — including a long one, which is a poll that ran late and
/// whose rate is the average over that whole gap. A rate after a missing one
/// has no known start, and adds nothing; a missing rate is a gap in the line.
List<double?> cumulativeBytes(List<int> times, List<double?> rates) {
  final out = <double?>[];
  var sum = 0.0;
  for (var i = 0; i < rates.length && i < times.length; i++) {
    final rate = rates[i];
    if (rate == null) {
      out.add(null);
      continue;
    }
    if (i > 0 && rates[i - 1] != null) {
      sum += rate * (times[i] - times[i - 1]) / 1000;
    }
    out.add(sum);
  }
  return out;
}

/// The traffic row's, beside the network's own for its speed.
const kNetTrafficIcon = MingCute.chart_bar_line;

/// The share at which a reading stops being a number and becomes a reason to
/// look at this machine.
///
/// One line for the whole app: the card's footer, the overview's alert count
/// and the extra slot's ranking all mean the same thing by "over".
const kServerAlertPercent = 85.0;

/// The charge at which a battery running on itself is worth a look: the one
/// reading whose trouble is at the bottom rather than the top.
const kServerBatteryLowPercent = 20.0;

/// One reading, as a card draws it.
///
/// The same object is the row and the chart: promoting a row is choosing which
/// of these the card draws in full, so the two can never disagree about the
/// number they are showing.
final class ServerMetric {
  const ServerMetric({
    required this.kind,
    required this.label,
    required this.icon,
    required this.value,
    required this.note,
    required this.bigNote,
    required this.samples,
    required this.times,
    required this.format,
    this.percent,
    this.binary = false,
    this._over,
  });

  final ServerMetricKind kind;
  final String label;
  final IconData icon;

  // No colour. Every reading is drawn in the same one, which is the theme's
  // and not the reading's — see `ChartPalette.accent`.

  /// The reading now, written the way the row and the headline both write it.
  final String value;

  /// What the value is a share of, or which device is carrying it.
  final String note;

  /// What goes beside the value once it is a headline rather than a figure at
  /// the end of a row.
  ///
  /// Shorter than [note] and about the number rather than about the machine:
  /// beside "35.3%" the useful half is what it is of, and the other half —
  /// which disk, which interface — is already the row's business.
  final String bigNote;

  /// 0-1 for a reading with a full, null for a rate: only the first kind gets
  /// a bar, because only it has something to be a share of.
  final double? percent;

  /// The window this app kept, oldest last — `StatusHistory` order.
  ///
  /// A poll that measured nothing holds null rather than zero, so the chart
  /// draws a gap where a machine was unreachable instead of a floor.
  final List<double?> samples;

  /// When each of [samples] was taken, index-aligned with it.
  ///
  /// What the chart plots against, so the card's line and the page's are the
  /// same line: the page draws its window against these instants, and a card
  /// plotting against the sample index would draw a different shape wherever
  /// a poll ran late.
  final List<int> times;

  /// How a value of this reading is written on an axis.
  ///
  /// The page's own formatter, because the axis labels are part of what the
  /// card grows into: a chart whose ticks change wording at the handover is a
  /// chart that was replaced.
  final String Function(double) format;

  /// Whether the values are byte-based, so the axis steps in multiples of 1024
  /// rather than of 10.
  final bool binary;

  final bool? _over;

  /// Whether this reading is past its line: [kServerAlertPercent] for a share
  /// of something that runs out, unless the reading says otherwise.
  bool get over =>
      _over ?? (percent != null && percent! * 100 >= kServerAlertPercent);
}

/// Which reading a machine is being watched by, remembered per machine.
///
/// The card and the detail page are one structure at two sizes, so promoting a
/// row on either is the same choice: a database watched for its disk stays
/// watched for its disk when it is opened, and picking a different one there
/// is what the card shows when it is closed again.
///
/// Stored by [ServerMetricKind.name], never by index: a case inserted into
/// that enum would silently repoint every stored choice.
abstract final class ServerPromoted {
  static ServerMetricKind? of(String serverId) {
    final name = Stores.setting.serverCardMetric.fetch()[serverId];
    if (name == null) return null;
    return ServerMetricKind.values.firstWhereOrNull((e) => e.name == name);
  }

  /// Answers whether anything changed, so a caller can skip a rebuild.
  static bool put(String serverId, ServerMetricKind kind) {
    final map = Map<String, String>.from(
      Stores.setting.serverCardMetric.fetch(),
    );
    if (map[serverId] == kind.name) return false;
    map[serverId] = kind.name;
    Stores.setting.serverCardMetric.put(map);
    return true;
  }
}

/// Whether a machine's card has its rows unfolded.
///
/// What the "UI Fold" setting says, unless somebody has said otherwise about
/// this machine — see [SettingStore.serverCardExpandedOverride].
///
/// Not the card's own state: the grid is dropped while a machine is open and
/// mounted again on the way back, so anything a card remembered for itself
/// would be forgotten by opening it.
abstract final class ServerCardExpanded {
  /// What a card nobody has touched rests at.
  static bool get _byDefault => !Stores.setting.collapseUIDefault.fetch();

  /// The answer for any machine, from two reads.
  ///
  /// For a grid, which asks once for all of its cards rather than once per
  /// card: a read is a query, and the card being opened is built again on
  /// every frame of the movement.
  static bool Function(String serverId) get reader {
    final byDefault = _byDefault;
    final chosen = Stores.setting.serverCardExpandedOverride.fetch();
    return (serverId) => chosen[serverId] ?? byDefault;
  }

  /// Folds [serverId]'s rows, or unfolds them.
  ///
  /// A press that puts a card back to what the setting says removes its entry
  /// rather than recording the same answer: folding a card again after a look
  /// is not an opinion about it, and an entry would hold it folded against
  /// the setting being changed later — the one card out of step on a page
  /// that had just been asked to unfold.
  static void toggle(String serverId) {
    final byDefault = _byDefault;
    final chosen = Map<String, bool>.from(
      Stores.setting.serverCardExpandedOverride.fetch(),
    );
    final next = !(chosen[serverId] ?? byDefault);
    if (next == byDefault) {
      chosen.remove(serverId);
    } else {
      chosen[serverId] = next;
    }
    Stores.setting.serverCardExpandedOverride.put(chosen);
  }
}

/// What one card shows: the readings it has room for, and everything the
/// machine reports.
///
/// No count of what did not fit. There was one — `all.length - shown.length` —
/// and nothing read it: every count drawn is taken from what that place is
/// actually drawing, which is not the same arithmetic. The card counts
/// `others.length`, the fold `others.length - shown.length`, the in-card line
/// `inBar`. A field whose value disagrees with all three is worse than absent,
/// because the next place that needs a count finds it and is subtly wrong.
typedef ServerCardReadings = ({
  /// In the order every card draws them — see [serverCardReadings].
  List<ServerMetric> shown,

  /// Every reading this machine reports, for the detail and the row picker.
  List<ServerMetric> all,
});

/// Whether this server has said anything about itself yet.
bool serverNeverSampled(ServerState srv) =>
    srv.status.more.isEmpty && srv.status.history.isEmpty;

/// Whether the card in the list has readings to draw: the machine has
/// answered, and with a sample.
///
/// The card's own definition, and the page it grows into asks it too: what
/// the card draws, the page holds room for and paints only at the handover;
/// what the card does not, the page brings in itself — see
/// `ServerDetailPage.readingsShowing`. A machine that failed after answering
/// keeps its numbers on its page and not on its card, where the error is the
/// more useful of the two.
///
/// Kept through a reconnect: a client that closed — every one of them, after
/// the app comes back from the background — goes back through `connecting`,
/// `connected` and `loading` before it is `finished` again. Dropped there,
/// every card fell to one line at once and grew back a few seconds later, and
/// the list, a fraction of its height in between, left whoever had scrolled
/// it at its top. The last readings are still the last known; the title says
/// it is connecting.
bool serverCardHasBody(ServerState srv) =>
    (srv.conn == ServerConn.finished || srv.conn.busy) &&
    !serverNeverSampled(srv);

/// Whether there is anything to render on [state]'s page.
///
/// Losing the connection must not empty the page: the status already fetched
/// is still the most recent thing known about the server, and the error card
/// explains why it stopped updating. Collapsing to the placeholder on
/// `ServerConn.failed` threw both away, so a monitor going offline looked
/// identical to a server that had never been opened.
///
/// `more` is the "has ever been fetched" signal — every successful status
/// apply populates it on both transports, and `keepStatusWhenErr` in
/// `ServerNotifier` already relies on that.
///
/// Here rather than on the page because the server tab and the card ask it
/// too: the tab draws the function row above a page it hosts, and what that
/// row can do is a different answer on a machine with nothing to show yet;
/// the card decides which of the page's two shapes it is growing into — see
/// `ServerNoticeForm`.
bool serverDetailHasContent(ServerState state) {
  if (state.status.more.isNotEmpty) return true;
  // Connecting is something to show: the rows every machine has, drawn with
  // dashes, under a progress line. What this used to do instead — a spinner
  // and "waiting for connection" — made the page arrive twice, once as a
  // placeholder and once as itself, with everything in a different place.
  if (state.conn.busy) return true;
  // Having a connection is not having anything to show. Read as "connected is
  // enough", this page opened onto a grid of empty cards — dashes where the
  // CPU goes, `0% of 1 KB` for the disk — for as long as the first fetch took,
  // which on a server that is merely slow is a while. `finished` is the state
  // that means a status came back; it is only ever left for another *later*
  // fetch, so the page does not flicker back on refresh.
  return state.conn == ServerConn.finished;
}

/// How long without a sample counts as the readings having stopped.
///
/// Three polls at the interval the poller runs at, and never under half a
/// minute: one poll running long is a slow script rather than a stopped app,
/// and a card that says "stale" every time a refresh takes its time teaches the
/// reader to ignore it. Manual refresh polls nothing and gets the floor.
Duration get serverStaleAfter {
  const floor = Duration(seconds: 30);
  final polls = (serverStatusRefreshInterval() ?? Duration.zero) * 3;
  return polls < floor ? floor : polls;
}

/// When the last sample landed, if that was long enough ago to say so.
///
/// A connection that is up but no longer sampling keeps its numbers — the last
/// reading is still the most recent thing known about the machine — and says
/// how old they are. Falling back to the connecting state instead would throw
/// away numbers that are still worth something.
DateTime? serverStaleSince(ServerState srv, {DateTime? now}) {
  final history = srv.status.history;
  final at =
      srv.status.lastSampleAt ??
      (history.hasLive && history.time.isNotEmpty
          ? DateTime.fromMillisecondsSinceEpoch(history.time.last)
          : null);
  if (at == null) return null;
  return (now ?? DateTime.now()).difference(at) > serverStaleAfter ? at : null;
}

/// Formats a stale sample's age without collapsing durations between
/// [serverStaleAfter] (30s) and 1 minute into "Just now".
String serverStaleAgo(DateTime at, {DateTime? now}) =>
    at.toAgoStr(now: now, justNowBelow: const Duration(seconds: 1));

/// Projects a stale outage starting at [staleAt] (local clock) into the clock
/// domain of [lastMs], or null when [staleAt] is null.
///
/// Monitor history timestamps come from the remote agent's clock while
/// [serverStaleSince] measures elapsed silence on this device's clock. Adding
/// `now - staleAt` onto [lastMs] keeps the chart's trailing gap accurate even
/// when the two clocks differ.
int? serverStaleChartUntil(int lastMs, DateTime? staleAt, {DateTime? now}) {
  if (staleAt == null) return null;
  final current = now ?? DateTime.now();
  final gapMs = current.difference(staleAt).inMilliseconds;
  return gapMs > 0 ? lastMs + gapMs : null;
}

/// When the card in the list says the numbers stopped, or null when it says
/// nothing of the kind.
///
/// Only with readings to say it of, and only while nothing has gone wrong: a
/// machine that failed carries the failure instead, which already says why
/// the numbers stopped. The page asks this too, of the block it holds room
/// for — see `ServerDetailPage.readingsShowing`.
DateTime? serverCardStaleSince(ServerState srv) =>
    serverCardHasBody(srv) && srv.status.err == null
        ? serverStaleSince(srv)
        : null;

/// The readings every card draws when the machine reports them.
const _kAlwaysShown = {
  ServerMetricKind.cpu,
  ServerMetricKind.mem,
  ServerMetricKind.disk,
  ServerMetricKind.netSpeed,
};

/// The readings [srv] reports, and the five a card draws.
///
/// Which five: [_kAlwaysShown], plus one that varies by machine — see
/// [_extra]. A machine reporting more says how many by a count instead of
/// making its card taller than the others.
///
/// `shown` keeps the order of `all`, which is the order the detail page draws
/// its rows in. The card grows into that page, so a row in a different place
/// on the two moved on the first frame of the transition and back on the last.
/// It used to be cpu, mem, disk, extra, net: a swap was drawn after the disk
/// on the card and before it on the page, and a GPU before the network on the
/// card and after it on the page. The cost is that the disk or the network is
/// one row lower on a card whose varying reading comes before it.
///
/// The network counts as taken before [_extra] is asked. It did not, so a
/// machine reporting nothing else got it twice and a `more` of -1 — every
/// swapless machine on its first poll, before disk I/O has a second sample.
ServerCardReadings serverCardReadings(ServerState srv) {
  final all = serverMetrics(srv);
  final kinds = {
    for (final m in all)
      if (_kAlwaysShown.contains(m.kind)) m.kind,
  };
  if (_extra(all, kinds) case final extra?) kinds.add(extra.kind);

  final shown = [
    for (final m in all)
      if (kinds.contains(m.kind)) m,
  ];
  return (shown: shown, all: all);
}

/// Lightweight alert summary produced without allocating history snapshots or
/// formatting non-alert metrics.
typedef ServerAlertSummary = ({
  ServerMetricKind kind,
  String label,
  String value,
});

/// Returns the first metric currently past its alert threshold in display
/// order, or null when no metric is over threshold.
///
/// Matches `serverMetrics(srv).firstWhereOrNull((m) => m.over)` without
/// copying history buffers or formatting unrelated metrics.
ServerAlertSummary? serverFirstOverAlert(ServerStatus ss) {
  final cpu = ss.cpu.usedPercent(coreIdx: 0);
  if (cpu != null && cpu >= kServerAlertPercent) {
    final desc = serverMetricDescriptor(ServerMetricKind.cpu);
    return (
      kind: ServerMetricKind.cpu,
      label: desc.label,
      value: ReadingFmt.pct(cpu),
    );
  }
  if (ss.mem.usedPercent case final ratio?) {
    final used = ratio * 100;
    if (used >= kServerAlertPercent) {
      final desc = serverMetricDescriptor(ServerMetricKind.mem);
      return (
        kind: ServerMetricKind.mem,
        label: desc.label,
        value: ReadingFmt.pct(used),
      );
    }
  }
  if (ss.swap.total > 0) {
    final used = ss.swap.usedPercent * 100;
    if (used >= kServerAlertPercent) {
      final desc = serverMetricDescriptor(ServerMetricKind.swap);
      return (
        kind: ServerMetricKind.swap,
        label: desc.label,
        value: ReadingFmt.pct(used),
      );
    }
  }
  if (ss.diskUsage case final usage?) {
    final used = usage.usedPercent;
    if (used >= kServerAlertPercent) {
      final desc = serverMetricDescriptor(ServerMetricKind.disk);
      return (
        kind: ServerMetricKind.disk,
        label: desc.label,
        value: ReadingFmt.pct(used),
      );
    }
  }
  if (busiestGpu(ss) case final gpu?) {
    final used = gpu.utilization;
    if (used != null && used >= kServerAlertPercent) {
      final desc = serverMetricDescriptor(ServerMetricKind.gpu);
      return (
        kind: ServerMetricKind.gpu,
        label: desc.label,
        value: ReadingFmt.pct(used),
      );
    }
  }
  if (ss.batteries.firstOrNull case final battery?) {
    final percent = battery.percent?.toDouble();
    if (percent != null &&
        percent <= kServerBatteryLowPercent &&
        battery.status == BatteryStatus.discharging) {
      final desc = serverMetricDescriptor(ServerMetricKind.battery);
      return (
        kind: ServerMetricKind.battery,
        label: desc.label,
        value: ReadingFmt.pct(percent),
      );
    }
  }
  return null;
}

/// Zero-allocation check for whether any metric in [ss] is over its threshold.
bool serverHasOverMetric(ServerStatus ss) {
  final cpu = ss.cpu.usedPercent(coreIdx: 0);
  if (cpu != null && cpu >= kServerAlertPercent) return true;
  if (ss.mem.usedPercent case final ratio?) {
    if (ratio * 100 >= kServerAlertPercent) return true;
  }
  if (ss.swap.total > 0 && ss.swap.usedPercent * 100 >= kServerAlertPercent) {
    return true;
  }
  if (ss.diskUsage case final usage?) {
    if (usage.usedPercent >= kServerAlertPercent) return true;
  }
  if (busiestGpu(ss) case final gpu?) {
    final used = gpu.utilization;
    if (used != null && used >= kServerAlertPercent) return true;
  }
  if (ss.batteries.firstOrNull case final battery?) {
    final percent = battery.percent?.toDouble();
    if (percent != null &&
        percent <= kServerBatteryLowPercent &&
        battery.status == BatteryStatus.discharging) {
      return true;
    }
  }
  return false;
}

/// Returns the status color used by server indicators.
///
/// [readings] can be supplied when the caller already has computed readings.
Color serverStateDot(ServerState srv, {ServerCardReadings? readings}) =>
    switch (srv.conn) {
      ServerConn.finished =>
        (readings != null
                ? readings.all.any((m) => m.over)
                : serverHasOverMetric(srv.status))
            ? StatePalette.warn
            : StatePalette.running,
      ServerConn.failed => StatePalette.failed,
      ServerConn.connecting ||
      ServerConn.connected ||
      ServerConn.loading => StatePalette.warn,
      ServerConn.disconnected => StatePalette.idle,
    };

/// One stretch of a tile's pressure bar: how much of the bar it takes, which
/// reading it is, and whether that reading is over its line.
typedef ServerPressureSegment = ({
  double share,
  ServerMetricKind kind,
  bool over,
});

/// How much of the bar memory and disk are allowed, against the CPU's whole.
///
/// Not a judgement about which matters — it is that the three do not vary
/// alike. A working machine sits at 60% memory and 70% disk all day while its
/// CPU moves between 2% and 90%, so at equal weight every tile on a screen
/// would be two thirds full before anything happened, and the one thing that
/// changes would be the hardest part of the bar to see.
const kPressureShare = 0.5;

/// Which readings the bar is made of, in the order they are laid end to end,
/// and how much of it each is allowed.
const _kPressureWeights = {
  ServerMetricKind.cpu: 1.0,
  ServerMetricKind.mem: kPressureShare,
  ServerMetricKind.disk: kPressureShare,
};

/// The readings [serverPressure] draws, in its order.
///
/// For a line in the list, which has room to name them and give their numbers
/// beside the bar: it has to name the same ones, in the same order.
Iterable<ServerMetricKind> get serverPressureKinds => _kPressureWeights.keys;

/// Everything a machine is carrying, as stretches of one bar.
///
/// A tile is 44 points and has room for one bar, so the question is which
/// reading gets it — and the answer is that none of them does. What a wall of
/// a hundred tiles is read for is which machine is under load, and one reading
/// cannot say that: a box at 4% CPU with a full disk is not idle.
///
/// The shares add up to how busy the machine is and may pass 1, which is a
/// machine carrying everything at once; the bar clips there. That is the
/// reading it deserves — full is full, and a view whose question is "which one
/// is under load" does not owe a distinction between loaded and more loaded.
///
/// A reading the machine does not report, or reports as a rate rather than a
/// share, takes no room: only a reading with a full to be a share *of* can be
/// a length here.
List<ServerPressureSegment> serverPressure(ServerCardReadings? readings) =>
    pressureOf(
      (kind) => readings?.all.firstWhereOrNull((m) => m.kind == kind)?.percent,
    );

/// The same bar from shares that are not one machine's readings: what a whole
/// list adds up to, for the strip over it.
///
/// [share] answers 0 to 1 for each of [serverPressureKinds], or null for one
/// there is nothing to say about. One definition of the weights, the order
/// and the line a reading is over, so a bar over the list and the bars in it
/// are the same reading at two scales.
List<ServerPressureSegment> pressureOf(
  double? Function(ServerMetricKind kind) share,
) {
  final out = <ServerPressureSegment>[];
  for (final MapEntry(key: kind, value: weight) in _kPressureWeights.entries) {
    final percent = share(kind);
    if (percent == null || percent <= 0) continue;
    out.add((
      share: percent.clamp(0.0, 1.0) * weight,
      kind: kind,
      // [ServerMetric.over], which is this same comparison.
      over: percent * 100 >= kServerAlertPercent,
    ));
  }
  return out;
}

/// The one slot that is not the same on every card.
///
/// Ranked the way someone scanning a list would rank it: whatever is over the
/// line first, because that is the reason this machine is worth a look; then
/// what this machine has and most do not, because a row saying the same thing
/// as its neighbours' is a row that could have been anything; and otherwise
/// what every machine has left over.
ServerMetric? _extra(List<ServerMetric> all, Set<ServerMetricKind> taken) {
  final free = all.where((m) => !taken.contains(m.kind)).toList();
  if (free.isEmpty) return null;

  if (free.firstWhereOrNull((m) => m.over) case final over?) return over;

  const rare = [
    ServerMetricKind.gpu,
    ServerMetricKind.battery,
    ServerMetricKind.temp,
  ];
  for (final kind in rare) {
    if (free.firstWhereOrNull((m) => m.kind == kind) case final m?) return m;
  }

  const common = [ServerMetricKind.diskIo, ServerMetricKind.swap];
  for (final kind in common) {
    if (free.firstWhereOrNull((m) => m.kind == kind) case final m?) return m;
  }
  return free.first;
}

/// Canonical label and icon for a [ServerMetricKind], shared by cards and
/// detail rows so both always name each reading identically.
({String label, IconData icon}) serverMetricDescriptor(ServerMetricKind kind) =>
    switch (kind) {
      ServerMetricKind.cpu => (label: 'CPU', icon: ServerDetailCards.cpu.icon),
      ServerMetricKind.mem => (
        label: libL10n.memory,
        icon: ServerDetailCards.mem.icon,
      ),
      ServerMetricKind.swap => (
        label: 'Swap',
        icon: ServerDetailCards.swap.icon,
      ),
      ServerMetricKind.disk => (
        label: libL10n.disk,
        icon: ServerDetailCards.disk.icon,
      ),
      ServerMetricKind.diskIo => (
        label: l10n.diskIo,
        icon: MingCute.transfer_3_line,
      ),
      ServerMetricKind.netSpeed => (
        label: l10n.netSpeed,
        icon: ServerDetailCards.net.icon,
      ),
      ServerMetricKind.netTraffic => (
        label: libL10n.traffic,
        icon: kNetTrafficIcon,
      ),
      ServerMetricKind.gpu => (label: 'GPU', icon: ServerDetailCards.gpu.icon),
      ServerMetricKind.temp => (
        label: libL10n.temperature,
        icon: ServerDetailCards.temp.icon,
      ),
      ServerMetricKind.battery => (
        label: libL10n.battery,
        icon: ServerDetailCards.battery.icon,
      ),
    };

/// Every reading [srv] currently reports, in display order.
List<ServerMetric> serverMetrics(ServerState srv) {
  final ss = srv.status;
  final h = ss.history;
  final times = h.timeSnapshot;
  final out = <ServerMetric>[];

  void addMetric(
    ServerMetricKind kind, {
    required String value,
    required String note,
    required String bigNote,
    required List<double?> samples,
    required String Function(double) format,
    double? percent,
    bool binary = false,
    bool? over,
  }) {
    final desc = serverMetricDescriptor(kind);
    out.add(
      ServerMetric(
        kind: kind,
        label: desc.label,
        icon: desc.icon,
        value: value,
        note: note,
        bigNote: bigNote,
        percent: percent,
        samples: samples,
        times: times,
        format: format,
        binary: binary,
        over: over,
      ),
    );
  }

  // Always present, even before the first sample: every machine has a CPU, so
  // an absent row would say this one does not rather than that nothing has
  // been measured yet — which is what the dash says.
  final cpu = ss.cpu.usedPercent(coreIdx: 0);
  addMetric(
    ServerMetricKind.cpu,
    value: ReadingFmt.pct(cpu),
    note: cpuNote(ss),
    bigNote: '${ReadingFmt.pct(ss.cpu.idle)} idle',
    percent: cpu == null ? null : cpu / 100,
    samples: h.cpuSnapshot,
    format: ReadingFmt.pct,
  );

  if (ss.mem.usedPercent case final ratio?) {
    final used = ratio * 100;
    addMetric(
      ServerMetricKind.mem,
      value: ReadingFmt.pct(used),
      note:
          '${(ss.mem.used * 1024).bytes2Str} / '
          '${(ss.mem.total * 1024).bytes2Str}',
      bigNote: l10n.ofFmt((ss.mem.total * 1024).bytes2Str),
      percent: used / 100,
      samples: h.memSnapshot,
      format: ReadingFmt.pct,
    );
  }

  if (ss.swap.total > 0) {
    final used = ss.swap.usedPercent * 100;
    addMetric(
      ServerMetricKind.swap,
      value: ReadingFmt.pct(used),
      note: l10n.ofFmt((ss.swap.total * 1024).bytes2Str),
      bigNote: l10n.ofFmt((ss.swap.total * 1024).bytes2Str),
      percent: used / 100,
      samples: h.swapSnapshot,
      format: ReadingFmt.pct,
    );
  }

  if (ss.diskUsage case final usage?) {
    final used = usage.usedPercent;
    addMetric(
      ServerMetricKind.disk,
      value: ReadingFmt.pct(used),
      note: '${usage.used.kb2Str} / ${usage.size.kb2Str}',
      bigNote: l10n.ofFmt(usage.size.kb2Str),
      percent: used / 100,
      samples: h.diskSnapshot,
      format: ReadingFmt.pct,
    );
  }

  final (read, write) = ss.diskIO.allSpeedBytes;
  if (read != null || write != null) {
    addMetric(
      ServerMetricKind.diskIo,
      value: ReadingFmt.rate(write),
      note: '${ReadingFmt.rate(read)} ${l10n.read}',
      bigNote: '${l10n.write} · ${ReadingFmt.rate(read)} ${l10n.read}',
      samples: h.diskWriteSnapshot,
      format: ReadingFmt.rateAxis,
      binary: true,
    );
  }

  final ns = ss.netSpeed;
  if (ns.devices.isNotEmpty) {
    final rx = ns.speedInBytesOf();
    final tx = ns.speedOutBytesOf();
    addMetric(
      ServerMetricKind.netSpeed,
      value: '↑ ${ReadingFmt.rate(tx)}',
      note: '↑ ${ReadingFmt.rate(tx)} · ↓ ${ReadingFmt.rate(rx)}',
      bigNote: '↓ ${ReadingFmt.rate(rx)}',
      samples: h.netTxSnapshot,
      format: ReadingFmt.rateAxis,
      binary: true,
    );

    final rxTotal = ns.sizeInBytesOf()?.toDouble();
    final txTotal = ns.sizeOutBytesOf()?.toDouble();
    addMetric(
      ServerMetricKind.netTraffic,
      value: '↑ ${ReadingFmt.size(txTotal)}',
      note: '↑ ${ReadingFmt.size(txTotal)} · ↓ ${ReadingFmt.size(rxTotal)}',
      bigNote: '↓ ${ReadingFmt.size(rxTotal)}',
      samples: h.netTxCumulativeSnapshot,
      format: ReadingFmt.sizeAxis,
      binary: true,
    );
  }

  if (busiestGpu(ss) case final gpu?) {
    final used = gpu.utilization;
    addMetric(
      ServerMetricKind.gpu,
      value: ReadingFmt.pct(used),
      note: gpu.name,
      bigNote: gpu.name,
      percent: used == null ? null : used / 100,
      samples: h.gpuSnapshot,
      format: ReadingFmt.pct,
    );
  }

  if (hottestSensor(ss) case (final sensor, final celsius)) {
    addMetric(
      ServerMetricKind.temp,
      value: ReadingFmt.temp(celsius),
      note: sensor,
      bigNote: sensor,
      samples: h.tempSnapshot,
      format: ReadingFmt.temp,
    );
  }

  // The first battery, not every one: a laptop has one, and a host reporting
  // several is reporting its mouse and its keyboard.
  if (ss.batteries.firstOrNull case final battery?) {
    final percent = battery.percent?.toDouble();
    addMetric(
      ServerMetricKind.battery,
      value: ReadingFmt.pct(percent),
      note: [battery.status.name, ?battery.name].join(' · '),
      bigNote: battery.status.name,
      percent: percent == null ? null : percent / 100,
      // Full is where a battery should be. Low is only trouble while it is
      // what the machine runs on.
      over:
          percent != null &&
          percent <= kServerBatteryLowPercent &&
          battery.status == BatteryStatus.discharging,
      samples: h.batterySnapshot,
      format: ReadingFmt.pct,
    );
  }

  return out;
}

/// The CPU's model and how many threads it runs, as `Xeon E5 ×8`.
///
/// The threads are `Cpus.coresCount`: the logical processors, which is what
/// the usage is spread over.
String cpuNote(ServerStatus ss) {
  final cores = ss.cpu.coresCount;
  return [
    ?ss.cpu.brand.keys.firstOrNull,
    if (cores > 0) '×$cores',
  ].join(' ');
}

/// The GPU carrying the most work — the one the row reads, and the one the
/// detail's GPU card leads with. Null on a host with no GPU at all; the first
/// card on one whose driver reports no utilisation.
GpuItem? busiestGpu(ServerStatus ss) {
  GpuItem? top;
  for (final gpu in ss.gpus) {
    if (top == null || (gpu.utilization ?? -1) > (top.utilization ?? -1)) {
      top = gpu;
    }
  }
  return top;
}

/// The sensor the temperature row reads: the hottest, which is the one that
/// will be a problem. Null on a host whose sensors have no reading yet.
(String, double)? hottestSensor(ServerStatus ss) {
  String? name;
  double? top;
  for (final device in ss.temps.devices) {
    final value = ss.temps.get(device);
    if (value == null) continue;
    if (top == null || value > top) {
      name = device;
      top = value;
    }
  }
  return name == null || top == null ? null : (name, top);
}
