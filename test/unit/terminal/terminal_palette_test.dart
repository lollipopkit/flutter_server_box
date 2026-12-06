import 'dart:convert';
import 'dart:io';

import 'package:fl_lib/fl_lib.dart' show KvStore, UIs;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/color/oklch.dart';
import 'package:server_box/data/model/terminal/palette.dart';
import 'package:server_box/data/model/terminal/palette_codec.dart';
import 'package:server_box/data/model/terminal/theme_mode.dart';
import 'package:server_box/data/res/terminal.dart';
import 'package:server_box/data/res/terminal_palettes.dart';
import 'package:server_box/data/res/url.dart';
import 'package:server_box/data/store/setting.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/view/page/setting/entries/ssh.dart';
import 'package:server_box/view/widget/terminal_look_scope.dart';
import 'package:xterm_plus/ui.dart' hide TerminalThemes;
import '../../helpers/test_db.dart';

void main() {
  group('ServerBox light ANSI colors', () {
    test('differ from the dark 16-color set', () {
      final dark = terminalAnsi16(TerminalThemes.dark);
      final light = terminalAnsi16(TerminalThemes.light);
      expect(light, hasLength(16));
      for (var i = 0; i < 16; i++) {
        expect(
          light[i],
          isNot(dark[i]),
          reason: 'ANSI $i is the same in light and dark',
        );
      }
    });

    test('are readable against the light background', () {
      const minRatio = 4.5;
      final theme = TerminalThemes.light;
      expect(
        contrastRatio(theme.foreground, theme.background),
        greaterThanOrEqualTo(minRatio),
      );
      for (final (i, color) in terminalAnsi16(theme).indexed) {
        expect(
          contrastRatio(color, theme.background),
          greaterThanOrEqualTo(minRatio),
          reason: 'ANSI $i contrast against the light background',
        );
      }
    });
  });

  group('half selection', () {
    test('uses the dark or light half of the selected palette', () {
      expect(
        TerminalPalettes.catppuccin.half(isDark: true),
        TerminalPalettes.catppuccin.dark,
      );
      expect(
        TerminalPalettes.catppuccin.half(isDark: false),
        TerminalPalettes.catppuccin.light,
      );
      expect(
        TerminalPalettes.catppuccin.dark.background,
        isNot(TerminalPalettes.catppuccin.light.background),
      );
    });

    test('every built-in palette has visible blended selection contrast', () {
      for (final palette in TerminalPalettes.builtin) {
        for (final isDark in const [true, false]) {
          final half = palette.half(isDark: isDark);
          final sel = half.selection.a < 0.99
              ? half.selection
              : half.selection.withValues(alpha: 0.45);
          final blendedBg = Color.alphaBlend(sel, half.background);
          final blendedFg = Color.alphaBlend(sel, half.foreground);
          final label = '${palette.id}/${isDark ? 'dark' : 'light'}';
          expect(
            contrastRatio(blendedBg, half.background),
            greaterThanOrEqualTo(1.25),
            reason: '$label selection vs background is too faint',
          );
          expect(
            contrastRatio(blendedFg, blendedBg),
            greaterThanOrEqualTo(2.0),
            reason: '$label text under selection is hard to read',
          );
        }
      }
    });
    test('every built-in palette ANSI color is legible against its background', () {
      for (final palette in TerminalPalettes.builtin) {
        for (final isDark in const [true, false]) {
          final half = palette.half(isDark: isDark);
          final label = '${palette.id}/${isDark ? 'dark' : 'light'}';
          final ansi = <String, Color>{
            'black': half.black,
            'red': half.red,
            'green': half.green,
            'yellow': half.yellow,
            'blue': half.blue,
            'magenta': half.magenta,
            'cyan': half.cyan,
            'white': half.white,
            'brightBlack': half.brightBlack,
            'brightRed': half.brightRed,
            'brightGreen': half.brightGreen,
            'brightYellow': half.brightYellow,
            'brightBlue': half.brightBlue,
            'brightMagenta': half.brightMagenta,
            'brightCyan': half.brightCyan,
            'brightWhite': half.brightWhite,
          };
          for (final entry in ansi.entries) {
            expect(
              contrastRatio(entry.value, half.background),
              greaterThanOrEqualTo(2.2),
              reason: '$label ${entry.key} has too little contrast on background',
            );
          }
        }
      }
    });
  });

  group('selection from settings', () {
    late SettingStore store;

    setUp(() async {
      await openTestDb();
      store = Stores.setting;
    });

    tearDown(() async {
      KvStore.onEdit = null;
      await closeTestDb();
    });

    test('defaults to the ServerBox palette and follows light/dark', () {
      expect(store.termPaletteLightId.fetch(), TerminalPalettes.serverBoxId);
      expect(store.termPaletteDarkId.fetch(), TerminalPalettes.serverBoxId);
      expect(store.termFollowAppBg.fetch(), isFalse);
      expect(
        TerminalPalettes.themeOf(store, isDark: true),
        TerminalThemes.dark,
      );
      expect(
        TerminalPalettes.themeOf(store, isDark: false),
        TerminalThemes.light,
      );
    });

    test(
      'uses the selected built-in palette independently for light and dark',
      () {
        store.termPaletteLightId.put(TerminalPalettes.solarizedId);
        store.termPaletteDarkId.put(TerminalPalettes.catppuccinId);
        expect(
          TerminalPalettes.themeOf(store, isDark: false).background,
          TerminalPalettes.solarized.light.background,
        );
        expect(
          TerminalPalettes.themeOf(store, isDark: true).background,
          TerminalPalettes.catppuccin.dark.background,
        );
      },
    );

    test('falls back to ServerBox for an unknown id', () {
      store.termPaletteLightId.put('no-such-palette');
      store.termPaletteDarkId.put('also-missing');
      expect(
        TerminalPalettes.resolve(store, isDark: false).id,
        TerminalPalettes.serverBoxId,
      );
      expect(
        TerminalPalettes.resolve(store, isDark: true).id,
        TerminalPalettes.serverBoxId,
      );
    });

    testWidgets(
      'TerminalLook makes opaque cursor/selection translucent and respects '
      'termFollowAppBg only when brightness matches',
      (tester) async {
        const appDarkBg = Color(0xFF121316);
        store.termPaletteDarkId.put(TerminalPalettes.solarizedId);
        store.termPaletteLightId.put(TerminalPalettes.solarizedId);
        store.termTheme.put(TerminalThemeMode.followApp);

        late TerminalTheme resolvedTheme;
        late Color resolvedBg;

        Future<void> pumpWith({required Brightness appBrightness}) async {
          await tester.pumpWidget(
            MaterialApp(
              theme: ThemeData(
                brightness: appBrightness,
                scaffoldBackgroundColor: appDarkBg,
              ),
              home: Builder(
                builder: (context) {
                  resolvedTheme = TerminalLook.themeOf(context);
                  resolvedBg = TerminalLook.backgroundOf(
                    context,
                    resolvedTheme,
                  );
                  return const SizedBox.shrink();
                },
              ),
            ),
          );
          await tester.pumpAndSettle();
        }

        // Default: uses palette background and translucent cursor/selection.
        await pumpWith(appBrightness: Brightness.dark);
        expect(resolvedBg, TerminalPalettes.solarized.dark.background);
        expect(resolvedTheme.cursor.a, lessThan(0.99));
        expect(resolvedTheme.selection.a, lessThan(0.99));

        // Follow app background when brightness matches.
        store.termFollowAppBg.put(true);
        await pumpWith(appBrightness: Brightness.dark);
        expect(resolvedBg, appDarkBg);

        // Pin terminal light inside a dark app: falls back to palette light bg.
        store.termTheme.put(TerminalThemeMode.light);
        await pumpWith(appBrightness: Brightness.dark);
        expect(resolvedBg, TerminalPalettes.solarized.light.background);
      },
    );

    testWidgets(
      'ServerBox palette follows opaque scaffold or surface fallback instead of fixed white/black',
      (tester) async {
        const roseLightScaffold = Color(0xFFFFF4F6);
        const roseLightSurface = Color(0xFFFFF8F8);
        const roseDarkScaffold = Color(0xFF140D0E);
        const roseDarkSurface = Color(0xFF1A1112);
        final prevLight = TerminalLook.appLightTheme;
        final prevDark = TerminalLook.appDarkTheme;
        addTearDown(() {
          TerminalLook.appLightTheme = prevLight;
          TerminalLook.appDarkTheme = prevDark;
        });

        final lightTheme = ThemeData(
          brightness: Brightness.light,
          colorScheme: ColorScheme.fromSeed(
            seedColor: Colors.pink,
            brightness: Brightness.light,
          ).copyWith(surface: roseLightSurface),
          scaffoldBackgroundColor: roseLightScaffold,
        );
        final darkTheme = ThemeData(
          brightness: Brightness.dark,
          colorScheme: ColorScheme.fromSeed(
            seedColor: Colors.pink,
            brightness: Brightness.dark,
          ).copyWith(surface: roseDarkSurface),
          scaffoldBackgroundColor: roseDarkScaffold,
        );
        final transparentLightTheme = lightTheme.copyWith(
          scaffoldBackgroundColor: Colors.transparent,
        );
        final transparentDarkTheme = darkTheme.copyWith(
          scaffoldBackgroundColor: Colors.transparent,
        );
        TerminalLook.appLightTheme = lightTheme;
        TerminalLook.appDarkTheme = darkTheme;

        store.termPaletteLightId.put(TerminalPalettes.serverBoxId);
        store.termPaletteDarkId.put(TerminalPalettes.serverBoxId);
        store.termFollowAppBg.put(false);
        store.termTheme.put(TerminalThemeMode.followApp);

        late TerminalLookData look;
        late Color lightPreviewBg;
        late Color darkPreviewBg;

        Future<void> pumpApp(ThemeData theme) async {
          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              home: Builder(
                builder: (context) {
                  look = TerminalLook.resolve(context);
                  lightPreviewBg = TerminalLook.previewBackgroundOf(
                    context,
                    TerminalPalettes.serverBox,
                    isDark: false,
                  );
                  darkPreviewBg = TerminalLook.previewBackgroundOf(
                    context,
                    TerminalPalettes.serverBox,
                    isDark: true,
                  );
                  return const SizedBox.shrink();
                },
              ),
            ),
          );
          await tester.pumpAndSettle();
        }

        // Opaque scaffold takes precedence over surface in both light and dark.
        await pumpApp(lightTheme);
        expect(look.background, roseLightScaffold);
        expect(look.opaqueBackground, roseLightScaffold);
        expect(look.theme.background, roseLightScaffold);
        expect(lightPreviewBg, roseLightScaffold);
        expect(darkPreviewBg, roseDarkScaffold);

        await pumpApp(darkTheme);
        expect(look.background, roseDarkScaffold);
        expect(look.opaqueBackground, roseDarkScaffold);
        expect(look.theme.background, roseDarkScaffold);
        expect(lightPreviewBg, roseLightScaffold);
        expect(darkPreviewBg, roseDarkScaffold);

        // Pin terminal light inside dark app: uses app light scaffold.
        store.termTheme.put(TerminalThemeMode.light);
        await pumpApp(darkTheme);
        expect(look.background, roseLightScaffold);
        expect(look.theme.background, roseLightScaffold);

        // Transparent scaffold (wallpaper/gradient) falls back to colorScheme.surface.
        TerminalLook.appLightTheme = transparentLightTheme;
        TerminalLook.appDarkTheme = transparentDarkTheme;
        store.termTheme.put(TerminalThemeMode.followApp);
        await pumpApp(transparentLightTheme);
        expect(look.background, roseLightSurface);
        expect(look.opaqueBackground, roseLightSurface);
        expect(look.theme.background, roseLightSurface);
        expect(lightPreviewBg, roseLightSurface);
        expect(darkPreviewBg, roseDarkSurface);
      },
    );

    testWidgets(
      'TerminalLook.backgroundOf falls back from transparent/translucent '
      'scaffoldBackgroundColor when opaque is required',
      (tester) async {
        const darkSurface = Color(0xFF1A1C20);
        const translucentBg = Color(0x80243040);
        store.termTheme.put(TerminalThemeMode.followApp);
        store.termFollowAppBg.put(true);

        late Color opaqueBg;
        late Color rawBg;
        late Color previewBg;

        Future<void> pumpScaffold(
          Color scaffoldBg, {
          Color surface = darkSurface,
        }) async {
          await tester.pumpWidget(
            MaterialApp(
              theme: ThemeData(
                colorScheme: ColorScheme.fromSeed(
                  seedColor: Colors.blue,
                  brightness: Brightness.dark,
                ).copyWith(surface: surface),
                scaffoldBackgroundColor: scaffoldBg,
              ),
              home: Builder(
                builder: (context) {
                  final theme = TerminalLook.themeOf(context);
                  opaqueBg = TerminalLook.backgroundOf(context, theme);
                  rawBg = TerminalLook.backgroundOf(
                    context,
                    theme,
                    opaque: false,
                  );
                  previewBg = TerminalLook.previewBackgroundOf(
                    context,
                    TerminalPalettes.serverBox,
                    isDark: true,
                  );
                  return const SizedBox.shrink();
                },
              ),
            ),
          );
          await tester.pumpAndSettle();
        }

        // Wallpaper/gradient theme: transparent scaffold falls back to surface
        // when opaque is true, and stays transparent when opaque is false.
        await pumpScaffold(Colors.transparent);
        expect(opaqueBg, darkSurface);
        expect(rawBg, Colors.transparent);

        // Translucent `.fsbt` surface + transparent scaffold: composite onto
        // the opaque palette background so solid surfaces stay opaque.
        const translucentSurface = Color(0x801A1C20);
        await pumpScaffold(Colors.transparent, surface: translucentSurface);
        final expectedTranslucent = Color.alphaBlend(
          translucentSurface,
          TerminalThemes.dark.background,
        );
        expect(opaqueBg, expectedTranslucent);
        expect(previewBg, expectedTranslucent);
        expect(opaqueBg.a, closeTo(1.0, 0.001));
        expect(rawBg, Colors.transparent);
        // Translucent `.fsbt` scaffold: alpha-blended onto surface for opaque.
        await pumpScaffold(translucentBg);
        expect(opaqueBg, Color.alphaBlend(translucentBg, darkSurface));
        expect(opaqueBg.a, closeTo(1.0, 0.001));
        expect(rawBg, translucentBg);

        // Opaque AMOLED scaffold: preserved verbatim.
        await pumpScaffold(Colors.black);
        expect(opaqueBg, Colors.black);
        expect(rawBg, Colors.black);
      },
    );

    testWidgets(
      'TerminalLookScope adapts cross-brightness chrome via buildAppTheme '
      'and evaluates look against the outer app brightness',
      (tester) async {
        const customSeed = Color(0xFF2E7D32);
        final prevSeed = UIs.colorSeed;
        final prevLight = TerminalLook.appLightTheme;
        final prevDark = TerminalLook.appDarkTheme;
        addTearDown(() {
          UIs.colorSeed = prevSeed;
          TerminalLook.appLightTheme = prevLight;
          TerminalLook.appDarkTheme = prevDark;
        });
        UIs.colorSeed = customSeed;
        TerminalLook.appLightTheme = null;
        TerminalLook.appDarkTheme = null;
        store.appCardRadius.put(22.0);
        store.termTheme.put(TerminalThemeMode.light);
        store.termPaletteLightId.put(TerminalPalettes.solarizedId);
        store.termFollowAppBg.put(true);

        late ThemeData innerTheme;
        late TerminalLookData capturedLook;

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(),
            home: TerminalLookScope(
              builder: (context, look) {
                innerTheme = Theme.of(context);
                capturedLook = look;
                return const SizedBox.shrink();
              },
            ),
          ),
        );

        expect(innerTheme.brightness, Brightness.light);
        // Built by buildAppTheme: preserves configured card radius & hairline
        // dividerTheme instead of a bare ThemeData(colorScheme: ...).
        final cardShape = innerTheme.cardTheme.shape as RoundedRectangleBorder?;
        expect(cardShape?.borderRadius, BorderRadius.circular(22.0));
        expect(innerTheme.dividerTheme.color, isNotNull);
        expect(innerTheme.appBarTheme.scrolledUnderElevation, 0);

        // Outer app is dark while terminal is pinned light, so termFollowAppBg
        // must NOT follow the inner light theme's scaffold background.
        expect(
          capturedLook.opaqueBackground,
          TerminalPalettes.solarized.light.background,
        );
        // When MyApp has cached the opposite-brightness theme, chromeThemeOf
        // reuses it directly instead of rebuilding ThemeData each frame.
        const dynamicPrimary = Color(0xFF6A1B9A);
        final cachedLight = ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: dynamicPrimary,
            brightness: Brightness.light,
          ).copyWith(primary: dynamicPrimary),
        );
        TerminalLook.appLightTheme = cachedLight;
        late ThemeData resolvedChrome;
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(),
            home: Builder(
              builder: (outer) {
                resolvedChrome = TerminalLook.chromeThemeOf(
                  outer,
                  brightness: Brightness.light,
                );
                return TerminalLookScope(
                  builder: (context, _) {
                    innerTheme = Theme.of(context);
                    return const SizedBox.shrink();
                  },
                );
              },
            ),
          ),
        );
        expect(identical(resolvedChrome, cachedLight), isTrue);
        expect(innerTheme.colorScheme.primary, dynamicPrimary);
      },
    );

    test('selectBoth updates both light and dark slots atomically', () {
      store.termPaletteLightId.put(TerminalPalettes.catppuccinId);
      store.termPaletteDarkId.put(TerminalPalettes.serverBoxId);
      TerminalPalettes.selectBoth(store, TerminalPalettes.solarizedId);
      expect(store.termPaletteLightId.fetch(), TerminalPalettes.solarizedId);
      expect(store.termPaletteDarkId.fetch(), TerminalPalettes.solarizedId);
    });

    test('imports a paired custom palette and removes it back to default', () {
      final parsed = TerminalPaletteCodec.parse(
        TerminalPaletteCodec.toJsonString(TerminalPalettes.catppuccin),
      );
      final installed = TerminalPalettes.installImported(
        store,
        parsed,
        targetIsDark: true,
      );
      // Must not collide with the built-in catppuccin id.
      expect(installed.id, isNot(TerminalPalettes.catppuccinId));
      expect(installed.builtin, isFalse);
      // Both slots were linked to serverbox, so both switch together.
      expect(store.termPaletteDarkId.fetch(), installed.id);
      expect(store.termPaletteLightId.fetch(), installed.id);

      TerminalPalettes.removeCustom(store, installed);
      expect(store.termPaletteDarkId.fetch(), TerminalPalettes.serverBoxId);
      expect(store.termPaletteLightId.fetch(), TerminalPalettes.serverBoxId);
      expect(store.termPaletteCustom.fetch(), isEmpty);
    });

    test('paired import only updates target slot when slots are split', () {
      store.termPaletteLightId.put(TerminalPalettes.solarizedId);
      store.termPaletteDarkId.put(TerminalPalettes.catppuccinId);

      final parsed = TerminalPaletteCodec.parse(
        TerminalPaletteCodec.toJsonString(TerminalPalettes.catppuccin),
      );
      final installed = TerminalPalettes.installImported(
        store,
        parsed,
        targetIsDark: true,
      );
      expect(store.termPaletteDarkId.fetch(), installed.id);
      expect(store.termPaletteLightId.fetch(), TerminalPalettes.solarizedId);
    });

    test('single-scheme import only updates the matching half', () {
      final darkResult = TerminalPaletteCodec.parse(_wtDarkOnlyJson);
      final installedDark = TerminalPalettes.installImported(
        store,
        darkResult,
        targetIsDark: false,
      );
      expect(store.termPaletteDarkId.fetch(), installedDark.id);
      expect(store.termPaletteLightId.fetch(), TerminalPalettes.serverBoxId);
    });

    test('preserves file id on import and generates a unique id when missing or taken', () {
      final explicit = TerminalPaletteCodec.toJson(
        TerminalPalettes.solarized.copyWith(
          id: 'my_custom_id',
          name: 'Different Display Name',
        ),
      );
      final first = TerminalPalettes.installImported(
        store,
        TerminalPaletteCodec.parse(jsonEncode(explicit)),
        targetIsDark: true,
      );
      expect(first.id, 'my_custom_id');

      // Re-importing the same id collides, so a unique id is assigned.
      final second = TerminalPalettes.installImported(
        store,
        TerminalPaletteCodec.parse(jsonEncode(explicit)),
        targetIsDark: true,
      );
      expect(second.id, isNot('my_custom_id'));
      expect(second.id, isNotEmpty);

      // Missing id derives from name.
      final missingId = Map<String, Object?>.from(explicit)
        ..remove('id')
        ..['name'] = 'Nord Frost';
      final third = TerminalPalettes.installImported(
        store,
        TerminalPaletteCodec.parse(jsonEncode(missingId)),
        targetIsDark: true,
      );
      expect(third.id, 'nord-frost');
    });

    test('removeCustom deletes stored rows whose raw id was sanitized on decode', () {
      final traversalRow = TerminalPaletteCodec.toJson(
        TerminalPalettes.solarized.copyWith(id: '../escape', name: 'Safe'),
      );
      store.termPaletteCustom.put([traversalRow]);

      final installed = TerminalPalettes.installedOf(store);
      final sanitized = installed.firstWhere((p) => p.id == 'escape');
      store.termPaletteDarkId.put(sanitized.id);
      store.termPaletteLightId.put(sanitized.id);

      TerminalPalettes.removeCustom(store, sanitized);

      expect(store.termPaletteCustom.fetch(), isEmpty);
      expect(
        TerminalPalettes.installedOf(store).any((p) => p.id == 'escape'),
        isFalse,
      );
      expect(store.termPaletteDarkId.fetch(), TerminalPalettes.serverBoxId);
      expect(store.termPaletteLightId.fetch(), TerminalPalettes.serverBoxId);
    });

    test('import does not take an id a slot selects while it is missing', () {
      store.termPaletteDarkId.put('nord');
      final raw = TerminalPaletteCodec.toJson(
        TerminalPalettes.solarized.copyWith(id: 'nord', name: 'Nord'),
      );
      final installed = TerminalPalettes.installImported(
        store,
        TerminalPaletteCodec.parse(jsonEncode(raw)),
        targetIsDark: false,
      );
      expect(installed.id, isNot('nord'));
      expect(store.termPaletteLightId.fetch(), installed.id);
      expect(store.termPaletteDarkId.fetch(), 'nord');
    });

    test('a failed import write changes neither the list nor the slots', () {
      KvStore.onEdit = (_, key, _) {
        if (key == store.termPaletteLightId.key) throw StateError('disk');
      };
      expect(
        () => TerminalPalettes.installImported(
          store,
          TerminalPaletteCodec.parse(
            TerminalPaletteCodec.toJsonString(TerminalPalettes.catppuccin),
          ),
          targetIsDark: true,
        ),
        throwsStateError,
      );
      expect(store.termPaletteCustom.fetch(), isEmpty);
      expect(store.termPaletteDarkId.fetch(), TerminalPalettes.serverBoxId);
      expect(store.termPaletteLightId.fetch(), TerminalPalettes.serverBoxId);
    });

    test('a failed remove write keeps the palette and its selection', () {
      final installed = TerminalPalettes.installImported(
        store,
        TerminalPaletteCodec.parse(
          TerminalPaletteCodec.toJsonString(TerminalPalettes.catppuccin),
        ),
        targetIsDark: true,
      );
      KvStore.onEdit = (_, key, _) {
        if (key == store.termPaletteDarkId.key) throw StateError('disk');
      };
      expect(
        () => TerminalPalettes.removeCustom(store, installed),
        throwsStateError,
      );
      expect(store.termPaletteCustom.fetch(), hasLength(1));
      expect(store.termPaletteDarkId.fetch(), installed.id);
      expect(store.termPaletteLightId.fetch(), installed.id);
    });

    test('rejects importing past maxCustomPalettes', () {
      final baseJson = TerminalPaletteCodec.toJsonString(
        TerminalPalettes.catppuccin,
      );
      for (var i = 0; i < TerminalPalettes.maxCustomPalettes; i++) {
        TerminalPalettes.installImported(
          store,
          TerminalPaletteCodec.parse(baseJson),
          targetIsDark: true,
        );
      }
      expect(
        store.termPaletteCustom.fetch(),
        hasLength(TerminalPalettes.maxCustomPalettes),
      );
      expect(
        () => TerminalPalettes.installImported(
          store,
          TerminalPaletteCodec.parse(baseJson),
          targetIsDark: true,
        ),
        throwsFormatException,
      );
    });

    test(
      'installImportedBatch installs multiple schemes atomically with unique ids',
      () {
        final wtMulti = jsonEncode({
          'schemes': [
            {
              'name': 'Nord',
              'background': '#2E3440',
              'foreground': '#D8DEE9',
              'black': '#3B4252',
              'red': '#BF616A',
              'green': '#A3BE8C',
              'yellow': '#EBCB8B',
              'blue': '#81A1C1',
              'purple': '#B48EAD',
              'cyan': '#88C0D0',
              'white': '#E5E9F0',
              'brightBlack': '#4C566A',
              'brightRed': '#BF616A',
              'brightGreen': '#A3BE8C',
              'brightYellow': '#EBCB8B',
              'brightBlue': '#81A1C1',
              'brightPurple': '#B48EAD',
              'brightCyan': '#8FBCBB',
              'brightWhite': '#ECEFF4',
            },
            {
              'name': 'Nord',
              'background': '#ECEFF4',
              'foreground': '#2E3440',
              'black': '#3B4252',
              'red': '#BF616A',
              'green': '#A3BE8C',
              'yellow': '#EBCB8B',
              'blue': '#5E81AC',
              'purple': '#B48EAD',
              'cyan': '#88C0D0',
              'white': '#D8DEE9',
              'brightBlack': '#4C566A',
              'brightRed': '#BF616A',
              'brightGreen': '#A3BE8C',
              'brightYellow': '#EBCB8B',
              'brightBlue': '#5E81AC',
              'brightPurple': '#B48EAD',
              'brightCyan': '#8FBCBB',
              'brightWhite': '#ECEFF4',
            },
          ],
        });
        final candidates = TerminalPaletteCodec.parseCandidates(wtMulti);
        expect(candidates, hasLength(2));

        final installed = TerminalPalettes.installImportedBatch(
          store,
          candidates,
          targetIsDark: true,
        );
        expect(installed, hasLength(2));
        expect(installed[0].id, isNot(installed[1].id));
        expect(TerminalPalettes.customCountOf(store), 2);
        expect(store.termPaletteDarkId.fetch(), installed[0].id);
        expect(store.termPaletteLightId.fetch(), installed[1].id);
      },
    );

    test(
      'installImportedBatch rejects batch past maxCustomPalettes without partial writes',
      () {
        final base = TerminalPaletteCodec.parse(
          TerminalPaletteCodec.toJsonString(TerminalPalettes.catppuccin),
        );
        for (var i = 0; i < TerminalPalettes.maxCustomPalettes - 1; i++) {
          TerminalPalettes.installImported(store, base, targetIsDark: true);
        }
        expect(
          () => TerminalPalettes.installImportedBatch(
            store,
            [base, base],
            targetIsDark: true,
          ),
          throwsFormatException,
        );
        expect(
          TerminalPalettes.customCountOf(store),
          TerminalPalettes.maxCustomPalettes - 1,
        );
      },
    );
  });

  group('codec', () {
    test('round-trips a ServerBox palette', () {
      final raw = TerminalPaletteCodec.toJsonString(TerminalPalettes.solarized);
      final parsed = TerminalPaletteCodec.parse(raw);
      expect(parsed.filledOppositeHalf, isFalse);
      expect(parsed.palette.name, 'Solarized');
      expect(
        parsed.palette.dark.background,
        TerminalPalettes.solarized.dark.background,
      );
      expect(
        parsed.palette.light.blue,
        TerminalPalettes.solarized.light.blue,
      );
    });

    test('strictly validates version and format', () {
      for (final badVersion in [
        0,
        -1,
        1.5,
        '1',
        null,
        kTerminalPaletteVersion + 1,
      ]) {
        final map = TerminalPaletteCodec.toJson(TerminalPalettes.solarized);
        if (badVersion == null) {
          map.remove('version');
        } else {
          map['version'] = badVersion;
        }
        expect(
          () => TerminalPaletteCodec.parse(jsonEncode(map)),
          throwsFormatException,
          reason: 'version=$badVersion must be rejected',
        );
      }

      // Missing or wrong format must be rejected even when dark/light maps exist.
      final missingFormat = TerminalPaletteCodec.toJson(
        TerminalPalettes.solarized,
      )..remove('format');
      expect(
        () => TerminalPaletteCodec.parse(jsonEncode(missingFormat)),
        throwsFormatException,
      );

      final wrongFormat = TerminalPaletteCodec.toJson(
        TerminalPalettes.solarized,
      )..['format'] = 'some-other-format';
      expect(
        () => TerminalPaletteCodec.parse(jsonEncode(wrongFormat)),
        throwsFormatException,
      );

      expect(() => TerminalPaletteCodec.parse(''), throwsFormatException);
      expect(
        () => TerminalPaletteCodec.parse('not a palette'),
        throwsFormatException,
      );
    });

    test('pairs Windows Terminal schemes via profile colorScheme {dark, light}', () {
      final parsed = TerminalPaletteCodec.parse(_wtProfilePairedJson);
      expect(parsed.filledOppositeHalf, isFalse);
      expect(parsed.filledHalfIsDark, isNull);
      expect(parsed.palette.dark.background, const Color(0xFF1E1E2E));
      expect(parsed.palette.dark.magenta, const Color(0xFFF5C2E7));
      expect(parsed.palette.light.background, const Color(0xFFEFF1F5));
    });

    test('does not pair unrelated multi-scheme Windows Terminal files without profiles', () {
      final parsed = TerminalPaletteCodec.parse(_wtUnpairedMultiJson);
      expect(parsed.filledOppositeHalf, isTrue);
      expect(parsed.filledHalfIsDark, isTrue);
      expect(parsed.palette.name, 'Catppuccin');
      expect(parsed.palette.dark.background, const Color(0xFF1E1E2E));
      expect(parsed.palette.light, TerminalThemes.light);

      final candidates = TerminalPaletteCodec.parseCandidates(
        _wtUnpairedMultiJson,
      );
      expect(candidates, hasLength(2));
      expect(candidates[0].palette.name, 'Catppuccin');
      expect(candidates[0].filledHalfIsDark, isTrue);
      expect(candidates[1].palette.name, 'Catppuccin Latte');
      expect(candidates[1].filledHalfIsDark, isFalse);
    });

    test('parses 8-digit Windows Terminal colors as RGBA (#RRGGBBAA)', () {
      final scheme = Map<String, Object?>.from(
        jsonDecode(_wtDarkOnlyJson) as Map,
      );
      scheme['selectionBackground'] = '#33467C80';
      scheme['cursorColor'] = '#C0CAF5CC';
      final parsed = TerminalPaletteCodec.parse(jsonEncode(scheme));
      expect(parsed.palette.dark.selection, const Color(0x8033467C));
      expect(parsed.palette.dark.cursor, const Color(0xCCC0CAF5));
    });

    test('parses a single Windows Terminal scheme and fills opposite half', () {
      final parsed = TerminalPaletteCodec.parse(_wtDarkOnlyJson);
      expect(parsed.filledOppositeHalf, isTrue);
      expect(parsed.filledHalfIsDark, isTrue);
      expect(parsed.palette.name, 'Tokyo Night');
      expect(parsed.palette.dark.background, const Color(0xFF1A1B26));
      expect(parsed.palette.light, TerminalThemes.light);
    });

    test('parses an iTerm2 .itermcolors file and unescapes XML entities in name', () {
      final xmlWithName = _itermPlist(
        bg: (253 / 255, 246 / 255, 227 / 255),
        fg: (101 / 255, 123 / 255, 131 / 255),
        name: 'A &amp; B &lt;Light&gt; &quot;1&quot; &apos;x&apos; &#35;&#x21; &amp;lt;',
        colorSpace: 'sRGB',
      );
      final parsed = TerminalPaletteCodec.parse(
        xmlWithName,
        fileName: 'Paper Light.itermcolors',
      );
      expect(parsed.filledOppositeHalf, isTrue);
      expect(parsed.filledHalfIsDark, isFalse);
      expect(parsed.palette.name, 'A & B <Light> "1" \'x\' #! &lt;');
      expect(parsed.palette.light.background, const Color(0xFFFDF6E3));
      expect(parsed.palette.dark, TerminalThemes.dark);
    });

    test('clamps slightly extended-range iTerm2 components instead of dividing by 255', () {
      final extended = _itermPlist(
        bg: (1.0000001, 0.9999999, 1.0000005),
        fg: (-0.000001, 0.0, 0.0),
        colorSpace: 'Calibrated',
      );
      final parsed = TerminalPaletteCodec.parse(
        extended,
        fileName: 'Extended.itermcolors',
      );
      expect(parsed.palette.light.background, const Color(0xFFFFFFFF));
      expect(parsed.palette.light.foreground, const Color(0xFF000000));
    });

    test('parses whole-file 0-255 iTerm2 components consistently', () {
      final scaled255 = _itermPlist(
        bg: (253, 246, 227),
        fg: (1, 2, 3),
      );
      final parsed = TerminalPaletteCodec.parse(
        scaled255,
        fileName: 'Scaled255.itermcolors',
      );
      expect(parsed.palette.light.background, const Color(0xFFFDF6E3));
      expect(parsed.palette.light.foreground, const Color(0xFF010203));
    });

    test('rejects P3 color space and non-finite iTerm2 components', () {
      final p3Plist = _itermPlist(
        bg: (0.1, 0.1, 0.1),
        fg: (0.9, 0.9, 0.9),
        colorSpace: 'P3',
      );
      expect(
        () => TerminalPaletteCodec.parse(p3Plist, fileName: 'P3.itermcolors'),
        throwsFormatException,
      );

      for (final bad in const ['NaN', 'Infinity', '-Infinity']) {
        final badPlist = _itermLightPlist.replaceFirst(
          RegExp(r'<key>Red Component</key><real>[^<]+</real>'),
          '<key>Red Component</key><real>$bad</real>',
        );
        expect(
          () => TerminalPaletteCodec.parse(badPlist, fileName: 'Bad.itermcolors'),
          throwsFormatException,
          reason: 'iTerm2 component $bad must be rejected',
        );
      }
    });

    test('rejects binary .itermcolors and invalid UTF-8 with FormatException', () {
      final bplistBytes = [
        ...utf8.encode('bplist00'),
        0x00,
        0xFF,
        0xFE,
      ];
      expect(
        () => TerminalPaletteCodec.parseBytes(
          bplistBytes,
          fileName: 'Binary.itermcolors',
        ),
        throwsFormatException,
      );
      expect(
        () => TerminalPaletteCodec.parseBytes(
          const [0xFF, 0xFE, 0xFD],
          fileName: 'Corrupt.itermcolors',
        ),
        throwsFormatException,
      );
    });

    test('decodeStored skips invalid, reserved, duplicate, and excess rows', () {
      final validA = TerminalPaletteCodec.toJson(
        TerminalPalettes.catppuccin.copyWith(id: 'custom-a', name: 'Custom A'),
      );
      final validB = TerminalPaletteCodec.toJson(
        TerminalPalettes.solarized.copyWith(id: 'custom-b', name: 'Custom B'),
      );
      final collidingBuiltin = TerminalPaletteCodec.toJson(
        TerminalPalettes.catppuccin,
      );
      final duplicateA = TerminalPaletteCodec.toJson(
        TerminalPalettes.solarized.copyWith(id: 'custom-a', name: 'Dup A'),
      );
      final badRow = <String, Object?>{'format': kTerminalPaletteFormat};
      final traversalRow = TerminalPaletteCodec.toJson(
        TerminalPalettes.solarized.copyWith(id: '../escape', name: 'Safe'),
      );

      final decoded = TerminalPaletteCodec.decodeStored(
        [badRow, collidingBuiltin, validA, duplicateA, traversalRow, validB],
        reservedIds: TerminalPalettes.builtinIds,
        maxCount: 2,
      );
      expect(decoded, hasLength(2));
      expect(decoded[0].id, 'custom-a');
      expect(decoded[1].id, 'escape');
      expect(decoded[1].id.contains('/'), isFalse);
    });

    test('sanitizes long names and deduplicates ids', () {
      final longName = 'A' * 120;
      final map = TerminalPaletteCodec.toJson(TerminalPalettes.solarized);
      map['name'] = '  $longName  ';
      final parsed = TerminalPaletteCodec.parse(jsonEncode(map));
      expect(
        parsed.palette.name.length,
        lessThanOrEqualTo(TerminalPaletteCodec.maxNameLength),
      );
      expect(
        TerminalPaletteCodec.uniqueId('Dracula', {'dracula', 'dracula-2'}),
        'dracula-3',
      );
    });

    test('documented JSON Schema matches codec constants', () {
      final file = File('docs/schemas/serverbox-terminal-palette.schema.json');
      expect(file.existsSync(), isTrue);
      final schema = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
      expect(
        schema[r'$id'],
        '${Urls.rawRepo}/docs/schemas/$kTerminalPaletteFormat.schema.json',
      );
      final props = schema['properties'] as Map<String, Object?>;
      expect(props.containsKey(r'$schema'), isTrue);
      expect(
        (props['format'] as Map<String, Object?>)['const'],
        kTerminalPaletteFormat,
      );
      expect(
        (props['version'] as Map<String, Object?>)['const'],
        kTerminalPaletteVersion,
      );
      expect(
        (props['id'] as Map<String, Object?>)['maxLength'],
        64,
      );
      expect(
        (props['name'] as Map<String, Object?>)['maxLength'],
        TerminalPaletteCodec.maxNameLength,
      );
      final defs = schema[r'$defs'] as Map<String, Object?>;
      final colorProps =
          (defs['colors'] as Map<String, Object?>)['properties']
              as Map<String, Object?>;
      expect(colorProps.containsKey('selectionCursor'), isFalse);
    });

    test('native JSON palette with XML markers in name round-trips as JSON', () {
      final weird = TerminalPalettes.solarized.copyWith(
        id: 'xml-marker-name',
        name: 'Ansi 0 Color <dict>',
      );
      final parsed = TerminalPaletteCodec.parse(
        TerminalPaletteCodec.toJsonString(weird),
      );
      expect(parsed.palette.name, 'Ansi 0 Color <dict>');
    });

    test('parses JSONC comments in Windows Terminal settings but keeps ServerBox strict', () {
      const jsonc = '''
// Windows Terminal settings.json with comments
{
  /* profile defaults */
  "profiles": {
    "defaults": {
      "colorScheme": {
        "dark": "Tokyo Night",
        "light": "Tokyo Night",
      },
    },
  },
  "schemes": [
    $_wtDarkOnlyJson,
  ],
}
''';
      final parsed = TerminalPaletteCodec.parse(jsonc);
      expect(parsed.filledOppositeHalf, isFalse);
      expect(parsed.palette.dark.background, const Color(0xFF1A1B26));
      expect(parsed.palette.light.background, const Color(0xFF1A1B26));

      final commentedNative =
          '// comment\n${TerminalPaletteCodec.toJsonString(TerminalPalettes.solarized)}';
      expect(
        () => TerminalPaletteCodec.parse(commentedNative),
        throwsFormatException,
      );
    });

    test('truncates long names without splitting multi-unit Unicode characters', () {
      final raw = TerminalPaletteCodec.toJson(TerminalPalettes.solarized);
      raw['name'] = '${'A' * 63}🎨extra';
      final parsed = TerminalPaletteCodec.parse(jsonEncode(raw));
      expect(parsed.palette.name, '${'A' * 63}🎨');
      expect(parsed.palette.name.characters.length, TerminalPaletteCodec.maxNameLength);
    });

    test('truncates long names to the schema limit in code points', () {
      // One grapheme of seven code points (a ZWJ family emoji).
      const family = '\u{1F468}\u200D\u{1F469}\u200D\u{1F467}\u200D\u{1F466}';
      final raw = TerminalPaletteCodec.toJson(TerminalPalettes.solarized);
      raw['name'] = '${'A' * 60}$family';
      final parsed = TerminalPaletteCodec.parse(jsonEncode(raw));
      expect(parsed.palette.name, 'A' * 60);

      final ascii = 'B' * TerminalPaletteCodec.maxNameLength;
      raw['name'] = ascii;
      expect(TerminalPaletteCodec.parse(jsonEncode(raw)).palette.name, ascii);

      // A first grapheme longer than the limit leaves nothing to keep.
      raw['name'] = 'A${'\u0301' * TerminalPaletteCodec.maxNameLength}';
      expect(
        TerminalPaletteCodec.parse(jsonEncode(raw)).palette.name,
        'Imported',
      );
    });

    test('single-scheme WT profile promotes its scheme without hiding others', () {
      final raw = jsonDecode(_wtUnpairedMultiJson) as Map<String, Object?>;
      raw['profiles'] = {
        'defaults': {'colorScheme': 'Catppuccin Latte'},
      };
      final candidates = TerminalPaletteCodec.parseCandidates(jsonEncode(raw));
      expect(candidates, hasLength(2));
      expect(candidates[0].palette.name, 'Catppuccin Latte');
      expect(candidates[1].palette.name, 'Catppuccin');
    });

    test('WT multi-scheme file skips an incomplete entry instead of failing all', () {
      final raw = jsonDecode(_wtUnpairedMultiJson) as Map<String, Object?>;
      final schemes = List<Object?>.from(raw['schemes'] as List);
      schemes.insert(0, {
        'name': 'Broken',
        'background': '#000000',
        'black': '#111111',
      });
      raw['schemes'] = schemes;
      final candidates = TerminalPaletteCodec.parseCandidates(jsonEncode(raw));
      expect(candidates, hasLength(2));
      expect(candidates.map((c) => c.palette.name), [
        'Catppuccin',
        'Catppuccin Latte',
      ]);
    });

    test('rejects #0x hex prefix and malformed optional cursor/selection', () {
      final badPrefix = TerminalPaletteCodec.toJson(TerminalPalettes.solarized);
      (badPrefix['dark'] as Map<String, Object?>)['foreground'] = '#0xFFFFFF';
      expect(
        () => TerminalPaletteCodec.parse(jsonEncode(badPrefix)),
        throwsFormatException,
      );

      final badCursor = TerminalPaletteCodec.toJson(TerminalPalettes.solarized);
      (badCursor['dark'] as Map<String, Object?>)['cursor'] = 'not-a-color';
      expect(
        () => TerminalPaletteCodec.parse(jsonEncode(badCursor)),
        throwsFormatException,
      );
    });

    test('iTerm2 XML parser handles comments and rejects malformed/out-of-range', () {
      final commented = _itermLightPlist.replaceFirst(
        '<key>Background Color</key>',
        '<!-- <key>Background Color</key><dict><key>Red Component</key><real>0</real></dict> -->\n  <key>Background Color</key>',
      );
      final parsed = TerminalPaletteCodec.parse(
        commented,
        fileName: 'Commented.itermcolors',
      );
      expect(parsed.palette.light.background, const Color(0xFFFDF6E3));

      // Out-of-range negative and >255 values must be rejected.
      final negative = _itermPlist(bg: (-0.5, 0.2, 0.2), fg: (0.8, 0.8, 0.8));
      expect(
        () => TerminalPaletteCodec.parse(negative, fileName: 'Neg.itermcolors'),
        throwsFormatException,
      );
      final tooLarge = _itermPlist(bg: (300, 10, 10), fg: (200, 200, 200));
      expect(
        () => TerminalPaletteCodec.parse(tooLarge, fileName: 'Big.itermcolors'),
        throwsFormatException,
      );

      // Repeated unclosed <dict> (previous regex ReDoS pattern) fails fast.
      final adversarial =
          '<plist><dict>${'<key>Foreground Color</key><dict>' * 4000}';
      expect(
        () => TerminalPaletteCodec.parse(
          adversarial,
          fileName: 'Malformed.itermcolors',
        ),
        throwsFormatException,
      );
    });

    testWidgets(
      'TerminalLook keeps background opaque for translucent imported palette',
      (tester) async {
        await openTestDb();
        addTearDown(closeTestDb);
        final store = Stores.setting;
        final raw = TerminalPaletteCodec.toJson(TerminalPalettes.solarized);
        raw['id'] = 'semi-bg';
        raw['name'] = 'Semi Bg';
        (raw['dark'] as Map<String, Object?>)['background'] = '#80002B36';
        final parsed = TerminalPaletteCodec.parse(jsonEncode(raw));
        TerminalPalettes.installImported(store, parsed, targetIsDark: true);
        store.termTheme.put(TerminalThemeMode.dark);
        store.termFollowAppBg.put(false);

        late TerminalLookData look;
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(),
            home: Builder(
              builder: (context) {
                look = TerminalLook.resolve(context);
                return const SizedBox.shrink();
              },
            ),
          ),
        );
        final expected = Color.alphaBlend(
          const Color(0x80002B36),
          Colors.black,
        );
        expect(look.opaqueBackground, expected);
        expect(look.background, expected);
        // What reverse video paints and the terminal reports.
        expect(look.theme.background, expected);
      },
    );

    test('exportTerminalPaletteFile cleans up temp dir when cleanup is true', () async {
      final root = await Directory.systemTemp.createTemp('sbx-export-test-');
      try {
        late String sharedPath;
        await exportTerminalPaletteFile(
          TerminalPalettes.solarized,
          tempRoot: root,
          cleanup: true,
          share: (path) async {
            sharedPath = path;
            final file = File(path);
            expect(file.existsSync(), isTrue);
            final decoded = TerminalPaletteCodec.parse(file.readAsStringSync());
            expect(decoded.palette.id, TerminalPalettes.solarizedId);
          },
        );
        expect(File(sharedPath).parent.existsSync(), isFalse);

        // Also cleans up when share throws.
        late String failedPath;
        await expectLater(
          exportTerminalPaletteFile(
            TerminalPalettes.solarized,
            tempRoot: root,
            cleanup: true,
            share: (path) async {
              failedPath = path;
              throw StateError('share failed');
            },
          ),
          throwsStateError,
        );
        expect(File(failedPath).parent.existsSync(), isFalse);

      // Desktop (cleanup: false) preserves the exported file for reveal on
      // success, and cleans up if sharing fails.
      late String desktopPath;
      await exportTerminalPaletteFile(
        TerminalPalettes.catppuccin,
        tempRoot: root,
        cleanup: false,
        share: (path) async {
          desktopPath = path;
        },
      );
      expect(File(desktopPath).existsSync(), isTrue);

      late String failedDesktopPath;
      await expectLater(
        exportTerminalPaletteFile(
          TerminalPalettes.catppuccin,
          tempRoot: root,
          cleanup: false,
          share: (path) async {
            failedDesktopPath = path;
            throw StateError('desktop share failed');
          },
        ),
        throwsStateError,
      );
      expect(File(failedDesktopPath).parent.existsSync(), isFalse);
      } finally {
        await root.delete(recursive: true);
      }
    });
  });
}

const _wtDarkOnlyJson = '''
{
  "name": "Tokyo Night",
  "background": "#1A1B26",
  "foreground": "#C0CAF5",
  "cursorColor": "#C0CAF5",
  "selectionBackground": "#33467C",
  "black": "#15161E",
  "red": "#F7768E",
  "green": "#9ECE6A",
  "yellow": "#E0AF68",
  "blue": "#7AA2F7",
  "purple": "#BB9AF7",
  "cyan": "#7DCFFF",
  "white": "#A9B1D6",
  "brightBlack": "#414868",
  "brightRed": "#F7768E",
  "brightGreen": "#9ECE6A",
  "brightYellow": "#E0AF68",
  "brightBlue": "#7AA2F7",
  "brightPurple": "#BB9AF7",
  "brightCyan": "#7DCFFF",
  "brightWhite": "#C0CAF5"
}
''';

const _wtUnpairedMultiJson = '''
{
  "schemes": [
    {
      "name": "Catppuccin",
      "background": "#1E1E2E",
      "foreground": "#CDD6F4",
      "black": "#45475A",
      "red": "#F38BA8",
      "green": "#A6E3A1",
      "yellow": "#F9E2AF",
      "blue": "#89B4FA",
      "purple": "#F5C2E7",
      "cyan": "#94E2D5",
      "white": "#BAC2DE",
      "brightBlack": "#585B70",
      "brightRed": "#F38BA8",
      "brightGreen": "#A6E3A1",
      "brightYellow": "#F9E2AF",
      "brightBlue": "#89B4FA",
      "brightPurple": "#F5C2E7",
      "brightCyan": "#94E2D5",
      "brightWhite": "#A6ADC8"
    },
    {
      "name": "Catppuccin Latte",
      "background": "#EFF1F5",
      "foreground": "#4C4F69",
      "black": "#5C5F77",
      "red": "#D20F39",
      "green": "#40A02B",
      "yellow": "#DF8E1D",
      "blue": "#1E66F5",
      "purple": "#EA76CB",
      "cyan": "#179299",
      "white": "#ACB0BE",
      "brightBlack": "#6C6F85",
      "brightRed": "#D20F39",
      "brightGreen": "#40A02B",
      "brightYellow": "#DF8E1D",
      "brightBlue": "#1E66F5",
      "brightPurple": "#EA76CB",
      "brightCyan": "#179299",
      "brightWhite": "#BCC0CC"
    }
  ]
}
''';

const _wtProfilePairedJson = '''
{
  "profiles": {
    "defaults": {
      "colorScheme": {
        "dark": "Catppuccin Mocha",
        "light": "Catppuccin Latte"
      }
    }
  },
  "schemes": [
    {
      "name": "Unrelated Dark",
      "background": "#111111",
      "foreground": "#EEEEEE",
      "black": "#000000",
      "red": "#AA0000",
      "green": "#00AA00",
      "yellow": "#AA5500",
      "blue": "#0000AA",
      "purple": "#AA00AA",
      "cyan": "#00AAAA",
      "white": "#AAAAAA",
      "brightBlack": "#555555",
      "brightRed": "#FF5555",
      "brightGreen": "#55FF55",
      "brightYellow": "#FFFF55",
      "brightBlue": "#5555FF",
      "brightPurple": "#FF55FF",
      "brightCyan": "#55FFFF",
      "brightWhite": "#FFFFFF"
    },
    {
      "name": "Unrelated Light",
      "background": "#FFFFFF",
      "foreground": "#111111",
      "black": "#000000",
      "red": "#AA0000",
      "green": "#00AA00",
      "yellow": "#AA5500",
      "blue": "#0000AA",
      "purple": "#AA00AA",
      "cyan": "#00AAAA",
      "white": "#AAAAAA",
      "brightBlack": "#555555",
      "brightRed": "#FF5555",
      "brightGreen": "#55FF55",
      "brightYellow": "#FFFF55",
      "brightBlue": "#5555FF",
      "brightPurple": "#FF55FF",
      "brightCyan": "#55FFFF",
      "brightWhite": "#FFFFFF"
    },
    {
      "name": "Catppuccin Mocha",
      "background": "#1E1E2E",
      "foreground": "#CDD6F4",
      "black": "#45475A",
      "red": "#F38BA8",
      "green": "#A6E3A1",
      "yellow": "#F9E2AF",
      "blue": "#89B4FA",
      "purple": "#F5C2E7",
      "cyan": "#94E2D5",
      "white": "#BAC2DE",
      "brightBlack": "#585B70",
      "brightRed": "#F38BA8",
      "brightGreen": "#A6E3A1",
      "brightYellow": "#F9E2AF",
      "brightBlue": "#89B4FA",
      "brightPurple": "#F5C2E7",
      "brightCyan": "#94E2D5",
      "brightWhite": "#A6ADC8"
    },
    {
      "name": "Catppuccin Latte",
      "background": "#EFF1F5",
      "foreground": "#4C4F69",
      "black": "#5C5F77",
      "red": "#D20F39",
      "green": "#40A02B",
      "yellow": "#DF8E1D",
      "blue": "#1E66F5",
      "purple": "#EA76CB",
      "cyan": "#179299",
      "white": "#ACB0BE",
      "brightBlack": "#6C6F85",
      "brightRed": "#D20F39",
      "brightGreen": "#40A02B",
      "brightYellow": "#DF8E1D",
      "brightBlue": "#1E66F5",
      "brightPurple": "#EA76CB",
      "brightCyan": "#179299",
      "brightWhite": "#BCC0CC"
    }
  ]
}
''';

String get _itermLightPlist => _itermPlist(
  bg: (253 / 255, 246 / 255, 227 / 255),
  fg: (101 / 255, 123 / 255, 131 / 255),
);

String _itermPlist({
  required (double, double, double) bg,
  required (double, double, double) fg,
  String? name,
  String? colorSpace,
}) {
  String entry(String key, double r, double g, double b) =>
      '''
  <key>$key</key>
  <dict>
    ${colorSpace == null ? '' : '<key>Color Space</key><string>$colorSpace</string>'}
    <key>Red Component</key><real>$r</real>
    <key>Green Component</key><real>$g</real>
    <key>Blue Component</key><real>$b</real>
  </dict>
''';

  final buf = StringBuffer(
    '<?xml version="1.0" encoding="UTF-8"?>\n<plist version="1.0"><dict>\n',
  );
  if (name != null) {
    buf.write('  <key>name</key><string>$name</string>\n');
  }
  buf.write(entry('Background Color', bg.$1, bg.$2, bg.$3));
  buf.write(entry('Foreground Color', fg.$1, fg.$2, fg.$3));
  for (var i = 0; i < 16; i++) {
    buf.write(entry('Ansi $i Color', i / 16, 0.2, 0.4));
  }
  buf.write('</dict></plist>');
  return buf.toString();
}
