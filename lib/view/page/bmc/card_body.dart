import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/bmc/bmc_target.dart';
import 'package:server_box/data/provider/bmc/summary.dart';
import 'package:server_box/data/provider/server/reading_fmt.dart';
import 'package:server_box/data/res/chart_palette.dart';
import 'package:server_box/src/rust/api/bmc.dart';
import 'package:server_box/view/page/bmc/common.dart';
import 'package:server_box/view/page/bmc/panel.dart';
import 'package:server_box/view/page/server/card/status_shell.dart';
import 'package:server_box/view/page/server/card/style.dart';

/// Card-mode body content (failure banner, power telemetry, health status, and
/// quick power actions) rendered beneath [BmcCard]'s header.
final class BmcCardBody extends ConsumerWidget {
  final BmcTarget target;
  final BmcSummaryState summary;
  final StatusLayoutStyle style;
  final bool highlighted;
  final bool? selected;

  const BmcCardBody({
    super.key,
    required this.target,
    required this.summary,
    this.style = StatusLayoutStyle.bento,
    this.highlighted = false,
    this.selected,
  });

  static bool hasHealthAlert(BmcSummaryState s) {
    final health = s.topology?.system?.health?.trim();
    return health != null && health.isNotEmpty && health != 'OK';
  }

  /// All [PowerIntent]s advertised by [s]'s Redfish system.
  static List<PowerIntent> allSupportedIntents(BmcSummaryState s) {
    final system = s.topology?.system;
    if (system == null || s.failure != null) return const [];
    return [
      for (final intent in PowerIntent.values)
        if (bmcPlan(system: system, intent: intent) != null) intent,
    ];
  }

  /// Non-destructive quick-action intents shown inline on the card for [s]'s
  /// current power state. Destructive intents (`forceOff`, `powerCycle`) stay
  /// behind the overflow menu, matching [BmcDetailPage].
  static List<PowerIntent> quickIntents(BmcSummaryState s) {
    final supported = allSupportedIntents(s);
    if (supported.isEmpty) return const [];
    if (s.powerState == PowerState.off) {
      return [if (supported.contains(PowerIntent.on_)) PowerIntent.on_];
    }
    if (s.powerState == PowerState.on_) {
      // Restart resolves to `ForceRestart` where the BMC has no graceful one,
      // and that stays behind the overflow with the other forced actions.
      final restart = bmcPlan(
        system: s.topology!.system!,
        intent: PowerIntent.restart,
      );
      return [
        if (restart?.resetType == 'GracefulRestart') PowerIntent.restart,
        if (supported.contains(PowerIntent.gracefulShutdown))
          PowerIntent.gracefulShutdown,
      ];
    }
    return const [];
  }

  static bool _showsCrispModel(BmcSummaryState s, StatusLayoutStyle style) {
    if (style != StatusLayoutStyle.crisp) return false;
    final model = s.topology?.system?.model?.trim();
    if (model == null || model.isEmpty) return false;
    return s.watts == null || s.powerState == PowerState.off;
  }

  static bool hasContent(
    BmcSummaryState s, {
    StatusLayoutStyle style = StatusLayoutStyle.bento,
  }) {
    if (s.failure != null) return true;
    if (!s.hasData) return false;
    if (s.watts != null) return true;
    if (allSupportedIntents(s).isNotEmpty) return true;
    final health = s.topology?.system?.health?.trim();
    if (health != null && health.isNotEmpty) return true;
    return _showsCrispModel(s, style);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final s = summary;

    if (s.failure case final failure?) {
      final isCert = s.needsCertReview;
      final tone = isCert ? StatePalette.warn : StatePalette.failed;
      final title = isCert ? l10n.bmcCert : bmcFailureText(failure, null);
      final detail = isCert
          ? bmcFailureText(failure, s.failureDetail)
          : s.failureDetail;
      return StatusNoticeBanner(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
        color: tone.withValues(alpha: 0.11),
        onTap: isCert && selected == null
            ? () => unawaited(trustBmcTargetCert(context, ref, target))
            : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(
                  isCert ? Icons.verified_user_outlined : Icons.link_off,
                  size: 15,
                  color: tone,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.3,
                      fontWeight: FontWeight.w600,
                      color: tone,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            if (detail != null && detail.isNotEmpty && detail != title) ...[
              const SizedBox(height: 3),
              Text(
                detail,
                style: TextStyle(
                  fontSize: 11,
                  height: 1.4,
                  color: scheme.onSurfaceVariant,
                  fontFamily: 'monospace',
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ],
        ),
      );
    }

    if (!s.hasData) return const SizedBox.shrink();

    final system = s.topology?.system;
    final model = system?.model?.trim();
    final showCrispModel = _showsCrispModel(s, style);
    final health = system?.health?.trim();
    final hasHealth = health != null && health.isNotEmpty;
    final healthAlert = hasHealthAlert(s);
    final isOff = s.powerState == PowerState.off;
    final allIntents = allSupportedIntents(s);
    final quick = quickIntents(s);
    final hasOverflowIntents = allIntents.length > quick.length;
    final canAct = selected == null && !s.isPowering;

    final children = <Widget>[];

    if (s.watts case final watts?) {
      final ratio = isOff ? 0.0 : (watts / 400.0).clamp(0.08, 1.0);
      final barColor = healthAlert
          ? (bmcHealthColor(health) ?? StatePalette.warn)
          : isOff
          ? StatePalette.idle
          : StatePalette.running;
      final isCrisp = style == StatusLayoutStyle.crisp;

      children.add(
        Column(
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
                    '${watts.toStringAsFixed(0)} W',
                    style: TextStyle(
                      fontSize: isCrisp ? 22 : 21,
                      height: 1,
                      fontWeight: FontWeight.w600,
                      color: isOff ? Colors.grey : null,
                      fontFeatures: kTabularFigures,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 7),
                if (!isCrisp) ...[
                  Flexible(
                    child: Text(
                      l10n.power,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: isOff ? scheme.outline : scheme.primary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 7),
                ],
                Expanded(
                  child: Text(
                    bmcPowerText(s.powerState),
                    textAlign: isCrisp ? TextAlign.start : TextAlign.end,
                    style: TextStyle(fontSize: 11, color: scheme.outline),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            MiniProgressBar(
              value: ratio,
              height: isCrisp ? 3 : 4,
              color: barColor,
            ),
          ],
        ),
      );
    }

    final showActionBar =
        hasHealth ||
        quick.isNotEmpty ||
        hasOverflowIntents ||
        showCrispModel;

    if (showActionBar) {
      if (style == StatusLayoutStyle.crisp) {
        if (children.isNotEmpty) {
          children.add(const SizedBox(height: 10));
        }
        children.add(
          Divider(
            height: Hairline.thickness,
            thickness: Hairline.thickness,
            color: Hairline.color(context),
          ),
        );
        children.add(const SizedBox(height: 7));
        children.add(
          _buildCrispFooter(
            context,
            ref,
            health: hasHealth ? health : null,
            model: showCrispModel ? model : null,
            quick: quick,
            allIntents: allIntents,
            hasOverflow: hasOverflowIntents,
            canAct: canAct,
          ),
        );
      } else {
        if (children.isNotEmpty) {
          children.add(const SizedBox(height: 9));
        }
        children.add(
          _buildBentoActionBar(
            context,
            ref,
            health: hasHealth ? health : null,
            quick: quick,
            allIntents: allIntents,
            hasOverflow: hasOverflowIntents,
            canAct: canAct,
          ),
        );
      }
    }

    if (children.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: children,
    );
  }

  Widget _buildBentoActionBar(
    BuildContext context,
    WidgetRef ref, {
    required String? health,
    required List<PowerIntent> quick,
    required List<PowerIntent> allIntents,
    required bool hasOverflow,
    required bool canAct,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final cellBg = highlighted
        ? scheme.onSecondaryContainer.withValues(alpha: 0.09)
        : scheme.surfaceContainer;

    final actionButtons = <Widget>[
      for (final intent in quick)
        _buildBentoPowerPill(
          context,
          ref,
          intent: intent,
          cellBg: cellBg,
          canAct: canAct,
        ),
      if (hasOverflow)
        _buildBentoMorePill(
          context,
          ref,
          allIntents: allIntents,
          cellBg: cellBg,
          canAct: canAct,
        ),
    ];

    return Row(
      children: [
        if (health != null) ...[
          Flexible(
            flex: 0,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 116),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                decoration: BoxDecoration(
                  color: cellBg,
                  borderRadius: BorderRadius.circular(7),
                ),
                child: _healthBadge(health),
              ),
            ),
          ),
          if (actionButtons.isNotEmpty) const SizedBox(width: 6),
        ],
        if (actionButtons.isNotEmpty)
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: Wrap(
                alignment: WrapAlignment.end,
                spacing: 5,
                runSpacing: 5,
                children: actionButtons,
              ),
            ),
          ),
      ],
    );
  }

  Widget _wrapActionSemantics({
    required String label,
    required bool canAct,
    required Widget child,
  }) {
    final content = Opacity(
      opacity: summary.isPowering ? 0.5 : 1.0,
      child: child,
    );
    if (selected != null) return content;
    return Semantics(
      container: true,
      button: true,
      enabled: canAct,
      label: label,
      child: content,
    );
  }

  Widget _buildBentoPowerPill(
    BuildContext context,
    WidgetRef ref, {
    required PowerIntent intent,
    required Color cellBg,
    required bool canAct,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final isPowerOn = intent == PowerIntent.on_;
    final destructive = BmcPowerActions.isDestructive(intent);
    final fg = isPowerOn
        ? StatePalette.running
        : destructive
        ? StatePalette.failed
        : scheme.onSurface;
    final bg = isPowerOn
        ? StatePalette.running.withValues(alpha: 0.12)
        : destructive
        ? StatePalette.failed.withValues(alpha: 0.11)
        : cellBg;
    final label = bmcIntentText(intent);

    return _wrapActionSemantics(
      label: label,
      canAct: canAct,
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(7),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: canAct
              ? () => unawaited(_runPower(context, ref, intent))
              : null,
          child: ExcludeSemantics(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(BmcPowerActions.iconOf(intent), size: 13.5, color: fg),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.1,
                        fontWeight: FontWeight.w600,
                        color: fg,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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

  Widget _buildBentoMorePill(
    BuildContext context,
    WidgetRef ref, {
    required List<PowerIntent> allIntents,
    required Color cellBg,
    required bool canAct,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return _wrapActionSemantics(
      label: libL10n.more,
      canAct: canAct,
      child: Material(
        color: cellBg,
        borderRadius: BorderRadius.circular(7),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: canAct
              ? () => unawaited(_showAllPowerSheet(context, ref, allIntents))
              : null,
          child: ExcludeSemantics(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 6),
              child: Icon(
                Icons.more_horiz,
                size: 13.5,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCrispFooter(
    BuildContext context,
    WidgetRef ref, {
    required String? health,
    required String? model,
    required List<PowerIntent> quick,
    required List<PowerIntent> allIntents,
    required bool hasOverflow,
    required bool canAct,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final actions = <Widget>[
      for (final intent in quick)
        _buildCrispPowerAction(context, ref, intent: intent, canAct: canAct),
      if (hasOverflow)
        _wrapActionSemantics(
          label: libL10n.more,
          canAct: canAct,
          child: InkWell(
            borderRadius: BorderRadius.circular(5),
            onTap: canAct
                ? () => unawaited(
                    _showAllPowerSheet(context, ref, allIntents),
                  )
                : null,
            child: ExcludeSemantics(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                child: Icon(
                  Icons.more_horiz,
                  size: 15,
                  color: scheme.outline,
                ),
              ),
            ),
          ),
        ),
    ];

    final hasMeta = health != null || model != null;
    return Row(
      children: [
        if (hasMeta)
          Flexible(
            flex: actions.isEmpty ? 1 : 2,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (health != null) Flexible(child: _healthBadge(health)),
                if (health != null && model != null) const SizedBox(width: 8),
                if (model != null)
                  Flexible(
                    flex: 2,
                    child: Text(
                      model,
                      style: TextStyle(fontSize: 11, color: scheme.outline),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
            ),
          ),
        if (actions.isNotEmpty) ...[
          if (hasMeta) const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: Align(
              alignment: Alignment.centerRight,
              child: Wrap(
                alignment: WrapAlignment.end,
                spacing: 4,
                runSpacing: 4,
                children: actions,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildCrispPowerAction(
    BuildContext context,
    WidgetRef ref, {
    required PowerIntent intent,
    required bool canAct,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final isPowerOn = intent == PowerIntent.on_;
    final destructive = BmcPowerActions.isDestructive(intent);
    final fg = isPowerOn
        ? StatePalette.running
        : destructive
        ? StatePalette.failed
        : scheme.onSurfaceVariant;
    final label = bmcIntentText(intent);

    return _wrapActionSemantics(
      label: label,
      canAct: canAct,
      child: InkWell(
        borderRadius: BorderRadius.circular(5),
        onTap: canAct
            ? () => unawaited(_runPower(context, ref, intent))
            : null,
        child: ExcludeSemantics(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(BmcPowerActions.iconOf(intent), size: 13.5, color: fg),
                const SizedBox(width: 3),
                Flexible(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.1,
                      fontWeight: FontWeight.w500,
                      color: fg,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showAllPowerSheet(
    BuildContext context,
    WidgetRef ref,
    List<PowerIntent> intents,
  ) async {
    final picked = await showRowsSheet<PowerIntent>(
      context,
      rows: (ctx) => [
        for (final intent in intents)
          ListTile(
            leading: Icon(
              BmcPowerActions.iconOf(intent),
              size: 20,
              color: BmcPowerActions.isDestructive(intent)
                  ? StatePalette.failed
                  : null,
            ),
            title: Text(
              bmcIntentText(intent),
              style: BmcPowerActions.isDestructive(intent)
                  ? const TextStyle(color: StatePalette.failed)
                  : null,
            ),
            onTap: () => Navigator.of(ctx).pop(intent),
          ),
      ],
    );
    if (picked == null || !context.mounted) return;
    await _runPower(context, ref, picked);
  }

  Future<void> _runPower(
    BuildContext context,
    WidgetRef ref,
    PowerIntent intent,
  ) async {
    final live = ref.read(bmcSummaryProvider(target.id));
    if (live.isPowering || live.failure != null) return;
    final system = live.topology?.system;
    if (system == null) return;
    final plan = bmcPlan(system: system, intent: intent);
    if (plan == null) return;
    await confirmAndRunBmcPower(
      context: context,
      ref: ref,
      target: target,
      intent: intent,
      resetType: plan.resetType,
      verifyLive: () {
        final after = ref.read(bmcSummaryProvider(target.id));
        if (after.isPowering || after.failure != null) return false;
        // A host that changed state while the sheet was open is not the one
        // this was confirmed against.
        if (after.powerState != live.powerState) return false;
        final afterSys = after.topology?.system;
        if (afterSys == null) return false;
        return bmcPlan(system: afterSys, intent: intent) == plan;
      },
      run: () => ref.read(bmcSummaryProvider(target.id).notifier).power(intent),
    );
  }

  Widget _healthBadge(String health) {
    final color = health == 'OK'
        ? StatePalette.running
        : (bmcHealthColor(health) ?? StatePalette.warn);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            health,
            style: TextStyle(
              fontSize: 11,
              height: 1.1,
              fontWeight: FontWeight.w600,
              color: color,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
