import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:icons_plus/icons_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/app/tab.dart';
import 'package:server_box/data/model/server/server.dart';
import 'package:server_box/data/provider/app/session_requests.dart';
import 'package:server_box/data/provider/server/connections.dart';
import 'package:server_box/data/provider/server/metric.dart';
import 'package:server_box/data/provider/server/reading_fmt.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/provider/server/try_limiter.dart';
import 'package:server_box/data/res/chart_palette.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/src/rust/api/bmc.dart';
import 'package:server_box/view/page/server/card/arrival.dart';
import 'package:server_box/view/page/server/card/name_hero.dart';
import 'package:server_box/view/page/server/card/sizes.dart';
import 'package:server_box/view/page/server/card/status_shell.dart';
import 'package:server_box/view/page/server/card/style.dart';
import 'package:server_box/view/page/server/metric_row.dart';
import 'package:server_box/view/page/server/state_ui.dart';
import 'package:server_box/view/page/server/trust_cert.dart';
import 'package:server_box/view/widget/built_from.dart';
import 'package:server_box/view/widget/dist_icon.dart';

/// The card header row, collapsing smoothly as the card grows into the detail
/// page (`openness: 0..1`).
class ServerCardTitle extends StatelessWidget {
  const ServerCardTitle({
    super.key,
    required this.srv,
    required this.openness,
    this.style = StatusLayoutStyle.bento,
    this.readings,
    this.stale,
    this.selected,
    this.highlighted = false,
    this.heroName = false,
    this.bmcPower,
    this.bmcPowering = false,
    this.onBmcPowerOn,
  });

  final ServerState srv;
  final StatusLayoutStyle style;
  final ServerCardReadings? readings;
  final DateTime? stale;
  final bool heroName;
  final double openness;
  final bool? selected;
  final bool highlighted;
  final PowerState? bmcPower;
  final bool bmcPowering;
  final VoidCallback? onBmcPowerOn;

  bool get _isBmcOff =>
      srv.conn == ServerConn.failed && bmcPower == PowerState.off;

  Color get _dotColor => _isBmcOff
      ? StatePalette.idle
      : serverStateDot(srv, readings: readings);

  @override
  Widget build(BuildContext context) {
    final t = openness;
    if (t <= 0) return _title(context);
    if (t >= 1) return const SizedBox.shrink();
    return ServerCardReveal(shown: 1 - t, child: _title(context));
  }

  Widget _title(BuildContext context) {
    final line = _isBmcOff
        ? l10n.bmcPowerOff
        : srv.needsInteractiveAuth
        ? libL10n.tapToAuth
        : srv.listLine;
    final dotColor = _dotColor;
    final scheme = Theme.of(context).colorScheme;
    final cardBg = cardColorOf(context);
    return BuiltFrom(
      [
        srv.spi,
        line,
        srv.conn,
        srv.needsInteractiveAuth,
        srv.needsPasswordChange,
        selected,
        highlighted,
        style,
        dotColor,
        stale != null,
        scheme.brightness,
        scheme.surfaceContainer,
        cardBg,
        Stores.setting.showDistMark.fetch(),
        heroName,
        bmcPower,
        bmcPowering,
        onBmcPowerOn != null,
      ],
      builder: (ctx) => switch (style) {
        StatusLayoutStyle.bento => _bentoTitle(ctx, line, dotColor),
        StatusLayoutStyle.crisp => _crispTitle(ctx, line, dotColor),
      },
    );
  }

  Widget _bentoTitle(BuildContext context, String? line, Color dotColor) {
    final scheme = Theme.of(context).colorScheme;
    final mark =
        distIcon(srv.spi.id, size: 16) ?? const Icon(BoxIcons.bx_server, size: 16);

    final subColor = switch (srv.conn) {
      ServerConn.failed when _isBmcOff => scheme.outline,
      ServerConn.failed =>
        srv.needsInteractiveAuth ? StatePalette.warn : StatePalette.failed,
      _ when stale != null => StatePalette.warn,
      _ => scheme.outline,
    };

    return Row(
      children: [
        if (selected case final sel?) ServerCardCheck(selected: sel),
        StatusBentoMark(
          icon: mark,
          dotColor: dotColor,
          highlighted: highlighted,
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ServerNameHero(
                id: srv.spi.id,
                enabled: heroName,
                child: Text(
                  srv.spi.name,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    height: 1.2,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (line != null && line.isNotEmpty) ...[
                const SizedBox(height: 1.5),
                Text(
                  line,
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.2,
                    color: subColor,
                    fontFeatures: kTabularFigures,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 7),
        ServerCardConnAction(
          srv: srv,
          selected: selected,
          bmcPower: bmcPower,
          bmcPowering: bmcPowering,
          onBmcPowerOn: onBmcPowerOn,
        ),
      ],
    );
  }

  Widget _crispTitle(BuildContext context, String? line, Color dotColor) {
    final scheme = Theme.of(context).colorScheme;
    final subColor = switch (srv.conn) {
      ServerConn.failed when _isBmcOff => scheme.outline,
      ServerConn.failed =>
        srv.needsInteractiveAuth ? StatePalette.warn : StatePalette.failed,
      _ when stale != null => StatePalette.warn,
      _ => scheme.outline,
    };
    return LayoutBuilder(
      builder: (_, cons) => Row(
        children: [
          if (selected case final sel?) ServerCardCheck(selected: sel),
          Container(
            width: ServerCardSizes.dot,
            height: ServerCardSizes.dot,
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: ServerNameHero(
              id: srv.spi.id,
              enabled: heroName,
              child: Text(
                srv.spi.name,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  height: 1.2,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          if (line != null && line.isNotEmpty) ...[
            const SizedBox(width: 7),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: cons.maxWidth.isFinite
                    ? cons.maxWidth * 0.45
                    : double.infinity,
              ),
              child: Text(
                line,
                style: TextStyle(
                  fontSize: 11,
                  height: 1.2,
                  color: subColor,
                  fontFeatures: kTabularFigures,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
          const SizedBox(width: 5),
          ServerCardConnAction(
            srv: srv,
            selected: selected,
            bmcPower: bmcPower,
            bmcPowering: bmcPowering,
            onBmcPowerOn: onBmcPowerOn,
          ),
        ],
      ),
    );
  }
}

/// What the right of the title offers, which is different in every
/// connection state and is the only control a collapsed card has.
class ServerCardConnAction extends ConsumerWidget {
  const ServerCardConnAction({
    super.key,
    required this.srv,
    this.selected,
    this.bmcPower,
    this.bmcPowering = false,
    this.onBmcPowerOn,
  });

  final ServerState srv;
  final bool? selected;
  final PowerState? bmcPower;
  final bool bmcPowering;
  final VoidCallback? onBmcPowerOn;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bmcOff = srv.conn == ServerConn.failed && bmcPower == PowerState.off;
    final (child, onTap, label) = switch (srv.conn) {
      ServerConn.connecting ||
      ServerConn.loading ||
      ServerConn.connected => (
        const SizedBox.square(dimension: 19, child: SizedLoading(19, padding: 2)),
        null,
        null,
      ),
      ServerConn.failed when bmcOff && bmcPowering => (
        const SizedBox.square(dimension: 19, child: SizedLoading(19, padding: 2)),
        null,
        null,
      ),
      ServerConn.failed when bmcOff && onBmcPowerOn != null => (
        const Icon(
          Icons.power_settings_new,
          size: 19,
          color: StatePalette.running,
        ),
        onBmcPowerOn,
        l10n.bmcPowerOnAction,
      ),
      ServerConn.failed when srv.certRefusal != null => (
        const Icon(
          Icons.verified_user_outlined,
          size: 19,
          color: StatePalette.warn,
        ),
        () => unawaited(trustMonitorCert(context, ref, srv, srv.certRefusal!)),
        l10n.bmcCert,
      ),
      ServerConn.failed when srv.needsPasswordChange => (
        const Icon(Icons.terminal, size: 19, color: StatePalette.warn),
        () {
          ref.read(terminalRequestsProvider.notifier).add(srv.spi);
          ref.read(homeTabRequestProvider.notifier).go(AppTab.ssh);
        },
        libL10n.terminal,
      ),
      ServerConn.failed => (
        Icon(
          srv.needsInteractiveAuth ? Icons.lock_outline : Icons.refresh,
          size: 19,
          color: Colors.grey,
        ),
        () {
          TryLimiter.reset(srv.spi.id);
          ref.read(serverConnectionsProvider).refresh(spi: srv.spi);
        },
        srv.needsInteractiveAuth ? libL10n.login : libL10n.retry,
      ),
      ServerConn.disconnected => (
        const Icon(MingCute.link_3_line, size: 19, color: Colors.grey),
        () => ref.read(serverConnectionsProvider).refresh(spi: srv.spi),
        l10n.connect,
      ),
      ServerConn.finished => (
        const Icon(MingCute.unlink_2_line, size: 17, color: Colors.grey),
        () => ref.read(serverConnectionsProvider).closeServer(id: srv.spi.id),
        l10n.disconnect,
      ),
    };

    final wrapped = SizedBox(
      height: 23,
      width: ServerCardSizes.action,
      child: Center(child: child),
    );
    if (onTap == null || selected != null) return wrapped;
    return Semantics(
      container: true,
      button: true,
      label: label,
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(7),
          onTap: onTap,
          child: wrapped,
        ),
      ),
    );
  }
}

/// The box that says whether this machine is one of the ones being acted
/// on. Not built at all when nothing is.
class ServerCardCheck extends StatelessWidget {
  const ServerCardCheck({super.key, required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(right: 9),
      child: Icon(
        selected ? Icons.check_box : Icons.check_box_outline_blank,
        size: 19,
        color: selected ? scheme.primary : Colors.grey,
      ),
    );
  }
}
