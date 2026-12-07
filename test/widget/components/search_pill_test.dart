import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/widget/search_pill.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Widget wrap(Widget child) => MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: app_locale.appLocalizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Builder(
      builder: (context) {
        app_locale.l10n = AppLocalizations.of(context)!;
        context.setLibL10n();
        return Scaffold(body: Center(child: child));
      },
    ),
  );

  testWidgets('displays hint, notifies on input, and clears via clear button', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    final events = <String>[];

    await tester.pumpWidget(
      wrap(
        SearchPill(
          controller: controller,
          hint: 'Filter services',
          onChanged: events.add,
        ),
      ),
    );

    expect(find.byIcon(Icons.search), findsOneWidget);
    expect(find.text('Filter services'), findsOneWidget);
    expect(find.byIcon(Icons.close), findsNothing);

    await tester.enterText(find.byType(TextField), 'nginx');
    await tester.pump();

    expect(events, ['nginx']);
    expect(find.byIcon(Icons.close), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close));
    await tester.pump();

    expect(controller.text, isEmpty);
    expect(events, ['nginx', '']);
    expect(find.byIcon(Icons.close), findsNothing);
  });

  testWidgets('compact mode uses smaller height and icon sizes', (
    tester,
  ) async {
    final c1 = TextEditingController();
    final c2 = TextEditingController();
    addTearDown(() {
      c1.dispose();
      c2.dispose();
    });

    await tester.pumpWidget(
      wrap(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SearchPill(
              key: const ValueKey('regular'),
              controller: c1,
              hint: 'Regular',
              onChanged: (_) {},
            ),
            SearchPill(
              key: const ValueKey('compact'),
              controller: c2,
              hint: 'Compact',
              onChanged: (_) {},
              compact: true,
            ),
          ],
        ),
      ),
    );

    final regularHeight = tester.getSize(find.byKey(const ValueKey('regular'))).height;
    final compactHeight = tester.getSize(find.byKey(const ValueKey('compact'))).height;
    expect(compactHeight, lessThan(regularHeight));

    final regularIcon = tester.widget<Icon>(
      find.descendant(
        of: find.byKey(const ValueKey('regular')),
        matching: find.byIcon(Icons.search),
      ),
    );
    final compactIcon = tester.widget<Icon>(
      find.descendant(
        of: find.byKey(const ValueKey('compact')),
        matching: find.byIcon(Icons.search),
      ),
    );
    expect(compactIcon.size, lessThan(regularIcon.size!));
  });
}
