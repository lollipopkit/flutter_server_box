import 'dart:io';

import 'package:extended_image/extended_image.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:material_ui/material_ui.dart';

/// Zoomable and pannable raster image preview powered by [ExtendedImage].
class ImagePreviewView extends StatefulWidget {
  const ImagePreviewView({
    super.key,
    required this.nativePath,
    required this.fileSize,
  });

  final String nativePath;
  final int fileSize;

  @override
  State<ImagePreviewView> createState() => _ImagePreviewViewState();
}

class _ImagePreviewViewState extends State<ImagePreviewView> {
  final _gestureKey = GlobalKey<ExtendedImageGestureState>();
  (int width, int height)? _dimensions;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dims = _dimensions;
    return Column(
      children: [
        Expanded(
          child: ColoredBox(
            color: context.isDark ? Colors.black : cs.surfaceContainerLowest,
            child: ExtendedImage.file(
              File(widget.nativePath),
              fit: BoxFit.contain,
              mode: ExtendedImageMode.gesture,
              extendedImageGestureKey: _gestureKey,
              initGestureConfigHandler: (_) => GestureConfig(
                minScale: 0.5,
                maxScale: 6.0,
                initialScale: 1.0,
                inPageView: false,
                animationMinScale: 0.4,
                animationMaxScale: 7.0,
              ),
              onDoubleTap: (state) {
                final pointer = state.pointerDownPosition;
                final current = state.gestureDetails?.totalScale ?? 1.0;
                final target = current > 1.5 ? 1.0 : 2.5;
                state.handleDoubleTap(
                  scale: target,
                  doubleTapPosition: pointer,
                );
              },
              loadStateChanged: (state) {
                switch (state.extendedImageLoadState) {
                  case LoadState.loading:
                    return const Center(child: SizedLoading.medium);
                  case LoadState.failed:
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          libL10n.fail,
                          style: TextStyle(color: cs.error),
                        ),
                      ),
                    );
                  case LoadState.completed:
                    final img = state.extendedImageInfo?.image;
                    if (img != null) {
                      final w = img.width;
                      final h = img.height;
                      if (_dimensions?.$1 != w || _dimensions?.$2 != h) {
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (!mounted) return;
                          setState(() => _dimensions = (w, h));
                        });
                      }
                    }
                    return null;
                }
              },
            ),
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
              if (dims != null)
                Text(
                  '${dims.$1} × ${dims.$2}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
                ),
              const Spacer(),
              Text(
                widget.fileSize.bytes2Str,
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
