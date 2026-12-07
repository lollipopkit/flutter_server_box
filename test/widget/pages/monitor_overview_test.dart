import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/server/monitor/monitor_capabilities.dart';
import 'package:server_box/data/model/server/monitor/monitor_overview.dart';
import 'package:server_box/data/model/server/monitor/monitor_stack.dart';
import 'package:server_box/data/model/server/server.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/provider/monitor_release.dart';
import 'package:server_box/data/provider/server/monitor_overview.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/provider/server/web_apps.dart';
import 'package:server_box/data/res/status.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/monitor/common.dart';
import 'package:server_box/view/page/monitor/overview.dart';

import '../../helpers/rust_lib_helper.dart';
import '../../helpers/spi_fixture.dart';

class _FakeServerNotifier extends ServerNotifier {
  _FakeServerNotifier(this._initial);
  final ServerState _initial;

  @override
  ServerState build(String id) => _initial;
}

class _FakeMonitorOverviewNotifier extends MonitorOverviewNotifier {
  _FakeMonitorOverviewNotifier(this._initial);
  final MonitorOverviewState _initial;
  int refreshCalls = 0;

  @override
  MonitorOverviewState build(String serverId) => _initial;

  @override
  Future<void> refresh() async {
    refreshCalls++;
  }
}

class _FakeWebAppsNotifier extends WebAppsNotifier {
  _FakeWebAppsNotifier(this._initial);
  final WebAppsState _initial;

  @override
  WebAppsState build(String serverId) => _initial;
}

MonitorBar _testBar() => (actions, {search, searchHint}) => MonitorPaneHeader(
  title: 'Overview',
  subtitle: '',
  actions: actions,
  search: search,
  searchHint: searchHint,
);

ServerState _makeServer(
  Spi spi, {
  ServerConn conn = ServerConn.finished,
  MonitorCapabilities? caps,
  Err? err,
}) {
  final status = InitStatus.status..err = err;
  return ServerState(
    spi: spi,
    status: status,
    conn: conn,
    agentCapabilities: caps,
  );
}

void main() {
  setUpAll(initRustLibForTest);

  Future<void> pumpView(
    WidgetTester tester, {
    required List<Spi> servers,
    required Map<String, ServerState> serverStates,
    required Map<String, _FakeMonitorOverviewNotifier> overviews,
    Map<String, WebAppsState> webApps = const {},
    String? latestRelease,
    required void Function(MonitorSection section, String serverId) onOpen,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          for (final spi in servers) ...[
            serverProvider(spi.id).overrideWith(
              () => _FakeServerNotifier(serverStates[spi.id]!),
            ),
            monitorOverviewProvider(spi.id).overrideWith(() => overviews[spi.id]!),
            webAppsProvider(spi.id).overrideWith(
              () => _FakeWebAppsNotifier(webApps[spi.id] ?? const WebAppsState()),
            ),
          ],
          monitorLatestReleaseProvider.overrideWith((_) async => latestRelease),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: app_locale.appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              return MonitorOverviewView(
                servers: servers,
                bar: _testBar(),
                onOpen: onOpen,
              );
            },
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('aggregates stats, renders firing alerts, badges, and routes onOpen taps', (tester) async {
    tester.view.physicalSize = const Size(1000, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final s1 = spiFixture(id: 's1', name: 'Alpha', ip: '10.0.0.1');
    final s2 = spiFixture(id: 's2', name: 'Beta', ip: '10.0.0.2');
    final opened = <(MonitorSection, String)>[];

    final n1 = _FakeMonitorOverviewNotifier(
      MonitorOverviewState(
        features: const {MonitorFeature.alerts, MonitorFeature.desk, MonitorFeature.update},
        alerts: MonitorAlerts(
          alerts: [
            MonitorAlert(
              rule: 'High CPU',
              monitorType: 'cpu',
              matcher: '>',
              threshold: '90%',
              value: '96%',
              since: DateTime.now().subtract(const Duration(minutes: 10)),
            ),
          ],
        ),
        notices: const MonitorNotices(unread: 3),
        update: const MonitorUpdate(version: 'v1.0.0', latest: 'v1.2.0', outdated: true),
      ),
    );
    final n2 = _FakeMonitorOverviewNotifier(
      const MonitorOverviewState(
        features: {MonitorFeature.alerts},
        alerts: MonitorAlerts(alerts: []),
      ),
    );

    await pumpView(
      tester,
      servers: [s1, s2],
      serverStates: {
        's1': _makeServer(
          s1,
          conn: ServerConn.finished,
          caps: const MonitorCapabilities(
            version: 'v1.0.0',
            features: {MonitorFeature.alerts, MonitorFeature.desk, MonitorFeature.update},
          ),
        ),
        's2': _makeServer(
          s2,
          conn: ServerConn.disconnected,
          caps: const MonitorCapabilities(
            version: 'v1.2.0',
            features: {MonitorFeature.alerts},
          ),
        ),
      },
      overviews: {'s1': n1, 's2': n2},
      webApps: {
        's1': const WebAppsState(
          offered: true,
          apps: [
            MonitorWebApp(
              id: 'pub.app1',
              title: {'en': 'App 1'},
              state: 'installed',
              version: '1.0',
              latest: '2.0',
              health: 'unhealthy',
            ),
          ],
        ),
      },
      onOpen: (section, id) => opened.add((section, id)),
    );

    // Aggregate stats: 1/2 online, 1 firing, 3 unread, 1 update
    expect(find.text('1/2'), findsOneWidget);
    expect(find.text(app_locale.l10n.monitorStatOnline), findsOneWidget);
    expect(find.text(app_locale.l10n.monitorStatFiring), findsOneWidget);
    expect(find.text(app_locale.l10n.monitorStatUnread), findsOneWidget);
    expect(find.text(app_locale.l10n.monitorStatUpdates), findsOneWidget);

    // Card 1: firing alert, outdated tag, unwell/unread/updates badges
    expect(find.text('Alpha'), findsOneWidget);
    expect(find.text('v1.0.0'), findsOneWidget);
    expect(find.text(app_locale.l10n.monitorAgentUpdate('v1.2.0')), findsOneWidget);
    expect(find.text('High CPU'), findsOneWidget);
    expect(find.textContaining('96% > 90%'), findsOneWidget);

    // Card 2: no firing alerts
    expect(find.text('Beta'), findsOneWidget);
    expect(find.text(app_locale.l10n.monitorAlertsNone), findsOneWidget);

    // Tap card header -> MonitorSection.overview
    await tester.tap(find.text('Alpha'));
    await tester.pump();
    // Tap unwell tag -> MonitorSection.apps
    await tester.tap(find.text(app_locale.l10n.monitorAppsUnwell(1)));
    await tester.pump();
    // Tap unread tag -> MonitorSection.notices
    await tester.tap(find.text(app_locale.l10n.monitorUnread(3)));
    await tester.pump();
    // Tap updates tag -> MonitorSection.apps
    await tester.tap(find.text(app_locale.l10n.monitorAppsUpdates(1)));
    await tester.pump();

    expect(opened, [
      (MonitorSection.overview, 's1'),
      (MonitorSection.apps, 's1'),
      (MonitorSection.notices, 's1'),
      (MonitorSection.apps, 's1'),
    ]);

    // Refresh triggers all servers
    await tester.tap(find.byTooltip(libL10n.refresh));
    await tester.pump();
    expect(n1.refreshCalls, 1);
    expect(n2.refreshCalls, 1);
  });

  testWidgets('renders unreached states (failed, connecting, disconnected) and too-old update button', (tester) async {
    tester.view.physicalSize = const Size(1000, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final sFail = spiFixture(id: 'sf', name: 'FailSrv', ip: '10.0.0.1');
    final sConn = spiFixture(id: 'sc', name: 'ConnSrv', ip: '10.0.0.2');
    final sDisc = spiFixture(id: 'sd', name: 'IdleSrv', ip: '10.0.0.3');
    final sOld = spiFixture(id: 'so', name: 'OldAgent', ip: '10.0.0.4');

    await pumpView(
      tester,
      servers: [sFail, sConn, sDisc, sOld],
      serverStates: {
        'sf': _makeServer(
          sFail,
          conn: ServerConn.failed,
          err: const MonitorHttpErr(
            type: MonitorHttpErrType.auth,
            message: 'Auth failed',
          ),
        ),
        'sc': _makeServer(sConn, conn: ServerConn.connecting),
        'sd': _makeServer(sDisc, conn: ServerConn.disconnected),
        'so': _makeServer(
          sOld,
          conn: ServerConn.failed,
          err: const MonitorHttpErr(
            type: MonitorHttpErrType.agentTooOld,
            message: 'Agent protocol too old',
          ),
        ),
      },
      overviews: {
        'sf': _FakeMonitorOverviewNotifier(const MonitorOverviewState()),
        'sc': _FakeMonitorOverviewNotifier(const MonitorOverviewState()),
        'sd': _FakeMonitorOverviewNotifier(const MonitorOverviewState()),
        'so': _FakeMonitorOverviewNotifier(const MonitorOverviewState()),
      },
      onOpen: (_, _) {},
    );

    expect(find.text('Auth failed\n${app_locale.l10n.authFailTip}'), findsOneWidget);
    expect(find.text(libL10n.loadingEllipsis), findsOneWidget);
    expect(find.text(libL10n.disconnected), findsOneWidget);
    // Too-old agent hides err.solution and shows monitorHowToUpdate button
    expect(find.text('Agent protocol too old'), findsOneWidget);
    expect(find.textContaining(app_locale.l10n.monitorAgentTooOldTip), findsNothing);
    expect(find.text(app_locale.l10n.monitorHowToUpdate), findsOneWidget);
  });

  testWidgets('renders reached card states: alerts not offered, loading, and error', (tester) async {
    tester.view.physicalSize = const Size(1000, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final sNoAlerts = spiFixture(id: 's1', name: 'NoAlerts', ip: '10.0.0.1');
    final sLoading = spiFixture(id: 's2', name: 'Loading', ip: '10.0.0.2');
    final sErr = spiFixture(id: 's3', name: 'Errored', ip: '10.0.0.3');

    await pumpView(
      tester,
      servers: [sNoAlerts, sLoading, sErr],
      serverStates: {
        's1': _makeServer(sNoAlerts, caps: const MonitorCapabilities(version: 'v1.0.0', features: {})),
        's2': _makeServer(sLoading, caps: const MonitorCapabilities(version: 'v1.0.0', features: {MonitorFeature.alerts})),
        's3': _makeServer(sErr, caps: const MonitorCapabilities(version: 'v1.0.0', features: {MonitorFeature.alerts})),
      },
      overviews: {
        's1': _FakeMonitorOverviewNotifier(const MonitorOverviewState()),
        's2': _FakeMonitorOverviewNotifier(const MonitorOverviewState(features: {MonitorFeature.alerts})),
        's3': _FakeMonitorOverviewNotifier(const MonitorOverviewState(features: {MonitorFeature.alerts}, error: '502 bad gateway')),
      },
      onOpen: (_, _) {},
    );

    expect(find.text(app_locale.l10n.monitorAlertsNotOffered), findsOneWidget);
    expect(find.text(libL10n.loadingEllipsis), findsOneWidget);
    expect(find.text('${libL10n.fail}: 502 bad gateway'), findsOneWidget);
  });
}
