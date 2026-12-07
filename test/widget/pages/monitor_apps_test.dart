import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/server/monitor/monitor_desk_app.dart';
import 'package:server_box/data/model/server/monitor/monitor_stack.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/provider/server/web_apps.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/monitor/apps.dart';
import 'package:server_box/view/page/monitor/common.dart';

import '../../helpers/spi_fixture.dart';

class _FakeWebAppsNotifier extends WebAppsNotifier {
  _FakeWebAppsNotifier(this._initial);

  final WebAppsState _initial;
  int refreshCalls = 0;

  @override
  WebAppsState build(String serverId) => _initial;

  @override
  Future<void> refresh() async {
    refreshCalls++;
  }
}

MonitorBar _testBar({
  void Function(InlineSearchController?)? onSearch,
}) => (actions, {search, searchHint}) {
  onSearch?.call(search);
  return MonitorPaneHeader(
    title: 'Apps',
    subtitle: '',
    actions: actions,
    search: search,
    searchHint: searchHint,
  );
};

void main() {
  Future<InlineSearchController?> pumpView(
    WidgetTester tester, {
    required List<Spi> servers,
    required Map<String, _FakeWebAppsNotifier> notifiers,
  }) async {
    InlineSearchController? capturedSearch;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          for (final entry in notifiers.entries)
            webAppsProvider(entry.key).overrideWith(() => entry.value),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: app_locale.appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              return MonitorAppsView(
                servers: servers,
                bar: _testBar(onSearch: (s) => capturedSearch = s),
              );
            },
          ),
        ),
      ),
    );
    await tester.pump();
    return capturedSearch;
  }

  testWidgets('shows loading when offered server has not responded yet', (
    tester,
  ) async {
    final s1 = spiFixture(id: 's1', name: 'Node1', ip: '10.0.0.1');
    await pumpView(
      tester,
      servers: [s1],
      notifiers: {
        's1': _FakeWebAppsNotifier(const WebAppsState(offered: true)),
      },
    );

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('shows webAppsEmpty when no apps exist and monitorNoUpdates when filtered', (
    tester,
  ) async {
    final s1 = spiFixture(id: 's1', name: 'Node1', ip: '10.0.0.1');
    await pumpView(
      tester,
      servers: [s1],
      notifiers: {
        's1': _FakeWebAppsNotifier(
          const WebAppsState(offered: true, apps: [], deskApps: []),
        ),
      },
    );

    expect(find.text(app_locale.l10n.webAppsEmpty), findsOneWidget);

    await tester.tap(find.byTooltip(app_locale.l10n.monitorUpdatesOnly));
    await tester.pump();
    expect(find.text(app_locale.l10n.monitorNoUpdates), findsOneWidget);
  });

  testWidgets('orders updatable apps first, filters updates-only, searches, and refreshes', (
    tester,
  ) async {
    final s1 = spiFixture(id: 's1', name: 'Alpha', ip: '10.0.0.1');
    final s2 = spiFixture(id: 's2', name: 'Beta', ip: '10.0.0.2');
    final n1 = _FakeWebAppsNotifier(
      const WebAppsState(
        offered: true,
        apps: [
          MonitorWebApp(
            id: 'pub.steady',
            title: {'en': 'SteadyApp'},
            state: 'installed',
            version: '1.0',
            latest: '1.0',
            health: 'healthy',
            proxy: true,
          ),
          MonitorWebApp(
            id: 'pub.old',
            title: {'en': 'UpdatableApp'},
            state: 'installed',
            version: '1.0',
            latest: '2.0',
            health: 'unhealthy',
            failing: ['db'],
            proxy: true,
          ),
        ],
        deskApps: [
          MonitorDeskApp(id: 'pub.desk', title: {'en': 'KernelsDesk'}),
        ],
      ),
    );
    final n2 = _FakeWebAppsNotifier(
      const WebAppsState(offered: true, error: 'agent offline'),
    );

    final search = await pumpView(
      tester,
      servers: [s1, s2],
      notifiers: {'s1': n1, 's2': n2},
    );

    // Updatable app appears before steady app
    final updatableY = tester.getTopLeft(find.text('UpdatableApp')).dy;
    final steadyY = tester.getTopLeft(find.text('SteadyApp')).dy;
    expect(updatableY, lessThan(steadyY));
    expect(find.text('1.0 → 2.0'), findsOneWidget);
    expect(find.text('KernelsDesk'), findsOneWidget);
    expect(find.text('agent offline'), findsOneWidget);

    // Toggle updates-only hides steady and desk apps
    await tester.tap(find.byTooltip(app_locale.l10n.monitorUpdatesOnly));
    await tester.pump();
    expect(find.text('UpdatableApp'), findsOneWidget);
    expect(find.text('SteadyApp'), findsNothing);
    expect(find.text('KernelsDesk'), findsNothing);

    // Toggle back and test search filtering
    await tester.tap(find.byTooltip(app_locale.l10n.monitorUpdatesOnly));
    await tester.pump();
    search!.start();
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'kernels');
    await tester.pump();
    expect(find.text('KernelsDesk'), findsOneWidget);
    expect(find.text('SteadyApp'), findsNothing);
    search.end();
    await tester.pump();

    // Refresh triggers all offered notifiers
    await tester.tap(find.byTooltip(libL10n.refresh));
    await tester.pump();
    expect(n1.refreshCalls, 1);
    expect(n2.refreshCalls, 1);
  });
}
