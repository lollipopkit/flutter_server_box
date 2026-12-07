import 'dart:io';
import 'dart:ui' as ui;

import 'package:extended_image/extended_image.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

final _imagePreviewProvider = NotifierProvider.autoDispose
    .family<_ImagePreviewNotifier, (int width, int height)?, Object>(
      _ImagePreviewNotifier.new,
    );

final class _ImagePreviewNotifier extends Notifier<(int width, int height)?> {
  _ImagePreviewNotifier(this.key);

  final Object key;
  var _dimLoadSeq = 0;

  @override
  (int width, int height)? build() => null;

  Future<void> loadIntrinsicDimensions(String path, {bool reset = false}) async {
    final seq = ++_dimLoadSeq;
    if (reset && state != null) state = null;
    ui.ImmutableBuffer? buffer;
    ui.ImageDescriptor? descriptor;
    try {
      buffer = await ui.ImmutableBuffer.fromFilePath(path);
      descriptor = await ui.ImageDescriptor.encoded(buffer);
      final w = descriptor.width;
      final h = descriptor.height;
      if (ref.mounted && seq == _dimLoadSeq && w > 0 && h > 0) {
        state = (w, h);
      }
    } catch (_) {
      // Fallback handled by decoded preview callback if header probe fails.
    } finally {
      descriptor?.dispose();
      buffer?.dispose();
    }
  }

  void setFallbackDimensions(int width, int height) {
    if (state == null) state = (width, height);
  }
}

/// Zoomable and pannable raster image preview powered by [ExtendedImage].
class ImagePreviewView extends ConsumerStatefulWidget {
  const ImagePreviewView({
    super.key,
    required this.nativePath,
    required this.fileSize,
  });

  final String nativePath;
  final int fileSize;

  /// Maximum decoded dimension (pixels on longest edge) to cap GPU/RAM pixel
  /// allocation while preserving crisp pan and zoom for normal images.
  static const int kMaxDecodeDimension = 4096;

  /// Returns a bounded [ImageProvider] key used by [ImagePreviewView] so
  /// raster decoding caps pixel allocation before decode and callers can evict
  /// the exact matching cache entry when the underlying file changes on disk.
  static ImageProvider imageProviderFor(String nativePath) => ResizeImage(
    ExtendedFileImageProvider(File(nativePath)),
    width: kMaxDecodeDimension,
    height: kMaxDecodeDimension,
    policy: ResizeImagePolicy.fit,
  );

  /// Evicts the cached decoded image for [nativePath].
  static Future<bool> evictCache(String nativePath) =>
      imageProviderFor(nativePath).evict();

  @override
  ConsumerState<ImagePreviewView> createState() => _ImagePreviewViewState();
}

class _ImagePreviewViewState extends ConsumerState<ImagePreviewView> {
  final _stateKey = Object();
  final _gestureKey = GlobalKey<ExtendedImageGestureState>();
  late ImageProvider _provider = ImagePreviewView.imageProviderFor(
    widget.nativePath,
  );

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (!mounted) return;
      ref
          .read(_imagePreviewProvider(_stateKey).notifier)
          .loadIntrinsicDimensions(widget.nativePath);
    });
  }

  @override
  void didUpdateWidget(ImagePreviewView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.nativePath != widget.nativePath) {
      _provider.evict().ignore();
      _provider = ImagePreviewView.imageProviderFor(widget.nativePath);
      Future.microtask(() {
        if (!mounted) return;
        ref
            .read(_imagePreviewProvider(_stateKey).notifier)
            .loadIntrinsicDimensions(widget.nativePath, reset: true);
      });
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
    final dims = ref.watch(_imagePreviewProvider(_stateKey));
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
                    // Only fall back to decoded preview dimensions when
                    // header-based intrinsic probing did not populate them.
                    if (dims == null && img != null) {
                      final w = img.width;
                      final h = img.height;
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (!mounted) return;
                        ref
                            .read(_imagePreviewProvider(_stateKey).notifier)
                            .setFallbackDimensions(w, h);
                      });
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
