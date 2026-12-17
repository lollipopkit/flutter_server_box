import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/setting/helpers.dart';

import '../../helpers/test_db.dart';

class _TestSettingsHostWidget extends ConsumerStatefulWidget {
  const _TestSettingsHostWidget({required this.onReady});

  final void Function(_TestSettingsHostState state) onReady;

  @override
  ConsumerState<_TestSettingsHostWidget> createState() =>
      _TestSettingsHostState();
}

class _TestSettingsHostState extends AppSettingsHost<_TestSettingsHostWidget> {
  int builds = 0;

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
    watchHostRefresh();
    builds++;
    widget.onReady(this);
    return Scaffold(body: Text('builds:$builds'));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(openTestDb);
  tearDown(closeTestDb);

  Future<_TestSettingsHostState> pumpHost(WidgetTester tester) async {
    late _TestSettingsHostState state;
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
              return _TestSettingsHostWidget(onReady: (s) => state = s);
            },
          ),
        ),
      ),
    );
    await tester.pump();
    return state;
  }

  testWidgets('setting getter returns Stores.setting and refresh rebuilds', (
    tester,
  ) async {
    final host = await pumpHost(tester);
    expect(host.setting, same(Stores.setting));
    expect(find.text('builds:1'), findsOneWidget);

    host.refresh();
    await tester.pump();
    expect(find.text('builds:2'), findsOneWidget);
  });

  testWidgets('showTextSettingSheet trims input and saves on OK tap', (
    tester,
  ) async {
    final host = await pumpHost(tester);
    String? saved;

    final future = host.showTextSettingSheet(
      title: 'Edit Value',
      initialValue: 'initial',
      label: 'Field',
      hint: 'Enter value',
      icon: Icons.edit,
      onSave: (v) => saved = v,
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Edit Value'), findsOneWidget);
    expect(find.text('initial'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '  trimmed-val  ');
    await tester.tap(find.text(libL10n.ok));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 4));
    await future;

    expect(saved, 'trimmed-val');
    expect(find.text('Edit Value'), findsNothing);
  });

  testWidgets('settingTrailingText scales down on narrow tiles without crashing TipText', (
    tester,
  ) async {
    const longValue =
        'very_long_font_or_background_image_filename_that_would_otherwise_crush_title.ttf';
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            // Simulates a 320px phone card inner width (~286px).
            width: 286,
            child: ListTile(
              leading: const Icon(Icons.font_download),
              title: const TipText('Font', 'Choose a terminal font'),
              trailing: settingTrailingText(longValue),
            ),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    final trailingSize = tester.getSize(find.text(longValue));
    expect(trailingSize.width, lessThanOrEqualTo(286 * 0.4 + 0.1));
    expect(trailingSize.height, lessThan(40));

    final titleSize = tester.getSize(find.byType(TipText));
    expect(titleSize.width, greaterThan(60));
  });

  testWidgets('responsiveSettingTile moves control to subtitle without stretching it', (
    tester,
  ) async {
    const control = SizedBox(key: ValueKey('ctrl'), width: 120, height: 28);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 300,
            child: responsiveSettingTile(
              leading: const Icon(Icons.alt_route),
              title: const Text('Dial mode'),
              control: control,
            ),
          ),
        ),
      ),
    );
    var tile = tester.widget<ListTile>(find.byType(ListTile));
    expect(tile.trailing, isNull);
    expect(tile.subtitle, isNotNull);
    expect(tester.getSize(find.byKey(const ValueKey('ctrl'))).width, 120);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 420,
            child: responsiveSettingTile(
              leading: const Icon(Icons.alt_route),
              title: const Text('Dial mode'),
              control: control,
            ),
          ),
        ),
      ),
    );
    tile = tester.widget<ListTile>(find.byType(ListTile));
    expect(tile.trailing, isNotNull);
    expect(tile.subtitle, isNull);
    expect(tester.getSize(find.byKey(const ValueKey('ctrl'))).width, 120);
  });
}
