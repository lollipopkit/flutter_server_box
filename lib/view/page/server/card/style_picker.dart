import 'package:fl_lib/fl_lib.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/data/provider/server/reading_fmt.dart';
import 'package:server_box/data/res/chart_palette.dart';
import 'package:server_box/view/page/server/card/style.dart';
import 'package:server_box/view/widget/status/metric_row.dart';

const _kPreviewSamples = <double?>[
  28, 34, 31, 45, 42, 38, 49, 44, 52, 41, 39, 43,
];

/// Side-by-side visual preview selector for [StatusLayoutStyle] (Bento vs
/// Crisp), shared between Server Settings and the Status tab layout sheet.
class StatusLayoutStylePicker extends StatelessWidget {
  const StatusLayoutStylePicker({
    super.key,
    required this.current,
    required this.onSelected,
    this.padding = const EdgeInsets.fromLTRB(13, 7, 13, 13),
  });

  final StatusLayoutStyle current;
  final ValueChanged<StatusLayoutStyle> onSelected;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (i, style) in StatusLayoutStyle.values.indexed) ...[
            if (i > 0) const SizedBox(width: 9),
            Expanded(
              child: _StylePreviewOption(
                style: style,
                selected: style == current,
                onTap: () => onSelected(style),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _StylePreviewOption extends StatelessWidget {
  const _StylePreviewOption({
    required this.style,
    required this.selected,
    required this.onTap,
  });

  final StatusLayoutStyle style;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final borderColor = selected ? scheme.primary : Hairline.color(context);

    return Semantics(
      button: true,
      selected: selected,
      label: style.label,
      child: Material(
        color: selected
            ? scheme.secondaryContainer.withValues(alpha: 0.35)
            : scheme.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(13),
          side: BorderSide(color: borderColor, width: selected ? 1.8 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(9),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                MediaQuery.withNoTextScaling(
                  child: Container(
                    height: 112,
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: scheme.surface,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: switch (style) {
                      StatusLayoutStyle.bento => const _BentoMiniPreview(),
                      StatusLayoutStyle.crisp => const _CrispMiniPreview(),
                    },
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      selected
                          ? Icons.check_circle
                          : Icons.radio_button_unchecked,
                      size: 16,
                      color: selected ? scheme.primary : scheme.outline,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        style.label,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.2,
                          fontWeight: selected
                              ? FontWeight.w600
                              : FontWeight.w500,
                          color: selected ? scheme.primary : null,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BentoMiniPreview extends StatelessWidget {
  const _BentoMiniPreview();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final cardBg = cardColorOf(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainer,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      alignment: Alignment.center,
                      child: Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: scheme.onSurfaceVariant.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(1.5),
                        ),
                      ),
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Container(
                        height: 5,
                        decoration: BoxDecoration(
                          color: scheme.onSurface.withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                ),
                const SizedBox(height: 5),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Text(
                            '41%',
                            style: TextStyle(
                              fontSize: 9.5,
                              height: 1,
                              fontWeight: FontWeight.w600,
                              fontFeatures: kTabularFigures,
                            ),
                          ),
                          const SizedBox(width: 3),
                          Text(
                            'CPU',
                            style: TextStyle(
                              fontSize: 7,
                              height: 1,
                              fontWeight: FontWeight.w600,
                              color: ChartPalette.accent,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Expanded(
                        child: MiniSparkline(
                          samples: _kPreviewSamples,
                          color: ChartPalette.accent,
                          strokeWidth: 1.3,
                          fill: true,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    for (final (i, v) in [0.62, 0.48, 0.34].indexed) ...[
                      if (i > 0) const SizedBox(width: 3),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 3,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainer,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: MiniProgressBar(value: v, height: 2.5),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),
        Container(
          height: 14,
          padding: const EdgeInsets.symmetric(horizontal: 5),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(5),
          ),
          child: Row(
            children: [
              Container(
                width: 4,
                height: 4,
                decoration: const BoxDecoration(
                  color: StatePalette.running,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 4),
              Container(
                width: 24,
                height: 4,
                decoration: BoxDecoration(
                  color: scheme.onSurface.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 6),
              const Expanded(child: MiniProgressBar(value: 0.55, height: 2.5)),
              const SizedBox(width: 4),
              const Expanded(child: MiniProgressBar(value: 0.72, height: 2.5)),
            ],
          ),
        ),
      ],
    );
  }
}

class _CrispMiniPreview extends StatelessWidget {
  const _CrispMiniPreview();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final cardBg = cardColorOf(context);
    final hairline = Hairline.color(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Container(
            padding: const EdgeInsets.fromLTRB(7, 6, 7, 5),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 5,
                      height: 5,
                      decoration: const BoxDecoration(
                        color: StatePalette.running,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Container(
                        height: 5,
                        decoration: BoxDecoration(
                          color: scheme.onSurface.withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                  ],
                ),
                const SizedBox(height: 6),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          const Text(
                            '41%',
                            style: TextStyle(
                              fontSize: 13,
                              height: 1,
                              fontWeight: FontWeight.w600,
                              fontFeatures: kTabularFigures,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'CPU',
                            style: TextStyle(
                              fontSize: 7,
                              height: 1,
                              color: scheme.outline,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: MiniSparkline(
                          samples: _kPreviewSamples,
                          color: ChartPalette.accent,
                          strokeWidth: 1.3,
                          fill: true,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 5),
                Container(height: 1, color: hairline),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        'M 62%',
                        style: TextStyle(
                          fontSize: 7.5,
                          height: 1,
                          color: scheme.outline,
                          fontFeatures: kTabularFigures,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'D 48%',
                        style: TextStyle(
                          fontSize: 7.5,
                          height: 1,
                          color: scheme.outline,
                          fontFeatures: kTabularFigures,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),
        Container(
          height: 14,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: hairline)),
          ),
          child: Row(
            children: [
              Container(
                width: 4,
                height: 4,
                decoration: const BoxDecoration(
                  color: StatePalette.running,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 4),
              Container(
                width: 24,
                height: 4,
                decoration: BoxDecoration(
                  color: scheme.onSurface.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 6),
              const Expanded(child: MiniProgressBar(value: 0.55, height: 1.5)),
              const SizedBox(width: 4),
              const Expanded(child: MiniProgressBar(value: 0.72, height: 1.5)),
            ],
          ),
        ),
      ],
    );
  }
}
