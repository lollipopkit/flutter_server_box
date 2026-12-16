/// Formatting and variable extraction for the unified terminal AppBar title.
///
/// Supports user-configurable templates (defaulting to `{dir} · {bin}`),
/// collapsing separators around empty variables and falling back to the raw
/// OSC 0/2 title or server name so the header is never blank.
abstract final class TerminalTitleFormat {
  static const defaultTemplate = '{dir} · {bin}';

  static const presets = <String>[
    '{dir} · {bin}',
    '{bin} — {dir}',
    '{server} · {dir} · {bin}',
    '{title}',
    '{server}',
  ];

  static const fieldKeys = <String>[
    'dir',
    'bin',
    'full_dir',
    'title',
    'server',
    'proto',
  ];

  static const separators = <String>[' · ', ' — ', ' | ', ' / ', ' '];

  static final _sepRe = RegExp(r'(\s+[·—\-|/]\s+|\s+)');
  static final _varRe = RegExp(r'\{([a-z_]+)\}');
  static final _singleVarRe = RegExp(r'^\{([a-z_]+)\}$');
  static final _cmdTokenRe = RegExp(r'^[A-Za-z0-9_.+-]{1,64}$');
  static final _unsafeCharsRe = RegExp(
    r'[\x00-\x1F\x7F-\x9F\u200B-\u200F\u202A-\u202E\u2066-\u2069\uFEFF]',
  );
  static final _whitespaceRe = RegExp(r'\s+');

  /// Strips control characters, Unicode Bidi overrides, and zero-width
  /// characters from untrusted terminal metadata, collapsing whitespace and
  /// capping length before running regexes so oversized OSC payloads stay O(1).
  static String sanitizeText(String? raw, {int maxLength = 256}) {
    if (raw == null || raw.isEmpty) return '';
    final bounded = raw.length > maxLength * 2
        ? raw.substring(0, maxLength * 2)
        : raw;
    final cleaned = bounded
        .replaceAll(_unsafeCharsRe, ' ')
        .replaceAll(_whitespaceRe, ' ')
        .trim();
    if (cleaned.length <= maxLength) return cleaned;
    return cleaned.substring(0, maxLength).trimRight();
  }

  /// Strips control characters and Unicode Bidi overrides from untrusted
  /// directory paths while preserving valid path characters and capping length.
  static String sanitizePath(String? raw, {int maxLength = 512}) {
    if (raw == null || raw.isEmpty) return '';
    final bounded = raw.length > maxLength * 2
        ? raw.substring(0, maxLength * 2)
        : raw;
    final cleaned = bounded.replaceAll(_unsafeCharsRe, '').trim();
    if (cleaned.length <= maxLength) return cleaned;
    return cleaned.substring(0, maxLength);
  }

  /// Parses [template] into visual builder `(tokens, separator)` when it is a
  /// sequence of known `{field}` variables joined by one of [separators], or
  /// returns `null` for freeform templates containing custom text/punctuation.
  static ({List<String> tokens, String separator})? tryParseVisual(
    String template,
  ) {
    final trimmed = template.trim();
    if (trimmed.isEmpty) {
      return (tokens: const [], separator: separators.first);
    }
    final single = _singleVarRe.firstMatch(trimmed);
    if (single != null && fieldKeys.contains(single.group(1))) {
      return (tokens: [single.group(1)!], separator: separators.first);
    }
    for (final sep in separators) {
      if (!trimmed.contains(sep)) continue;
      final parts = trimmed.split(sep);
      if (parts.length < 2) continue;
      final keys = <String>[];
      final seen = <String>{};
      var allKnown = true;
      for (final part in parts) {
        final match = _singleVarRe.firstMatch(part);
        final key = match?.group(1);
        if (key == null || !fieldKeys.contains(key) || !seen.add(key)) {
          allKnown = false;
          break;
        }
        keys.add(key);
      }
      if (allKnown) {
        return (tokens: keys, separator: sep);
      }
    }
    return null;
  }

  /// Extracts unique known field keys from a freeform [template] (preserving
  /// order) when switching from template mode back to visual blocks.
  static List<String> extractFieldKeys(String template) {
    final out = <String>[];
    final seen = <String>{};
    for (final m in _varRe.allMatches(template)) {
      final key = m.group(1);
      if (key != null && fieldKeys.contains(key) && seen.add(key)) {
        out.add(key);
      }
    }
    return out;
  }

  /// Joins visual [tokens] with [separator] into a template string.
  static String buildVisualTemplate(List<String> tokens, String separator) =>
      tokens.map((k) => '{$k}').join(separator);

  /// Shortens a POSIX path for compact display in the terminal header.
  ///
  /// When [homeDir] (or [userName]'s standard home prefix) matches, replaces it
  /// with `~`. Deep paths keep the trailing two segments (`~/…/a/b` or
  /// `…/a/b`).
  static String shortenDir(
    String raw, {
    String? homeDir,
    String? userName,
  }) {
    var path = sanitizePath(raw);
    if (path.isEmpty) return '';
    while (path.length > 1 && path.endsWith('/')) {
      path = path.substring(0, path.length - 1);
    }

    final home = _resolveHomePrefix(path, homeDir: homeDir, userName: userName);
    if (home != null) {
      if (path == home) return '~';
      if (path.startsWith('$home/')) {
        path = '~${path.substring(home.length)}';
      }
    }

    final parts = path.split('/').where((e) => e.isNotEmpty).toList();
    if (path.startsWith('~/')) {
      // `parts` starts with '~'; keep up to `~/a/b`.
      if (parts.length <= 3) return path;
      return '~/…/${parts[parts.length - 2]}/${parts.last}';
    }
    if (parts.length <= 2) return path;
    return '…/${parts[parts.length - 2]}/${parts.last}';
  }

  static String? _resolveHomePrefix(
    String path, {
    String? homeDir,
    String? userName,
  }) {
    if (homeDir != null && homeDir.isNotEmpty) {
      var normalized = sanitizePath(homeDir);
      while (normalized.length > 1 && normalized.endsWith('/')) {
        normalized = normalized.substring(0, normalized.length - 1);
      }
      if (normalized.length > 1 &&
          (path == normalized || path.startsWith('$normalized/'))) {
        return normalized;
      }
    }
    final user = userName?.trim();
    if (user == null || user.isEmpty) return null;
    if (user == 'root') {
      if (path == '/root' || path.startsWith('/root/')) return '/root';
      if (path == '/var/root' || path.startsWith('/var/root/')) {
        return '/var/root';
      }
      return null;
    }
    for (final candidate in ['/home/$user', '/Users/$user']) {
      if (path == candidate || path.startsWith('$candidate/')) {
        return candidate;
      }
    }
    return null;
  }

  /// Derives a best-effort foreground binary name from the richest available
  /// terminal signal:
  /// 1. `tmux` active pane's `pane_current_command`
  /// 2. Active OSC 7501 program `app`
  /// 3. Leading command token in OSC 0/2 title (when not a bare `user@host:dir`
  ///    or path title)
  /// 4. Local shell executable basename when applicable
  static String? resolveBinaryName({
    String? tmuxCommand,
    String? statusApp,
    String? oscTitle,
    String? fallbackShellPath,
  }) {
    final tmuxBin = _basenameIfCommand(tmuxCommand);
    if (tmuxBin != null) return tmuxBin;

    final appBin = _basenameIfCommand(statusApp);
    if (appBin != null) return appBin;

    final fromOsc = extractBinaryFromOscTitle(oscTitle);
    if (fromOsc != null) return fromOsc;

    return _basenameIfCommand(fallbackShellPath);
  }

  /// Extracts a leading command/binary name from an OSC 0/2 terminal title
  /// when it looks like a running command (e.g. `cargo build --release`,
  /// `vim /etc/hosts`, `claude — server_box`) rather than a `user@host: path`
  /// prompt title or path.
  static String? extractBinaryFromOscTitle(String? rawTitle) {
    final title = sanitizeText(rawTitle);
    if (title.isEmpty) return null;
    if (title.startsWith('/') ||
        title.startsWith(r'\') ||
        title.startsWith('~') ||
        title.startsWith('.')) {
      return null;
    }
    final spaceIdx = title.indexOf(' ');
    final first = spaceIdx >= 0 ? title.substring(0, spaceIdx) : title;
    // Skip `user@host:...`, `host:...`, and relative path (`proj/app`, `proj\app`) titles.
    if (first.contains('@') ||
        first.contains(':') ||
        first.contains('/') ||
        first.contains(r'\')) {
      return null;
    }
    return _basenameIfCommand(first);
  }

  static String? _basenameIfCommand(String? raw) {
    var value = sanitizeText(raw, maxLength: 128);
    if (value.isEmpty) return null;
    final slash = value.lastIndexOf('/');
    final backslash = value.lastIndexOf(r'\');
    final sep = slash > backslash ? slash : backslash;
    if (sep >= 0) {
      value = value.substring(sep + 1);
    }
    // Drop leading login-shell dash (`-zsh` -> `zsh`).
    if (value.startsWith('-') && value.length > 1) {
      value = value.substring(1);
    }
    if (value.isEmpty || !_cmdTokenRe.hasMatch(value)) return null;
    return value;
  }

  /// Renders [template] for a terminal session.
  ///
  /// Segments containing variables that evaluate to empty are omitted along
  /// with their adjacent separator (` · `, ` — `, ` - `, ` | `, ` / `). If the
  /// entire template resolves to empty, falls back to [oscTitle] and finally
  /// [serverName].
  static String format({
    required String template,
    required String serverName,
    required String protocol,
    String? workingDir,
    String? homeDir,
    String? userName,
    String? binaryName,
    String? oscTitle,
  }) {
    final fullDir = sanitizePath(workingDir);
    final shortDir = fullDir.isEmpty
        ? ''
        : shortenDir(fullDir, homeDir: homeDir, userName: userName);
    final bin = sanitizeText(binaryName, maxLength: 64);
    final rawOsc = sanitizeText(oscTitle);
    final vars = <String, String>{
      'dir': shortDir,
      'full_dir': fullDir,
      'bin': bin,
      'title': rawOsc,
      'server': sanitizeText(serverName, maxLength: 128),
      'proto': sanitizeText(protocol, maxLength: 32),
    };

    final tpl = template.trim().isEmpty ? defaultTemplate : template.trim();
    final pieces = <({bool sep, String text, bool empty})>[];
    var cursor = 0;
    for (final match in _sepRe.allMatches(tpl)) {
      if (match.start > cursor) {
        pieces.add(_evalSegment(tpl.substring(cursor, match.start), vars));
      }
      pieces.add((sep: true, text: match.group(0)!, empty: false));
      cursor = match.end;
    }
    if (cursor < tpl.length) {
      pieces.add(_evalSegment(tpl.substring(cursor), vars));
    }

    final buf = StringBuffer();
    var hasValue = false;
    var pendingSep = '';
    for (final piece in pieces) {
      if (piece.sep) {
        if (hasValue) pendingSep = piece.text;
      } else if (!piece.empty && piece.text.isNotEmpty) {
        if (hasValue && pendingSep.isNotEmpty) buf.write(pendingSep);
        buf.write(piece.text);
        hasValue = true;
        pendingSep = '';
      }
    }

    final rendered = buf.toString().trim();
    if (rendered.isNotEmpty) return rendered;
    if (rawOsc.isNotEmpty) return rawOsc;
    return serverName;
  }

  static ({bool sep, String text, bool empty}) _evalSegment(
    String raw,
    Map<String, String> vars,
  ) {
    final hasVar = _varRe.hasMatch(raw);
    final substituted = raw.replaceAllMapped(_varRe, (m) {
      final key = m.group(1)!;
      return vars.containsKey(key) ? vars[key]! : m.group(0)!;
    });
    final cleaned = substituted.trim();
    return (sep: false, text: cleaned, empty: hasVar && cleaned.isEmpty);
  }
}
