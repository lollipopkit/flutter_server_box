import 'dart:math' as math;

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/data/model/plugin/ui_node.dart';
import 'package:server_box/view/widget/plugin_charts.dart';
import 'package:server_box/view/widget/progress_line.dart';

/// Deduplicates plugin-provided option lists by value (first wins) so widgets
/// keyed by option value (`ChoiceWidget`, `SegmentedTabs`, `InputDropdown`)
/// never hit duplicate-key or duplicate-checked-item errors on untrusted input.
List<PluginUiOption> dedupePluginUiOptions(List<PluginUiOption> options) {
  final seen = <String>{};
  return [
    for (final o in options)
      if (seen.add(o.value)) o,
  ];
}

/// Safe Markdown renderer for untrusted plugin output: blocks remote image
/// loading and restricts link taps to `http`/`https` schemes only.
final class PluginSafeMarkdown extends StatelessWidget {
  final String data;
  final bool selectable;

  const PluginSafeMarkdown({
    super.key,
    required this.data,
    this.selectable = true,
  });

  @override
  Widget build(BuildContext context) {
    final primaryColor = Theme.of(context).colorScheme.primary;
    return MarkdownBody(
      data: data,
      selectable: selectable,
      extensionSet: MarkdownUtils.extensionSet,
      styleSheet: MarkdownStyleSheet(a: TextStyle(color: primaryColor)),
      onTapLink: (_, href, _) async {
        if (href == null || href.isEmpty) return;
        final uri = Uri.tryParse(href);
        if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
          return;
        }
        await href.launchUrl();
      },
      imageBuilder: (uri, _, alt) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.image_outlined, size: 17),
          UIs.width7,
          Flexible(
            child: Text(alt?.isNotEmpty == true ? alt! : uri.toString()),
          ),
        ],
      ),
    );
  }
}

/// Bento card corner radius shared with `ServerDetailPage` (`ServerDetailInfoCard`,
/// `ServerDetailReadoutCard`, `DetailKpiGrid`).
const kPluginBentoRadius = 14.0;

/// Maximum centered workspace width matching `ServerDetailPage`.
const kPluginWorkspaceMaxWidth = 1120.0;

/// Resolves a semantic [PluginUiTone] to ServerBox's refined Bento palette.
Color resolvePluginUiTone(BuildContext context, PluginUiTone? tone) {
  final theme = Theme.of(context);
  final cs = theme.colorScheme;
  final isDark = theme.brightness == Brightness.dark;
  return switch (tone) {
    PluginUiTone.primary => cs.primary,
    PluginUiTone.success => isDark
        ? const Color(0xFF22C55E)
        : const Color(0xFF15803D),
    PluginUiTone.warning => isDark
        ? const Color(0xFFF59E0B)
        : const Color(0xFFB45309),
    PluginUiTone.danger => cs.error,
    PluginUiTone.info => isDark
        ? const Color(0xFF38BDF8)
        : const Color(0xFF0369A1),
    PluginUiTone.neutral || null => cs.onSurface,
  };
}

/// Borderless Bento card container matching `ServerDetailPage` (14px radius).
class PluginBentoCard extends StatelessWidget {
  final Widget child;
  final Color? color;

  const PluginBentoCard({
    super.key,
    required this.child,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return CardX(
      radius: BorderRadius.circular(kPluginBentoRadius),
      color: color,
      child: child,
    );
  }
}

/// Sliver counterpart of [PluginBentoCard] for lazily virtualized [SliverList]
/// and [SliverFixedExtentList] sections inside a full-page [CustomScrollView].
class PluginBentoSliverCard extends StatelessWidget {
  final Widget sliver;
  final Color? color;

  const PluginBentoSliverCard({
    super.key,
    required this.sliver,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final cardTheme = CardTheme.of(context);
    final margin = cardTheme.margin ?? const EdgeInsets.all(4);
    final fill = color ?? cardTheme.color ?? scheme.surfaceContainerLow;
    final radius = BorderRadius.circular(kPluginBentoRadius);
    final themedShape = cardTheme.shape;
    final side = themedShape is OutlinedBorder
        ? themedShape.side
        : BorderSide.none;
    final hasBorder = side != BorderSide.none;
    return SliverPadding(
      padding: margin,
      sliver: DecoratedSliver(
        decoration: BoxDecoration(
          color: fill,
          borderRadius: radius,
          border: hasBorder ? Border.fromBorderSide(side) : null,
        ),
        sliver: hasBorder
            ? SliverPadding(
                padding: EdgeInsets.all(side.width),
                sliver: sliver,
              )
            : sliver,
      ),
    );
  }
}

/// Compact 6px rounded status/tag chip matching `ServerDetailReadoutCard` verdicts
/// and `DetailIfaceRow` link badges.
class PluginBentoChip extends StatelessWidget {
  final String text;
  final IconData? icon;
  final PluginUiTone? tone;
  final bool monospace;
  final bool compact;

  const PluginBentoChip({
    super.key,
    required this.text,
    this.icon,
    this.tone,
    this.monospace = false,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hasTone = tone != null && tone != PluginUiTone.neutral;
    final accent = hasTone
        ? resolvePluginUiTone(context, tone)
        : scheme.onSurfaceVariant;
    final bg = hasTone
        ? accent.withValues(alpha: 0.14)
        : scheme.onSurface.withValues(alpha: 0.06);
    final border = hasTone
        ? accent.withValues(alpha: 0.28)
        : scheme.outlineVariant.withValues(alpha: 0.28);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 6.5 : 7.5,
        vertical: compact ? 2 : 2.5,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: border, width: 0.7),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: compact ? 12.5 : 13.5, color: accent),
            if (text.isNotEmpty) const SizedBox(width: 4.5),
          ],
          if (text.isNotEmpty)
            Flexible(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  fontFamily: monospace ? 'monospace' : null,
                  color: accent,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Bento KPI stat tile matching `DetailKpiGrid`.
class PluginBentoStatTile extends StatelessWidget {
  final String label;
  final String value;
  final String? delta;
  final PluginUiTone? tone;

  const PluginBentoStatTile({
    super.key,
    required this.label,
    required this.value,
    this.delta,
    this.tone,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final valueColor = tone == null || tone == PluginUiTone.neutral
        ? scheme.onSurface
        : resolvePluginUiTone(context, tone);
    return PluginBentoCard(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(13, 11, 13, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                height: 1.25,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.55,
                color: scheme.outline,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              value.isEmpty ? '--' : value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 21,
                height: 1.1,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.4,
                color: valueColor,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            if (delta != null && delta!.isNotEmpty) ...[
              const SizedBox(height: 3),
              Text(
                delta!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: UIs.text11Grey.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Bento section header row matching `ServerDetailPage` card headers.
class PluginBentoSectionHeader extends StatelessWidget {
  final String label;
  final String? meta;
  final EdgeInsetsGeometry padding;

  const PluginBentoSectionHeader({
    super.key,
    required this.label,
    this.meta,
    this.padding = const EdgeInsets.fromLTRB(3, 6, 3, 0),
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: LayoutBuilder(
        builder: (_, cons) {
          final maxW = cons.maxWidth.isFinite ? cons.maxWidth : 360.0;
          final metaMax = math.max(0.0, math.min(160.0, maxW * 0.42));
          return Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (meta != null && meta!.isNotEmpty) ...[
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: metaMax),
                  child: Text(
                    meta!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: UIs.text11Grey.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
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

/// Recessed monospace log box with hairline border.
class PluginBentoLogBox extends StatelessWidget {
  final String text;
  final bool selectable;
  final double? maxHeight;
  final int? maxLines;

  const PluginBentoLogBox({
    super.key,
    required this.text,
    this.selectable = true,
    this.maxHeight,
    this.maxLines,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final style = TextStyle(
      fontFamily: 'monospace',
      fontSize: 11.5,
      height: 1.45,
      color: scheme.onSurfaceVariant,
    );
    final child = selectable
        ? SelectableText(text, style: style)
        : Text(
            text,
            maxLines: maxLines,
            overflow: maxLines != null ? TextOverflow.ellipsis : null,
            style: style,
          );
    return Container(
      width: double.infinity,
      constraints: maxHeight != null
          ? BoxConstraints(maxHeight: maxHeight!)
          : null,
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: scheme.onSurface.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.26),
          width: 0.8,
        ),
      ),
      child: maxHeight != null
          ? SingleChildScrollView(primary: false, child: child)
          : child,
    );
  }
}

/// Bento banner matching `ServerDetailPage` notices & highlight cards.
class PluginBentoBanner extends StatelessWidget {
  final IconData? icon;
  final String label;
  final String title;
  final String? trailing;
  final bool monospace;
  final PluginUiTone? tone;
  final VoidCallback? onTap;
  final bool compact;

  const PluginBentoBanner({
    super.key,
    this.icon,
    required this.label,
    required this.title,
    this.trailing,
    this.monospace = false,
    this.tone,
    this.onTap,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final effectiveTone = tone ?? PluginUiTone.primary;
    final accent = resolvePluginUiTone(context, effectiveTone);
    final hasAccent = effectiveTone != PluginUiTone.neutral;
    final inner = Padding(
      padding: compact
          ? const EdgeInsets.symmetric(horizontal: 10, vertical: 8)
          : const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Container(
                width: compact ? 24 : 28,
                height: compact ? 24 : 28,
                decoration: BoxDecoration(
                  color: hasAccent
                      ? accent.withValues(alpha: 0.14)
                      : scheme.onSurface.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  icon,
                  size: compact ? 14 : 16,
                  color: hasAccent ? accent : scheme.onSurfaceVariant,
                ),
              ),
            ),
            SizedBox(width: compact ? 8 : 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.55,
                    color: scheme.outline,
                  ),
                ),
                if (title.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    title,
                    maxLines: compact ? 2 : 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: monospace ? 'monospace' : null,
                      fontSize: compact ? 12 : 12.5,
                      color: scheme.onSurface,
                    ),
                  ),
                ],
                if (trailing != null && trailing!.isNotEmpty) ...[
                  SizedBox(height: compact ? 5 : 8),
                  PluginBentoChip(
                    text: trailing!,
                    tone: effectiveTone,
                    monospace: monospace,
                    compact: compact,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );

    if (compact) {
      return Material(
        color: hasAccent
            ? accent.withValues(alpha: 0.08)
            : scheme.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: onTap == null ? inner : InkWell(onTap: onTap, child: inner),
      );
    }

    return PluginBentoCard(
      child: onTap == null
          ? inner
          : InkWell(
              borderRadius: BorderRadius.circular(kPluginBentoRadius),
              onTap: onTap,
              child: inner,
            ),
    );
  }
}

/// Resolves a plugin semantic icon name to a Material [IconData].
IconData resolvePluginUiIcon(String name) => switch (name) {
  'timer' || 'schedule' => Icons.timer_outlined,
  'alarm' => Icons.alarm,
  'add_alarm' || 'alarm_add' => Icons.add_alarm,
  'alarm_off' => Icons.alarm_off,
  'notes' => Icons.notes,
  'more' || 'more_horiz' => Icons.more_horiz,
  'terminal' => Icons.terminal,
  'dns' || 'server' => Icons.dns_outlined,
  'memory' => Icons.memory,
  'storage' => Icons.storage_outlined,
  'folder' => Icons.folder_outlined,
  'refresh' => Icons.refresh,
  'play' || 'play_arrow' => Icons.play_arrow_rounded,
  'pause' => Icons.pause_rounded,
  'stop' => Icons.stop_rounded,
  'power' || 'power_settings_new' => Icons.power_settings_new,
  'settings' => Icons.settings_outlined,
  'settings_applications' || 'services' => Icons.settings_applications_outlined,
  'description' => Icons.description_outlined,
  'warning' => Icons.warning_amber_rounded,
  'error' => Icons.error_outline,
  'check' || 'check_circle' => Icons.check_circle_outline,
  'info' => Icons.info_outlined,
  'code' => Icons.code,
  'search' => Icons.search,
  'add' => Icons.add,
  'close' => Icons.close,
  'delete' => Icons.delete_outline,
  'edit' => Icons.edit_outlined,
  'copy' => Icons.copy_outlined,
  'person' || 'user' => Icons.person_outline,
  'person_add' => Icons.person_add_outlined,
  'group' => Icons.group_outlined,
  'group_add' => Icons.group_add_outlined,
  'visibility' => Icons.visibility_outlined,
  'shield' => Icons.shield_outlined,
  'key' => Icons.key_outlined,
  'lock' => Icons.lock_outline,
  'tune' => Icons.tune,
  'layers' => Icons.layers_outlined,
  'network' || 'wifi' => Icons.wifi,
  'speed' => Icons.speed_rounded,
  'compare' || 'compare_arrows' => Icons.compare_arrows_rounded,
  _ => Icons.extension_outlined,
};

/// Callback fired when a user interacts with a declarative plugin UI node.
typedef PluginUiActionCallback =
    void Function(String actionId, Map<String, Object?> payload);

final class _InputBinding {
  final TextEditingController controller;
  final FocusNode focusNode;
  String lastPluginValue;

  _InputBinding(String initial)
    : controller = TextEditingController(text: initial),
      focusNode = FocusNode(),
      lastPluginValue = initial;

  void dispose() {
    controller.clear();
    controller.dispose();
    focusNode.dispose();
  }
}

/// Renders a validated [PluginUiNode] tree using native `fl_lib` widgets so
/// plugins share ServerBox's typography, spacing, theming, and interactions.
class PluginUiView extends StatefulWidget {
  final PluginUiNode root;
  final PluginUiActionCallback? onAction;
  final bool busy;

  /// Compact mode for embedding inside server detail cards: avoids nested
  /// [CardX] shells, uses tabular numeric typography matching native detail
  /// cards, and keeps text non-selectable so parent card taps pass through.
  final bool compact;

  /// Optional target server ID used by zero-copy chart primitives
  /// (`Sparkline`, `TimeSeriesChart`, `HeatGrid`) to read `MetricStore`.
  final String? serverId;

  const PluginUiView({
    super.key,
    required this.root,
    this.onAction,
    this.busy = false,
    this.compact = false,
    this.serverId,
  });

  @override
  State<PluginUiView> createState() => _PluginUiViewState();
}

class _PluginUiViewState extends State<PluginUiView> {
  final Map<String, _InputBinding> _inputs = {};

  @override
  void initState() {
    super.initState();
    _syncInputBindings(widget.root);
  }

  @override
  void didUpdateWidget(covariant PluginUiView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.root, widget.root)) {
      _syncInputBindings(widget.root);
    }
  }

  @override
  void dispose() {
    for (final b in _inputs.values) {
      b.dispose();
    }
    _inputs.clear();
    super.dispose();
  }

  void _collectInputs(PluginUiNode node, Map<String, String> out) {
    switch (node) {
      case PluginUiInput(:final id, :final value):
        out[id] = value;
      case PluginUiColumn(:final children) ||
          PluginUiRow(:final children) ||
          PluginUiGrid(:final children) ||
          PluginUiCard(:final children) ||
          PluginUiSettingsGroup(:final children) ||
          PluginUiExpand(:final children):
        for (final c in children) {
          _collectInputs(c, out);
        }
      default:
        break;
    }
  }

  /// Synchronizes controllers outside `build()`, disposes removed fields so
  /// sensitive values never linger, and updates unfocused fields when the
  /// plugin provides a new value.
  void _syncInputBindings(PluginUiNode root) {
    final current = <String, String>{};
    _collectInputs(root, current);

    final staleIds = [
      for (final id in _inputs.keys)
        if (!current.containsKey(id)) id,
    ];
    for (final id in staleIds) {
      _inputs.remove(id)?.dispose();
    }

    for (final entry in current.entries) {
      final existing = _inputs[entry.key];
      if (existing == null) {
        _inputs[entry.key] = _InputBinding(entry.value);
      } else if (existing.lastPluginValue != entry.value) {
        existing.lastPluginValue = entry.value;
        if (!existing.focusNode.hasFocus &&
            existing.controller.text != entry.value) {
          existing.controller.text = entry.value;
        }
      }
    }
  }

  Map<String, Object?> _formSnapshot() => {
    for (final entry in _inputs.entries) entry.key: entry.value.controller.text,
  };

  void _emit(String id, [Map<String, Object?> extra = const {}]) {
    if (widget.busy) return;
    widget.onAction?.call(id, {'values': _formSnapshot(), ...extra});
  }

  static double _clampSpacing(double? spacing, double fallback) {
    if (spacing == null || !spacing.isFinite) return fallback;
    return spacing.clamp(0.0, 64.0);
  }

  @override
  Widget build(BuildContext context) => _buildNode(context, widget.root);

  Widget _buildNode(BuildContext context, PluginUiNode node) => switch (node) {
    PluginUiColumn(:final spacing, :final children) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: _clampSpacing(spacing, 8),
      children: [for (final c in children) _buildNode(context, c)],
    ),
    PluginUiRow(:final spacing, :final children) => Wrap(
      spacing: _clampSpacing(spacing, 8),
      runSpacing: _clampSpacing(spacing, 8),
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [for (final c in children) _buildNode(context, c)],
    ),
    PluginUiGrid(:final columns, :final spacing, :final children) => LayoutBuilder(
      builder: (ctx, constraints) {
        final gap = _clampSpacing(spacing, 8);
        final maxCols = columns.clamp(1, 6);
        final effectiveCols = constraints.hasBoundedWidth && constraints.maxWidth < 360
            ? (maxCols > 2 ? 2 : maxCols)
            : maxCols;
        if (!constraints.hasBoundedWidth || effectiveCols <= 1) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            spacing: gap,
            children: [for (final c in children) _buildNode(ctx, c)],
          );
        }
        // Group children into explicit rows with Expanded cells to avoid
        // IEEE-754 rounding wrap breaks across 3/5/6-column grids.
        final rowWidgets = <Widget>[];
        for (var i = 0; i < children.length; i += effectiveCols) {
          final end = i + effectiveCols < children.length
              ? i + effectiveCols
              : children.length;
          final missing = effectiveCols - (end - i);
          rowWidgets.add(
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: gap,
              children: [
                for (var j = i; j < end; j++)
                  Expanded(child: _buildNode(ctx, children[j])),
                for (var k = 0; k < missing; k++)
                  const Expanded(child: SizedBox.shrink()),
              ],
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          spacing: gap,
          children: rowWidgets,
        );
      },
    ),
    PluginUiCard(:final title, :final subtitle, :final children) => () {
      final body = Padding(
        padding: widget.compact
            ? const EdgeInsets.all(10)
            : const EdgeInsets.fromLTRB(16, 14, 16, 13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            if (title != null && title.isNotEmpty)
              Text(
                title,
                style: TextStyle(
                  fontSize: widget.compact ? 13 : 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            if (subtitle != null && subtitle.isNotEmpty)
              Text(subtitle, style: UIs.text12Grey),
            for (final c in children) _buildNode(context, c),
          ],
        ),
      );
      if (widget.compact) {
        return Container(
          decoration: BoxDecoration(
            color: Theme.of(
              context,
            ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(10),
          ),
          child: body,
        );
      }
      return PluginBentoCard(child: body);
    }(),
    PluginUiSettingsGroup(:final title, :final children) => () {
      final hairline = Hairline.color(context);
      final list = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              Divider(
                height: Hairline.thickness,
                thickness: Hairline.thickness,
                color: hairline,
              ),
            _buildNode(context, children[i]),
          ],
        ],
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        spacing: title != null && title.isNotEmpty ? 6 : 0,
        children: [
          if (title != null && title.isNotEmpty)
            PluginBentoSectionHeader(label: title),
          if (widget.compact)
            Container(
              decoration: BoxDecoration(
                color: Theme.of(
                  context,
                ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(10),
              ),
              child: list,
            )
          else
            PluginBentoCard(child: list),
        ],
      );
    }(),
    PluginUiListTile(
      :final title,
      :final subtitle,
      :final leadingIcon,
      :final trailingText,
      :final actionId,
    ) =>
      ListTile(
        leading: leadingIcon == null ? null : Icon(_resolveIcon(leadingIcon)),
        title: Text(title),
        subtitle: subtitle == null ? null : Text(subtitle),
        trailing: trailingText == null
            ? null
            : Text(trailingText, style: UIs.text13Grey),
        onTap: actionId == null ? null : () => _emit(actionId),
      ),
    PluginUiKvRow(:final label, :final value, :final monospace) => Padding(
      padding: EdgeInsets.symmetric(
        vertical: widget.compact ? 4 : 6,
        horizontal: widget.compact ? 0 : 2,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              maxLines: widget.compact ? 1 : null,
              overflow: widget.compact ? TextOverflow.ellipsis : null,
              style: UIs.text12Grey,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 3,
            child: widget.compact
                ? Text(
                    value,
                    textAlign: TextAlign.end,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: monospace ? 'monospace' : null,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  )
                : SelectableText(
                    value,
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      fontFamily: monospace ? 'monospace' : null,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).colorScheme.onSurface,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
          ),
        ],
      ),
    ),
    PluginUiStat(:final label, :final value, :final delta, :final tone) =>
      widget.compact
          ? Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: Theme.of(
                  context,
                ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                spacing: 2,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: UIs.text11Grey,
                  ),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: _toneColor(context, tone),
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  if (delta != null && delta.isNotEmpty)
                    Text(
                      delta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: UIs.text11Grey,
                    ),
                ],
              ),
            )
          : PluginBentoStatTile(
              label: label,
              value: value,
              delta: delta,
              tone: tone,
            ),
    PluginUiBadge(:final text, :final icon, :final tone) => Align(
      alignment: Alignment.centerLeft,
      widthFactor: 1.0,
      child: PluginBentoChip(
        text: text,
        icon: icon == null ? null : _resolveIcon(icon),
        tone: tone,
        compact: widget.compact,
      ),
    ),
    PluginUiText(:final text, :final style, :final monospace, :final tone) =>
      widget.compact
          ? Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: _textStyle(context, style, monospace, tone),
            )
          : SelectableText(
              text,
              style: _textStyle(context, style, monospace, tone),
            ),
    PluginUiMarkdown(:final data) => PluginSafeMarkdown(
      data: data,
      selectable: !widget.compact,
    ),
    PluginUiLogView(:final lines) => PluginBentoLogBox(
      text: lines.join('\n'),
      selectable: !widget.compact,
      maxLines: widget.compact ? 6 : null,
    ),
    PluginUiProgress(:final value, :final label) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        if (label != null && label.isNotEmpty)
          Text(label, style: UIs.text12Grey),
        ProgressLine(value: value),
      ],
    ),
    PluginUiButton(
      :final id,
      :final label,
      :final icon,
      :final primary,
      :final destructive,
      :final disabled,
    ) =>
      _buildButton(context, id, label, icon, primary, destructive, disabled),
    PluginUiInput(
      :final id,
      :final label,
      :final placeholder,
      :final value,
      :final obscure,
    ) =>
      () {
        final binding = _inputs.putIfAbsent(id, () => _InputBinding(value));
        return Input(
          controller: binding.controller,
          node: binding.focusNode,
          label: label,
          hint: placeholder,
          obscureText: obscure,
          noWrap: widget.compact,
          onSubmitted: (v) => _emit(id, {'value': v}),
        );
      }(),
    PluginUiSwitch(:final id, :final label, :final subtitle, :final value) =>
      ListTile(
        title: Text(label),
        subtitle: subtitle == null ? null : Text(subtitle),
        trailing: SwitchX(
          value: value,
          onChanged: widget.busy ? null : (next) => _emit(id, {'value': next}),
        ),
        onTap: widget.busy ? null : () => _emit(id, {'value': !value}),
      ),
    PluginUiTable(:final columns, :final rows) =>
      columns.isEmpty
          ? const SizedBox.shrink()
          : SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowHeight: 36,
                dataRowMinHeight: 34,
                dataRowMaxHeight: 44,
                horizontalMargin: 12,
                columnSpacing: 16,
                columns: [
                  for (final col in columns)
                    DataColumn(label: Text(col, style: UIs.text12Grey)),
                ],
                rows: [
                  for (final row in rows)
                    DataRow(
                      cells: [
                        for (var i = 0; i < columns.length; i++)
                          DataCell(
                            widget.compact
                                ? Text(
                                    i < row.length ? row[i] : '',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodySmall,
                                  )
                                : SelectableText(
                                    i < row.length ? row[i] : '',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodySmall,
                                  ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
    PluginUiTabs(:final id, :final selected, :final options) => () {
      final unique = dedupePluginUiOptions(options);
      if (unique.isEmpty) return const SizedBox.shrink();
      final effective = unique.any((o) => o.value == selected)
          ? selected
          : unique.first.value;
      return IgnorePointer(
        ignoring: widget.busy,
        child: LayoutBuilder(
          builder: (_, constraints) => SegmentedTabs<String>(
            expand: constraints.hasBoundedWidth,
            segments: [
              for (final opt in unique)
                SegmentedTab(value: opt.value, label: opt.label),
            ],
            selected: effective,
            onSelected: (next) {
              if (next != effective) _emit(id, {'value': next});
            },
          ),
        ),
      );
    }(),
    PluginUiSelect(:final id, :final label, :final value, :final options) => () {
      final unique = dedupePluginUiOptions(options);
      if (unique.isEmpty) return const SizedBox.shrink();
      final labelByValue = {for (final o in unique) o.value: o.label};
      final effective = labelByValue.containsKey(value)
          ? value
          : unique.first.value;
      return InputDropdown<String>(
        label: label ?? id,
        value: effective,
        items: [for (final o in unique) o.value],
        itemText: (v) => labelByValue[v] ?? v,
        noWrap: widget.compact,
        onChanged: widget.busy
            ? null
            : (picked) {
                if (!mounted) return;
                if (picked != value) _emit(id, {'value': picked});
              },
      );
    }(),
    PluginUiChipGroup(:final id, :final selected, :final multi, :final options) =>
      () {
        final unique = dedupePluginUiOptions(options);
        if (unique.isEmpty) return const SizedBox.shrink();
        final labelByValue = {for (final o in unique) o.value: o.label};
        final validValues = labelByValue.keys.toSet();
        final filtered = [
          for (final s in selected)
            if (validValues.contains(s)) s,
        ];
        final current = multi
            ? filtered
            : (filtered.isNotEmpty ? [filtered.first] : const <String>[]);
        final Widget choice;
        if (!multi) {
          final selectedValue = current.isNotEmpty ? current.first : null;
          choice = Align(
            alignment: AlignmentDirectional.centerStart,
            widthFactor: 1.0,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SegmentedTabs<String?>(
                selected: selectedValue,
                segments: [
                  for (final o in unique)
                    SegmentedTab<String?>(value: o.value, label: o.label),
                ],
                onSelected: (next) {
                  if (widget.busy || !mounted || next == null || next == selectedValue) {
                    return;
                  }
                  _emit(id, {'value': next});
                },
              ),
            ),
          );
        } else {
          choice = ChoiceWidget<String>(
            multi: true,
            clearable: true,
            items: [for (final o in unique) o.value],
            selected: current,
            display: (v) => labelByValue[v] ?? v,
            onChanged: (next) {
              if (widget.busy || !mounted) return;
              _emit(id, {'selected': next});
            },
          );
        }
        return widget.busy
            ? ExcludeSemantics(
                child: Focus(
                  canRequestFocus: false,
                  descendantsAreFocusable: false,
                  child: IgnorePointer(
                    child: Opacity(opacity: 0.5, child: choice),
                  ),
                ),
              )
            : choice;
      }(),
    PluginUiSectionHeader(:final label) =>
      PluginBentoSectionHeader(label: label),
    PluginUiBanner(
      :final icon,
      :final label,
      :final title,
      :final trailing,
      :final monospace,
      :final tone,
    ) =>
      PluginBentoBanner(
        icon: icon == null ? null : _resolveIcon(icon),
        label: label,
        title: title,
        trailing: trailing,
        monospace: monospace,
        tone: tone,
        compact: widget.compact,
      ),
    PluginUiExpand(:final title, :final subtitle, :final icon, :final children) =>
      () {
        final tile = ExpandTile(
          leading: icon != null
              ? Icon(_resolveIcon(icon), size: 18, color: UIs.textGrey.color)
              : null,
          title: Text(
            title,
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
          ),
          subtitle: subtitle != null
              ? Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: UIs.text12Grey,
                )
              : null,
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 13),
          children: [for (final c in children) _buildNode(context, c)],
        );
        if (widget.compact) {
          return Container(
            decoration: BoxDecoration(
              color: Theme.of(
                context,
              ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(10),
            ),
            child: tile,
          );
        }
        return PluginBentoCard(child: tile);
      }(),
    PluginUiItemList() => const SizedBox.shrink(),
    final PluginUiSparkline n => PluginSparklineWidget(
      node: n,
      serverId: widget.serverId,
      compact: widget.compact,
    ),
    final PluginUiTimeSeriesChart n => PluginTimeSeriesChartWidget(
      node: n,
      serverId: widget.serverId,
      compact: widget.compact,
    ),
    final PluginUiHeatGrid n => PluginHeatGridWidget(
      node: n,
      serverId: widget.serverId,
      compact: widget.compact,
    ),
    PluginUiDivider() => Divider(
      height: Hairline.thickness,
      thickness: Hairline.thickness,
      color: Hairline.color(context),
    ),
    PluginUiSearchBar() ||
    PluginUiDataTable() ||
    PluginUiCond() ||
    PluginUiHidden() => const SizedBox.shrink(),
    PluginUiEmpty(
      :final title,
      :final subtitle,
      :final icon,
      :final actionLabel,
      :final action,
    ) =>
      () {
        final sub = subtitle != null && subtitle.trim().isNotEmpty
            ? subtitle.trim()
            : null;
        if (widget.compact) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              spacing: 6,
              children: [
                Icon(
                  _resolveIcon(icon ?? 'extension'),
                  size: 15,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                Expanded(
                  child: Text(
                    sub != null ? '$title · $sub' : title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: UIs.text12Grey,
                  ),
                ),
              ],
            ),
          );
        }
        final remoteAction = action is PluginUiActionRemote ? action : null;
        final cta =
            remoteAction != null &&
                actionLabel != null &&
                actionLabel.isNotEmpty
            ? FilledButton.tonal(
                onPressed: widget.busy
                    ? null
                    : () => _emit(remoteAction.action, remoteAction.args),
                child: Text(actionLabel),
              )
            : null;
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
          child: EmptyMark(
            icon: _resolveIcon(icon ?? 'extension'),
            title: sub != null ? title : null,
            label: sub ?? title,
            action: cta,
          ),
        );
      }(),
  };

  Widget _buildButton(
    BuildContext context,
    String id,
    String label,
    String? icon,
    bool primary,
    bool destructive,
    bool disabled,
  ) {
    final onTap = (disabled || widget.busy) ? null : () => _emit(id);
    final errColor = Theme.of(context).colorScheme.error;
    if (primary) {
      final style = destructive
          ? FilledButton.styleFrom(
              backgroundColor: errColor,
              foregroundColor: Theme.of(context).colorScheme.onError,
            )
          : null;
      return icon != null
          ? FilledButton.icon(
              style: style,
              onPressed: onTap,
              icon: Icon(_resolveIcon(icon), size: 18),
              label: Text(label),
            )
          : FilledButton(style: style, onPressed: onTap, child: Text(label));
    }
    if (icon != null) {
      return Btn.row(
        icon: Icon(_resolveIcon(icon), size: 18, color: destructive ? errColor : null),
        text: label,
        onTap: onTap,
        mainAxisSize: MainAxisSize.min,
        textStyle: destructive ? TextStyle(color: errColor) : null,
      );
    }
    return Btn.text(
      text: label,
      onTap: onTap,
      textStyle: destructive ? TextStyle(color: errColor) : null,
    );
  }

  TextStyle _textStyle(
    BuildContext context,
    String? style,
    bool monospace,
    PluginUiTone? tone,
  ) {
    final base = switch (style) {
      'title' => Theme.of(context).textTheme.titleMedium,
      'headline' => Theme.of(context).textTheme.titleLarge,
      'caption' => UIs.text12Grey,
      _ => Theme.of(context).textTheme.bodyMedium,
    };
    return (base ?? const TextStyle()).copyWith(
      fontFamily: monospace ? 'monospace' : null,
      color: tone == null ? null : _toneColor(context, tone),
    );
  }

  Color _toneColor(BuildContext context, PluginUiTone? tone) =>
      resolvePluginUiTone(context, tone);

  IconData _resolveIcon(String name) => resolvePluginUiIcon(name);
}
