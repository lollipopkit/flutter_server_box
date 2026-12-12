import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/res/status.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/src/rust/api/bmc.dart' show CertInfo;
import 'package:server_box/view/page/server/trust_cert.dart';

import '../../helpers/route_fixture.dart';
import '../../helpers/rust_lib_helper.dart';
import '../../helpers/test_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(initRustLibForTest);
  setUp(openTestDb);
  tearDown(closeTestDb);

  const testCert = CertInfo(
    fingerprint:
        '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
    subject: 'CN=agent.local',
    issuer: 'CN=agent.local',
    notBefore: 1700000000,
    notAfter: 1900000000,
  );

  Future<(BuildContext, WidgetRef)> pumpHost(WidgetTester tester) async {
    late BuildContext capturedContext;
    late WidgetRef capturedRef;

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: app_locale.appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Consumer(
            builder: (context, ref, _) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              capturedContext = context;
              capturedRef = ref;
              return const Scaffold(body: SizedBox.shrink());
            },
          ),
        ),
      ),
    );
    await tester.pump();
    return (capturedContext, capturedRef);
  }

  testWidgets('does nothing when monitor route or cert is null', (tester) async {
    final (context, ref) = await pumpHost(tester);
    final noMonitor = ServerState(
      spi: seedLocalServer(id: 'srv-1', name: 'NoMonitor'),
      status: InitStatus.status,
    );
    await trustMonitorCert(
      context,
      ref,
      noMonitor,
      const MonitorHttpErr(
        type: MonitorHttpErrType.certUnconfirmed,
        cert: testCert,
      ),
    );
    expect(find.text(app_locale.l10n.remoteDesktopTrustCertificate), findsNothing);

    final withMonitor = ServerState(
      spi: seedMonitorServer(
        id: 'srv-2',
        name: 'WithMonitor',
        url: 'https://10.0.0.2:3770',
        pwd: 'secret',
      ),
      status: InitStatus.status,
    );
    await trustMonitorCert(
      context,
      ref,
      withMonitor,
      const MonitorHttpErr(type: MonitorHttpErrType.certUnconfirmed),
    );
    expect(find.text(app_locale.l10n.remoteDesktopTrustCertificate), findsNothing);
  });

  testWidgets('pins certificate when user accepts unconfirmed cert', (
    tester,
  ) async {
    final (context, ref) = await pumpHost(tester);
    final fx = monitorServerFixture(
      id: 'srv-trust-1',
      name: 'AgentHost',
      autoConnect: false,
      url: 'https://10.0.0.5:3770',
      pwd: 'secret',
    );
    await ref
        .read(serversProvider.notifier)
        .save(
          null,
          fx.spi,
          ownedCredentials: fx.credentials,
          ownedNodes: fx.nodes,
        );
    await tester.pump();

    final srv = ref.read(serverProvider(fx.spi.id));
    final future = trustMonitorCert(
      context,
      ref,
      srv,
      const MonitorHttpErr(
        type: MonitorHttpErrType.certUnconfirmed,
        cert: testCert,
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(app_locale.l10n.remoteDesktopTrustCertificate),
      findsOneWidget,
    );
    await tester.tap(find.text(app_locale.l10n.remoteDesktopTrustReconnect));
    await tester.pumpAndSettle();
    await future;

    final updated = ref.read(serversProvider).servers[fx.spi.id]!;
    final pinned = SpiRouteQuery.enabledMonitorNodesOf(updated).single;
    expect(pinned.certSha256, testCert.fingerprint);
  });

  testWidgets('does not pin certificate when user cancels', (tester) async {
    final (context, ref) = await pumpHost(tester);
    final fx = monitorServerFixture(
      id: 'srv-trust-cancel',
      name: 'AgentCancel',
      autoConnect: false,
      url: 'https://10.0.0.6:3770',
      pwd: 'secret',
    );
    await ref
        .read(serversProvider.notifier)
        .save(
          null,
          fx.spi,
          ownedCredentials: fx.credentials,
          ownedNodes: fx.nodes,
        );
    await tester.pump();

    final srv = ref.read(serverProvider(fx.spi.id));
    final future = trustMonitorCert(
      context,
      ref,
      srv,
      const MonitorHttpErr(
        type: MonitorHttpErrType.certChanged,
        cert: testCert,
        previousFingerprint:
            'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(app_locale.l10n.virtErrCertChanged), findsOneWidget);
    await tester.tap(find.text(libL10n.cancel));
    await tester.pumpAndSettle();
    await future;

    final updated = ref.read(serversProvider).servers[fx.spi.id]!;
    final node = SpiRouteQuery.enabledMonitorNodesOf(updated).single;
    expect(node.certSha256, isNull);
  });
}
