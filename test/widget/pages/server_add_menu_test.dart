import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/server/add_menu.dart';
import 'package:server_box/view/page/server/edit/edit.dart';

import '../../helpers/test_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(openTestDb);
  tearDown(closeTestDb);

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

  testWidgets('AddServerWay exposes expected icons, labels, and availability', (
    tester,
  ) async {
    await pumpHost(tester);

    expect(AddServerWay.manual.available, isTrue);
    expect(AddServerWay.file.available, isTrue);
    expect(AddServerWay.qr.available, isMobile);

    expect(AddServerWay.manual.icon, Icons.edit);
    expect(AddServerWay.qr.icon, Icons.qr_code_scanner);
    expect(AddServerWay.file.icon, Icons.file_present);

    expect(AddServerWay.manual.label, libL10n.manual);
    expect(AddServerWay.qr.label, app_locale.l10n.shareScanQr);
    expect(AddServerWay.file.label, app_locale.l10n.shareImportFile);
  });

  testWidgets('addServerMenu and addStatusItemMenu list expected items', (
    tester,
  ) async {
    final (context, ref) = await pumpHost(tester);

    final serverMenu = addServerMenu(context, ref);
    final expectedAvailable =
        AddServerWay.values.where((w) => w.available).toList();
    expect(serverMenu.length, expectedAvailable.length);
    for (var i = 0; i < expectedAvailable.length; i++) {
      expect(serverMenu[i].text, expectedAvailable[i].label);
      expect(serverMenu[i].icon, expectedAvailable[i].icon);
    }

    final statusMenu = addStatusItemMenu(context, ref);
    expect(statusMenu.length, serverMenu.length + 1);
    expect(statusMenu.last.text, 'BMC (Redfish)');
    expect(statusMenu.last.icon, Icons.developer_board);
  });

  testWidgets('addServer manual pushes ServerEditPage', (tester) async {
    final (context, ref) = await pumpHost(tester);

    await addServer(context, ref, AddServerWay.manual);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(ServerEditPage), findsOneWidget);
  });
}
