import 'package:fl_lib/fl_lib.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/view/widget/dist_icon.dart';

/// The size of a mark in a side rail — the row's text, as `SideBarTile`
/// draws its own icons.
const kSideMarkSize = 17.0;

/// How a row in a side rail says what is going on with it: what goes before
/// its name, and the bar on its edge.
typedef RailRow = ({Widget? leading, bool live, Color? liveColor});

/// The one way every rail of servers and sessions — the server, terminal,
/// file and remote desktop tabs' — shows a row's state.
///
/// Where the server has a mark (`showDistMark`), the state is a dot on the
/// mark's corner, and the edge has no bar. Where it has none — marks off, or
/// a session on this device — there is nothing before the name, and the state
/// is the bar's colour.
///
/// [live] is a session behind the row, drawn with the ordinary colours —
/// accent when [selected], neutral otherwise — unless [color] says more. A row
/// with neither shows no state at all. [badge] stands in for the dot when the
/// caller has one that keeps itself up to date.
RailRow railRow({
  required String? serverId,
  bool live = false,
  Color? color,
  bool selected = false,
  Widget? badge,
}) {
  final mark = serverId == null
      ? null
      : distIcon(serverId, size: kSideMarkSize);
  final stated = live || color != null;
  if (mark == null) {
    return (leading: null, live: stated, liveColor: color);
  }
  return (
    leading: sideMark(
      mark: mark,
      badge:
          badge ??
          (stated ? SideMarkDot(color: color, selected: selected) : null),
    ),
    live: false,
    liveColor: null,
  );
}

/// A mark with a badge on its corner. The badge alone where there is no mark,
/// and nothing where there is neither.
Widget? sideMark({Widget? mark, Widget? badge}) {
  if (mark == null) return badge;
  if (badge == null) return mark;
  return Stack(
    alignment: Alignment.center,
    clipBehavior: Clip.none,
    children: [
      mark,
      PositionedDirectional(end: -2, bottom: -2, child: badge),
    ],
  );
}

/// A badge for [sideMark]'s corner: a dot, ringed in the colour behind it so
/// it stays a dot over whatever part of the mark it lands on.
class SideMarkDot extends StatelessWidget {
  const SideMarkDot({
    super.key,
    this.color,
    this.selected = false,
    this.ringed = true,
  });

  /// Null for the ordinary colours, the live bar's — see [railRow].
  final Color? color;

  final bool selected;

  /// Off for a dot drawn on its own rather than on a mark.
  final bool ringed;

  static const size = 7.0;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dot = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color ?? (selected ? scheme.primary : scheme.outlineVariant),
        shape: BoxShape.circle,
      ),
    );
    if (!ringed) return dot;
    return DecoratedBox(
      decoration: BoxDecoration(color: scheme.surface, shape: BoxShape.circle),
      child: Padding(padding: const EdgeInsets.all(1.5), child: dot),
    );
  }
}

/// A server in a side rail — the terminal, file, server and remote desktop
/// tabs' lists of machines, which are one list wherever it is drawn.
///
/// [state] is shown as [railRow] shows any row's.
class ServerSideTile extends StatelessWidget {
  const ServerSideTile({
    super.key,
    required this.spi,
    this.state,
    this.subtitle,
    this.rich = false,
    this.selected = false,
    this.onTap,
    this.onLongPress,
    this.onMenu,
  });

  final Spi spi;

  /// What is going on with the server, as a colour — whether it answers, on
  /// the server tab. Null for a list that says nothing about it.
  final Color? state;

  /// Optional live telemetry line shown under the server name when [rich] is on
  /// (e.g. `CPU 83% · MEM 95.2%`).
  final String? subtitle;

  /// Enables the compact 2-line telemetry tile with rounded selection pill
  /// used in the Status split sidebar.
  final bool rich;

  final bool selected;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final ContextMenuOpener? onMenu;

  @override
  Widget build(BuildContext context) {
    if (!rich && subtitle == null) {
      final row = railRow(serverId: spi.id, color: state, selected: selected);
      return SideBarTile(
        title: spi.name,
        leading: row.leading,
        live: row.live,
        liveColor: row.liveColor,
        selected: selected,
        onTap: onTap,
        onLongPress: onLongPress,
        onMenu: onMenu,
      );
    }

    final scheme = Theme.of(context).colorScheme;
    final mark = distIcon(spi.id, size: kSideMarkSize);
    final dotColor = state ?? scheme.outlineVariant;
    final leading = mark != null
        ? SizedBox.square(
            dimension: kSideMarkSize,
            child: sideMark(
              mark: mark,
              badge: SideMarkDot(color: dotColor, selected: selected),
            ),
          )
        : null;
    return StatusSideTile(
      title: spi.name,
      subtitle: subtitle,
      dotColor: dotColor,
      leading: leading,
      selected: selected,
      onTap: onTap,
      onLongPress: onLongPress,
      onMenu: onMenu,
    );
  }
}

/// Unified compact sidebar row shared across Status (servers, BMCs, uptimers)
/// and Terminal side rails, supporting optional badges, hover-revealed
/// subtitles, trailing actions, and leading live indicator bars.
class StatusSideTile extends StatelessWidget {
  const StatusSideTile({
    super.key,
    required this.title,
    this.dotColor,
    this.subtitle,
    this.subtitleColor,
    this.monoSubtitle = false,
    this.revealSubtitleOnHover = false,
    this.leading,
    this.leadingWidth,
    this.inlineBadge,
    this.trailingBadge,
    this.trailingAction,
    this.showTrailingActionOnHover = false,
    this.showTrailingActionWhenSelected = false,
    this.liveBarColor,
    this.outerPadding = const EdgeInsets.symmetric(
      horizontal: 8,
      vertical: 1.5,
    ),
    this.contentPadding = const EdgeInsets.fromLTRB(10, 7, 10, 7),
    this.useSidebarTheme = false,
    this.selected = false,
    this.onTap,
    this.onLongPress,
    this.onMenu,
  });

  final String title;
  final String? subtitle;
  final Color? subtitleColor;
  final bool monoSubtitle;

  /// When true, keeps [subtitle] hidden at rest and smoothly reveals it on
  /// pointer hover (used for private remote server addresses).
  final bool revealSubtitleOnHover;

  final Color? dotColor;
  final Widget? leading;
  final double? leadingWidth;

  /// Compact pill placed immediately after [title] so trailing hover/close
  /// actions never shift it horizontally.
  final Widget? inlineBadge;

  /// Trailing pill pinned to the end of the title line (e.g. live count).
  final Widget? trailingBadge;

  /// Optional trailing action widget (e.g. close or quick-add button).
  final Widget? trailingAction;
  final bool showTrailingActionOnHover;
  final bool showTrailingActionWhenSelected;

  /// Optional leading vertical accent bar (e.g. focused or alerted session).
  final Color? liveBarColor;

  final EdgeInsetsGeometry outerPadding;
  final EdgeInsetsGeometry contentPadding;

  /// When true, resolves radius, border, and tile/selected colors from
  /// `ComponentStyles.of(context).sidebar` and `ListTileTheme`.
  final bool useSidebarTheme;

  final bool selected;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final ContextMenuOpener? onMenu;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tileTheme = ListTileTheme.of(context);
    final bar = ComponentStyles.of(context).sidebar;
    final tileShape = tileTheme.shape;

    final BorderRadius radius;
    final Border? border;
    final Color? bg;
    if (useSidebarTheme) {
      radius = bar.radius != null
          ? BorderRadius.circular(bar.radius!)
          : tileShape is RoundedRectangleBorder &&
                tileShape.borderRadius is BorderRadius
          ? tileShape.borderRadius as BorderRadius
          : BorderRadius.circular(9);
      border =
          tileShape is OutlinedBorder && tileShape.side != BorderSide.none
          ? Border.fromBorderSide(tileShape.side)
          : null;
      bg = selected
          ? bar.selectedColor ??
                tileTheme.selectedTileColor ??
                scheme.surfaceContainerHigh
          : bar.backgroundColor ?? tileTheme.tileColor;
    } else {
      radius = BorderRadius.circular(10);
      border = null;
      bg = selected
          ? scheme.primary.withValues(alpha: context.isDark ? 0.16 : 0.08)
          : Colors.transparent;
    }

    final sub = subtitle;
    final hasSub = sub != null && sub.isNotEmpty;
    final hasMenu = onMenu != null;
    final VoidCallback? onHold = hasMenu ? () => onMenu!(null) : onLongPress;
    final void Function(Offset)? onSecondaryTap = hasMenu
        ? onMenu
        : (onLongPress == null ? null : asSecondary(onLongPress!));

    final hasLeading = leading != null || dotColor != null;
    final effectiveLeadingWidth = hasLeading
        ? (leadingWidth ??
              (Stores.setting.showDistMark.fetch() ? kSideMarkSize : 10.0))
        : 0.0;

    final titleStyle = useSidebarTheme
        ? UIs.text13.copyWith(
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          )
        : TextStyle(
            fontSize: 13,
            height: 1.2,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
            color: scheme.onSurface,
          );

    final subtitleStyle = useSidebarTheme
        ? UIs.text11Grey.copyWith(
            color: subtitleColor,
            fontFamily: monoSubtitle ? 'monospace' : null,
            fontWeight: subtitleColor != null ? FontWeight.w500 : null,
          )
        : UIs.text11Grey.copyWith(
            fontSize: 10.5,
            color: subtitleColor,
            fontFamily: monoSubtitle ? 'monospace' : null,
            fontWeight: subtitleColor != null ? FontWeight.w500 : null,
            fontFeatures: const [FontFeature.tabularFigures()],
          );

    Widget buildBody(bool hovered) {
      final showAction =
          trailingAction != null &&
          (!showTrailingActionOnHover ||
              hovered ||
              (showTrailingActionWhenSelected && selected));

      final titleWidget = Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: titleStyle,
      );

      final titleLine = (inlineBadge != null || trailingBadge != null)
          ? Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Flexible(child: titleWidget),
                      if (inlineBadge case final b?) ...[
                        const SizedBox(width: 6),
                        b,
                      ],
                    ],
                  ),
                ),
                if (trailingBadge case final b?) ...[
                  const SizedBox(width: 6),
                  b,
                ],
              ],
            )
          : titleWidget;

      final rowContent = Padding(
        padding: contentPadding,
        child: Row(
          children: [
            if (hasLeading) ...[
              SizedBox(
                width: effectiveLeadingWidth,
                child: Center(
                  child:
                      leading ??
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: dotColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                ),
              ),
              const SizedBox(width: 9),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  titleLine,
                  if (hasSub)
                    if (revealSubtitleOnHover)
                      AnimatedSize(
                        duration: context.motion(Durations.short3),
                        curve: Curves.easeOutCubic,
                        alignment: AlignmentDirectional.topStart,
                        child: hovered
                            ? Padding(
                                padding: const EdgeInsets.only(top: 1),
                                child: Text(
                                  sub,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: subtitleStyle,
                                ),
                              )
                            : const SizedBox.shrink(),
                      )
                    else ...[
                      SizedBox(height: useSidebarTheme ? 1 : 1.5),
                      Text(
                        sub,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: subtitleStyle,
                      ),
                    ],
                ],
              ),
            ),
            if (showAction) ...[
              const SizedBox(width: 4),
              trailingAction!,
            ],
          ],
        ),
      );

      final decorated = useSidebarTheme
          ? DecoratedBox(
              decoration: BoxDecoration(
                color: bg,
                borderRadius: radius,
                border: border,
              ),
              child: liveBarColor == null
                  ? rowContent
                  : Stack(
                      children: [
                        PositionedDirectional(
                          start: 2,
                          top: 9,
                          bottom: 9,
                          width: 2.5,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: liveBarColor,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                        ),
                        rowContent,
                      ],
                    ),
            )
          : AnimatedContainer(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : Durations.short3,
              curve: Curves.easeOut,
              decoration: BoxDecoration(
                borderRadius: radius,
                color: bg,
                border: border,
              ),
              child: liveBarColor == null
                  ? rowContent
                  : Stack(
                      children: [
                        PositionedDirectional(
                          start: 2,
                          top: 9,
                          bottom: 9,
                          width: 2.5,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: liveBarColor,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                        ),
                        rowContent,
                      ],
                    ),
            );

      final tile = InkWell(
        borderRadius: radius,
        onTap: onTap,
        onLongPress: onHold,
        child: decorated,
      );

      final material = Material(color: Colors.transparent, child: tile);
      return onSecondaryTap == null
          ? material
          : material.onSecondary(onSecondaryTap);
    }

    final needsHover = revealSubtitleOnHover || showTrailingActionOnHover;
    return Semantics(
      button: true,
      selected: selected,
      child: Padding(
        padding: outerPadding,
        child: needsHover ? Hover(builder: buildBody) : buildBody(false),
      ),
    );
  }
}

/// Shared 24x24 rounded square icon container for sidebar tiles (Terminal,
/// File, Snippet tabs), optionally carrying a ringed status dot in the corner.
final class SideRowMark extends StatelessWidget {
  const SideRowMark({
    super.key,
    required this.child,
    this.size = 24,
    this.selected = false,
    this.badge,
    this.ringColor,
  });

  final Widget child;
  final double size;
  final bool selected;
  final Widget? badge;
  final Color? ringColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final box = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: selected
            ? scheme.surfaceContainerHighest
            : scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(7),
      ),
      alignment: Alignment.center,
      child: IconTheme.merge(
        data: IconThemeData(
          color: selected ? scheme.primary : scheme.onSurfaceVariant,
        ),
        child: child,
      ),
    );

    if (badge == null) return box;
    final ring = ringColor ?? Theme.of(context).scaffoldBackgroundColor;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          box,
          PositionedDirectional(
            end: -2,
            bottom: -2,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: ring,
                border: Border.all(color: ring, width: 2),
              ),
              child: Padding(padding: const EdgeInsets.all(0.5), child: badge),
            ),
          ),
        ],
      ),
    );
  }
}

/// Initial-letter fallback inside [SideRowMark] when no distro icon is cached.
final class SideInitialMark extends StatelessWidget {
  const SideInitialMark({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final trimmed = label.trim();
    final letter = trimmed.isEmpty
        ? 'S'
        : trimmed.characters.first.toUpperCase();
    return Text(
      letter,
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    );
  }
}

/// Compact 24x24 hover action button inside desktop sidebar tiles.
final class SideHoverButton extends StatelessWidget {
  const SideHoverButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.iconSize = 14,
    this.destructive = false,
    this.primary = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final double iconSize;
  final bool destructive;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: Hover(
        builder: (hovered) {
          final bg = !hovered
              ? Colors.transparent
              : destructive
              ? scheme.errorContainer
              : primary
              ? scheme.primaryContainer
              : scheme.surfaceContainerHighest;
          final fg = !hovered
              ? scheme.onSurfaceVariant
              : destructive
              ? scheme.error
              : primary
              ? scheme.onPrimaryContainer
              : scheme.onSurface;
          return Material(
            color: bg,
            borderRadius: BorderRadius.circular(6),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: SizedBox(
                width: 24,
                height: 24,
                child: Icon(icon, size: iconSize, color: fg),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Compact inline or trailing pill badge for [StatusSideTile] rows.
final class SidePillBadge extends StatelessWidget {
  const SidePillBadge({
    super.key,
    required this.label,
    this.primary = false,
    this.onSelectedRow = false,
    this.backgroundColor,
    this.foregroundColor,
    this.mono = false,
    this.maxWidth = 96,
  });

  final String label;
  final bool primary;
  final bool onSelectedRow;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final bool mono;
  final double? maxWidth;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg =
        backgroundColor ??
        (primary
            ? scheme.primaryContainer
            : onSelectedRow
            ? scheme.surface
            : scheme.surfaceContainerHigh);
    final fg =
        foregroundColor ??
        (primary ? scheme.onPrimaryContainer : scheme.onSurfaceVariant);
    final text = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      softWrap: false,
      style: TextStyle(
        fontFamily: mono ? 'monospace' : null,
        fontSize: 10,
        fontWeight: FontWeight.w600,
        color: fg,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    return Container(
      constraints: maxWidth == null
          ? null
          : BoxConstraints(maxWidth: maxWidth!),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(5),
      ),
      child: text,
    );
  }
}
