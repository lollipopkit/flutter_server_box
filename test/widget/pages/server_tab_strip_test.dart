import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/server/card/overview.dart';
import 'package:server_box/view/page/server/tab/strip.dart';

import '../../helpers/spi_fixture.dart';
import '../../helpers/test_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(openTestDb);
  tearDown(closeTestDb);

  testWidgets('shows ServerOverview when open < 1 and unmounts it at open == 1', (
    tester,
  ) async {
    final spi = spiFixture(
      id: 'srv-strip-1',
      name: 'StripHost',
      ip: '10.0.0.10',
      autoConnect: false,
    );
    Stores.server.put(spi);
    final openAnim = ValueNotifier<double>(0.0);
    addTearDown(openAnim.dispose);
    final anim = Animation.fromValueListenable(openAnim);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: app_locale.appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              return Scaffold(
                body: ServerStrip(
                  ids: [spi.id],
                  openId: null,
                  open: anim,
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(ServerOverview), findsOneWidget);
    final sizeTrans = tester.widget<SizeTransition>(find.byType(SizeTransition));
    expect(sizeTrans.sizeFactor.value, closeTo(1.0, 1e-6));

    openAnim.value = 0.5;
    await tester.pump();
    expect(find.byType(ServerOverview), findsOneWidget);
    expect(
      tester.widget<SizeTransition>(find.byType(SizeTransition)).sizeFactor.value,
      closeTo(0.5, 1e-6),
    );

    openAnim.value = 1.0;
    await tester.pump();
    expect(find.byType(ServerOverview), findsNothing);
    expect(find.byType(SizeTransition), findsNothing);

    openAnim.value = 0.0;
    await tester.pump();
    expect(find.byType(ServerOverview), findsOneWidget);
  });
}
