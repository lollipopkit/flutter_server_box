import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/app/diagnostics_level.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/widget/diagnostics_level_picker.dart';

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

  testWidgets('renders recommended basic option first and none second', (
    tester,
  ) async {
    await tester.pumpWidget(wrap(const DiagnosticsLevelPicker()));

    final l10n = app_locale.l10n;
    expect(find.text(l10n.crashCollectBasic), findsOneWidget);
    expect(find.text(l10n.crashCollectNone), findsOneWidget);
    expect(find.text(l10n.sshKeyRecommended), findsOneWidget);

    final basicTop = tester.getTopLeft(find.text(l10n.crashCollectBasic)).dy;
    final noneTop = tester.getTopLeft(find.text(l10n.crashCollectNone)).dy;
    expect(basicTop, lessThan(noneTop));
  });

  testWidgets('tapping an option persists to store and invokes onPicked', (
    tester,
  ) async {
    Stores.setting.diagnosticsLevel.put(DiagnosticsLevel.none);
    var pickedCount = 0;

    await tester.pumpWidget(
      wrap(DiagnosticsLevelPicker(onPicked: () => pickedCount++)),
    );

    final groupBefore = tester.widget<RadioGroup<DiagnosticsLevel>>(
      find.byType(RadioGroup<DiagnosticsLevel>),
    );
    expect(groupBefore.groupValue, DiagnosticsLevel.none);

    await tester.tap(find.text(app_locale.l10n.crashCollectBasic));
    await tester.pump();

    expect(Stores.setting.diagnosticsLevel.fetch(), DiagnosticsLevel.basic);
    expect(pickedCount, 1);

    final groupAfter = tester.widget<RadioGroup<DiagnosticsLevel>>(
      find.byType(RadioGroup<DiagnosticsLevel>),
    );
    expect(groupAfter.groupValue, DiagnosticsLevel.basic);
  });

  testWidgets('rebuilds when store changes externally', (tester) async {
    Stores.setting.diagnosticsLevel.put(DiagnosticsLevel.none);
    await tester.pumpWidget(wrap(const DiagnosticsLevelPicker()));

    Stores.setting.diagnosticsLevel.put(DiagnosticsLevel.basic);
    await tester.pump();

    final group = tester.widget<RadioGroup<DiagnosticsLevel>>(
      find.byType(RadioGroup<DiagnosticsLevel>),
    );
    expect(group.groupValue, DiagnosticsLevel.basic);
  });
}
