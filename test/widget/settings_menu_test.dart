import 'dart:convert';
import 'dart:io';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:fl_lib/theme.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/terminal/palette_codec.dart';
import 'package:server_box/data/model/terminal/theme_mode.dart';
import 'package:server_box/data/res/terminal_palettes.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/agent/settings.dart';
import 'package:server_box/view/page/route/credentials_page.dart';
import 'package:server_box/view/page/setting/app_page.dart';
import 'package:server_box/view/page/setting/entries/terminal_palette_studio.dart';
import 'package:server_box/view/page/setting/entry.dart';
import 'package:server_box/view/page/setting/menu.dart';
import 'package:server_box/view/page/setting/nodes.dart';
import 'package:server_box/view/widget/edge_fade_scroll.dart';
import 'package:server_box/view/widget/nav_rail.dart';

import '../helpers/test_db.dart';

/// One tree, two ways of walking it.
///
/// Above 800 it is a menu beside the content, showing every level and opening
/// branches in place. Below, it starts as a list of what there is; picking a row
/// goes in, and the level it landed on becomes a bar of tabs floating over the
/// content. Either way the bar at the top names what is being shown.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  // `Paths.doc` is `late final`, so it is set once for the process. The globe's
  // data row reads it while it builds, and it builds now that the group it is
  // in is a card rather than a tile that has to be opened.
  var pathsSet = false;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('server-box-settings-');
    if (!pathsSet) {
      Paths.doc = tempDir.path;
      pathsSet = true;
    }
    await openTestDb();
    // In memory: a real write started in a `testWidgets` body never lets go of
    // the box's lock, and this page writes on nearly every switch.
    // The server order page reads it as soon as it is shown.
  });

  tearDownAll(() async {
    if (pathsSet && Directory(Paths.doc).existsSync()) {
      await Directory(Paths.doc).delete(recursive: true);
    }
  });

  tearDown(() async {
    await getIt.reset();
    await closeTestDb();
    await tempDir.delete(recursive: true);
  });

  /// A row of the menu, and only a row of it: several of these titles are also
  /// words in the settings beside or behind it.
  Finder menuRow(String title) => find.descendant(
    of: find.byKey(settingsMenuKey),
    matching: find.text(title),
  );

  /// A tab of the floating bar, told apart from the settings behind it.
  Finder tabRow(String title) => find.descendant(
    of: find.byKey(settingsTabsKey),
    matching: find.text(title),
  );

  /// A tab of the row over the content, which is what a wide window has
  /// instead of the floating bar.
  Finder headerTab(String title) => find.descendant(
    of: find.byKey(settingsHeaderKey),
    matching: find.text(title),
  );

  /// The way back out, which is the title bar's own button and the only one on
  /// the screen — the tabs show the level and nothing else.
  final backBtn = find.byType(BackButton);

  /// The way out of settings pushed onto a wide window.
  final headerBack = find.descendant(
    of: find.byKey(settingsHeaderKey),
    matching: find.byType(BackButton),
  );

  String barTitle(WidgetTester tester) => tester
      .widget<Text>(
        find
            .descendant(of: find.byType(AppBar), matching: find.byType(Text))
            .first,
      )
      .data!;

  Future<void> settle(WidgetTester tester, [int frames = 10]) async {
    // Counted out rather than settled: the menu animates open and closed, and
    // `pumpAndSettle` on a tree with a frame always scheduled waits ten minutes.
    for (var i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  /// Pushed rather than shown as the home page, which is how it is reached and
  /// what decides whether the bar has anything to go back with.
  ///
  /// [reduceMotion] stands in for the device's own switch, which `MotionScope`
  /// reads in the app and nothing reads here.
  Future<void> pump(
    WidgetTester tester, {
    required double width,
    double height = 900,
    FakeViewPadding? padding,
    bool reduceMotion = false,
    ThemeData? theme,
    bool rail = true,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, height);
    if (padding != null) {
      tester.view.padding = padding;
      tester.view.viewPadding = padding;
    }
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: theme,
          localizationsDelegates: const [
            ...appLocalizationsDelegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => ResponsivePoints.builder(
            context,
            MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(disableAnimations: reduceMotion),
              child: child!,
            ),
          ),
          home: Scaffold(
            body: Builder(
              builder: (ctx) => TextButton(
                onPressed: () => Navigator.of(ctx).push(
                  MaterialPageRoute<void>(
                    builder: (page) => RailBeside(present: rail, child: const SettingsPage()),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await settle(tester);
    addTearDown(() => tester.pumpWidget(const SizedBox.shrink()));
  }

  testWidgets('a wide window shows the menu beside the content', (
    tester,
  ) async {
    await pump(tester, width: 1200);

    expect(menuRow(libL10n.app), findsOneWidget);
    expect(menuRow(libL10n.server), findsOneWidget);
    expect(menuRow(libL10n.terminal), findsOneWidget);
    expect(menuRow(libL10n.file), findsOneWidget);
    expect(menuRow(libL10n.about), findsOneWidget);
    // The one level of nesting there is stays shut until asked for.
    expect(menuRow(libL10n.sequence), findsNothing);
    expect(find.byKey(settingsTabsKey), findsNothing);
  });

  testWidgets('wide, beside the rail, the header has no way back', (
    tester,
  ) async {
    await pump(tester, width: 1200);

    expect(find.byType(AppBar), findsNothing);
    expect(headerBack, findsNothing);
  });

  testWidgets('wide with no rail beside, the header leads out', (tester) async {
    await pump(tester, width: 1200, rail: false);

    expect(find.byType(AppBar), findsNothing);
    await tester.tap(headerBack);
    await settle(tester, 40);
    expect(find.byType(SettingsPage), findsNothing);
  });

  testWidgets('narrow, the bar leads out of the settings at their root', (
    tester,
  ) async {
    await pump(tester, width: 600);

    await tester.tap(backBtn);
    await settle(tester, 40);
    expect(find.byType(SettingsPage), findsNothing);
  });

  testWidgets('searching names the results over the content', (tester) async {
    await pump(tester, width: 1200);
    await tester.enterText(find.byType(TextField).first, 'zzzz');
    await settle(tester);

    expect(
      find.descendant(
        of: find.byKey(settingsHeaderKey),
        matching: find.text(libL10n.search),
      ),
      findsOneWidget,
    );
  });

  testWidgets('the wide menu is a rail, not a list of cards', (tester) async {
    await pump(tester, width: 1200);

    // One kind of row, each with the mark for its subject: cards among rails
    // would read as two menus rather than as one with something open in it.
    expect(
      find.descendant(
        of: find.byKey(settingsMenuKey),
        matching: find.byType(Icon),
      ),
      findsWidgets,
    );
    expect(
      find.descendant(
        of: find.byKey(settingsMenuKey),
        matching: find.byType(CardX),
      ),
      findsNothing,
    );
  });

  testWidgets('a subject shows what is inside it over the content', (
    tester,
  ) async {
    await pump(tester, width: 1200);

    await tester.tap(menuRow(libL10n.server));
    await settle(tester);

    // The menu is one row per subject; what a subject holds is not in it.
    expect(menuRow(libL10n.sequence), findsNothing);
    expect(menuRow(libL10n.general), findsNothing);
    // It is the row over the content, headed by the subject's own name.
    expect(headerTab(libL10n.server), findsOneWidget);
    expect(headerTab(libL10n.general), findsOneWidget);
    expect(headerTab(libL10n.sequence), findsOneWidget);
    // No bar at all on a wide window: the menu says which subject, and the
    // header over the content says which page and carries the two buttons
    // that act on the settings as a whole.
    expect(find.byType(AppBar), findsNothing);
  });

  testWidgets('a page under a subject is reached by its tab', (tester) async {
    await pump(tester, width: 1200);
    await tester.tap(menuRow(libL10n.server));
    await settle(tester);

    final scheme = Theme.of(
      tester.element(find.byKey(settingsHeaderKey)),
    ).colorScheme;
    Color? fillOf(String title) {
      final pill = find
          .ancestor(of: headerTab(title), matching: find.byType(Container))
          .first;
      final decoration =
          tester.widget<Container>(pill).decoration as ShapeDecoration?;
      return decoration?.color;
    }

    // What is first inside the subject, rather than a row of tabs with none of
    // them on.
    expect(fillOf(libL10n.general), scheme.secondaryContainer);
    expect(fillOf(libL10n.sequence), Colors.transparent);

    await tester.tap(headerTab(libL10n.sequence));
    await settle(tester, 20);

    expect(fillOf(libL10n.sequence), scheme.secondaryContainer);
    expect(fillOf(libL10n.general), Colors.transparent);
  });

  testWidgets('one appearance page holds the theme and the font', (
    tester,
  ) async {
    await pump(tester, width: 1200);
    await tester.tap(menuRow(libL10n.app));
    await settle(tester);

    // One leaf rather than two: as two pages each held a group the other's
    // name would have covered — "Appearance" over the theme's own rows, and a
    // page called Font with one group called Font inside it.
    expect(headerTab(libL10n.appearanceSettings), findsOneWidget);
    expect(headerTab(libL10n.theme), findsNothing);
    expect(headerTab(libL10n.font), findsNothing);

    await tester.tap(headerTab(libL10n.appearanceSettings));
    await settle(tester);
    final content = find.byType(AppSettingsPage);
    // Both groups on the one page, each heading drawn once — and the page's
    // own name is not one of them, since the tab above already says it.
    expect(
      find.descendant(
        of: content,
        matching: find.text(libL10n.theme.toUpperCase()),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: content,
        matching: find.text(libL10n.font.toUpperCase()),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: content,
        matching: find.text(libL10n.appearanceSettings.toUpperCase()),
      ),
      findsNothing,
    );
    expect(find.widgetWithText(ListTile, libL10n.themeMode), findsOneWidget);
    expect(
      find.widgetWithText(ListTile, libL10n.primaryColorSeed),
      findsOneWidget,
    );
    expect(
      find.widgetWithText(ListTile, libL10n.appearancePreset),
      findsOneWidget,
    );
    // The font is on the page the theme is on rather than one tap away, which
    // is what the merge is for.
    expect(
      find.widgetWithText(ListTile, libL10n.appearanceFontFamilies),
      findsOneWidget,
    );
    for (final label in [
      libL10n.appearanceThemeInstall,
      libL10n.appearanceThemeStore,
      libL10n.appearanceFontImport,
    ]) {
      expect(
        find.descendant(
          of: find.widgetWithText(ListTile, label),
          matching: find.byIcon(Icons.keyboard_arrow_right),
        ),
        findsOneWidget,
      );
    }
    for (final label in [
      libL10n.themeMode,
      libL10n.primaryColorSeed,
      libL10n.appearancePreset,
    ]) {
      expect(
        find.descendant(
          of: find.widgetWithText(ListTile, label),
          matching: find.byIcon(Icons.keyboard_arrow_right),
        ),
        findsNothing,
      );
    }
    final installTile = find.widgetWithText(
      ListTile,
      libL10n.appearanceThemeInstall,
    );
    final installTip = tester.widget<TipText>(
      find.descendant(of: installTile, matching: find.byType(TipText)),
    );
    expect(
      installTip.tip,
      '${libL10n.appearanceThemeSchemaRange}: ${ThemePackages.supportedSchemaRange}',
    );
    expect(tester.widget<ListTile>(installTile).subtitle, isNull);
    expect(
      find.widgetWithText(ListTile, libL10n.appearanceCardCorners),
      findsNothing,
    );
    expect(find.widgetWithText(ListTile, libL10n.opacity), findsNothing);

    final image = File('${tempDir.path}/custom.png');
    image.writeAsBytesSync(
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/lXcAAAAASUVORK5CYII=',
      ),
    );
    Stores.setting.appThemePreset.put('custom');
    Stores.setting.appBackgroundStyle.put(BackgroundStyle.image);
    Stores.setting.appBackgroundPath.put(image.path);
    // The rows a custom theme adds are read off the store while the page is
    // built, and nothing here went through the sheet that would rebuild it —
    // so the page is left and come back to, which is what a rebuild is.
    await tester.tap(headerTab(libL10n.general));
    await settle(tester);
    await tester.tap(headerTab(libL10n.appearanceSettings));
    await settle(tester);
    expect(
      find.widgetWithText(ExpansionTile, libL10n.appearanceCorners),
      findsOneWidget,
    );
    expect(
      find.widgetWithText(ListTile, libL10n.appearanceCardCorners),
      findsNothing,
    );
    await tester.ensureVisible(
      find.widgetWithText(ExpansionTile, libL10n.appearanceCorners),
    );
    await tester.tap(
      find.widgetWithText(ExpansionTile, libL10n.appearanceCorners),
    );
    await settle(tester);
    expect(
      find.widgetWithText(ListTile, libL10n.appearanceCardCorners),
      findsOneWidget,
    );
    expect(
      find.widgetWithText(ListTile, libL10n.appearanceTileCorners),
      findsOneWidget,
    );
    expect(
      find.widgetWithText(ListTile, libL10n.appearanceButtonCorners),
      findsOneWidget,
    );
    expect(find.widgetWithText(ListTile, libL10n.opacity), findsOneWidget);

    // Still the same page: the font rows were under all of it.
    expect(
      find.widgetWithText(ListTile, libL10n.appearanceFontImport),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.widgetWithText(ListTile, libL10n.appearanceFontImport),
        matching: find.byIcon(Icons.keyboard_arrow_right),
      ),
      findsOneWidget,
    );
  });

  for (final (legacyMode, expectedMode) in [
    (3, ThemeMode.dark),
    (4, ThemeMode.system),
  ]) {
    test(
      'migrates legacy theme mode $legacyMode to AMOLED and $expectedMode',
      () async {
        Stores.setting.themeMode.put(legacyMode);
        await ThemePackages.prepareSelectedTheme();
        expect(Stores.setting.appThemePreset.fetch(), 'amoled');
        expect(Stores.setting.themeMode.fetch(), expectedMode.index);
        expect(ThemePackages.effectiveMode, expectedMode);
        expect(ThemePackages.activeTheme!.lockedMode, isNull);
        // Subsequent startup must preserve a new user preference.
        Stores.setting.themeMode.put(ThemeMode.light.index);
        await ThemePackages.prepareSelectedTheme();
        expect(Stores.setting.themeMode.fetch(), ThemeMode.light.index);
        expect(ThemePackages.effectiveMode, ThemeMode.light);
      },
    );
  }

  testWidgets(
    'theme arrow preview cancels with Escape and commits with Enter',
    (tester) async {
      ThemePackages.select(
        ThemePackages.defaultTheme,
        preset: BuiltinTheme.defaultTheme.id,
      );
      final originalSeed = Stores.setting.colorSeed.fetch();
      await tester.runAsync(
        () => ThemePackages.loadBuiltin(BuiltinTheme.amoled),
      );
      await pump(tester, width: 1200);
      await tester.tap(menuRow(libL10n.app));
      await settle(tester);
      await tester.tap(headerTab(libL10n.appearanceSettings));
      await settle(tester);
      final row = find.widgetWithText(ListTile, libL10n.appearancePreset);
      await tester.tap(row);
      await settle(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await settle(tester);
      expect(ThemePackages.preview.value?.id, 'amoled');
      expect(ThemePackages.activePalette(dark: true)['surface'], 0xff000000);
      expect(Stores.setting.appThemePreset.fetch(), 'default');
      expect(Stores.setting.colorSeed.fetch(), originalSeed);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);
      expect(find.byType(RowsSheet), findsNothing);
      expect(ThemePackages.preview.value, isNull);
      expect(Stores.setting.appThemePreset.fetch(), 'default');
      expect(ThemePackages.activeTheme!.id, 'default');

      await tester.tap(row);
      await settle(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await settle(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await settle(tester);
      expect(find.byType(RowsSheet), findsNothing);
      expect(ThemePackages.preview.value, isNull);
      expect(Stores.setting.appThemePreset.fetch(), 'amoled');
    },
  );

  testWidgets('remote desktop is a group under Server, not its own tab', (
    tester,
  ) async {
    await pump(tester, width: 1200);
    final l10n = AppLocalizations.of(
      tester.element(find.byKey(settingsMenuKey)),
    )!;
    expect(menuRow(l10n.remoteDesktop), findsNothing);
    await tester.tap(menuRow(libL10n.server));
    await settle(tester);
    expect(headerTab(l10n.remoteDesktop), findsNothing);
    final idleRow = find.text(l10n.remoteSessionIdleTimeout);
    await tester.scrollUntilVisible(
      idleRow,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(idleRow, findsOneWidget);
  });

  testWidgets('built-in presets apply their appearance without a package', (
    tester,
  ) async {
    await pump(tester, width: 1200);
    await tester.tap(menuRow(libL10n.app));
    await settle(tester);
    await tester.tap(headerTab(libL10n.appearanceSettings));
    await settle(tester);
    for (final builtin in BuiltinTheme.values.reversed) {
      await tester.tap(
        find.widgetWithText(ListTile, libL10n.appearancePreset),
      );
      await settle(tester);
      late ThemePackage theme;
      await tester.runAsync(() async {
        await tester.tap(
          find
              .text(
                builtin == BuiltinTheme.defaultTheme
                    ? libL10n.defaultLabel
                    : builtin.label,
              )
              .last,
        );
        theme = await ThemePackages.loadBuiltin(builtin);
      });
      await settle(tester);
      expect(Stores.setting.appThemePreset.fetch(), theme.id);
      expect(Stores.setting.colorSeed.fetch(), theme.seed);
      expect(Stores.setting.themeMode.fetch(), theme.mode);
      expect(Stores.setting.appThemePackage.fetch(), isEmpty);
      expect(Stores.setting.appBackgroundStyle.fetch(), BackgroundStyle.none);
      expect(Stores.setting.appCardRadius.fetch(), theme.cardRadius);
      final modeRow = tester.widget<ListTile>(
        find.widgetWithText(ListTile, libL10n.themeMode),
      );
      expect(modeRow.enabled, theme.lockedMode == null);
      if (theme.lockedMode != null) {
        expect(modeRow.onTap, isNull);
        expect(
          (modeRow.subtitle as Text).data,
          libL10n.appearanceThemeModeLocked(
            theme.lockedMode == ThemeMode.dark ? libL10n.dark : libL10n.bright,
          ),
        );
      } else {
        expect(modeRow.subtitle, isNull);
        expect(modeRow.onTap, isNotNull);
      }
    }
  });

  testWidgets('a subject with one page gets no tabs', (tester) async {
    await pump(tester, width: 1200);

    await tester.tap(menuRow(libL10n.about));
    await settle(tester);

    // The header stays — it names the page and carries the two buttons that
    // act on the settings as a whole — but a row with one tab on it would say
    // only what the name beside it just said. The other top-level pages are
    // not its siblings either; that is the menu's job.
    expect(headerTab(libL10n.about), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(settingsHeaderKey),
        matching: find.byType(EdgeFadeScroll),
      ),
      findsNothing,
    );
  });

  testWidgets('the search reaches a page without its subject', (tester) async {
    await pump(tester, width: 1200);

    await tester.enterText(find.byType(TextField).first, 'sequence');
    await settle(tester, 20);

    // Named by what it is under, since three pages here are called "General".
    final hit = find.descendant(
      of: find.byKey(settingsResultsKey),
      matching: find.widgetWithText(ListTile, libL10n.sequence),
    );
    expect(hit, findsOneWidget);
    // The count is a heading over the results, not a bar's title: most of
    // what a search matches is rows, and a bar cannot count those.
    expect(find.text('1 ${libL10n.result}'.toUpperCase()), findsOneWidget);

    await tester.tap(hit);
    await settle(tester, 20);

    // Gone the moment it has been used: the search is a way to a page, not a
    // place to stay.
    expect(find.text('1 ${libL10n.result}'.toUpperCase()), findsNothing);
    expect(headerTab(libL10n.sequence), findsOneWidget);
  });

  testWidgets('typing the first character keeps the caret in the field', (
    tester,
  ) async {
    await pump(tester, width: 1200);

    final field = find.byType(TextField).first;
    FocusNode? nodeOf() => tester.widget<TextField>(field).focusNode;

    await tester.showKeyboard(field);
    await settle(tester);
    expect(nodeOf()?.hasFocus, isTrue);

    // The one that turns the search on, which used to swap the page of the
    // content navigator — and a route arriving takes the focus with it, from
    // a field that is not even inside that navigator.
    await tester.enterText(field, 'u');
    await settle(tester, 20);

    expect(
      nodeOf()?.hasFocus,
      isTrue,
      reason: 'the first character must not push a route',
    );
  });

  testWidgets('a result that stops matching leaves rather than vanishing', (
    tester,
  ) async {
    await pump(tester, width: 1200);

    final field = find.byType(TextField).first;
    // Scoped to the results: the page they are drawn over is still in the
    // tree under them, and "Language" is a row on that page too.
    final row = find.descendant(
      of: find.byKey(settingsResultsKey),
      matching: find.widgetWithText(ListTile, libL10n.language),
    );

    await tester.enterText(field, libL10n.language);
    await settle(tester, 20);
    expect(row, findsOneWidget);

    // Narrowed to nothing. The row is gone from the build, which is exactly
    // when it has to still be on screen: a list that closes the gap in one
    // frame says nothing about what changed.
    await tester.enterText(field, '${libL10n.language}zzz');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(row, findsOneWidget);

    await settle(tester, 20);
    expect(row, findsNothing);
    expect(find.text(libL10n.empty), findsOneWidget);
  });

  testWidgets('a search that matches nothing says so', (tester) async {
    await pump(tester, width: 1200);

    await tester.enterText(find.byType(TextField).first, 'zzzz');
    await settle(tester, 20);

    expect(find.text(libL10n.empty), findsOneWidget);
  });

  testWidgets('a narrow window opens on the list, with no tabs over it', (
    tester,
  ) async {
    await pump(tester, width: 500);

    expect(barTitle(tester), libL10n.setting);
    // Every first-level row, and nothing named twice: a bar of tabs here would
    // repeat the list under it.
    expect(menuRow(libL10n.app), findsOneWidget);
    expect(menuRow(libL10n.server), findsOneWidget);
    expect(menuRow(libL10n.about), findsOneWidget);
    expect(find.byKey(settingsTabsKey), findsNothing);
    // And the settings are still leavable.
    expect(find.byType(BackButton), findsOneWidget);

    // A whole screen of rows that lead somewhere, drawn as the settings they
    // lead to are.
    final tiles = find.descendant(
      of: find.byKey(settingsMenuKey),
      matching: find.byType(ListTile),
    );
    expect(tiles, findsWidgets);
    for (final tile in tester.widgetList<ListTile>(tiles)) {
      expect(tile.leading, isNotNull);
    }
  });

  testWidgets('picking a row goes in and brings up its level as tabs', (
    tester,
  ) async {
    await pump(tester, width: 500);

    await tester.tap(menuRow(libL10n.server));
    await settle(tester, 20);

    expect(find.byKey(settingsTabsKey), findsOneWidget);
    expect(tabRow(libL10n.sequence), findsOneWidget);
    // What is first inside it, rather than a row of tabs with none of them on.
    expect(barTitle(tester), libL10n.general);
    // One way back, in the bar at the top. A second at the foot was the same
    // move twice on one screen.
    expect(backBtn, findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(settingsTabsKey),
        matching: find.byIcon(Icons.arrow_back),
      ),
      findsNothing,
    );
  });

  testWidgets('the tabs rise into place rather than appearing', (tester) async {
    await pump(tester, width: 500);

    await tester.tap(menuRow(libL10n.server));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    final midway = tester.getTopLeft(find.byKey(settingsTabsKey)).dy;

    await settle(tester, 20);
    final settled = tester.getTopLeft(find.byKey(settingsTabsKey)).dy;

    // Still on its way up from under the foot of the screen.
    expect(midway, greaterThan(settled));
  });

  testWidgets('under reduced motion the tabs fade in where they stand', (
    tester,
  ) async {
    await pump(tester, width: 500, reduceMotion: true);

    await tester.tap(menuRow(libL10n.server));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    final midway = tester.getTopLeft(find.byKey(settingsTabsKey)).dy;

    await settle(tester, 20);
    expect(tester.getTopLeft(find.byKey(settingsTabsKey)).dy, midway);
  });

  testWidgets('a first-level leaf shows on its own, with no tabs', (
    tester,
  ) async {
    await pump(tester, width: 500);

    await tester.tap(menuRow(libL10n.about));
    await settle(tester, 20);

    expect(barTitle(tester), libL10n.about);
    // Nothing to move between. A bar with one tab on it would say what the
    // title above it just said.
    expect(find.byKey(settingsTabsKey), findsNothing);

    // Which leaves the bar's own button as the way back to the list — it leads
    // out of the level while there is one, not out of the settings.
    await tester.tap(find.byType(BackButton));
    await settle(tester, 20);
    expect(menuRow(libL10n.about), findsOneWidget);
    expect(barTitle(tester), libL10n.setting);
  });

  testWidgets('the way back leads to the list, and drops the tabs', (
    tester,
  ) async {
    await pump(tester, width: 500);

    await tester.tap(menuRow(libL10n.server));
    await settle(tester, 20);
    await tester.tap(backBtn);
    await settle(tester, 20);

    expect(barTitle(tester), libL10n.setting);
    expect(find.byKey(settingsTabsKey), findsNothing);
    expect(menuRow(libL10n.terminal), findsOneWidget);
  });

  testWidgets('the bar is as wide as the level on it', (tester) async {
    await pump(tester, width: 500);

    await tester.tap(menuRow(l10n.settingsCredentials));
    await settle(tester, 20);
    final four = tester.getSize(find.byKey(settingsTabsKey)).width;

    await tester.tap(backBtn);
    await settle(tester, 20);
    await tester.tap(menuRow(libL10n.file));
    await settle(tester, 20);

    // Two tabs is a shorter bar than three.
    expect(tester.getSize(find.byKey(settingsTabsKey)).width, lessThan(four));
  });

  /// The mask over the bar, which is only there while there is something to
  /// mask — so this is `findsNothing` as often as it is `findsOneWidget`.
  Finder edgeFade() => find.ancestor(
    of: find.byKey(settingsTabsKey),
    matching: find.byType(ShaderMask),
  );

  testWidgets('a level that fits its window is not faded', (tester) async {
    await pump(tester, width: 500);

    await tester.tap(menuRow(libL10n.file));
    await settle(tester, 20);

    expect(edgeFade(), findsNothing);
  });

  testWidgets('a level wider than its window fades at the edge', (
    tester,
  ) async {
    // Narrow enough that the app group's leaves cannot all be on screen.
    await pump(tester, width: 320);

    await tester.tap(menuRow(libL10n.app));
    await settle(tester, 20);

    expect(edgeFade(), findsOneWidget);
  });

  testWidgets('a tab several along does not announce the ones passed through', (
    tester,
  ) async {
    await pump(tester, width: 500);

    await tester.tap(menuRow(libL10n.app));
    await settle(tester, 20);

    // A later tab in the app group, so the animation crosses others.
    final target = AppLocalizations.of(
      tester.element(find.byKey(settingsTabsKey)),
    )!.homeTabs;
    final titles = <String>[barTitle(tester)];

    await tester.ensureVisible(tabRow(target));
    await settle(tester, 20);
    await tester.tap(tabRow(target));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 20));
      final title = barTitle(tester);
      if (title != titles.last) titles.add(title);
    }

    // Where it started and where it was sent, and nothing in between.
    expect(titles, [libL10n.general, target]);
  });

  testWidgets('under reduced motion a tab goes straight to its page', (
    tester,
  ) async {
    await pump(tester, width: 500, reduceMotion: true);

    await tester.tap(menuRow(libL10n.app));
    await settle(tester, 20);

    final target = AppLocalizations.of(
      tester.element(find.byKey(settingsTabsKey)),
    )!.homeTabs;
    await tester.ensureVisible(tabRow(target));
    await settle(tester, 20);
    await tester.tap(tabRow(target));
    await tester.pump();

    // In the frame the tap was handled in, with nothing scrolled past on the
    // way and the page it landed on not selected a second time mid-build.
    expect(barTitle(tester), target);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the tab being shown is filled in', (tester) async {
    await pump(tester, width: 500);
    await tester.tap(menuRow(libL10n.server));
    await settle(tester, 20);

    final scheme = Theme.of(
      tester.element(find.byKey(settingsTabsKey)),
    ).colorScheme;
    Color? fillOf(String title) {
      // The pill is around the icon, not the label — so it is a sibling of the
      // text, reached through the button's own column.
      final button = find
          .ancestor(of: tabRow(title), matching: find.byType(Column))
          .first;
      final pill = find.descendant(
        of: button,
        matching: find.byType(AnimatedContainer),
      );
      final decoration =
          tester.widget<AnimatedContainer>(pill.first).decoration
              as BoxDecoration?;
      return decoration?.color;
    }

    // Filled rather than only recoloured — a shade of grey against another is
    // not a state at a glance.
    expect(fillOf(libL10n.general), scheme.secondaryContainer);
    expect(fillOf(libL10n.sequence), isNull);
  });

  testWidgets('the leaves of a level sit side by side, and drag between', (
    tester,
  ) async {
    await pump(tester, width: 500);
    await tester.tap(menuRow(libL10n.server));
    await settle(tester, 20);

    expect(barTitle(tester), libL10n.general);

    // Dragging the content is the same move as tapping the next tab, which is
    // what putting them side by side promises.
    await tester.drag(find.byType(PageView), const Offset(-400, 0));
    await settle(tester, 20);

    expect(barTitle(tester), libL10n.sequence);
  });

  testWidgets('the list and the level are pages of one navigator', (
    tester,
  ) async {
    await pump(tester, width: 500);

    // The content navigator is the declarative one; the app's own is not.
    Navigator contentNav() => tester
        .widgetList<Navigator>(find.byType(Navigator))
        .firstWhere((n) => n.pages.isNotEmpty);

    expect(contentNav().pages.length, 1);

    await tester.tap(menuRow(libL10n.server));
    await settle(tester, 20);
    // A page arriving is a MaterialPage arriving, which is where the transition
    // comes from.
    expect(contentNav().pages.length, 2);

    await tester.tap(backBtn);
    await settle(tester, 20);
    expect(contentNav().pages.length, 1);
  });

  testWidgets('system back pops one settings page at a time', (tester) async {
    await pump(tester, width: 500);
    await tester.tap(menuRow(libL10n.server));
    await settle(tester, 20);

    final contentNavFinder = find.byWidgetPredicate(
      (widget) => widget is Navigator && widget.pages.isNotEmpty,
    );
    final contentNav = tester.state<NavigatorState>(contentNavFinder);
    final pushed = contentNav.push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('deeper settings page')),
      ),
    );
    await settle(tester);

    await tester.binding.handlePopRoute();
    await pushed;
    await settle(tester, 40);
    expect(find.text('deeper settings page'), findsNothing);
    expect(barTitle(tester), libL10n.general);

    await tester.binding.handlePopRoute();
    await settle(tester, 20);
    expect(barTitle(tester), libL10n.setting);
    expect(menuRow(libL10n.server), findsOneWidget);

    await tester.binding.handlePopRoute();
    await settle(tester, 20);
    expect(find.text('open'), findsOneWidget);
  });

  // #1819: the bar stays over every page, and on a narrow window over the bar
  // of a page pushed into the settings, so a delete of everything in it sat
  // right over a page's own delete.
  Finder deleteIn(Finder bar) => find.descendant(
    of: bar,
    matching: find.byWidgetPredicate(
      (w) =>
          (w is Icon &&
              [
                Icons.delete,
                Icons.delete_forever,
                Icons.delete_outline,
              ].contains(w.icon)) ||
          (w is Tooltip && w.message == libL10n.delete) ||
          (w is Text && w.data == l10n.clearAllSettings),
    ),
  );

  testWidgets('no bar offers to delete every setting', (tester) async {
    await pump(tester, width: 500);
    expect(deleteIn(find.byType(AppBar)), findsNothing);

    await tester.tap(menuRow(l10n.settingsCredentials));
    await settle(tester, 20);
    expect(deleteIn(find.byType(AppBar)), findsNothing);
  });

  testWidgets('nor the header over a wide window', (tester) async {
    await pump(tester, width: 1400);
    expect(deleteIn(find.byKey(settingsHeaderKey)), findsNothing);
  });

  testWidgets('clearing every setting is a row of App, and asks first', (
    tester,
  ) async {
    Stores.setting.locale.put('de');
    await pump(tester, width: 500);
    await tester.tap(menuRow(libL10n.app));
    await settle(tester, 20);

    final row = find.text(l10n.clearAllSettings);
    await tester.scrollUntilVisible(
      row,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(row);
    await settle(tester);
    expect(Stores.setting.locale.fetch(), 'de');

    // Counted down before it takes a tap.
    await tester.pump(const Duration(seconds: 4));
    await tester.tap(find.byType(CountDownBtn));
    await settle(tester);
    expect(Stores.setting.locale.fetch(), '');
  });

  testWidgets('a page opened from one narrow column covers the settings', (
    tester,
  ) async {
    await pump(tester, width: 500);
    await tester.tap(menuRow(l10n.settingsCredentials));
    await settle(tester, 20);
    final list = tester.element(find.byType(SharedCredentialsPage));
    expect(NavTargetScope.maybeOf(list), NavTarget.root);

    await tester.tap(backBtn);
    await settle(tester, 20);
    await tester.tap(menuRow(libL10n.about));
    await settle(tester, 20);
    await tester.tap(find.text(libL10n.license));
    await settle(tester, 20);
    final license = tester.element(find.byType(LicensePage));
    expect(
      Navigator.of(license),
      Navigator.of(license, rootNavigator: true),
    );
  });

  testWidgets('and takes the content column beside the menu', (tester) async {
    await pump(tester, width: 1400);
    await tester.tap(menuRow(l10n.settingsCredentials));
    await settle(tester, 20);
    final list = tester.element(find.byType(SharedCredentialsPage));
    expect(NavTargetScope.maybeOf(list), isNull);
  });

  testWidgets('credentials and network branches split shared credentials/keys/BMC/known hosts from shared nodes/Tailscale', (
    tester,
  ) async {
    await pump(tester, width: 1400);
    expect(menuRow(l10n.settingsCredentials), findsOneWidget);
    expect(menuRow(l10n.settingsNetwork), findsOneWidget);
    expect(menuRow(l10n.sharedCredentials), findsNothing);
    expect(menuRow(l10n.privateKey), findsNothing);
    expect(menuRow(l10n.sharedNodes), findsNothing);
    expect(menuRow(l10n.tailscaleAccounts), findsNothing);
    expect(menuRow(l10n.bmcAccounts), findsNothing);

    await tester.tap(menuRow(l10n.settingsCredentials));
    await settle(tester, 20);
    expect(headerTab(l10n.sharedCredentials), findsOneWidget);
    expect(headerTab(l10n.privateKey), findsOneWidget);
    expect(headerTab(l10n.bmcAccounts), findsOneWidget);
    expect(headerTab(l10n.sshKnownHostKeys), findsOneWidget);
    expect(headerTab(l10n.sharedNodes), findsNothing);

    await tester.tap(menuRow(l10n.settingsNetwork));
    await settle(tester, 20);
    expect(headerTab(l10n.sharedNodes), findsOneWidget);
    expect(headerTab(l10n.tailscaleAccounts), findsOneWidget);
  });

  testWidgets('full screen is folded into Appearance instead of its own tab', (
    tester,
  ) async {
    await pump(tester, width: 1400);
    await tester.tap(menuRow(libL10n.app));
    await settle(tester, 20);
    expect(headerTab(l10n.fullScreen), findsNothing);

    await tester.tap(headerTab(libL10n.appearanceSettings));
    await settle(tester, 20);
    final jitter = find.text(l10n.fullScreenJitter);
    await tester.scrollUntilVisible(
      jitter,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(jitter, findsOneWidget);
  });

  testWidgets('tapping a search result section heading jumps to that page', (
    tester,
  ) async {
    await pump(tester, width: 1400);
    await tester.enterText(find.byType(TextField).first, l10n.termLineHeight);
    await settle(tester, 20);

    final heading = find.descendant(
      of: find.byKey(settingsResultsKey),
      matching: find.text(SettingsSection.ssh.breadcrumb.toUpperCase()),
    );
    expect(heading, findsOneWidget);

    await tester.tap(heading);
    await settle(tester, 20);

    expect(find.byKey(settingsResultsKey), findsNothing);
    expect(headerTab(libL10n.terminal), findsOneWidget);
  });

  testWidgets('background opacity and blur stay disabled until a background image is set', (
    tester,
  ) async {
    await pump(tester, width: 1400);
    await tester.tap(menuRow(libL10n.terminal));
    await settle(tester, 20);

    final opacityRow = find.text(libL10n.opacity);
    await tester.scrollUntilVisible(
      opacityRow,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    final scopeBefore = tester.widget<AnimatedOpacity>(
      find.ancestor(of: opacityRow, matching: find.byType(AnimatedOpacity)).first,
    );
    expect(scopeBefore.opacity, lessThan(1.0));

    Stores.setting.sshBgImage.put('/tmp/bg.png');
    await settle(tester, 20);
    final scopeAfter = tester.widget<AnimatedOpacity>(
      find.ancestor(of: opacityRow, matching: find.byType(AnimatedOpacity)).first,
    );
    expect(scopeAfter.opacity, 1.0);
  });

  testWidgets('searching a duplicate page title keeps every matching page', (
    tester,
  ) async {
    await pump(tester, width: 1400);
    await tester.enterText(find.byType(TextField).first, libL10n.general);
    await settle(tester, 20);

    final hits = find.descendant(
      of: find.byKey(settingsResultsKey),
      matching: find.widgetWithText(ListTile, libL10n.general),
    );
    // App, AI, Server, and Terminal all carry a "General" leaf.
    expect(hits, findsNWidgets(4));
  });

  testWidgets('picking a wide menu subject clears an active search overlay', (
    tester,
  ) async {
    await pump(tester, width: 1400);
    await tester.enterText(find.byType(TextField).first, libL10n.language);
    await settle(tester, 20);
    expect(find.byKey(settingsResultsKey), findsOneWidget);

    await tester.tap(menuRow(libL10n.about));
    await settle(tester, 20);
    expect(find.byKey(settingsResultsKey), findsNothing);
    expect(headerTab(libL10n.about), findsOneWidget);
  });

  testWidgets('AI is a subject of its own, not a page of App', (tester) async {
    await pump(tester, width: 500);
    expect(menuRow(libL10n.ai), findsOneWidget);

    await tester.tap(menuRow(libL10n.app));
    await settle(tester, 20);
    expect(tabRow(libL10n.ai), findsNothing);
  });

  testWidgets('About links no wiki', (tester) async {
    await pump(tester, width: 500);
    await tester.tap(menuRow(libL10n.about));
    await settle(tester, 20);
    expect(find.text(libL10n.menuWiki), findsNothing);
    expect(find.text(libL10n.feedback), findsOneWidget);
  });

  // On iOS and macOS an edge swipe is a predictive back, and Flutter gives one
  // to every route that is current in its own navigator: the page AI opened
  // over the window, and the AI level under it in the settings' navigator.
  // Both popped, and the swipe landed on the list.
  testWidgets('a swipe back from a page AI opened returns to AI', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    // Reset in the body: the binding checks it before any tear-down runs.
    try {
      await pump(
        tester,
        width: 400,
        theme: ThemeData(
          pageTransitionsTheme: const PageTransitionsTheme(
            builders: {
              TargetPlatform.iOS: SwipeBackPageTransitionsBuilder(),
            },
          ),
        ),
      );
      await tester.tap(menuRow(libL10n.ai));
      await settle(tester, 20);
      await tester.tap(find.text(l10n.agentProviders).first);
      await settle(tester, 20);
      expect(find.byType(AgentProvidersPage), findsOneWidget);

      final swipe = await tester.startGesture(const Offset(2, 400));
      for (var i = 0; i < 20; i++) {
        await swipe.moveBy(const Offset(15, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await swipe.up();
      await settle(tester, 30);

      expect(find.byType(AgentProvidersPage), findsNothing);
      expect(barTitle(tester), libL10n.general);
      expect(find.text(l10n.agentProviders), findsOneWidget);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets(
    'every available SettingsSection nodeId matches a leaf at depth 1 or 2',
    (tester) async {
      await pump(tester, width: 1200);
      final nodes = buildSettingsNodes();
      final leafIds = <String>{};
      for (final node in nodes) {
        if (node.children.isEmpty) {
          expect(node.builder, isNotNull);
          leafIds.add(node.id);
          continue;
        }
        for (final child in node.children) {
          expect(
            child.children,
            isEmpty,
            reason: 'settings tree must stay within depth 2 (${child.id})',
          );
          expect(child.builder, isNotNull);
          leafIds.add(child.id);
        }
      }
      for (final section in SettingsSection.values) {
        if (!section.available) continue;
        expect(
          leafIds,
          contains(section.nodeId),
          reason: '${section.name} nodeId ${section.nodeId} missing from tree',
        );
      }
    },
  );

  testWidgets(
    'credentials tabs use top-bar add controls without overlapping floating tabs (#2050)',
    (tester) async {
      await pump(
        tester,
        width: 400,
        padding: const FakeViewPadding(bottom: 34),
      );
      await tester.tap(menuRow(l10n.settingsCredentials));
      await settle(tester, 20);

      // Shared credentials uses a top-bar `+` control instead of a FAB.
      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.byTooltip(libL10n.add), findsOneWidget);

      // Private keys uses a top-bar `+` menu instead of a FAB.
      await tester.ensureVisible(tabRow(l10n.privateKey));
      await settle(tester, 10);
      await tester.tap(tabRow(l10n.privateKey));
      await settle(tester, 20);
      expect(find.byType(FloatingActionButton), findsNothing);
      await tester.tap(find.byTooltip(libL10n.add));
      await settle(tester, 20);
      expect(find.text(l10n.sshKeyGenerate), findsAtLeastNWidgets(2));
      expect(find.text(libL10n.import), findsAtLeastNWidgets(2));

      // Dismiss menu and verify sibling tabs also use top-bar `+` controls.
      Navigator.of(tester.element(find.text(l10n.sshKeyGenerate).last)).pop();
      await settle(tester, 20);

      await tester.ensureVisible(tabRow(l10n.bmcAccounts));
      await settle(tester, 10);
      await tester.tap(tabRow(l10n.bmcAccounts));
      await settle(tester, 20);
      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.byTooltip(libL10n.add), findsOneWidget);

      await tester.tap(backBtn);
      await settle(tester, 20);
      await tester.tap(menuRow(l10n.settingsNetwork));
      await settle(tester, 20);
      for (final tab in [l10n.sharedNodes, l10n.tailscaleAccounts]) {
        await tester.ensureVisible(tabRow(tab));
        await settle(tester, 10);
        await tester.tap(tabRow(tab));
        await settle(tester, 20);
        expect(find.byType(FloatingActionButton), findsNothing);
        expect(find.byTooltip(libL10n.add), findsOneWidget);
      }
    },
  );

  testWidgets(
    'narrow landscape SettingsTabs lets side taps pass through and top-bar add opens',
    (tester) async {
      await pump(tester, width: 700, height: 400);
      await tester.scrollUntilVisible(
        menuRow(l10n.settingsNetwork),
        150,
        scrollable: find
            .descendant(
              of: find.byKey(settingsMenuKey),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.ensureVisible(menuRow(l10n.settingsNetwork));
      await settle(tester, 5);
      await tester.tap(menuRow(l10n.settingsNetwork));
      await settle(tester, 20);

      final pillRect = tester.getRect(find.byKey(settingsTabsKey));
      final scroll = find.descendant(
        of: find.byType(EdgeFadeScroll),
        matching: find.byType(SingleChildScrollView),
      );
      expect(scroll, findsOneWidget);
      expect(tester.getSize(scroll).width, lessThan(700));
      expect(tester.getSize(scroll).width, closeTo(pillRect.width + 24, 1));

      // Hit-tests beside the pill at the bar's vertical center must not be
      // swallowed by SettingsTabs's scroll view.
      final scrollRender = tester.renderObject(scroll);
      for (final x in [12.0, 700.0 - 12.0]) {
        final result = tester.hitTestOnBinding(Offset(x, pillRect.center.dy));
        expect(
          result.path.any((entry) => identical(entry.target, scrollRender)),
          isFalse,
          reason: 'side tap at x=$x must pass through past SettingsTabs',
        );
      }

      // Switch to Tailscale accounts under Network and verify top-bar `+` opens cleanly.
      await tester.ensureVisible(tabRow(l10n.tailscaleAccounts));
      await settle(tester, 10);
      await tester.tap(tabRow(l10n.tailscaleAccounts));
      await settle(tester, 20);

      expect(find.byType(FloatingActionButton), findsNothing);
      await tester.tap(find.byTooltip(libL10n.add));
      await settle(tester, 20);
      expect(find.text(libL10n.name), findsOneWidget);
    },
  );

  testWidgets(
    'terminal palette studio switches palettes inline and reacts to external termTheme updates',
    (tester) async {
      Stores.setting.termTheme.put(TerminalThemeMode.dark);
      await pump(tester, width: 1200, height: 1400);
      await tester.tap(menuRow(libL10n.terminal));
      await settle(tester, 10);

      expect(find.byType(TerminalPaletteStudio), findsOneWidget);
      // 1-tap palette switching directly on the inline grid.
      await tester.tap(find.text('Solarized').last);
      await settle(tester, 5);
      expect(Stores.setting.termPaletteDarkId.fetch(), TerminalPalettes.solarizedId);
      expect(Stores.setting.termPaletteLightId.fetch(), TerminalPalettes.serverBoxId);

      // Fixed dark mode does not show the inline Dark/Light slot switcher inside
      // the preview; switching externally to followApp reveals it immediately.
      expect(
        find.descendant(
          of: find.byType(TerminalPaletteStudio),
          matching: find.byIcon(Icons.light_mode_outlined),
        ),
        findsNothing,
      );

      Stores.setting.termTheme.put(TerminalThemeMode.followApp);
      await settle(tester, 10);

      final lightSlotIcon = find.descendant(
        of: find.byType(TerminalPaletteStudio),
        matching: find.byIcon(Icons.light_mode_outlined),
      );
      expect(lightSlotIcon, findsOneWidget);

      // Switch preview/editing slot to light and pick Catppuccin in 1 tap.
      await tester.tap(lightSlotIcon);
      await settle(tester, 5);
      await tester.tap(find.text('Catppuccin').last);
      await settle(tester, 5);
      expect(
        Stores.setting.termPaletteLightId.fetch(),
        TerminalPalettes.catppuccinId,
      );
      expect(
        Stores.setting.termPaletteDarkId.fetch(),
        TerminalPalettes.solarizedId,
      );

      // Per-card menu can apply a palette to both light and dark slots at once.
      final solarizedMenu = find.descendant(
        of: find.byType(TerminalPaletteStudio),
        matching: find.byTooltip('Solarized'),
      );
      await tester.tap(solarizedMenu);
      await settle(tester, 10);
      await tester.tap(find.text(l10n.termPaletteApplyBoth));
      await settle(tester, 10);
      expect(Stores.setting.termPaletteLightId.fetch(), TerminalPalettes.solarizedId);
      expect(Stores.setting.termPaletteDarkId.fetch(), TerminalPalettes.solarizedId);
    },
  );

  testWidgets(
    'terminal palette studio collapses and expands 32 custom palettes without overflow',
    (tester) async {
      Stores.setting.termTheme.put(TerminalThemeMode.dark);
      Stores.setting.termPaletteCustom.put([
        for (var i = 0; i < TerminalPalettes.maxCustomPalettes; i++)
          TerminalPaletteCodec.toJson(
            TerminalPalettes.solarized.copyWith(
              id: 'custom-$i',
              name: 'Custom Palette $i',
              builtin: false,
            ),
          ),
      ]);

      await pump(tester, width: 900, height: 700);
      await tester.tap(menuRow(libL10n.terminal));
      await settle(tester, 10);

      expect(tester.takeException(), isNull);
      expect(find.text(l10n.termPaletteShowAll(35)), findsOneWidget);
      expect(find.text('Custom Palette 31'), findsNothing);

      await tester.ensureVisible(find.text(l10n.termPaletteShowAll(35)));
      await tester.tap(find.text(l10n.termPaletteShowAll(35)));
      await settle(tester, 10);

      expect(tester.takeException(), isNull);
      expect(find.text(l10n.termPaletteCollapse), findsOneWidget);
      expect(find.text('Custom Palette 31'), findsOneWidget);
    },
  );

  Future<void> waitUntil(
    WidgetTester tester,
    bool Function() predicate, {
    Duration timeout = const Duration(seconds: 5),
  }) async {
    final deadline = DateTime.now().add(timeout);
    while (!predicate()) {
      if (DateTime.now().isAfter(deadline)) {
        fail('Timed out waiting for expected state');
      }
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
  }

  testWidgets(
    'terminal palette studio imports dropped palette files including queued drops',
    (tester) async {
      Stores.setting.termTheme.put(TerminalThemeMode.dark);
      await pump(tester, width: 900, height: 700);
      await tester.tap(menuRow(libL10n.terminal));
      await settle(tester, 10);

      final firstDrop = File('${tempDir.path}/dropped-nord.json');
      final secondDrop = File('${tempDir.path}/dropped-dracula.json');
      await tester.runAsync(() async {
        await firstDrop.writeAsString(
          TerminalPaletteCodec.toJsonString(
            TerminalPalettes.solarized.copyWith(
              id: 'dropped-nord',
              name: 'Dropped Nord',
              builtin: false,
            ),
          ),
        );
        await secondDrop.writeAsString(
          TerminalPaletteCodec.toJsonString(
            TerminalPalettes.catppuccin.copyWith(
              id: 'dropped-dracula',
              name: 'Dropped Dracula',
              builtin: false,
            ),
          ),
        );
      });

      final target = tester.widget<DropTarget>(
        find.descendant(
          of: find.byType(TerminalPaletteStudio),
          matching: find.byType(DropTarget),
        ),
      );
      await tester.runAsync(() async {
        target.onDragDone?.call(
          DropDoneDetails(
            files: [DropItemFile(firstDrop.path)],
            localPosition: Offset.zero,
            globalPosition: Offset.zero,
          ),
        );
        // Second drop arrives immediately while the first import is still busy.
        target.onDragDone?.call(
          DropDoneDetails(
            files: [DropItemFile(secondDrop.path)],
            localPosition: Offset.zero,
            globalPosition: Offset.zero,
          ),
        );
      });
      await waitUntil(
        tester,
        () =>
            TerminalPalettes.customCountOf(Stores.setting) == 2 &&
            Stores.setting.termPaletteDarkId.fetch() == 'dropped-dracula',
      );
      await settle(tester, 10);

      expect(tester.takeException(), isNull);
      expect(Stores.setting.termPaletteDarkId.fetch(), 'dropped-dracula');
      expect(find.text('Dropped Nord'), findsWidgets);
      expect(find.text('Dropped Dracula'), findsWidgets);
    },
  );

  testWidgets(
    'terminal palette studio toolbar omits duplicate export and shows drag-here hover tooltip',
    (tester) async {
      Stores.setting.termTheme.put(TerminalThemeMode.dark);
      await pump(tester, width: 900, height: 700);
      await tester.tap(menuRow(libL10n.terminal));
      await settle(tester, 10);

      // Export lives in each card menu rather than duplicated in the toolbar.
      expect(
        find.descendant(
          of: find.byType(TerminalPaletteStudio),
          matching: find.text(libL10n.export),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(TerminalPaletteStudio),
          matching: find.byTooltip(l10n.termPaletteDragHere),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'terminal palette studio multi-select imports multiple schemes from one JSON',
    (tester) async {
      Stores.setting.termTheme.put(TerminalThemeMode.dark);
      await pump(tester, width: 900, height: 700);
      await tester.tap(menuRow(libL10n.terminal));
      await settle(tester, 10);

      final multiFile = File('${tempDir.path}/wt-multi.json');
      await tester.runAsync(() async {
        await multiFile.writeAsString(
          jsonEncode({
            'schemes': [
              {
                'name': 'Dracula Multi',
                'background': '#282A36',
                'foreground': '#F8F8F2',
                'black': '#21222C',
                'red': '#FF5555',
                'green': '#50FA7B',
                'yellow': '#F1FA8C',
                'blue': '#BD93F9',
                'purple': '#FF79C6',
                'cyan': '#8BE9FD',
                'white': '#F8F8F2',
                'brightBlack': '#6272A4',
                'brightRed': '#FF6E6E',
                'brightGreen': '#69FF94',
                'brightYellow': '#FFFFA5',
                'brightBlue': '#D6ACFF',
                'brightPurple': '#FF92DF',
                'brightCyan': '#A4FFFF',
                'brightWhite': '#FFFFFF',
              },
              {
                'name': 'Gruvbox Multi',
                'background': '#282828',
                'foreground': '#EBDBB2',
                'black': '#282828',
                'red': '#CC241D',
                'green': '#98971A',
                'yellow': '#D79921',
                'blue': '#458588',
                'purple': '#B16286',
                'cyan': '#689D6A',
                'white': '#A89984',
                'brightBlack': '#928374',
                'brightRed': '#FB4934',
                'brightGreen': '#B8BB26',
                'brightYellow': '#FABD2F',
                'brightBlue': '#83A598',
                'brightPurple': '#D3869B',
                'brightCyan': '#8EC07C',
                'brightWhite': '#EBDBB2',
              },
              {
                'name': 'Paper Light',
                'background': '#FAFAFA',
                'foreground': '#383A42',
                'black': '#383A42',
                'red': '#E45649',
                'green': '#50A14F',
                'yellow': '#C18401',
                'blue': '#4078F2',
                'purple': '#A626A4',
                'cyan': '#0184BC',
                'white': '#A0A1A7',
                'brightBlack': '#4F525E',
                'brightRed': '#E06C75',
                'brightGreen': '#98C379',
                'brightYellow': '#E5C07B',
                'brightBlue': '#61AFEF',
                'brightPurple': '#C678DD',
                'brightCyan': '#56B6C2',
                'brightWhite': '#FFFFFF',
              },
            ],
          }),
        );
      });

      final target = tester.widget<DropTarget>(
        find.descendant(
          of: find.byType(TerminalPaletteStudio),
          matching: find.byType(DropTarget),
        ),
      );
      await tester.runAsync(() async {
        target.onDragDone?.call(
          DropDoneDetails(
            files: [DropItemFile(multiFile.path)],
            localPosition: Offset.zero,
            globalPosition: Offset.zero,
          ),
        );
      });
      await waitUntil(
        tester,
        () => find.text('${libL10n.import} (3)').evaluate().isNotEmpty,
      );
      await settle(tester, 10);

      // All 3 schemes are pre-selected by default.
      expect(find.text('${libL10n.import} (3)'), findsOneWidget);

      // Uncheck one scheme and import the remaining 2 at once.
      await tester.tap(find.text('Gruvbox Multi'));
      await settle(tester, 5);
      expect(find.text('${libL10n.import} (2)'), findsOneWidget);

      await tester.tap(find.text('${libL10n.import} (2)'));
      await settle(tester, 10);
      await waitUntil(
        tester,
        () => TerminalPalettes.customCountOf(Stores.setting) == 2,
      );
      await settle(tester, 5);

      expect(tester.takeException(), isNull);
      expect(TerminalPalettes.customCountOf(Stores.setting), 2);
      final names = TerminalPalettes.installedOf(Stores.setting)
          .map((p) => p.name)
          .toList();
      expect(names, containsAll(['Dracula Multi', 'Paper Light']));
      expect(names, isNot(contains('Gruvbox Multi')));
    },
  );
}
