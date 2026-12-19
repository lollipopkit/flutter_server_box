/// The cards under the metric rows: one conclusion, a few lines of detail,
/// and a last line saying what is not on screen.
///
/// The shape matters more than any one card. A host with eight drives must not
/// get a card that lists six of them and says nothing about the other two —
/// that reads as a host with six drives — and the verdict has to be readable
/// without opening anything, which is what the chip is for.
library;

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/core/route.dart';
import 'package:server_box/data/model/app/scripts/cmd_types.dart';
import 'package:server_box/data/model/app/tab.dart';
import 'package:server_box/data/model/server/pve_config.dart';
import 'package:server_box/data/model/server/server.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/provider/app/session_requests.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/res/status.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/server/detail/view.dart';

import '../helpers/route_fixture.dart';
import '../helpers/test_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const sid = 'srv-cards';
  late Spi spi;

  setUp(() async {
    await openTestDb();
    Stores.setting.serverStatusUpdateInterval.put(0);
    spi = seedSshServer(
      id: sid,
      name: 'web',
      host: 'h',
      user: 'u',
      autoConnect: false,
    );
  });

  tearDown(closeTestDb);

  ServerStatus statusOf() {
    final status = InitStatus.status;
    status.more[StatusCmdType.host] = 'test-host';
    status.temps.setAll({'coretemp': 48.5, 'nvme': 36.0});
    return status;
  }

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          localizationsDelegates: const [
            ...app_locale.appLocalizationsDelegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          builder: ResponsivePoints.builder,
          home: Builder(
            builder: (context) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              return ServerDetailPage(args: SpiRequiredArgs(spi));
            },
          ),
        ),
      ),
    );
    addTearDown(() => tester.pumpWidget(const SizedBox.shrink()));

    final container = ProviderScope.containerOf(
      tester.element(find.byType(ServerDetailPage)),
    );
    container.read(serverProvider(sid).notifier).updateStatus(statusOf());
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('thermal zone card renders core probes and shares two-column width', (
    tester,
  ) async {
    await pump(tester);

    expect(tester.takeException(), isNull);
    final card = find.ancestor(
      of: find.text('2 probes'),
      matching: find.byType(CardX),
    );
    expect(card, findsOneWidget);
    expect(
      find.descendant(of: card, matching: find.text('coretemp')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: card, matching: find.text('nvme')),
      findsOneWidget,
    );
    final cardBox = tester.getRect(card.first);
    expect(cardBox.width, lessThan(600));
  });

  /// The PVE page is gone; its card is the way to the same server on the
  /// Virtualization tab.
  testWidgets('the PVE card asks for the Virtualization tab, on this host', (
    tester,
  ) async {
    Stores.pve.put(sid, const PveConfig(addr: 'https://localhost:8006'));
    await pump(tester);

    final card = find.text('PVE');
    await tester.ensureVisible(card);
    await tester.pump();
    await tester.tap(card);
    await tester.pump();

    final container = ProviderScope.containerOf(
      tester.element(find.byType(ServerDetailPage)),
    );
    expect(container.read(homeTabRequestProvider), AppTab.virt);
    expect(container.read(virtHostRequestProvider), sid);
  });
}
