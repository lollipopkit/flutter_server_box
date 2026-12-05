import 'package:fl_lib/fl_lib.dart' show UIs;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/color/oklch.dart';
import 'package:server_box/data/model/terminal/palette.dart';
import 'package:server_box/data/model/terminal/theme_mode.dart';
import 'package:server_box/data/res/terminal.dart';
import 'package:server_box/data/res/terminal_palettes.dart';
import 'package:server_box/data/store/setting.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/view/widget/terminal_look_scope.dart';
import 'package:xterm/ui.dart' hide TerminalThemes;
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
      'TerminalLook.backgroundOf falls back from transparent/translucent '
      'scaffoldBackgroundColor when opaque is required',
      (tester) async {
        const darkSurface = Color(0xFF1A1C20);
        const translucentBg = Color(0x80243040);
        store.termTheme.put(TerminalThemeMode.followApp);
        store.termFollowAppBg.put(true);

        late Color opaqueBg;
        late Color rawBg;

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
        expect(
          opaqueBg,
          Color.alphaBlend(translucentSurface, TerminalThemes.dark.background),
        );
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
  });
}
