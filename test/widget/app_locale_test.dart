import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/app.dart';
import 'package:server_box/data/store/pve.dart';
import 'package:server_box/data/store/setting.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n_en.dart';
import 'package:server_box/generated/l10n/l10n_zh.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/test_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final en = AppLocalizationsEn().introWelcome;
  final zh = AppLocalizationsZh().introWelcome;
  late SettingStore setting;

  setUp(() async {
    await openTestDb();
    setting = SettingStore('setting_test');
    getIt.registerSingleton<SettingStore>(setting);
    getIt.registerSingleton<PveStore>(PveStore());
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    await PrefStore.shared.init();
  });

  tearDown(() async {
    await getIt.reset();
    await closeTestDb();
  });

  testWidgets('updates the onboarding locale when the setting changes', (
    tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: MyApp()));
    // The intro's steps are decided outside the fake clock (the secret key's
    // step asks Rust).
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pumpAndSettle();

    expect(find.text(en), findsOneWidget);
    expect(tester.widget<MaterialApp>(find.byType(MaterialApp)).locale, isNull);

    setting.locale.put('zh');
    await tester.pumpAndSettle(
      const Duration(milliseconds: 100),
      EnginePhase.sendSemanticsUpdate,
      const Duration(seconds: 5),
    );

    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).locale,
      const Locale('zh'),
    );
    expect(
      Localizations.localeOf(tester.element(find.byType(ListView).first)),
      const Locale('zh'),
    );
    expect(find.text(en), findsNothing);
    expect(find.text(zh), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
