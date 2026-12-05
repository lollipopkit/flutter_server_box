import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/bmc/bmc_target.dart';
import 'package:server_box/data/provider/bmc/bmc.dart';
import 'package:server_box/data/provider/bmc/summary.dart';
import 'package:server_box/data/provider/server/metric.dart';
import 'package:server_box/data/provider/server/reading_fmt.dart';
import 'package:server_box/data/res/chart_palette.dart';
import 'package:server_box/src/rust/api/bmc.dart';
import 'package:server_box/view/page/bmc/card_body.dart';
import 'package:server_box/view/page/bmc/common.dart';
import 'package:server_box/view/page/server/card/density.dart';
import 'package:server_box/view/page/server/card/shared_hero.dart';
import 'package:server_box/view/page/server/card/sizes.dart';
import 'package:server_box/view/page/server/card/status_shell.dart';
import 'package:server_box/view/page/server/card/style.dart';
import 'package:server_box/view/page/server/metric_row.dart';
import 'package:server_box/view/page/server/tab/element_flight.dart';

/// Status-tab card for a standalone [BmcTarget], matching [ServerCard]'s three
/// density modes (`cards`, `rows`, `grid`) across Bento and Crisp styles.
final class BmcCard extends ConsumerWidget {
  final BmcTarget target;
  final ServerListDensity density;
  final StatusLayoutStyle? style;
  final RowCardPosition rowPosition;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool? selected;
  final bool highlighted;
  final FlightAnchorBinding? markAnchor;
  final bool hideMark;
  final bool opensInPlace;

  const BmcCard({
    super.key,
    required this.target,
    required this.density,
    this.style,
    this.rowPosition = RowCardPosition.single,
    required this.onTap,
    this.onLongPress,
    this.selected,
    this.highlighted = false,
    this.markAnchor,
    this.hideMark = false,
    this.opensInPlace = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final layoutStyle = style ?? StatusLayoutPref.current;
    final summary = ref.watch(bmcSummaryProvider(target.id));
    final body = switch (density) {
      ServerListDensity.rows => _buildRow(context, ref, summary, layoutStyle),
      ServerListDensity.grid => _buildGridTile(
        context,
        ref,
        summary,
        layoutStyle,
      ),
      ServerListDensity.cards || ServerListDensity.auto => _buildCard(
        context,
        ref,
        summary,
        layoutStyle,
      ),
    };
    final accent = summary.failure != null
        ? (summary.needsCertReview ? StatePalette.warn : StatePalette.failed)
        : BmcCardBody.hasHealthAlert(summary)
        ? (bmcHealthColor(summary.topology?.system?.health) ??
              StatePalette.warn)
        : null;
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

  static Color statusDotColor(BmcSummaryState s) => _dotColor(
    needsCertReview: s.needsCertReview,
    hasFailure: s.failure != null,
    isBusy: s.isBusy,
    hasData: s.hasData,
    health: s.topology?.system?.health,
    powerState: s.powerState,
  );

  static Color statusDotColorFromBmc(BmcState s) => _dotColor(
    needsCertReview:
        s.failure == RedfishFailure.certificateRejected ||
        s.failure == RedfishFailure.certNotReviewed,
    hasFailure: s.failure != null,
    isBusy: s.isBusy,
    hasData: s.hasData,
    health: s.topology?.system?.health,
    powerState: s.powerState,
  );

  static Color _dotColor({
    required bool needsCertReview,
    required bool hasFailure,
    required bool isBusy,
    required bool hasData,
    required String? health,
    required PowerState powerState,
  }) {
    if (needsCertReview) return StatePalette.warn;
    if (hasFailure) return StatePalette.failed;
    if (isBusy && !hasData) return StatePalette.warn;
    if (health == 'Critical') return StatePalette.failed;
    if (health == 'Warning') return StatePalette.warn;
    return switch (powerState) {
      PowerState.on_ => StatePalette.running,
      PowerState.off => StatePalette.idle,
      PowerState.poweringOn || PowerState.poweringOff => StatePalette.warn,
      _ => StatePalette.idle,
    };
  }

  bool _canQuickPowerOn(BmcSummaryState s) {
    if (s.failure != null || !s.hasData || s.powerState != PowerState.off) {
      return false;
    }
    final system = s.topology?.system;
    return system != null &&
        bmcPlan(system: system, intent: PowerIntent.on_) != null;
  }

  String? _headerRightText(BmcSummaryState s) {
    if (s.failure != null) return null;
    if (!s.hasData && s.isBusy) return libL10n.loadingEllipsis;
    if (!s.hasData) return null;
    if (s.watts != null) {
      final model = s.topology?.system?.model?.trim();
      if (model != null && model.isNotEmpty) return model;
      return null;
    }
    return bmcPowerText(s.powerState);
  }

  /// The power state when the model took the subtitle and no wattage says it.
  String? _bentoRightText(BmcSummaryState s) {
    if (s.failure != null || !s.hasData || s.watts != null) return null;
    final model = s.topology?.system?.model?.trim();
    if (model == null || model.isEmpty) return null;
    return bmcPowerText(s.powerState);
  }

  String? _bentoSubtitle(BmcSummaryState s) {
    if (s.failure != null) return null;
    if (!s.hasData && s.isBusy) return libL10n.loadingEllipsis;
    final model = s.topology?.system?.model?.trim();
    if (model != null && model.isNotEmpty) return model;
    if (s.hasData) return bmcPowerText(s.powerState);
    return null;
  }

  Widget _buildAction(
    BuildContext context,
    WidgetRef ref,
    BmcSummaryState s, {
    bool allowPowerOn = true,
  }) {
    final (Widget child, VoidCallback? onPressed, String? label) = switch (s) {
      BmcSummaryState(isBusy: true) || BmcSummaryState(isPowering: true) => (
        const SizedBox.square(dimension: 19, child: SizedLoading(19, padding: 2)),
        null,
        null,
      ),
      _ when s.needsCertReview => (
        const Icon(
          Icons.verified_user_outlined,
          size: 19,
          color: StatePalette.warn,
        ),
        () => unawaited(trustBmcTargetCert(context, ref, target)),
        l10n.bmcCert,
      ),
      _ when allowPowerOn && _canQuickPowerOn(s) => (
        const Icon(
          Icons.power_settings_new,
          size: 19,
          color: StatePalette.running,
        ),
        () => unawaited(_onQuickPowerOn(context, ref)),
        l10n.bmcPowerOnAction,
      ),
      _ => (
        const Icon(Icons.refresh, size: 19, color: Colors.grey),
        () => unawaited(
          ref.read(bmcSummaryProvider(target.id).notifier).refresh(force: true),
        ),
        libL10n.refresh,
      ),
    };
    return StatusCardActionSlot(
      onPressed: onPressed,
      semanticLabel: label,
      selected: selected,
      child: child,
    );
  }

  static Widget buildMarkBadge(
    BuildContext context, {
    required Color dotColor,
    Color? cutoutBg,
  }) => StatusMarkBadge(
    icon: Icons.developer_board,
    dotColor: dotColor,
    cutoutBg: cutoutBg,
  );

  Widget _buildMark(
    BuildContext context,
    BmcSummaryState s,
    StatusLayoutStyle layoutStyle,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final dotColor = statusDotColor(s);
    final mark = layoutStyle == StatusLayoutStyle.bento
        ? StatusBentoMark(
            icon: const Icon(Icons.developer_board, size: 16),
            dotColor: dotColor,
            highlighted: highlighted,
          )
        : buildMarkBadge(
            context,
            dotColor: dotColor,
            cutoutBg: highlighted
                ? scheme.secondaryContainer
                : cardColorOf(context),
          );
    return IgnorePointer(
      ignoring: hideMark,
      child: Opacity(
        opacity: hideMark ? 0 : 1,
        child: FlightAnchor(
          binding: markAnchor,
          child: SharedElementHero(
            tag: 'bmc_mark_${target.id}',
            enabled: !opensInPlace,
            fit: BoxFit.contain,
            child: mark,
          ),
        ),
      ),
    );
  }

  Widget _buildCard(
    BuildContext context,
    WidgetRef ref,
    BmcSummaryState s,
    StatusLayoutStyle layoutStyle,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return StatusCardShell(
      name: target.name,
      subtitle: _bentoSubtitle(s),
      mark: _buildMark(context, s, layoutStyle),
      dotColor: statusDotColor(s),
      style: layoutStyle,
      selected: selected,
      rightText: layoutStyle == StatusLayoutStyle.crisp
          ? _headerRightText(s)
          : _bentoRightText(s),
      rightStyle: TextStyle(
        fontSize: 11,
        height: 1.2,
        color: s.hasData && s.powerState == PowerState.off
            ? Colors.grey
            : scheme.onSurfaceVariant,
        fontFeatures: kTabularFigures,
      ),
      action: _buildAction(context, ref, s, allowPowerOn: false),
      body: BmcCardBody.hasContent(s, style: layoutStyle)
          ? BmcCardBody(
              target: target,
              summary: s,
              style: layoutStyle,
              highlighted: highlighted,
              selected: selected,
            )
          : null,
    );
  }

  Widget _buildRow(
    BuildContext context,
    WidgetRef ref,
    BmcSummaryState s,
    StatusLayoutStyle layoutStyle,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final (rightWord, rightColor) = switch (s) {
      _ when s.needsCertReview => (l10n.bmcCert, StatePalette.warn),
      BmcSummaryState(failure: != null) => (libL10n.retry, StatePalette.failed),
      BmcSummaryState(hasData: false, isBusy: true) => (
        libL10n.loadingEllipsis,
        Colors.grey,
      ),
      _ => (bmcPowerText(s.powerState), Colors.grey),
    };
    final model = s.topology?.system?.model?.trim();

    return StatusRowShell(
      name: target.name,
      subtitle: model,
      leadingIcon: Icon(
        Icons.developer_board,
        size: 15,
        color: scheme.onSurfaceVariant,
      ),
      dotColor: statusDotColor(s),
      style: layoutStyle,
      rowPosition: rowPosition,
      selected: selected,
      rightWord: rightWord,
      rightColor: rightColor,
      middleBuilder: (_) => _buildRowMiddle(scheme, s),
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
                model ?? '',
                textAlign: TextAlign.end,
                style: TextStyle(
                  fontSize: 11,
                  height: 1,
                  color: scheme.onSurfaceVariant,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ];
      },
      action: !s.hasData && s.isBusy
          ? const SizedBox(width: ServerCardSizes.action)
          : _buildAction(context, ref, s),
    );
  }

  Widget _buildRowMiddle(ColorScheme scheme, BmcSummaryState s) {
    if (!s.hasData && s.isBusy) {
      return const Align(
        alignment: Alignment.centerLeft,
        child: LinearProgressIndicator(
          minHeight: ServerCardSizes.bar,
          borderRadius: BorderRadius.all(Radius.circular(ServerCardSizes.bar)),
        ),
      );
    }
    if (s.failure case final failure?) {
      return Text(
        bmcFailureText(failure, s.failureDetail),
        style: TextStyle(
          fontSize: 11.5,
          height: 1.2,
          color: s.needsCertReview ? StatePalette.warn : StatePalette.failed,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );
    }
    final isOn = s.powerState == PowerState.on_;
    final health = s.topology?.system?.health;
    final healthAlert = BmcCardBody.hasHealthAlert(s);

    if (s.watts case final watts?) {
      final fill = isOn ? (watts / 400.0).clamp(0.08, 1.0) : 0.0;
      return Row(
        children: [
          Text(
            shortMetricName(l10n.power),
            style: TextStyle(
              fontSize: 10,
              height: 1,
              fontWeight: FontWeight.w600,
              color: scheme.outline,
            ),
            maxLines: 1,
          ),
          const SizedBox(width: 7),
          Expanded(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 140),
              child: MiniProgressBar(
                value: fill,
                height: 4,
                color: isOn ? StatePalette.running : StatePalette.idle,
                over: healthAlert,
              ),
            ),
          ),
          const SizedBox(width: 7),
          Flexible(
            flex: 0,
            child: Text(
              '${watts.toStringAsFixed(0)} W',
              style: const TextStyle(
                fontSize: 12,
                height: 1,
                fontWeight: FontWeight.w600,
                fontFeatures: kTabularFigures,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (healthAlert && health != null) ...[
            const SizedBox(width: 7),
            Flexible(
              child: Text(
                health,
                style: TextStyle(
                  fontSize: 11,
                  height: 1,
                  fontWeight: FontWeight.w500,
                  color: bmcHealthColor(health) ?? StatePalette.warn,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ],
      );
    }

    final model = s.topology?.system?.model?.trim();
    final trimmedHealth = health?.trim();
    if (trimmedHealth != null && trimmedHealth.isNotEmpty) {
      final healthColor = trimmedHealth == 'OK'
          ? StatePalette.running
          : (bmcHealthColor(trimmedHealth) ?? StatePalette.warn);
      return Row(
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: healthColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            trimmedHealth,
            style: TextStyle(
              fontSize: 11.5,
              height: 1.1,
              fontWeight: FontWeight.w600,
              color: healthColor,
            ),
            maxLines: 1,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              model != null && model.isNotEmpty ? model : 'BMC',
              style: TextStyle(
                fontSize: 11.5,
                height: 1.2,
                color: scheme.outline,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      );
    }
    return Text(
      model != null && model.isNotEmpty ? model : 'BMC',
      style: TextStyle(
        fontSize: 11.5,
        height: 1.2,
        color: Colors.grey,
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }

  Widget _buildGridTile(
    BuildContext context,
    WidgetRef ref,
    BmcSummaryState s,
    StatusLayoutStyle layoutStyle,
  ) {
    final healthAlert = BmcCardBody.hasHealthAlert(s);
    final healthColor =
        bmcHealthColor(s.topology?.system?.health) ?? StatePalette.warn;
    final (shortVal, valColor, compact) = switch (s) {
      _ when s.needsCertReview => (l10n.bmcCert, StatePalette.warn, true),
      BmcSummaryState(failure: != null) => (
        libL10n.fail,
        StatePalette.failed,
        true,
      ),
      BmcSummaryState(hasData: false, isBusy: true) => (
        libL10n.loadingEllipsis,
        Colors.grey,
        true,
      ),
      BmcSummaryState(hasData: true) when s.powerState == PowerState.off => (
        bmcPowerText(PowerState.off),
        healthAlert ? healthColor : Colors.grey,
        true,
      ),
      BmcSummaryState(hasData: true, watts: final watts?) => (
        '${watts.toStringAsFixed(0)} W',
        null,
        false,
      ),
      BmcSummaryState(hasData: true) => (
        bmcPowerText(s.powerState),
        healthAlert ? healthColor : Colors.grey,
        true,
      ),
      _ => (libL10n.disconnected, Colors.grey, true),
    };

    final isOn =
        s.failure == null && s.hasData && s.powerState == PowerState.on_;
    final fillFactor = !isOn
        ? 0.0
        : (s.watts != null ? (s.watts! / 400.0).clamp(0.12, 1.0) : 1.0);
    final fillColor = healthAlert ? healthColor : StatePalette.running;
    final hasFail = s.failure != null;
    final borderColor = hasFail
        ? (s.needsCertReview ? StatePalette.warn : StatePalette.failed)
              .withValues(alpha: 0.45)
        : healthAlert
        ? healthColor.withValues(alpha: 0.45)
        : null;

    final showPowerSub = s.hasData && s.watts != null && isOn;
    return StatusGridTileShell(
      style: layoutStyle,
      selected: selected,
      compact: compact,
      action: compact ? _buildAction(context, ref, s) : null,
      dotColor: statusDotColor(s),
      borderColor: borderColor,
      title: StatusGridTileShell.defaultTitle(target.name),
      tagText: 'BMC',
      valueText: shortVal,
      valueColor: valColor,
      valueCompact: compact,
      rightNote: showPowerSub ? bmcPowerText(s.powerState) : null,
      bentoBottom: MiniProgressBar(
        value: fillFactor,
        height: 3.5,
        color: fillColor,
        stale: !isOn,
      ),
      crispSubLeft: 'BMC',
      crispSubRight: showPowerSub ? bmcPowerText(s.powerState) : '',
      crispEdgeValue: hasFail ? 1.0 : fillFactor,
      crispEdgeColor: hasFail ? StatePalette.failed : fillColor,
    );
  }

  Future<void> _onQuickPowerOn(BuildContext context, WidgetRef ref) {
    // The card's own rule for offering Power On, asked before the sheet and
    // again before sending: a poll that failed, or a host that came up while
    // the sheet was open, no longer qualifies.
    ResetRequest? livePlan() {
      final s = ref.read(bmcSummaryProvider(target.id));
      if (s.isPowering ||
          !BmcCardBody.quickIntents(s).contains(PowerIntent.on_)) {
        return null;
      }
      final system = s.topology?.system;
      return system == null
          ? null
          : bmcPlan(system: system, intent: PowerIntent.on_);
    }

    final plan = livePlan();
    if (plan == null) return Future<void>.value();
    return confirmAndRunBmcPowerOn(
      context: context,
      ref: ref,
      target: target,
      resetType: plan.resetType,
      verifyLive: () => livePlan() == plan,
      run: () => ref
          .read(bmcSummaryProvider(target.id).notifier)
          .power(PowerIntent.on_),
    );
  }

}
