import 'dart:math' as math;

import 'package:fl_lib/fl_lib.dart';
import 'package:material_ui/material_ui.dart';

/// Standard 14px card corner radius shared by detail cards and plugin surfaces.
const kSurfaceCardRadius = BorderRadius.all(Radius.circular(14));

/// Unified tracked circular loading ring shared across plugin surfaces.
///
/// Renders a fixed-size [CircularProgressIndicator] inside a [RepaintBoundary]
/// so plugin views never fall back to [SizedLoading]'s default bare
/// `LinearProgressIndicator`.
class LoadingRing extends StatelessWidget {
  final double size;
  final double padding;
  final Animation<Color>? valueColor;

  const LoadingRing({
    super.key,
    required this.size,
    this.padding = 2,
    this.valueColor,
  });

  /// Compact ring for AppBar action slots and card headers (`16x16`).
  static const inline = LoadingRing(size: 16, padding: 0);

  /// Small ring for cards, charts, and bottom sheets (`24x24`).
  static const small = LoadingRing(size: 24, padding: 2);

  /// Page-level ring for full-screen initial loading states (`36x36`).
  static const medium = LoadingRing(size: 36, padding: 4);

  @override
  Widget build(BuildContext context) {
    final inner = math.max(0.0, size - padding * 2);
    final stroke = (inner * 0.14).clamp(1.5, 3.0);
    return RepaintBoundary(
      child: SizedBox.square(
        dimension: size,
        child: Padding(
          padding: EdgeInsets.all(padding),
          child: CircularProgressIndicator(
            strokeWidth: stroke,
            backgroundColor: Theme.of(
              context,
            ).colorScheme.onSurface.withValues(alpha: 0.10),
            valueColor: valueColor,
          ),
        ),
      ),
    );
  }
}

/// Sliver counterpart of [CardX] for lazily virtualized [SliverList] and
/// [SliverFixedExtentList] sections inside a [CustomScrollView].
class SliverCard extends StatelessWidget {
  final Widget sliver;
  final Color? color;
  final BorderRadius radius;
  final EdgeInsetsGeometry? margin;

  const SliverCard({
    super.key,
    required this.sliver,
    this.color,
    this.radius = kSurfaceCardRadius,
    this.margin,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final cardTheme = CardTheme.of(context);
    final effectiveMargin = margin ?? cardTheme.margin ?? const EdgeInsets.all(4);
    final fill = color ?? cardTheme.color ?? scheme.surfaceContainerLow;
    final themedShape = cardTheme.shape;
    final side = themedShape is OutlinedBorder
        ? themedShape.side
        : BorderSide.none;
    final hasBorder = side != BorderSide.none;
    return SliverPadding(
      padding: effectiveMargin,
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

/// Compact rounded status or tag chip with optional semantic tint and icon.
///
/// When [color] is null, renders in neutral surface styling.
class StatusChip extends StatelessWidget {
  final String text;
  final IconData? icon;
  final Color? color;
  final bool monospace;
  final bool compact;
  final bool bordered;
  final double borderRadius;

  const StatusChip({
    super.key,
    required this.text,
    this.icon,
    this.color,
    this.monospace = false,
    this.compact = false,
    this.bordered = true,
    this.borderRadius = 6,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hasTint = color != null;
    final accent = color ?? scheme.onSurfaceVariant;
    final bg = hasTint
        ? accent.withValues(alpha: 0.14)
        : scheme.onSurface.withValues(alpha: 0.06);
    final border = hasTint
        ? accent.withValues(alpha: 0.28)
        : scheme.outlineVariant.withValues(alpha: 0.28);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 6.5 : 7.5,
        vertical: compact ? 2 : 2.5,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(borderRadius),
        border: bordered ? Border.all(color: border, width: 0.7) : null,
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

/// Reusable KPI / summary stat card with uppercase label, tabular hero value,
/// optional subtitle, optional footer (e.g. sparkline or progress bar), and
/// optional selection ring.
class StatTile extends StatelessWidget {
  final String label;
  final String value;
  final String? subtitle;
  final Color? valueColor;
  final Color? subtitleColor;
  final Widget? footer;
  final VoidCallback? onTap;
  final bool selected;
  final String? semanticsLabel;
  final double labelFontSize;
  final double valueFontSize;
  final EdgeInsetsGeometry padding;
  final BorderRadius radius;
  final Color? color;

  const StatTile({
    super.key,
    required this.label,
    required this.value,
    this.subtitle,
    this.valueColor,
    this.subtitleColor,
    this.footer,
    this.onTap,
    this.selected = false,
    this.semanticsLabel,
    this.labelFontSize = 10,
    this.valueFontSize = 21,
    this.padding = const EdgeInsets.fromLTRB(13, 11, 13, 10),
    this.radius = kSurfaceCardRadius,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final content = Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: labelFontSize,
              height: 1.25,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
              color: scheme.outline,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            value.isEmpty ? '--' : value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: valueFontSize,
              height: 1.08,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.4,
              color: valueColor ?? scheme.onSurface,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          if (subtitle != null && subtitle!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              subtitle!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: subtitleColor != null
                  ? UIs.text11Grey.copyWith(
                      color: subtitleColor,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    )
                  : UIs.text11Grey.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
            ),
          ],
          if (footer != null) ...[
            const SizedBox(height: 7),
            footer!,
          ],
        ],
      ),
    );

    final interactive = onTap == null
        ? content
        : InkWell(borderRadius: radius, onTap: onTap, child: content);

    final card = CardX(
      radius: radius,
      color: color,
      child: onTap != null || selected
          ? DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: selected
                  ? BoxDecoration(
                      borderRadius: radius,
                      border: Border.all(color: scheme.primary, width: 1.4),
                    )
                  : const BoxDecoration(),
              child: interactive,
            )
          : interactive,
    );

    if (onTap == null && semanticsLabel == null && !selected) return card;
    return Semantics(
      button: onTap != null,
      selected: selected,
      label: semanticsLabel ?? '$label $value',
      child: card,
    );
  }
}

/// Section heading row with title on the left and optional tabular metadata on
/// the right.
class SectionHeader extends StatelessWidget {
  final String label;
  final String? meta;
  final EdgeInsetsGeometry padding;

  const SectionHeader({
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
          final bounded = cons.maxWidth.isFinite;
          final maxW = bounded ? cons.maxWidth : 360.0;
          final metaMax = math.max(0.0, math.min(160.0, maxW * 0.42));
          final title = Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
            ),
          );
          return Row(
            mainAxisSize: bounded ? MainAxisSize.max : MainAxisSize.min,
            children: [
              if (bounded) Expanded(child: title) else Flexible(child: title),
              if (meta != null && meta!.isNotEmpty) ...[
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: metaMax),
                  child: Text(
                    meta!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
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

/// Recessed monospace container for log snippets and command output.
class LogBox extends StatelessWidget {
  final String text;
  final bool selectable;
  final double? maxHeight;
  final int? maxLines;

  const LogBox({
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
    return LayoutBuilder(
      builder: (_, cons) => Container(
        width: cons.hasBoundedWidth ? double.infinity : null,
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
      ),
    );
  }
}

/// Highlight / notice banner card with optional leading icon, uppercase label,
/// body text, and trailing [StatusChip] action/tag.
///
/// When [accent] is null, renders with neutral styling.
class NoticeBanner extends StatelessWidget {
  final IconData? icon;
  final String label;
  final String title;
  final String? trailing;
  final bool monospace;
  final Color? accent;
  final VoidCallback? onTap;
  final bool compact;

  const NoticeBanner({
    super.key,
    this.icon,
    required this.label,
    required this.title,
    this.trailing,
    this.monospace = false,
    this.accent,
    this.onTap,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hasAccent = accent != null;
    final bodyColumn = Column(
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
          StatusChip(
            text: trailing!,
            color: accent,
            monospace: monospace,
            compact: compact,
          ),
        ],
      ],
    );

    final inner = Padding(
      padding: compact
          ? const EdgeInsets.symmetric(horizontal: 10, vertical: 8)
          : const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: LayoutBuilder(
        builder: (_, cons) {
          final bounded = cons.hasBoundedWidth;
          return Row(
            mainAxisSize: bounded ? MainAxisSize.max : MainAxisSize.min,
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
                          ? accent!.withValues(alpha: 0.14)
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
              if (bounded)
                Expanded(child: bodyColumn)
              else
                Flexible(child: bodyColumn),
            ],
          );
        },
      ),
    );

    if (compact) {
      return Material(
        color: hasAccent
            ? accent!.withValues(alpha: 0.08)
            : scheme.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: onTap == null ? inner : InkWell(onTap: onTap, child: inner),
      );
    }

    return CardX(
      radius: kSurfaceCardRadius,
      child: onTap == null
          ? inner
          : InkWell(
              borderRadius: kSurfaceCardRadius,
              onTap: onTap,
              child: inner,
            ),
    );
  }
}
