import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/core/utils/sandbox_import.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/notice/sandbox_import_notice.dart';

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
            return const Scaffold(body: Text('notice-host'));
          },
        ),
      ),
    );
    await tester.pump();
    return captured;
  }

  testWidgets(
    'does nothing when result is null and shows failure sheet after undo',
    (tester) async {
      expect(SandboxImport.result, isNull);
      final context = await pumpHost(tester);

      await SandboxImportNotice.showIfNeeded(context);
      await tester.pumpAndSettle();

      expect(find.text(app_locale.l10n.macDmgTitle), findsNothing);
      expect(find.text('notice-host'), findsOneWidget);

      final tmpDir = Directory.systemTemp.createTempSync('sb_notice_test_');
      Paths.doc = tmpDir.path;
      addTearDown(() {
        if (tmpDir.existsSync()) tmpDir.deleteSync(recursive: true);
      });

      await tester.runAsync(SandboxImport.undo);
      expect(SandboxImport.result, SandboxImportResult.failed);

      final future = SandboxImportNotice.showIfNeeded(context);
      await tester.pumpAndSettle();

      expect(find.text(app_locale.l10n.macDmgTitle), findsOneWidget);
      expect(find.text(app_locale.l10n.macDmgImportFailed), findsOneWidget);
      expect(find.text(libL10n.restore), findsOneWidget);
      expect(find.text(libL10n.ok), findsOneWidget);

      await tester.tap(find.text(libL10n.ok));
      await tester.pumpAndSettle();
      await future;

      expect(find.text(app_locale.l10n.macDmgTitle), findsNothing);
    },
  );
}
