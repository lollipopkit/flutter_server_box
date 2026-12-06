import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:fl_lib/theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/data/model/terminal/palette.dart';
import 'package:server_box/data/model/terminal/theme_mode.dart';
import 'package:server_box/data/res/terminal_palettes.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:xterm_plus/ui.dart';

abstract final class TerminalThemes {
  static const dark = TerminalTheme(
    cursor: Color.fromARGB(137, 174, 175, 173),
    selectionCursor: Color(0xff8b2252),
    selection: Color.fromARGB(147, 174, 175, 173),
    foreground: Color(0XFFCCCCCC),
    background: Colors.black,
    searchHitBackground: Color(0XFFFFFF2B),
    searchHitBackgroundCurrent: Color(0XFF31FF26),
    searchHitForeground: Color(0XFF000000),
    red: Color.fromARGB(255, 194, 54, 33),
    green: Color.fromARGB(255, 37, 188, 36),
    yellow: Color.fromARGB(255, 173, 173, 39),
    blue: Color.fromARGB(255, 73, 46, 225),
    magenta: Color.fromARGB(255, 211, 56, 211),
    cyan: Color.fromARGB(255, 51, 187, 200),
    white: Color.fromARGB(255, 203, 204, 205),
    brightBlack: Color.fromARGB(255, 129, 131, 131),
    brightRed: Color.fromARGB(255, 252, 57, 31),
    brightGreen: Color.fromARGB(255, 49, 231, 34),
    brightYellow: Color.fromARGB(255, 234, 236, 35),
    brightBlue: Color.fromARGB(255, 88, 51, 255),
    brightMagenta: Color.fromARGB(255, 249, 53, 248),
    brightCyan: Color.fromARGB(255, 20, 240, 240),
    brightWhite: Color.fromARGB(255, 233, 235, 235),
    black: Color(0xFF4A4D50),
  );
  static const light = TerminalTheme(
    cursor: Color.fromARGB(153, 174, 175, 173),
    selectionCursor: Color(0xff8b2252),
    selection: Color.fromARGB(102, 174, 175, 173),
    foreground: Color(0XFF000000),
    background: Color(0XFFFFFFFF),
    searchHitBackground: Color(0XFFFFFF2B),
    searchHitBackgroundCurrent: Color(0XFF31FF26),
    searchHitForeground: Color(0XFF000000),
    // Independent of the dark 16-color set: those values are washed out on a
    // light background, which is what made full-screen TUI menus hard to read.
    red: Color(0xFFB42318),
    green: Color(0xFF1A7F37),
    yellow: Color(0xFF8A6D00),
    blue: Color(0xFF1E40AF),
    magenta: Color(0xFFA21CAF),
    cyan: Color(0xFF0E7490),
    white: Color(0xFF4B5563),
    brightBlack: Color(0xFF4B4B4B),
    brightRed: Color(0xFF9B1C1C),
    brightGreen: Color(0xFF166534),
    brightYellow: Color(0xFF7A5C00),
    brightBlue: Color(0xFF1E3A8A),
    brightMagenta: Color(0xFF9D174D),
    brightCyan: Color(0xFF155E75),
    brightWhite: Color(0xFF334155),
    black: Color(0xFF1A1A1A),
  );
}

extension TerminalThemeX on TerminalTheme {
  TerminalTheme copyWith({
    Color? cursor,
    Color? selectionCursor,
    Color? selection,
    Color? foreground,
    Color? background,
    Color? searchHitBackground,
    Color? searchHitBackgroundCurrent,
    Color? searchHitForeground,
    Color? red,
    Color? green,
    Color? yellow,
    Color? blue,
    Color? magenta,
    Color? cyan,
    Color? white,
    Color? brightBlack,
    Color? brightRed,
    Color? brightGreen,
    Color? brightYellow,
    Color? brightBlue,
    Color? brightMagenta,
    Color? brightCyan,
    Color? brightWhite,
    Color? black,
  }) {
    return TerminalTheme(
      cursor: cursor ?? this.cursor,
      selectionCursor: selectionCursor ?? this.selectionCursor,
      selection: selection ?? this.selection,
      foreground: foreground ?? this.foreground,
      background: background ?? this.background,
      searchHitBackground: searchHitBackground ?? this.searchHitBackground,
      searchHitBackgroundCurrent:
          searchHitBackgroundCurrent ?? this.searchHitBackgroundCurrent,
      searchHitForeground: searchHitForeground ?? this.searchHitForeground,
      red: red ?? this.red,
      green: green ?? this.green,
      yellow: yellow ?? this.yellow,
      blue: blue ?? this.blue,
      magenta: magenta ?? this.magenta,
      cyan: cyan ?? this.cyan,
      white: white ?? this.white,
      brightBlack: brightBlack ?? this.brightBlack,
      brightRed: brightRed ?? this.brightRed,
      brightGreen: brightGreen ?? this.brightGreen,
      brightYellow: brightYellow ?? this.brightYellow,
      brightBlue: brightBlue ?? this.brightBlue,
      brightMagenta: brightMagenta ?? this.brightMagenta,
      brightCyan: brightCyan ?? this.brightCyan,
      brightWhite: brightWhite ?? this.brightWhite,
      black: black ?? this.black,
    );
  }
}

/// Resolved terminal appearance for a single build against the ambient app
/// theme.
///
/// Always computed from the *outer* app `BuildContext` before any
/// cross-brightness [Theme] wrapper is applied, so `termFollowAppBg` compares
/// against the real app brightness.
final class TerminalLookData {
  const TerminalLookData({
    required this.isDark,
    required this.theme,
    required this.background,
    required this.opaqueBackground,
  });

  final bool isDark;
  final TerminalTheme theme;

  /// Resolved background color for a full-page terminal that sits directly
  /// over [AppBackground] (may be `Colors.transparent` when `termFollowAppBg`
  /// is enabled on a wallpaper/gradient app theme).
  final Color background;

  /// Guaranteed-opaque background color, used for solid surfaces (floating
  /// terminal, snippet output, benchmark log) and the `sshBgImage` tint layer.
  final Color opaqueBackground;

  Brightness get brightness => isDark ? Brightness.dark : Brightness.light;
}

/// How a terminal is configured to look, wherever one is shown.
///
/// Shared rather than read where it is needed, so the terminal in a dialog and
/// the terminal in a tab cannot end up on different fonts or a different theme.
abstract final class TerminalLook {
  /// The bounds of [SettingStore.termLineHeight].
  static const minLineHeight = 1.0;
  static const maxLineHeight = 2.0;

  static TerminalStyle styleOf(BuildContext context) {
    final family = Stores.setting.fontPath.fetch().getFileName();
    final size = Stores.setting.termFontSize.fetch();
    final height = Stores.setting.termLineHeight.fetch().clamp(
      minLineHeight,
      maxLineHeight,
    );
    final style = TerminalStyle.fromTextStyle(
      TextStyle(fontFamily: family, fontSize: size, height: height),
    );
    // Keep the terminal's monospace and custom fonts ahead of UI fallbacks,
    // and a family already on the terminal's list is not added again:
    // `sans-serif` is on both, and the UI list is appended on every theme
    // change.
    final own = style.fontFamilyFallback;
    final uiFallbacks =
        Theme.of(context).textTheme.bodyMedium?.fontFamilyFallback ?? const [];
    return style.copyWith(
      fontFamilyFallback: [
        ...own,
        ...uiFallbacks.where((f) => !own.contains(f)),
      ],
    );
  }

  /// The terminal's own theme setting, falling back to the app's and then to
  /// what the system asked for.
  static bool isDark(BuildContext context) =>
      switch (Stores.setting.termTheme.fetch()) {
        TerminalThemeMode.light => false,
        TerminalThemeMode.dark => true,
        TerminalThemeMode.followApp => context.isDark,
      };

  static TerminalTheme themeOf(BuildContext context) {
    final dark = isDark(context);
    final palette = TerminalPalettes.resolve(Stores.setting, isDark: dark);
    return _themeFor(context, palette: palette, isDark: dark);
  }

  /// Resolves [palette]'s effective opaque background in [isDark] mode.
  ///
  /// The built-in `ServerBox` palette follows the app's seed-tinted theme
  /// surface (for the target brightness) instead of a fixed white/black fill;
  /// all other palettes keep their own declared background.
  static Color paletteBackgroundOf(
    BuildContext context,
    TerminalPalette palette, {
    required bool isDark,
  }) {
    final rawBg = palette.half(isDark: isDark).background;
    if (palette.id == TerminalPalettes.serverBoxId) {
      final brightness = isDark ? Brightness.dark : Brightness.light;
      final theme = chromeThemeOf(context, brightness: brightness);
      return _opaqueFrom(theme, theme.scaffoldBackgroundColor, rawBg);
    }
    return _ensureOpaque(rawBg, isDark: isDark);
  }

  static TerminalTheme _themeFor(
    BuildContext context, {
    required TerminalPalette palette,
    required bool isDark,
  }) {
    final theme = palette.half(isDark: isDark);
    final bg = paletteBackgroundOf(context, palette, isDark: isDark);
    // xterm paints both block cursor and selection over glyphs, so an opaque
    // color from a palette would cover the text underneath.
    Color translucent(Color color, double alpha) =>
        color.a < 0.99 ? color : color.withValues(alpha: alpha);
    return theme.copyWith(
      background: bg,
      cursor: translucent(theme.cursor, 0.55),
      selection: translucent(theme.selection, 0.45),
      selectionCursor: UIs.primaryColor,
    );
  }

  static Color _ensureOpaque(Color color, {required bool isDark}) {
    if (color.a >= 0.999) return color;
    return Color.alphaBlend(color, isDark ? Colors.black : Colors.white);
  }

  static Color _opaqueFrom(
    ThemeData appTheme,
    Color scaffoldBg,
    Color fallbackBg,
  ) {
    if (scaffoldBg.a >= 0.999) return scaffoldBg;
    final rawSurface = appTheme.colorScheme.surface;
    final opaqueBase = _ensureOpaque(
      fallbackBg,
      isDark: appTheme.brightness == Brightness.dark,
    );
    final surface = rawSurface.a >= 0.999
        ? rawSurface
        : Color.alphaBlend(rawSurface, opaqueBase);
    return scaffoldBg.a == 0 ? surface : Color.alphaBlend(scaffoldBg, surface);
  }

  /// Background color the terminal sits on: the app's scaffold background when
  /// [SettingStore.termFollowAppBg] is enabled and brightness matches, or the
  /// palette's own [theme.background] otherwise.
  ///
  /// When [opaque] is true (the default), a transparent or translucent
  /// `scaffoldBackgroundColor` (app wallpaper/gradient or translucent `.fsbt`
  /// surface) falls back to an opaque color derived from `colorScheme.surface`,
  /// and a translucent imported palette background is composited onto an opaque
  /// base.
  static Color backgroundOf(
    BuildContext context,
    TerminalTheme theme, {
    bool opaque = true,
  }) {
    final dark = isDark(context);
    if (Stores.setting.termFollowAppBg.fetch()) {
      final appTheme = Theme.of(context);
      final appIsDark = appTheme.brightness == Brightness.dark;
      if (appIsDark == dark) {
        final scaffoldBg = appTheme.scaffoldBackgroundColor;
        final fallbackBg =
            TerminalPalettes.resolve(Stores.setting, isDark: dark).id ==
                TerminalPalettes.serverBoxId
            ? TerminalPalettes.serverBox.half(isDark: dark).background
            : theme.background;
        return opaque
            ? _opaqueFrom(appTheme, scaffoldBg, fallbackBg)
            : scaffoldBg;
      }
    }
    return _ensureOpaque(theme.background, isDark: dark);
  }

  /// Guaranteed-opaque background for previewing a specific [isDark] slot
  /// (even when the user previews the opposite half in `followApp` mode).
  static Color previewBackgroundOf(
    BuildContext context,
    TerminalPalette palette, {
    required bool isDark,
  }) {
    final baseBg = paletteBackgroundOf(context, palette, isDark: isDark);
    if (Stores.setting.termFollowAppBg.fetch()) {
      final appTheme = Theme.of(context);
      final appIsDark = appTheme.brightness == Brightness.dark;
      if (appIsDark == isDark) {
        return _opaqueFrom(
          appTheme,
          appTheme.scaffoldBackgroundColor,
          palette.half(isDark: isDark).background,
        );
      }
    }
    return baseBg;
  }

  /// The app's own built light and dark themes, populated by `MyApp._buildApp`
  /// (same pattern as `ServerFullScreenTheme.dark`). Reused by [chromeThemeOf]
  /// so cross-brightness terminal chrome does not rebuild [ThemeData] per
  /// frame and preserves opposite-brightness dynamic colors.
  static ThemeData? appLightTheme;
  static ThemeData? appDarkTheme;

  /// App chrome theme in [brightness], preserving `.fsbt` theme packages,
  /// component themes, and font fallbacks when the terminal is pinned opposite
  /// to the app's own brightness. Returns `Theme.of(context)` untouched when
  /// brightness already matches.
  static ThemeData chromeThemeOf(
    BuildContext context, {
    required Brightness brightness,
  }) {
    final appTheme = Theme.of(context);
    if (appTheme.brightness == brightness) return appTheme;
    final cached = brightness == Brightness.dark ? appDarkTheme : appLightTheme;
    if (cached != null && cached.brightness == brightness) return cached;
    return buildAppTheme(
      AppThemeSource.current(),
      seed: UIs.colorSeed,
      brightness: brightness,
    );
  }

  /// Resolves the terminal's light/dark mode, palette theme, and both raw and
  /// guaranteed-opaque backgrounds in one pass against the ambient app theme.
  static TerminalLookData resolve(BuildContext context) {
    final dark = isDark(context);
    final palette = TerminalPalettes.resolve(Stores.setting, isDark: dark);
    final rawBg = palette.half(isDark: dark).background;
    var theme = _themeFor(context, palette: palette, isDark: dark);

    final paletteBg = _ensureOpaque(theme.background, isDark: dark);
    Color background = paletteBg;
    Color opaqueBackground = paletteBg;
    if (Stores.setting.termFollowAppBg.fetch()) {
      final appTheme = Theme.of(context);
      final appIsDark = appTheme.brightness == Brightness.dark;
      if (appIsDark == dark) {
        final scaffoldBg = appTheme.scaffoldBackgroundColor;
        background = scaffoldBg;
        opaqueBackground = _opaqueFrom(appTheme, scaffoldBg, rawBg);
        theme = theme.copyWith(background: opaqueBackground);
      }
    }

    return TerminalLookData(
      isDark: dark,
      theme: theme,
      background: background,
      opaqueBackground: opaqueBackground,
    );
  }
}

/// The terminal font file the user chose ([SettingStore.fontPath]), and
/// whether it loaded: a file that is gone or not a font leaves the terminal on
/// the default fonts, which the settings page says rather than only logs.
abstract final class TerminalFont {
  /// Whether the chosen file failed to load. False with none chosen.
  static final failed = ValueNotifier(false);

  /// Moves on with every [load], so one that finishes after a later one —
  /// the startup load, after the user chose another file or cleared it —
  /// does not report on a font that is no longer the chosen one.
  static int _loads = 0;

  static Future<void> load(String path) async {
    final load = ++_loads;
    if (path.isEmpty) {
      failed.value = false;
      return;
    }
    bool ok;
    try {
      if (!await File(path).exists()) throw FileSystemException('missing', path);
      await FontUtils.loadFrom(path);
      ok = true;
    } catch (e, s) {
      ok = false;
      Loggers.app.warning('Could not load the terminal font', e, s);
    }
    if (load == _loads) failed.value = !ok;
  }
}

