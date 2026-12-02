import 'dart:math' as math;

import 'package:fl_lib/fl_lib.dart';
import 'package:material_ui/material_ui.dart';

/// The heading over a group of rows: a name, a rule to where the group ends,
/// and optionally what the group currently says.
///
/// Shared by the server editor and the settings, which is the point: a group
/// of form rows reads the same wherever it is, and two copies of this drifted
/// apart the first time one of them was tuned.
class GroupTitle extends StatelessWidget {
  const GroupTitle(
    this.title, {
    super.key,
    this.right,
    this.rightColor,
    this.tip,
    this.onTap,
    this.padding = const EdgeInsets.fromLTRB(3, 17, 3, 7),
  });

  final String title;

  /// A summary of the group, at the far end of the rule.
  final String? right;

  /// [right]'s colour where it is a warning rather than a summary.
  final Color? rightColor;

  /// Markdown behind a help glyph after the name — see [TipButton].
  final String? tip;

  /// Optional tap handler on the heading (e.g. jumping to a section from search).
  final VoidCallback? onTap;

  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      // Measured first, because the rule and the value want opposite things.
      // As two flex children they split the free space, so the rule stopped
      // halfway across and a short value floated in the middle with a gap
      // after it; as a bare `Text` the value takes its natural width, and one
      // that turned out to be a whole sentence took the row 52 points past the
      // window. Held back to what is left over the rule's own minimum, the
      // value is its own width until there is no room for it to be.
      child: LayoutBuilder(
        builder: (context, cons) {
          final title = this.title.toUpperCase();
          final titleStyle = TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.9,
            color: UIs.textGrey.color,
          );
          // The name first, up to 60 %: a long one beside a sentence of a
          // value took the row past a phone's width.
          final bounded = cons.maxWidth.isFinite;
          final tipWidth = tip == null ? 0.0 : _tipGap + TipButton.size;
          final tapWidth = onTap == null ? 0.0 : _tapGap + _tapIconSize;
          final titleMax = bounded
              ? math.max(0.0, cons.maxWidth * 0.6 - tipWidth - tapWidth)
              : double.infinity;
          final titleWidth = bounded
              ? math.min(_measure(context, title, titleStyle), titleMax) +
                    tipWidth +
                    tapWidth
              : 0.0;
          final rightMax = bounded
              ? math.max(0.0, cons.maxWidth - titleWidth - 2 * 9 - _ruleMin)
              : double.infinity;
          final row = Row(
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: titleMax),
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: onTap == null
                      ? titleStyle
                      : titleStyle.copyWith(
                          color: Theme.of(context).colorScheme.primary,
                        ),
                ),
              ),
              if (onTap != null) ...[
                const SizedBox(width: _tapGap),
                Icon(
                  Icons.north_east,
                  size: _tapIconSize,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ],
              if (tip case final tip?) ...[
                const SizedBox(width: _tipGap),
                TipButton(tip, isMarkdown: true),
              ],
              const SizedBox(width: 9),
              const Expanded(child: Divider(height: 1)),
              if (right != null) ...[
                const SizedBox(width: 9),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: rightMax),
                  child: Text(
                    right!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: rightColor == null
                        ? UIs.text11Grey
                        : UIs.text11Grey.copyWith(color: rightColor),
                  ),
                ),
              ],
            ],
          );
          if (onTap == null) return row;
          return InkWell(
            borderRadius: BorderRadius.circular(6),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: row,
            ),
          );
        },
      ),
    );
  }

  /// The shortest rule worth drawing between the name and the value.
  static const _ruleMin = 17.0;

  static const _tipGap = 5.0;
  static const _tapGap = 4.0;
  static const _tapIconSize = 13.0;

  /// [text]'s width as `Text` lays it out: [style] over the inherited one
  /// (the theme's font family and fallbacks), which `Text` merges and a bare
  /// painter does not.
  static double _measure(BuildContext context, String text, TextStyle style) {
    final inherited = DefaultTextStyle.of(context);
    final painter = TextPainter(
      text: TextSpan(text: text, style: inherited.style.merge(style)),
      maxLines: 1,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      textWidthBasis: inherited.textWidthBasis,
      textHeightBehavior: inherited.textHeightBehavior,
      locale: Localizations.maybeLocaleOf(context),
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }
}
