import 'package:fl_lib/fl_lib.dart';
import 'package:fl_tty/fl_tty.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/widget/rootfs_install.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<BuildContext> pumpHost(WidgetTester tester) async {
    late BuildContext captured;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: app_locale.appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) {
            app_locale.l10n = AppLocalizations.of(context)!;
            context.setLibL10n();
            captured = context;
            return const Scaffold(body: SizedBox.shrink());
          },
        ),
      ),
    );
    return captured;
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('removeRootfs returns false immediately when no profile is selected', (
    tester,
  ) async {
    final ctx = await pumpHost(tester);
    expect(await removeRootfs(ctx), isFalse);
  });

  testWidgets('removeRootfs prompts with profile label and returns false on cancel', (
    tester,
  ) async {
    final ctx = await pumpHost(tester);
    const profile = LinuxProfile(
      id: 'alpine-1',
      distro: LinuxDistro.alpine,
      version: '3.21.0',
      label: 'My Alpine',
      branch: 'v3.21',
    );

    final future = removeRootfs(ctx, profile: profile);
    await settle(tester);

    expect(find.text(libL10n.attention), findsOneWidget);
    expect(
      find.text(libL10n.askContinue('${libL10n.delete} My Alpine')),
      findsOneWidget,
    );

    await tester.tap(find.text(libL10n.cancel));
    await settle(tester);

    expect(await future, isFalse);
  });
}
