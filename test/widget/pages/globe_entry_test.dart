import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/core/service/geo_data.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/setting/entries/globe.dart';
import 'package:server_box/view/page/setting/group.dart';
import 'package:server_box/view/page/setting/helpers.dart';

import '../../helpers/geo_fixture.dart';
import '../../helpers/test_db.dart';

class _TestGlobeHost extends ConsumerStatefulWidget {
  const _TestGlobeHost({required this.onGroup});

  final void Function(SettingsGroup group) onGroup;

  @override
  ConsumerState<_TestGlobeHost> createState() => _TestGlobeHostState();
}

class _TestGlobeHostState extends AppSettingsHost<_TestGlobeHost> {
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
    final group = buildGlobeSettings();
    widget.onGroup(group);
    return Scaffold(
      body: SingleChildScrollView(child: SettingsGroupView(group)),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDoc;

  setUpAll(() {
    tempDoc = Directory.systemTemp.createTempSync('server_box_globe_test_');
    Paths.doc = tempDoc.path;
  });

  tearDownAll(() {
    if (tempDoc.existsSync()) {
      tempDoc.deleteSync(recursive: true);
    }
  });

  setUp(() async {
    await openTestDb();
    await removeGeoVectors();
  });

  tearDown(() async {
    await removeGeoVectors();
    await closeTestDb();
  });

  Future<void> pumpUntilFound(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 30; i++) {
      if (finder.evaluate().isNotEmpty) return;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
  }

  Future<SettingsGroup> pumpGlobe(WidgetTester tester) async {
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
              return _TestGlobeHost(onGroup: (g) => group = g);
            },
          ),
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
    return group;
  }

  testWidgets('buildGlobeSettings returns globe group with missing geo data state', (
    tester,
  ) async {
    final group = await pumpGlobe(tester);

    expect(group.title, app_locale.l10n.globe);
    expect(group.rows.length, 2);
    expect(group.rows[0].label, app_locale.l10n.globe);
    expect(group.rows[0].keywords, app_locale.l10n.globeEnabledTip);
    expect(group.rows[1].label, app_locale.l10n.geoData);
    expect(group.rows[1].keywords, app_locale.l10n.geoDataTip);

    expect(find.text(app_locale.l10n.geoDataMissing), findsOneWidget);
    expect(find.text(libL10n.download), findsOneWidget);
    expect(find.text(libL10n.update), findsNothing);
    expect(find.text(libL10n.delete), findsNothing);
  });

  testWidgets('toggling globeEnabled off disables geo data scope and persists', (
    tester,
  ) async {
    Stores.setting.globeEnabled.put(true);
    await pumpGlobe(tester);

    var scope = tester.widget<SettingsDisabledScope>(
      find.byType(SettingsDisabledScope),
    );
    expect(scope.enabled, isTrue);

    await tester.tap(find.byType(Switch));
    await tester.pump();

    expect(Stores.setting.globeEnabled.fetch(), isFalse);
    scope = tester.widget<SettingsDisabledScope>(
      find.byType(SettingsDisabledScope),
    );
    expect(scope.enabled, isFalse);
  });

  testWidgets('shows installed geo data metadata and updates on revision', (
    tester,
  ) async {
    await pumpGlobe(tester);
    expect(find.text(app_locale.l10n.geoDataMissing), findsOneWidget);

    await tester.runAsync(() => installGeoVectors());
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump();

    expect(find.textContaining('2026-09'), findsOneWidget);
    expect(find.text(libL10n.update), findsOneWidget);
    expect(find.text(libL10n.delete), findsOneWidget);
    expect(find.text(libL10n.download), findsNothing);
  });

  testWidgets('delete action asks confirmation and removes geo data when confirmed', (
    tester,
  ) async {
    await tester.runAsync(() => installGeoVectors());
    await pumpGlobe(tester);
    await pumpUntilFound(tester, find.text(libL10n.delete));

    expect(find.text(libL10n.delete), findsOneWidget);

    // Cancel keeps data installed
    await tester.tap(find.text(libL10n.delete));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text(libL10n.askContinue(libL10n.delete)), findsOneWidget);
    await tester.tap(find.text(libL10n.cancel));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(GeoData.shared.installed(), isNotNull);
    expect(find.text(libL10n.delete), findsOneWidget);

    // Confirm removes data
    await tester.tap(find.text(libL10n.delete));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text(libL10n.ok));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await pumpUntilFound(tester, find.text(app_locale.l10n.geoDataMissing));

    expect(GeoData.shared.installed(), isNull);
    expect(find.text(app_locale.l10n.geoDataMissing), findsOneWidget);
    expect(find.text(libL10n.download), findsOneWidget);
  });
}
