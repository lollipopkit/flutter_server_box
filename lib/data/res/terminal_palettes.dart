import 'package:fl_lib/fl_lib.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/terminal/palette.dart';
import 'package:server_box/data/model/terminal/palette_codec.dart';
import 'package:server_box/data/res/terminal.dart';
import 'package:server_box/data/store/setting.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:xterm_plus/ui.dart' hide TerminalThemes;

/// Built-in terminal palettes and resolution for the active light/dark slot.
abstract final class TerminalPalettes {
  static const serverBoxId = 'serverbox';
  static const catppuccinId = 'catppuccin';
  static const solarizedId = 'solarized';

  /// The app's own palette: the original dark half, and a light half whose
  /// 16 ANSI colors are independent of the dark set so full-screen TUI menus
  /// stay readable on a light background.
  static const serverBox = TerminalPalette(
    id: serverBoxId,
    name: 'ServerBox',
    builtin: true,
    dark: TerminalThemes.dark,
    light: TerminalThemes.light,
  );

  /// Catppuccin Mocha (dark) and Latte (light).
  ///
  /// Colors from the official Catppuccin Windows Terminal port:
  /// https://github.com/catppuccin/windows-terminal
  static const catppuccin = TerminalPalette(
    id: catppuccinId,
    name: 'Catppuccin',
    builtin: true,
    dark: _catppuccinMocha,
    light: _catppuccinLatte,
  );

  /// Solarized Dark and Light, using Ethan Schoonover's 16-color mapping.
  static const solarized = TerminalPalette(
    id: solarizedId,
    name: 'Solarized',
    builtin: true,
    dark: _solarizedDark,
    light: _solarizedLight,
  );

  static const List<TerminalPalette> builtin = [
    serverBox,
    catppuccin,
    solarized,
  ];

  static const Set<String> builtinIds = {
    serverBoxId,
    catppuccinId,
    solarizedId,
  };

  /// Maximum number of imported custom palettes kept in
  /// [SettingStore.termPaletteCustom].
  static const maxCustomPalettes = 32;

  /// Maximum palette file size accepted by import (512 KiB).
  static const maxImportBytes = 512 * 1024;

  /// Built-in palettes followed by validated custom palettes (capped at
  /// [maxCustomPalettes]).
  static List<TerminalPalette> installedOf(SettingStore setting) => [
    ...builtin,
    ..._customOf(setting),
  ];

  static List<TerminalPalette> _customOf(SettingStore setting) =>
      TerminalPaletteCodec.decodeStored(
        setting.termPaletteCustom.fetch(),
        reservedIds: builtinIds,
        maxCount: maxCustomPalettes,
      );

  /// Fires whenever the active terminal theme mode, palette selection,
  /// background preference, or imported palette list changes.
  static Listenable listenableOf(SettingStore setting) => Listenable.merge([
    setting.termTheme.listenable(),
    setting.termPaletteLightId.listenable(),
    setting.termPaletteDarkId.listenable(),
    setting.termFollowAppBg.listenable(),
    setting.termPaletteCustom.listenable(),
  ]);

  /// The setting property holding the selected palette id for [isDark].
  static SqlitePropDefault<String> idPropOf(
    SettingStore setting, {
    required bool isDark,
  }) => isDark ? setting.termPaletteDarkId : setting.termPaletteLightId;

  /// The selected palette for [isDark], or [serverBox] if the stored id is
  /// unknown.
  static TerminalPalette resolve(
    SettingStore setting, {
    required bool isDark,
  }) {
    final want = idPropOf(setting, isDark: isDark).fetch();
    for (final palette in builtin) {
      if (palette.id == want) return palette;
    }
    for (final palette in _customOf(setting)) {
      if (palette.id == want) return palette;
    }
    return serverBox;
  }

  static TerminalTheme themeOf(SettingStore setting, {required bool isDark}) =>
      resolve(setting, isDark: isDark).half(isDark: isDark);

  /// Number of valid custom palettes currently saved in [setting].
  static int customCountOf(SettingStore setting) => _customOf(setting).length;

  /// Saves an imported [parsed] palette with a unique id and selects it, in
  /// one transaction: a failed write leaves the list and both slots as they
  /// were and throws.
  /// - Throws a [FormatException] when [maxCustomPalettes] is already reached.
  /// - Single-scheme imports update only the half matching their background
  ///   luminance, leaving the other appearance mode unchanged.
  /// - Paired imports update [targetIsDark], and also update the opposite slot
  ///   when both slots previously shared the same palette.
  static TerminalPalette installImported(
    SettingStore setting,
    TerminalPaletteParseResult parsed, {
    required bool targetIsDark,
  }) => installImportedBatch(
    setting,
    [parsed],
    targetIsDark: targetIsDark,
  ).single;

  /// Saves every palette in [results] with unique ids and updates active slots
  /// in a single transaction: a failed write or exceeding [maxCustomPalettes]
  /// changes nothing and throws.
  static List<TerminalPalette> installImportedBatch(
    SettingStore setting,
    List<TerminalPaletteParseResult> results, {
    required bool targetIsDark,
  }) {
    if (results.isEmpty) return const [];

    final existingCustom = _customOf(setting);
    if (existingCustom.length + results.length > maxCustomPalettes) {
      throw FormatException(l10n.termPaletteLimitReached(maxCustomPalettes));
    }

    var lightId = setting.termPaletteLightId.fetch();
    var darkId = setting.termPaletteDarkId.fetch();
    // A selected id whose palette is missing (deleted, or not synced here yet)
    // stays reserved: taking it would switch that slot to this import.
    final taken = {
      ...builtinIds,
      for (final p in existingCustom) p.id,
      lightId,
      darkId,
    };

    final installed = <TerminalPalette>[];
    var lightChanged = false;
    var darkChanged = false;

    for (final parsed in results) {
      final preferredId = parsed.palette.id;
      final id = TerminalPaletteCodec.isValidId(preferredId) &&
              !taken.contains(preferredId)
          ? preferredId
          : TerminalPaletteCodec.uniqueId(
              preferredId.isNotEmpty ? preferredId : parsed.palette.name,
              taken,
            );
      taken.add(id);
      installed.add(parsed.palette.copyWith(id: id, builtin: false));

      if (parsed.filledOppositeHalf && parsed.filledHalfIsDark != null) {
        if (parsed.filledHalfIsDark!) {
          darkId = id;
          darkChanged = true;
        } else {
          lightId = id;
          lightChanged = true;
        }
      } else {
        final shared = lightId == darkId;
        if (targetIsDark || shared) {
          darkId = id;
          darkChanged = true;
        }
        if (!targetIsDark || shared) {
          lightId = id;
          lightChanged = true;
        }
      }
    }

    SqliteStore.transact(() {
      setting.termPaletteCustom.putSync([
        for (final p in existingCustom) TerminalPaletteCodec.toJson(p),
        for (final p in installed) TerminalPaletteCodec.toJson(p),
      ]);
      if (lightChanged) setting.termPaletteLightId.putSync(lightId);
      if (darkChanged) setting.termPaletteDarkId.putSync(darkId);
    });
    return installed;
  }

  /// Applies [paletteId] to both light and dark slots in one transaction.
  static void selectBoth(SettingStore setting, String paletteId) {
    SqliteStore.transact(() {
      setting.termPaletteLightId.putSync(paletteId);
      setting.termPaletteDarkId.putSync(paletteId);
    });
  }

  /// Removes a custom [palette] and resets any light/dark slot using it back
  /// to [serverBoxId], in one transaction: a failed write changes nothing and
  /// throws.
  static void removeCustom(SettingStore setting, TerminalPalette palette) {
    if (palette.builtin) return;
    final custom = [
      for (final p in _customOf(setting))
        if (p.id != palette.id) TerminalPaletteCodec.toJson(p),
    ];
    SqliteStore.transact(() {
      setting.termPaletteCustom.putSync(custom);
      for (final isDark in const [false, true]) {
        final slot = idPropOf(setting, isDark: isDark);
        if (slot.fetch() == palette.id) slot.putSync(serverBoxId);
      }
    });
  }
}

const _catppuccinMocha = TerminalTheme(
  cursor: Color(0xFFF5E0DC),
  selectionCursor: TerminalPaletteDefaults.selectionCursor,
  selection: Color(0xFF585B70),
  foreground: Color(0xFFCDD6F4),
  background: Color(0xFF1E1E2E),
  // Catppuccin Surface2 / Overlay0 instead of Surface1 / Surface2 so ANSI 30
  // stays legible over Mocha's Base background.
  black: Color(0xFF585B70),
  red: Color(0xFFF38BA8),
  green: Color(0xFFA6E3A1),
  yellow: Color(0xFFF9E2AF),
  blue: Color(0xFF89B4FA),
  magenta: Color(0xFFF5C2E7),
  cyan: Color(0xFF94E2D5),
  white: Color(0xFFBAC2DE),
  brightBlack: Color(0xFF6C7086),
  brightRed: Color(0xFFF38BA8),
  brightGreen: Color(0xFFA6E3A1),
  brightYellow: Color(0xFFF9E2AF),
  brightBlue: Color(0xFF89B4FA),
  brightMagenta: Color(0xFFF5C2E7),
  brightCyan: Color(0xFF94E2D5),
  brightWhite: Color(0xFFA6ADC8),
  searchHitBackground: TerminalPaletteDefaults.searchHitBackground,
  searchHitBackgroundCurrent:
      TerminalPaletteDefaults.searchHitBackgroundCurrent,
  searchHitForeground: TerminalPaletteDefaults.searchHitForeground,
);

const _catppuccinLatte = TerminalTheme(
  cursor: Color(0xFFDC8A78),
  selectionCursor: TerminalPaletteDefaults.selectionCursor,
  selection: Color(0xFFACB0BE),
  foreground: Color(0xFF4C4F69),
  background: Color(0xFFEFF1F5),
  black: Color(0xFF5C5F77),
  red: Color(0xFFD20F39),
  green: Color(0xFF40A02B),
  yellow: Color(0xFFDF8E1D),
  blue: Color(0xFF1E66F5),
  magenta: Color(0xFFEA76CB),
  cyan: Color(0xFF179299),
  // Catppuccin Overlay1 / Overlay2 instead of Surface2 / Surface1 so ANSI 37
  // and 97 stay legible over Latte's Base background.
  white: Color(0xFF8C8FA1),
  brightBlack: Color(0xFF6C6F85),
  brightRed: Color(0xFFD20F39),
  brightGreen: Color(0xFF40A02B),
  brightYellow: Color(0xFFDF8E1D),
  brightBlue: Color(0xFF1E66F5),
  brightMagenta: Color(0xFFEA76CB),
  brightCyan: Color(0xFF179299),
  brightWhite: Color(0xFF7C7F93),
  searchHitBackground: TerminalPaletteDefaults.searchHitBackground,
  searchHitBackgroundCurrent:
      TerminalPaletteDefaults.searchHitBackgroundCurrent,
  searchHitForeground: TerminalPaletteDefaults.searchHitForeground,
);

const _solarizedDark = TerminalTheme(
  cursor: Color(0xFF839496),
  selectionCursor: TerminalPaletteDefaults.selectionCursor,
  // Solarized Blue at 35% alpha: base02 (#073642) blended over base03 (#002B36)
  // drops to ~1.07:1 contrast once xterm paints selection over glyphs.
  selection: Color(0x59268BD2),
  foreground: Color(0xFF839496),
  background: Color(0xFF002B36),
  // Stepped above base02 (#073642, 1.15:1 on base03) so ANSI 30 is readable on
  // the dark background while staying dimmer than brightBlack (#586E75).
  black: Color(0xFF48626B),
  red: Color(0xFFDC322F),
  green: Color(0xFF859900),
  yellow: Color(0xFFB58900),
  blue: Color(0xFF268BD2),
  magenta: Color(0xFFD33682),
  cyan: Color(0xFF2AA198),
  white: Color(0xFFEEE8D5),
  // Solarized base01 instead of base03 (#002B36 == background) so ANSI 90
  // dim text / autosuggestions stay visible on the default dark background.
  brightBlack: Color(0xFF586E75),
  brightRed: Color(0xFFCB4B16),
  brightGreen: Color(0xFF586E75),
  brightYellow: Color(0xFF657B83),
  brightBlue: Color(0xFF839496),
  brightMagenta: Color(0xFF6C71C4),
  brightCyan: Color(0xFF93A1A1),
  brightWhite: Color(0xFFFDF6E3),
  searchHitBackground: TerminalPaletteDefaults.searchHitBackground,
  searchHitBackgroundCurrent:
      TerminalPaletteDefaults.searchHitBackgroundCurrent,
  searchHitForeground: TerminalPaletteDefaults.searchHitForeground,
);

const _solarizedLight = TerminalTheme(
  cursor: Color(0xFF657B83),
  selectionCursor: TerminalPaletteDefaults.selectionCursor,
  // Solarized Blue at 35% alpha: base2 (#EEE8D5) blended over base3 (#FDF6E3)
  // drops to ~1.06:1 contrast once xterm paints selection over glyphs.
  selection: Color(0x59268BD2),
  foreground: Color(0xFF657B83),
  background: Color(0xFFFDF6E3),
  black: Color(0xFF073642),
  red: Color(0xFFDC322F),
  green: Color(0xFF859900),
  yellow: Color(0xFFB58900),
  blue: Color(0xFF268BD2),
  magenta: Color(0xFFD33682),
  cyan: Color(0xFF2AA198),
  // Solarized base0 instead of base2 (#EEE8D5, 1.14:1 on base3) so ANSI 37
  // stays legible over the light background.
  white: Color(0xFF839496),
  brightBlack: Color(0xFF002B36),
  brightRed: Color(0xFFCB4B16),
  brightGreen: Color(0xFF586E75),
  brightYellow: Color(0xFF657B83),
  brightBlue: Color(0xFF839496),
  brightMagenta: Color(0xFF6C71C4),
  brightCyan: Color(0xFF93A1A1),
  // Solarized base01 instead of base3 (#FDF6E3 == background) so ANSI 97
  // bright white text stays readable on the default light background.
  brightWhite: Color(0xFF586E75),
  searchHitBackground: TerminalPaletteDefaults.searchHitBackground,
  searchHitBackgroundCurrent:
      TerminalPaletteDefaults.searchHitBackgroundCurrent,
  searchHitForeground: TerminalPaletteDefaults.searchHitForeground,
);
