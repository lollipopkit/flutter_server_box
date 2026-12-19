import 'dart:math' as math;

import 'package:fl_lib/fl_lib.dart';
import 'package:material_ui/material_ui.dart';

/// A single selectable sort field entry for [SortMenuButton].
final class SortMenuOption<T> {
  final T value;
  final String label;
  final IconData? icon;

  /// Default direction when switching to this option from another option.
  /// When `null`, preserves the current direction.
  final bool? defaultDescending;

  const SortMenuOption({
    required this.value,
    required this.label,
    this.icon,
    this.defaultDescending,
  });
}

/// Reusable stadium-pill sort button backed by [ContextMenuButton].
///
/// Selecting the currently active option flips [descending] when
/// [showDirection] is enabled; selecting a different option switches to it
/// using [SortMenuOption.defaultDescending] (or preserves [descending]).
class SortMenuButton<T> extends StatelessWidget {
  final List<SortMenuOption<T>> options;
  final T value;
  final bool descending;
  final bool showDirection;
  final void Function(T value, bool descending)? onChanged;
  final String? tooltip;
  final double maxLabelWidth;
  final Key? buttonKey;

  const SortMenuButton({
    super.key,
    required this.options,
    required this.value,
    this.descending = true,
    this.showDirection = true,
    required this.onChanged,
    this.tooltip,
    this.maxLabelWidth = 96,
    this.buttonKey,
  });

  void _handleSelect(SortMenuOption<T> option, SortMenuOption<T> active) {
    final cb = onChanged;
    if (cb == null) return;
    if (option.value == active.value) {
      if (showDirection) {
        cb(option.value, !descending);
      } else if (option.value != value) {
        cb(option.value, descending);
      }
      return;
    }
    final nextDesc = showDirection
        ? (option.defaultDescending ?? descending)
        : descending;
    cb(option.value, nextDesc);
  }

  @override
  Widget build(BuildContext context) {
    if (options.isEmpty) return const SizedBox.shrink();
    final active = options.firstWhere(
      (o) => o.value == value,
      orElse: () => options.first,
    );
    final scheme = Theme.of(context).colorScheme;
    final enabled = onChanged != null;
    final fg = enabled
        ? scheme.onSurface
        : scheme.onSurface.withValues(alpha: 0.38);
    final iconFg = enabled
        ? scheme.onSurfaceVariant
        : scheme.onSurface.withValues(alpha: 0.38);
    final effectiveTooltip = tooltip ?? libL10n.sort;
    final dirIcon = descending
        ? Icons.arrow_downward_rounded
        : Icons.arrow_upward_rounded;
    final dirTooltip = descending ? libL10n.descending : libL10n.ascending;
    // Horizontal padding (22) + leading icon (16) + gap (5) + optional dir icon (4 + 15).
    final chromeWidth = showDirection ? 62.0 : 43.0;

    final content = LayoutBuilder(
      builder: (_, constraints) {
        final effectiveMaxLabel = constraints.hasBoundedWidth
            ? math.min(
                maxLabelWidth,
                math.max(0.0, constraints.maxWidth - chromeWidth),
              )
            : maxLabelWidth;
        return ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 36),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.swap_vert_rounded, size: 16, color: iconFg),
                const SizedBox(width: 5),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: effectiveMaxLabel),
                  child: Text(
                    active.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: fg,
                    ),
                  ),
                ),
                if (showDirection) ...[
                  const SizedBox(width: 4),
                  Icon(dirIcon, size: 15, color: fg),
                ],
              ],
            ),
          ),
        );
      },
    );

    return Align(
      alignment: AlignmentDirectional.centerStart,
      widthFactor: 1.0,
      child: Semantics(
        button: true,
        enabled: enabled,
        label: effectiveTooltip,
        child: Material(
          color: scheme.surfaceContainer,
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          child: ContextMenuButton(
            key: buttonKey,
            enabled: enabled,
            tooltip: effectiveTooltip,
            actions: () => [
              for (final opt in options)
                ContextMenuAction(
                  icon: opt.icon,
                  text: opt.label,
                  checked: opt.value == active.value,
                  trailing: showDirection && opt.value == active.value
                      ? ContextMenuTrailing(
                          icon: dirIcon,
                          tooltip: dirTooltip,
                          onTap: () => _handleSelect(opt, active),
                        )
                      : null,
                  onTap: () => _handleSelect(opt, active),
                ),
            ],
            child: content,
          ),
        ),
      ),
    );
  }
}
