import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/file/file_pane.dart';
import 'package:server_box/view/page/file/show_transfers.dart';
import 'package:server_box/view/page/file/transfer_list.dart';

import '../../helpers/test_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(openTestDb);
  tearDown(closeTestDb);

  Widget wrap(Widget child) => ProviderScope(
    child: MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: app_locale.appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) {
          app_locale.l10n = AppLocalizations.of(context)!;
          context.setLibL10n();
          return child;
        },
      ),
    ),
  );

  testWidgets('transfersBarAction builds expected key, icon, and label', (
    tester,
  ) async {
    late BarAction action;
    late ContextMenuAction menuItem;
    await tester.pumpWidget(
      wrap(
        Builder(
          builder: (context) {
            action = transfersBarAction(context);
            menuItem = action.menuItem(context)!;
            return Scaffold(body: action.button());
          },
        ),
      ),
    );
    await tester.pump();

    expect(action.key, kFileTransfersActionKey);
    expect(menuItem.icon, Icons.downloading);
    expect(menuItem.text, libL10n.mission);
    expect(find.byIcon(Icons.downloading), findsOneWidget);
  });

  testWidgets('buildTransfersPaneView renders title, body, and close button', (
    tester,
  ) async {
    var closed = false;
    await tester.pumpWidget(
      wrap(
        Builder(
          builder: (context) =>
              buildTransfersPaneView(context, () => closed = true),
        ),
      ),
    );
    await tester.pump();

    expect(find.text(libL10n.mission), findsOneWidget);
    expect(find.byType(TransferListView), findsOneWidget);
    await tester.tap(find.byTooltip(libL10n.close));
    expect(closed, isTrue);
  });

  testWidgets('showTransfers opens in FilePaneHost when one is present', (
    tester,
  ) async {
    WidgetBuilder? paneBuilder;
    var closedCount = 0;

    await tester.pumpWidget(
      wrap(
        StatefulBuilder(
          builder: (context, setState) {
            return FilePaneHost(
              open: (builder) => setState(() => paneBuilder = builder),
              close: () => setState(() {
                closedCount++;
                paneBuilder = null;
              }),
              child: Builder(
                builder: (paneCtx) {
                  if (paneBuilder != null) return paneBuilder!(paneCtx);
                  return Scaffold(
                    body: TextButton(
                      onPressed: () => showTransfers(paneCtx),
                      child: const Text('open-transfers'),
                    ),
                  );
                },
              ),
            );
          },
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('open-transfers'));
    await tester.pumpAndSettle();

    expect(find.byType(TransferListView), findsOneWidget);
    expect(find.byType(TransferListPage), findsNothing);

    await tester.tap(find.byTooltip(libL10n.close));
    await tester.pumpAndSettle();
    expect(closedCount, 1);
    expect(find.text('open-transfers'), findsOneWidget);
  });

  testWidgets('showTransfers pushes TransferListPage without FilePaneHost', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showTransfers(context),
              child: const Text('push-transfers'),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('push-transfers'));
    await tester.pumpAndSettle();

    expect(find.byType(TransferListPage), findsOneWidget);
  });
}
