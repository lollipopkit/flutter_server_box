import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'package:crypto/crypto.dart' show sha1;
import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:server_box/core/ssh_discovery/ssh_host_draft.dart';
import 'package:server_box/data/model/route/credential.dart' as route;

/// Utility class to parse SSH config files under `~/.ssh/config`
abstract final class SSHConfig {
  static const String _defaultPath = '~/.ssh/config';

  static String? get _homePath {
    final homePath = isWindows
        ? Platform.environment['USERPROFILE']
        : Platform.environment['HOME'];
    if (homePath == null || homePath.isEmpty) {
      return null;
    }
    return homePath;
  }

  static final _identityFileToken = RegExp(r'%([%duhnpr])');

  static String expandIdentityFile(
    String path, {
    required String hostname,
    required String remoteUser,
    String? originalHost,
    int port = 22,
  }) {
    final home = _homePath ?? '';
    final localUser =
        Platform.environment['USER'] ?? Platform.environment['USERNAME'] ?? '';
    final tokens = {
      '%': '%',
      'd': home,
      'u': localUser,
      'h': hostname,
      'n': originalHost ?? hostname,
      'p': '$port',
      'r': remoteUser,
    };
    final expanded = path.replaceAllMapped(
      _identityFileToken,
      (m) => tokens[m[1]!]!,
    );
    return _expandTilde(expanded);
  }

  /// The socket an `IdentityAgent` value names, as OpenSSH reads one:
  /// `SSH_AUTH_SOCK` (or any `$NAME`) is that variable's value, anything else
  /// a path expanded as [_expandSocketPath] does. Null when it names a
  /// variable that is not set, or a token this does not know.
  static String? expandIdentityAgent(
    String value, {
    required String hostname,
    required String remoteUser,
    String? originalHost,
    int port = 22,
    @visibleForTesting Map<String, String>? environment,
  }) {
    final env = environment ?? Platform.environment;
    if (value == route.SshCredential.authSock) return _variable(env, value);
    if (_envVariable.firstMatch(value) case final m?) {
      return _variable(env, m[1]!);
    }
    return _expandSocketPath(
      value,
      env: env,
      hostname: hostname,
      remoteUser: remoteUser,
      originalHost: originalHost,
      port: port,
    );
  }

  /// The socket an OpenSSH master for this host listens on, as a
  /// `ControlPath` names it; null for one naming a variable that is not set,
  /// or a token this does not know.
  ///
  /// The host is lowercased first, as OpenSSH does before expanding either
  /// `%h` or `%C`. `%C` is its connection hash: SHA-1 of the local host name,
  /// the host, the port, the remote user and the `ProxyJump` value, which a
  /// host with a jump of its own would need and this does not have, so that
  /// one's master is not found.
  static String? expandControlPath(
    String value, {
    required String hostname,
    required String remoteUser,
    String? originalHost,
    int port = 22,
    @visibleForTesting Map<String, String>? environment,
    @visibleForTesting String? localHost,
  }) {
    final env = environment ?? Platform.environment;
    final thisHost = localHost ?? Platform.localHostname;
    final host = hostname.toLowerCase();
    return _expandSocketPath(
      value,
      env: env,
      hostname: host,
      remoteUser: remoteUser,
      originalHost: originalHost,
      port: port,
      localHost: thisHost,
      extra: {
        'C': sha1
            .convert(utf8.encode('$thisHost$host$port$remoteUser'))
            .toString(),
        'j': '',
      },
    );
  }

  /// [value] with `~`, `${NAME}` and the tokens `%%`, `%d`, `%u`, `%i`, `%h`,
  /// `%n`, `%k`, `%p`, `%r`, `%l` and `%L` (and [extra]'s) expanded in one
  /// pass, so a value never has its own text read for tokens again.
  static String? _expandSocketPath(
    String value, {
    required Map<String, String> env,
    required String hostname,
    required String remoteUser,
    required String? originalHost,
    required int port,
    String? localHost,
    Map<String, String> extra = const {},
  }) {
    final thisHost = localHost ?? Platform.localHostname;
    final tokens = {
      '%': '%',
      'd': _homePath ?? '',
      'u': env['USER'] ?? env['USERNAME'] ?? '',
      'i': ?_localUid,
      'h': hostname,
      'n': originalHost ?? hostname,
      'k': originalHost ?? hostname,
      'p': '$port',
      'r': remoteUser,
      'l': thisHost,
      'L': thisHost.split('.').first,
      ...extra,
    };
    var unresolved = false;
    final expanded = value.replaceAllMapped(_pathReference, (m) {
      final v = m[1] != null ? _variable(env, m[1]!) : tokens[m[2]];
      if (v == null) unresolved = true;
      return v ?? '';
    });
    return unresolved ? null : _expandTilde(expanded);
  }

  static String? _variable(Map<String, String> env, String name) {
    final v = env[name];
    return v == null || v.isEmpty ? null : v;
  }

  /// This process's numeric user id; none on Windows, which has no such
  /// thing.
  static final String? _localUid = () {
    if (Platform.isWindows) return null;
    try {
      final getuid = DynamicLibrary.process()
          .lookupFunction<Uint32 Function(), int Function()>('getuid');
      return '${getuid()}';
    } catch (_) {
      return null;
    }
  }();

  static final _envVariable = RegExp(r'^\$([A-Za-z_][A-Za-z0-9_]*)$');
  static final _pathReference = RegExp(
    r'\$\{([A-Za-z_][A-Za-z0-9_]*)\}|%(.?)',
  );

  static String _expandTilde(String path) {
    if (!path.startsWith('~')) return path;
    final separator = path.indexOf(RegExp(r'[/\\]'));
    final user = path.substring(1, separator == -1 ? path.length : separator);
    final suffix = separator == -1 ? '' : path.substring(separator);
    if (user.isEmpty) {
      final home = _homePath;
      return home == null ? path : '$home$suffix';
    }

    final localUser =
        Platform.environment['USER'] ?? Platform.environment['USERNAME'];
    if (user == localUser && _homePath != null) return '$_homePath$suffix';
    if (!Platform.isWindows && RegExp(r'^[A-Za-z0-9._-]+$').hasMatch(user)) {
      try {
        for (final line in File('/etc/passwd').readAsLinesSync()) {
          final fields = line.split(':');
          if (fields.length > 5 && fields.first == user) {
            return '${fields[5]}$suffix';
          }
        }
      } catch (_) {}
    }
    return path;
  }

  /// Candidate SSH config paths, including the macOS user-home fallback.
  static List<String> get _possibleConfigPaths {
    final paths = <String>[];
    final homePath = _homePath;

    if (homePath != null) {
      paths.add('$homePath/.ssh/config');

      // Sandboxed apps may report a container home instead of the user's home.
      if (isMacOS) {
        final username = Platform.environment['USER'];
        if (username != null) {
          paths.add('/Users/$username/.ssh/config');
        }
      }
    }

    return paths;
  }

  /// Parses an SSH config file into server definitions.
  static Future<List<SshHostDraft>> parseConfig([String? configPath]) async {
    final (file, exists) = await configExistsAsync(configPath);
    if (!exists || file == null) {
      Loggers.app.info(
        'SSH config file does not exist at path: ${configPath ?? _defaultPath}',
      );
      return [];
    }

    // Guard against unbounded config files.
    const maxSize = 1024 * 1024; // 1 MB
    final stat = await file.stat();
    if (stat.size > maxSize) {
      Loggers.app.warning(
        'SSH config file too large (${stat.size} bytes), refusing to read',
      );
      return [];
    }
    final content = await file.readAsString();
    return _parseSSHConfig(content);
  }

  /// Parse SSH config content
  static final _optionLine = RegExp(r'^(\S+)\s+(.+)$');

  /// Parsed in four steps, each with one input and one output: the `Host`
  /// blocks, the concrete aliases they name, a server per alias, and the
  /// `ProxyJump` chains resolved against those servers.
  static List<SshHostDraft> _parseSSHConfig(String content) {
    final blocks = _blocksOf(content);
    final servers = <SshHostDraft>[];
    final jumpSpecs = <String, List<String>>{};
    for (final alias in _aliasesOf(blocks)) {
      final found = _serverFor(alias, blocks);
      if (found == null) continue;
      servers.add(found.data);
      if (found.jumps.isNotEmpty) jumpSpecs[found.data.id] = found.jumps;
    }
    return _resolveJumps(servers, jumpSpecs);
  }

  /// The `Host` blocks, the implicit `Host *` before the first one included.
  static List<_SSHConfigBlock> _blocksOf(String content) {
    final blocks = <_SSHConfigBlock>[
      _SSHConfigBlock(const ['*']),
    ];
    var current = blocks.first;

    for (final line in content.split('\n')) {
      final cleanLine = stripInlineComment(line.trim());
      if (cleanLine.isEmpty) continue;
      final match = _optionLine.firstMatch(cleanLine);
      if (match == null) continue;
      final key = match.group(1)!.toLowerCase();
      final rawValue = match.group(2)!.trim();
      if (key == 'host') {
        final patterns = _splitWords(rawValue);
        if (patterns.isEmpty) continue;
        current = _SSHConfigBlock(patterns);
        blocks.add(current);
      } else {
        current.options.add((key, rawValue));
      }
    }
    return blocks;
  }

  /// Whether `ForwardAgent` [value] forwards the agent the host
  /// authenticates with: `yes`, or that agent named again, however spelled
  /// (`~/…` and the absolute path are one socket). Another agent is one a
  /// server cannot hold apart from it, and is said, not kept.
  static bool _forwardsIdentityAgent(
    String alias,
    String? value,
    String? identityAgent, {
    required String hostname,
    required String remoteUser,
    required int port,
  }) {
    switch (value?.toLowerCase()) {
      case null || 'no':
        return false;
      case 'yes':
        return true;
    }
    final own = identityAgent ?? route.SshCredential.authSock;
    if (value == own || value == '\$$own') return true;
    String? resolve(String name) => expandIdentityAgent(
      name,
      hostname: hostname,
      remoteUser: remoteUser,
      originalHost: alias,
      port: port,
    );
    final ownPath = resolve(own);
    if (ownPath != null && resolve(value!) == ownPath) return true;
    Loggers.app.warning(
      'SSH config host $alias forwards an agent other than the one it '
      'authenticates with ($value); not forwarding.',
    );
    return false;
  }

  /// Every concrete host name a block names, in order and once each.
  static List<String> _aliasesOf(List<_SSHConfigBlock> blocks) {
    final aliases = <String>[];
    for (final block in blocks.skip(1)) {
      for (final pattern in block.patterns) {
        if (_isConcreteHost(pattern) && !aliases.contains(pattern)) {
          aliases.add(pattern);
        }
      }
    }
    return aliases;
  }

  /// The server [alias] makes, with its `ProxyJump` hops still unresolved;
  /// null for one without a host name, or one that does not validate.
  static ({SshHostDraft data, List<String> jumps})? _serverFor(
    String alias,
    List<_SSHConfigBlock> blocks,
  ) {
    String? hostname;
    String? user;
    int? port;
    String? proxyJump;
    String? proxyCommand;
    String? identityAgent;
    String? forwardAgent;
    String? controlPath;
    final identityFiles = <String>[];

    for (final block in blocks) {
      if (!_hostMatches(block.patterns, alias)) continue;
      for (final option in block.options) {
        final value = option.$1 == 'proxycommand'
            ? option.$2.trim()
            : _decodeValue(option.$2);
        switch (option.$1) {
          case 'hostname' when hostname == null:
            hostname = value;
          case 'user' when user == null:
            user = value;
          case 'port' when port == null:
            final parsed = int.tryParse(value);
            port = parsed != null && parsed >= 1 && parsed <= 65535
                ? parsed
                : 22;
          case 'identityfile':
            if (value.toLowerCase() != 'none' &&
                value.isNotEmpty &&
                !identityFiles.contains(value)) {
              identityFiles.add(value);
            }
          case 'proxyjump' when proxyJump == null:
            proxyJump = value;
          case 'proxycommand' when proxyCommand == null:
            proxyCommand = value;
          // First wins, `none` included: it turns off one a later `Host *`
          // would set.
          case 'identityagent' when identityAgent == null:
            identityAgent = value;
          case 'forwardagent' when forwardAgent == null:
            forwardAgent = value;
          case 'controlpath' when controlPath == null:
            controlPath = value;
        }
      }
    }

    if (hostname == null || hostname.trim().isEmpty) return null;
    final normalizedProxy = proxyCommand?.trim();
    final resolvedProxy =
        normalizedProxy == null ||
            normalizedProxy.isEmpty ||
            normalizedProxy.toLowerCase() == 'none'
        ? null
        : normalizedProxy;
    final configuredJumps = _splitProxyJumps(proxyJump);
    final jumps = resolvedProxy == null ? configuredJumps : const <String>[];
    if (resolvedProxy != null && configuredJumps.isNotEmpty) {
      Loggers.app.info(
        'SSH config host $alias defines both ProxyJump and ProxyCommand; '
        'preferring ProxyCommand.',
      );
    }
    if (resolvedProxy != null && resolvedProxy.length > 4096) {
      Loggers.app.warning(
        'SSH config host $alias ProxyCommand too long, skipping host',
      );
      return null;
    }

    final data = SshHostDraft(
      name: alias,
      host: hostname,
      port: port ?? 22,
      user: user ?? 'root',
      alias: alias,
      identityFiles: identityFiles,
      // OpenSSH asks `$SSH_AUTH_SOCK`'s agent unless told otherwise.
      identityAgent: switch (identityAgent) {
        null => route.SshCredential.authSock,
        final v when v.isEmpty || v.toLowerCase() == 'none' => null,
        final v => v,
      },
      forwardAgent: _forwardsIdentityAgent(
        alias,
        forwardAgent,
        identityAgent,
        hostname: hostname,
        remoteUser: user ?? 'root',
        port: port ?? 22,
      ),
      controlPath: switch (controlPath) {
        null => null,
        final v when v.isEmpty || v.toLowerCase() == 'none' => null,
        final v => v,
      },
      proxyCommand: resolvedProxy,
    );
    return (data: data, jumps: jumps);
  }

  /// [servers] with each one's `ProxyJump` hops pointed at servers: one of
  /// [servers] by name or host, a derived copy for a different user or port,
  /// or a new direct server for a host the file does not define.
  static List<SshHostDraft> _resolveJumps(
    List<SshHostDraft> servers,
    Map<String, List<String>> jumpSpecs,
  ) {
    final byName = {for (final server in servers) server.name: server};
    final byHostname = <String, SshHostDraft>{
      for (final server in servers)
        if (server.host.isNotEmpty) server.host: server,
    };
    final derived = <String, SshHostDraft>{};
    // A copy of a server for another user or port goes through the jumps
    // that server ends up with, known only once every server's are resolved.
    final overrideBases = <String, String>{};
    final invalidJumpOwners = <String>{};
    for (var i = 0; i < servers.length; i++) {
      final specs = jumpSpecs[servers[i].id];
      if (specs == null) continue;
      final jumpIds = <String>[];
      for (final raw in specs) {
        final spec = _parseJumpSpec(raw);
        var base = byName[spec.host] ?? byHostname[spec.host];
        var createdDirect = false;
        if (base == null) {
          if (spec.host.isEmpty || spec.host == servers[i].name) {
            Loggers.app.warning(
              'SSH config ProxyJump "$raw" has no usable host',
            );
            continue;
          }
          final cacheKey = [
            'direct',
            spec.host,
            spec.user ?? '',
            spec.port ?? '',
          ].join('\u0000');
          base = derived.putIfAbsent(
            cacheKey,
            () => SshHostDraft(
              name: raw,
              host: spec.host,
              user: spec.user ?? 'root',
              port: spec.port ?? 22,
              alias: spec.host,
            ),
          );
          createdDirect = true;
        }
        if (base.id == servers[i].id) {
          Loggers.app.warning(
            'SSH config ProxyJump "$raw" points back to its own Host',
          );
          continue;
        }
        final resolvedBase = base;
        if (createdDirect || (spec.user == null && spec.port == null)) {
          jumpIds.add(resolvedBase.id);
          continue;
        }
        final cacheKey =
            '${resolvedBase.id}\u0000${spec.user ?? ''}\u0000${spec.port ?? ''}';
        final override = derived.putIfAbsent(cacheKey, () {
          final user = spec.user ?? resolvedBase.user;
          final port = spec.port ?? resolvedBase.port;
          return resolvedBase
              .withSpi(
                resolvedBase.spi.copyWith(
                  id: ShortId.generate(),
                  name: '${resolvedBase.name} ($user@$port)',
                ),
              )
              .withUser(user)
              .withPort(port);
        });
        overrideBases[override.id] = resolvedBase.id;
        jumpIds.add(override.id);
      }
      if (jumpIds.isNotEmpty) {
        servers[i] = servers[i].withJumps(jumpIds);
      } else {
        invalidJumpOwners.add(servers[i].id);
      }
    }
    servers.removeWhere((server) => invalidJumpOwners.contains(server.id));
    final jumpsOf = {for (final server in servers) server.id: server.jumpServerIds};
    servers.addAll([
      for (final d in derived.values)
        switch (overrideBases[d.id]) {
          // A copy of a host that was dropped goes with it.
          final baseId? when !jumpsOf.containsKey(baseId) => null,
          final baseId? => d.withJumps(jumpsOf[baseId]!),
          null => d,
        },
    ].nonNulls);
    // A host left with none of the jumps it named is dropped, not dialed
    // directly, and so is one going only through it, until none is.
    while (true) {
      final validIds = servers.map((server) => server.id).toSet();
      var dropped = false;
      for (var i = servers.length - 1; i >= 0; i--) {
        final jumps = servers[i].jumpServerIds;
        if (jumps.isEmpty) continue;
        final filtered = jumps.where(validIds.contains).toList();
        if (filtered.length == jumps.length) continue;
        if (filtered.isEmpty) {
          servers.removeAt(i);
          dropped = true;
        } else {
          servers[i] = servers[i].withJumps(filtered);
        }
      }
      if (!dropped) break;
    }
    return servers;
  }

  /// Splits an option's value the way OpenSSH's `argv_split` does.
  ///
  /// A backslash escapes only a quote, another backslash, or — outside
  /// quotes — a space; before anything else it is itself. Treating every
  /// backslash as an escape turned a Windows `IdentityFile
  /// C:\Users\me\.ssh\id` into `C:Usersme.sshid`, a key file that does
  /// not exist.
  static List<String> _splitWords(String value) {
    final words = <String>[];
    final current = StringBuffer();
    String? quote;
    var started = false;
    final chars = value.runes.map(String.fromCharCode).toList();
    for (var i = 0; i < chars.length; i++) {
      final char = chars[i];
      final next = i + 1 < chars.length ? chars[i + 1] : null;
      if (char == r'\' &&
          (next == '"' ||
              next == "'" ||
              next == r'\' ||
              (quote == null && next == ' '))) {
        current.write(next);
        i++;
        started = true;
      } else if (quote != null) {
        if (char == quote) {
          quote = null;
        } else {
          current.write(char);
        }
        started = true;
      } else if (char == '"' || char == "'") {
        quote = char;
        started = true;
      } else if (RegExp(r'\s').hasMatch(char)) {
        if (started) {
          words.add(current.toString());
          current.clear();
          started = false;
        }
      } else {
        current.write(char);
        started = true;
      }
    }
    if (started) words.add(current.toString());
    return words;
  }

  static String _decodeValue(String value) => _splitWords(value).join(' ');

  static bool _isConcreteHost(String pattern) {
    if (pattern.startsWith('!')) return false;
    return !pattern.contains(RegExp(r'[?*\[]'));
  }

  static bool _hostMatches(List<String> patterns, String host) {
    var matched = false;
    for (var pattern in patterns) {
      final negated = pattern.startsWith('!');
      if (negated) pattern = pattern.substring(1);
      if (!_globMatches(pattern, host)) continue;
      if (negated) return false;
      matched = true;
    }
    return matched;
  }

  static bool _globMatches(String pattern, String value) {
    final regex = StringBuffer('^');
    for (final rune in pattern.runes) {
      final char = String.fromCharCode(rune);
      switch (char) {
        case '*':
          regex.write('.*');
        case '?':
          regex.write('.');
        default:
          regex.write(RegExp.escape(char));
      }
    }
    regex.write(r'$');
    return RegExp(regex.toString(), caseSensitive: false).hasMatch(value);
  }

  static List<String> _splitProxyJumps(String? value) {
    if (value == null ||
        value.trim().isEmpty ||
        value.toLowerCase() == 'none') {
      return const [];
    }
    return value
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
  }

  static ({String host, String? user, int? port}) _parseJumpSpec(String value) {
    var hostPort = value.trim();
    String? user;
    final at = hostPort.lastIndexOf('@');
    if (at >= 0) {
      user = hostPort.substring(0, at).selfNotEmptyOrNull;
      hostPort = hostPort.substring(at + 1);
    }
    String host = hostPort;
    int? port;
    if (hostPort.startsWith('[')) {
      final end = hostPort.indexOf(']');
      if (end > 0) {
        host = hostPort.substring(1, end);
        if (end + 1 < hostPort.length && hostPort[end + 1] == ':') {
          port = int.tryParse(hostPort.substring(end + 2));
        }
      }
    } else {
      final colon = hostPort.lastIndexOf(':');
      if (colon > 0 && hostPort.indexOf(':') == colon) {
        final parsed = int.tryParse(hostPort.substring(colon + 1));
        if (parsed != null) {
          host = hostPort.substring(0, colon);
          port = parsed;
        }
      }
    }
    if (port != null && (port < 1 || port > 65535)) port = null;
    return (host: host, user: user, port: port);
  }

  static String stripInlineComment(String line) {
    var inSingleQuotes = false;
    var inDoubleQuotes = false;
    var escaped = false;

    for (var i = 0; i < line.length; i++) {
      final char = line[i];
      if (escaped) {
        escaped = false;
        continue;
      }
      if (char == r'\') {
        escaped = true;
        continue;
      }
      if (char == "'" && !inDoubleQuotes) {
        inSingleQuotes = !inSingleQuotes;
        continue;
      }
      if (char == '"' && !inSingleQuotes) {
        inDoubleQuotes = !inDoubleQuotes;
        continue;
      }
      if (char == '#' &&
          !inSingleQuotes &&
          !inDoubleQuotes &&
          (i == 0 || line[i - 1].trim().isEmpty)) {
        return line.substring(0, i).trim();
      }
    }

    return line.trim();
  }

  /// Returns the first existing SSH config file from the candidate paths.
  static (File?, bool) configExists([String? configPath]) {
    if (configPath != null) {
      final homePath = _homePath;
      if (homePath == null) {
        Loggers.app.warning(
          'Cannot determine home directory for SSH config parsing.',
        );
        return (null, false);
      }
      final expandedPath = configPath.replaceFirst('~', homePath);
      final file = File(expandedPath);
      return (file, file.existsSync());
    }

    for (final path in _possibleConfigPaths) {
      final file = File(path);
      if (file.existsSync()) return (file, true);
    }

    return (null, false);
  }

  /// Async variant of [configExists] that avoids blocking the UI thread.
  static Future<(File?, bool)> configExistsAsync([String? configPath]) async {
    if (configPath != null) {
      final homePath = _homePath;
      if (homePath == null) {
        Loggers.app.warning(
          'Cannot determine home directory for SSH config parsing.',
        );
        return (null, false);
      }
      final expandedPath = configPath.replaceFirst('~', homePath);
      final file = File(expandedPath);
      return (file, await file.exists());
    }
    for (final path in _possibleConfigPaths) {
      final file = File(path);
      if (await file.exists()) return (file, true);
    }
    return (null, false);
  }
}

final class _SSHConfigBlock {
  _SSHConfigBlock(this.patterns);

  final List<String> patterns;
  final List<(String, String)> options = [];
}
