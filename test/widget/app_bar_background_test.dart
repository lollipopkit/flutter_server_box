import 'dart:async';
import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:fl_lib/theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/app.dart';
import 'package:server_box/data/store/pve.dart';
import 'package:server_box/data/store/setting.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/test_db.dart';

/// A 1x1 PNG, so that `Image.file` has something it can actually decode.
const _png = <int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, //
  0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
  0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
  0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
  0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
  0x42, 0x60, 0x82,
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SettingStore setting;

  setUp(() async {
    // The tables, not only a connection: the intro's Virtualization page
    // reads the PVE table to decide what to say.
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

  (ThemeData, ThemeData) themesOf(WidgetTester tester) {
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    return (app.theme!, app.darkTheme!);
  }

  /// The background the page holding [label] is carrying.
  AppBackground backgroundOf(WidgetTester tester, String label) =>
      tester.widget<AppBackground>(
        find
            .ancestor(
              of: find.text(label),
              matching: find.byType(AppBackground),
            )
            .first,
      );

  testWidgets('a page holds the background while it moves, and only while', (
    tester,
  ) async {
    final file = File('${Directory.systemTemp.path}/sbm_page_backdrop.png')
      ..writeAsBytesSync(_png);
    addTearDown(() => file.deleteSync());
    setting.appBackgroundStyle.put(BackgroundStyle.image);
    setting.appBackgroundPath.put(file.path);

    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        theme: ThemeData(pageTransitionsTheme: AppPageTransitions.backgrounded),
        home: const Scaffold(body: Text('first')),
      ),
    );

    unawaited(
      navigator.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('second')),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // Both pages are transparent, so the one arriving is only a surface of its
    // own if it is carrying the background; the one below hands it back, and
    // is what is seen where the arriving page has not covered it yet.
    expect(backgroundOf(tester, 'second').visible, isTrue);
    expect(backgroundOf(tester, 'first').visible, isFalse);

    await tester.pumpAndSettle();
    // And at rest the one behind the whole app is what is being looked at, so
    // a page carrying a copy of it would be a second layer drawing the same
    // picture in its own box.
    expect(backgroundOf(tester, 'second').visible, isFalse);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('the bar goes with a background image', (tester) async {
    final file = File(
      '${Directory.systemTemp.path}/sbm_appbar_background_test.png',
    )..writeAsBytesSync(_png);
    addTearDown(() => file.deleteSync());

    setting.appBackgroundStyle.put(BackgroundStyle.image);
    setting.appBackgroundPath.put(file.path);

    await tester.pumpWidget(const ProviderScope(child: MyApp()));
    // The intro's steps are decided outside the fake clock (the secret key's
    // step asks Rust).
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pumpAndSettle();

    final (light, dark) = themesOf(tester);
    for (final theme in [light, dark]) {
      // The page under the bar is transparent, so an opaque bar here is a strip
      // of a colour the wallpaper does not have, across the top of it.
      expect(
        theme.appBarTheme.backgroundColor,
        Colors.transparent,
        reason: 'the bar is not see-through over the wallpaper',
      );
      expect(theme.scaffoldBackgroundColor, Colors.transparent);
      expect(theme.pageTransitionsTheme, same(AppPageTransitions.backgrounded));
    }

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('without a background the bar keeps the scheme surface', (
    tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: MyApp()));
    // The intro's steps are decided outside the fake clock (the secret key's
    // step asks Rust).
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pumpAndSettle();

    final (light, dark) = themesOf(tester);
    for (final theme in [light, dark]) {
      // Null rather than the surface itself: the bar resolving the scheme is
      // Material's default and stays reachable through the theme.
      expect(theme.appBarTheme.backgroundColor, isNull);
      expect(theme.scaffoldBackgroundColor, isNot(Colors.transparent));
      expect(
        theme.pageTransitionsTheme,
        isNot(same(AppPageTransitions.backgrounded)),
      );
    }

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
