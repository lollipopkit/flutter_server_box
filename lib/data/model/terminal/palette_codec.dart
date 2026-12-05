import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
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

typedef _ItermRawColor = ({double r, double g, double b, double? a});

/// Import and export of terminal palettes.
///
/// The native export format is a versioned JSON object identified by
/// [kTerminalPaletteFormat]. Import also accepts a Windows Terminal color
/// scheme (a scheme object or a `schemes` array, optionally paired by
/// `profiles`) and an XML iTerm2 `.itermcolors` plist. A single-scheme file
/// becomes one half of a palette; the other half is the corresponding
/// ServerBox default.
abstract final class TerminalPaletteCodec {
  /// Maximum display name length stored for an imported palette.
  static const maxNameLength = 64;

  static final _validIdPattern = RegExp(r'^[a-z0-9][a-z0-9_-]{0,63}$');

  /// Whether [id] is a safe, stored-format palette identifier.
  static bool isValidId(String id) => _validIdPattern.hasMatch(id);

  /// Parse raw file [bytes] as a ServerBox, Windows Terminal, or iTerm2
  /// palette, rejecting binary plists and non-UTF-8 files with a readable
  /// [FormatException].
  static TerminalPaletteParseResult parseBytes(
    List<int> bytes, {
    String? fileName,
  }) => parseCandidatesBytes(bytes, fileName: fileName).first;

  /// Like [parseBytes], but returns all selectable candidates when a Windows
  /// Terminal file contains multiple unpaired schemes.
  static List<TerminalPaletteParseResult> parseCandidatesBytes(
    List<int> bytes, {
    String? fileName,
  }) {
    if (_looksLikeBinaryPlist(bytes)) {
      throw FormatException(l10n.termPaletteBinaryUnsupported);
    }
    final String source;
    try {
      source = utf8.decode(bytes);
    } on FormatException {
      throw FormatException(l10n.termPaletteBinaryUnsupported);
    }
    return parseCandidates(source, fileName: fileName);
  }

  /// Parse [source] as a ServerBox, Windows Terminal, or iTerm2 palette.
  ///
  /// [fileName] is used as a fallback display name and to prefer iTerm2
  /// parsing for `.itermcolors` files.
  static TerminalPaletteParseResult parse(
    String source, {
    String? fileName,
  }) => parseCandidates(source, fileName: fileName).first;

  /// Like [parse], but returns every valid single-scheme candidate when a
  /// Windows Terminal file lists multiple schemes without a profile pairing.
  static List<TerminalPaletteParseResult> parseCandidates(
    String source, {
    String? fileName,
  }) {
    final trimmed = source.trim();
    if (trimmed.isEmpty) {
      throw FormatException(l10n.termPaletteEmptyFile);
    }
    if (trimmed.startsWith('bplist')) {
      throw FormatException(l10n.termPaletteBinaryUnsupported);
    }

    if (_looksLikeIterm(trimmed, fileName)) {
      return [_parseIterm(trimmed, fileName: fileName)];
    }

    if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
      final Object? decoded;
      try {
        decoded = jsonDecode(trimmed);
      } on FormatException {
        throw FormatException(l10n.termPaletteUnsupportedFormat);
      }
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

    throw FormatException(l10n.termPaletteUnsupportedFormat);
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
    var base = _slugify(name);
    if (base.isEmpty) base = 'palette';
    if (!taken.contains(base)) return base;
    var n = 2;
    while (taken.contains('$base-$n')) {
      n++;
    }
    return '$base-$n';
  }

  static String _slugify(String raw) {
    var base = raw
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    if (base.length > 48) {
      base = base.substring(0, 48).replaceAll(RegExp(r'-+$'), '');
    }
    return base;
  }

  static bool _looksLikeBinaryPlist(List<int> bytes) {
    const magic = [0x62, 0x70, 0x6C, 0x69, 0x73, 0x74]; // "bplist"
    if (bytes.length < magic.length) return false;
    for (var i = 0; i < magic.length; i++) {
      if (bytes[i] != magic[i]) return false;
    }
    return true;
  }

  static bool _looksLikeIterm(String source, String? fileName) {
    final lower = fileName?.toLowerCase() ?? '';
    if (lower.endsWith('.itermcolors')) {
      return true;
    }
    return source.contains('Ansi 0 Color') && source.contains('<dict>');
  }

  static List<TerminalPaletteParseResult> _parseJsonObject(
    Map<String, Object?> map, {
    required String? fileName,
  }) {
    if (map['format'] == kTerminalPaletteFormat) {
      return [_parseServerBox(map)];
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
        profiles: map['profiles'],
      );
    }

    if (_hasWindowsTerminalKeys(map)) {
      return _fromWindowsTerminalSchemes(
        [map],
        fileName: fileName,
      );
    }

    throw FormatException(l10n.termPaletteUnsupportedFormat);
  }

  static TerminalPaletteParseResult _parseServerBox(Map<String, Object?> map) {
    if (map['format'] != kTerminalPaletteFormat) {
      throw FormatException(l10n.termPaletteUnsupportedFormat);
    }
    final version = map['version'];
    if (version is! num ||
        !version.isFinite ||
        version != version.truncateToDouble() ||
        version.toInt() != kTerminalPaletteVersion) {
      throw FormatException(
        l10n.termPaletteUnsupportedVersion('${version ?? 'missing'}'),
      );
    }
    final name = _sanitizeName(_string(map['name']) ?? 'Imported');
    final darkMap = map['dark'];
    final lightMap = map['light'];
    if (darkMap is! Map || lightMap is! Map) {
      throw FormatException(l10n.termPaletteMissingLightDark);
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

  static List<TerminalPaletteParseResult> _fromWindowsTerminalSchemes(
    List<Map<String, Object?>> schemes, {
    required String? fileName,
    String? fallbackName,
    Object? profiles,
  }) {
    final validSchemes = [
      for (final scheme in schemes)
        if (_hasWindowsTerminalKeys(scheme)) scheme,
    ];
    if (validSchemes.isEmpty) {
      throw FormatException(l10n.termPaletteNoWtSchemes);
    }

    Map<String, Object?>? findByName(String target) {
      for (final scheme in validSchemes) {
        if (_string(scheme['name']) == target) return scheme;
      }
      final lower = target.toLowerCase();
      for (final scheme in validSchemes) {
        if (_string(scheme['name'])?.toLowerCase() == lower) return scheme;
      }
      return null;
    }

    TerminalPaletteParseResult singleResult(Map<String, Object?> scheme) {
      final theme = _themeFromMap(scheme, windowsTerminal: true);
      final isDark = TerminalPaletteDefaults.isDarkBackground(theme.background);
      final name = _sanitizeName(
        _string(scheme['name']) ??
            fallbackName ??
            _nameFromFileName(fileName) ??
            'Imported',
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

    final profileList = _extractWindowsTerminalProfiles(profiles);
    // Prefer an explicit `{dark, light}` profile pairing when both referenced
    // schemes exist in this file.
    for (final profile in profileList) {
      final cs = profile['colorScheme'];
      if (cs is! Map) continue;
      final darkRef = _string(cs['dark']);
      final lightRef = _string(cs['light']);
      final darkScheme = darkRef == null ? null : findByName(darkRef);
      final lightScheme = lightRef == null ? null : findByName(lightRef);
      if (darkScheme != null && lightScheme != null) {
        if (identical(darkScheme, lightScheme)) {
          return [singleResult(darkScheme)];
        }
        final darkTheme = _themeFromMap(darkScheme, windowsTerminal: true);
        final lightTheme = _themeFromMap(lightScheme, windowsTerminal: true);
        final name = _sanitizeName(
          _string(darkScheme['name']) ??
              _string(lightScheme['name']) ??
              fallbackName ??
              _nameFromFileName(fileName) ??
              'Imported',
        );
        return [
          TerminalPaletteParseResult(
            palette: TerminalPalette(
              id: uniqueId(name, const {}),
              name: name,
              dark: darkTheme,
              light: lightTheme,
            ),
          ),
        ];
      }
    }

    // Fall back to a single scheme explicitly named by a profile (either as a
    // string or one half of a `{dark, light}` map whose other half is built-in
    // to Windows Terminal).
    for (final profile in profileList) {
      final cs = profile['colorScheme'];
      if (cs is String) {
        final matched = findByName(cs.trim());
        if (matched != null) return [singleResult(matched)];
      } else if (cs is Map) {
        for (final key in const ['dark', 'light']) {
          final ref = _string(cs[key]);
          if (ref == null) continue;
          final matched = findByName(ref);
          if (matched != null) return [singleResult(matched)];
        }
      }
    }

    // Without profile pairing, do not guess a dark/light pair from unrelated
    // schemes: return each scheme as its own single-scheme candidate so callers
    // either import one scheme or let the user pick.
    return [for (final scheme in validSchemes) singleResult(scheme)];
  }

  static List<Map<String, Object?>> _extractWindowsTerminalProfiles(
    Object? profiles,
  ) {
    final result = <Map<String, Object?>>[];
    if (profiles is Map) {
      final defaults = profiles['defaults'];
      if (defaults is Map) {
        result.add(Map<String, Object?>.from(defaults));
      }
      final list = profiles['list'];
      if (list is List) {
        for (final item in list) {
          if (item is Map) result.add(Map<String, Object?>.from(item));
        }
      }
    } else if (profiles is List) {
      for (final item in profiles) {
        if (item is Map) result.add(Map<String, Object?>.from(item));
      }
    }
    return result;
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
    Color? parse(Object? raw) => _parseColor(raw, rgba: windowsTerminal);

    Color req(String key) {
      final alias = windowsTerminal ? _wtAliases[key] : null;
      final color = parse(
        map[key] ?? (alias == null ? null : map[alias]),
      );
      if (color == null) {
        throw FormatException(l10n.termPaletteInvalidColor(key));
      }
      return color;
    }

    return terminalThemeFromColors(
      foreground: req('foreground'),
      background: req('background'),
      ansi16: [for (final key in _ansiKeys) req(key)],
      cursor: windowsTerminal
          ? parse(map['cursorColor']) ?? parse(map['cursor'])
          : parse(map['cursor']),
      selection: windowsTerminal
          ? parse(map['selectionBackground']) ?? parse(map['selection'])
          : parse(map['selection']),
    );
  }

  static TerminalPaletteParseResult _parseIterm(
    String source, {
    required String? fileName,
  }) {
    _ItermRawColor reqRaw(String key) {
      final raw = _itermRawColor(source, key);
      if (raw == null) {
        throw FormatException(l10n.termPaletteInvalidColor(key));
      }
      return raw;
    }

    final fgRaw = reqRaw('Foreground Color');
    final bgRaw = reqRaw('Background Color');
    final ansiRaw = [for (var i = 0; i < 16; i++) reqRaw('Ansi $i Color')];
    final cursorRaw = _itermRawColor(source, 'Cursor Color');
    final selectionRaw =
        _itermRawColor(source, 'Selection Color') ??
        _itermRawColor(source, 'Selection Background Color');

    final allRaw = [
      fgRaw,
      bgRaw,
      ...ansiRaw,
      ?cursorRaw,
      ?selectionRaw,
    ];
    // Decide 0–1 vs 0–255 once for the entire file so slightly extended-range
    // normalized components (e.g. 1.0000001) clamp to 1.0 instead of being
    // divided by 255 into near-black.
    final is255Scale = allRaw.any((c) => c.r > 2.0 || c.g > 2.0 || c.b > 2.0);

    Color resolve(_ItermRawColor c) {
      int ch(double v, {required bool scale255}) {
        final n = scale255 ? v / 255.0 : v;
        return (n.clamp(0.0, 1.0) * 255).round();
      }

      final alpha = c.a;
      final aByte = alpha == null
          ? 255
          : ch(alpha, scale255: is255Scale && alpha > 1.0);
      return Color.fromARGB(
        aByte,
        ch(c.r, scale255: is255Scale),
        ch(c.g, scale255: is255Scale),
        ch(c.b, scale255: is255Scale),
      );
    }

    final theme = terminalThemeFromColors(
      foreground: resolve(fgRaw),
      background: resolve(bgRaw),
      ansi16: [for (final raw in ansiRaw) resolve(raw)],
      cursor: cursorRaw == null ? null : resolve(cursorRaw),
      selection: selectionRaw == null ? null : resolve(selectionRaw),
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
    final raw = match?.group(1);
    if (raw == null) return null;
    final name = _unescapeXml(raw).trim();
    if (name.isEmpty) return null;
    return name;
  }

  static _ItermRawColor? _itermRawColor(String source, String key) {
    final escaped = RegExp.escape(key);
    final match = RegExp(
      '<key>$escaped</key>\\s*<dict>(.*?)</dict>',
      dotAll: true,
    ).firstMatch(source);
    if (match == null) return null;
    final body = match.group(1)!;

    final csMatch = RegExp(
      r'<key>Color Space</key>\s*<string>([^<]*)</string>',
      caseSensitive: false,
    ).firstMatch(body);
    if (csMatch != null) {
      final space = _unescapeXml(csMatch.group(1)!).trim();
      final lower = space.toLowerCase();
      if (lower.isNotEmpty && lower != 'srgb' && lower != 'calibrated') {
        throw FormatException(l10n.termPaletteUnsupportedColorSpace(space));
      }
    }

    double? comp(String name) {
      final m = RegExp(
        '<key>$name Component</key>\\s*<(?:real|integer|int)>([^<]+)</(?:real|integer|int)>',
        caseSensitive: false,
      ).firstMatch(body);
      if (m == null) return null;
      final value = double.tryParse(m.group(1)!.trim());
      if (value == null || !value.isFinite) {
        throw FormatException(l10n.termPaletteInvalidColor(key));
      }
      return value;
    }

    final r = comp('Red');
    final g = comp('Green');
    final b = comp('Blue');
    if (r == null || g == null || b == null) {
      throw FormatException(l10n.termPaletteInvalidColor(key));
    }
    final a = comp('Alpha');
    return (r: r, g: g, b: b, a: a);
  }

  static String _unescapeXml(String input) {
    return input.replaceAllMapped(
      RegExp(r'&(?:#(\d+)|#[xX]([0-9a-fA-F]+)|(amp|lt|gt|quot|apos));'),
      (m) {
        final dec = m.group(1);
        if (dec != null) {
          final code = int.tryParse(dec);
          if (code != null && _isValidXmlCodePoint(code)) {
            return String.fromCharCode(code);
          }
          return m.group(0)!;
        }
        final hex = m.group(2);
        if (hex != null) {
          final code = int.tryParse(hex, radix: 16);
          if (code != null && _isValidXmlCodePoint(code)) {
            return String.fromCharCode(code);
          }
          return m.group(0)!;
        }
        return switch (m.group(3)) {
          'amp' => '&',
          'lt' => '<',
          'gt' => '>',
          'quot' => '"',
          'apos' => "'",
          _ => m.group(0)!,
        };
      },
    );
  }

  static bool _isValidXmlCodePoint(int code) =>
      code > 0 && code <= 0x10FFFF && (code < 0xD800 || code > 0xDFFF);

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
    if (raw != null && isValidId(raw)) {
      return raw;
    }
    if (raw != null) {
      final slug = _slugify(raw);
      if (slug.isNotEmpty) return slug;
    }
    return uniqueId(fallbackName, const {});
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

/// `#RGB`, `#RRGGBB`, or 8-digit hex (`#AARRGGBB` by default, or `#RRGGBBAA`
/// when [rgba] is true for Windows Terminal schemes).
Color? _parseColor(Object? raw, {bool rgba = false}) {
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
    final value = int.parse(hex, radix: 16);
    argb = rgba
        ? ((value & 0xFF) << 24) | ((value >> 8) & 0xFFFFFF)
        : value;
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
