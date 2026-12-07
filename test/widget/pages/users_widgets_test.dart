import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/users/widgets.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpApp(WidgetTester tester, Widget child) async {
    await tester.pumpWidget(
      MaterialApp(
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
      ),
    );
    await tester.pump();
  }

  testWidgets('UserTag renders text with foreground and background colors', (
    tester,
  ) async {
    await pumpApp(
      tester,
      const UserTag(
        'locked',
        foreground: Colors.red,
        background: Colors.amber,
      ),
    );

    final text = tester.widget<Text>(find.text('locked'));
    expect(text.style?.color, Colors.red);
    expect(text.style?.fontSize, 11);

    final container = tester.widget<Container>(find.byType(Container).first);
    final decoration = container.decoration as BoxDecoration;
    expect(decoration.color, Colors.amber);
  });

  testWidgets('DetailCard renders title and children inside CardX', (
    tester,
  ) async {
    await pumpApp(
      tester,
      const DetailCard('Account', [
        DetailField('Shell', '/bin/zsh', mono: true),
        DetailField('Home', '/home/alice', grey: true),
      ]),
    );

    expect(find.byType(CardX), findsOneWidget);
    expect(find.text('Account'), findsOneWidget);
    expect(find.text('Shell'), findsOneWidget);
    expect(find.text('/bin/zsh'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('/home/alice'), findsOneWidget);
  });

  testWidgets('DetailField applies mono and grey styles selectively', (
    tester,
  ) async {
    await pumpApp(
      tester,
      const Column(
        children: [
          DetailField('Plain', 'val1'),
          DetailField('Mono', 'val2', mono: true),
          DetailField('Grey', 'val3', grey: true),
          DetailField('Both', 'val4', mono: true, grey: true),
        ],
      ),
    );

    final plain = tester.widget<Text>(find.text('val1'));
    expect(plain.style?.fontFamily, isNull);
    expect(plain.style?.color, isNull);

    final mono = tester.widget<Text>(find.text('val2'));
    expect(mono.style?.fontFamily, 'monospace');
    expect(mono.style?.color, isNull);

    final grey = tester.widget<Text>(find.text('val3'));
    expect(grey.style?.fontFamily, isNull);
    expect(grey.style?.color, UIs.textGrey.color);

    final both = tester.widget<Text>(find.text('val4'));
    expect(both.style?.fontFamily, 'monospace');
    expect(both.style?.color, UIs.textGrey.color);
  });

  testWidgets('RootChangesWarning renders warning icon and localized copy', (
    tester,
  ) async {
    await pumpApp(tester, const RootChangesWarning());

    expect(find.byIcon(Icons.warning_amber), findsOneWidget);
    expect(find.text(app_locale.l10n.userRootChangesWarning), findsOneWidget);
  });

  testWidgets('UserIdentityHeader differentiates root, regular, and empty name', (
    tester,
  ) async {
    await pumpApp(
      tester,
      const Column(
        children: [
          UserIdentityHeader(
            name: 'alice',
            subtitle: 'UID 1000',
            isRoot: false,
          ),
          UserIdentityHeader(
            name: 'root',
            subtitle: 'UID 0',
            isRoot: true,
          ),
          UserIdentityHeader(
            name: '',
            subtitle: 'unknown',
            isRoot: false,
          ),
        ],
      ),
    );

    expect(find.text('A'), findsOneWidget);
    expect(find.text('R'), findsOneWidget);
    expect(find.text('?'), findsOneWidget);
    expect(find.text('alice'), findsOneWidget);
    expect(find.text('UID 1000'), findsOneWidget);
    expect(find.text('UID 0'), findsOneWidget);
    // Only the root header renders a UserTag('root')
    expect(find.byType(UserTag), findsOneWidget);

    final avatars = tester.widgetList<CircleAvatar>(find.byType(CircleAvatar)).toList();
    final scheme = Theme.of(tester.element(find.byType(Scaffold))).colorScheme;
    expect(avatars[0].backgroundColor, scheme.primaryContainer);
    expect(avatars[1].backgroundColor, scheme.errorContainer);
  });

  testWidgets('DeleteOverflowButton opens delete action and invokes callback', (
    tester,
  ) async {
    var deleted = 0;
    await pumpApp(
      tester,
      Center(
        child: DeleteOverflowButton(onDelete: () => deleted++),
      ),
    );

    expect(find.byIcon(Icons.more_vert), findsOneWidget);
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text(libL10n.delete), findsOneWidget);
    await tester.tap(find.text(libL10n.delete));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(deleted, 1);
  });
}
