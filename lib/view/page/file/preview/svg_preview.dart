import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

final _svgBackdropProvider = NotifierProvider.autoDispose
    .family<_SvgBackdropNotifier, bool?, String>(_SvgBackdropNotifier.new);

final class _SvgBackdropNotifier extends Notifier<bool?> {
  _SvgBackdropNotifier(this.nativePath);

  final String nativePath;

  @override
  bool? build() => null;

  void setDark(bool dark) => state = dark;
}

/// Interactive vector SVG preview with zoom/pan and light/dark canvas toggle.
class SvgPreviewView extends ConsumerWidget {
  const SvgPreviewView({
    super.key,
    required this.nativePath,
    required this.fileSize,
  });

  final String nativePath;
  final int fileSize;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dark = ref.watch(_svgBackdropProvider(nativePath)) ?? context.isDark;
    final cs = Theme.of(context).colorScheme;
    return Column(
      children: [
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _CheckerboardPainter(dark: dark),
                ),
              ),
              Positioned.fill(
                child: InteractiveViewer(
                  minScale: 0.25,
                  maxScale: 8.0,
                  boundaryMargin: const EdgeInsets.all(64),
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: SvgPicture.file(
                        File(nativePath),
                        fit: BoxFit.contain,
                        placeholderBuilder: (_) =>
                            const Center(child: SizedLoading.medium),
                        errorBuilder: (_, error, _) => Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              '${libL10n.fail}: $error',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: cs.error),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 12,
                bottom: 12,
                child: CardX(
                  child: Btn.icon(
                    icon: Icon(
                      dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                      size: 18,
                    ),
                    onTap: () => ref
                        .read(_svgBackdropProvider(nativePath).notifier)
                        .setDark(!dark),
                  ),
                ),
              ),
            ],
          ),
        ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(
                color: Hairline.color(context),
                width: Hairline.thickness,
              ),
            ),
          ),
          child: Row(
            children: [
              Text(
                'SVG',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: cs.onSurfaceVariant,
                ),
              ),
              const Spacer(),
              Text(
                fileSize.bytes2Str,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: cs.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

final class _CheckerboardPainter extends CustomPainter {
  const _CheckerboardPainter({required this.dark});

  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    const cell = 16.0;
    final a = Paint()..color = dark ? const Color(0xFF1E1E1E) : const Color(0xFFF5F5F5);
    final b = Paint()..color = dark ? const Color(0xFF282828) : const Color(0xFFE5E5E5);
    canvas.drawRect(Offset.zero & size, a);
    for (double y = 0; y < size.height; y += cell) {
      final row = (y ~/ cell).isOdd;
      for (double x = row ? cell : 0; x < size.width; x += cell * 2) {
        canvas.drawRect(Rect.fromLTWH(x, y, cell, cell), b);
      }
    }
  }

  @override
  bool shouldRepaint(_CheckerboardPainter oldDelegate) =>
      oldDelegate.dark != dark;
}
