import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/widget/pane_settings.dart';

import '../../helpers/test_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(openTestDb);
  tearDown(closeTestDb);

  Widget wrap(Widget child) => MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: app_locale.appLocalizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Builder(
      builder: (context) {
        app_locale.l10n = AppLocalizations.of(context)!;
        context.setLibL10n();
        return Scaffold(body: child);
      },
    ),
  );

  testWidgets('PaneSettings.listen and listenAll react to saveWidth and saveCollapsed', (
    tester,
  ) async {
    double? seenWidth;
    bool? seenCollapsed;

    await tester.pumpWidget(
      wrap(
        Column(
          children: [
            PaneSettings.listen((w) => Text('w:${w.toInt()}')),
            PaneSettings.listenAll((w, c) {
              seenWidth = w;
              seenCollapsed = c;
              return Text('all:${w.toInt()}:$c');
            }),
          ],
        ),
      ),
    );

    PaneSettings.saveWidth(320);
    await tester.pump();
    expect(seenWidth, 320);
    expect(find.text('w:320'), findsOneWidget);

    PaneSettings.saveCollapsed(true);
    await tester.pump();
    expect(seenCollapsed, isTrue);
    expect(find.text('all:320:true'), findsOneWidget);
  });

  testWidgets('SbPaneList splits on wide viewport when hasContent is true and hides list when false', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      wrap(
        SbPaneList(
          hasContent: true,
          sideBuilder: (_) => const Text('sidebar'),
          builder: (_, split) => Text('surface:$split'),
        ),
      ),
    );

    expect(find.text('sidebar'), findsOneWidget);
    expect(find.text('surface:true'), findsOneWidget);

    // Folding via hasContent: false removes the sidebar and reports split=false.
    await tester.pumpWidget(
      wrap(
        SbPaneList(
          hasContent: false,
          sideBuilder: (_) => const Text('sidebar'),
          builder: (_, split) => Text('surface:$split'),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('sidebar'), findsNothing);
    expect(find.text('surface:false'), findsOneWidget);
  });

  testWidgets('SbPaneList collapses sidebar when paneListCollapsed is saved true', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      wrap(
        SbPaneList(
          sideBuilder: (_) => const Text('sidebar'),
          builder: (_, split) => Text('surface:$split'),
        ),
      ),
    );
    expect(find.text('sidebar'), findsOneWidget);
    expect(find.byTooltip(libL10n.fold), findsOneWidget);

    PaneSettings.saveCollapsed(true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byTooltip(libL10n.open), findsOneWidget);
  });
}
