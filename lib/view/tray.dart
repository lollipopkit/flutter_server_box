import 'dart:async';
import 'dart:io';

import 'package:fl_lib/fl_lib.dart' hide Provider;
import 'package:fl_lib/theme.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:server_box/data/model/app/tab.dart';
import 'package:server_box/data/model/app/tray.dart';
import 'package:server_box/data/provider/app/session_requests.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/selection.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/res/misc.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:window_manager/window_manager.dart';

/// The desktop status icon, and the window behaviour that makes it worth
/// having.
///
/// **What it is for.** A machine you are watching is a thing you glance at, and
/// a glance should not cost switching to an app and waiting for a window. The
/// menu says what each machine is doing — a chart and two lines where the
/// platform allows it — and clicking one opens the app on that server.
///
/// **Why there is no plugin behind it.** The one on pub sets a menu item's
/// title and nothing else: no image, no attributed title, no view. A row that
/// is a name, a sparkline and a line of readings is not reachable through it on
/// any platform. So each platform draws its own and this side only describes
/// what to draw — see [TrayModel], which crosses with the text already
/// formatted and the series already normalised. Nothing over there has to know
/// what a percentage is or how this app renders a byte count.
///
/// As a map rather than a JSON string, so each side reads it in its own types:
/// an `NSDictionary`, an `EncodableMap`, an `FlValue`. A string would mean a
/// JSON parser in Swift, in C++ and in C, for a payload the channel's own
/// codec already carries.
///
/// **What each platform can do**, because they differ and the difference is not
/// this app's choice:
/// - macOS puts an arbitrary `NSView` in a menu item, so it gets the layout.
/// - Windows owner-draws its menu, so it gets the same.
/// - Linux reaches its panel through libayatana-appindicator, whose menu is
///   serialised over the dbusmenu protocol. A widget cannot cross D-Bus. A
///   label and one image per item can, so a row there is one line — the same
///   line the compact layout draws everywhere else.
///
/// Nothing here polls. The rows come from the providers that were already
/// refreshing on the app's own cycle, so the menu costs one rebuild per change
/// and nothing at all while nothing changes.
class TrayService with WidgetsBindingObserver {
  TrayService(this._ref);

  final Ref _ref;

  static const _channel = MethodChannel('${Miscs.pkgName}/tray');

  /// Per-server subscriptions, keyed by id. Kept so a server added or removed
  /// while the app runs is picked up: which `serverProvider` instances exist is
  /// not knowable up front.
  final _watched = <String, ProviderSubscription<ServerState>>{};

  ProviderSubscription<ServersState>? _watchedAll;
  ValueListenable<String>? _localeListenable;
  ValueListenable<int>? _themeModeListenable;
  ValueListenable<bool>? _keepRunningListenable;
  Window? _window;
  ListenerId? _windowListenerId;
  var _quitting = false;

  /// What was last pushed, so an unchanged model is not pushed again.
  ///
  /// A menu is replaced whole on all three platforms — none of them offers
  /// editing one item — so a push while the menu is open closes it. At the
  /// refresh rate that would make the menu unusable.
  TrayModel? _shown;

  Timer? _debounce;
  var _disposed = false;

  void init() {
    if (!isDesktop) return;
    _channel.setMethodCallHandler(_onNative);
    _syncKeepRunning();
    _ensureWindow();
    WidgetsBinding.instance.addObserver(this);
    _localeListenable = Stores.setting.locale.listenable()
      ..addListener(_onLocaleChanged);
    _themeModeListenable = Stores.setting.themeMode.listenable()
      ..addListener(_onThemeChanged);
    _keepRunningListenable = Stores.setting.trayKeepRunning.listenable()
      ..addListener(_syncKeepRunning);
    RNodes.app.addListener(_onThemeChanged);
    ThemePackages.preview.addListener(_onThemeChanged);

    _watchedAll = _ref.listen<ServersState>(
      serversProvider,
      (_, next) => _resubscribe(next),
      fireImmediately: true,
    );
  }

  void dispose() {
    _disposed = true;
    _debounce?.cancel();
    _detachWindow();
    WidgetsBinding.instance.removeObserver(this);
    _localeListenable?.removeListener(_onLocaleChanged);
    _themeModeListenable?.removeListener(_onThemeChanged);
    _keepRunningListenable?.removeListener(_syncKeepRunning);
    RNodes.app.removeListener(_onThemeChanged);
    ThemePackages.preview.removeListener(_onThemeChanged);
    for (final sub in _watched.values) {
      sub.close();
    }
    _watched.clear();
    _watchedAll?.close();
    if (isDesktop) unawaited(_invoke('destroy'));
  }

  Window? _ensureWindow() {
    final existing = _window;
    if (existing != null) return existing;
    try {
      final window = WindowManager.instance.getCurrent();
      if (window == null) return null;
      _window = window;
      _windowListenerId = window.addListener(_onWindowEvent);
      return window;
    } catch (e, s) {
      Loggers.app.warning('Tray: attaching to window', e, s);
      return null;
    }
  }

  void _detachWindow() {
    final id = _windowListenerId;
    final window = _window;
    _windowListenerId = null;
    _window = null;
    if (id != null && window != null) {
      window.removeListener(id);
    }
  }

  /// Re-reads the settings and pushes what they changed.
  ///
  /// Called by the switches themselves. The layout is part of the payload, so
  /// changing one is a push like any other — except that the model has to be
  /// forgotten first, since the rows may be identical and only the shape
  /// different.
  void applySetting() {
    _syncKeepRunning();
    _ensureWindow();
    _shown = null;
    _schedule();
  }

  void _syncKeepRunning() {
    if (!isMacOS) return;
    unawaited(_invoke('setKeepRunning', Stores.setting.trayKeepRunning.fetch()));
  }

  void _resubscribe(ServersState state) {
    final ids = state.serverOrder.toSet();
    for (final id in _watched.keys.toList()) {
      if (ids.contains(id)) continue;
      _watched.remove(id)?.close();
    }
    for (final id in ids) {
      if (_watched.containsKey(id)) continue;
      _watched[id] = _ref.listen<ServerState>(
        serverProvider(id),
        (_, _) => _schedule(),
      );
    }
    _schedule();
  }

  /// Coalesced, because a refresh cycle finishing lands as one change per
  /// server within a few milliseconds of itself — and each would otherwise
  /// rebuild the whole menu.
  void _schedule() {
    if (_disposed) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), _sync);
  }

  void _onLocaleChanged() {
    _shown = null;
    _schedule();
  }

  void _onThemeChanged() => _schedule();

  @override
  void didChangeLocales(List<Locale>? locales) => _onLocaleChanged();

  /// What the settings say the menu should look like.
  TrayConfig get config {
    final metrics = <TrayMetric>[];
    for (final name in Stores.setting.trayMetrics.fetch()) {
      final metric = TrayMetric.byName(name);
      if (metric != null) metrics.add(metric);
    }
    final chart = TrayMetric.byName(Stores.setting.trayChart.fetch());
    return TrayConfig(
      metrics: metrics,
      // A metric a chart can say nothing about is not one to draw — see
      // [TrayMetric.chartable]. Reachable by picking a chart metric and then
      // removing it from the readings, which is where the two settings meet.
      chart: chart != null && chart.chartable ? chart : null,
      compact: Stores.setting.trayCompact.fetch(),
    );
  }

  Future<void> _sync() async {
    if (_disposed || !isDesktop) return;

    final settings = config;
    final state = _ref.read(serversProvider);
    final lines = <TrayLine>[];
    for (final id in state.serverOrder) {
      final spi = state.servers[id];
      if (spi == null) continue;
      final server = _ref.read(serverProvider(id));
      final up = trayStateOf(server.conn) == TrayLineState.ok;
      lines.add(
        TrayLine(
          id: id,
          name: spi.name,
          state: trayStateOf(server.conn),
          // Only for a machine that answered. A row for one that is down says
          // so in its dot, and readings left over from before it went down
          // would be the wrong kind of reassuring.
          readings: up
              ? trayReadings(status: server.status, metrics: settings.metrics)
              : const [],
          chart: up && settings.drawsChart
              ? trayChart(status: server.status, metric: settings.chart)
              : const [],
        ),
      );
    }

    final model = TrayModel(
      lines: lines,
      config: settings,
      themeMode: ThemePackages.effectiveMode,
      labels: TrayMenuLabels(
        open: '${libL10n.open} ServerBox',
        servers: libL10n.servers,
        empty: libL10n.empty,
        settings: libL10n.setting,
        quit: libL10n.exit,
      ),
    );
    if (model == _shown) return;
    _shown = model;
    await _invoke('update', model.toJson());
  }

  Future<void> _invoke(String method, [Object? arg]) async {
    try {
      await _channel.invokeMethod(method, arg);
    } on MissingPluginException {
      // A desktop runner with no tray of its own. Nothing to report: the app
      // is not the tray.
    } catch (e, s) {
      Loggers.app.warning('Tray: $method', e, s);
    }
  }

  // ----------------------------------------------------------------- events

  Future<Object?> _onNative(MethodCall call) async {
    switch (call.method) {
      case 'open':
        _showWindow();
      case 'settings':
        _openSettings();
      case 'quit':
        // Past the keep-running interception, which is the point of the item:
        // the window hides on close while the app is meant to stay resident,
        // and this is the way out that leaves.
        await _quitWindow();
      case 'server':
        final id = call.arguments;
        if (id is String) _openServer(id);
    }
    return null;
  }

  Future<void> _quitWindow() async {
    _quitting = true;
    if (isMacOS) {
      try {
        await _channel.invokeMethod('quit');
        return;
      } catch (e, s) {
        Loggers.app.warning('Tray: terminating app', e, s);
      }
    }
    try {
      final window = _ensureWindow();
      if (window != null && window.close()) return;
    } catch (e, s) {
      Loggers.app.warning('Tray: closing the window', e, s);
    }
    _quitting = false;
    exit(0);
  }

  void _showWindow() {
    try {
      final window = _ensureWindow();
      if (window == null) return;
      window.isVisibleInTaskbar = true;
      window.show();
      window.focus();
    } catch (e, s) {
      Loggers.app.warning('Tray: showing the window', e, s);
    }
  }

  /// The settings, where the home page shows them: beside the rail on a wide
  /// window, as a page on a narrow one.
  void _openSettings() {
    _showWindow();
    _ref.read(settingsRequestProvider.notifier).go();
  }

  /// Brings the window forward on that server.
  ///
  /// The window first: selecting a server rebuilds a page nobody can see yet,
  /// and the other order showed the previous selection for a frame.
  void _openServer(String id) {
    _showWindow();
    if (_ref.read(serversProvider).servers[id] == null) return;
    _ref.read(homeTabRequestProvider.notifier).go(AppTab.server);
    _ref.read(serverSelectionProvider.notifier).select(id);
  }

  /// Closing the window hides it instead, while the app is meant to stay.
  ///
  /// Cancelling the close request keeps the window alive, and hiding keeps the
  /// engine — and so the polling behind the menu — running.
  void _onWindowEvent(WindowEvent event) {
    switch (event) {
      case WindowCloseRequestedEvent(:final request):
        if (_quitting || !Stores.setting.trayKeepRunning.fetch()) return;
        request.cancel();
        _window?.hide();
      case WindowClosedEvent():
        _detachWindow();
      default:
        break;
    }
  }
}

/// Alive for as long as the app is.
///
/// Watched once, from the root — a `Provider` is lazy, and a tray that only
/// existed while some page happened to be built would come and go with
/// navigation.
final trayServiceProvider = Provider<TrayService>((ref) {
  final service = TrayService(ref);
  ref.onDispose(service.dispose);
  service.init();
  return service;
});
