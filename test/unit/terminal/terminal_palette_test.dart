import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/color/oklch.dart';
import 'package:server_box/data/model/terminal/palette.dart';
import 'package:server_box/data/model/terminal/theme_mode.dart';
import 'package:server_box/data/res/terminal.dart';
import 'package:server_box/data/res/terminal_palettes.dart';
import 'package:server_box/data/store/setting.dart';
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
  });
}
