import 'dart:async';
import 'dart:math' as math;

import 'package:fl_lib/fl_lib.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:window_manager/window_manager.dart';

/// Owns full-screen mode state for the Server tab: desktop window full-screen
/// listener, OLED burn-in shift timer, and the landscape single-server pager.
final class FullScreenController {
  FullScreenController({
    required this.isMounted,
    required this.onChanged,
    required this.onPublish,
  });

  /// How far burn-in protection moves full screen's content, each way.
  static const double burnInShift = 7.0;

  final bool Function() isMounted;
  final VoidCallback onChanged;
  final void Function(bool on) onPublish;

  final offset = ValueNotifier(Offset.zero);

  /// Full screen asked for by the bar's button rather than turning the device.
  final manual = ValueNotifier(false);

  /// Whether full screen's controls are showing.
  final barVisible = ValueNotifier(false);

  /// Full screen's key bindings, focused on entering it.
  final focusNode = FocusNode(debugLabel: 'server full screen');

  /// Whether full screen shows every server, or null for the viewport default.
  bool? showAll;

  /// The server currently shown in single-server full-screen mode.
  String? seenId;

  PageController? _pageController;
  Window? _window;
  ListenerId? _windowListenerId;
  bool _windowWasFull = false;
  bool _published = false;
  bool _inactive = false;
  Timer? _jitterTimer;

  void init() {
    Stores.setting.fullScreenJitter.listenable().addListener(_onBurnInChanged);
    _ensureWindow();
    _startJitterTimer();
  }

  void onDependenciesChanged() {
    _updateOffset();
  }

  void deactivate() {
    _inactive = true;
    _jitterTimer?.cancel();
    _jitterTimer = null;
  }

  void activate() {
    _inactive = false;
    _startJitterTimer();
  }

  bool showsAllFor(BuildContext context) =>
      showAll ?? MediaQuery.sizeOf(context).shortestSide >= 600;

  /// Notifies listeners when full-screen state changes, applied post-frame.
  void publish(bool on) {
    if (_published == on) return;
    _published = on;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!isMounted()) return;
      if (on) barVisible.value = false;
      onPublish(on);
    });
  }

  void enter() {
    manual.value = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (isMounted()) focusNode.requestFocus();
    });
    if (!isDesktop) return;
    try {
      final window = _ensureWindow();
      if (window != null) {
        _windowWasFull = window.isFullScreen;
        if (!_windowWasFull) window.isFullScreen = true;
      }
    } catch (e, s) {
      Loggers.app.warning('Window full screen', e, s);
    }
  }

  /// Leaves full screen; [window] is false when the window has already left.
  void exit({bool window = true}) {
    if (!manual.value) return;
    manual.value = false;
    if (!isDesktop || !window || _windowWasFull) return;
    try {
      _ensureWindow()?.isFullScreen = false;
    } catch (e, s) {
      Loggers.app.warning('Window full screen', e, s);
    }
  }

  /// Switches to one server at a time, starting at [id] or the last shown one.
  void showOne(String? id) {
    if (id != null) seenId = id;
    _dropPageController();
    showAll = false;
    onChanged();
  }

  void showAllServers() {
    showAll = true;
    onChanged();
  }

  void jumpToId(List<String> order, String id) {
    final idx = order.indexOf(id);
    final ctrl = _pageController;
    if (idx < 0 || ctrl == null || !ctrl.hasClients) return;
    ctrl.jumpToPage(idx);
  }

  void clearPager() {
    seenId = null;
    _dropPageController();
  }

  void _dropPageController() {
    final controller = _pageController;
    _pageController = null;
    if (controller != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        controller.dispose();
      });
    }
  }

  /// Keeps the same server in view when [order] mutates (reorder/delete).
  void syncSelection(List<String> order) {
    final seen = seenId;
    if (seen != null && order.contains(seen)) {
      final targetIdx = order.indexOf(seen);
      final ctrl = _pageController;
      if (ctrl != null && ctrl.hasClients) {
        final current = ctrl.page?.round();
        if (current != null && current != targetIdx && current >= 0) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (isMounted() && _pageController == ctrl && ctrl.hasClients) {
              ctrl.jumpToPage(targetIdx);
            }
          });
        }
      }
    } else if (seen != null) {
      final ctrl = _pageController;
      final page = ctrl != null && ctrl.hasClients
          ? ctrl.page?.round()
          : ctrl?.initialPage;
      final index = (page ?? 0).clamp(0, order.length - 1).toInt();
      seenId = order[index];
      _dropPageController();
    } else {
      seenId = order.first;
    }
  }

  PageController pageControllerFor(List<String> order) {
    final seen = seenId;
    _pageController ??= PageController(
      initialPage: seen == null ? 0 : math.max(0, order.indexOf(seen)),
    );
    final itemCount = order.length;
    if (_pageController!.hasClients) {
      final page = _pageController!.page;
      if (page != null && page.round() >= itemCount) {
        final seenIdx = seen == null ? -1 : order.indexOf(seen);
        final target = seenIdx >= 0 ? seenIdx : itemCount - 1;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (isMounted() &&
              _pageController != null &&
              _pageController!.hasClients) {
            _pageController!.jumpToPage(target);
          }
        });
      }
    }
    return _pageController!;
  }

  void onPageChanged(int index, List<String> order) {
    if (index >= 0 && index < order.length) {
      seenId = order[index];
      onChanged();
    }
  }

  void _onBurnInChanged() {
    _jitterTimer?.cancel();
    _jitterTimer = null;
    if (!isMounted()) return;
    if (Stores.setting.fullScreenJitter.fetch()) {
      _updateOffset();
      if (!_inactive) _startJitterTimer();
    } else {
      offset.value = Offset.zero;
    }
    onChanged();
  }

  void _updateOffset() {
    if (!Stores.setting.fullScreenJitter.fetch()) return;
    final r = math.Random();
    double next() => (r.nextDouble() * 2 - 1) * burnInShift;
    offset.value = Offset(next(), next());
  }

  void _startJitterTimer() {
    if (!Stores.setting.fullScreenJitter.fetch()) return;
    _jitterTimer?.cancel();
    _jitterTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (isMounted()) {
        _updateOffset();
      } else {
        _jitterTimer?.cancel();
      }
    });
  }

  Window? _ensureWindow() {
    if (!isDesktop) return null;
    final existing = _window;
    if (existing != null) return existing;
    try {
      final window = WindowManager.instance.getCurrent();
      if (window == null) return null;
      _window = window;
      _windowListenerId = window.addListener(_onWindowEvent);
      return window;
    } catch (e, s) {
      Loggers.app.warning('Window listener', e, s);
      return null;
    }
  }

  void _detachWindow() {
    final listenerId = _windowListenerId;
    final window = _window;
    _windowListenerId = null;
    _window = null;
    if (listenerId != null && window != null) {
      window.removeListener(listenerId);
    }
  }

  void _onWindowEvent(WindowEvent event) {
    switch (event) {
      case WindowExitedFullScreenEvent():
        exit(window: false);
      case WindowClosedEvent():
        _detachWindow();
      default:
        break;
    }
  }

  void dispose() {
    _jitterTimer?.cancel();
    Stores.setting.fullScreenJitter.listenable().removeListener(
      _onBurnInChanged,
    );
    final window = _window;
    _detachWindow();
    if (manual.value && isDesktop && !_windowWasFull) {
      try {
        (window ?? WindowManager.instance.getCurrent())?.isFullScreen = false;
      } catch (e, s) {
        Loggers.app.warning('Window full screen', e, s);
      }
    }
    focusNode.dispose();
    manual.dispose();
    barVisible.dispose();
    offset.dispose();
    _pageController?.dispose();
  }
}
