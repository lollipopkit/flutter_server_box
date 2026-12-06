import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/terminal/palette.dart';
import 'package:server_box/data/res/terminal.dart';
import 'package:xml/xml.dart';
import 'package:xterm_plus/ui.dart' hide TerminalThemes;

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

    if (trimmed.startsWith('{') ||
        trimmed.startsWith('[') ||
        trimmed.startsWith('//') ||
        trimmed.startsWith('/*')) {
      Object? decoded;
      var usedJsonc = false;
      try {
        decoded = jsonDecode(trimmed);
      } on FormatException {
        try {
          decoded = jsonDecode(_stripJsonc(trimmed));
          usedJsonc = true;
        } on FormatException {
          throw FormatException(l10n.termPaletteUnsupportedFormat);
        }
      }
      if (decoded is Map) {
        final map = Map<String, Object?>.from(decoded);
        if (usedJsonc && map['format'] == kTerminalPaletteFormat) {
          throw FormatException(l10n.termPaletteUnsupportedFormat);
        }
        return _parseJsonObject(
          map,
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
    if (source.startsWith('{') || source.startsWith('[')) {
      return false;
    }
    final lower = fileName?.toLowerCase() ?? '';
    if (lower.endsWith('.itermcolors')) {
      return true;
    }
    return source.startsWith('<') &&
        source.contains('Ansi 0 Color') &&
        source.contains('<dict>');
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

    final parsedSchemes = <({Map<String, Object?> raw, TerminalPaletteParseResult result})>[];
    FormatException? firstError;
    for (final scheme in validSchemes) {
      try {
        parsedSchemes.add((raw: scheme, result: singleResult(scheme)));
      } on FormatException catch (e) {
        firstError ??= e;
      }
    }
    if (parsedSchemes.isEmpty) {
      if (validSchemes.length == 1 && firstError != null) {
        throw firstError;
      }
      throw FormatException(l10n.termPaletteNoWtSchemes);
    }

    ({Map<String, Object?> raw, TerminalPaletteParseResult result})? findParsedByName(
      String target,
    ) {
      for (final entry in parsedSchemes) {
        if (_string(entry.raw['name']) == target) return entry;
      }
      final lower = target.toLowerCase();
      for (final entry in parsedSchemes) {
        if (_string(entry.raw['name'])?.toLowerCase() == lower) return entry;
      }
      return null;
    }

    final profileList = _extractWindowsTerminalProfiles(profiles);
    // Prefer an explicit `{dark, light}` profile pairing when both referenced
    // schemes exist in this file.
    for (final profile in profileList) {
      final cs = profile['colorScheme'];
      if (cs is! Map) continue;
      final darkRef = _string(cs['dark']);
      final lightRef = _string(cs['light']);
      final darkEntry = darkRef == null ? null : findParsedByName(darkRef);
      final lightEntry = lightRef == null ? null : findParsedByName(lightRef);
      if (darkEntry != null && lightEntry != null) {
        final darkTheme = _themeFromMap(darkEntry.raw, windowsTerminal: true);
        final lightTheme = identical(darkEntry.raw, lightEntry.raw)
            ? darkTheme
            : _themeFromMap(lightEntry.raw, windowsTerminal: true);
        final name = _sanitizeName(
          _string(darkEntry.raw['name']) ??
              _string(lightEntry.raw['name']) ??
              fallbackName ??
              _nameFromFileName(fileName) ??
              'Imported',
        );
        final paired = TerminalPaletteParseResult(
          palette: TerminalPalette(
            id: uniqueId(name, const {}),
            name: name,
            dark: darkTheme,
            light: lightTheme,
          ),
        );
        return [paired];
      }
    }

    // If a profile explicitly names a single scheme present in this file,
    // promote it first so `parse()` selects it by default while keeping every
    // other valid scheme selectable in `parseCandidates()`.
    ({Map<String, Object?> raw, TerminalPaletteParseResult result})? preferred;
    for (final profile in profileList) {
      final cs = profile['colorScheme'];
      if (cs is String) {
        preferred = findParsedByName(cs.trim());
        if (preferred != null) break;
      } else if (cs is Map) {
        for (final key in const ['dark', 'light']) {
          final ref = _string(cs[key]);
          if (ref == null) continue;
          preferred = findParsedByName(ref);
          if (preferred != null) break;
        }
        if (preferred != null) break;
      }
    }

    if (preferred != null) {
      return [
        preferred.result,
        for (final entry in parsedSchemes)
          if (!identical(entry.raw, preferred.raw)) entry.result,
      ];
    }

    // Without profile pairing, do not guess a dark/light pair from unrelated
    // schemes: return each valid scheme as its own single-scheme candidate so
    // callers either import one scheme or let the user pick.
    return [for (final entry in parsedSchemes) entry.result];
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

    Color? opt(String key, [String? fallbackKey]) {
      final hasPrimary = map.containsKey(key) && map[key] != null;
      final hasFallback =
          fallbackKey != null &&
          map.containsKey(fallbackKey) &&
          map[fallbackKey] != null;
      if (!hasPrimary && !hasFallback) return null;
      final usedKey = hasPrimary ? key : fallbackKey!;
      final color = parse(map[usedKey]);
      if (color == null) {
        throw FormatException(l10n.termPaletteInvalidColor(usedKey));
      }
      return color;
    }

    return terminalThemeFromColors(
      foreground: req('foreground'),
      background: req('background'),
      ansi16: [for (final key in _ansiKeys) req(key)],
      cursor: windowsTerminal
          ? opt('cursorColor', 'cursor')
          : opt('cursor'),
      selection: windowsTerminal
          ? opt('selectionBackground', 'selection')
          : opt('selection'),
    );
  }

  static TerminalPaletteParseResult _parseIterm(
    String source, {
    required String? fileName,
  }) {
    final XmlDocument doc;
    try {
      doc = XmlDocument.parse(source);
    } on XmlException {
      throw FormatException(l10n.termPaletteUnsupportedFormat);
    }

    final root = doc.rootElement;
    final XmlElement? topDict = root.name.local == 'dict'
        ? root
        : root.childElements.where((e) => e.name.local == 'dict').firstOrNull;
    if (topDict == null) {
      throw FormatException(l10n.termPaletteUnsupportedFormat);
    }

    final entries = _plistDictEntries(topDict);

    _ItermRawColor reqRaw(String key) {
      final raw = _itermRawColor(entries[key], key);
      if (raw == null) {
        throw FormatException(l10n.termPaletteInvalidColor(key));
      }
      return raw;
    }

    final fgRaw = reqRaw('Foreground Color');
    final bgRaw = reqRaw('Background Color');
    final ansiRaw = [for (var i = 0; i < 16; i++) reqRaw('Ansi $i Color')];
    final cursorRaw = _itermRawColor(entries['Cursor Color'], 'Cursor Color');
    final selectionKey = entries.containsKey('Selection Color')
        ? 'Selection Color'
        : 'Selection Background Color';
    final selectionRaw = _itermRawColor(entries[selectionKey], selectionKey);

    final allRaw = [
      (key: 'Foreground Color', color: fgRaw),
      (key: 'Background Color', color: bgRaw),
      for (var i = 0; i < ansiRaw.length; i++)
        (key: 'Ansi $i Color', color: ansiRaw[i]),
      if (cursorRaw != null) (key: 'Cursor Color', color: cursorRaw),
      if (selectionRaw != null) (key: selectionKey, color: selectionRaw),
    ];
    // Decide 0–1 vs 0–255 once for the entire file so slightly extended-range
    // normalized components (e.g. 1.0000001) clamp to 1.0 instead of being
    // divided by 255 into near-black, while rejecting negative or >255 values.
    final is255Scale = allRaw.any(
      (e) => e.color.r > 2.0 || e.color.g > 2.0 || e.color.b > 2.0,
    );
    final maxRgb = is255Scale ? 255.0 : 1.05;
    final maxAlpha = is255Scale ? 255.0 : 1.05;
    for (final entry in allRaw) {
      final c = entry.color;
      final a = c.a;
      if (c.r < -0.01 ||
          c.g < -0.01 ||
          c.b < -0.01 ||
          c.r > maxRgb ||
          c.g > maxRgb ||
          c.b > maxRgb ||
          (a != null && (a < -0.01 || a > maxAlpha))) {
        throw FormatException(l10n.termPaletteInvalidColor(entry.key));
      }
    }

    Color resolve(_ItermRawColor c) {
      int ch(double v, {required bool scale255}) {
        final n = scale255 ? v / 255.0 : v;
        return (n.clamp(0.0, 1.0) * 255).round();
      }

      final alpha = c.a;
      final aByte = alpha == null
          ? 255
          : ch(alpha, scale255: is255Scale && alpha > 1.05);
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
      _itermName(entries) ?? _nameFromFileName(fileName) ?? 'Imported',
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

  static Map<String, XmlElement> _plistDictEntries(XmlElement dict) {
    final result = <String, XmlElement>{};
    String? pendingKey;
    for (final child in dict.childElements) {
      if (child.name.local == 'key') {
        pendingKey = child.innerText;
      } else if (pendingKey != null) {
        result[pendingKey] = child;
        pendingKey = null;
      }
    }
    return result;
  }

  static String? _itermName(Map<String, XmlElement> entries) {
    for (final entry in entries.entries) {
      if (entry.key.toLowerCase() == 'name' &&
          entry.value.name.local == 'string') {
        final name = entry.value.innerText.trim();
        if (name.isNotEmpty) return name;
      }
    }
    return null;
  }

  static _ItermRawColor? _itermRawColor(XmlElement? element, String key) {
    if (element == null) return null;
    if (element.name.local != 'dict') {
      throw FormatException(l10n.termPaletteInvalidColor(key));
    }

    final fields = _plistDictEntries(element);
    XmlElement? fieldIgnoreCase(String target) {
      final lower = target.toLowerCase();
      for (final entry in fields.entries) {
        if (entry.key.toLowerCase() == lower) return entry.value;
      }
      return null;
    }

    final csEl = fieldIgnoreCase('Color Space');
    if (csEl != null && csEl.name.local == 'string') {
      final space = csEl.innerText.trim();
      final lower = space.toLowerCase();
      if (lower.isNotEmpty && lower != 'srgb' && lower != 'calibrated') {
        throw FormatException(l10n.termPaletteUnsupportedColorSpace(space));
      }
    }

    double? comp(String name) {
      final el = fieldIgnoreCase('$name Component');
      if (el == null) return null;
      final tag = el.name.local.toLowerCase();
      if (tag != 'real' && tag != 'integer' && tag != 'int') {
        throw FormatException(l10n.termPaletteInvalidColor(key));
      }
      final value = double.tryParse(el.innerText.trim());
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
    final cleaned = _truncateName(raw.replaceAll(RegExp(r'\s+'), ' ').trim());
    return cleaned.isEmpty ? 'Imported' : cleaned;
  }

  /// JSON Schema's maxLength counts code points; cut at a grapheme boundary.
  static String _truncateName(String name) {
    if (name.runes.length <= maxNameLength) return name;
    final out = StringBuffer();
    var runes = 0;
    for (final char in name.characters) {
      runes += char.runes.length;
      if (runes > maxNameLength) break;
      out.write(char);
    }
    return out.toString().trimRight();
  }

  static String? _nameFromFileName(String? fileName) {
    if (fileName == null || fileName.isEmpty) return null;
    final slash = fileName.replaceAll('\\', '/').split('/').last;
    final dot = slash.lastIndexOf('.');
    final base = dot > 0 ? slash.substring(0, dot) : slash;
    return base.trim().isEmpty ? null : base.trim();
  }
}

/// Strips `//` line comments, `/* ... */` block comments, and trailing commas
/// outside JSON string literals for Windows Terminal `settings.json` (JSONC).
String _stripJsonc(String input) {
  final out = StringBuffer();
  var inString = false;
  var escaped = false;
  var i = 0;
  final n = input.length;
  while (i < n) {
    final c = input[i];
    if (inString) {
      out.write(c);
      if (escaped) {
        escaped = false;
      } else if (c == r'\') {
        escaped = true;
      } else if (c == '"') {
        inString = false;
      }
      i++;
      continue;
    }
    if (c == '"') {
      inString = true;
      out.write(c);
      i++;
      continue;
    }
    if (c == '/' && i + 1 < n) {
      final next = input[i + 1];
      if (next == '/') {
        i += 2;
        while (i < n && input[i] != '\n') {
          i++;
        }
        continue;
      }
      if (next == '*') {
        i += 2;
        while (i + 1 < n && !(input[i] == '*' && input[i + 1] == '/')) {
          i++;
        }
        i = i + 1 < n ? i + 2 : n;
        continue;
      }
    }
    out.write(c);
    i++;
  }
  // Remove trailing commas before `}` or `]` outside string literals.
  final noComments = out.toString();
  final clean = StringBuffer();
  inString = false;
  escaped = false;
  for (var j = 0; j < noComments.length; j++) {
    final c = noComments[j];
    if (inString) {
      clean.write(c);
      if (escaped) {
        escaped = false;
      } else if (c == r'\') {
        escaped = true;
      } else if (c == '"') {
        inString = false;
      }
      continue;
    }
    if (c == '"') {
      inString = true;
      clean.write(c);
      continue;
    }
    if (c == ',') {
      var k = j + 1;
      while (k < noComments.length &&
          (noComments[k] == ' ' ||
              noComments[k] == '\t' ||
              noComments[k] == '\r' ||
              noComments[k] == '\n')) {
        k++;
      }
      if (k < noComments.length &&
          (noComments[k] == '}' || noComments[k] == ']')) {
        continue;
      }
    }
    clean.write(c);
  }
  return clean.toString();
}

/// `#RGB`, `#RRGGBB`, or 8-digit hex (`#AARRGGBB` by default, or `#RRGGBBAA`
/// when [rgba] is true for Windows Terminal schemes).
Color? _parseColor(Object? raw, {bool rgba = false}) {
  if (raw is! String) return null;
  var hex = raw.trim();
  if (hex.startsWith('#')) hex = hex.substring(1);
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
