import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/service/self_addr.dart';
import 'package:server_box/data/model/app/scripts/cmd_types.dart';
import 'package:server_box/data/model/server/block_device.dart';
import 'package:server_box/data/model/server/server.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/status/conn.dart';
import 'package:server_box/data/model/server/status/disk.dart';
import 'package:server_box/data/model/server/status/disk_smart.dart';
import 'package:server_box/data/model/server/status/gpu.dart';
import 'package:server_box/data/model/server/status/sensors.dart';
import 'package:server_box/data/model/server/system.dart';
import 'package:server_box/data/model/virt/virt.dart';
import 'package:server_box/data/provider/server/metric.dart';
import 'package:server_box/data/provider/server/reading_fmt.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/res/chart_palette.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/src/rust/api/parser.dart' show gpuPowerDrawWatts;
import 'package:server_box/view/page/server/card/style.dart';
import 'package:server_box/view/page/server/chart.dart';
import 'package:server_box/view/page/server/detail/info_card.dart';
import 'package:server_box/view/page/server/detail/metric_model.dart';
import 'package:server_box/view/widget/built_from.dart';
import 'package:server_box/view/widget/edge_fade_scroll.dart';

/// Whether the detail telemetry area draws one large focused chart or a 2×2
/// multi-chart comparison matrix.
enum DetailChartMode { focus, matrix }

/// Subsystem category filter for Crisp's editorial detail layout.
enum CrispSubsystemTab { all, compute, storage, network, hardware }

/// Per-server focused metric on [ServerDetailPage], seeded from
/// [ServerPromoted] so card and detail stay aligned.
final detailFocusProvider = NotifierProvider.autoDispose
    .family<DetailFocusNotifier, ServerMetricKind, String>(
      DetailFocusNotifier.new,
    );

final class DetailFocusNotifier extends Notifier<ServerMetricKind> {
  DetailFocusNotifier(this.serverId);

  final String serverId;

  @override
  ServerMetricKind build() {
    final listenable = Stores.setting.serverCardMetric.listenable();
    void onExternalChange() {
      final next = ServerPromoted.of(serverId) ?? ServerMetricKind.cpu;
      if (state != next) state = next;
    }

    listenable.addListener(onExternalChange);
    ref.onDispose(() => listenable.removeListener(onExternalChange));
    return ServerPromoted.of(serverId) ?? ServerMetricKind.cpu;
  }

  void select(ServerMetricKind kind) {
    ServerPromoted.put(serverId, kind);
    state = kind;
  }
}

/// Per-server chart mode (`Focus` vs `2×2` matrix).
final detailChartModeProvider = NotifierProvider.autoDispose
    .family<DetailChartModeNotifier, DetailChartMode, String>(
      DetailChartModeNotifier.new,
    );

final class DetailChartModeNotifier extends Notifier<DetailChartMode> {
  DetailChartModeNotifier(this.serverId);

  final String serverId;

  @override
  DetailChartMode build() => DetailChartMode.focus;

  void setMode(DetailChartMode mode) => state = mode;
}

/// Per-server active history range (`Live`, `1h`, `24h`, `7d`, ...), or `null`
/// when a custom date/time range is active, so the wide top bar and
/// [ServerDetailPage] stay synchronized.
final detailRangeProvider = NotifierProvider.autoDispose
    .family<DetailRangeNotifier, HistoryRange?, String>(
      DetailRangeNotifier.new,
    );

final class DetailRangeNotifier extends Notifier<HistoryRange?> {
  DetailRangeNotifier(this.serverId);

  final String serverId;

  @override
  HistoryRange? build() => HistoryRange.live;

  /// Picking the window already on still notifies: it is how a failed request
  /// is asked again.
  @override
  bool updateShouldNotify(HistoryRange? previous, HistoryRange? next) => true;

  void select(HistoryRange? range) => state = range;
}

/// Request counter incremented by the wide top bar's custom-range calendar
/// button so [ServerDetailPage] opens its range picker sheet.
final detailRangePickerRequestProvider = NotifierProvider.autoDispose
    .family<DetailRangePickerRequestNotifier, int, String>(
      DetailRangePickerRequestNotifier.new,
    );

final class DetailRangePickerRequestNotifier extends Notifier<int> {
  DetailRangePickerRequestNotifier(this.serverId);

  final String serverId;

  @override
  int build() => 0;

  void request() => state = state + 1;
}

/// Whether a window this wide has room in the split pane's top bar for the
/// `Focus | 2×2` and range pills; asked by the tab once for both the bar and
/// [ServerDetailPage.barHostsControls].
bool serverDetailTopBarHasControls(BuildContext context) {
  final width = MediaQuery.sizeOf(context).width;
  final scale = (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(
    1.0,
    1.5,
  );
  return width >= 920.0 * scale;
}

/// Per-server active subsystem filter tab in Crisp layout.
final detailCrispTabProvider = NotifierProvider.autoDispose
    .family<DetailCrispTabNotifier, CrispSubsystemTab, String>(
      DetailCrispTabNotifier.new,
    );

final class DetailCrispTabNotifier extends Notifier<CrispSubsystemTab> {
  DetailCrispTabNotifier(this.serverId);

  final String serverId;

  @override
  CrispSubsystemTab build() => CrispSubsystemTab.all;

  void select(CrispSubsystemTab tab) => state = tab;
}

/// Compact top host identity strip surfacing live transport/latency, OS,
/// kernel, uptime, and a masked public IP quick toggle right above telemetry.
class DetailHostStrip extends StatelessWidget {
  const DetailHostStrip({
    super.key,
    required this.srv,
    required this.style,
  });

  final ServerState srv;
  final StatusLayoutStyle style;

  @override
  Widget build(BuildContext context) {
    final ss = srv.status;
    final os = ss.more[StatusCmdType.sys];
    final uptime = ss.more[StatusCmdType.uptime];
    final host = ss.more[StatusCmdType.host];
    final publicIp = SelfAddr.pick(ss.ips)?.address;
    final transport = switch (srv.spi.transport) {
      ServerTransport.monitorHttp => 'monitor',
      ServerTransport.ssh => 'SSH',
      ServerTransport.local => 'localhost',
    };
    final latency = srv.latencyMs;

    final facts = <String>[
      if (os != null && os.isNotEmpty) os,
      if (host != null && host.isNotEmpty && host != srv.spi.name) host,
      if (uptime != null && uptime.isNotEmpty) uptime,
      if (srv.agentVersion case final v?) '$transport v$v' else transport,
    ];
    if (facts.isEmpty && latency == null && publicIp == null) {
      return UIs.placeholder;
    }

    final scheme = Theme.of(context).colorScheme;
    final isCrisp = style == StatusLayoutStyle.crisp;
    final hairline = scheme.outlineVariant.withValues(alpha: 0.48);
    final stale = serverStaleSince(srv) != null;
    final statusColor = stale ? StatePalette.warn : StatePalette.running;

    final latencyBadge = latency == null
        ? null
        : Container(
            padding: isCrisp
                ? EdgeInsets.zero
                : const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: isCrisp
                ? null
                : BoxDecoration(
                    color: statusColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(30),
                  ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: statusColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  '${latency}ms',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: statusColor,
                    fontFeatures: kTabularFigures,
                  ),
                ),
              ],
            ),
          );

    final row = Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 10,
      runSpacing: 6,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            ?latencyBadge,
            if (facts.isNotEmpty)
              Text(
                facts.join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: UIs.text12Grey.copyWith(fontFeatures: kTabularFigures),
              ),
          ],
        ),
        if (publicIp != null)
          Container(
            padding: const EdgeInsets.only(left: 8, right: 2),
            decoration: BoxDecoration(
              color: isCrisp
                  ? Colors.transparent
                  : scheme.surfaceContainerHighest.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(isCrisp ? 7 : 30),
              border: isCrisp ? Border.all(color: hairline, width: 0.8) : null,
            ),
            child: SecretText(publicIp),
          ),
      ],
    );

    if (isCrisp) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(4, 2, 4, 10),
        child: row,
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 0, 2, 10),
      child: row,
    );
  }
}

/// Bento 4-up live KPI strip (4 columns on desktop, 2×2 on tablet/phone).
/// Clicking any tile promotes that metric into the main focus chart.
class BentoKpiStrip extends StatelessWidget {
  const BentoKpiStrip({
    super.key,
    required this.metrics,
    required this.selected,
    required this.onSelect,
    this.status,
    this.staleAt,
  });

  final List<DetailMetric> metrics;
  final ServerMetricKind selected;
  final ValueChanged<ServerMetricKind> onSelect;
  final ServerStatus? status;
  final DateTime? staleAt;

  static List<DetailMetric> pickTop4(List<DetailMetric> views) {
    final byKind = {for (final m in views) m.kind: m};
    final order = <ServerMetricKind>[
      ServerMetricKind.cpu,
      ServerMetricKind.mem,
      if (byKind.containsKey(ServerMetricKind.gpu))
        ServerMetricKind.gpu
      else if (byKind.containsKey(ServerMetricKind.diskIo))
        ServerMetricKind.diskIo
      else
        ServerMetricKind.disk,
      ServerMetricKind.netSpeed,
    ];
    final out = <DetailMetric>[
      for (final k in order) ?byKind[k],
    ];
    for (final m in views) {
      if (out.length >= 4) break;
      if (!out.any((e) => e.kind == m.kind)) out.add(m);
    }
    return out.take(4).toList();
  }

  String _kpiLabel(DetailMetric m) {
    final ss = status;
    if (m.kind == ServerMetricKind.gpu && ss != null && ss.gpus.length > 1) {
      return 'GPU ×${ss.gpus.length}';
    }
    return m.label.toUpperCase();
  }

  String _kpiSubtitle(DetailMetric m, String? staleClock) {
    if (m.error != null) return m.note;
    if (staleClock != null) return staleClock;
    final ss = status;
    if (ss != null) {
      switch (m.kind) {
        case ServerMetricKind.cpu:
          final cores = ss.cpu.coresCount;
          final load = ss.loadAvg;
          if (load != null && load.isNotEmpty && load.first.isFinite) {
            return [
              if (cores > 0) '${cores}t',
              'Load ${load.first.toStringAsFixed(2)}',
            ].join(' · ');
          }
          break;
        case ServerMetricKind.mem:
          final mem = ss.mem;
          if (mem.total > 0) {
            final avail = (mem.avail == 0 ? mem.free : mem.avail).clamp(
              0,
              mem.total,
            );
            final used = (mem.total - avail).clamp(0, mem.total);
            final freeShare = avail >= mem.free
                ? mem.free.clamp(0, avail)
                : avail;
            final cache = (avail - freeShare).clamp(0, avail);
            final usedStr = (used * 1024).bytes2Str;
            final totalStr = (mem.total * 1024).bytes2Str;
            return [
              '$usedStr/$totalStr',
              if (cache > 0) 'Cache ${(cache * 1024).bytes2Str}',
            ].join(' · ');
          }
          break;
        case ServerMetricKind.gpu:
          if (ss.gpus.isNotEmpty) {
            var vramUsed = 0;
            var vramTotal = 0;
            String? unit;
            var unitConsistent = true;
            var wattsSum = 0.0;
            var hasWatts = false;
            for (final g in ss.gpus) {
              if (g.memory case final gm?
                  when gm.used >= 0 && gm.total > 0) {
                if (unit == null) {
                  unit = gm.unit;
                } else if (unit != gm.unit) {
                  unitConsistent = false;
                }
                if (unitConsistent) {
                  vramUsed += gm.used;
                  vramTotal += gm.total;
                }
              }
              if (g.power case final p?) {
                if (gpuPowerDrawWatts(power: p) case final w?) {
                  wattsSum += w;
                  hasWatts = true;
                }
              }
            }
            final parts = <String>[
              if (unitConsistent && vramTotal > 0)
                'VRAM $vramUsed/$vramTotal${unit == null || unit.isEmpty ? '' : ' $unit'}',
              if (hasWatts) '${wattsSum.round()}W',
            ];
            if (parts.isNotEmpty) return parts.join(' · ');
          }
          break;
        case ServerMetricKind.diskIo:
          if (ss.disk.isNotEmpty) {
            final base = m.bigNote.isNotEmpty ? m.bigNote : m.note;
            return [
              if (base.isNotEmpty) base,
              '${ss.disk.length} mounts',
            ].join(' · ');
          }
          break;
        case ServerMetricKind.netSpeed:
          final estab = ss.tcpStates
              .firstWhereOrNull((e) => e.state == 'ESTAB')
              ?.count;
          if (estab != null && estab > 0) {
            final base = m.bigNote.isNotEmpty ? m.bigNote : m.note;
            return [
              if (base.isNotEmpty) base,
              '$estab ESTAB',
            ].join(' · ');
          }
          break;
        default:
          break;
      }
    }
    return m.bigNote.isNotEmpty ? m.bigNote : m.note;
  }

  static Color _sparkColor(
    DetailMetric m,
    ColorScheme scheme,
    DateTime? staleAt,
    Color? fallback,
  ) {
    if (m.error != null) return scheme.error;
    if (staleAt != null) return StatePalette.idle;
    return switch (m.kind) {
      ServerMetricKind.cpu => const Color(0xFF4F46E5),
      ServerMetricKind.mem => const Color(0xFF22C55E),
      ServerMetricKind.gpu =>
        (m.percent != null && m.percent! * 100 >= kServerAlertPercent)
            ? const Color(0xFFF59E0B)
            : const Color(0xFF22C55E),
      ServerMetricKind.netSpeed ||
      ServerMetricKind.netTraffic => const Color(0xFF9333EA),
      _ => fallback ?? ChartPalette.accent,
    };
  }

  @override
  Widget build(BuildContext context) {
    final items = pickTop4(metrics);
    if (items.isEmpty) return UIs.placeholder;
    final scheme = Theme.of(context).colorScheme;
    final staleClock = staleAt == null
        ? null
        : l10n.atTimeFmt(ReadingFmt.clock(staleAt!.millisecondsSinceEpoch));

    Widget tile(DetailMetric m) {
      final active = m.kind == selected;
      final primarySeries = m.series.firstOrNull;
      final samples =
          m.sparkSamples ?? primarySeries?.values ?? const <double?>[];
      final hasSpark = MiniSparkline.hasDrawableSamples(samples, 24);
      final lineColor = _sparkColor(m, scheme, staleAt, primarySeries?.color);
      final sub = _kpiSubtitle(m, staleClock);

      return Semantics(
        button: true,
        selected: active,
        label: '${m.label} ${m.value}',
        child: CardX(
          radius: BorderRadius.circular(14),
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: active
                    ? scheme.primary
                    : scheme.outlineVariant.withValues(alpha: 0.28),
                width: active ? 1.4 : 0.9,
              ),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => onSelect(m.kind),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 11, 14, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _kpiLabel(m),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        height: 1.25,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                        color: scheme.outline,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      m.value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 24,
                        height: 1.08,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.4,
                        color: m.error != null
                            ? scheme.error
                            : staleAt != null
                            ? UIs.textGrey.color
                            : scheme.onSurface,
                        fontFeatures: kTabularFigures,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      sub.isEmpty ? ' ' : sub,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: m.error != null
                          ? UIs.text11Grey.copyWith(color: scheme.error)
                          : UIs.text11Grey.copyWith(
                              fontFeatures: kTabularFigures,
                            ),
                    ),
                    const SizedBox(height: 7),
                    if (hasSpark)
                      SizedBox(
                        height: 28,
                        child: MiniSparkline(
                          samples: samples,
                          color: lineColor,
                          strokeWidth: 1.75,
                          fill: true,
                          showEndDot: false,
                          maxSamples: 24,
                          ceiling: m.format == ReadingFmt.pct ? 100.0 : null,
                        ),
                      )
                    else if (m.percent case final p?)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: MiniProgressBar(
                          value: p,
                          height: 4,
                          over: p * 100 >= kServerAlertPercent,
                          stale: staleAt != null,
                          color: lineColor,
                        ),
                      )
                    else
                      const SizedBox(height: 28),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (_, cons) {
        final fourCols = cons.maxWidth >= 680;
        if (fourCols) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (i, m) in items.indexed) ...[
                if (i > 0) const SizedBox(width: 9),
                Expanded(child: tile(m)),
              ],
            ],
          );
        }
        final rows = <Widget>[];
        for (var i = 0; i < items.length; i += 2) {
          final second = i + 1 < items.length ? items[i + 1] : null;
          rows.add(
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: tile(items[i])),
                const SizedBox(width: 8),
                if (second != null)
                  Expanded(child: tile(second))
                else
                  const Expanded(child: SizedBox.shrink()),
              ],
            ),
          );
          if (i + 2 < items.length) rows.add(const SizedBox(height: 8));
        }
        return Column(children: rows);
      },
    );
  }
}

/// Horizontal metric selector pills inside the focus chart header so every
/// metric reported by the host (including Swap, Disk, Temp, Battery, Net
/// Traffic) is 1 tap away without stacking 9 full-width rows underneath.
class DetailMetricPills extends StatelessWidget {
  const DetailMetricPills({
    super.key,
    required this.metrics,
    required this.selected,
    required this.style,
    required this.onSelect,
    this.showValues = true,
  });

  final List<DetailMetric> metrics;
  final ServerMetricKind selected;
  final StatusLayoutStyle style;
  final ValueChanged<ServerMetricKind> onSelect;
  final bool showValues;

  static String shortLabelOf(ServerMetricKind kind) => switch (kind) {
    ServerMetricKind.cpu => 'CPU',
    ServerMetricKind.mem => 'MEM',
    ServerMetricKind.swap => 'SWAP',
    ServerMetricKind.disk => 'DISK',
    ServerMetricKind.diskIo => 'I/O',
    ServerMetricKind.netSpeed => 'NET',
    ServerMetricKind.netTraffic => 'TRAF',
    ServerMetricKind.gpu => 'GPU',
    ServerMetricKind.temp => 'TEMP',
    ServerMetricKind.battery => 'BAT',
  };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isCrisp = style == StatusLayoutStyle.crisp;
    final hairline = scheme.outlineVariant.withValues(alpha: 0.48);

    return EdgeFadeScroll(
      builder: (_, controller) => SingleChildScrollView(
        controller: controller,
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final (i, m) in metrics.indexed) ...[
              if (i > 0) const SizedBox(width: 5),
              _pill(m, scheme, isCrisp, hairline),
            ],
          ],
        ),
      ),
    );
  }

  Widget _pill(
    DetailMetric m,
    ColorScheme scheme,
    bool isCrisp,
    Color hairline,
  ) {
    final active = m.kind == selected;
    final radius = BorderRadius.circular(isCrisp ? 6 : 30);
    return Semantics(
      button: true,
      selected: active,
      label: '${m.label} ${m.value}',
      child: Material(
        color: active
            ? scheme.primary.withValues(alpha: isCrisp ? 0.14 : 0.16)
            : (isCrisp
                  ? Colors.transparent
                  : scheme.surfaceContainerHighest.withValues(alpha: 0.55)),
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: active
                ? scheme.primary.withValues(alpha: 0.55)
                : (isCrisp ? hairline : Colors.transparent),
            width: 0.8,
          ),
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: () => onSelect(m.kind),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.5, vertical: 4.5),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  showValues ? m.label : shortLabelOf(m.kind),
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                    color: m.error != null
                        ? scheme.error
                        : (active ? scheme.primary : scheme.onSurfaceVariant),
                  ),
                ),
                if (m.error != null) ...[
                  const SizedBox(width: 4),
                  Icon(Icons.error_outline, size: 13, color: scheme.error),
                ] else if (showValues) ...[
                  const SizedBox(width: 5),
                  Text(
                    m.value,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: active ? scheme.primary : scheme.outline,
                      fontFeatures: kTabularFigures,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Compact single-chart / 2×2 chart mode toggle shown beside the range selector.
class DetailChartModeToggle extends StatelessWidget {
  const DetailChartModeToggle({
    super.key,
    required this.mode,
    required this.style,
    required this.onChanged,
  });

  final DetailChartMode mode;
  final StatusLayoutStyle style;
  final ValueChanged<DetailChartMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isCrisp = style == StatusLayoutStyle.crisp;
    final hairline = scheme.outlineVariant.withValues(alpha: 0.48);

    Widget btn(DetailChartMode target, IconData icon, String label) {
      final active = mode == target;
      final radius = BorderRadius.circular(isCrisp ? 6 : 30);
      return Semantics(
        button: true,
        selected: active,
        label: label,
        child: Tooltip(
          message: label,
          child: Material(
            color: active
                ? (isCrisp
                      ? scheme.primary.withValues(alpha: 0.14)
                      : scheme.secondaryContainer)
                : Colors.transparent,
            borderRadius: radius,
            child: InkWell(
              borderRadius: radius,
              onTap: () => onChanged(target),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                child: Icon(
                  icon,
                  size: 15,
                  color: active
                      ? (isCrisp ? scheme.primary : scheme.onSecondaryContainer)
                      : UIs.textGrey.color,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(2.5),
      decoration: BoxDecoration(
        color: isCrisp ? Colors.transparent : scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(isCrisp ? 8 : 30),
        border: isCrisp ? Border.all(color: hairline, width: 0.8) : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          btn(DetailChartMode.focus, Icons.show_chart_rounded, l10n.trayChart),
          const SizedBox(width: 2),
          btn(DetailChartMode.matrix, Icons.grid_view_rounded, '2×2'),
        ],
      ),
    );
  }
}

/// 2×2 multi-chart telemetry comparison matrix (collapses to 1 column when the
/// available main column width is under 540pt). Tapping a tile header or its
/// expand icon switches back to single-chart mode on that metric.
class DetailMatrixCharts extends StatelessWidget {
  const DetailMatrixCharts({
    super.key,
    required this.metrics,
    required this.window,
    required this.axisOf,
    required this.style,
    required this.onFocus,
    this.loading = false,
    this.neverSampled = false,
    this.isLiveRange = true,
    this.rangeLabel = '',
  });

  final List<DetailMetric> metrics;
  final MetricWindow window;
  final ({({int from, int to})? window, List<ChartBand> bands}) Function(
    DetailMetric,
  )
  axisOf;
  final StatusLayoutStyle style;
  final ValueChanged<ServerMetricKind> onFocus;
  final bool loading;
  final bool neverSampled;
  final bool isLiveRange;
  final String rangeLabel;

  /// Picks up to 4 representative metrics for simultaneous 2×2 observation:
  /// prioritizes metrics with chart data once loaded, preserving the canonical
  /// priority order (`cpu`, `mem`, `netSpeed`, `gpu`, `diskIo`, `disk`, `temp`,
  /// then remaining metrics) and filling any remaining slots with placeholders.
  static List<DetailMetric> pickMatrixMetrics(
    List<DetailMetric> views, {
    bool preferChartable = true,
  }) {
    final byKind = {for (final m in views) m.kind: m};
    const priority = <ServerMetricKind>[
      ServerMetricKind.cpu,
      ServerMetricKind.mem,
      ServerMetricKind.netSpeed,
      ServerMetricKind.gpu,
      ServerMetricKind.diskIo,
      ServerMetricKind.disk,
      ServerMetricKind.temp,
    ];
    final ordered = <DetailMetric>[
      for (final k in priority) ?byKind[k],
    ];
    for (final m in views) {
      if (!ordered.any((e) => e.kind == m.kind)) ordered.add(m);
    }
    if (!preferChartable) return ordered.take(4).toList();
    return [
      for (final m in ordered)
        if (m.hasChart) m,
      for (final m in ordered)
        if (!m.hasChart) m,
    ].take(4).toList();
  }

  @override
  Widget build(BuildContext context) {
    final chosen = pickMatrixMetrics(metrics, preferChartable: !loading);
    if (chosen.isEmpty) return UIs.placeholder;
    final isCrisp = style == StatusLayoutStyle.crisp;
    final scheme = Theme.of(context).colorScheme;
    final hairline = scheme.outlineVariant.withValues(alpha: 0.48);

    Widget noticeBox(String text, {bool waiting = false}) => SizedBox(
      height: 120,
      child: Column(
        children: [
          if (waiting)
            const LinearProgressIndicator(
              minHeight: 2.5,
              backgroundColor: Colors.transparent,
            ),
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text(
                  text,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: UIs.text11Grey,
                ),
              ),
            ),
          ),
        ],
      ),
    );

    Widget tile(DetailMetric m) {
      final axis = axisOf(m);
      final Widget chart;
      if (m.error case final err?) {
        chart = noticeBox(err);
      } else if (loading) {
        chart = noticeBox(l10n.loadingRangeFmt(rangeLabel), waiting: true);
      } else if (m.hasChart) {
        chart = RepaintBoundary(
          child: MetricChart(
            MetricChartSpec(
              series: m.series,
              format: m.format,
              times: window.times,
              window: axis.window,
              bands: axis.bands,
              binaryScale: m.binary,
              height: 120,
              fill: false,
              areaFill: !isCrisp,
              showEndDot: isCrisp,
            ),
          ),
        );
      } else if (neverSampled) {
        chart = noticeBox(l10n.waitingFirstSample, waiting: true);
      } else {
        chart = noticeBox(
          isLiveRange ? l10n.noHistoryYet : l10n.noStoredHistoryFor(m.label),
        );
      }

      final head = InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: () => onFocus(m.kind),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            children: [
              if (!isCrisp) ...[
                Icon(m.icon, size: 15, color: ChartPalette.accent),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: Text(
                  isCrisp ? m.label.toUpperCase() : m.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: isCrisp
                      ? TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                          color: scheme.outline,
                        )
                      : const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  m.value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: m.error != null ? scheme.error : scheme.onSurface,
                    fontFeatures: kTabularFigures,
                  ),
                ),
              ),
              const SizedBox(width: 2),
              IconButton(
                padding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
                style: IconButton.styleFrom(
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                iconSize: 15,
                tooltip: m.label,
                icon: Icon(Icons.open_in_full_rounded, color: scheme.outline),
                onPressed: () => onFocus(m.kind),
              ),
            ],
          ),
        ),
      );

      final inner = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          head,
          if (m.note.isNotEmpty)
            Text(
              m.note,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: UIs.text11Grey,
            ),
          const SizedBox(height: 4),
          chart,
        ],
      );

      if (isCrisp) {
        return Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
          decoration: BoxDecoration(
            border: Border(
              right: BorderSide(color: hairline, width: 0.8),
              bottom: BorderSide(color: hairline, width: 0.8),
            ),
          ),
          child: inner,
        );
      }

      return CardX(
        radius: BorderRadius.circular(14),
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: scheme.outlineVariant.withValues(alpha: 0.28),
              width: 0.9,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(13, 10, 13, 8),
            child: inner,
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (_, cons) {
        final twoCols = cons.maxWidth >= 540;
        if (!twoCols) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, m) in chosen.indexed) ...[
                if (i > 0 && !isCrisp) UIs.height7,
                if (isCrisp)
                  Container(
                    decoration: BoxDecoration(
                      border: Border(
                        top: i == 0
                            ? BorderSide(color: hairline, width: 0.8)
                            : BorderSide.none,
                        left: BorderSide(color: hairline, width: 0.8),
                      ),
                    ),
                    child: tile(m),
                  )
                else
                  tile(m),
              ],
            ],
          );
        }

        final rows = <Widget>[];
        for (var i = 0; i < chosen.length; i += 2) {
          final second = i + 1 < chosen.length ? chosen[i + 1] : null;
          rows.add(
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: tile(chosen[i])),
                if (!isCrisp) const SizedBox(width: 9),
                if (second != null)
                  Expanded(child: tile(second))
                else
                  const Expanded(child: SizedBox.shrink()),
              ],
            ),
          );
          if (!isCrisp && i + 2 < chosen.length) {
            rows.add(const SizedBox(height: 9));
          }
        }

        if (isCrisp) {
          return Container(
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: hairline, width: 0.8),
                left: BorderSide(color: hairline, width: 0.8),
              ),
            ),
            child: Column(children: rows),
          );
        }

        return Column(children: rows);
      },
    );
  }
}

/// Multi-segment proportional breakdown bars for CPU, Memory, and Swap, styled
/// for Bento or Crisp. Can render standalone or inline inside a focus card.
class DetailBreakdownSection extends StatelessWidget {
  const DetailBreakdownSection({
    super.key,
    required this.status,
    required this.style,
    this.embedded = false,
    this.onlyMetric,
  });

  final ServerStatus status;
  final StatusLayoutStyle style;

  /// When true, omits the outer [CardX] wrapper so this section can live
  /// cleanly inside a Bento focus or right-hand cores card.
  final bool embedded;

  /// Optional filter to show only CPU, Memory, or Swap breakdown.
  final ServerMetricKind? onlyMetric;

  static bool hasData(ServerStatus ss) =>
      (ss.cpu.user != null && ss.cpu.user!.isFinite) ||
      (ss.cpu.usedPercent() != null && ss.cpu.usedPercent()!.isFinite) ||
      ss.mem.total > 0 ||
      ss.swap.total > 0;

  static double? _finitePct(double? v) =>
      v != null && v.isFinite ? v.clamp(0.0, 100.0) : null;

  @override
  Widget build(BuildContext context) {
    if (!hasData(status)) return UIs.placeholder;

    final scheme = Theme.of(context).colorScheme;
    final isCrisp = style == StatusLayoutStyle.crisp;
    final cpu = status.cpu;
    final mem = status.mem;
    final swap = status.swap;

    final wantCpu = onlyMetric == null || onlyMetric == ServerMetricKind.cpu;
    final wantMem = onlyMetric == null || onlyMetric == ServerMetricKind.mem;
    final wantSwap = onlyMetric == null || onlyMetric == ServerMetricKind.swap;

    final cpuSegs = <({String label, double ratio, Color color})>[];
    if (wantCpu) {
      final cpuUser = _finitePct(cpu.user);
      final cpuTotalUsed = _finitePct(cpu.usedPercent());
      if (status.system == SystemType.linux && cpuUser != null) {
        final sys = _finitePct(cpu.sys) ?? 0.0;
        final io = _finitePct(cpu.iowait) ?? 0.0;
        final busy = cpuTotalUsed ?? (cpuUser + sys + io).clamp(0.0, 100.0);
        final other = (busy - cpuUser - sys - io).clamp(0.0, 100.0);
        final idle = (100.0 - busy).clamp(0.0, 100.0);
        cpuSegs.addAll([
          (
            label: 'U ${ReadingFmt.pct(cpuUser)}',
            ratio: cpuUser / 100,
            color: ChartPalette.accent,
          ),
          (
            label: 'S ${ReadingFmt.pct(sys)}',
            ratio: sys / 100,
            color: StatePalette.warn,
          ),
          (
            label: 'IO ${ReadingFmt.pct(io)}',
            ratio: io / 100,
            color: ChartPalette.lines[1],
          ),
          if (other >= 0.5)
            (
              label: '+ ${ReadingFmt.pct(other)}',
              ratio: other / 100,
              color: ChartPalette.lines[2],
            ),
          (
            label: 'I ${ReadingFmt.pct(idle)}',
            ratio: idle / 100,
            color: Colors.transparent,
          ),
        ]);
      } else if (cpuTotalUsed != null) {
        final idle = (100.0 - cpuTotalUsed).clamp(0.0, 100.0);
        cpuSegs.addAll([
          (
            label: '${l10n.used} ${ReadingFmt.pct(cpuTotalUsed)}',
            ratio: cpuTotalUsed / 100,
            color: ChartPalette.accent,
          ),
          (
            label: 'I ${ReadingFmt.pct(idle)}',
            ratio: idle / 100,
            color: Colors.transparent,
          ),
        ]);
      }
    }

    final memSegs = <({String label, double ratio, Color color})>[];
    if (wantMem && mem.total > 0) {
      final avail = (mem.avail == 0 ? mem.free : mem.avail).clamp(0, mem.total);
      final used = (mem.total - avail).clamp(0, mem.total);
      final freeShare = avail >= mem.free ? mem.free.clamp(0, avail) : avail;
      final cache = (avail - freeShare).clamp(0, avail);
      memSegs.addAll([
        (
          label: '${l10n.used} ${(used * 1024).bytes2Str}',
          ratio: used / mem.total,
          color: ChartPalette.accent,
        ),
        if (cache > 0)
          (
            label: '${l10n.virtHwCache} ${(cache * 1024).bytes2Str}',
            ratio: cache / mem.total,
            color: ChartPalette.lines[1],
          ),
        (
          label:
              '${(freeShare * 1024).bytes2Str} / ${(mem.total * 1024).bytes2Str}',
          ratio: freeShare / mem.total,
          color: Colors.transparent,
        ),
      ]);
    }

    final swapSegs = <({String label, double ratio, Color color})>[];
    if (wantSwap && swap.total > 0) {
      final used = (swap.total - swap.free).clamp(0, swap.total);
      final cached = swap.cached.clamp(0, used);
      final activeUsed = (used - cached).clamp(0, swap.total);
      swapSegs.addAll([
        (
          label: '${l10n.used} ${(activeUsed * 1024).bytes2Str}',
          ratio: activeUsed / swap.total,
          color: ChartPalette.accent,
        ),
        if (cached > 0)
          (
            label: '${l10n.virtHwCache} ${(cached * 1024).bytes2Str}',
            ratio: cached / swap.total,
            color: ChartPalette.lines[1],
          ),
        (
          label: (swap.total * 1024).bytes2Str,
          ratio: (swap.total - used).clamp(0, swap.total) / swap.total,
          color: Colors.transparent,
        ),
      ]);
    }

    Widget barBlock(
      String title,
      List<({String label, double ratio, Color color})> segs,
    ) {
      final barHeight = isCrisp ? 2.5 : 5.5;
      final track = scheme.onSurface.withValues(alpha: 0.09);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 3,
            children: [
              Text(
                isCrisp ? title.toUpperCase() : title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: isCrisp
                    ? TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.7,
                        color: scheme.outline,
                      )
                    : TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurfaceVariant,
                      ),
              ),
              Wrap(
                spacing: 10,
                runSpacing: 2,
                children: [
                  for (final s in segs)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (s.color != Colors.transparent) ...[
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: s.color,
                              borderRadius: BorderRadius.circular(1.5),
                            ),
                          ),
                          const SizedBox(width: 4),
                        ],
                        Text(
                          s.label,
                          style: UIs.text11Grey.copyWith(
                            fontFeatures: kTabularFigures,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(barHeight),
            child: SizedBox(
              height: barHeight,
              child: ColoredBox(
                color: track,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final s in segs)
                      if (s.ratio > 0.002 && s.color != Colors.transparent)
                        Expanded(
                          flex: (s.ratio * 1000).round().clamp(1, 1000),
                          child: ColoredBox(color: s.color),
                        ),
                    if (_remainingFlex(segs) > 0)
                      Spacer(flex: _remainingFlex(segs)),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    }

    final blocks = <Widget>[
      if (cpuSegs.isNotEmpty) barBlock('CPU', cpuSegs),
      if (memSegs.isNotEmpty) barBlock(libL10n.memory, memSegs),
      if (swapSegs.isNotEmpty) barBlock('Swap', swapSegs),
    ];
    if (blocks.isEmpty) return UIs.placeholder;

    final body = LayoutBuilder(
      builder: (_, cons) {
        final twoCols = cons.maxWidth >= 520 && blocks.length >= 2;
        if (!twoCols) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, b) in blocks.indexed) ...[
                if (i > 0) const SizedBox(height: 11),
                b,
              ],
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: blocks[0]),
                SizedBox(width: isCrisp ? 20 : 17),
                Expanded(child: blocks[1]),
              ],
            ),
            if (blocks.length > 2) ...[
              const SizedBox(height: 11),
              blocks[2],
            ],
          ],
        );
      },
    );

    if (embedded) return body;
    if (isCrisp) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: body,
      );
    }

    return CardX(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(17, 11, 17, 12),
        child: body,
      ),
    );
  }

  static int _remainingFlex(
    List<({String label, double ratio, Color color})> segs,
  ) {
    var used = 0;
    for (final s in segs) {
      if (s.ratio > 0.002 && s.color != Colors.transparent) {
        used += (s.ratio * 1000).round().clamp(1, 1000);
      }
    }
    return (1000 - used).clamp(0, 1000);
  }
}

/// Swiss Crisp top headline telemetry strip: up to 5 hairline-divided hero
/// figures with inline pure-line sparklines + terminal dots.
class CrispHeroTelemetryStrip extends StatelessWidget {
  const CrispHeroTelemetryStrip({
    super.key,
    required this.metrics,
    required this.selected,
    required this.onSelect,
    this.staleAt,
  });

  final List<DetailMetric> metrics;
  final ServerMetricKind selected;
  final ValueChanged<ServerMetricKind> onSelect;
  final DateTime? staleAt;

  static List<DetailMetric> pickHeadline(List<DetailMetric> views) {
    final byKind = {for (final m in views) m.kind: m};
    final order = <ServerMetricKind>[
      ServerMetricKind.cpu,
      ServerMetricKind.mem,
      ServerMetricKind.netSpeed,
      if (byKind.containsKey(ServerMetricKind.gpu))
        ServerMetricKind.gpu
      else
        ServerMetricKind.disk,
      ServerMetricKind.temp,
    ];
    final out = <DetailMetric>[
      for (final k in order) ?byKind[k],
    ];
    for (final m in views) {
      if (out.length >= 5) break;
      if (!out.any((e) => e.kind == m.kind)) out.add(m);
    }
    return out.take(5).toList();
  }

  @override
  Widget build(BuildContext context) {
    final items = pickHeadline(metrics);
    if (items.isEmpty) return UIs.placeholder;
    final scheme = Theme.of(context).colorScheme;
    final hairline = scheme.outlineVariant.withValues(alpha: 0.48);
    final staleClock = staleAt == null
        ? null
        : l10n.atTimeFmt(ReadingFmt.clock(staleAt!.millisecondsSinceEpoch));

    Widget cell(
      DetailMetric m, {
      required bool rightBorder,
      required bool wide,
    }) {
      final isSelected = m.kind == selected;
      final primarySeries = m.series.firstOrNull;
      final samples =
          m.sparkSamples ?? primarySeries?.values ?? const <double?>[];
      final hasSpark = MiniSparkline.hasDrawableSamples(samples, 20);
      final lineColor = m.error != null
          ? scheme.error
          : staleAt != null
          ? StatePalette.idle
          : (primarySeries?.color ?? ChartPalette.accent);
      final sub = m.error != null
          ? m.note
          : staleClock ?? (m.bigNote.isNotEmpty ? m.bigNote : m.note);

      return Semantics(
        button: true,
        selected: isSelected,
        label: '${m.label} ${m.value}',
        child: Material(
          type: MaterialType.transparency,
          child: Ink(
            decoration: BoxDecoration(
              color: isSelected
                  ? scheme.primary.withValues(alpha: 0.06)
                  : Colors.transparent,
              border: Border(
                right: rightBorder
                    ? BorderSide(color: hairline, width: 0.8)
                    : BorderSide.none,
                bottom: BorderSide(
                  color: isSelected ? scheme.primary : hairline,
                  width: isSelected ? 2 : 0.8,
                ),
              ),
            ),
            child: InkWell(
              onTap: () => onSelect(m.kind),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 11, 12, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            m.label.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.7,
                              color: isSelected
                                  ? scheme.primary
                                  : scheme.outline,
                            ),
                          ),
                        ),
                        if (sub.isNotEmpty && wide) ...[
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              sub,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.right,
                              style: UIs.text11Grey.copyWith(
                                fontSize: 10,
                                fontFeatures: kTabularFigures,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      m.value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: wide ? 22 : 18,
                        height: 1.05,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.4,
                        color: m.error != null
                            ? scheme.error
                            : staleAt != null
                            ? UIs.textGrey.color
                            : scheme.onSurface,
                        fontFeatures: kTabularFigures,
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (hasSpark)
                      SizedBox(
                        height: 20,
                        child: MiniSparkline(
                          samples: samples,
                          color: lineColor,
                          strokeWidth: 1.5,
                          fill: false,
                          showEndDot: true,
                          maxSamples: 20,
                          ceiling: m.format == ReadingFmt.pct ? 100.0 : null,
                        ),
                      )
                    else if (m.percent case final p?)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: MiniProgressBar(
                          value: p,
                          height: 2,
                          over: p * 100 >= kServerAlertPercent,
                          stale: staleAt != null,
                          color: lineColor,
                        ),
                      )
                    else
                      Text(
                        sub.isEmpty ? ' ' : sub,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: UIs.text11Grey,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (_, cons) {
        final singleRow = cons.maxWidth >= 620;
        if (singleRow) {
          return Container(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: hairline, width: 0.8)),
            ),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, m) in items.indexed)
                    Expanded(
                      child: cell(
                        m,
                        rightBorder: i < items.length - 1,
                        wide: true,
                      ),
                    ),
                ],
              ),
            ),
          );
        }

        final rows = <Widget>[];
        for (var i = 0; i < items.length; i += 2) {
          final second = i + 1 < items.length ? items[i + 1] : null;
          rows.add(
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: cell(
                      items[i],
                      rightBorder: second != null,
                      wide: false,
                    ),
                  ),
                  if (second != null)
                    Expanded(
                      child: cell(second, rightBorder: false, wide: false),
                    )
                  else
                    Expanded(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(color: hairline, width: 0.8),
                          ),
                        ),
                        child: const SizedBox.shrink(),
                      ),
                    ),
                ],
              ),
            ),
          );
        }
        return Container(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: hairline, width: 0.8)),
          ),
          child: Column(children: rows),
        );
      },
    );
  }
}

/// Swiss Crisp hairline metric table listing every metric the host reports.
class CrispMetricList extends StatelessWidget {
  const CrispMetricList({
    super.key,
    required this.metrics,
    required this.selected,
    required this.staleAt,
    required this.onSelect,
  });

  final List<DetailMetric> metrics;
  final ServerMetricKind selected;
  final DateTime? staleAt;
  final ValueChanged<ServerMetricKind> onSelect;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hairline = scheme.outlineVariant.withValues(alpha: 0.45);
    final staleClock = staleAt == null
        ? null
        : l10n.atTimeFmt(ReadingFmt.clock(staleAt!.millisecondsSinceEpoch));

    return LayoutBuilder(
      builder: (context, cons) {
        final compact = cons.maxWidth < 380;
        return Container(
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: hairline, width: 0.8),
              bottom: BorderSide(color: hairline, width: 0.8),
            ),
          ),
          child: Column(
            children: [
              for (final (i, m) in metrics.indexed) ...[
                if (i > 0) Divider(height: 1, thickness: 0.6, color: hairline),
                _row(context, m, scheme, staleClock, compact: compact),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _row(
    BuildContext context,
    DetailMetric m,
    ColorScheme scheme,
    String? staleClock, {
    required bool compact,
  }) {
    final isSelected = m.kind == selected;
    final note = m.error != null || staleClock == null ? m.note : staleClock;

    return Semantics(
      button: true,
      selected: isSelected,
      label: '${m.label} ${m.value}',
      child: Material(
        type: MaterialType.transparency,
        child: Ink(
          decoration: BoxDecoration(
            color: isSelected
                ? scheme.primary.withValues(alpha: 0.06)
                : Colors.transparent,
            border: Border(
              left: BorderSide(
                color: isSelected ? scheme.primary : Colors.transparent,
                width: 2.5,
              ),
            ),
          ),
          child: InkWell(
            onTap: () => onSelect(m.kind),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 9, 8, 9),
              child: Row(
                children: [
                  SizedBox(
                    width: compact ? 74 : 96,
                    child: Text(
                      m.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: m.error != null
                            ? scheme.error
                            : isSelected
                            ? scheme.primary
                            : scheme.onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 3,
                    child: m.percent != null && m.error == null
                        ? Row(
                            children: [
                              Expanded(
                                child: MiniProgressBar(
                                  value: m.percent!,
                                  height: 2.5,
                                  over: m.percent! * 100 >= kServerAlertPercent,
                                  stale: staleAt != null,
                                ),
                              ),
                              if (!compact && note.isNotEmpty) ...[
                                const SizedBox(width: 10),
                                Flexible(
                                  child: Text(
                                    note,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: UIs.text11Grey,
                                  ),
                                ),
                              ],
                            ],
                          )
                        : Text(
                            note,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: m.error != null
                                ? UIs.text11Grey.copyWith(color: scheme.error)
                                : UIs.text11Grey,
                          ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: Text(
                      m.value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: m.error != null
                            ? scheme.error
                            : staleAt != null
                            ? UIs.textGrey.color
                            : scheme.onSurface,
                        fontFeatures: kTabularFigures,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Editorial underline filter tabs for Crisp's full-width layout.
class CrispSubsystemFilterBar extends StatelessWidget {
  const CrispSubsystemFilterBar({
    super.key,
    required this.active,
    required this.available,
    required this.onChanged,
    this.trailing,
  });

  final CrispSubsystemTab active;
  final Set<CrispSubsystemTab> available;
  final ValueChanged<CrispSubsystemTab> onChanged;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    if (available.length < 2) return UIs.placeholder;
    final scheme = Theme.of(context).colorScheme;
    final hairline = scheme.outlineVariant.withValues(alpha: 0.48);

    final tabs = <(CrispSubsystemTab, String)>[
      (CrispSubsystemTab.all, libL10n.all),
      if (available.contains(CrispSubsystemTab.compute))
        (CrispSubsystemTab.compute, 'CPU'),
      if (available.contains(CrispSubsystemTab.storage))
        (CrispSubsystemTab.storage, libL10n.disk),
      if (available.contains(CrispSubsystemTab.network))
        (CrispSubsystemTab.network, libL10n.network),
      if (available.contains(CrispSubsystemTab.hardware))
        (CrispSubsystemTab.hardware, l10n.hardware),
    ];

    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: hairline, width: 0.8)),
      ),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final (tab, label) in tabs)
                    Padding(
                      padding: const EdgeInsets.only(right: 18),
                      child: Semantics(
                        button: true,
                        selected: active == tab,
                        label: label,
                        child: Material(
                          type: MaterialType.transparency,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(4),
                            onTap: () => onChanged(tab),
                            child: Container(
                              padding: const EdgeInsets.fromLTRB(4, 7, 4, 9),
                              decoration: BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(
                                    color: active == tab
                                        ? scheme.primary
                                        : Colors.transparent,
                                    width: 2,
                                  ),
                                ),
                              ),
                              child: Text(
                                label,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: active == tab
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: active == tab
                                      ? scheme.primary
                                      : scheme.outline,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (trailing case final t? when t.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 8, bottom: 2),
              child: Text(
                t,
                style: UIs.text11Grey.copyWith(fontFeatures: kTabularFigures),
              ),
            ),
        ],
      ),
    );
  }
}

/// Compact multi-column sensor grid (3 columns on desktop, 2 on narrow phones)
/// showcasing thermal probes and hwmon sensors cleanly in both Bento & Crisp.
class DetailSensorsGrid extends StatelessWidget {
  const DetailSensorsGrid({
    super.key,
    required this.temps,
    required this.sensors,
    required this.style,
    required this.onTapSensor,
  });

  final Map<String, double> temps;
  final List<SensorItem> sensors;
  final StatusLayoutStyle style;
  final ValueChanged<SensorItem> onTapSensor;

  /// Thermal zone types whose `sensors` chip goes by another name.
  static const _zoneChips = {'x86_pkg_temp': 'coretemp'};

  /// The thermal zones [sensors] does not already report: a zone is the same
  /// probe as the `sensors` chip named after it (`acpitz` / `acpitz-acpi-0`,
  /// `cpu_thermal` / `cpu_thermal-virtual-0`) or listed in [_zoneChips].
  static Map<String, double> unmatchedTemps(
    Map<String, double> temps,
    List<SensorItem> sensors,
  ) => {
    for (final e in temps.entries)
      if (!sensors.any((s) {
        final chip = _zoneChips[e.key] ?? e.key;
        return s.device == chip || s.device.startsWith('$chip-');
      }))
        e.key: e.value,
  };

  @override
  Widget build(BuildContext context) {
    final items = <({String name, String value, double? temp, SensorItem? raw})>[
      for (final s in sensors)
        (
          name: s.device,
          value: s.summary ?? s.adapter.raw,
          temp: _firstTemp(s.summary),
          raw: s,
        ),
      for (final e in unmatchedTemps(temps, sensors).entries)
        (
          name: e.key,
          value: ReadingFmt.temp(e.value),
          temp: e.value,
          raw: null,
        ),
    ];
    if (items.isEmpty) return UIs.placeholder;

    final scheme = Theme.of(context).colorScheme;
    final isCrisp = style == StatusLayoutStyle.crisp;
    final hairline = scheme.outlineVariant.withValues(alpha: 0.48);

    Color valueColor(double? t) {
      if (t == null) return scheme.onSurface;
      if (t >= 82) return const Color(0xFFF87171);
      if (t >= 68) return const Color(0xFFFBBF24);
      if (t <= 38) return StatePalette.running;
      return scheme.onSurface;
    }

    Widget cell(
      ({String name, String value, double? temp, SensorItem? raw}) item,
    ) {
      final tappable = item.raw?.summary != null;
      final body = Padding(
        padding: EdgeInsets.symmetric(
          horizontal: isCrisp ? 10 : 12,
          vertical: isCrisp ? 9 : 10,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              item.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: UIs.text11Grey,
            ),
            const SizedBox(height: 4),
            Text(
              item.value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: isCrisp ? 14.5 : 16,
                fontWeight: FontWeight.w700,
                color: valueColor(item.temp),
                fontFeatures: kTabularFigures,
              ),
            ),
          ],
        ),
      );

      if (isCrisp) {
        return Container(
          decoration: BoxDecoration(
            border: Border(
              right: BorderSide(color: hairline, width: 0.8),
              bottom: BorderSide(color: hairline, width: 0.8),
            ),
          ),
          child: tappable
              ? InkWell(onTap: () => onTapSensor(item.raw!), child: body)
              : body,
        );
      }

      return Material(
        color: scheme.onSurface.withValues(alpha: 0.04),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.2),
            width: 0.8,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: tappable
            ? InkWell(onTap: () => onTapSensor(item.raw!), child: body)
            : body,
      );
    }

    return LayoutBuilder(
      builder: (_, cons) {
        final cols = cons.maxWidth >= 420 ? 3 : 2;
        final gap = isCrisp ? 0.0 : 7.0;
        final rows = <Widget>[];
        for (var start = 0; start < items.length; start += cols) {
          if (start > 0 && gap > 0) rows.add(SizedBox(height: gap));
          rows.add(
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = start; i < start + cols; i++) ...[
                    if (i > start && gap > 0) SizedBox(width: gap),
                    Expanded(
                      child: i < items.length
                          ? cell(items[i])
                          : (isCrisp
                                ? DecoratedBox(
                                    decoration: BoxDecoration(
                                      border: Border(
                                        right: BorderSide(
                                          color: hairline,
                                          width: 0.8,
                                        ),
                                        bottom: BorderSide(
                                          color: hairline,
                                          width: 0.8,
                                        ),
                                      ),
                                    ),
                                  )
                                : const SizedBox.shrink()),
                    ),
                  ],
                ],
              ),
            ),
          );
        }

        if (isCrisp) {
          return Container(
            margin: const EdgeInsets.only(top: 4),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: hairline, width: 0.8),
                left: BorderSide(color: hairline, width: 0.8),
              ),
            ),
            child: Column(children: rows),
          );
        }

        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
          child: Column(children: rows),
        );
      },
    );
  }

  static final _tempRe = RegExp(r'([+-]?\d+(?:\.\d+)?)\s*°C');

  static double? _firstTemp(String? summary) {
    if (summary == null) return null;
    final m = _tempRe.firstMatch(summary);
    return m == null ? null : double.tryParse(m.group(1)!);
  }
}

/// High-density filesystem mount row with usage bar and live R/W throughput.
class DetailMountRow extends StatelessWidget {
  const DetailMountRow({
    super.key,
    required this.disk,
    required this.status,
    required this.style,
    this.depth = 0,
  });

  final Disk disk;
  final ServerStatus status;
  final StatusLayoutStyle style;
  final int depth;

  @override
  Widget build(BuildContext context) {
    final (read, write) = status.diskIO.getSpeed(disk.path);
    return BuiltFrom(
      [
        disk.mount,
        disk.path,
        disk.used,
        disk.size,
        disk.avail,
        disk.fsTyp,
        disk.usedPercent,
        read,
        write,
        style,
        depth,
      ],
      builder: (context) {
        final scheme = Theme.of(context).colorScheme;
        final isCrisp = style == StatusLayoutStyle.crisp;
        final pct = (disk.usedPercent / 100).clamp(0.0, 1.0);
        final critical = disk.usedPercent >= 88;
        final warn = disk.usedPercent >= 75;
        final barColor = critical
            ? StatePalette.failed
            : warn
            ? StatePalette.warn
            : ChartPalette.accent;
        final title = disk.mount.isEmpty ? disk.path : disk.mount;
        final metaParts = <String>[
          if (disk.fsTyp case final fs? when fs.isNotEmpty) fs,
          if (disk.mount.isNotEmpty && disk.path.isNotEmpty) disk.path,
        ];
        final metaStr = metaParts.isEmpty ? null : '(${metaParts.join(' · ')})';
        final cap = '(${disk.used.kb2Str}/${disk.size.kb2Str})';
        final io = read != null && write != null ? 'R $read · W $write' : null;
        final freeStr = disk.avail > BigInt.zero
            ? 'Free ${disk.avail.kb2Str}'
            : null;
        final indent = depth * 12.0;

        final inner = LayoutBuilder(
          builder: (_, cons) {
            final maxRight = cons.maxWidth.isFinite
                ? cons.maxWidth * 0.48
                : double.infinity;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: metaStr == null
                          ? Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            )
                          : Row(
                              children: [
                                ConstrainedBox(
                                  constraints: BoxConstraints(
                                    maxWidth: cons.maxWidth.isFinite
                                        ? cons.maxWidth * 0.40
                                        : double.infinity,
                                  ),
                                  child: Text(
                                    title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Expanded(
                                  child: Text(
                                    metaStr,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: UIs.text11Grey.copyWith(
                                      fontFeatures: kTabularFigures,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                    ),
                    const SizedBox(width: 8),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: maxRight),
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: '${disk.usedPercent}%',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: critical
                                    ? StatePalette.failed
                                    : warn
                                    ? StatePalette.warn
                                    : scheme.onSurface,
                                fontFeatures: kTabularFigures,
                              ),
                            ),
                            TextSpan(
                              text: ' $cap',
                              style: UIs.text11Grey.copyWith(
                                fontFeatures: kTabularFigures,
                              ),
                            ),
                          ],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                MiniProgressBar(
                  value: pct,
                  height: isCrisp ? 2.5 : 3.5,
                  color: barColor,
                ),
                if (io != null || freeStr != null) ...[
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          io ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: UIs.text11Grey.copyWith(
                            fontFeatures: kTabularFigures,
                          ),
                        ),
                      ),
                      if (freeStr != null) ...[
                        const SizedBox(width: 8),
                        Text(
                          freeStr,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: UIs.text11Grey.copyWith(
                            fontFeatures: kTabularFigures,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ],
            );
          },
        );

        if (isCrisp) {
          return Padding(
            padding: EdgeInsets.fromLTRB(4 + indent, 6, 4, 8),
            child: inner,
          );
        }

        return Container(
          margin: EdgeInsets.fromLTRB(16 + indent, 0, 16, 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: scheme.onSurface.withValues(alpha: 0.035),
            borderRadius: BorderRadius.circular(10),
          ),
          child: inner,
        );
      },
    );
  }
}

/// Tabular column header for the Network Interfaces card.
class DetailNetTableHeader extends StatelessWidget {
  const DetailNetTableHeader({
    super.key,
    required this.style,
    this.showLink = true,
  });

  final StatusLayoutStyle style;
  final bool showLink;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isCrisp = style == StatusLayoutStyle.crisp;
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final headerStyle = TextStyle(
      fontSize: 10,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.5,
      color: scheme.outline,
    );
    return LayoutBuilder(
      builder: (_, cons) {
        final linkVisible = showLink && cons.maxWidth >= 360 * scale.clamp(1.0, 1.5);
        return Container(
          margin: EdgeInsets.symmetric(horizontal: isCrisp ? 4 : 16),
          padding: const EdgeInsets.only(bottom: 6),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: scheme.outlineVariant.withValues(
                  alpha: isCrisp ? 0.4 : 0.22,
                ),
                width: 0.7,
              ),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                flex: 7,
                child: Text(
                  'INTERFACE',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: headerStyle,
                ),
              ),
              if (linkVisible) ...[
                const SizedBox(width: 8),
                Expanded(
                  flex: 5,
                  child: Text(
                    'LINK',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: headerStyle,
                  ),
                ),
              ],
              const SizedBox(width: 8),
              Expanded(
                flex: 6,
                child: Text(
                  'RX / TX',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: headerStyle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 6,
                child: Text(
                  'TOTAL',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: headerStyle,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// High-density network interface row showing live Rx/Tx speeds and totals.
class DetailIfaceRow extends StatelessWidget {
  const DetailIfaceRow({
    super.key,
    required this.name,
    required this.speedIn,
    required this.speedOut,
    required this.sizeIn,
    required this.sizeOut,
    required this.style,
    this.subtitle,
    this.linkType,
    this.showDivider = false,
  });

  final String name;
  final String speedIn;
  final String speedOut;
  final String sizeIn;
  final String sizeOut;
  final StatusLayoutStyle style;
  final String? subtitle;
  final String? linkType;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    return BuiltFrom(
      [
        name,
        speedIn,
        speedOut,
        sizeIn,
        sizeOut,
        style,
        subtitle,
        linkType,
        showDivider,
      ],
      builder: (context) {
        final scheme = Theme.of(context).colorScheme;
        final isCrisp = style == StatusLayoutStyle.crisp;
        final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final hairline = scheme.outlineVariant.withValues(alpha: 0.2);
        return LayoutBuilder(
          builder: (_, cons) {
            final linkVisible =
                linkType != null && cons.maxWidth >= 360 * scale.clamp(1.0, 1.5);
            return Container(
              margin: EdgeInsets.symmetric(horizontal: isCrisp ? 4 : 16),
              padding: const EdgeInsets.symmetric(vertical: 5.5),
              decoration: !isCrisp && showDivider
                  ? BoxDecoration(
                      border: Border(
                        top: BorderSide(color: hairline, width: 0.6),
                      ),
                    )
                  : null,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    flex: 7,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            height: 1.2,
                            fontWeight: FontWeight.w600,
                            fontFeatures: kTabularFigures,
                          ),
                        ),
                        if (subtitle case final sub? when sub.isNotEmpty)
                          Text(
                            sub,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: UIs.text11Grey.copyWith(
                              height: 1.2,
                              fontFeatures: kTabularFigures,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (linkVisible) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 5,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.onSurface.withValues(alpha: 0.055),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            linkType!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5,
                              height: 1.2,
                              fontWeight: FontWeight.w600,
                              color: scheme.onSurfaceVariant,
                              fontFeatures: kTabularFigures,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 6,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '↓ $speedIn',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: UIs.text11Grey.copyWith(
                            fontSize: 11.5,
                            height: 1.25,
                            fontWeight: FontWeight.w600,
                            fontFeatures: kTabularFigures,
                          ),
                        ),
                        Text(
                          '↑ $speedOut',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: UIs.text11Grey.copyWith(
                            fontSize: 11.5,
                            height: 1.25,
                            fontWeight: FontWeight.w600,
                            fontFeatures: kTabularFigures,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 6,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '↓ $sizeIn',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: UIs.text11Grey.copyWith(
                            height: 1.25,
                            fontFeatures: kTabularFigures,
                          ),
                        ),
                        Text(
                          '↑ $sizeOut',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: UIs.text11Grey.copyWith(
                            height: 1.25,
                            fontFeatures: kTabularFigures,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

/// Compact TCP status pill bar at the bottom of the Network card.
class DetailTcpPillBar extends StatelessWidget {
  const DetailTcpPillBar({
    super.key,
    required this.tcp,
    required this.style,
    this.tcpStates = const [],
  });

  final Conn tcp;
  final StatusLayoutStyle style;
  final List<({String state, int count})> tcpStates;

  static const _canonicalOrder = [
    'ESTAB',
    'LISTEN',
    'TIME_WAIT',
    'CLOSE_WAIT',
    'SYN_SENT',
    'SYN_RECV',
    'FIN_WAIT1',
    'FIN_WAIT2',
    'LAST_ACK',
    'CLOSING',
  ];

  /// Whether there is anything to draw: socket states, a connection count, or
  /// failed attempts, any one of which can be reported without the others.
  static bool hasData(Conn tcp, List<({String state, int count})> tcpStates) =>
      tcpStates.any((e) => e.count > 0) || tcp.maxConn > 0 || tcp.fail > 0;

  @override
  Widget build(BuildContext context) {
    if (!hasData(tcp, tcpStates)) return UIs.placeholder;
    final byState = {for (final e in tcpStates) e.state: e.count};
    final activeStates = <({String state, int count})>[
      for (final key in _canonicalOrder)
        if ((byState[key] ?? 0) > 0) (state: key, count: byState[key]!),
      for (final entry in tcpStates)
        if (entry.count > 0 && !_canonicalOrder.contains(entry.state)) entry,
    ];
    final scheme = Theme.of(context).colorScheme;
    final isCrisp = style == StatusLayoutStyle.crisp;

    Color colorOf(String state) => switch (state) {
      'ESTAB' => StatePalette.running,
      'CLOSE_WAIT' || 'SYN_RECV' || 'LAST_ACK' || 'CLOSING' => StatePalette.warn,
      _ => scheme.onSurfaceVariant,
    };

    Widget pill(String text, Color color, {bool neutral = false}) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: isCrisp
            ? Colors.transparent
            : neutral
            ? scheme.onSurface.withValues(alpha: 0.06)
            : color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
        border: isCrisp
            ? Border.all(
                color: (neutral ? scheme.outlineVariant : color).withValues(
                  alpha: 0.45,
                ),
                width: 0.8,
              )
            : null,
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: color,
          fontFeatures: kTabularFigures,
        ),
      ),
    );

    return Container(
      margin: EdgeInsets.fromLTRB(isCrisp ? 4 : 16, 6, isCrisp ? 4 : 16, 4),
      padding: const EdgeInsets.only(top: 8),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: isCrisp ? 0.4 : 0.22),
            width: 0.7,
          ),
        ),
      ),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          if (activeStates.isNotEmpty) ...[
            for (final entry in activeStates)
              pill(
                '${entry.state} ${entry.count}',
                colorOf(entry.state),
                neutral: entry.state == 'LISTEN' || entry.state == 'TIME_WAIT',
              ),
          ] else ...[
            if (tcp.maxConn > 0)
              pill('TCP ${tcp.maxConn}', StatePalette.running),
          ],
          if (tcp.fail > 0)
            pill('${libL10n.fail.toUpperCase()} ${tcp.fail}', StatePalette.warn),
        ],
      ),
    );
  }
}

/// Enriched GPU card/row displaying utilization, temperature, 4-up hardware
/// stats (VRAM / Power / Clock / Fan), VRAM progress bar, and up to two active
/// GPU processes inline while preserving tap-to-inspect full sheet behavior.
class DetailGpuRichRow extends StatelessWidget {
  const DetailGpuRichRow({
    super.key,
    required this.item,
    required this.style,
    required this.onTap,
  });

  final GpuItem item;
  final StatusLayoutStyle style;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isCrisp = style == StatusLayoutStyle.crisp;
    final mem = item.memory;
    final vramRatio = mem != null && mem.total > 0
        ? (mem.used / mem.total).clamp(0.0, 1.0)
        : null;
    final rightSummary = [
      if (item.utilization case final util?) ReadingFmt.pct(util),
      if (item.temperature case final t?) ReadingFmt.temp(t.toDouble()),
    ].join(' · ');
    final statBoxes = <(String, String)>[
      if (mem != null) ('VRAM', '${mem.used}/${mem.total} ${mem.unit}'),
      if (item.power case final p?) (l10n.power, p),
      if (item.clockSpeed case final c?) (l10n.clockSpeed, '$c MHz'),
      if (item.fanSpeed case final f?)
        (l10n.fan, '$f${item.vendor == 'nvidia' ? '%' : ' RPM'}'),
    ];
    final procs = mem?.processes ?? const <GpuSmiMemProcess>[];

    final inner = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${item.name} · ${item.id}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 8),
            if (rightSummary.isNotEmpty)
              Container(
                padding: isCrisp
                    ? EdgeInsets.zero
                    : const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: isCrisp
                    ? null
                    : BoxDecoration(
                        color: scheme.primary.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(6),
                      ),
                child: Text(
                  rightSummary,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: ChartPalette.accent,
                    fontFeatures: kTabularFigures,
                  ),
                ),
              ),
            const SizedBox(width: 2),
            Icon(Icons.chevron_right, size: 16, color: UIs.textGrey.color),
          ],
        ),
        if (statBoxes.isNotEmpty) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              for (final (i, stat) in statBoxes.indexed) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        stat.$1,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: UIs.text11Grey.copyWith(fontSize: 10),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        stat.$2,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          fontFeatures: kTabularFigures,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ],
        if (vramRatio != null) ...[
          const SizedBox(height: 8),
          MiniProgressBar(
            value: vramRatio,
            height: isCrisp ? 2.5 : 3.5,
            over: vramRatio * 100 >= kServerAlertPercent,
            color: vramRatio * 100 >= kServerAlertPercent
                ? const Color(0xFFFBBF24)
                : StatePalette.running,
          ),
        ],
        if (procs.isNotEmpty) ...[
          const SizedBox(height: 8),
          Divider(
            height: 1,
            thickness: 0.6,
            color: scheme.outlineVariant.withValues(alpha: 0.22),
          ),
          const SizedBox(height: 4),
          for (final p in procs.take(3))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '#${p.pid} ',
                            style: UIs.text11Grey.copyWith(
                              fontFeatures: kTabularFigures,
                            ),
                          ),
                          TextSpan(
                            text: p.name.isEmpty ? 'PID ${p.pid}' : p.name,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: scheme.onSurface.withValues(alpha: 0.88),
                            ),
                          ),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    p.memory > 0 ? '${p.memory} MiB' : '--',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurface,
                      fontFeatures: kTabularFigures,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ],
    );

    if (isCrisp) {
      return InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 2, 8),
          child: inner,
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Material(
        color: scheme.onSurface.withValues(alpha: 0.04),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.2),
            width: 0.8,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: inner,
          ),
        ),
      ),
    );
  }
}

/// Inline multi-segment proportional bar + single-row legend rendered directly
/// under the Focus chart, mirroring the Bento design mockup.
class DetailFocusBreakdownBar extends StatelessWidget {
  const DetailFocusBreakdownBar({
    super.key,
    required this.status,
    required this.focus,
    required this.stats,
    required this.style,
  });

  final ServerStatus status;
  final DetailMetric focus;
  final List<MetricStat> stats;
  final StatusLayoutStyle style;

  static double? _pct(double? v) =>
      v != null && v.isFinite ? v.clamp(0.0, 100.0) : null;

  @override
  Widget build(BuildContext context) {
    if (focus.error != null) return UIs.placeholder;
    final scheme = Theme.of(context).colorScheme;
    final isCrisp = style == StatusLayoutStyle.crisp;
    final segs = <({String label, double ratio, Color color})>[];

    if (focus.kind == ServerMetricKind.cpu) {
      final user = _pct(status.cpu.user);
      final used = _pct(status.cpu.usedPercent());
      if (status.system == SystemType.linux && user != null) {
        final sys = _pct(status.cpu.sys) ?? 0.0;
        final io = _pct(status.cpu.iowait) ?? 0.0;
        final busy = used ?? (user + sys + io).clamp(0.0, 100.0);
        // Busy time none of the three name (nice, irq, softirq): counted by
        // `usedPercent`, so it is busy here too rather than idle.
        final other = (busy - user - sys - io).clamp(0.0, 100.0);
        final idle = (100.0 - busy).clamp(0.0, 100.0);
        segs.addAll([
          (label: 'User ${ReadingFmt.pct(user)}', ratio: user / 100, color: ChartPalette.accent),
          (label: 'Sys ${ReadingFmt.pct(sys)}', ratio: sys / 100, color: ChartPalette.lines[1]),
          (label: 'I/O ${ReadingFmt.pct(io)}', ratio: io / 100, color: ChartPalette.lines[2]),
          if (other >= 0.5)
            (label: '+ ${ReadingFmt.pct(other)}', ratio: other / 100, color: ChartPalette.lines[3]),
          (label: 'Idle ${ReadingFmt.pct(idle)}', ratio: idle / 100, color: Colors.transparent),
        ]);
      } else if (used != null) {
        final idle = (100.0 - used).clamp(0.0, 100.0);
        segs.addAll([
          (label: '${l10n.used} ${ReadingFmt.pct(used)}', ratio: used / 100, color: ChartPalette.accent),
          (label: 'Idle ${ReadingFmt.pct(idle)}', ratio: idle / 100, color: Colors.transparent),
        ]);
      }
    } else if (focus.kind == ServerMetricKind.mem && status.mem.total > 0) {
      final mem = status.mem;
      final avail = (mem.avail == 0 ? mem.free : mem.avail).clamp(0, mem.total);
      final used = (mem.total - avail).clamp(0, mem.total);
      final freeShare = avail >= mem.free ? mem.free.clamp(0, avail) : avail;
      final cache = (avail - freeShare).clamp(0, avail);
      segs.addAll([
        (label: '${l10n.used} ${(used * 1024).bytes2Str}', ratio: used / mem.total, color: ChartPalette.accent),
        if (cache > 0)
          (label: '${l10n.virtHwCache} ${(cache * 1024).bytes2Str}', ratio: cache / mem.total, color: ChartPalette.lines[1]),
        (label: 'Free ${(freeShare * 1024).bytes2Str}', ratio: freeShare / mem.total, color: Colors.transparent),
      ]);
    } else if (focus.kind == ServerMetricKind.swap && status.swap.total > 0) {
      final swap = status.swap;
      final used = (swap.total - swap.free).clamp(0, swap.total);
      segs.addAll([
        (label: '${l10n.used} ${(used * 1024).bytes2Str}', ratio: used / swap.total, color: ChartPalette.accent),
        (label: 'Free ${(swap.free * 1024).bytes2Str}', ratio: swap.free / swap.total, color: Colors.transparent),
      ]);
    }

    final load = focus.kind == ServerMetricKind.cpu ? status.loadAvg : null;
    final loadText = load != null &&
            load.length >= 3 &&
            load[0].isFinite &&
            load[1].isFinite &&
            load[2].isFinite
        ? 'Load ${load[0].toStringAsFixed(2)} / ${load[1].toStringAsFixed(2)} / ${load[2].toStringAsFixed(2)}'
        : null;
    // When the color-coded proportional bar already renders the breakdown
    // legend (CPU user/sys/io/idle, Memory used/cache/avail, Swap), drop the
    // duplicate breakdown stats (user/sys/io/used/free) while preserving Load
    // averages and historical window stats (Peak/Avg/Window/Stored/Samples).
    const dupKeys = {'user', 'sys', 'io', 'i/o', 'idle'};
    final extraStats = [
      for (final s in stats)
        if (!segs.isNotEmpty || !dupKeys.contains(s.k.toLowerCase()))
          '${s.k} ${s.v}',
    ];
    final trailingText = segs.isNotEmpty
        ? [?loadText, ...extraStats].join(' · ')
        : [
            if (focus.bigNote.isNotEmpty) focus.bigNote,
            ...extraStats,
          ].join(' · ');

    if (segs.isEmpty && trailingText.isEmpty) return UIs.placeholder;

    final barH = isCrisp ? 2.5 : 5.0;
    final track = scheme.onSurface.withValues(alpha: 0.09);

    int remainingFlex() {
      var used = 0;
      for (final s in segs) {
        if (s.ratio > 0.002 && s.color != Colors.transparent) {
          used += (s.ratio * 1000).round().clamp(1, 1000);
        }
      }
      return (1000 - used).clamp(0, 1000);
    }

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (segs.isNotEmpty) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(barH),
              child: SizedBox(
                height: barH,
                child: ColoredBox(
                  color: track,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final s in segs)
                        if (s.ratio > 0.002 && s.color != Colors.transparent)
                          Expanded(
                            flex: (s.ratio * 1000).round().clamp(1, 1000),
                            child: ColoredBox(color: s.color),
                          ),
                      if (remainingFlex() > 0) Spacer(flex: remainingFlex()),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 4,
            children: [
              if (segs.isNotEmpty)
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    for (final s in segs)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (s.color != Colors.transparent) ...[
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: s.color,
                                borderRadius: BorderRadius.circular(1.5),
                              ),
                            ),
                            const SizedBox(width: 5),
                          ],
                          Text(
                            s.label,
                            style: UIs.text11Grey.copyWith(
                              color: s.color == Colors.transparent
                                  ? UIs.textGrey.color
                                  : scheme.onSurface.withValues(alpha: 0.85),
                              fontWeight: s.color == Colors.transparent
                                  ? FontWeight.w400
                                  : FontWeight.w500,
                              fontFeatures: kTabularFigures,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              if (trailingText.isNotEmpty)
                Text(
                  trailingText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: UIs.text11Grey.copyWith(fontFeatures: kTabularFigures),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Compact 4-column top CPU processes table (`PID | COMMAND | CPU | MEM`)
/// shown whenever live process telemetry is present.
class DetailTopProcsTable extends StatelessWidget {
  const DetailTopProcsTable({super.key, required this.procs, this.onOpen});

  final List<TopProcessEntry> procs;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final rows = procs.take(5).toList();
    if (rows.isEmpty) return UIs.placeholder;

    final scheme = Theme.of(context).colorScheme;
    final hairline = scheme.outlineVariant.withValues(alpha: 0.22);
    final headStyle = TextStyle(
      fontSize: 10,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.5,
      color: scheme.outline,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (onOpen case final tap?)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: tap,
                    child: MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Text(
                          libL10n.process,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Semantics(
                  button: true,
                  label: libL10n.process,
                  child: Material(
                    type: MaterialType.transparency,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(6),
                      hoverColor: scheme.onSurface.withValues(alpha: 0.06),
                      onTap: tap,
                      child: Padding(
                        padding: const EdgeInsets.all(3),
                        child: Icon(
                          Icons.chevron_right,
                          size: 16,
                          color: scheme.outline,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        Container(
          padding: const EdgeInsets.only(bottom: 5),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: hairline, width: 0.7)),
          ),
          child: Row(
            children: [
              Expanded(
                flex: 2,
                child: Text(
                  'PID',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: headStyle,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                flex: 6,
                child: Text(
                  'COMMAND',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: headStyle,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                flex: 2,
                child: Text(
                  'CPU',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: headStyle,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                flex: 2,
                child: Text(
                  'MEM',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: headStyle,
                ),
              ),
            ],
          ),
        ),
        for (final p in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Expanded(
                  flex: 2,
                  child: Text(
                    '${p.pid}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: UIs.text11Grey.copyWith(
                      fontFeatures: kTabularFigures,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  flex: 6,
                  child: Text(
                    p.command,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: scheme.onSurface.withValues(alpha: 0.88),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  flex: 2,
                  child: Text(
                    p.cpuPercent.isFinite
                        ? '${p.cpuPercent >= 100 ? p.cpuPercent.toStringAsFixed(0) : p.cpuPercent.toStringAsFixed(1)}%'
                        : '--',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface,
                      fontFeatures: kTabularFigures,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  flex: 2,
                  child: Text(
                    p.memPercent.isFinite
                        ? '${p.memPercent.toStringAsFixed(1)}%'
                        : '--',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: UIs.text11Grey.copyWith(
                      fontFeatures: kTabularFigures,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Compact 3-column live resource summary table rendered under the CPU Cores
/// heatmap inside the right-hand Bento hero card when no top-process telemetry
/// is available. Tapping any row switches the focused chart on the left.
class DetailHeroResourceTable extends StatelessWidget {
  const DetailHeroResourceTable({
    super.key,
    required this.metrics,
    required this.selected,
    required this.onSelect,
  });

  final List<DetailMetric> metrics;
  final ServerMetricKind selected;
  final ValueChanged<ServerMetricKind> onSelect;

  @override
  Widget build(BuildContext context) {
    final rows = [
      for (final m in metrics)
        if (m.kind != ServerMetricKind.cpu && m.error == null) m,
    ].take(4).toList();
    if (rows.isEmpty) return UIs.placeholder;

    final scheme = Theme.of(context).colorScheme;
    final hairline = scheme.outlineVariant.withValues(alpha: 0.22);
    final headStyle = TextStyle(
      fontSize: 10,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.5,
      color: scheme.outline,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.only(bottom: 5),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: hairline, width: 0.7)),
          ),
          child: Row(
            children: [
              Expanded(
                flex: 3,
                child: Text(
                  'METRIC',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: headStyle,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                flex: 5,
                child: Text(
                  'DETAIL',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: headStyle,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                flex: 3,
                child: Text(
                  'VALUE',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: headStyle,
                ),
              ),
            ],
          ),
        ),
        for (final m in rows)
          InkWell(
            borderRadius: BorderRadius.circular(5),
            onTap: () => onSelect(m.kind),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 5.5),
              child: Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: Text(
                      m.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: m.kind == selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: m.kind == selected
                            ? scheme.primary
                            : scheme.outline,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    flex: 5,
                    child: Text(
                      m.note.isNotEmpty ? m.note : m.bigNote,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: UIs.text11Grey.copyWith(
                        color: scheme.onSurface.withValues(alpha: 0.8),
                        fontFeatures: kTabularFigures,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    flex: 3,
                    child: Text(
                      m.value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: m.kind == selected
                            ? scheme.primary
                            : scheme.onSurface,
                        fontFeatures: kTabularFigures,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Compact 5-column S.M.A.R.T. table rendered inside the Storage & S.M.A.R.T.
/// card with colored health verdict pills and tap-to-inspect attribute sheets.
class DetailSmartTable extends StatelessWidget {
  const DetailSmartTable({
    super.key,
    required this.smarts,
    required this.style,
    required this.onTapSmart,
  });

  final List<DiskSmart> smarts;
  final StatusLayoutStyle style;
  final ValueChanged<DiskSmart> onTapSmart;

  @override
  Widget build(BuildContext context) {
    if (smarts.isEmpty) return UIs.placeholder;
    final scheme = Theme.of(context).colorScheme;
    final isCrisp = style == StatusLayoutStyle.crisp;
    final hairline = scheme.outlineVariant.withValues(
      alpha: isCrisp ? 0.45 : 0.22,
    );
    final headStyle = TextStyle(
      fontSize: 10,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.5,
      color: scheme.outline,
    );

    ({String label, Color color}) badgeOf(DiskSmart s) {
      if (s.notApplicable) return (label: 'N/A', color: scheme.outline);
      if (s.healthy == false) return (label: 'FAIL', color: scheme.error);
      if (s.healthy == null || s.faults.isNotEmpty) {
        return (label: 'WARN', color: const Color(0xFFFBBF24));
      }
      return (label: 'PASSED', color: StatePalette.running);
    }

    String wearOf(DiskSmart s) {
      if (s.ssdLifeLeft case final left?) {
        return '${(100 - left).clamp(0, 100)}%';
      }
      if (s.powerOnHours case final h?) return '${h}h';
      return '--';
    }

    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        isCrisp ? 4 : 16,
        6,
        isCrisp ? 4 : 16,
        4,
      ),
      child: LayoutBuilder(
        builder: (_, cons) {
          final showModel = cons.maxWidth >= 340.0 * scale.clamp(1.0, 1.5);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.only(bottom: 6),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: hairline, width: 0.7)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: Text(
                        'DRIVE',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: headStyle,
                      ),
                    ),
                    if (showModel) ...[
                      const SizedBox(width: 6),
                      Expanded(
                        flex: 5,
                        child: Text(
                          'MODEL',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: headStyle,
                        ),
                      ),
                    ],
                    const SizedBox(width: 6),
                    Expanded(
                      flex: 2,
                      child: Text(
                        'TEMP',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                        style: headStyle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      flex: 2,
                      child: Text(
                        'WEAR',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                        style: headStyle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      flex: 3,
                      child: Text(
                        'HEALTH',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                        style: headStyle,
                      ),
                    ),
                  ],
                ),
              ),
              for (final (i, s) in smarts.indexed) ...[
                if (i > 0) Divider(height: 1, thickness: 0.5, color: hairline),
                () {
                  final badge = badgeOf(s);
                  final temp = s.temperature;
                  final validTemp = temp != null && temp.isFinite;
                  final hot = validTemp && temp >= 60;
                  final row = Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: Text(
                            s.device,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              fontFeatures: kTabularFigures,
                            ),
                          ),
                        ),
                        if (showModel) ...[
                          const SizedBox(width: 6),
                          Expanded(
                            flex: 5,
                            child: Text(
                              s.model ?? '--',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: UIs.text11Grey.copyWith(
                                color: scheme.onSurface.withValues(alpha: 0.8),
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(width: 6),
                        Expanded(
                          flex: 2,
                          child: Text(
                            validTemp ? '${temp.round()}°C' : '--',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.right,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: hot
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: hot
                                  ? const Color(0xFFFBBF24)
                                  : scheme.onSurface.withValues(alpha: 0.85),
                              fontFeatures: kTabularFigures,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          flex: 2,
                          child: Text(
                            wearOf(s),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.right,
                            style: UIs.text11Grey.copyWith(
                              fontFeatures: kTabularFigures,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          flex: 3,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: badge.color.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(
                                badge.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: badge.color,
                                  fontFeatures: kTabularFigures,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                  return s.notApplicable
                      ? row
                      : InkWell(onTap: () => onTapSmart(s), child: row);
                }(),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// Compact 4-column block devices table (`DRIVE | MODEL | SIZE | TYPE`)
/// rendered inside the Storage card when SMART telemetry is unavailable.
class DetailBlockDevicesTable extends StatelessWidget {
  const DetailBlockDevicesTable({
    super.key,
    required this.devices,
    required this.style,
    required this.onTap,
  });

  final List<BlockDevice> devices;
  final StatusLayoutStyle style;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    if (devices.isEmpty) return UIs.placeholder;
    final scheme = Theme.of(context).colorScheme;
    final isCrisp = style == StatusLayoutStyle.crisp;
    final hairline = scheme.outlineVariant.withValues(
      alpha: isCrisp ? 0.45 : 0.22,
    );
    final headStyle = TextStyle(
      fontSize: 10,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.5,
      color: scheme.outline,
    );
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        isCrisp ? 4 : 16,
        6,
        isCrisp ? 4 : 16,
        4,
      ),
      child: LayoutBuilder(
        builder: (_, cons) {
          final showModel = cons.maxWidth >= 360.0 * scale.clamp(1.0, 1.5);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.only(bottom: 6),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: hairline, width: 0.7),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: Text(
                        'DRIVE',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: headStyle,
                      ),
                    ),
                    if (showModel) ...[
                      const SizedBox(width: 6),
                      Expanded(
                        flex: 5,
                        child: Text(
                          'MODEL',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: headStyle,
                        ),
                      ),
                    ],
                    const SizedBox(width: 6),
                    Expanded(
                      flex: 3,
                      child: Text(
                        'SIZE',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                        style: headStyle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      flex: 3,
                      child: Text(
                        'BUS',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                        style: headStyle,
                      ),
                    ),
                  ],
                ),
              ),
              for (final (i, d) in devices.indexed) ...[
                if (i > 0) Divider(height: 1, thickness: 0.5, color: hairline),
                InkWell(
                  onTap: onTap,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: Text(
                            d.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              fontFeatures: kTabularFigures,
                            ),
                          ),
                        ),
                        if (showModel) ...[
                          const SizedBox(width: 6),
                          Expanded(
                            flex: 5,
                            child: Text(
                              d.model?.trim().isNotEmpty == true
                                  ? d.model!.trim()
                                  : '--',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: UIs.text11Grey.copyWith(
                                color: scheme.onSurface.withValues(alpha: 0.8),
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(width: 6),
                        Expanded(
                          flex: 3,
                          child: Text(
                            d.size > 0 ? d.size.bytes2Str : '--',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.right,
                            style: UIs.text11Grey.copyWith(
                              fontFeatures: kTabularFigures,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          flex: 3,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: scheme.onSurface.withValues(alpha: 0.06),
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(
                                (d.tran?.trim().isNotEmpty == true
                                        ? d.tran!.trim()
                                        : d.kind)
                                    .toUpperCase(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: scheme.onSurfaceVariant,
                                  fontFeatures: kTabularFigures,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// Compact 6-column Proxmox / Virt guests table (`ID | GUEST | TYPE | CPU |
/// MEMORY | STATE`) rendered inside the PVE detail card.
class DetailPveGuestsTable extends StatelessWidget {
  const DetailPveGuestsTable({
    super.key,
    required this.guests,
    required this.statsOf,
    required this.style,
    this.onTapGuest,
  });

  final List<VirtGuest> guests;
  final VirtStats? Function(String id) statsOf;
  final StatusLayoutStyle style;
  final ValueChanged<VirtGuest>? onTapGuest;

  @override
  Widget build(BuildContext context) {
    final visible = guests.take(8).toList();
    if (visible.isEmpty) return UIs.placeholder;
    final scheme = Theme.of(context).colorScheme;
    final isCrisp = style == StatusLayoutStyle.crisp;
    final hairline = scheme.outlineVariant.withValues(
      alpha: isCrisp ? 0.45 : 0.22,
    );
    final headStyle = TextStyle(
      fontSize: 10,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.5,
      color: scheme.outline,
    );
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;

    Color stateColor(VirtGuestState st) => switch (st) {
      VirtGuestState.running => StatePalette.running,
      VirtGuestState.paused => StatePalette.warn,
      _ => scheme.outline,
    };

    String memText(VirtGuest g, VirtStats? st) {
      final used = st?.memUsedBytes;
      final total = st?.memTotalBytes ?? g.memBytes;
      if (used != null && total != null && total > 0) {
        return '${used.bytes2Str} / ${total.bytes2Str}';
      }
      if (total != null && total > 0) return total.bytes2Str;
      return '--';
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(
        isCrisp ? 4 : 16,
        2,
        isCrisp ? 4 : 16,
        6,
      ),
      child: LayoutBuilder(
        builder: (_, cons) {
          final showMem = cons.maxWidth >= 380 * scale.clamp(1.0, 1.5);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.only(bottom: 6),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: hairline, width: 0.7),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: Text(
                        'ID',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: headStyle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      flex: 4,
                      child: Text(
                        'GUEST',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: headStyle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      flex: 2,
                      child: Text(
                        'TYPE',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: headStyle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      flex: 2,
                      child: Text(
                        'CPU',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                        style: headStyle,
                      ),
                    ),
                    if (showMem) ...[
                      const SizedBox(width: 6),
                      Expanded(
                        flex: 5,
                        child: Text(
                          'MEMORY',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.right,
                          style: headStyle,
                        ),
                      ),
                    ],
                    const SizedBox(width: 6),
                    Expanded(
                      flex: 3,
                      child: Text(
                        'STATE',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                        style: headStyle,
                      ),
                    ),
                  ],
                ),
              ),
              for (final (i, g) in visible.indexed) ...[
                if (i > 0) Divider(height: 1, thickness: 0.5, color: hairline),
                () {
                  final st = statsOf(g.id);
                  final cpu = st?.cpu;
                  final color = stateColor(g.state);
                  final kindLabel =
                      g.kind == VirtGuestKind.lxc ? 'LXC' : 'VM';
                  final row = Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: Text(
                            g.vmid?.toString() ?? '--',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: UIs.text11Grey.copyWith(
                              fontFeatures: kTabularFigures,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          flex: 4,
                          child: Text(
                            g.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          flex: 2,
                          child: Text(
                            kindLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: UIs.text11Grey.copyWith(
                              fontFeatures: kTabularFigures,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          flex: 2,
                          child: Text(
                            cpu != null && cpu.isFinite
                                ? '${cpu.toStringAsFixed(0)}%'
                                : '--',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.right,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: scheme.onSurface,
                              fontFeatures: kTabularFigures,
                            ),
                          ),
                        ),
                        if (showMem) ...[
                          const SizedBox(width: 6),
                          Expanded(
                            flex: 5,
                            child: Text(
                              memText(g, st),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.right,
                              style: UIs.text11Grey.copyWith(
                                fontFeatures: kTabularFigures,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(width: 6),
                        Expanded(
                          flex: 3,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(
                                g.state.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: color,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                  return onTapGuest == null
                      ? row
                      : InkWell(onTap: () => onTapGuest!(g), child: row);
                }(),
              ],
            ],
          );
        },
      ),
    );
  }
}
