import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/provider/server/sort.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/widget/server_sort_rows.dart';

import '../../helpers/test_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(openTestDb);
  tearDown(closeTestDb);

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('lists every ServerSortOrder, marks current, saves selection, pops, and calls onPicked', (
    tester,
  ) async {
    const tag = 'prod';
    var pickedCount = 0;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: app_locale.appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) {
            app_locale.l10n = AppLocalizations.of(context)!;
            context.setLibL10n();
            return Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () {
                    context.showSheet(
                      title: 'Sort',
                      child: Builder(
                        builder: (sheetCtx) => SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: serverSortRows(
                              sheetCtx,
                              tag,
                              () => pickedCount++,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                  child: const Text('open'),
                ),
              ),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await settle(tester);

    final allOrders = ServerSortOrder.all;
    final tiles = tester.widgetList<SheetChoiceTile>(find.byType(SheetChoiceTile)).toList();
    expect(tiles, hasLength(allOrders.length));
    expect(tiles.where((t) => t.selected), hasLength(1));

    // Pick a sort order that is not currently selected.
    final target = allOrders.firstWhere((o) => !o.isCurrentFor(tag));
    await tester.tap(find.text(target.label));
    await settle(tester);

    expect(pickedCount, 1);
    expect(find.byType(SheetChoiceTile), findsNothing);
    expect(target.isCurrentFor(tag), isTrue);

    // Other tags keep their own sort order.
    expect(ServerSortOrder.of('staging').field, isNot(equals(target.field)));
  });
}
