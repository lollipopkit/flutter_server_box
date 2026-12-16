import 'package:fl_lib/fl_lib.dart';
import 'package:fl_tty/fl_tty.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/generated/l10n/l10n_en.dart';
import 'package:server_box/view/page/setting/entries/local_shell_sheet.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final en = AppLocalizationsEn();

  Future<GlobalKey<LocalShellSheetBodyState>> pumpSheet(
    WidgetTester tester, {
    String initialValue = '',
    String defaultShellPath = r'C:\Windows\System32\cmd.exe',
    List<DetectedLocalShell> detected = const [
      DetectedLocalShell(
        name: 'PowerShell',
        path: r'C:\Program Files\PowerShell\7\pwsh.exe',
      ),
      DetectedLocalShell(
        name: 'Git Bash',
        path: r'C:\Program Files\Git\bin\bash.exe',
        arguments: ['--login', '-i'],
      ),
    ],
    required ValueChanged<String> onSelected,
    String? Function(String executable)? resolveExecutable,
    Future<String?> Function()? pickFile,
    bool isWindows = true,
  }) async {
    final key = GlobalKey<LocalShellSheetBodyState>();
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: const [...app_locale.appLocalizationsDelegates],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) {
            app_locale.l10n = AppLocalizations.of(context)!;
            context.setLibL10n();
            return Scaffold(
              body: SingleChildScrollView(
                child: LocalShellSheetBody(
                  key: key,
                  initialValue: initialValue,
                  defaultShellPath: defaultShellPath,
                  detected: detected,
                  onSelected: onSelected,
                  resolveExecutable: resolveExecutable,
                  pickFile: pickFile,
                  isWindows: isWindows,
                ),
              ),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    return key;
  }

  testWidgets('tapping detected preset selects formatted command', (
    tester,
  ) async {
    String? selected;
    await pumpSheet(tester, onSelected: (v) => selected = v);

    await tester.tap(find.text('Git Bash'));
    await tester.pump();

    expect(selected, r'"C:\Program Files\Git\bin\bash.exe" --login -i');
  });

  testWidgets('tapping system option clears custom override', (tester) async {
    String? selected;
    await pumpSheet(
      tester,
      initialValue: r'C:\Program Files\PowerShell\7\pwsh.exe',
      onSelected: (v) => selected = v,
    );

    await tester.tap(find.text('System'));
    await tester.pump();

    expect(selected, '');
  });

  testWidgets('validates missing executable and accepts existing custom path', (
    tester,
  ) async {
    String? selected;
    const validPath = r'C:\Program Files\PowerShell\7\pwsh.exe';
    final key = await pumpSheet(
      tester,
      onSelected: (v) => selected = v,
      resolveExecutable: (exec) => exec == validPath ? validPath : null,
    );

    await tester.enterText(find.byType(TextField), r'C:\missing\shell.exe');
    key.currentState!.submit();
    await tester.pump();

    expect(selected, isNull);
    expect(find.text(en.localShellNotFound), findsOneWidget);

    await tester.enterText(find.byType(TextField), '$validPath -NoLogo');
    key.currentState!.submit();
    await tester.pump();

    expect(selected, r'"C:\Program Files\PowerShell\7\pwsh.exe" -NoLogo');
  });

  testWidgets('file picker fills custom path input', (tester) async {
    String? selected;
    const picked = r'C:\Program Files\PowerShell\7\pwsh.exe';
    final key = await pumpSheet(
      tester,
      onSelected: (v) => selected = v,
      resolveExecutable: (exec) => exec == picked ? picked : null,
      pickFile: () async => picked,
    );

    await tester.tap(find.byIcon(Icons.folder_open));
    await tester.pumpAndSettle();

    key.currentState!.submit();
    await tester.pump();

    expect(selected, r'"C:\Program Files\PowerShell\7\pwsh.exe"');
  });
}
