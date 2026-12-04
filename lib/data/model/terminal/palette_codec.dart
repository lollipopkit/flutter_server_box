import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:server_box/data/model/terminal/palette.dart';
import 'package:server_box/data/res/terminal.dart';
import 'package:xterm/ui.dart' hide TerminalThemes;

/// How a palette file was read, and whether a missing half had to be filled in.
final class TerminalPaletteParseResult {
  const TerminalPaletteParseResult({
    required this.palette,
    this.filledOppositeHalf = false,
    this.filledHalfIsDark,
  });

  final TerminalPalette palette;

  /// True when the file described only one scheme and the other half was
  /// taken from the built-in ServerBox palette.
  final bool filledOppositeHalf;

  /// When [filledOppositeHalf] is true, whether the imported scheme was dark.
  /// Null when both halves came from the file.
  final bool? filledHalfIsDark;
}

/// Import and export of terminal palettes.
///
/// The native export format is a versioned JSON object identified by
/// [kTerminalPaletteFormat]. Import also accepts a Windows Terminal color
/// scheme (a scheme object or a `schemes` array) and an iTerm2 `.itermcolors`
/// plist. A single-scheme file becomes one half of a palette; the other half
/// is the corresponding ServerBox default.
abstract final class TerminalPaletteCodec {
  /// Maximum display name length stored for an imported palette.
  static const maxNameLength = 64;

  /// Parse [source] as a ServerBox, Windows Terminal, or iTerm2 palette.
  ///
  /// [fileName] is used as a fallback display name and to prefer iTerm2
  /// parsing for `.itermcolors` files.
  static TerminalPaletteParseResult parse(
    String source, {
    String? fileName,
  }) {
    final trimmed = source.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('The file is empty.');
    }

    if (_looksLikeIterm(trimmed, fileName)) {
      return _parseIterm(trimmed, fileName: fileName);
    }

    if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
      final decoded = jsonDecode(trimmed);
      if (decoded is Map) {
        return _parseJsonObject(
          Map<String, Object?>.from(decoded),
          fileName: fileName,
        );
      }
      if (decoded is List) {
        final schemes = [
          for (final item in decoded)
            if (item is Map) Map<String, Object?>.from(item),
        ];
        return _fromWindowsTerminalSchemes(
          schemes,
          fileName: fileName,
        );
      }
    }

    throw const FormatException(
      'Not a ServerBox terminal palette, Windows Terminal scheme, '
      'or iTerm2 color file.',
    );
  }

  /// The native ServerBox JSON object for [palette], suitable for a file or
  /// for [SettingStore.termPaletteCustom].
  static Map<String, Object?> toJson(TerminalPalette palette) => {
        'format': kTerminalPaletteFormat,
        'version': kTerminalPaletteVersion,
        'id': palette.id,
        'name': palette.name,
        'dark': _themeToJson(palette.dark),
        'light': _themeToJson(palette.light),
      };

  static String toJsonString(TerminalPalette palette) =>
      const JsonEncoder.withIndent('  ').convert(toJson(palette));

  /// Palettes stored in [SettingStore.termPaletteCustom].
  ///
  /// Invalid rows, ids that collide with [reservedIds] or an earlier row, and
  /// entries past [maxCount] are skipped so a bad or oversized backup entry
  /// cannot hide built-in palettes or grow unbounded.
  static List<TerminalPalette> decodeStored(
    List<Map<String, Object?>> raw, {
    Set<String> reservedIds = const {},
    int? maxCount,
  }) {
    final palettes = <TerminalPalette>[];
    final seen = {...reservedIds};
    for (final row in raw) {
      if (maxCount != null && palettes.length >= maxCount) break;
      try {
        final parsed = _parseServerBox(row);
        final palette = parsed.palette.copyWith(builtin: false);
        if (!seen.add(palette.id)) continue;
        palettes.add(palette);
      } on FormatException {
        continue;
      }
    }
    return palettes;
  }

  /// An id derived from [name] that is not in [taken].
  static String uniqueId(String name, Set<String> taken) {
    var base = name
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    if (base.isEmpty) base = 'palette';
    if (base.length > 48) base = base.substring(0, 48).replaceAll(RegExp(r'-+$'), '');
    if (!taken.contains(base)) return base;
    var n = 2;
    while (taken.contains('$base-$n')) {
      n++;
    }
    return '$base-$n';
  }

  static bool _looksLikeIterm(String source, String? fileName) {
    final lower = fileName?.toLowerCase() ?? '';
    if (lower.endsWith('.itermcolors')) {
      return true;
    }
    return source.contains('Ansi 0 Color') && source.contains('<dict>');
  }

  static TerminalPaletteParseResult _parseJsonObject(
    Map<String, Object?> map, {
    required String? fileName,
  }) {
    final format = map['format'];
    if (format == kTerminalPaletteFormat ||
        (map['dark'] is Map && map['light'] is Map)) {
      return _parseServerBox(map);
    }

    final schemesRaw = map['schemes'];
    if (schemesRaw is List) {
      final schemes = [
        for (final item in schemesRaw)
          if (item is Map) Map<String, Object?>.from(item),
      ];
      return _fromWindowsTerminalSchemes(
        schemes,
        fileName: fileName,
        fallbackName: _string(map['name']),
      );
    }

    if (_hasWindowsTerminalKeys(map)) {
      return _fromWindowsTerminalSchemes(
        [map],
        fileName: fileName,
      );
    }

    throw const FormatException(
      'Not a ServerBox terminal palette or Windows Terminal scheme.',
    );
  }

  static TerminalPaletteParseResult _parseServerBox(Map<String, Object?> map) {
    final version = map['version'];
    if (version is num && version.toInt() > kTerminalPaletteVersion) {
      throw FormatException(
        'This palette file uses version ${version.toInt()}, which this app '
        'does not read.',
      );
    }
    final name = _sanitizeName(_string(map['name']) ?? 'Imported');
    final darkMap = map['dark'];
    final lightMap = map['light'];
    if (darkMap is! Map || lightMap is! Map) {
      throw const FormatException(
        'A ServerBox palette must have dark and light color maps.',
      );
    }
    final dark = _themeFromMap(Map<String, Object?>.from(darkMap));
    final light = _themeFromMap(Map<String, Object?>.from(lightMap));
    return TerminalPaletteParseResult(
      palette: TerminalPalette(
        id: _sanitizeId(_string(map['id']), name),
        name: name,
        dark: dark,
        light: light,
      ),
    );
  }

  static TerminalPaletteParseResult _fromWindowsTerminalSchemes(
    List<Map<String, Object?>> schemes, {
    required String? fileName,
    String? fallbackName,
  }) {
    if (schemes.isEmpty) {
      throw const FormatException('No Windows Terminal schemes in this file.');
    }

    TerminalTheme? dark;
    TerminalTheme? light;
    String? darkName;
    String? lightName;
    for (final scheme in schemes) {
      if (!_hasWindowsTerminalKeys(scheme)) continue;
      final theme = _themeFromMap(scheme, windowsTerminal: true);
      final name = _string(scheme['name']);
      if (TerminalPaletteDefaults.isDarkBackground(theme.background)) {
        dark ??= theme;
        darkName ??= name;
      } else {
        light ??= theme;
        lightName ??= name;
      }
    }
    if (dark == null && light == null) {
      throw const FormatException(
        'No Windows Terminal schemes in this file could be read.',
      );
    }

    final filledOppositeHalf = dark == null || light == null;
    final filledHalfIsDark = dark != null;
    dark ??= TerminalThemes.dark;
    light ??= TerminalThemes.light;

    final name = _sanitizeName(
      darkName ??
          lightName ??
          fallbackName ??
          _nameFromFileName(fileName) ??
          'Imported',
    );
    return TerminalPaletteParseResult(
      palette: TerminalPalette(
        id: uniqueId(name, const {}),
        name: name,
        dark: dark,
        light: light,
      ),
      filledOppositeHalf: filledOppositeHalf,
      filledHalfIsDark: filledOppositeHalf ? filledHalfIsDark : null,
    );
  }

  static bool _hasWindowsTerminalKeys(Map<String, Object?> map) {
    bool has(String key) => map[key] is String;
    return (has('background') || has('foreground')) &&
        (has('black') || has('red') || has('blue'));
  }

  static const _ansiKeys = [
    'black',
    'red',
    'green',
    'yellow',
    'blue',
    'magenta',
    'cyan',
    'white',
    'brightBlack',
    'brightRed',
    'brightGreen',
    'brightYellow',
    'brightBlue',
    'brightMagenta',
    'brightCyan',
    'brightWhite',
  ];

  static const _wtAliases = {
    'magenta': 'purple',
    'brightMagenta': 'brightPurple',
  };

  static TerminalTheme _themeFromMap(
    Map<String, Object?> map, {
    bool windowsTerminal = false,
  }) {
    Color req(String key) {
      final alias = windowsTerminal ? _wtAliases[key] : null;
      final color = _parseColor(
        map[key] ?? (alias == null ? null : map[alias]),
      );
      if (color == null) {
        throw FormatException('Missing or invalid color "$key".');
      }
      return color;
    }

    return terminalThemeFromColors(
      foreground: req('foreground'),
      background: req('background'),
      ansi16: [for (final key in _ansiKeys) req(key)],
      cursor: windowsTerminal
          ? _parseColor(map['cursorColor']) ?? _parseColor(map['cursor'])
          : _parseColor(map['cursor']),
      selection: windowsTerminal
          ? _parseColor(map['selectionBackground']) ??
              _parseColor(map['selection'])
          : _parseColor(map['selection']),
      selectionCursor:
          windowsTerminal ? null : _parseColor(map['selectionCursor']),
    );
  }

  static TerminalPaletteParseResult _parseIterm(
    String source, {
    required String? fileName,
  }) {
    Color req(String key) {
      final color = _itermColor(source, key);
      if (color == null) {
        throw FormatException('Missing iTerm2 color "$key".');
      }
      return color;
    }

    final theme = terminalThemeFromColors(
      foreground: req('Foreground Color'),
      background: req('Background Color'),
      ansi16: [for (var i = 0; i < 16; i++) req('Ansi $i Color')],
      cursor: _itermColor(source, 'Cursor Color'),
      selection: _itermColor(source, 'Selection Color') ??
          _itermColor(source, 'Selection Background Color'),
    );

    final isDark = TerminalPaletteDefaults.isDarkBackground(theme.background);
    final name = _sanitizeName(
      _itermName(source) ?? _nameFromFileName(fileName) ?? 'Imported',
    );
    return TerminalPaletteParseResult(
      palette: TerminalPalette(
        id: uniqueId(name, const {}),
        name: name,
        dark: isDark ? theme : TerminalThemes.dark,
        light: isDark ? TerminalThemes.light : theme,
      ),
      filledOppositeHalf: true,
      filledHalfIsDark: isDark,
    );
  }

  static String? _itermName(String source) {
    final match = RegExp(
      r'<key>name</key>\s*<string>([^<]+)</string>',
      caseSensitive: false,
    ).firstMatch(source);
    final name = match?.group(1)?.trim();
    if (name == null || name.isEmpty) return null;
    return name;
  }

  static Color? _itermColor(String source, String key) {
    final escaped = RegExp.escape(key);
    final match = RegExp(
      '<key>$escaped</key>\\s*<dict>(.*?)</dict>',
      dotAll: true,
    ).firstMatch(source);
    if (match == null) return null;
    final body = match.group(1)!;
    double? comp(String name) {
      final m = RegExp(
        '<key>$name Component</key>\\s*<(?:real|integer|int)>([^<]+)</(?:real|integer|int)>',
        caseSensitive: false,
      ).firstMatch(body);
      if (m == null) return null;
      return double.tryParse(m.group(1)!.trim());
    }

    final r = comp('Red');
    final g = comp('Green');
    final b = comp('Blue');
    if (r == null || g == null || b == null) return null;
    final a = comp('Alpha') ?? 1.0;
    int ch(double v) {
      // iTerm uses 0–1; a few files use 0–255.
      final n = v > 1.0 ? v / 255.0 : v;
      return (n.clamp(0.0, 1.0) * 255).round();
    }

    return Color.fromARGB(ch(a), ch(r), ch(g), ch(b));
  }

  static Map<String, String> _themeToJson(TerminalTheme theme) {
    final ansi = terminalAnsi16(theme);
    return {
      'foreground': _colorToHex(theme.foreground),
      'background': _colorToHex(theme.background),
      'cursor': _colorToHex(theme.cursor),
      'selection': _colorToHex(theme.selection),
      for (var i = 0; i < _ansiKeys.length; i++)
        _ansiKeys[i]: _colorToHex(ansi[i]),
    };
  }

  static String? _string(Object? raw) {
    if (raw is String && raw.trim().isNotEmpty) return raw.trim();
    return null;
  }

  static String _sanitizeId(String? raw, String fallbackName) {
    if (raw != null && RegExp(r'^[a-z0-9][a-z0-9_-]{0,63}$').hasMatch(raw)) {
      return raw;
    }
    return uniqueId(raw ?? fallbackName, const {});
  }

  static String _sanitizeName(String raw) {
    final cleaned = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (cleaned.isEmpty) return 'Imported';
    return cleaned.length <= maxNameLength
        ? cleaned
        : cleaned.substring(0, maxNameLength).trimRight();
  }

  static String? _nameFromFileName(String? fileName) {
    if (fileName == null || fileName.isEmpty) return null;
    final slash = fileName.replaceAll('\\', '/').split('/').last;
    final dot = slash.lastIndexOf('.');
    final base = dot > 0 ? slash.substring(0, dot) : slash;
    return base.trim().isEmpty ? null : base.trim();
  }
}

/// `#RGB`, `#RRGGBB`, or `#AARRGGBB`, with or without the leading `#`.
Color? _parseColor(Object? raw) {
  if (raw is! String) return null;
  var hex = raw.trim();
  if (hex.startsWith('#')) hex = hex.substring(1);
  if (hex.startsWith('0x') || hex.startsWith('0X')) hex = hex.substring(2);
  if (!RegExp(r'^[0-9a-fA-F]+$').hasMatch(hex)) return null;
  if (hex.length == 3) {
    hex = '${hex[0]}${hex[0]}${hex[1]}${hex[1]}${hex[2]}${hex[2]}';
  }
  int argb;
  if (hex.length == 6) {
    argb = int.parse(hex, radix: 16) | 0xFF000000;
  } else if (hex.length == 8) {
    argb = int.parse(hex, radix: 16);
  } else {
    return null;
  }
  return Color(argb);
}

String _colorToHex(Color color) {
  final argb = color.toARGB32();
  final a = (argb >> 24) & 0xFF;
  final rgb = argb & 0xFFFFFF;
  String hex(int v, int width) => v.toRadixString(16).padLeft(width, '0');
  if (a == 0xFF) return '#${hex(rgb, 6)}';
  return '#${hex(argb, 8)}';
}
