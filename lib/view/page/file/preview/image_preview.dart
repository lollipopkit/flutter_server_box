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

  /// Returns the [ExtendedFileImageProvider] key used by [ImagePreviewView]
  /// so callers can evict the exact cache entry when the underlying file
  /// changes on disk.
  static ExtendedFileImageProvider imageProviderFor(String nativePath) =>
      ExtendedFileImageProvider(File(nativePath));

  /// Evicts the cached decoded image for [nativePath].
  static Future<bool> evictCache(String nativePath) =>
      imageProviderFor(nativePath).evict();

  @override
  State<ImagePreviewView> createState() => _ImagePreviewViewState();
}

class _ImagePreviewViewState extends State<ImagePreviewView> {
  final _gestureKey = GlobalKey<ExtendedImageGestureState>();
  late ExtendedFileImageProvider _provider = ImagePreviewView.imageProviderFor(
    widget.nativePath,
  );
  (int width, int height)? _dimensions;

  @override
  void didUpdateWidget(ImagePreviewView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.nativePath != widget.nativePath) {
      _provider.evict().ignore();
      _provider = ImagePreviewView.imageProviderFor(widget.nativePath);
      _dimensions = null;
    }
  }

  @override
  void dispose() {
    // Evict on close so reopening the preview after a remote download or local
    // edit replaces the file at the same native path renders fresh bytes.
    _provider.evict().ignore();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dims = _dimensions;
    return Column(
      children: [
        Expanded(
          child: ColoredBox(
            color: context.isDark ? Colors.black : cs.surfaceContainerLowest,
            child: ExtendedImage(
              image: _provider,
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
