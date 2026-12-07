import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/color/oklch.dart';
import 'package:xterm_plus/ui.dart';

/// The documented identifier written into an exported ServerBox palette file.
const kTerminalPaletteFormat = 'serverbox-terminal-palette';

/// The current export version of [kTerminalPaletteFormat].
const kTerminalPaletteVersion = 1;

/// Stable id of the built-in ServerBox terminal palette.
const kDefaultTerminalPaletteId = 'serverbox';

/// A terminal color palette with a dark half and a light half.
///
/// Built-in palettes are shipped with the app. Imported palettes are stored in
/// [SettingStore.termPaletteCustom] as the same JSON objects the file format
/// uses, and are not part of a `.fsbt` theme package.
final class TerminalPalette {
  const TerminalPalette({
    required this.id,
    required this.name,
    required this.dark,
    required this.light,
    this.builtin = false,
  });

  /// Stable id stored in [SettingStore.termPaletteLightId] and
  /// [SettingStore.termPaletteDarkId]. Built-in ids do not change; imported
  /// ids are assigned at import and then kept.
  final String id;

  /// Display name shown in settings and written on export.
  final String name;

  final bool builtin;
  final TerminalTheme dark;
  final TerminalTheme light;

  /// The half that matches the terminal's current light/dark appearance.
  TerminalTheme half({required bool isDark}) => isDark ? dark : light;

  TerminalPalette copyWith({
    String? id,
    String? name,
    TerminalTheme? dark,
    TerminalTheme? light,
    bool? builtin,
  }) {
    return TerminalPalette(
      id: id ?? this.id,
      name: name ?? this.name,
      dark: dark ?? this.dark,
      light: light ?? this.light,
      builtin: builtin ?? this.builtin,
    );
  }
}

/// The 16 ANSI colors of a [TerminalTheme], in the usual 0–15 order.
List<Color> terminalAnsi16(TerminalTheme theme) => [
      theme.black,
      theme.red,
      theme.green,
      theme.yellow,
      theme.blue,
      theme.magenta,
      theme.cyan,
      theme.white,
      theme.brightBlack,
      theme.brightRed,
      theme.brightGreen,
      theme.brightYellow,
      theme.brightBlue,
      theme.brightMagenta,
      theme.brightCyan,
      theme.brightWhite,
    ];

/// Shared defaults used by built-in and imported palettes for search-hit
/// highlights and selection handles.
abstract final class TerminalPaletteDefaults {
  static const searchHitBackground = Color(0xFFFFFF2B);
  static const searchHitBackgroundCurrent = Color(0xFF31FF26);
  static const searchHitForeground = Color(0xFF000000);
  static const selectionCursor = Color(0xFF8B2252);

  /// True when [background] is dark enough to be the dark half of a palette.
  static bool isDarkBackground(Color background) =>
      relativeLuminance(background) < 0.45;

  /// Default ServerBox dark terminal theme.
  static const defaultDark = TerminalTheme(
    cursor: Color.fromARGB(137, 174, 175, 173),
    selectionCursor: selectionCursor,
    selection: Color.fromARGB(147, 174, 175, 173),
    foreground: Color(0XFFCCCCCC),
    background: Colors.black,
    searchHitBackground: searchHitBackground,
    searchHitBackgroundCurrent: searchHitBackgroundCurrent,
    searchHitForeground: searchHitForeground,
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

  /// Default ServerBox light terminal theme.
  static const defaultLight = TerminalTheme(
    cursor: Color.fromARGB(153, 174, 175, 173),
    selectionCursor: selectionCursor,
    selection: Color.fromARGB(102, 174, 175, 173),
    foreground: Color(0XFF000000),
    background: Color(0XFFFFFFFF),
    searchHitBackground: searchHitBackground,
    searchHitBackgroundCurrent: searchHitBackgroundCurrent,
    searchHitForeground: searchHitForeground,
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

/// Builds a [TerminalTheme] from foreground, background, and the 16 ANSI
/// colors (0–15 order), filling in search-hit colors and optional
/// cursor/selection defaults.
TerminalTheme terminalThemeFromColors({
  required Color foreground,
  required Color background,
  required List<Color> ansi16,
  Color? cursor,
  Color? selection,
}) {
  assert(ansi16.length == 16);
  final isDark = TerminalPaletteDefaults.isDarkBackground(background);
  return TerminalTheme(
    cursor: cursor ??
        (isDark
            ? const Color.fromARGB(137, 174, 175, 173)
            : const Color.fromARGB(153, 174, 175, 173)),
    selectionCursor: TerminalPaletteDefaults.selectionCursor,
    selection: selection ??
        (isDark
            ? const Color.fromARGB(147, 174, 175, 173)
            : const Color.fromARGB(102, 174, 175, 173)),
    foreground: foreground,
    background: background,
    black: ansi16[0],
    red: ansi16[1],
    green: ansi16[2],
    yellow: ansi16[3],
    blue: ansi16[4],
    magenta: ansi16[5],
    cyan: ansi16[6],
    white: ansi16[7],
    brightBlack: ansi16[8],
    brightRed: ansi16[9],
    brightGreen: ansi16[10],
    brightYellow: ansi16[11],
    brightBlue: ansi16[12],
    brightMagenta: ansi16[13],
    brightCyan: ansi16[14],
    brightWhite: ansi16[15],
    searchHitBackground: TerminalPaletteDefaults.searchHitBackground,
    searchHitBackgroundCurrent:
        TerminalPaletteDefaults.searchHitBackgroundCurrent,
    searchHitForeground: TerminalPaletteDefaults.searchHitForeground,
  );
}
