import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/server/connection_stat.dart';
import 'package:server_box/data/model/server/server.dart';
import 'package:server_box/data/provider/server/metric.dart';
import 'package:server_box/data/provider/server/reading_fmt.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/res/chart_palette.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/view/page/server/card/style.dart';

/// How long back the recent list looks.
const _kRecentWindow = Duration(hours: 24);

/// How many of them it draws.
const _kRecentCount = 3;

/// Width below which Bento and Crisp overviews wrap metrics onto a second row
/// so CPU, Memory, and Disk remain visible on phones without crowding.
const _kCompactOverviewWidth = 560.0;

/// Width from which the alert/event pill displays text alongside its dot.
const _kShowEventTextWidth = 740.0;

/// Summary strip pinned above the Status list: online ratio, fleet CPU/RAM/Disk
/// meters, and the latest alert or connection event with an expandable drawer.
class ServerOverview extends ConsumerStatefulWidget {
  const ServerOverview({
    super.key,
    required this.ids,
    this.open = false,
    this.style,
  });

  final List<String> ids;
  final bool open;
  final StatusLayoutStyle? style;

  @override
  ConsumerState<ServerOverview> createState() => _ServerOverviewState();
}

final _overviewExpandedProvider = NotifierProvider.autoDispose
    .family<_OverviewExpandedNotifier, bool, Object>(
      _OverviewExpandedNotifier.new,
    );

final class _OverviewExpandedNotifier extends Notifier<bool> {
  _OverviewExpandedNotifier(this.key);

  final Object key;

  @override
  bool build() => false;

  void toggle() => state = !state;

  void collapse() {
    if (state) state = false;
  }
}

class _ServerOverviewState extends ConsumerState<ServerOverview> {
  final _stateKey = Object();
  Timer? _eventsRefreshTimer;

  bool get _expanded =>
      !widget.open && ref.watch(_overviewExpandedProvider(_stateKey));

  void _toggleExpanded() =>
      ref.read(_overviewExpandedProvider(_stateKey).notifier).toggle();

  @override
  void initState() {
    super.initState();
    // Periodically refresh relative event ages and re-evaluate the 24-hour
    // `recent()` cutoff even when narrow server metric selectors stay unchanged.
    _eventsRefreshTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) {
        if (mounted) setState(() {});
      },
    );
  }

  @override
  void dispose() {
    _eventsRefreshTimer?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(ServerOverview old) {
    super.didUpdateWidget(old);
    if (widget.open && !old.open) {
      Future.microtask(() {
        if (!mounted) return;
        ref.read(_overviewExpandedProvider(_stateKey).notifier).collapse();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.ids.isEmpty) return const SizedBox.shrink();

    final style = widget.style ?? StatusLayoutPref.current;
    final totals = _read(ref);
    final events = Stores.connectionStats.recent(
      limit: _kRecentCount,
      within: _kRecentWindow,
    );

    return RepaintBoundary(
      child: switch (style) {
        StatusLayoutStyle.bento => _buildBento(context, totals, events),
        StatusLayoutStyle.crisp => _buildCrisp(context, totals, events),
      },
    );
  }

  Widget _buildBento(
    BuildContext context,
    _Totals totals,
    List<ConnectionStat> events,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final said = _said(totals, events);

    return CardX(
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      child: AnimatedSize(
        duration: context.motion(Durations.medium2),
        curve: Curves.fastEaseInToSlowEaseOut,
        alignment: Alignment.topCenter,
        child: LayoutBuilder(
          builder: (context, cons) {
            final narrow = cons.maxWidth < _kCompactOverviewWidth;
            final showEventText = cons.maxWidth >= _kShowEventTextWidth;
            // The pill can cut the alert short at any width, so an active one
            // is always in the drawer too, with room of its own.
            final overInDrawer = totals.over != null;
            final canExpand = events.isNotEmpty || overInDrawer;
            final onlinePill = _bentoOnlinePill(
              scheme,
              totals,
              compact: narrow,
            );
            final metricsRow = _bentoMetricsRow(totals, narrow: narrow);
            final eventPill = said == null
                ? null
                : _bentoEventPill(
                    context,
                    scheme: scheme,
                    said: said,
                    hasEvents: canExpand,
                    showText: showEventText || narrow,
                    maxTextWidth: narrow
                        ? (cons.maxWidth * 0.44).clamp(110.0, 220.0)
                        : 240.0,
                  );

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: narrow ? 11 : 13,
                    vertical: 9,
                  ),
                  child: narrow
                      ? Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                onlinePill,
                                if (eventPill != null) ...[
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Align(
                                      alignment: Alignment.centerRight,
                                      child: eventPill,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 9),
                            metricsRow,
                          ],
                        )
                      : Row(
                          children: [
                            onlinePill,
                            const SizedBox(width: 13),
                            Expanded(flex: 3, child: metricsRow),
                            if (eventPill != null) ...[
                              const SizedBox(width: 11),
                              Flexible(
                                flex: 2,
                                child: Align(
                                  alignment: Alignment.centerRight,
                                  child: eventPill,
                                ),
                              ),
                            ],
                          ],
                        ),
                ),
                if (_expanded && canExpand)
                  Container(
                    color: scheme.surfaceContainer,
                    child: _eventsList(
                      context,
                      totals: totals,
                      events: events,
                      includeOverRow: overInDrawer,
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _bentoOnlinePill(
    ColorScheme scheme,
    _Totals totals, {
    required bool compact,
  }) {
    final allUp = totals.up == totals.count;
    return Container(
      constraints: const BoxConstraints(minHeight: 28),
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 9 : 11,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Dot(allUp ? StatePalette.running : StatePalette.warn),
          const SizedBox(width: 7),
          Text(
            '${totals.up}/${totals.count}',
            style: const TextStyle(
              fontSize: 13,
              height: 1,
              fontWeight: FontWeight.w600,
              fontFeatures: kTabularFigures,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            l10n.online,
            style: TextStyle(
              fontSize: 11,
              height: 1,
              color: scheme.outline,
            ),
          ),
        ],
      ),
    );
  }

  Widget _bentoMetricsRow(_Totals totals, {required bool narrow}) {
    final shares = totals.shares;
    return Row(
      children: [
        for (final (i, one) in shares.indexed) ...[
          if (i > 0) SizedBox(width: narrow ? 9 : 13),
          Expanded(
            child: _BentoMeterItem(share: one, compact: narrow),
          ),
        ],
      ],
    );
  }

  Widget _bentoEventPill(
    BuildContext context, {
    required ColorScheme scheme,
    required _Said said,
    required bool hasEvents,
    required bool showText,
    required double maxTextWidth,
  }) {
    final isAlert = said.color == StatePalette.warn ||
        said.color == StatePalette.failed;
    final bg = isAlert
        ? said.color.withValues(alpha: 0.13)
        : scheme.surfaceContainer;
    final fg = isAlert ? said.color : scheme.onSurface;

    final inner = Container(
      constraints: BoxConstraints(minHeight: 28, maxWidth: maxTextWidth + 56),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Dot(said.color),
          if (showText) ...[
            const SizedBox(width: 7),
            Flexible(
              child: Text(
                '${said.name} · ${said.text}',
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.1,
                  fontWeight: isAlert ? FontWeight.w500 : FontWeight.w400,
                  color: fg,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
          if (hasEvents) ...[
            const SizedBox(width: 3),
            AnimatedRotation(
              turns: _expanded ? 0.5 : 0,
              duration: context.motion(Durations.short4),
              child: Icon(
                Icons.expand_more,
                size: 16,
                color: isAlert ? said.color : Colors.grey,
              ),
            ),
          ],
        ],
      ),
    );

    if (!hasEvents) return inner;
    return Semantics(
      button: true,
      expanded: _expanded,
      label: libL10n.more,
      child: InkWell(
        borderRadius: BorderRadius.circular(30),
        onTap: _toggleExpanded,
        child: inner,
      ),
    );
  }

  Widget _buildCrisp(
    BuildContext context,
    _Totals totals,
    List<ConnectionStat> events,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final said = _said(totals, events);
    final allUp = totals.up == totals.count;

    return AnimatedSize(
      duration: context.motion(Durations.medium2),
      curve: Curves.fastEaseInToSlowEaseOut,
      alignment: Alignment.topCenter,
      child: LayoutBuilder(
        builder: (context, cons) {
          final narrow = cons.maxWidth < _kCompactOverviewWidth;
          final showEventText = cons.maxWidth >= _kShowEventTextWidth;
          final overInDrawer = totals.over != null;
          final hasEvents = events.isNotEmpty || overInDrawer;

          final statRow = Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _Dot(allUp ? StatePalette.running : StatePalette.warn),
              const SizedBox(width: 7),
              Text(
                '${totals.up}/${totals.count}',
                style: const TextStyle(
                  fontSize: 16,
                  height: 1,
                  fontWeight: FontWeight.w600,
                  fontFeatures: kTabularFigures,
                ),
              ),
              const SizedBox(width: 5),
              Text(
                l10n.online,
                style: TextStyle(fontSize: 11, color: scheme.outline),
              ),
            ],
          );

          final sharesRow = Wrap(
            spacing: narrow ? 13 : 17,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final one in totals.shares)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      ReadingFmt.pct(one.pct),
                      style: TextStyle(
                        fontSize: 15,
                        height: 1,
                        fontWeight: FontWeight.w600,
                        fontFeatures: kTabularFigures,
                        color: one.over ? StatePalette.warn : null,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      one.short,
                      style: TextStyle(
                        fontSize: 10,
                        height: 1,
                        fontWeight: FontWeight.w600,
                        color: scheme.outline,
                      ),
                    ),
                  ],
                ),
            ],
          );

          final eventControl = said == null
              ? null
              : Semantics(
                  button: hasEvents,
                  expanded: hasEvents ? _expanded : null,
                  label: libL10n.more,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(7),
                    onTap: hasEvents ? _toggleExpanded : null,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 4,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _Dot(said.color),
                          if (showEventText || narrow) ...[
                            const SizedBox(width: 6),
                            Flexible(
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth: narrow ? 200 : 240,
                                ),
                                child: Text(
                                  '${said.name} · ${said.text}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: said.color == StatePalette.running
                                        ? scheme.onSurfaceVariant
                                        : said.color,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ],
                          if (hasEvents) ...[
                            const SizedBox(width: 3),
                            AnimatedRotation(
                              turns: _expanded ? 0.5 : 0,
                              duration: context.motion(Durations.short4),
                              child: const Icon(
                                Icons.expand_more,
                                size: 16,
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                );

          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(3, 4, 3, 10),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: Hairline.color(context)),
                  ),
                ),
                child: narrow
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              statRow,
                              if (eventControl != null) ...[
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Align(
                                    alignment: Alignment.centerRight,
                                    child: eventControl,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 8),
                          sharesRow,
                        ],
                      )
                    : Row(
                        children: [
                          statRow,
                          Container(
                            width: Hairline.thickness,
                            height: 15,
                            margin: const EdgeInsets.symmetric(horizontal: 15),
                            color: Hairline.color(context),
                          ),
                          sharesRow,
                          if (eventControl != null) ...[
                            const SizedBox(width: 11),
                            Expanded(
                              child: Align(
                                alignment: Alignment.centerRight,
                                child: eventControl,
                              ),
                            ),
                          ],
                        ],
                      ),
              ),
              if (_expanded && hasEvents)
                Padding(
                  padding: const EdgeInsets.only(top: 7),
                  child: CardX(
                    margin: EdgeInsets.zero,
                    clipBehavior: Clip.antiAlias,
                    child: _eventsList(
                      context,
                      totals: totals,
                      events: events,
                      includeOverRow: overInDrawer,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _eventsList(
    BuildContext context, {
    required _Totals totals,
    required List<ConnectionStat> events,
    required bool includeOverRow,
  }) {
    final rows = <_Said>[
      if (includeOverRow && totals.over != null) _saidOver(totals.over!),
      for (final event in events) _saidOf(event),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, said) in rows.indexed)
          _RecentRow(said: said, drawTopBorder: i > 0),
      ],
    );
  }

  _Said? _said(_Totals totals, List<ConnectionStat> events) =>
      switch ((totals.over, events.firstOrNull)) {
        (final over?, _) => _saidOver(over),
        (_, final event?) => _saidOf(event),
        _ => null,
      };

  _Totals _read(WidgetRef ref) {
    var up = 0;
    var memUsed = 0.0;
    var memTotal = 0.0;
    var diskUsed = 0.0;
    var diskTotal = 0.0;
    var cpuSum = 0.0;
    var cpuCount = 0;
    (String, ServerAlertSummary)? over;

    for (final id in widget.ids) {
      final snap = ref.watch(
        serverProvider(id).select((srv) {
          final conn = srv.conn;
          if (conn != ServerConn.finished) {
            return (
              conn: conn,
              up: conn.index >= ServerConn.connected.index,
              finished: false,
              name: srv.spi.name,
              cpu: null as double?,
              memUsed: 0.0,
              memTotal: 0.0,
              diskUsed: 0.0,
              diskTotal: 0.0,
              alert: null as ServerAlertSummary?,
            );
          }
          final ss = srv.status;
          final usage = ss.diskUsage;
          return (
            conn: conn,
            up: true,
            finished: true,
            name: srv.spi.name,
            cpu: ss.cpu.usedPercent(coreIdx: 0),
            memUsed: ss.mem.total > 0 ? ss.mem.used.toDouble() : 0.0,
            memTotal: ss.mem.total > 0 ? ss.mem.total.toDouble() : 0.0,
            diskUsed: usage?.used.toDouble() ?? 0.0,
            diskTotal: usage?.size.toDouble() ?? 0.0,
            alert: serverFirstOverAlert(ss),
          );
        }),
      );
      if (snap.up) up++;
      if (!snap.finished) continue;

      if (snap.memTotal > 0) {
        memTotal += snap.memTotal;
        memUsed += snap.memUsed;
      }
      if (snap.diskTotal > 0) {
        diskTotal += snap.diskTotal;
        diskUsed += snap.diskUsed;
      }
      if (snap.cpu case final used?) {
        cpuSum += used;
        cpuCount++;
      }
      if (over == null && snap.alert != null) {
        over = (snap.name, snap.alert!);
      }
    }

    return _Totals(
      count: widget.ids.length,
      up: up,
      cpu: cpuCount == 0 ? null : cpuSum / cpuCount,
      mem: memTotal <= 0 ? null : memUsed / memTotal * 100,
      disk: diskTotal <= 0 ? null : diskUsed / diskTotal * 100,
      over: over,
    );
  }
}

class _BentoMeterItem extends StatelessWidget {
  const _BentoMeterItem({required this.share, required this.compact});

  final _Share share;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pct = (share.pct ?? 0) / 100;
    final label = Text(
      share.short,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 10,
        height: 1,
        fontWeight: FontWeight.w600,
        color: scheme.outline,
      ),
    );
    final valueStyle = TextStyle(
      fontSize: compact ? 11.5 : 12,
      height: 1,
      fontWeight: FontWeight.w600,
      fontFeatures: kTabularFigures,
      color: share.over ? StatePalette.warn : null,
    );
    final value = Text(
      ReadingFmt.pct(share.pct),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: valueStyle,
    );

    return LayoutBuilder(
      builder: (context, cons) {
        final scaler = MediaQuery.textScalerOf(context);
        final words =
            cachedTabularTextWidth(label.data, label.style, scaler) +
            cachedTabularTextWidth(value.data, value.style, scaler);

        // Label, bar and value on one line while the bar keeps some length.
        if (!compact && words + 14 + 24 <= cons.maxWidth) {
          return Row(
            children: [
              label,
              const SizedBox(width: 7),
              Expanded(
                child: MiniProgressBar(value: pct, height: 4, over: share.over),
              ),
              const SizedBox(width: 7),
              value,
            ],
          );
        }
        // Label and value over the bar, or one over the other when the two
        // do not fit side by side.
        final besides = words + 4 <= cons.maxWidth;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (besides)
              Row(
                children: [
                  Expanded(child: label),
                  const SizedBox(width: 4),
                  value,
                ],
              )
            else ...[
              label,
              const SizedBox(height: 3),
              value,
            ],
            const SizedBox(height: 4),
            MiniProgressBar(value: pct, height: 3.5, over: share.over),
          ],
        );
      },
    );
  }
}

typedef _Said = ({Color color, String name, String text, String? at});

_Said _saidOver((String, ServerAlertSummary) over) => (
  color: StatePalette.warn,
  name: over.$1,
  text: '${over.$2.label} ${over.$2.value}',
  at: null,
);

_Said _saidOf(ConnectionStat e) {
  final ok = e.result == ConnectionResult.success;
  return (
    color: ok ? StatePalette.running : StatePalette.failed,
    name: e.serverName,
    text: ok
        ? '${libL10n.conn} · ${e.durationMs} ms'
        : (e.errorMessage.isEmpty ? e.result.name : e.errorMessage),
    at: e.timestamp.toAgoStr(),
  );
}

typedef _Share = ({ServerMetricKind kind, String short, double? pct, bool over});

class _Totals {
  const _Totals({
    required this.count,
    required this.up,
    required this.cpu,
    required this.mem,
    required this.disk,
    required this.over,
  });

  final int count;
  final int up;
  final double? cpu;
  final double? mem;
  final double? disk;
  final (String, ServerAlertSummary)? over;

  List<_Share> get shares => [
    for (final (kind, name, pct) in [
      (ServerMetricKind.cpu, 'CPU', cpu),
      (ServerMetricKind.mem, libL10n.memory, mem),
      (ServerMetricKind.disk, libL10n.disk, disk),
    ])
      (
        kind: kind,
        short: shortMetricName(name),
        pct: pct,
        over: (pct ?? 0) >= kServerAlertPercent,
      ),
  ];
}

class _Dot extends StatelessWidget {
  const _Dot(this.color);

  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 7,
    height: 7,
    decoration: BoxDecoration(shape: BoxShape.circle, color: color),
  );
}

class _RecentRow extends StatelessWidget {
  const _RecentRow({required this.said, required this.drawTopBorder});

  final _Said said;
  final bool drawTopBorder;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 35,
      padding: const EdgeInsets.symmetric(horizontal: 13),
      decoration: drawTopBorder
          ? BoxDecoration(
              border: Border(top: BorderSide(color: Hairline.color(context))),
            )
          : null,
      child: Row(
        children: [
          _Dot(said.color),
          const SizedBox(width: 9),
          SizedBox(
            width: 96,
            child: Text(
              said.name,
              style: const TextStyle(
                fontSize: 12,
                height: 1.3,
                fontWeight: FontWeight.w500,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              said.text,
              style: const TextStyle(fontSize: 12, height: 1.3),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (said.at case final at?) ...[
            const SizedBox(width: 9),
            Text(
              at,
              style: const TextStyle(
                fontSize: 11,
                height: 1.3,
                color: Colors.grey,
                fontFeatures: kTabularFigures,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
