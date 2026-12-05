import 'package:material_ui/material_ui.dart';
import 'package:xterm/ui.dart';

/// A terminal color palette with a dark half and a light half.
final class TerminalPalette {
  const TerminalPalette({
    required this.id,
    required this.name,
    required this.dark,
    required this.light,
  });

  /// Stable id stored in [SettingStore.termPaletteLightId] and
  /// [SettingStore.termPaletteDarkId].
  final String id;

  /// Display name shown in settings.
  final String name;

  final TerminalTheme dark;
  final TerminalTheme light;

  /// The half that matches the terminal's current light/dark appearance.
  TerminalTheme half({required bool isDark}) => isDark ? dark : light;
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

/// Shared defaults used by built-in palettes for search-hit highlights and
/// selection handles.
abstract final class TerminalPaletteDefaults {
  static const searchHitBackground = Color(0xFFFFFF2B);
  static const searchHitBackgroundCurrent = Color(0xFF31FF26);
  static const searchHitForeground = Color(0xFF000000);
  static const selectionCursor = Color(0xFF8B2252);
}
