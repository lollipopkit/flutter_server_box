import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/server/card/fold.dart';

void main() {
  Widget wrap(Widget child) => MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: app_locale.appLocalizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Builder(
      builder: (context) {
        context.setLibL10n();
        return Scaffold(body: child);
      },
    ),
  );

  testWidgets('ServerCardFold handles taps, semantics, and openness pointer blocking', (
    tester,
  ) async {
    var tapped = 0;
    final foldAnim = ValueNotifier<double>(0.0);
    addTearDown(foldAnim.dispose);

    Widget buildFold({
      required bool expanded,
      required bool atUnfolded,
      required double openness,
    }) {
      return wrap(
        ServerCardFold(
          unseenFolded: 3,
          unseenUnfolded: 1,
          atUnfolded: atUnfolded,
          fold: Animation.fromValueListenable(foldAnim),
          expanded: expanded,
          openness: openness,
          onTap: () => tapped++,
        ),
      );
    }

    // Folded at rest: label is 'more', shows '+3 more', tap works
    await tester.pumpWidget(
      buildFold(expanded: false, atUnfolded: false, openness: 0.0),
    );
    expect(find.text('+3 ${libL10n.more}'), findsOneWidget);
    final foldedSem = tester.widget<Semantics>(
      find.descendant(
        of: find.byType(ServerCardFold),
        matching: find.byType(Semantics),
      ).first,
    );
    expect(foldedSem.properties.label, libL10n.more);

    await tester.tap(find.byType(InkWell));
    expect(tapped, 1);

    // Transitioning (atUnfolded != expanded): incoming count rendered in OverflowBox
    await tester.pumpWidget(
      buildFold(expanded: true, atUnfolded: false, openness: 0.0),
    );
    final expandedSem = tester.widget<Semantics>(
      find.descendant(
        of: find.byType(ServerCardFold),
        matching: find.byType(Semantics),
      ).first,
    );
    expect(expandedSem.properties.label, libL10n.fold);
    expect(find.text('+3 ${libL10n.more}'), findsOneWidget);
    expect(find.text('+1 ${libL10n.more}'), findsOneWidget);
    expect(find.byType(OverflowBox), findsOneWidget);

    // When openness > 0, pointer events are ignored
    await tester.pumpWidget(
      buildFold(expanded: true, atUnfolded: true, openness: 0.5),
    );
    await tester.tap(find.byType(InkWell), warnIfMissed: false);
    expect(tapped, 1);
  });

  testWidgets('ServerCardFoldFace hides count text when unseen is 0', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        const ServerCardFoldFace(
          unseen: 0,
          shown: kAlwaysCompleteAnimation,
          fold: kAlwaysDismissedAnimation,
        ),
      ),
    );

    expect(find.byType(Text), findsNothing);
    expect(find.byIcon(Icons.expand_more), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(ServerCardFoldFace),
        matching: find.byType(RotationTransition),
      ),
      findsOneWidget,
    );
  });
}
