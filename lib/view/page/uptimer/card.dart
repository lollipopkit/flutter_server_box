import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/data/model/uptimer/uptimer.dart';
import 'package:server_box/data/provider/server/reading_fmt.dart';
import 'package:server_box/data/provider/uptimer/uptimer.dart';
import 'package:server_box/data/res/chart_palette.dart';
import 'package:server_box/view/page/server/card/density.dart';
import 'package:server_box/view/page/server/card/sizes.dart';
import 'package:server_box/view/page/server/card/status_shell.dart';
import 'package:server_box/view/page/server/card/style.dart';
import 'package:server_box/view/page/server/metric_row.dart';
import 'package:server_box/view/page/server/tab/element_flight.dart';
import 'package:server_box/view/page/uptimer/common.dart';

/// Status-tab card for an Uptimer monitor, matching [ServerCard] and [BmcCard]
/// across all three density modes (`cards`, `rows`, `grid`) and both styles.
final class UptimerCard extends ConsumerWidget {
  final UptimerMonitorCard monitor;
  final ServerListDensity density;
  final StatusLayoutStyle? style;
  final RowCardPosition rowPosition;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool? selected;
  final bool highlighted;
  final FlightAnchorBinding? stripAnchor;
  final bool hideStrip;
  final bool opensInPlace;

  const UptimerCard({
    super.key,
    required this.monitor,
    required this.density,
    this.style,
    this.rowPosition = RowCardPosition.single,
    required this.onTap,
    this.onLongPress,
    this.selected,
    this.highlighted = false,
    this.stripAnchor,
    this.hideStrip = false,
    this.opensInPlace = false,
  });

  static ({int count, double height, double gap, double radius}) stripSpecFor(
    ServerListDensity density,
  ) => switch (density) {
    ServerListDensity.rows => (count: 24, height: 9, gap: 2, radius: 1.5),
    ServerListDensity.grid => (count: 14, height: 6, gap: 1.5, radius: 1.5),
    ServerListDensity.cards || ServerListDensity.auto => (
      count: 28,
      height: 16,
      gap: 2,
      radius: 2,
    ),
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final layoutStyle = style ?? StatusLayoutPref.current;
    final busy = ref.watch(
      uptimerProvider.select(
        (s) => s.busyIds.contains(monitor.id) || s.isLoading,
      ),
    );
    final incidents = ref.watch(
      uptimerProvider.select((s) => s.incidentsFor(monitor.id)),
    );
    final maintenance = ref.watch(
      uptimerProvider.select((s) => s.activeMaintenanceFor(monitor.id)),
    );

    final body = switch (density) {
      ServerListDensity.rows => _buildRow(
        context,
        ref,
        busy: busy,
        layoutStyle: layoutStyle,
      ),
      ServerListDensity.grid => _buildGridTile(
        context,
        ref,
        busy: busy,
        layoutStyle: layoutStyle,
      ),
      ServerListDensity.cards || ServerListDensity.auto => _buildCard(
        context,
        ref,
        busy: busy,
        incidents: incidents,
        maintenance: maintenance,
        layoutStyle: layoutStyle,
      ),
    };
    final accent = switch (monitor.status) {
      UptimerMonitorStatus.down => StatePalette.failed,
      UptimerMonitorStatus.maintenance => StatePalette.warn,
      _ when incidents.isNotEmpty => StatePalette.failed,
      _ => null,
    };
    return StatusDensityCard(
      density: density,
      style: layoutStyle,
      rowPosition: rowPosition,
      highlighted: highlighted,
      leftAccentColor: accent,
      onTap: onTap,
      onLongPress: onLongPress,
      child: body,
    );
  }

  Color get _dotColor => uptimerStatusColor(monitor.status);

  String _headerRightText() {
    if (monitor.status == UptimerMonitorStatus.up &&
        monitor.uptime30d.uptimePct != null) {
      return formatUptimePct(monitor.uptime30d.uptimePct);
    }
    return uptimerStatusText(monitor.status);
  }

  Color _headerRightColor(ColorScheme scheme) => switch (monitor.status) {
    UptimerMonitorStatus.down => StatePalette.failed,
    UptimerMonitorStatus.maintenance => StatePalette.warn,
    UptimerMonitorStatus.paused || UptimerMonitorStatus.unknown => Colors.grey,
    UptimerMonitorStatus.up => scheme.onSurfaceVariant,
  };

  Widget _buildMark(BuildContext context, StatusLayoutStyle layoutStyle) {
    final scheme = Theme.of(context).colorScheme;
    if (layoutStyle == StatusLayoutStyle.bento) {
      return StatusBentoMark(
        icon: Icon(uptimerTypeIcon(monitor.type), size: 16),
        dotColor: _dotColor,
        highlighted: highlighted,
      );
    }
    return StatusMarkBadge(
      icon: uptimerTypeIcon(monitor.type),
      dotColor: _dotColor,
      cutoutBg: highlighted ? scheme.secondaryContainer : cardColorOf(context),
    );
  }

  Widget _buildAction(
    BuildContext context,
    WidgetRef ref, {
    required bool busy,
  }) {
    final Widget child = busy
        ? const SizedBox.square(dimension: 19, child: SizedLoading(19, padding: 2))
        : const Icon(Icons.refresh, size: 19, color: Colors.grey);
    return StatusCardActionSlot(
      onPressed: busy
          ? null
          : () => unawaited(
              ref.read(uptimerProvider.notifier).refresh(force: true),
            ),
      semanticLabel: libL10n.refresh,
      selected: selected,
      child: child,
    );
  }

  Widget _buildStrip(ServerListDensity density) {
    final spec = stripSpecFor(density);
    final strip = UptimerHeartbeatStrip(
      heartbeats: monitor.heartbeats,
      count: spec.count,
      height: spec.height,
      gap: spec.gap,
      radius: spec.radius,
    );
    return IgnorePointer(
      ignoring: hideStrip,
      child: Opacity(
        opacity: hideStrip ? 0 : 1,
        child: FlightAnchor(
          binding: stripAnchor,
          child: UptimerStripHero(
            monitorId: monitor.id,
            enabled: !opensInPlace,
            child: strip,
          ),
        ),
      ),
    );
  }

  Widget _buildCard(
    BuildContext context,
    WidgetRef ref, {
    required bool busy,
    required List<UptimerIncident> incidents,
    required List<UptimerMaintenanceWindow> maintenance,
    required StatusLayoutStyle layoutStyle,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final metaLeft = _metaLeftText();
    final metaRight = _metaRightText();
    final alertBanner = _buildAlertBanner(incidents, maintenance);
    final isDown = monitor.status == UptimerMonitorStatus.down;
    final pctText = monitor.uptime30d.uptimePct != null
        ? formatUptimePct(monitor.uptime30d.uptimePct)
        : uptimerStatusText(monitor.status);
    final wellBg = highlighted
        ? scheme.onSecondaryContainer.withValues(alpha: 0.09)
        : scheme.surfaceContainer;

    final body = layoutStyle == StatusLayoutStyle.crisp
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        pctText,
                        style: TextStyle(
                          fontSize: 22,
                          height: 1,
                          fontWeight: FontWeight.w600,
                          color: isDown ? StatePalette.failed : null,
                          fontFeatures: kTabularFigures,
                        ),
                      ),
                      if (metaRight != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          metaRight,
                          style: TextStyle(
                            fontSize: 11,
                            color: scheme.outline,
                            fontFeatures: kTabularFigures,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(width: 13),
                  Expanded(child: _buildStrip(ServerListDensity.cards)),
                ],
              ),
              if (alertBanner != null) ...[
                const SizedBox(height: 8),
                alertBanner,
              ] else ...[
                const SizedBox(height: 8),
                Divider(
                  height: Hairline.thickness,
                  thickness: Hairline.thickness,
                  color: Hairline.color(context),
                ),
                const SizedBox(height: 6),
                Text(
                  metaLeft,
                  style: TextStyle(
                    fontSize: 11,
                    color: scheme.outline,
                    fontFeatures: kTabularFigures,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(11, 9, 11, 9),
                decoration: BoxDecoration(
                  color: wellBg,
                  borderRadius: kStatusCompactRadius,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Flexible(
                          flex: 0,
                          child: Text(
                            pctText,
                            style: TextStyle(
                              fontSize: 20,
                              height: 1,
                              fontWeight: FontWeight.w600,
                              color: isDown ? StatePalette.failed : null,
                              fontFeatures: kTabularFigures,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (monitor.uptime30d.uptimePct != null) ...[
                          const SizedBox(width: 7),
                          Text(
                            uptimerStatusText(monitor.status),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: _dotColor,
                            ),
                            maxLines: 1,
                          ),
                        ],
                        const SizedBox(width: 7),
                        Expanded(
                          child: metaRight == null
                              ? const SizedBox.shrink()
                              : Text(
                                  metaRight,
                                  textAlign: TextAlign.end,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: scheme.outline,
                                    fontFeatures: kTabularFigures,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _buildStrip(ServerListDensity.cards),
                  ],
                ),
              ),
              if (alertBanner != null) ...[
                const SizedBox(height: 7),
                alertBanner,
              ],
            ],
          );

    return StatusCardShell(
      name: monitor.name,
      subtitle: metaLeft,
      subtitleColor: isDown ? StatePalette.failed : null,
      mark: _buildMark(context, layoutStyle),
      dotColor: _dotColor,
      style: layoutStyle,
      selected: selected,
      // Bento's well already carries the percentage and the state.
      rightText: layoutStyle == StatusLayoutStyle.crisp
          ? _headerRightText()
          : null,
      rightMaxWidthFraction: 0.42,
      rightStyle: TextStyle(
        fontSize: 11,
        height: 1.2,
        fontWeight: isDown ? FontWeight.w600 : FontWeight.w400,
        color: _headerRightColor(scheme),
        fontFeatures: kTabularFigures,
      ),
      action: _buildAction(context, ref, busy: busy),
      body: body,
    );
  }

  String _metaLeftText() {
    if (monitor.type == UptimerMonitorType.heartbeat) {
      final ping = formatRelativeUnix(monitor.lastPingAt);
      return '${monitor.type.shortLabel} · $ping';
    }
    final addr = monitor.displayAddr;
    if (addr == monitor.type.shortLabel) {
      return '${monitor.type.shortLabel} · ${formatRelativeUnix(monitor.lastCheckedAt)}';
    }
    return '${monitor.type.shortLabel} · $addr';
  }

  String? _metaRightText() {
    if (monitor.lastLatencyMs case final ms?) return formatLatencyMs(ms);
    if (monitor.uptime30d.uptimePct case final pct?
        when monitor.status != UptimerMonitorStatus.up) {
      return formatUptimePct(pct);
    }
    return null;
  }

  Widget? _buildAlertBanner(
    List<UptimerIncident> incidents,
    List<UptimerMaintenanceWindow> maintenance,
  ) {
    final (IconData icon, Color tone, String title)? alert =
        incidents.isNotEmpty
        ? (Icons.error_outline, StatePalette.failed, incidents.first.title)
        : maintenance.isNotEmpty
        ? (Icons.build_outlined, StatePalette.warn, maintenance.first.title)
        : null;
    if (alert == null) return null;

    return StatusNoticeBanner(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      color: alert.$2.withValues(alpha: 0.11),
      child: Row(
        children: [
          Icon(alert.$1, size: 14, color: alert.$2),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              alert.$3,
              style: TextStyle(
                fontSize: 11,
                height: 1.25,
                fontWeight: FontWeight.w500,
                color: alert.$2,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRow(
    BuildContext context,
    WidgetRef ref, {
    required bool busy,
    required StatusLayoutStyle layoutStyle,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final uptimeStr = monitor.uptime30d.uptimePct != null
        ? formatUptimePct(monitor.uptime30d.uptimePct)
        : '—';
    final detailStr = monitor.lastLatencyMs != null
        ? formatLatencyMs(monitor.lastLatencyMs)
        : monitor.type.shortLabel;

    return StatusRowShell(
      name: monitor.name,
      subtitle: monitor.type.shortLabel,
      leadingIcon: Icon(
        uptimerTypeIcon(monitor.type),
        size: 15,
        color: scheme.onSurfaceVariant,
      ),
      dotColor: _dotColor,
      style: layoutStyle,
      rowPosition: rowPosition,
      selected: selected,
      rightWord: uptimerStatusText(monitor.status),
      rightColor: _headerRightColor(scheme),
      narrowBottom: _buildStrip(ServerListDensity.rows),
      middleBuilder: (wide) => Row(
        children: [
          Expanded(child: _buildStrip(ServerListDensity.rows)),
          const SizedBox(width: 11),
          SizedBox(
            width: 56,
            child: Text(
              uptimeStr,
              textAlign: TextAlign.end,
              style: const TextStyle(
                fontSize: 11.5,
                height: 1,
                fontWeight: FontWeight.w600,
                fontFeatures: kTabularFigures,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      extraWideColumnsBuilder: (wide) {
        final cols = ServerCardSizes.rowLayout(
          wide,
          isCrisp: layoutStyle == StatusLayoutStyle.crisp,
        );
        return [
          if (cols.showNet) ...[
            const SizedBox(width: 11),
            SizedBox(
              width: cols.netWidth,
              child: Text(
                detailStr,
                textAlign: TextAlign.end,
                style: TextStyle(
                  fontSize: 11,
                  height: 1,
                  color: scheme.onSurfaceVariant,
                  fontFeatures: kTabularFigures,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ];
      },
      action: _buildAction(context, ref, busy: busy),
    );
  }

  Widget _buildGridTile(
    BuildContext context,
    WidgetRef ref, {
    required bool busy,
    required StatusLayoutStyle layoutStyle,
  }) {
    final isDown = monitor.status == UptimerMonitorStatus.down;
    final isMaint = monitor.status == UptimerMonitorStatus.maintenance;
    final hasTelemetry =
        monitor.uptime30d.uptimePct != null ||
        monitor.lastLatencyMs != null ||
        monitor.heartbeats.isNotEmpty;
    final collapsed = !hasTelemetry;
    final isUp = monitor.status == UptimerMonitorStatus.up;
    final pct = monitor.uptime30d.uptimePct;
    // The state now leads whenever it is not up: a paused monitor's 99% is
    // history, not what it is doing.
    final mainVal = isUp && pct != null
        ? formatUptimePct(pct)
        : uptimerStatusText(monitor.status);
    final latency = monitor.lastLatencyMs != null
        ? formatLatencyMs(monitor.lastLatencyMs)
        : null;
    final history = isUp || pct == null ? null : formatUptimePct(pct);

    return StatusGridTileShell(
      style: layoutStyle,
      selected: selected,
      compact: collapsed,
      action: collapsed ? _buildAction(context, ref, busy: busy) : null,
      dotColor: _dotColor,
      borderColor: isDown
          ? StatePalette.failed.withValues(alpha: 0.45)
          : isMaint
          ? StatePalette.warn.withValues(alpha: 0.45)
          : null,
      title: StatusGridTileShell.defaultTitle(monitor.name),
      tagText: monitor.type.shortLabel,
      valueText: mainVal,
      valueColor: isDown
          ? StatePalette.failed
          : isMaint
          ? StatePalette.warn
          : null,
      valueCompact: !isUp || pct == null,
      rightNote: latency ?? history,
      bentoBottom: _buildStrip(ServerListDensity.grid),
      crispSubLeft: monitor.type.shortLabel,
      crispSubLeading: monitor.heartbeats.isEmpty
          ? null
          : Padding(
              padding: const EdgeInsets.only(right: 8),
              child: _buildStrip(ServerListDensity.grid),
            ),
      crispSubRight: latency ?? history ?? '',
      crispEdgeValue: isDown
          ? 1.0
          : ((monitor.uptime30d.uptimePct ?? 0) / 100).clamp(0.0, 1.0),
      crispEdgeColor: _dotColor,
    );
  }
}
