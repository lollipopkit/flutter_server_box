import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/setting/entries/remote_desktop.dart';
import 'package:server_box/view/page/setting/group.dart';
import 'package:server_box/view/page/setting/helpers.dart';

import '../../helpers/test_db.dart';

class _TestHost extends ConsumerStatefulWidget {
  const _TestHost({required this.onGroup});

  final void Function(SettingsGroup group) onGroup;

  @override
  ConsumerState<_TestHost> createState() => _TestHostState();
}

class _TestHostState extends AppSettingsHost<_TestHost> {
  @override
  String? get savedCrashReport => null;

  @override
  void clearSavedCrashReport() {}

  @override
  bool? get bioAuthAvail => null;

  @override
  final TextEditingController serverLogoCtrl = TextEditingController();

  @override
  final TextEditingController serverMarkCtrl = TextEditingController();

  @override
  void dispose() {
    serverLogoCtrl.dispose();
    serverMarkCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final group = buildRemoteDesktopSettings();
    widget.onGroup(group);
    return Scaffold(body: SingleChildScrollView(child: SettingsGroupView(group)));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(openTestDb);
  tearDown(closeTestDb);

  Future<SettingsGroup> pumpEntry(WidgetTester tester) async {
    late SettingsGroup group;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: app_locale.appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              return _TestHost(onGroup: (g) => group = g);
            },
          ),
        ),
      ),
    );
    await tester.pump();
    return group;
  }

  testWidgets('renders idle timeout row, opens picker, and saves choice', (
    tester,
  ) async {
    final group = await pumpEntry(tester);

    expect(group.title, app_locale.l10n.remoteDesktop);
    expect(group.rows.length, 1);
    expect(group.rows.single.label, app_locale.l10n.remoteSessionIdleTimeout);
    expect(group.rows.single.matches('vnc'), isTrue);
    expect(group.rows.single.matches('rdp'), isTrue);
    expect(find.text(app_locale.l10n.userNever), findsOneWidget);

    await tester.tap(find.text(app_locale.l10n.userNever));
    await tester.pumpAndSettle();

    final fiveMinLabel = const Duration(seconds: 300).toAgoStr;
    expect(find.text(fiveMinLabel), findsOneWidget);

    await tester.tap(find.text(fiveMinLabel));
    await tester.pumpAndSettle();

    expect(Stores.setting.remoteSessionIdleTimeout.fetch(), 300);
    expect(find.text(fiveMinLabel), findsOneWidget);
  });

  testWidgets('includes custom non-preset timeout in picker options', (
    tester,
  ) async {
    Stores.setting.remoteSessionIdleTimeout.put(120);
    await pumpEntry(tester);

    final customLabel = const Duration(seconds: 120).toAgoStr;
    expect(find.text(customLabel), findsOneWidget);

    await tester.tap(find.text(customLabel));
    await tester.pumpAndSettle();

    // Appears in both the tile behind the sheet and as a selectable item in the sheet.
    expect(find.text(customLabel), findsNWidgets(2));
  });
}
