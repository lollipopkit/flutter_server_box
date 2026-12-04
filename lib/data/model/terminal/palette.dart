import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/color/oklch.dart';
import 'package:xterm/ui.dart';

/// The documented identifier written into an exported ServerBox palette file.
const kTerminalPaletteFormat = 'serverbox-terminal-palette';

/// The current export version of [kTerminalPaletteFormat].
const kTerminalPaletteVersion = 1;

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
  Color? selectionCursor,
}) {
  assert(ansi16.length == 16);
  final isDark = TerminalPaletteDefaults.isDarkBackground(background);
  return TerminalTheme(
    cursor: cursor ??
        (isDark
            ? const Color.fromARGB(137, 174, 175, 173)
            : const Color.fromARGB(153, 174, 175, 173)),
    selectionCursor:
        selectionCursor ?? TerminalPaletteDefaults.selectionCursor,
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
