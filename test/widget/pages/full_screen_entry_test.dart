import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/setting/entries/full_screen.dart';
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
    final group = buildFullScreenSettings();
    widget.onGroup(group);
    return Scaffold(body: SingleChildScrollView(child: SettingsGroupView(group)));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(openTestDb);
  tearDown(closeTestDb);

  testWidgets('builds full screen settings group and toggles jitter switch', (
    tester,
  ) async {
    late SettingsGroup capturedGroup;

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
              return _TestHost(onGroup: (g) => capturedGroup = g);
            },
          ),
        ),
      ),
    );
    await tester.pump();

    expect(capturedGroup.title, app_locale.l10n.fullScreen);
    final expectedRowCount = isMobile ? 2 : 1;
    expect(capturedGroup.rows.length, expectedRowCount);
    expect(
      capturedGroup.rows.any((r) => r.label == app_locale.l10n.fullScreenJitter),
      isTrue,
    );
    expect(find.text(app_locale.l10n.fullScreenJitter), findsOneWidget);

    final initial = Stores.setting.fullScreenJitter.fetch();
    final jitterRow = find.ancestor(
      of: find.text(app_locale.l10n.fullScreenJitter),
      matching: find.byType(ListTile),
    );
    final sw = find.descendant(of: jitterRow, matching: find.byType(Switch));
    expect(sw, findsOneWidget);

    await tester.tap(sw);
    await tester.pump();

    expect(Stores.setting.fullScreenJitter.fetch(), !initial);
  });
}
