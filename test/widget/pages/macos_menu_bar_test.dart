import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/app/tab.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/home_tab.dart';
import 'package:server_box/view/page/macos_menu_bar.dart';

import '../../helpers/test_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(openTestDb);
  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('about'), null);
    await closeTestDb();
  });

  Future<BuildContext> pumpContext(WidgetTester tester) async {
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
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    await tester.pump();
    return captured;
  }

  testWidgets('builds Server Box, Navigate, and Info top-level menus', (
    tester,
  ) async {
    final ctx = await pumpContext(tester);
    var settingsTapped = 0;
    final selectedTabs = <int>[];
    const settingsShortcut = SingleActivator(
      LogicalKeyboardKey.comma,
      meta: true,
    );

    final menus = MacOSMenuBarManager.buildMenuBar(
      ctx,
      selectedTabs.add,
      onSettings: () => settingsTapped++,
      settingsShortcut: settingsShortcut,
    );

    expect(menus.length, 3);
    expect(menus[0].label, 'Server Box');
    expect(menus[1].label, libL10n.menuNavigate);
    expect(menus[2].label, libL10n.menuInfo);

    // App menu items: About, Settings, Quit
    final appItems = menus[0].menus.cast<PlatformMenuItem>();
    expect(appItems.length, 3);
    expect(appItems[0].label, libL10n.about);
    expect(appItems[1].label, libL10n.menuSettings);
    expect(appItems[1].shortcut, settingsShortcut);
    expect(appItems[2].label, libL10n.menuQuit);
    expect(
      appItems[2].shortcut,
      const SingleActivator(LogicalKeyboardKey.keyQ, meta: true),
    );

    // Invoking settings callback
    appItems[1].onSelected!();
    expect(settingsTapped, 1);

    // Invoking about sends method call on 'about' channel
    final aboutCalls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('about'), (call) async {
          aboutCalls.add(call);
          return null;
        });
    appItems[0].onSelected!();
    await tester.pump();
    expect(aboutCalls.map((c) => c.method), ['showAboutPanel']);

    // Info menu items
    final infoItems = menus[2].menus.cast<PlatformMenuItem>();
    expect(infoItems.length, 2);
    expect(infoItems[0].label, app_locale.l10n.menuGitHubRepository);
    expect(infoItems[1].label, libL10n.menuHelp);
  });

  testWidgets('Navigate menu maps homeTabs with Cmd+1..9 shortcuts and callbacks', (
    tester,
  ) async {
    final tabs = AppTab.values.take(4).toList();
    Stores.setting.homeTabs.put(tabs);
    final ctx = await pumpContext(tester);
    final selected = <int>[];

    final menus = MacOSMenuBarManager.buildMenuBar(
      ctx,
      selected.add,
      onSettings: () {},
    );

    final navItems = menus[1].menus.cast<PlatformMenuItem>();
    expect(navItems.length, tabs.length);
    for (var i = 0; i < tabs.length; i++) {
      expect(navItems[i].label, tabs[i].label);
      expect(navItems[i].shortcut, isA<SingleActivator>());
      final activator = navItems[i].shortcut! as SingleActivator;
      expect(activator.meta, isTrue);
      navItems[i].onSelected!();
    }
    expect(selected, [0, 1, 2, 3]);
    expect(
      (navItems[0].shortcut! as SingleActivator).trigger,
      LogicalKeyboardKey.digit1,
    );
    expect(
      (navItems[3].shortcut! as SingleActivator).trigger,
      LogicalKeyboardKey.digit4,
    );
  });

  testWidgets('Navigate menu omits shortcut for tab indices >= 9', (
    tester,
  ) async {
    // Repeat tabs to exceed 9 entries (AppTab.values has 9 distinct entries,
    // which homeTabs deduplicates; test buildNavigateMenuItems directly).
    final tabs = List<AppTab>.generate(
      10,
      (i) => AppTab.values[i % AppTab.values.length],
    );
    await pumpContext(tester);

    final navItems = MacOSMenuBarManager.buildNavigateMenuItems(
      app_locale.l10n,
      tabs,
      (_) {},
    );
    expect(navItems.length, 10);
    expect(
      (navItems[8].shortcut! as SingleActivator).trigger,
      LogicalKeyboardKey.digit9,
    );
    expect(navItems[9].shortcut, isNull);
  });
}
