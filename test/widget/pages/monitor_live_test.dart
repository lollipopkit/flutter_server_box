import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/server/monitor/monitor_capabilities.dart';
import 'package:server_box/data/model/server/monitor/monitor_overview.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/provider/server/monitor_overview.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/monitor/common.dart';
import 'package:server_box/view/page/monitor/live.dart';

import '../../helpers/spi_fixture.dart';

class _FakeMonitorOverviewNotifier extends MonitorOverviewNotifier {
  _FakeMonitorOverviewNotifier({required this.onLive});

  Future<MonitorLive> Function() onLive;
  int liveCalls = 0;
  final List<String> endedSessions = [];
  final List<String> endedConnections = [];
  final List<String> revokedTokens = [];
  final List<int> forgottenDevices = [];
  Object? actionError;

  @override
  MonitorOverviewState build(String serverId) =>
      const MonitorOverviewState(features: {MonitorFeature.live});

  @override
  Future<MonitorLive> live() {
    liveCalls++;
    return onLive();
  }

  @override
  Future<void> endSession(String id) async {
    endedSessions.add(id);
    if (actionError != null) throw actionError!;
  }

  @override
  Future<void> endConnection(String id) async {
    endedConnections.add(id);
    if (actionError != null) throw actionError!;
  }

  @override
  Future<void> revokeWatchToken(String clientId) async {
    revokedTokens.add(clientId);
    if (actionError != null) throw actionError!;
  }

  @override
  Future<void> forgetDevice(int id) async {
    forgottenDevices.add(id);
    if (actionError != null) throw actionError!;
  }
}

MonitorBar _testBar() => (actions, {search, searchHint}) => MonitorPaneHeader(
  title: 'Live',
  subtitle: '',
  actions: actions,
  search: search,
  searchHint: searchHint,
);

void main() {
  Future<void> pumpView(
    WidgetTester tester, {
    required Spi spi,
    required _FakeMonitorOverviewNotifier notifier,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          monitorOverviewProvider(spi.id).overrideWith(() => notifier),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: app_locale.appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              return MonitorLiveView(spi: spi, bar: _testBar());
            },
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('shows loading indicator while live() is pending', (tester) async {
    final completer = Completer<MonitorLive>();
    final spi = spiFixture(id: 's1', name: 'Alpha', ip: '10.0.0.1');
    final notifier = _FakeMonitorOverviewNotifier(onLive: () => completer.future);

    await pumpView(tester, spi: spi, notifier: notifier);

    expect(find.byType(CircularProgressIndicator), findsAtLeastNWidgets(1));

    completer.complete(const MonitorLive());
    await tester.pump();
    await tester.pump();
    expect(find.text(app_locale.l10n.monitorLiveNoSessions), findsOneWidget);
  });

  testWidgets('shows error EmptyPane when live() fails', (tester) async {
    final spi = spiFixture(id: 's1', name: 'Alpha', ip: '10.0.0.1');
    final notifier = _FakeMonitorOverviewNotifier(
      onLive: () => Future<MonitorLive>.error('connection refused'),
    );

    await pumpView(tester, spi: spi, notifier: notifier);
    await tester.pump();

    expect(find.byIcon(Icons.error_outline), findsOneWidget);
    expect(find.text('${libL10n.fail}: connection refused'), findsOneWidget);
  });

  testWidgets('shows all 4 empty groups when live lists are empty', (tester) async {
    tester.view.physicalSize = const Size(900, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final spi = spiFixture(id: 's1', name: 'Alpha', ip: '10.0.0.1');
    final notifier = _FakeMonitorOverviewNotifier(
      onLive: () async => const MonitorLive(),
    );

    await pumpView(tester, spi: spi, notifier: notifier);
    await tester.pump();

    expect(find.text(app_locale.l10n.monitorLiveSessions.toUpperCase()), findsOneWidget);
    expect(find.text(app_locale.l10n.monitorLiveNoSessions), findsOneWidget);
    expect(find.text(app_locale.l10n.monitorLiveConnections.toUpperCase()), findsOneWidget);
    expect(find.text(app_locale.l10n.monitorLiveNoConnections), findsOneWidget);
    expect(find.text(app_locale.l10n.monitorLiveWatchTokens.toUpperCase()), findsOneWidget);
    expect(find.text(app_locale.l10n.monitorLiveNoTokens), findsOneWidget);
    expect(find.text(app_locale.l10n.monitorLiveDevices.toUpperCase()), findsOneWidget);
    expect(find.text(app_locale.l10n.monitorLiveNoDevices), findsOneWidget);
  });

  testWidgets('renders sessions, connections, tokens, and devices with proper icons and labels', (tester) async {
    tester.view.physicalSize = const Size(900, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final spi = spiFixture(id: 's1', name: 'Alpha', ip: '10.0.0.1');
    final now = DateTime.now();
    final live = MonitorLive(
      sessions: [
        MonitorLiveSession(
          id: 'sess-1',
          what: 'shell',
          attached: true,
          user: 'root',
          remoteIp: '10.0.0.2',
          openedAt: now.subtract(const Duration(minutes: 2)),
        ),
        const MonitorLiveSession(
          id: 'sess-2',
          what: 'tmux main',
          attached: false,
        ),
      ],
      connections: const [
        MonitorLiveConnection(id: 'c1', kind: 'stream', target: '127.0.0.1:8080'),
        MonitorLiveConnection(id: 'c2', kind: 'listen', target: '0.0.0.0:9000'),
        MonitorLiveConnection(id: 'c3', kind: 'virt_console', target: 'vm-101'),
        MonitorLiveConnection(id: 'c4', kind: 'rdp', target: '10.0.0.5:3389'),
        MonitorLiveConnection(id: 'c5', kind: 'custom_kind', target: 'custom-target'),
      ],
      watchTokens: [
        MonitorWatchTokenInfo(clientId: 'widget:home', expiresAt: DateTime(2027, 5, 1)),
        const MonitorWatchTokenInfo(clientId: 'watch:apple'),
      ],
      devices: const [
        MonitorLoginDevice(id: 1, label: 'iPhone 16 Pro', lastIp: '10.0.0.9'),
        MonitorLoginDevice(id: 2, label: 'Mozilla/5.0 Chrome', lastIp: '10.0.0.10'),
        MonitorLoginDevice(id: 3, label: 'MacBook Pro'),
        MonitorLoginDevice(id: 4, label: ''),
      ],
    );
    final notifier = _FakeMonitorOverviewNotifier(onLive: () async => live);

    await pumpView(tester, spi: spi, notifier: notifier);
    await tester.pump();

    // Sessions
    expect(find.byKey(const ValueKey('session/sess-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('session/sess-2')), findsOneWidget);
    expect(find.text('shell'), findsOneWidget);
    expect(find.text('tmux main'), findsOneWidget);

    // Connections
    expect(find.byIcon(Icons.swap_horiz), findsNWidgets(2)); // stream + custom_kind
    expect(find.byIcon(Icons.input), findsOneWidget); // listen
    expect(find.byIcon(Icons.view_in_ar_outlined), findsOneWidget); // virt_console
    expect(find.byIcon(Icons.desktop_windows_outlined), findsOneWidget); // rdp
    expect(find.text('127.0.0.1:8080'), findsOneWidget);
    expect(find.text('custom-target'), findsOneWidget);

    // Watch tokens
    expect(find.byIcon(Icons.widgets_outlined), findsOneWidget);
    expect(find.byIcon(Icons.watch_outlined), findsOneWidget);
    expect(find.text('widget:home'), findsOneWidget);
    expect(find.text('watch:apple'), findsOneWidget);

    // Devices
    expect(find.byIcon(Icons.smartphone), findsOneWidget);
    expect(find.byIcon(Icons.language), findsOneWidget);
    expect(find.byIcon(Icons.computer), findsNWidgets(2));
    expect(find.text('iPhone 16 Pro'), findsOneWidget);
    expect(find.text(libL10n.unknown), findsOneWidget);
  });

  testWidgets('confirming actions invokes notifier methods and reloads; cancel does not', (tester) async {
    tester.view.physicalSize = const Size(900, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final spi = spiFixture(id: 's1', name: 'Alpha', ip: '10.0.0.1');
    const live = MonitorLive(
      sessions: [MonitorLiveSession(id: 'sess-1', what: 'shell', attached: true)],
      connections: [MonitorLiveConnection(id: 'conn-1', kind: 'stream', target: '127.0.0.1:80')],
      watchTokens: [MonitorWatchTokenInfo(clientId: 'watch:1')],
      devices: [MonitorLoginDevice(id: 42, label: 'My Laptop')],
    );
    final notifier = _FakeMonitorOverviewNotifier(onLive: () async => live);

    await pumpView(tester, spi: spi, notifier: notifier);
    await tester.pump();
    expect(notifier.liveCalls, 1);

    // Cancel ending session -> no call
    await tester.tap(find.descendant(
      of: find.byKey(const ValueKey('session/sess-1')),
      matching: find.byIcon(Icons.close),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text(libL10n.cancel));
    await tester.pumpAndSettle();
    expect(notifier.endedSessions, isEmpty);
    expect(notifier.liveCalls, 1);

    // Confirm ending session -> calls endSession + reloads
    await tester.tap(find.descendant(
      of: find.byKey(const ValueKey('session/sess-1')),
      matching: find.byIcon(Icons.close),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text(libL10n.ok));
    await tester.pumpAndSettle();
    expect(notifier.endedSessions, ['sess-1']);
    expect(notifier.liveCalls, 2);

    // Confirm ending connection
    await tester.tap(find.descendant(
      of: find.byKey(const ValueKey('connection/conn-1')),
      matching: find.byIcon(Icons.close),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text(libL10n.ok));
    await tester.pumpAndSettle();
    expect(notifier.endedConnections, ['conn-1']);

    // Confirm revoking token (with 404 notFound handled gracefully)
    notifier.actionError = const MonitorHttpErr(
      type: MonitorHttpErrType.notFound,
      message: 'not found',
    );
    await tester.tap(find.descendant(
      of: find.byKey(const ValueKey('watch/watch:1')),
      matching: find.byIcon(Icons.link_off),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text(libL10n.ok));
    await tester.pumpAndSettle();
    expect(notifier.revokedTokens, ['watch:1']);
    notifier.actionError = null;

    // Confirm forgetting device
    await tester.tap(find.descendant(
      of: find.byKey(const ValueKey('device/42')),
      matching: find.byIcon(Icons.delete_outline),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text(libL10n.ok));
    await tester.pumpAndSettle();
    expect(notifier.forgottenDevices, [42]);

    // Refresh button reloads live()
    final beforeRefresh = notifier.liveCalls;
    await tester.tap(find.byTooltip(libL10n.refresh));
    await tester.pump();
    expect(notifier.liveCalls, beforeRefresh + 1);
  });
}
