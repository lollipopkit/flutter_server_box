import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/server/monitor/monitor_capabilities.dart';
import 'package:server_box/data/model/server/monitor/monitor_overview.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/provider/server/monitor_overview.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/monitor/common.dart';
import 'package:server_box/view/page/monitor/notices.dart';

import '../../helpers/spi_fixture.dart';

class _FakeMonitorOverviewNotifier extends MonitorOverviewNotifier {
  _FakeMonitorOverviewNotifier(this._initial);

  final MonitorOverviewState _initial;
  int refreshCalls = 0;
  final List<({List<int> ids, bool all})> markReadCalls = [];

  @override
  MonitorOverviewState build(String serverId) => _initial;

  @override
  Future<void> refresh() async {
    refreshCalls++;
  }

  @override
  Future<void> markRead({List<int> ids = const [], bool all = false}) async {
    markReadCalls.add((ids: ids, all: all));
  }
}

MonitorBar _testBar() => (actions, {search, searchHint}) => MonitorPaneHeader(
  title: 'Notices',
  subtitle: '',
  actions: actions,
  search: search,
  searchHint: searchHint,
);

void main() {
  Future<void> pumpView(
    WidgetTester tester, {
    required List<Spi> servers,
    required Map<String, _FakeMonitorOverviewNotifier> notifiers,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          for (final entry in notifiers.entries)
            monitorOverviewProvider(entry.key).overrideWith(() => entry.value),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: app_locale.appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              return MonitorNoticesView(servers: servers, bar: _testBar());
            },
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('shows monitorNotOffered when no server offers desk feature', (
    tester,
  ) async {
    final s1 = spiFixture(id: 's1', name: 'Alpha', ip: '10.0.0.1');
    await pumpView(
      tester,
      servers: [s1],
      notifiers: {
        's1': _FakeMonitorOverviewNotifier(const MonitorOverviewState()),
      },
    );

    expect(find.text(app_locale.l10n.monitorNotOffered), findsOneWidget);
  });

  testWidgets('shows loading when desk is offered and notices have not arrived', (
    tester,
  ) async {
    final s1 = spiFixture(id: 's1', name: 'Alpha', ip: '10.0.0.1');
    await pumpView(
      tester,
      servers: [s1],
      notifiers: {
        's1': _FakeMonitorOverviewNotifier(
          const MonitorOverviewState(features: {MonitorFeature.desk}),
        ),
      },
    );

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('shows monitorNoticesEmpty when all desk servers have zero notices', (
    tester,
  ) async {
    final s1 = spiFixture(id: 's1', name: 'Alpha', ip: '10.0.0.1');
    final n1 = _FakeMonitorOverviewNotifier(
      const MonitorOverviewState(
        features: {MonitorFeature.desk},
        notices: MonitorNotices(notices: [], unread: 0),
      ),
    );
    await pumpView(tester, servers: [s1], notifiers: {'s1': n1});

    expect(find.text(app_locale.l10n.monitorNoticesEmpty), findsOneWidget);
    // Mark-all-read action is disabled when unread == 0
    await tester.tap(find.byIcon(Icons.done_all), warnIfMissed: false);
    await tester.pump();
    expect(n1.markReadCalls, isEmpty);
  });

  testWidgets('renders grouped notices, marks single and all read, and shows errors', (
    tester,
  ) async {
    final s1 = spiFixture(id: 's1', name: 'Alpha', ip: '10.0.0.1');
    final s2 = spiFixture(id: 's2', name: 'Beta', ip: '10.0.0.2');
    final n1 = _FakeMonitorOverviewNotifier(
      MonitorOverviewState(
        features: const {MonitorFeature.desk},
        notices: MonitorNotices(
          unread: 1,
          notices: [
            MonitorNotice(
              id: 10,
              level: 'error',
              source: 'alert',
              subject: 'Disk full',
              body: '/var at 99%',
              read: false,
              createdAt: DateTime.now().subtract(const Duration(minutes: 5)),
            ),
            const MonitorNotice(
              id: 11,
              level: 'warning',
              source: 'stack',
              subject: 'App updated',
              body: 'v2 available',
              read: true,
            ),
          ],
        ),
      ),
    );
    final n2 = _FakeMonitorOverviewNotifier(
      const MonitorOverviewState(
        features: {MonitorFeature.desk},
        error: 'timeout',
      ),
    );

    await pumpView(tester, servers: [s1, s2], notifiers: {'s1': n1, 's2': n2});

    expect(find.text('ALPHA'), findsOneWidget);
    expect(find.text(app_locale.l10n.monitorUnread(1)), findsOneWidget);
    expect(find.text('Disk full'), findsOneWidget);
    expect(find.text('/var at 99%'), findsOneWidget);
    expect(find.text('App updated'), findsOneWidget);

    // Error group for Beta
    expect(find.text('BETA'), findsOneWidget);
    expect(find.text('timeout'), findsOneWidget);

    // Tapping unread notice marks it read
    await tester.tap(find.byKey(const ValueKey('s1/10')));
    await tester.pump();
    expect(n1.markReadCalls.length, 1);
    expect(n1.markReadCalls.single.ids, [10]);
    expect(n1.markReadCalls.single.all, isFalse);

    // Tapping already-read notice does nothing
    await tester.tap(find.byKey(const ValueKey('s1/11')));
    await tester.pump();
    expect(n1.markReadCalls.length, 1);

    // Mark all read triggers only servers with unread > 0
    await tester.tap(find.byTooltip(app_locale.l10n.monitorMarkAllRead));
    await tester.pump();
    expect(n1.markReadCalls.length, 2);
    expect(n1.markReadCalls.last.all, isTrue);
    expect(n2.markReadCalls, isEmpty);

    // Refresh refreshes all desk groups
    await tester.tap(find.byTooltip(libL10n.refresh));
    await tester.pump();
    expect(n1.refreshCalls, 1);
    expect(n2.refreshCalls, 1);
  });
}
