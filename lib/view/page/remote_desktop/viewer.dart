import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/app/tab.dart';
import 'package:server_box/data/provider/app/session_requests.dart';
import 'package:server_box/data/provider/remote_desktop.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/src/rust/api/remote_desktop.dart' as ffi;
import 'package:server_box/view/page/remote_desktop/frame_decoder.dart';
import 'package:server_box/view/page/remote_desktop/geometry.dart';
import 'package:server_box/view/page/remote_desktop/input.dart';
import 'package:server_box/view/page/remote_desktop/viewer_canvas.dart';
import 'package:server_box/view/page/remote_desktop/viewer_keybar.dart';
import 'package:server_box/view/page/remote_desktop/viewer_toolbar.dart';

export 'package:server_box/view/page/remote_desktop/viewer_toolbar.dart'
    show RemoteDesktopSwitcher;

part 'cursor.dart';
part 'failure.dart';
part 'guide.dart';
part 'touchpad.dart';

class RemoteDesktopViewer extends ConsumerStatefulWidget {
  const RemoteDesktopViewer({
    super.key,
    required this.sessionId,
    this.fullScreen = false,
    this.switcher,
    this.showName = true,
  });

  final String sessionId;
  final bool fullScreen;

  /// Makes the name in the toolbar the way to the other sessions.
  ///
  /// A single column has no bar above the viewer, so the switcher goes here
  /// rather than in a second row repeating the name. Null leaves the name a
  /// label.
  final RemoteDesktopSwitcher? switcher;

  /// False where the page around it already names the session — the
  /// virtualization guest's console — so the bar keeps only its state.
  final bool showName;

  /// The layer the pointer is drawn on, for tests to find.
  @visibleForTesting
  static const cursorKey = ValueKey('remote-desktop-cursor');

  /// Stands in for the platform when deciding whether touches drive a
  /// touchpad pointer. The test host is a desktop, and that path is the one
  /// that needs covering.
  @visibleForTesting
  static bool? debugTouchScreenOverride;

  @override
  ConsumerState<RemoteDesktopViewer> createState() =>
      _RemoteDesktopViewerState();
}

final class _ViewerUiState {
  const _ViewerUiState({
    this.scaleMode = RemoteDesktopScaleMode.fit,
    this.customScale = 1,
    this.pan = Offset.zero,
    this.touchMode = RemoteDesktopTouchMode.trackpad,
    this.keybarOpen = false,
    this.keyboardOpen = false,
    this.hudHidden = false,
    this.cursorRevision = 0,
  });

  final RemoteDesktopScaleMode scaleMode;
  final double customScale;
  final Offset pan;
  final RemoteDesktopTouchMode touchMode;
  final bool keybarOpen;
  final bool keyboardOpen;
  final bool hudHidden;
  final int cursorRevision;

  _ViewerUiState copyWith({
    RemoteDesktopScaleMode? scaleMode,
    double? customScale,
    Offset? pan,
    RemoteDesktopTouchMode? touchMode,
    bool? keybarOpen,
    bool? keyboardOpen,
    bool? hudHidden,
    int? cursorRevision,
  }) => _ViewerUiState(
    scaleMode: scaleMode ?? this.scaleMode,
    customScale: customScale ?? this.customScale,
    pan: pan ?? this.pan,
    touchMode: touchMode ?? this.touchMode,
    keybarOpen: keybarOpen ?? this.keybarOpen,
    keyboardOpen: keyboardOpen ?? this.keyboardOpen,
    hudHidden: hudHidden ?? this.hudHidden,
    cursorRevision: cursorRevision ?? this.cursorRevision,
  );
}

final class _ViewerUiNotifier extends Notifier<_ViewerUiState> {
  _ViewerUiNotifier(this._key);

  // ignore: unused_field
  final Object _key;

  @override
  _ViewerUiState build() => const _ViewerUiState();

  void setScaleMode(RemoteDesktopScaleMode mode) =>
      state = state.copyWith(scaleMode: mode, pan: Offset.zero);

  void setCustomScale(double scale) => state = state.copyWith(
    customScale: scale,
    scaleMode: RemoteDesktopScaleMode.custom,
  );

  void toggleTouchMode() => state = state.copyWith(
    touchMode: state.touchMode == RemoteDesktopTouchMode.trackpad
        ? RemoteDesktopTouchMode.direct
        : RemoteDesktopTouchMode.trackpad,
  );

  void toggleKeybar() => state = state.copyWith(keybarOpen: !state.keybarOpen);

  void setKeyboardOpen(bool open) {
    if (state.keyboardOpen != open) state = state.copyWith(keyboardOpen: open);
  }

  void setHudHidden(bool hidden) => state = state.copyWith(hudHidden: hidden);

  void reset() => state = _ViewerUiState(keyboardOpen: state.keyboardOpen);

  void bumpCursor() =>
      state = state.copyWith(cursorRevision: state.cursorRevision + 1);
}

final _viewerUiProvider = NotifierProvider.autoDispose
    .family<_ViewerUiNotifier, _ViewerUiState, Object>(_ViewerUiNotifier.new);

class _RemoteDesktopViewerState extends ConsumerState<RemoteDesktopViewer>
    with WidgetsBindingObserver {
  final _uiKey = Object();
  late final RemoteDesktopFrameDecoder _frame;
  late final FocusNode _keyboardFocus;
  late final FocusNode _imeFocus;
  late final TextEditingController _imeController;
  RemoteDesktopInputController? _input;
  int _buttons = 0;
  int _touches = 0;
  int _maxTouches = 0;
  bool _touchMoved = false;

  /// Where each finger on the touchpad was last counted from: where it landed
  /// until the gesture has moved, then where it was on its last move. Per
  /// finger, so a finger left down when another lifts carries on from its own
  /// position rather than the other's.
  final _touchAt = <int, Offset>{};

  /// The finger the direct path is following; the rest are ignored.
  int? _directPointer;

  /// The last one-finger tap on the touchpad, whose click has not been sent
  /// yet: when, and where the finger was. See [_TapDrag].
  ({Duration at, Offset position})? _lastTap;

  /// Sends [_lastTap]'s click once no second touch has come for it. Non-null
  /// for exactly as long as that click is owed.
  Timer? _pendingClick;

  /// A finger held still: a right click once [kLongPressTimeout] has passed,
  /// as in most VNC clients (#1640). Cancelled by anything else it does.
  Timer? _longPress;

  /// The finger down was held long enough to right-click: lifting it sends
  /// nothing more.
  bool _longPressed = false;

  /// Where the finger [_longPress] waits on landed.
  Offset? _longPressAt;

  _TapDrag _tapDrag = _TapDrag.none;

  /// What the walkthrough points at. See [_GuideX].
  final _canvasKey = GlobalKey();
  final _viewOnlyKey = GlobalKey();
  final _keyboardKey = GlobalKey();
  final _moreKey = GlobalKey();
  bool _guideHandled = false;

  /// Where the remote pointer is, in desktop pixels. See [_CursorX].
  final _pointer = ValueNotifier<Offset?>(null);

  /// What drove the pointer last, which decides whether it is drawn here.
  ui.PointerDeviceKind? _inputKind;
  (int, int)? _serverCursorAt;
  Uint8List? _cursorRgba;
  final _cursorImage = ValueNotifier<ui.Image?>(null);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _frame = RemoteDesktopFrameDecoder();
    _keyboardFocus = FocusNode(onKeyEvent: _onKeyEvent);
    _keyboardFocus.addListener(_onFocusChanged);
    _imeFocus = FocusNode();
    _imeController = TextEditingController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _syncKeyboardInset();
      _keyboardFocus.requestFocus();
    });
  }

  @override
  void didChangeMetrics() {
    if (mounted) _syncKeyboardInset();
  }

  void _syncKeyboardInset() {
    final open = View.of(context).viewInsets.bottom > 0;
    ref.read(_viewerUiProvider(_uiKey).notifier).setKeyboardOpen(open);
  }

  @override
  void didUpdateWidget(covariant RemoteDesktopViewer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sessionId == widget.sessionId) return;
    _input?.releaseAll();
    _input = null;
    _resetCursor();
    // Owed to the session that was showing, not to this one.
    _resetTouchpad();
    _endLongPress();
    _directPointer = null;
    _frame.reset();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(_viewerUiProvider(_uiKey).notifier).reset();
      _syncKeyboardInset();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pendingClick?.cancel();
    _longPress?.cancel();
    _input?.releaseAll();
    _keyboardFocus.removeListener(_onFocusChanged);
    _keyboardFocus.dispose();
    _imeFocus.dispose();
    _imeController.dispose();
    _frame.dispose();
    _pointer.dispose();
    _cursorImage.value?.dispose();
    _cursorImage.dispose();
    if (widget.fullScreen && isMobile) {
      unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    }
    super.dispose();
  }

  /// Triggers a cursor/overlay redraw for parts of this state in extensions.
  void _update(VoidCallback change) {
    change();
    if (!mounted) return;
    ref.read(_viewerUiProvider(_uiKey).notifier).bumpCursor();
  }

  void _onFocusChanged() {
    if (!_keyboardFocus.hasFocus) _input?.releaseAll();
  }

  KeyEventResult _onKeyEvent(FocusNode _, KeyEvent event) {
    final session = ref
        .read(remoteDesktopSessionsProvider)
        .byId(widget.sessionId);
    if (session == null || session.viewOnly) return KeyEventResult.ignored;
    _ensureInput(session);
    return _input!.handle(event)
        ? KeyEventResult.handled
        : KeyEventResult.ignored;
  }

  void _ensureInput(RemoteDesktopSessionView session) {
    if (_input?.protocol == session.profile.protocol) return;
    final notifier = ref.read(remoteDesktopSessionsProvider.notifier);
    _input = RemoteDesktopInputController(
      protocol: session.profile.protocol,
      sendKey: (code, down, extended) =>
          notifier.sendKey(session.id, code, down, extended: extended),
      sendText: (text) => notifier.sendUnicodeText(session.id, text),
      releaseRemoteKeys: () => notifier.releaseAllKeys(session.id),
    );
  }

  @override
  Widget build(BuildContext context) {
    final uiState = ref.watch(_viewerUiProvider(_uiKey));
    final uiNotifier = ref.read(_viewerUiProvider(_uiKey).notifier);
    // A reconnect opens a new native session, and its frames count from 1
    // again. The decoder keeps the highest sequence it has drawn and drops
    // anything not newer, so the first frames of the new session all looked
    // stale: the picture stayed on the one the old connection left, and the
    // toolbar said connected while nothing moved — for as many frames as the
    // old session had drawn, which on a still desktop is never.
    ref.listen<RemoteDesktopSessionView?>(
      remoteDesktopSessionsProvider.select(
        (state) => state.byId(widget.sessionId),
      ),
      (prev, next) {
        if (next == null) return;
        final settling =
            next.connectionState == ffi.RemoteDesktopConnectionState.connecting ||
            next.connectionState ==
                ffi.RemoteDesktopConnectionState.reconnecting;
        if (settling && prev?.connectionState != next.connectionState) {
          _frame.reset();
        }
        _syncCursor(next);
        final pixels = next.frameBgra;
        if (!settling && pixels != null && next.width > 0 && next.height > 0) {
          _frame.submit(
            pixels: pixels,
            width: next.width,
            height: next.height,
            sequence: next.frameSequence,
          );
        }
      },
    );
    // Watch only low-frequency session metadata so 30–60 FPS video frames and
    // server cursor moves do not rebuild the entire viewer, toolbar, and keybar.
    final present = ref.watch(
      remoteDesktopSessionsProvider.select((state) {
        final s = state.byId(widget.sessionId);
        if (s == null) return null;
        return (
          s.profile,
          s.connectionState,
          s.reconnectAttempt,
          s.width,
          s.height,
          s.error,
          s.hint,
          s.endReason,
          s.failure,
          s.certificate,
          s.visible,
          s.viewOnly,
          s.cursor.visible,
          s.cursor.useDefault,
          s.cursor.hotspotX,
          s.cursor.hotspotY,
        );
      }),
    );
    if (present == null) return const SizedBox.shrink();
    final session = ref.read(remoteDesktopSessionsProvider).byId(widget.sessionId);
    if (session == null) return const SizedBox.shrink();
    _ensureInput(session);
    _syncCursor(session);
    _scheduleGuide(session);
    final pixels = session.frameBgra;
    final settling =
        session.connectionState == ffi.RemoteDesktopConnectionState.connecting ||
        session.connectionState == ffi.RemoteDesktopConnectionState.reconnecting;
    if (!settling && pixels != null && session.width > 0 && session.height > 0) {
      _frame.submit(
        pixels: pixels,
        width: session.width,
        height: session.height,
        sequence: session.frameSequence,
      );
    }
    final notifier = ref.read(remoteDesktopSessionsProvider.notifier);
    final connected =
        session.connectionState == ffi.RemoteDesktopConnectionState.connected;
    final toolbar = RemoteDesktopViewerToolbar(
      session: session,
      fullScreen: widget.fullScreen,
      showName: widget.showName,
      switcher: widget.switcher,
      scaleMode: uiState.scaleMode,
      customScale: uiState.customScale,
      touchMode: uiState.touchMode,
      viewOnlyKey: _viewOnlyKey,
      keyboardKey: _keyboardKey,
      moreKey: _moreKey,
      keybarOpen: uiState.keybarOpen,
      onToggleKeybar: uiNotifier.toggleKeybar,
      onCollapseHud: widget.fullScreen
          ? () => uiNotifier.setHudHidden(true)
          : null,
      onToggleViewOnly: () => _setViewOnly(session, !session.viewOnly),
      onShowKeyboard: _showKeyboard,
      onSetScaleMode: uiNotifier.setScaleMode,
      onSetCustomScale: uiNotifier.setCustomScale,
      onToggleFullScreen: _toggleFullScreen,
      onSendClipboard: () =>
          sendRemoteDesktopClipboard(context, notifier, session),
      onSendCtrlAltDelete: () =>
          sendRemoteDesktopCtrlAltDelete(notifier, session),
      onToggleTouchMode: uiNotifier.toggleTouchMode,
      onReconnect: () => notifier.reconnect(session.id),
      onCloseSession: () => _closeSession(session),
    );
    final canvas = Stack(
      children: [
        Positioned.fill(
          child: RemoteDesktopViewerCanvas(
            session: session,
            frame: _frame,
            scaleMode: uiState.scaleMode,
            customScale: uiState.customScale,
            pan: uiState.pan,
            keyboardFocus: _keyboardFocus,
            canvasKey: _canvasKey,
            pointer: _pointer,
            pointerOr: _pointerOr,
            failureText: session.certificate == null
                ? session.failure?.text
                : null,
            onPlacePointer: _placePointer,
            onPointerDown: (e, t) => _pointerDown(e, t, session),
            onPointerMove: (e, t) => _pointerMove(e, t, session),
            onPointerUp: (e, t) => _pointerUp(e, t, session),
            onPointerHover: (e, t) => _pointerHover(e, t, session),
            onPointerCancel: (e) => _pointerCancel(e, session),
            onPointerSignal: (e, t) => _pointerSignal(e, t, session),
            onCustomScaleChanged: uiNotifier.setCustomScale,
            onTwoFingerScroll: (transform, delta) {
              final point = _pointerOr(transform);
              if (point != null) {
                sendRemoteDesktopWheel(notifier, session.id, point, delta);
              }
            },
            onResize: (w, h, scale, physW, physH) => notifier.resize(
              session.id,
              w,
              h,
              scaleFactor: scale,
              physicalWidthMm: physW,
              physicalHeightMm: physH,
            ),
            onReconnect: () => unawaited(notifier.reconnect(session.id)),
            cursorBuilder: (transform) => _drawsCursor
                ? CustomPaint(
                    key: RemoteDesktopViewer.cursorKey,
                    painter: _CursorPainter(
                      pointer: _pointer,
                      transform: transform,
                      cursor: session.cursor,
                      imageNotifier: _cursorImage,
                    ),
                  )
                : null,
          ),
        ),
        if (session.viewOnly)
          Positioned(
            left: 11,
            bottom: 11,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: Theme.of(
                      context,
                    ).colorScheme.primary.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.lock,
                      size: 13,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      context.l10n.remoteDesktopViewOnly,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (widget.fullScreen && !uiState.hudHidden)
          Positioned(
            top: 9,
            left: 13,
            right: 13,
            child: RepaintBoundary(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(
                    color: Theme.of(
                      context,
                    ).colorScheme.outlineVariant.withValues(alpha: 0.55),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.34),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(13),
                  child: toolbar,
                ),
              ),
            ),
          ),
        if (widget.fullScreen && uiState.hudHidden)
          Positioned(
            top: 9,
            left: 0,
            right: 0,
            child: Center(
              child: RemoteDesktopFullscreenHudPill(
                key: const ValueKey('rd:hud:pill'),
                name: session.profile.name,
                connectionState: session.connectionState,
                onExpand: () => uiNotifier.setHudHidden(false),
              ),
            ),
          ),
      ],
    );
    final keyboardOpen = uiState.keyboardOpen;
    final keybarScopeKey = (_uiKey, session.id);
    // Material rather than a bare colour: the hidden IME field below needs
    // one, and a host page is not obliged to provide it.
    return Material(
      color: Colors.black,
      child: Column(
        children: [
          if (!widget.fullScreen) toolbar,
          Expanded(child: canvas),
          if ((uiState.keybarOpen || keyboardOpen) && !session.viewOnly)
            RemoteDesktopKeybar(
              scopeKey: keybarScopeKey,
              protocol: session.profile.protocol,
              enabled: connected && !session.viewOnly,
              onSendKey: (code, down, {extended = false}) =>
                  notifier.sendKey(session.id, code, down, extended: extended),
              onSendCtrlAltDelete: () =>
                  sendRemoteDesktopCtrlAltDelete(notifier, session),
              onMouseClick: (buttons) =>
                  _clickAtCurrentPointer(session, buttons),
              onDismissKeyboard: keyboardOpen ? _hideKeyboard : null,
            ),
          RemoteDesktopImeField(
            focusNode: _imeFocus,
            controller: _imeController,
            viewOnly: session.viewOnly,
            onText: (text) => _sendImeText(session, keybarScopeKey, text),
          ),
        ],
      ),
    );
  }

  /// Turning input off lets go of everything held first: the desktop is not
  /// sent anything once it is off, so a button down then stayed down there.
  void _setViewOnly(RemoteDesktopSessionView session, bool viewOnly) {
    if (viewOnly) {
      _input?.releaseAll();
      _resetTouchpad();
      _endLongPress();
      _directPointer = null;
      final point = _pointer.value;
      if (_buttons != 0 && point != null) {
        _buttons = 0;
        _sendPointer(session, point);
      }
    }
    ref
        .read(remoteDesktopSessionsProvider.notifier)
        .setViewOnly(session.id, viewOnly);
  }

  void _showKeyboard() {
    _imeFocus.requestFocus();
    SystemChannels.textInput.invokeMethod<void>('TextInput.show');
  }

  void _hideKeyboard() {
    _imeFocus.unfocus();
    _keyboardFocus.requestFocus();
    SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
  }

  void _clickAtCurrentPointer(RemoteDesktopSessionView session, int buttons) {
    if (session.viewOnly) return;
    final point =
        _pointer.value ??
        (session.width > 0 && session.height > 0
            ? Offset(session.width / 2, session.height / 2)
            : null);
    if (point == null) return;
    _click(session, point, buttons);
  }

  void _sendImeText(
    RemoteDesktopSessionView session,
    Object keybarScopeKey,
    String text,
  ) {
    final notifier = ref.read(remoteDesktopSessionsProvider.notifier);
    final activeMods = ref.read(remoteDesktopKeybarModsProvider(keybarScopeKey));
    if (activeMods.isNotEmpty && text.length == 1) {
      final key = remoteDesktopKeyForChar(text, session.profile.protocol);
      if (key != null) {
        sendRemoteDesktopKeyChord(
          activeMods: activeMods,
          protocol: session.profile.protocol,
          key: key,
          onSendKey: (code, down, {extended = false}) =>
              notifier.sendKey(session.id, code, down, extended: extended),
        );
        ref.read(remoteDesktopKeybarModsProvider(keybarScopeKey).notifier).clear();
        return;
      }
    }
    if (activeMods.isNotEmpty) {
      ref.read(remoteDesktopKeybarModsProvider(keybarScopeKey).notifier).clear();
    }
    notifier.sendUnicodeText(session.id, text);
  }

  Future<void> _closeSession(RemoteDesktopSessionView session) async {
    final notifier = ref.read(remoteDesktopSessionsProvider.notifier);
    if (widget.fullScreen && mounted) Navigator.of(context).pop();
    await notifier.close(session.id);
  }

  Future<void> _toggleFullScreen() => toggleRemoteDesktopFullScreen(
    context,
    fullScreen: widget.fullScreen,
    pageBuilder: (_) => Scaffold(
      body: SafeArea(
        child: RemoteDesktopViewer(
          sessionId: widget.sessionId,
          fullScreen: true,
        ),
      ),
    ),
  );

  bool get _touchScreen =>
      RemoteDesktopViewer.debugTouchScreenOverride ?? isMobile;

  /// Whether [event] moves the pointer the way a laptop's touchpad does,
  /// rather than pressing where it lands. See [_TouchpadX].
  bool _touchpad(PointerEvent event) =>
      _touchScreen &&
      event.kind == ui.PointerDeviceKind.touch &&
      ref.read(_viewerUiProvider(_uiKey)).touchMode ==
          RemoteDesktopTouchMode.trackpad;

  // Two kinds of input, and nothing shared between them but the pointer they
  // move. A touchpad has to guess — whether a tap is a click, whether the
  // next touch is a drag — and waits to find out; a mouse, a pen or a direct
  // finger says what its buttons are doing, and is forwarded as it says it.

  void _pointerDown(
    PointerDownEvent event,
    RemoteDesktopViewportTransform transform,
    RemoteDesktopSessionView session,
  ) {
    _keyboardFocus.requestFocus();
    _noteInputKind(event.kind);
    if (session.viewOnly) return;
    if (_touchpad(event)) return _touchpadDown(event, transform, session);
    _flushPendingClick(session);
    // One finger at a time. The others are a pinch or a scroll, which the
    // gesture detector underneath handles.
    if (event.kind == ui.PointerDeviceKind.touch) {
      if (_directPointer != null) {
        // A pinch or a scroll, which no long press is part of.
        _stopLongPressWait();
        return;
      }
      _directPointer = event.pointer;
    }
    final point = transform.toRemote(event.localPosition);
    if (point == null) return;
    _buttons = remoteDesktopButtonMask(event.buttons);
    _sendPointer(session, point);
    if (event.kind == ui.PointerDeviceKind.touch) {
      // The left button is down already, as a finger on the picture is a
      // mouse there: let go of it first, then the right click — Windows'
      // own press and hold selects the same way before its menu opens.
      _armLongPress(event.localPosition, () {
        _buttons = 0;
        _sendPointer(session, point);
        _click(session, point, 4);
      });
    }
  }

  void _pointerMove(
    PointerMoveEvent event,
    RemoteDesktopViewportTransform transform,
    RemoteDesktopSessionView session,
  ) {
    if (session.viewOnly) return;
    if (_touchpad(event)) return _touchpadMove(event, transform, session);
    if (!_isDirectPointer(event)) return;
    _moveLongPress(event.localPosition);
    if (_longPressed) return;
    // Clamped while something is held on the desktop, so a drag that leaves
    // the picture stays pressed at its edge rather than going silent. Only
    // when the desktop was told of the press ([_buttons], the last state
    // sent): a press that landed outside the picture was never sent, and
    // clamping it would press the edge for it.
    final buttons = remoteDesktopButtonMask(event.buttons);
    final point = transform.toRemote(
      event.localPosition,
      clamp: buttons != 0 && _buttons != 0,
    );
    if (point == null) return;
    _buttons = buttons;
    _sendPointer(session, point);
  }

  /// A mouse moving with no button down. Without this the remote pointer
  /// only followed the mouse while a button was held, so nothing on the
  /// desktop knew where it was until something was clicked.
  void _pointerHover(
    PointerHoverEvent event,
    RemoteDesktopViewportTransform transform,
    RemoteDesktopSessionView session,
  ) {
    _noteInputKind(event.kind);
    if (session.viewOnly) return;
    final point = transform.toRemote(event.localPosition);
    if (point == null) return;
    _buttons = 0;
    _sendPointer(session, point);
  }

  /// A button let go is sent as let go. This used to send a whole click on
  /// the way up — press again, then release — which for a mouse repeated a
  /// press the desktop had already had.
  void _pointerUp(
    PointerUpEvent event,
    RemoteDesktopViewportTransform transform,
    RemoteDesktopSessionView session,
  ) {
    if (_touchpad(event)) return _touchpadUp(event, transform, session);
    if (!_isDirectPointer(event)) return;
    _directPointer = null;
    if (_endLongPress()) return;
    if (session.viewOnly) return;
    // Clamped: a release outside the picture is still the release.
    final point = transform.toRemote(event.localPosition, clamp: true);
    if (point == null) return;
    _buttons = remoteDesktopButtonMask(event.buttons);
    _sendPointer(session, point);
  }

  /// Whether [event] is the finger the direct path follows. Anything that is
  /// not a finger always is.
  bool _isDirectPointer(PointerEvent event) =>
      event.kind != ui.PointerDeviceKind.touch ||
      event.pointer == _directPointer;

  /// Lets go of anything held, where the pointer already is.
  ///
  /// It sent the touchpad's position in *viewport* coordinates as if they
  /// were desktop pixels, which put the release somewhere else entirely.
  void _pointerCancel(
    PointerCancelEvent event,
    RemoteDesktopSessionView session,
  ) {
    // A finger the direct path was ignoring holds nothing. Cancelling it
    // released the finger that did, mid-drag, and stopped following it.
    if (!_touchpad(event) && !_isDirectPointer(event)) return;
    _resetTouchpad();
    _endLongPress();
    _directPointer = null;
    _buttons = 0;
    final point = _pointer.value;
    if (point != null) _sendPointer(session, point);
  }

  void _pointerSignal(
    PointerSignalEvent event,
    RemoteDesktopViewportTransform transform,
    RemoteDesktopSessionView session,
  ) {
    if (event is! PointerScrollEvent || session.viewOnly) return;
    final point = transform.toRemote(event.localPosition);
    if (point == null) return;
    sendRemoteDesktopWheel(
      ref.read(remoteDesktopSessionsProvider.notifier),
      session.id,
      point,
      event.scrollDelta,
    );
  }

  void _sendPointer(RemoteDesktopSessionView session, Offset point) {
    _pointer.value = point;
    ref
        .read(remoteDesktopSessionsProvider.notifier)
        .sendPointer(
          session.id,
          point.dx.round(),
          point.dy.round(),
          _buttons,
        );
  }
}
