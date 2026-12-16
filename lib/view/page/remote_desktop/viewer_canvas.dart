import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/server/remote_desktop.dart';
import 'package:server_box/data/provider/remote_desktop.dart';
import 'package:server_box/src/rust/api/remote_desktop.dart' as ffi;
import 'package:server_box/view/page/remote_desktop/frame_decoder.dart';
import 'package:server_box/view/page/remote_desktop/geometry.dart';

/// The remote desktop canvas: viewport layout, soft-keyboard shift, RDP
/// resize debouncing, frame painting, status overlay, and gesture/pointer
/// routing.
class RemoteDesktopViewerCanvas extends StatefulWidget {
  const RemoteDesktopViewerCanvas({
    super.key,
    required this.session,
    required this.frame,
    required this.scaleMode,
    required this.customScale,
    required this.pan,
    required this.keyboardFocus,
    required this.canvasKey,
    required this.pointer,
    required this.pointerOr,
    required this.failureText,
    required this.onPlacePointer,
    required this.onPointerDown,
    required this.onPointerMove,
    required this.onPointerUp,
    required this.onPointerHover,
    required this.onPointerCancel,
    required this.onPointerSignal,
    required this.onCustomScaleChanged,
    required this.onTwoFingerScroll,
    required this.onResize,
    required this.onReconnect,
    required this.cursorBuilder,
  });

  final RemoteDesktopSessionView session;
  final RemoteDesktopFrameDecoder frame;
  final RemoteDesktopScaleMode scaleMode;
  final double customScale;
  final Offset pan;
  final FocusNode keyboardFocus;
  final GlobalKey canvasKey;
  final ValueNotifier<Offset?> pointer;
  final Offset? Function(RemoteDesktopViewportTransform transform) pointerOr;
  final String? failureText;
  final void Function(RemoteDesktopViewportTransform transform) onPlacePointer;
  final void Function(
    PointerDownEvent event,
    RemoteDesktopViewportTransform transform,
  )
  onPointerDown;
  final void Function(
    PointerMoveEvent event,
    RemoteDesktopViewportTransform transform,
  )
  onPointerMove;
  final void Function(
    PointerUpEvent event,
    RemoteDesktopViewportTransform transform,
  )
  onPointerUp;
  final void Function(
    PointerHoverEvent event,
    RemoteDesktopViewportTransform transform,
  )
  onPointerHover;
  final void Function(PointerCancelEvent event) onPointerCancel;
  final void Function(
    PointerSignalEvent event,
    RemoteDesktopViewportTransform transform,
  )
  onPointerSignal;
  final ValueChanged<double> onCustomScaleChanged;
  final void Function(RemoteDesktopViewportTransform transform, Offset delta)
  onTwoFingerScroll;
  final void Function(
    int width,
    int height,
    int scaleFactor,
    int physicalWidthMm,
    int physicalHeightMm,
  )
  onResize;
  final VoidCallback onReconnect;
  final Widget? Function(RemoteDesktopViewportTransform transform)
  cursorBuilder;

  @override
  State<RemoteDesktopViewerCanvas> createState() =>
      _RemoteDesktopViewerCanvasState();
}

class _RemoteDesktopViewerCanvasState extends State<RemoteDesktopViewerCanvas> {
  /// The canvas's size while no soft keyboard is open: what it keeps while
  /// one is.
  Size? _restingViewport;

  /// While a keyboard is open: the layout at rest, the height left above the
  /// keyboard, and the shift it was drawn with.
  (RemoteDesktopViewportTransform, double, double)? _keyboardAtRest;

  double _scaleStart = 1;
  Timer? _resizeTimer;
  Size? _lastResizeViewport;

  @override
  void initState() {
    super.initState();
    widget.pointer.addListener(_onPointerMoved);
  }

  @override
  void didUpdateWidget(covariant RemoteDesktopViewerCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pointer != widget.pointer) {
      oldWidget.pointer.removeListener(_onPointerMoved);
      widget.pointer.addListener(_onPointerMoved);
    }
    if (oldWidget.session.id != widget.session.id) {
      _resizeTimer?.cancel();
      _resizeTimer = null;
      _lastResizeViewport = null;
    }
  }

  @override
  void dispose() {
    _resizeTimer?.cancel();
    widget.pointer.removeListener(_onPointerMoved);
    super.dispose();
  }

  /// A pointer that moves under the keyboard brings the picture along. The
  /// canvas is laid out again only for that: a desktop with nothing changing
  /// on it sends no frame that would.
  void _onPointerMoved() {
    final atRest = _keyboardAtRest;
    if (atRest == null) return;
    final (transform, visible, drawn) = atRest;
    final shift = remoteDesktopKeyboardShift(
      transform,
      visibleHeight: visible,
      pointer: widget.pointer.value,
    );
    if (shift == drawn) return;
    // Also set while building (`onPlacePointer`): not a time to mark dirty.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    } else {
      setState(() {});
    }
  }

  void _scheduleResize(RemoteDesktopSessionView session, Size viewport) {
    if (session.profile.protocol != RemoteDesktopProtocol.rdp ||
        viewport.isEmpty ||
        viewport == _lastResizeViewport) {
      return;
    }
    // A soft keyboard shrinks the canvas by its height — the scaffolds above
    // resize for it — and that is not a new screen. Sending it squashed every
    // window on the remote desktop to the strip above the keyboard, then
    // stretched them back when it closed. [_lastResizeViewport] is left as
    // it was, so the canvas returning to that size afterwards sends nothing.
    //
    // Asked of the `View`: a `Scaffold` takes the inset it resized for out of
    // the `MediaQuery` its body sees, so below one this reads zero.
    if (View.of(context).viewInsets.bottom > 0) return;
    _lastResizeViewport = viewport;
    _resizeTimer?.cancel();
    _resizeTimer = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      final ratio = MediaQuery.devicePixelRatioOf(context);
      final width = (viewport.width * ratio).round().clamp(1, 8192);
      final height = (viewport.height * ratio).round().clamp(1, 8192);
      const mmPerInch = 25.4;
      const assumedDpi = 96.0;
      widget.onResize(
        width,
        height,
        (ratio * 100).round().clamp(100, 500),
        (width / assumedDpi * mmPerInch).round(),
        (height / assumedDpi * mmPerInch).round(),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    return LayoutBuilder(
      builder: (context, constraints) {
        final viewport = constraints.biggest;
        _scheduleResize(session, viewport);
        final desktop = Size(
          session.width.toDouble(),
          session.height.toDouble(),
        );
        // A soft keyboard shrinks the canvas — the scaffolds above resize for
        // it — and a picture fitted to the strip left above it was tiny
        // (#1639). Laid out at the size it had before instead, moved up just
        // enough to keep the pointer in sight; the keyboard covers the rest.
        // Asked of the `View`, as in [_scheduleResize].
        final keyboard = View.of(context).viewInsets.bottom > 0;
        if (!keyboard) _restingViewport = viewport;
        final resting = _restingViewport;
        final keepSize =
            keyboard &&
            resting != null &&
            resting.width == viewport.width &&
            resting.height > viewport.height;
        RemoteDesktopViewportTransform layout(Offset pan) =>
            RemoteDesktopViewportTransform.calculate(
              viewport: keepSize ? resting : viewport,
              desktop: desktop,
              mode: widget.scaleMode,
              customScale: widget.customScale,
              pan: pan,
            );
        var transform = layout(widget.pan);
        _keyboardAtRest = null;
        if (keepSize) {
          final shift = remoteDesktopKeyboardShift(
            transform,
            visibleHeight: viewport.height,
            pointer: widget.pointerOr(transform),
          );
          // Kept, so a pointer moving with nothing else changing can ask for
          // another shift — see [_onPointerMoved].
          _keyboardAtRest = (transform, viewport.height, shift);
          if (shift > 0) transform = layout(widget.pan + Offset(0, -shift));
        }
        widget.onPlacePointer(transform);
        return Focus(
          focusNode: widget.keyboardFocus,
          child: Listener(
            key: widget.canvasKey,
            behavior: HitTestBehavior.opaque,
            onPointerDown: (event) => widget.onPointerDown(event, transform),
            onPointerMove: (event) => widget.onPointerMove(event, transform),
            onPointerUp: (event) => widget.onPointerUp(event, transform),
            onPointerHover: (event) => widget.onPointerHover(event, transform),
            onPointerCancel: widget.onPointerCancel,
            onPointerSignal: (event) =>
                widget.onPointerSignal(event, transform),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onScaleStart: (details) {
                _scaleStart = widget.scaleMode == RemoteDesktopScaleMode.custom
                    ? widget.customScale
                    : transform.scale;
              },
              onScaleUpdate: (details) {
                if (details.pointerCount < 2) return;
                if ((details.scale - 1).abs() > 0.02) {
                  widget.onCustomScaleChanged(
                    (_scaleStart * details.scale).clamp(0.1, 8.0),
                  );
                } else if (!session.viewOnly) {
                  widget.onTwoFingerScroll(transform, details.focalPointDelta);
                }
              },
              child: ClipRect(
                child: AnimatedBuilder(
                  animation: widget.frame,
                  builder: (_, _) {
                    final cursor = widget.frame.image != null
                        ? widget.cursorBuilder(transform)
                        : null;
                    return Stack(
                      children: [
                        const Positioned.fill(
                          child: ColoredBox(color: Colors.black),
                        ),
                        if (widget.frame.image case final image?)
                          Positioned.fromRect(
                            rect: transform.destination,
                            child: RepaintBoundary(
                              child: RawImage(
                                image: image,
                                fit: BoxFit.fill,
                                filterQuality: FilterQuality.low,
                              ),
                            ),
                          )
                        else
                          RemoteDesktopStatusView(
                            session: session,
                            failureText: widget.failureText,
                            onReconnect: widget.onReconnect,
                          ),
                        if (cursor != null)
                          Positioned.fill(
                            child: IgnorePointer(
                              child: RepaintBoundary(child: cursor),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Centered connection / failure status shown before a frame arrives.
class RemoteDesktopStatusView extends StatelessWidget {
  const RemoteDesktopStatusView({
    super.key,
    required this.session,
    required this.failureText,
    required this.onReconnect,
  });

  final RemoteDesktopSessionView session;
  final String? failureText;
  final VoidCallback onReconnect;

  @override
  Widget build(BuildContext context) {
    final text = session.certificate != null
        ? l10n.remoteDesktopCertificateRequired
        : failureText ??
              session.hint ??
              session.error ??
              switch (session.connectionState) {
                ffi.RemoteDesktopConnectionState.connecting =>
                  l10n.remoteDesktopConnecting,
                ffi.RemoteDesktopConnectionState.reconnecting =>
                  l10n.remoteDesktopReconnectAttempt(session.reconnectAttempt),
                ffi.RemoteDesktopConnectionState.connected =>
                  l10n.remoteDesktopWaiting,
                ffi.RemoteDesktopConnectionState.disconnected =>
                  l10n.remoteDesktopDisconnected,
              };
    // Retrying is otherwise two taps deep in the toolbar's menu, and the one
    // thing to do once automatic retries have given up.
    final retry =
        session.certificate == null &&
        session.connectionState ==
            ffi.RemoteDesktopConnectionState.disconnected;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70),
            ),
            // The protocol's own words, for a report.
            if ((failureText != null || session.hint != null) &&
                session.error != null) ...[
              const SizedBox(height: 7),
              Text(
                session.error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white38, fontSize: 12),
              ),
            ],
            if (retry) ...[
              const SizedBox(height: 13),
              Material(
                type: MaterialType.transparency,
                child: Btn.row(
                  mainAxisSize: MainAxisSize.min,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  onTap: onReconnect,
                  icon: Icon(
                    Icons.refresh,
                    size: 18,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  text: l10n.remoteDesktopReconnect,
                  textStyle: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
