import 'package:fl_lib/fl_lib.dart';
import 'package:icons_plus/icons_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/app/scripts/cmd_types.dart';
import 'package:server_box/data/model/server/server.dart';
import 'package:server_box/data/provider/server/metric.dart';
import 'package:server_box/data/provider/server/reading_fmt.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/res/chart_palette.dart';
import 'package:server_box/src/rust/api/bmc.dart';
import 'package:server_box/view/page/server/card/name_hero.dart';
import 'package:server_box/view/page/server/card/sizes.dart';
import 'package:server_box/view/page/server/card/status_shell.dart';
import 'package:server_box/view/page/server/card/style.dart';
import 'package:server_box/view/page/server/card/title.dart';
import 'package:server_box/view/page/server/state_ui.dart';
import 'package:server_box/view/widget/dist_icon.dart';

/// A compact row for one server in `rows` density, adapting between Bento
/// (grouped CardX rows with 4px independent meters) and Crisp (borderless
/// hairline rows with trend sparkline and 2px rules), and switching to a
/// two-line phone layout below [ServerCardSizes.rowNarrowBreakpoint].
class ServerCardLine extends StatelessWidget {
  const ServerCardLine({
    super.key,
    required this.srv,
    required this.readings,
    required this.focus,
    this.style = StatusLayoutStyle.bento,
    this.rowPosition = RowCardPosition.single,
    this.stale,
    this.selected,
    this.heroName = false,
    this.bmcPower,
    this.bmcPowering = false,
    this.onBmcPowerOn,
  });

  final ServerState srv;
  final PowerState? bmcPower;
  final bool bmcPowering;
  final VoidCallback? onBmcPowerOn;
  final StatusLayoutStyle style;
  final RowCardPosition rowPosition;
  final bool heroName;
  final ServerCardReadings? readings;
  final ServerMetric? focus;
  final DateTime? stale;
  final bool? selected;

  bool get _isBmcOff =>
      srv.conn == ServerConn.failed && bmcPower == PowerState.off;

  Color get _dotColor => _isBmcOff
      ? StatePalette.idle
      : serverStateDot(srv, readings: readings);

  @override
  Widget build(BuildContext context) {
    final readings = this.readings;
    final focus = this.focus;
    final (word, wordColor) = _lineState(stale);
    final isCrisp = style == StatusLayoutStyle.crisp;

    final border = switch ((isCrisp, rowPosition.isFirst, rowPosition.isLast)) {
      (true, _, false) => Border(
        bottom: BorderSide(color: Hairline.color(context)),
      ),
      (false, false, _) => Border(
        top: BorderSide(color: Hairline.color(context)),
      ),
      _ => null,
    };

    return DecoratedBox(
      decoration: BoxDecoration(border: border),
      child: LayoutBuilder(
        builder: (context, cons) {
          final wide = cons.maxWidth;
          final narrow = wide < ServerCardSizes.rowNarrowBreakpoint;
          if (narrow) {
            return _buildNarrow(
              context,
              readings: readings,
              focus: focus,
              word: word,
              wordColor: wordColor,
              isCrisp: isCrisp,
            );
          }
          return _buildWide(
            context,
            wide: wide,
            readings: readings,
            focus: focus,
            word: word,
            wordColor: wordColor,
            isCrisp: isCrisp,
          );
        },
      ),
    );
  }

  Widget _buildWide(
    BuildContext context, {
    required double wide,
    required ServerCardReadings? readings,
    required ServerMetric? focus,
    required String word,
    required Color wordColor,
    required bool isCrisp,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final cols = ServerCardSizes.rowLayout(wide, isCrisp: isCrisp);
    final mark = isCrisp
        ? null
        : (distIcon(srv.spi.id, size: 15) ??
              Icon(
                BoxIcons.bx_server,
                size: 15,
                color: scheme.onSurfaceVariant,
              ));
    final cpu = _metricOf(readings, ServerMetricKind.cpu);
    final mem = _metricOf(readings, ServerMetricKind.mem);
    final disk = _metricOf(readings, ServerMetricKind.disk);
    final netVal =
        readings?.all
            .firstWhereOrNull((m) => m.kind == ServerMetricKind.netSpeed)
            ?.value ??
        '';
    final subMeta = _rowSubtitle(readings, isCrisp: isCrisp);

    return ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: isCrisp ? ServerCardSizes.rowCrisp : ServerCardSizes.row,
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: isCrisp ? 7 : 13,
          vertical: 5,
        ),
        child: Row(
          children: [
            if (selected case final sel?) ServerCardCheck(selected: sel),
            SizedBox(
              width: cols.nameWidth,
              child: Row(
                children: [
                  Container(
                    width: ServerCardSizes.dot,
                    height: ServerCardSizes.dot,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _dotColor,
                    ),
                  ),
                  const SizedBox(width: 9),
                  if (mark != null) ...[mark, const SizedBox(width: 7)],
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ServerNameHero(
                          id: srv.spi.id,
                          enabled: heroName,
                          child: Text(
                            srv.spi.name,
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.2,
                              fontWeight: isCrisp
                                  ? FontWeight.w500
                                  : FontWeight.w600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (subMeta != null)
                          Text(
                            subMeta,
                            style: TextStyle(
                              fontSize: 10,
                              height: 1.15,
                              color: scheme.outline,
                              fontFeatures: kTabularFigures,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 11),
            if (cols.showSpark) ...[
              SizedBox(
                width: 52,
                height: 18,
                child:
                    cpu != null &&
                        MiniSparkline.hasDrawableSamples(cpu.samples, 12)
                    ? MiniSparkline(
                        samples: cpu.samples,
                        color: stale != null
                            ? StatePalette.idle
                            : cpu.over
                            ? StatePalette.warn
                            : ChartPalette.accent,
                        strokeWidth: 1.4,
                        maxSamples: 12,
                      )
                    : null,
              ),
              const SizedBox(width: 11),
            ],
            if (focus == null)
              Expanded(child: _lineMiddle())
            else
              Expanded(
                child: Row(
                  children: [
                    Expanded(
                      child: _meterColumn(
                        context,
                        label: 'CPU',
                        metric: cpu ?? focus,
                        isCrisp: isCrisp,
                        stale: stale != null,
                      ),
                    ),
                    SizedBox(width: cols.meterGap),
                    Expanded(
                      child: _meterColumn(
                        context,
                        label: shortMetricName(libL10n.memory),
                        metric: mem,
                        isCrisp: isCrisp,
                        stale: stale != null,
                      ),
                    ),
                    SizedBox(width: cols.meterGap),
                    Expanded(
                      child: _meterColumn(
                        context,
                        label: shortMetricName(libL10n.disk),
                        metric: disk,
                        isCrisp: isCrisp,
                        stale: stale != null,
                      ),
                    ),
                  ],
                ),
              ),
            if (cols.showNet) ...[
              const SizedBox(width: 11),
              SizedBox(
                width: cols.netWidth,
                child: Text(
                  netVal,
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
            const SizedBox(width: 11),
            SizedBox(
              width: cols.statusWidth,
              child: Text(
                word,
                textAlign: TextAlign.end,
                style: TextStyle(
                  fontSize: 11,
                  height: 1,
                  color: wordColor,
                  fontFeatures: kTabularFigures,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 5),
            if (srv.conn.busy)
              const SizedBox(width: ServerCardSizes.action)
            else
              ServerCardConnAction(
                srv: srv,
                selected: selected,
                bmcPower: bmcPower,
                bmcPowering: bmcPowering,
                onBmcPowerOn: onBmcPowerOn,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildNarrow(
    BuildContext context, {
    required ServerCardReadings? readings,
    required ServerMetric? focus,
    required String word,
    required Color wordColor,
    required bool isCrisp,
  }) {
    final cpu = _metricOf(readings, ServerMetricKind.cpu);
    final mem = _metricOf(readings, ServerMetricKind.mem);
    final disk = _metricOf(readings, ServerMetricKind.disk);
    final custom = srv.conn == ServerConn.finished && stale == null
        ? srv.cardTopRight
        : null;
    final line = custom == null
        ? word
        : word.isEmpty
        ? custom
        : '$custom · $word';

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: ServerCardSizes.rowNarrow),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: isCrisp ? 7 : 11,
          vertical: 7,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (selected case final sel?) ServerCardCheck(selected: sel),
                Container(
                  width: ServerCardSizes.dot,
                  height: ServerCardSizes.dot,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _dotColor,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ServerNameHero(
                    id: srv.spi.id,
                    enabled: heroName,
                    child: Text(
                      srv.spi.name,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.2,
                        fontWeight: isCrisp ? FontWeight.w500 : FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                if (line.isNotEmpty) ...[
                  const SizedBox(width: 7),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: custom == null ? 88 : 160,
                    ),
                    child: Text(
                      line,
                      textAlign: TextAlign.end,
                      style: TextStyle(
                        fontSize: 11,
                        height: 1,
                        color: wordColor,
                        fontFeatures: kTabularFigures,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
                const SizedBox(width: 3),
                if (srv.conn.busy)
                  const SizedBox(width: ServerCardSizes.action)
                else
                  ServerCardConnAction(
                    srv: srv,
                    selected: selected,
                    bmcPower: bmcPower,
                    bmcPowering: bmcPowering,
                    onBmcPowerOn: onBmcPowerOn,
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.only(left: 15),
              child: focus == null
                  ? _lineMiddle()
                  : Row(
                      children: [
                        Expanded(
                          child: _narrowMeterCell(
                            context,
                            label: 'CPU',
                            metric: cpu ?? focus,
                            stale: stale != null,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _narrowMeterCell(
                            context,
                            label: shortMetricName(libL10n.memory),
                            metric: mem,
                            stale: stale != null,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _narrowMeterCell(
                            context,
                            label: shortMetricName(libL10n.disk),
                            metric: disk,
                            stale: stale != null,
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _meterColumn(
    BuildContext context, {
    required String label,
    required ServerMetric? metric,
    required bool isCrisp,
    required bool stale,
  }) {
    final scheme = Theme.of(context).colorScheme;
    if (metric == null) {
      return Text(
        '—',
        textAlign: TextAlign.end,
        style: TextStyle(fontSize: 11, color: scheme.outline),
      );
    }

    if (isCrisp) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 9.5,
                  height: 1,
                  color: scheme.outline,
                ),
                maxLines: 1,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  metric.value,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1,
                    fontWeight: metric.over ? FontWeight.w600 : FontWeight.w500,
                    color: metric.over ? StatePalette.warn : null,
                    fontFeatures: kTabularFigures,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          MiniProgressBar(
            value: metric.percent ?? 0,
            height: 2,
            over: metric.over,
            stale: stale,
          ),
        ],
      );
    }

    return Row(
      children: [
        Expanded(
          child: MiniProgressBar(
            value: metric.percent ?? 0,
            height: 4.5,
            over: metric.over,
            stale: stale,
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 40,
          child: Text(
            metric.value,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontSize: 11.5,
              height: 1,
              fontWeight: metric.over ? FontWeight.w600 : FontWeight.w500,
              color: metric.over ? StatePalette.warn : null,
              fontFeatures: kTabularFigures,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _narrowMeterCell(
    BuildContext context, {
    required String label,
    required ServerMetric? metric,
    required bool stale,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 9.5,
                height: 1,
                fontWeight: FontWeight.w600,
                color: scheme.outline,
              ),
              maxLines: 1,
            ),
            const SizedBox(width: 3),
            Expanded(
              child: Text(
                metric?.value ?? '—',
                textAlign: TextAlign.end,
                style: TextStyle(
                  fontSize: 10.5,
                  height: 1,
                  fontWeight: FontWeight.w600,
                  color: (metric?.over ?? false) ? StatePalette.warn : null,
                  fontFeatures: kTabularFigures,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: 3.5),
        MiniProgressBar(
          value: metric?.percent ?? 0,
          height: 2.5,
          over: metric?.over ?? false,
          stale: stale,
        ),
      ],
    );
  }

  ServerMetric? _metricOf(
    ServerCardReadings? readings,
    ServerMetricKind kind,
  ) => readings?.all.firstWhereOrNull((m) => m.kind == kind);

  /// Under the name: the user's own `server_card_top_right` output first, in
  /// both styles; Bento adds temperature and cores after it.
  String? _rowSubtitle(ServerCardReadings? readings, {required bool isCrisp}) {
    // As the narrow row: a stale server's last output is not shown as now.
    final custom = srv.conn == ServerConn.finished && stale == null
        ? srv.cardTopRight
        : null;
    final tempVal = isCrisp
        ? null
        : readings?.all
              .firstWhereOrNull((m) => m.kind == ServerMetricKind.temp)
              ?.value;
    final cores = isCrisp ? 0 : srv.status.cpu.coresCount;
    final parts = <String>[
      ?custom,
      ?tempVal,
      if (cores > 0) '${cores}c',
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  /// Extracts a compact uptime token (`21d`, `5h`, `42m`) so the `UPTIME`
  /// column never duplicates temperature or ellipsizes.
  static String compactUptime(String? raw) {
    if (raw == null) return '';
    final s = raw.trim();
    if (s.isEmpty) return '';
    final days = RegExp(r'(\d+)\s*(?:days?|d)\b', caseSensitive: false)
        .firstMatch(s);
    if (days != null) return '${days.group(1)}d';
    final hours = RegExp(r'(\d+)\s*(?:hours?|hrs?|h)\b', caseSensitive: false)
        .firstMatch(s);
    if (hours != null) return '${hours.group(1)}h';
    final hm = RegExp(r'\b(\d+):(\d{2})\b').firstMatch(s);
    if (hm != null) {
      final h = int.tryParse(hm.group(1)!) ?? 0;
      return h > 0 ? '${h}h' : '${int.tryParse(hm.group(2)!) ?? 0}m';
    }
    final mins = RegExp(r'(\d+)\s*(?:mins?|minutes?|m)\b', caseSensitive: false)
        .firstMatch(s);
    if (mins != null) return '${mins.group(1)}m';
    return s;
  }

  (String, Color) _lineState(DateTime? stale) {
    if (srv.needsInteractiveAuth) return ('', StatePalette.warn);
    return switch (srv.conn) {
      ServerConn.disconnected => ('', Colors.grey),
      ServerConn.connecting ||
      ServerConn.connected ||
      ServerConn.loading => (l10n.connecting, Colors.grey),
      ServerConn.failed when _isBmcOff => (l10n.bmcPowerOff, StatePalette.idle),
      ServerConn.failed => (libL10n.retry, StatePalette.failed),
      ServerConn.finished when stale != null => (
        stale.toAgoStr(),
        StatePalette.warn,
      ),
      ServerConn.finished => (
        compactUptime(srv.status.more[StatusCmdType.uptime]),
        Colors.grey,
      ),
    };
  }

  Widget _lineMiddle() {
    if (srv.conn.busy) {
      return const Align(
        alignment: Alignment.centerLeft,
        child: LinearProgressIndicator(
          minHeight: ServerCardSizes.bar,
          borderRadius: BorderRadius.all(
            Radius.circular(ServerCardSizes.bar),
          ),
        ),
      );
    }

    final err = srv.status.err;
    final (text, color) = switch (srv) {
      _ when _isBmcOff => (l10n.bmcPowerOff, StatePalette.idle),
      _ when srv.needsInteractiveAuth => (libL10n.tapToAuth, StatePalette.warn),
      _ when err != null => (
        err.solution ?? err.message ?? libL10n.fail,
        StatePalette.failed,
      ),
      _ => (libL10n.disconnected, Colors.grey),
    };
    return Text(
      text,
      style: TextStyle(fontSize: 12, height: 1.1, color: color),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

/// Readable status tile for `grid` density in both Bento (92px: headline +
/// sparkline + 3 independent bars) and Crisp (104px: large figure + sub-stats +
/// flush bottom progress rule).
class ServerCardTile extends StatelessWidget {
  const ServerCardTile({
    super.key,
    required this.srv,
    required this.readings,
    required this.focus,
    this.gridFocus = ServerGridFocusKind.cpu,
    this.style = StatusLayoutStyle.bento,
    this.stale = false,
    this.selected,
    this.heroName = false,
    this.bmcPower,
    this.bmcPowering = false,
    this.onBmcPowerOn,
  });

  final ServerState srv;
  final PowerState? bmcPower;
  final bool bmcPowering;
  final VoidCallback? onBmcPowerOn;
  final bool heroName;
  final ServerCardReadings? readings;
  final ServerMetric? focus;
  final ServerGridFocusKind gridFocus;
  final StatusLayoutStyle style;
  final bool stale;
  final bool? selected;

  bool get _isBmcOff =>
      srv.conn == ServerConn.failed && bmcPower == PowerState.off;

  Color get _dotColor => _isBmcOff
      ? StatePalette.idle
      : serverStateDot(srv, readings: readings);

  ServerMetric? _resolvedMetric() {
    final all = readings?.all;
    if (all == null || all.isEmpty) return focus;
    return all.firstWhereOrNull((m) => m.kind == gridFocus.metricKind) ??
        focus ??
        all.first;
  }

  @override
  Widget build(BuildContext context) {
    final active = _resolvedMetric();
    final cpu = readings?.all.firstWhereOrNull(
      (m) => m.kind == ServerMetricKind.cpu,
    );
    final mem = readings?.all.firstWhereOrNull(
      (m) => m.kind == ServerMetricKind.mem,
    );
    final disk = readings?.all.firstWhereOrNull(
      (m) => m.kind == ServerMetricKind.disk,
    );

    final isFail =
        srv.conn == ServerConn.failed &&
        !_isBmcOff &&
        !srv.needsInteractiveAuth;
    final hasAlert = readings?.all.any((m) => m.over) ?? false;
    final collapsed = active == null;

    final valueText = active?.value ?? _tileWord;
    final valueColor = active == null
        ? _tileWordColor
        : (active.over ? StatePalette.warn : null);
    final kindLabel = active != null ? shortMetricName(active.label) : '';

    final subMetrics = [
      for (final m in [cpu, mem, disk])
        if (m != null && m.kind != active?.kind) m,
    ];
    final crispLeft = subMetrics.isNotEmpty
        ? '${shortMetricName(subMetrics[0].label)} ${subMetrics[0].value}'
        : '';
    final crispRight = subMetrics.length > 1
        ? '${shortMetricName(subMetrics[1].label)} ${subMetrics[1].value}'
        : '';
    final double edgeRatio = isFail
        ? 1.0
        : active?.percent ??
              (active?.kind == ServerMetricKind.temp
                  ? ((srv.status.temps.first ?? 0) / 100.0).clamp(0.0, 1.0)
                  : 0.0);

    return StatusGridTileShell(
      style: style,
      selected: selected,
      compact: collapsed,
      action: collapsed
          ? ServerCardConnAction(
              srv: srv,
              selected: selected,
              bmcPower: bmcPower,
              bmcPowering: bmcPowering,
              onBmcPowerOn: onBmcPowerOn,
            )
          : null,
      dotColor: _dotColor,
      borderColor: isFail
          ? StatePalette.failed.withValues(alpha: 0.45)
          : hasAlert || (srv.conn == ServerConn.failed && srv.needsInteractiveAuth)
          ? StatePalette.warn.withValues(alpha: 0.45)
          : null,
      title: ServerNameHero(
        id: srv.spi.id,
        enabled: heroName,
        child: StatusGridTileShell.defaultTitle(srv.spi.name),
      ),
      tagText: kindLabel,
      valueText: valueText,
      valueColor: valueColor,
      valueCompact: collapsed,
      sparkline:
          active != null && MiniSparkline.hasDrawableSamples(active.samples, 12)
          ? MiniSparkline(
              samples: active.samples,
              color: stale
                  ? StatePalette.idle
                  : active.over
                  ? StatePalette.warn
                  : ChartPalette.accent,
              strokeWidth: 1.5,
              maxSamples: 12,
              ceiling: active.format == ReadingFmt.pct ? 100.0 : null,
            )
          : null,
      bentoBottom: Row(
        children: [
          Expanded(
            child: MiniProgressBar(
              value: cpu?.percent ?? 0,
              height: 3.5,
              color: ChartPalette.accent,
              over: cpu?.over ?? false,
              stale: stale,
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: MiniProgressBar(
              value: mem?.percent ?? 0,
              height: 3.5,
              color: ChartPalette.mem,
              over: mem?.over ?? false,
              stale: stale,
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: MiniProgressBar(
              value: disk?.percent ?? 0,
              height: 3.5,
              color: ChartPalette.diskRead,
              over: disk?.over ?? false,
              stale: stale,
            ),
          ),
        ],
      ),
      crispSubLeft: crispLeft,
      crispSubRight: crispRight,
      crispEdgeValue: edgeRatio,
      crispEdgeColor: isFail
          ? StatePalette.failed
          : (active?.over ?? false)
          ? StatePalette.warn
          : stale
          ? StatePalette.idle
          : ChartPalette.accent,
    );
  }

  String get _tileWord => switch (srv.conn) {
    ServerConn.failed when _isBmcOff => l10n.bmcPowerOff,
    ServerConn.failed =>
      srv.needsInteractiveAuth ? l10n.authShort : libL10n.fail,
    ServerConn.connecting ||
    ServerConn.connected ||
    ServerConn.loading => l10n.connecting,
    ServerConn.disconnected => libL10n.disconnected,
    _ => '—',
  };

  Color get _tileWordColor => switch (srv.conn) {
    ServerConn.failed when _isBmcOff => StatePalette.idle,
    ServerConn.failed =>
      srv.needsInteractiveAuth ? StatePalette.warn : StatePalette.failed,
    _ => Colors.grey,
  };
}
