import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/generated/l10n/l10n_en.dart';
import 'package:server_box/view/page/monitor/settings/password.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<BuildContext> pumpHost(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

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
    await tester.pump();
    return captured;
  }

  Future<void> settleSheet(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  test('kMonitorMinPassword is 8 and monitorPasswordErrText maps errors', () {
    app_locale.l10n = AppLocalizationsEn();
    expect(kMonitorMinPassword, 8);

    expect(
      monitorPasswordErrText(
        const MonitorHttpErr(type: MonitorHttpErrType.reauth),
      ),
      app_locale.l10n.monitorErrReauth,
    );
    expect(
      monitorPasswordErrText(
        const MonitorHttpErr(type: MonitorHttpErrType.forbidden),
      ),
      app_locale.l10n.monitorNoRemoteAccess,
    );
    expect(
      monitorPasswordErrText(
        const MonitorHttpErr(
          type: MonitorHttpErrType.badRequest,
          message: 'bad payload',
        ),
      ),
      'bad payload',
    );
    expect(monitorPasswordErrText('plain error'), 'plain error');
  });

  testWidgets('askMonitorPasswordChange returns null when cancelled', (
    tester,
  ) async {
    final context = await pumpHost(tester);
    final future = askMonitorPasswordChange(context);
    await settleSheet(tester);

    expect(find.text(app_locale.l10n.monitorChangePassword), findsOneWidget);
    await tester.tap(find.text(libL10n.cancel));
    await settleSheet(tester);

    expect(await future, isNull);
  });

  testWidgets('askMonitorPasswordChange rejects empty current, short, and mismatched passwords', (
    tester,
  ) async {
    final context = await pumpHost(tester);

    // 1. Empty current password
    var future = askMonitorPasswordChange(context);
    await settleSheet(tester);
    await tester.enterText(find.byType(TextField).at(1), 'newpassword1');
    await tester.enterText(find.byType(TextField).at(2), 'newpassword1');
    await tester.tap(find.text(libL10n.ok));
    await settleSheet(tester);
    expect(await future, isNull);

    // 2. Too short new password
    future = askMonitorPasswordChange(context);
    await settleSheet(tester);
    await tester.enterText(find.byType(TextField).at(0), 'oldpass');
    await tester.enterText(find.byType(TextField).at(1), 'short');
    await tester.enterText(find.byType(TextField).at(2), 'short');
    await tester.tap(find.text(libL10n.ok));
    await settleSheet(tester);
    expect(await future, isNull);

    // 3. Mismatched confirm password
    future = askMonitorPasswordChange(context);
    await settleSheet(tester);
    await tester.enterText(find.byType(TextField).at(0), 'oldpass');
    await tester.enterText(find.byType(TextField).at(1), 'validpass1');
    await tester.enterText(find.byType(TextField).at(2), 'validpass2');
    await tester.tap(find.text(libL10n.ok));
    await settleSheet(tester);
    expect(await future, isNull);
  });

  testWidgets('askMonitorPasswordChange returns record on valid matching passwords', (
    tester,
  ) async {
    final context = await pumpHost(tester);
    final future = askMonitorPasswordChange(context);
    await settleSheet(tester);

    await tester.enterText(find.byType(TextField).at(0), 'current-pwd');
    await tester.enterText(find.byType(TextField).at(1), 'new-secret-99');
    await tester.enterText(find.byType(TextField).at(2), 'new-secret-99');
    await tester.tap(find.text(libL10n.ok));
    await settleSheet(tester);

    final result = await future;
    expect(result, isNotNull);
    expect(result!.current, 'current-pwd');
    expect(result.next, 'new-secret-99');
  });
}
