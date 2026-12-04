import 'dart:convert';
import 'dart:io';

import 'package:fl_lib/fl_lib.dart' show UIs;
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/color/oklch.dart';
import 'package:server_box/data/model/terminal/palette.dart';
import 'package:server_box/data/model/terminal/palette_codec.dart';
import 'package:server_box/data/model/terminal/theme_mode.dart';
import 'package:server_box/data/res/terminal.dart';
import 'package:server_box/data/res/terminal_palettes.dart';
import 'package:server_box/data/store/setting.dart';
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
  });

  group('selection from settings', () {
    late SettingStore store;

    setUp(() async {
      await openTestDb();
      store = SettingStore();
      GetIt.instance.registerSingleton<SettingStore>(store);
    });

    tearDown(() async {
      await GetIt.instance.reset();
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

        Future<void> pumpScaffold(Color scaffoldBg) async {
          await tester.pumpWidget(
            MaterialApp(
              theme: ThemeData(
                colorScheme: ColorScheme.fromSeed(
                  seedColor: Colors.blue,
                  brightness: Brightness.dark,
                ).copyWith(surface: darkSurface),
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
        UIs.colorSeed = customSeed;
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
      },
    );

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

    test('rejects newer format versions and unknown content', () {
      final map = TerminalPaletteCodec.toJson(TerminalPalettes.solarized);
      map['version'] = kTerminalPaletteVersion + 1;
      expect(
        () => TerminalPaletteCodec.parse(jsonEncode(map)),
        throwsFormatException,
      );
      expect(() => TerminalPaletteCodec.parse(''), throwsFormatException);
      expect(
        () => TerminalPaletteCodec.parse('not a palette'),
        throwsFormatException,
      );
    });

    test('parses a Windows Terminal schemes array with dark and light', () {
      final parsed = TerminalPaletteCodec.parse(_wtPairedJson);
      expect(parsed.filledOppositeHalf, isFalse);
      expect(parsed.filledHalfIsDark, isNull);
      expect(parsed.palette.dark.background, const Color(0xFF1E1E2E));
      expect(parsed.palette.dark.magenta, const Color(0xFFF5C2E7));
      expect(parsed.palette.light.background, const Color(0xFFEFF1F5));
    });

    test('parses a single Windows Terminal scheme and fills opposite half', () {
      final parsed = TerminalPaletteCodec.parse(_wtDarkOnlyJson);
      expect(parsed.filledOppositeHalf, isTrue);
      expect(parsed.filledHalfIsDark, isTrue);
      expect(parsed.palette.name, 'Tokyo Night');
      expect(parsed.palette.dark.background, const Color(0xFF1A1B26));
      expect(parsed.palette.light, TerminalThemes.light);
    });

    test('parses an iTerm2 .itermcolors file', () {
      final parsed = TerminalPaletteCodec.parse(
        _itermLightPlist,
        fileName: 'Paper Light.itermcolors',
      );
      expect(parsed.filledOppositeHalf, isTrue);
      expect(parsed.filledHalfIsDark, isFalse);
      expect(parsed.palette.name, 'Paper Light');
      expect(parsed.palette.light.background, const Color(0xFFFDF6E3));
      expect(parsed.palette.dark, TerminalThemes.dark);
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
      final props = schema['properties'] as Map<String, Object?>;
      expect(
        (props['format'] as Map<String, Object?>)['const'],
        kTerminalPaletteFormat,
      );
      expect(
        (props['version'] as Map<String, Object?>)['const'],
        kTerminalPaletteVersion,
      );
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

const _wtPairedJson = '''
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

String get _itermLightPlist {
  String entry(String key, double r, double g, double b) =>
      '''
  <key>$key</key>
  <dict>
    <key>Red Component</key><real>$r</real>
    <key>Green Component</key><real>$g</real>
    <key>Blue Component</key><real>$b</real>
  </dict>
''';

  final buf = StringBuffer(
    '<?xml version="1.0" encoding="UTF-8"?>\n<plist version="1.0"><dict>\n',
  );
  buf.write(entry('Background Color', 253 / 255, 246 / 255, 227 / 255));
  buf.write(entry('Foreground Color', 101 / 255, 123 / 255, 131 / 255));
  for (var i = 0; i < 16; i++) {
    buf.write(entry('Ansi $i Color', i / 16, 0.2, 0.4));
  }
  buf.write('</dict></plist>');
  return buf.toString();
}
