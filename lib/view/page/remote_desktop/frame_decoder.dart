import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

typedef RemoteDesktopImageDecoder = Future<ui.Image> Function(
  Uint8List pixels,
  int width,
  int height,
  ui.PixelFormat format,
);

/// Decodes one frame at a time and drops stale queued frames.
class RemoteDesktopFrameDecoder extends ChangeNotifier {
  RemoteDesktopFrameDecoder({RemoteDesktopImageDecoder? decode})
    : _decode = decode ?? decodeRemoteDesktopImage;

  final RemoteDesktopImageDecoder _decode;
  _PendingFrame? _pending;
  bool _decoding = false;
  bool _disposed = false;
  int _generation = 0;
  ui.Image? _image;
  final List<ui.Image> _retired = [];
  bool _retireScheduled = false;
  BigInt _sequence = BigInt.from(-1);
  BigInt _submittedSequence = BigInt.from(-1);

  ui.Image? get image => _image;
  BigInt get sequence => _sequence;

  /// Disposes [old] after the current frame finishes painting so the raster
  /// thread never reads a disposed texture while swapping frames.
  void _retireImage(ui.Image? old) {
    if (old == null) return;
    _retired.add(old);
    if (_retireScheduled) return;
    _retireScheduled = true;
    try {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        _retireScheduled = false;
        _flushRetired();
      });
    } catch (_) {
      _retireScheduled = false;
      _flushRetired();
    }
  }

  void _flushRetired() {
    if (_retired.isEmpty) return;
    for (final img in _retired) {
      img.dispose();
    }
    _retired.clear();
  }

  /// Drops all pending and decoded state before a different session is shown.
  void reset() {
    if (_disposed) return;
    _generation++;
    _pending = null;
    final old = _image;
    _image = null;
    _sequence = BigInt.from(-1);
    _submittedSequence = BigInt.from(-1);
    notifyListeners();
    _retireImage(old);
  }

  void submit({
    required Uint8List pixels,
    required int width,
    required int height,
    required BigInt sequence,
    ui.PixelFormat format = ui.PixelFormat.bgra8888,
  }) {
    if (_disposed ||
        width <= 0 ||
        height <= 0 ||
        sequence <= _submittedSequence) {
      return;
    }
    _submittedSequence = sequence;
    _pending = _PendingFrame(pixels, width, height, sequence, format);
    if (!_decoding) unawaited(_drain());
  }

  Future<void> _drain() async {
    _decoding = true;
    var generation = _generation;
    while (!_disposed) {
      if (generation != _generation) generation = _generation;
      final frame = _pending;
      if (frame == null) break;
      _pending = null;
      ui.Image decoded;
      try {
        decoded = await _decode(
          frame.pixels,
          frame.width,
          frame.height,
          frame.format,
        );
      } catch (_) {
        if (generation == _generation && _submittedSequence == frame.sequence) {
          _submittedSequence = _sequence;
        }
        continue;
      }
      if (_disposed || _pending != null) {
        decoded.dispose();
        continue;
      }
      if (generation != _generation) {
        generation = _generation;
        decoded.dispose();
        continue;
      }
      final old = _image;
      _image = decoded;
      _sequence = frame.sequence;
      notifyListeners();
      _retireImage(old);
    }
    _decoding = false;
    if (!_disposed && _pending != null) unawaited(_drain());
  }

  @override
  void dispose() {
    _disposed = true;
    _pending = null;
    _image?.dispose();
    _image = null;
    _flushRetired();
    super.dispose();
  }
}

Future<ui.Image> decodeRemoteDesktopImage(
  Uint8List pixels,
  int width,
  int height,
  ui.PixelFormat format,
) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(pixels);
  final descriptor = ui.ImageDescriptor.raw(
    buffer,
    width: width,
    height: height,
    pixelFormat: format,
  );
  final codec = await descriptor.instantiateCodec();
  try {
    return (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
    descriptor.dispose();
    buffer.dispose();
  }
}

class _PendingFrame {
  const _PendingFrame(
    this.pixels,
    this.width,
    this.height,
    this.sequence,
    this.format,
  );

  final Uint8List pixels;
  final int width;
  final int height;
  final BigInt sequence;
  final ui.PixelFormat format;
}
