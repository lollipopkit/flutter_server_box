import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/core/route/dial_trace.dart';
import 'package:server_box/core/service/known_identifiers.dart';
import 'package:server_box/core/tailscale/engine.dart' show TailscaleNodeState;
import 'package:server_box/core/tailscale/manager.dart';
import 'package:server_box/data/model/bmc/bmc_credential.dart';
import 'package:server_box/data/model/bmc/bmc_target.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/private_key_info.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/res/build_data.dart';
import 'package:server_box/data/store/bmc_credential.dart';
import 'package:server_box/data/store/bmc_target.dart';
import 'package:server_box/data/store/cloudflare_token.dart';
import 'package:server_box/data/store/credential.dart';
import 'package:server_box/data/store/node.dart';
import 'package:server_box/data/store/private_key.dart';
import 'package:server_box/data/store/secret.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/data/store/tailscale_account.dart';

/// Formats and redacts [DialTrace] records into a paste-able summary for bug
/// reports.
abstract final class DialTraceExporter {
  static const defaultMaxTraces = 5;
  static const _maxErrorChars = 240;
  static const maxStoredErrorChars = 4096;
  static const _omittedRedactionError =
      '<error omitted: redaction unavailable>';
  static const _omittedShortSecretError =
      '<error omitted: protected secret>';
  static final _knownPlaceholderPattern = RegExp(
    r'^<(?:host|ip|agent|proxy|tailcat|derp|cf-host|cf-auth-domain|bmc|tailscale-(?:host|ctrl|tailnet|self|dns|auth|auth-host|ip)|server|server-id|node|node-id|alias)(?:-\d+)*>$',
  );

  /// Matches both complete and truncated PEM blocks.
  static final _pemBlockPattern = RegExp(
    r'-----BEGIN [^-]+-----(?:[\s\S]*?-----END [^-]+-----|[\s\S]*)',
    multiLine: true,
  );
  static final _jwtPattern = RegExp(
    r'(?<![A-Za-z0-9_-])eyJ[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}(?:\.[A-Za-z0-9_-]*)?',
  );
  static final _tailscaleKeyPattern = RegExp(
    r'(?<![A-Za-z0-9_-])tskey-[A-Za-z0-9_-]+',
  );
  static final _urlAuthorityPattern = RegExp(
    r'''([a-zA-Z][a-zA-Z0-9+.-]*://)(?:((?:(?!://)[^\s/?#"<>])+@))?((?:<(?:<[^<>\s/?#;,'"()]+>|[^<>\s/?#;,'"()])+>|[^\s/?#;,'"()<>])+)''',
  );
  static final _hostPortSuffixPattern = RegExp(r'^(.*)(:\d{1,5})$');
  static final _hostLookupPattern = RegExp(
    r'''(failed host lookup\s*:\s*)(?:'([^'\r\n]+)(?:'|$)|"([^"\r\n]+)(?:"|$)|([^\s'",;)]+))''',
    caseSensitive: false,
  );
  static final _cookieHeaderPattern = RegExp(
    r'(cookie\s*:\s*)([^\r\n]+)',
    caseSensitive: false,
  );
  static final _headerSecretPattern = RegExp(
    r'(authorization\s*:\s*(?:bearer|basic)\s+|cf-access-client-secret\s*:\s*|cf-access-client-id\s*:\s*|cf-access-jwt-assertion\s*:\s*)([^\s,;]+)',
    caseSensitive: false,
  );
  static final _kvSecretPattern = RegExp(
    r'''((?:[A-Za-z0-9_-]*?(?:password|passwd|pwd|secret|token|auth[_-]?key|api[_-]?key|client[_-]?id))"?\s*[=:]\s*)(?:("(?:\\.|[^"\r\n])*(?:"|$))|('(?:\\.|[^'\r\n])*(?:'|$))|([^"'\s,;)\]}]+))''',
    caseSensitive: false,
  );
  static final _localHomePathPattern = RegExp(
    r'(/(?:Users|home)/)([^/\s:,;)"\x27]+)|([A-Za-z]:\\Users\\)([^\\\s:,;)"\x27]+)',
  );
  static final _ipv4Pattern = RegExp(
    r'(?<![\d.])(?:(?:25[0-5]|2[0-4]\d|1?\d?\d)\.){3}(?:25[0-5]|2[0-4]\d|1?\d?\d)(?!(?:\.\d|\d))',
  );

  /// Candidate IPv6 matcher refined by [InternetAddress.tryParse] so trailing
  /// `:port` / `: message` delimiters are handled accurately while timestamps
  /// (`01:45:12`) and qualified symbols (`std::io::Error`) are never corrupted.
  static final _ipv6CandidatePattern = RegExp(
    r'(?<![A-Za-z0-9_:])(?:[0-9A-Fa-f]{0,4}:){2,7}[0-9A-Fa-f]{0,4}(?:%[A-Za-z0-9_.-]+)?(?![A-Za-z0-9_])',
  );

  /// Redacts [trace] at capture time using the exact dial-time configuration
  /// snapshot (without touching any SQLite store), so later server renames or
  /// credential edits never leave historical identifiers or secrets unredacted
  /// in memory.
  static DialTrace redactTraceForContext(
    DialTrace trace, {
    required Spi spi,
    Iterable<Node> nodes = const [],
    Iterable<route.Credential> credentials = const [],
    Iterable<TailscaleAccount> tailscaleAccounts = const [],
    Iterable<String> privateKeyPems = const [],
    Map<String, String> cloudflareTokensByHost = const {},
  }) {
    final nodeList = nodes.toList(growable: false);
    final credList = credentials.toList(growable: false);
    final tsList = tailscaleAccounts.toList(growable: false);
    final pkList = <PrivateKeyInfo>[
      for (final pem in privateKeyPems)
        if (pem.isNotEmpty) PrivateKeyInfo(id: '', name: '', key: pem),
    ];
    final identifiers = collectIdentifiers(
      servers: [spi],
      nodes: nodeList,
      credentials: credList,
      tailscaleAccounts: tsList,
      tailscaleStates: TailscaleManager.shared.currentStates,
    );
    final secrets = collectSecrets(
      credentials: credList,
      privateKeys: pkList,
      tailscaleAccounts: tsList,
    );
    for (final entry in cloudflareTokensByHost.entries) {
      final host = entry.key.trim();
      final tok = entry.value.trim();
      if (host.length >= 3) identifiers.putIfAbsent(host, () => '<cf-host>');
      if (tok.isNotEmpty) secrets[tok] = '<cf-app-token>';
    }
    return DialTrace(
      serverId: trace.serverId,
      timestamp: trace.timestamp,
      mode: trace.mode,
      totalDurationMs: trace.totalDurationMs,
      succeeded: trace.succeeded,
      networks: trace.networks,
      appVersion: trace.appVersion,
      platform: trace.platform,
      osVersion: _truncate(
        _singleLine(
          redactText(
            trace.osVersion,
            identifiers: identifiers,
            secrets: secrets,
            omitOnShortSecret: false,
          ),
        ),
        maxStoredErrorChars,
      ),
      attempts: List.unmodifiable([
        for (final a in trace.attempts)
          a.mapErrors(
            (raw) => _truncate(
              _singleLine(
                redactText(raw, identifiers: identifiers, secrets: secrets),
              ),
              maxStoredErrorChars,
            ),
          ),
      ]),
    );
  }

  /// Snapshots stored identifiers and secrets once and returns a reusable
  /// redactor for UI rendering or persistence without re-reading SQLite per
  /// row or hop.
  static String Function(String raw) storedTextRedactor({
    int maxChars = _maxErrorChars,
  }) {
    final (:identifiers, :secrets, :scrubFailed) = _collectStoredRedactions();
    return (raw) {
      if (raw.isEmpty) return raw;
      if (scrubFailed) return _omittedRedactionError;
      return _truncate(
        _singleLine(
          redactText(raw, identifiers: identifiers, secrets: secrets),
        ),
        maxChars,
      );
    };
  }

  /// Redacts [raw] against every stored identifier and secret known to this
  /// install before displaying or persisting free-form error text.
  static String redactForDisplay(
    String raw, {
    int maxChars = _maxErrorChars,
  }) => storedTextRedactor(maxChars: maxChars)(raw);

  /// Exports recent traces for [serverId] from [buffer] (defaulting to
  /// [DialTraceBuffer.shared]), scrubbed against every stored identifier and
  /// secret known to this install.
  static String exportForServer(
    String serverId, {
    Err? fallbackError,
    String? fallbackMessage,
    DialTrace? includeTrace,
    bool includeFallbackWithTraces = false,
    DialTraceBuffer? buffer,
    int maxTraces = defaultMaxTraces,
  }) {
    final buf = buffer ?? DialTraceBuffer.shared;
    final recent = buf.forServer(serverId, limit: maxTraces);
    final traces =
        includeTrace != null &&
            includeTrace.serverId == serverId &&
            !recent.any((t) => identical(t, includeTrace))
        ? ([...recent, includeTrace]
            ..sort((a, b) => b.timestamp.compareTo(a.timestamp)))
        : recent;
    final (:identifiers, :secrets, :scrubFailed) = _collectStoredRedactions();
    return format(
      traces,
      identifiers: identifiers,
      secrets: secrets,
      scrubFailed: scrubFailed,
      fallbackError: fallbackError,
      fallbackMessage: fallbackMessage,
      includeFallbackWithTraces: includeFallbackWithTraces,
    );
  }

  /// Builds the full identifier substitution map for [DialTraceExporter]:
  /// everything in [KnownIdentifiers.of] plus internal IDs, SSH aliases,
  /// ControlMaster paths, `IdentityFile` paths, and private key names.
  static Map<String, String> collectIdentifiers({
    List<Spi> servers = const [],
    List<Node> nodes = const [],
    List<route.Credential> credentials = const [],
    List<BmcTarget> bmcTargets = const [],
    List<BmcCredential> bmcCredentials = const [],
    List<TailscaleAccount> tailscaleAccounts = const [],
    Map<String, TailscaleNodeState> tailscaleStates = const {},
    List<PrivateKeyInfo> privateKeys = const [],
  }) {
    final out = Map<String, String>.of(
      KnownIdentifiers.of(
        servers,
        nodes: nodes,
        credentials: credentials,
        bmcTargets: bmcTargets,
        tailscaleAccounts: tailscaleAccounts,
        tailscaleStates: tailscaleStates,
      ),
    );
    void addId(String? value, String replacement) {
      final trimmed = value?.trim();
      if (trimmed == null || trimmed.length < 3) return;
      out.putIfAbsent(trimmed, () => replacement);
    }

    for (var i = 0; i < servers.length; i++) {
      addId(servers[i].id, '<server-id-${i + 1}>');
    }
    for (var i = 0; i < nodes.length; i++) {
      final node = nodes[i];
      final n = i + 1;
      addId(node.id, '<node-id-$n>');
      if (node is SshNode) {
        addId(node.alias, '<alias-$n>');
        addId(node.controlPath, '<control-path-$n>');
      }
    }
    for (var i = 0; i < credentials.length; i++) {
      final cred = credentials[i];
      final n = i + 1;
      addId(cred.id, '<cred-id-$n>');
      if (cred is route.SshCredential) {
        for (var j = 0; j < cred.identityFiles.length; j++) {
          addId(cred.identityFiles[j], '<identity-file-$n-${j + 1}>');
        }
        addId(cred.identityAgent, '<identity-agent-$n>');
      }
    }
    for (var i = 0; i < tailscaleAccounts.length; i++) {
      addId(tailscaleAccounts[i].id, '<tailscale-id-${i + 1}>');
    }
    for (var i = 0; i < privateKeys.length; i++) {
      final pk = privateKeys[i];
      final n = i + 1;
      addId(pk.id, '<key-id-$n>');
      addId(pk.name, '<key-name-$n>');
      addId(pk.comment, '<key-comment-$n>');
    }
    for (var i = 0; i < bmcCredentials.length; i++) {
      addId(bmcCredentials[i].user, '<bmc-user-${i + 1}>');
    }
    return out;
  }

  /// Collects secret values that must never appear in exported text.
  static Map<String, String> collectSecrets({
    List<route.Credential> credentials = const [],
    List<PrivateKeyInfo> privateKeys = const [],
    List<TailscaleAccount> tailscaleAccounts = const [],
    List<CloudflareAccessTokenRecord> cloudflareTokens = const [],
    List<BmcCredential> bmcCredentials = const [],
    Iterable<String> keyPassphrases = const [],
    Iterable<String> sudoPasswords = const [],
  }) {
    final out = <String, String>{};
    void addSecret(String? value, [String replacement = '<secret>']) {
      final trimmed = value?.trim();
      if (trimmed == null || trimmed.isEmpty) return;
      out[trimmed] = replacement;
    }

    for (final cred in credentials) {
      switch (cred) {
        case route.SshCredential():
          addSecret(cred.pwd);
        case route.MonitorCredential():
          addSecret(cred.pwd);
        case route.ProxyCredential():
          addSecret(cred.pwd);
        case route.CloudflareCredential():
          addSecret(cred.clientId, '<cf-token-id>');
          addSecret(cred.clientSecret, '<cf-token-secret>');
      }
    }
    for (final pk in privateKeys) {
      addSecret(pk.key, '<private-key>');
      for (final line in pk.key.split(RegExp(r'\r?\n'))) {
        final trimmed = line.trim();
        if (trimmed.length >= 12 && !trimmed.startsWith('-----')) {
          out[trimmed] = '<private-key>';
        }
      }
    }
    for (final account in tailscaleAccounts) {
      addSecret(account.authKey, '<tailscale-key>');
    }
    for (final token in cloudflareTokens) {
      addSecret(token.appToken, '<cf-app-token>');
      addSecret(token.aud, '<cf-aud>');
      addSecret(token.authDomain, '<cf-auth-domain>');
      addSecret(token.appHostname, '<cf-host>');
    }
    for (final bmcCred in bmcCredentials) {
      addSecret(bmcCred.pwd);
    }
    for (final pass in keyPassphrases) {
      addSecret(pass);
    }
    for (final pass in sudoPasswords) {
      addSecret(pass);
    }
    return out;
  }

  /// Scrubs [text] using secret values, known infrastructure identifiers
  /// (case-insensitive), and generic fallback patterns.
  static String redactText(
    String text, {
    Map<String, String> identifiers = const {},
    Map<String, String> secrets = const {},
    bool omitOnShortSecret = true,
  }) {
    if (text.isEmpty) return text;
    var out = text.replaceAll(_pemBlockPattern, '<private-key>');

    // 1. Exact (case-sensitive) pass for secrets first so secret values always
    // win over any overlapping identifier placeholder.
    // Short secrets (1–2 chars) cannot be safely substring-replaced without
    // corrupting ordinary words, so if one still appears after long-secret
    // substitution, omit the free-form text fail-closed.
    if (secrets.isNotEmpty) {
      final longSecrets = <String, String>{};
      final shortSecrets = <String>[];
      for (final entry in secrets.entries) {
        if (entry.key.length >= 3) {
          longSecrets[entry.key] = entry.value;
        } else if (entry.key.isNotEmpty) {
          shortSecrets.add(entry.key);
        }
      }
      if (longSecrets.isNotEmpty) {
        out = KnownIdentifiers.substitute(out, longSecrets);
      }
      if (omitOnShortSecret &&
          shortSecrets.isNotEmpty &&
          shortSecrets.any(out.contains)) {
        return _omittedShortSecretError;
      }
    }

    // 2. Case-insensitive pass for known hosts, usernames, names, and IDs so
    // lowercased DNS/TLS errors still match mixed-case configured hosts.
    if (identifiers.isNotEmpty) {
      out = _substituteCaseInsensitive(out, identifiers);
    }

    out = out.replaceAll(_jwtPattern, '<jwt>');
    out = out.replaceAll(_tailscaleKeyPattern, '<tailscale-key>');
    out = out.replaceAllMapped(_urlAuthorityPattern, _redactUrlAuthority);
    out = out.replaceAllMapped(_hostLookupPattern, (m) {
      final prefix = m[1]!;
      final full = m[0]!;
      final String openQuote;
      final String closeQuote;
      final String rawHost;
      if (m[2] != null) {
        openQuote = "'";
        closeQuote = full.endsWith("'") ? "'" : '';
        rawHost = m[2]!;
      } else if (m[3] != null) {
        openQuote = '"';
        closeQuote = full.endsWith('"') ? '"' : '';
        rawHost = m[3]!;
      } else {
        openQuote = '';
        closeQuote = '';
        rawHost = m[4]!;
      }
      if (_knownPlaceholderPattern.hasMatch(rawHost)) return full;
      if (rawHost.startsWith('[') && rawHost.endsWith(']')) {
        final inner = rawHost.substring(1, rawHost.length - 1);
        final masked = _knownPlaceholderPattern.hasMatch(inner)
            ? rawHost
            : '[<ip>]';
        return '$prefix$openQuote$masked$closeQuote';
      }
      final masked = _isFullIpv4(rawHost) || _isValidIpv6(rawHost)
          ? '<ip>'
          : '<host>';
      return '$prefix$openQuote$masked$closeQuote';
    });
    out = out.replaceAllMapped(
      _cookieHeaderPattern,
      (m) => '${m[1]}<secret>',
    );
    out = out.replaceAllMapped(
      _headerSecretPattern,
      (m) => '${m[1]}<secret>',
    );
    out = out.replaceAllMapped(_kvSecretPattern, (m) {
      final prefix = m[1]!;
      if (m[2] != null) return '$prefix"<secret>"';
      if (m[3] != null) return "$prefix'<secret>'";
      return '$prefix<secret>';
    });
    out = out.replaceAllMapped(_localHomePathPattern, (m) {
      if (m[1] != null) return '${m[1]}<local-user>';
      return '${m[3]}<local-user>';
    });
    out = out.replaceAll(_ipv4Pattern, '<ip>');
    out = _redactIpv6(out);
    return out;
  }

  /// Formats [traces] into a paste-able, redacted text summary.
  static String format(
    List<DialTrace> traces, {
    Map<String, String> identifiers = const {},
    Map<String, String> secrets = const {},
    bool scrubFailed = false,
    Err? fallbackError,
    String? fallbackMessage,
    bool includeFallbackWithTraces = false,
    String? appVersion,
    String? platform,
    String? osVersion,
  }) {
    String scrubError(String raw) {
      if (scrubFailed) return _omittedRedactionError;
      return _truncate(
        _singleLine(
          redactText(raw, identifiers: identifiers, secrets: secrets),
        ),
        _maxErrorChars,
      );
    }

    String scrubMeta(String raw) => _truncate(
      _singleLine(
        redactText(
          raw,
          identifiers: identifiers,
          secrets: secrets,
          omitOnShortSecret: false,
        ),
      ),
      _maxErrorChars,
    );

    final latest = traces.isNotEmpty ? traces.first : null;
    final version = latest?.appVersion ?? appVersion ?? '1.0.${BuildData.build}';
    final plat = latest?.platform ?? platform ?? Platform.operatingSystem;
    final os = scrubMeta(
      latest?.osVersion ?? osVersion ?? Platform.operatingSystemVersion,
    );
    final networks = latest == null || latest.networks.isEmpty
        ? 'unknown'
        : latest.networks.map((n) => n.name).join(', ');

    final sb = StringBuffer()
      ..writeln('ServerBox Connection Trace')
      ..writeln('App: $version ($plat)')
      ..writeln('OS: $os')
      ..writeln('Network: $networks');

    final rawFallback = (fallbackMessage?.trim().isNotEmpty ?? false)
        ? fallbackMessage
        : fallbackError?.message;
    if (traces.isEmpty) {
      sb.writeln('');
      sb.writeln('No dial attempts recorded in this session.');
      if (rawFallback != null && rawFallback.trim().isNotEmpty) {
        sb.writeln('Error: ${scrubError(rawFallback)}');
      }
      return sb.toString().trimRight();
    }
    if (includeFallbackWithTraces &&
        rawFallback != null &&
        rawFallback.trim().isNotEmpty) {
      sb
        ..writeln('')
        ..writeln('Displayed error: ${scrubError(rawFallback)}');
    }

    for (var i = 0; i < traces.length; i++) {
      final t = traces[i];
      final status = t.succeeded ? 'OK' : 'FAILED';
      final ts = t.timestamp.toUtc().toIso8601String();
      final net = t.networks.isEmpty
          ? 'unknown'
          : t.networks.map((n) => n.name).join(',');
      sb
        ..writeln('')
        ..writeln(
          '#${i + 1} $ts | $status | mode=${t.mode.name} | total=${t.totalDurationMs}ms | net=$net',
        );

      for (final a in t.attempts) {
        final chainLabel = a.hops.isNotEmpty
            ? a.hops.map((h) => h.kind.name).join(' -> ')
            : (a.destinationKind?.name ?? 'unknown');
        if (a.succeeded) {
          sb.writeln(
            '  attempt ${a.routeIndex + 1} ($chainLabel): OK ${a.durationMs}ms',
          );
        } else if (a.verifiedOnly) {
          sb.writeln(
            '  attempt ${a.routeIndex + 1} ($chainLabel): VERIFIED ${a.durationMs}ms',
          );
        } else if (a.cancelled) {
          sb.writeln(
            '  attempt ${a.routeIndex + 1} ($chainLabel): CANCELLED ${a.durationMs}ms',
          );
        } else {
          final failLoc = switch ((a.failingHopPosition, a.failingStage)) {
            (final pos?, final stage?) => ' at hop $pos (${stage.name})',
            (final pos?, null) => ' at hop $pos',
            (null, final stage?) => ' (${stage.name})',
            (null, null) => '',
          };
          final cls = a.failureClass != null ? ' [${a.failureClass!.name}]' : '';
          sb.writeln(
            '  attempt ${a.routeIndex + 1} ($chainLabel): FAILED$failLoc$cls ${a.durationMs}ms',
          );
        }
        for (final h in a.hops) {
          final timings = _formatTimings(h);
          final suffix = timings.isEmpty ? '' : ' ($timings)';
          final errText = h.error != null ? ' - ${scrubError(h.error!)}' : '';
          final stageTag = h.failedStage != null ? ' [${h.failedStage!.name}]' : '';
          sb.writeln(
            '    hop ${h.position}: ${h.kind.name} ${h.outcome.name}$stageTag$suffix$errText',
          );
        }
        if (!a.succeeded &&
            !a.verifiedOnly &&
            !a.cancelled &&
            a.error != null &&
            !a.hops.any((h) => h.error != null)) {
          sb.writeln('    error: ${scrubError(a.error!)}');
        }
      }
    }

    return sb.toString().trimRight();
  }

  static String _formatTimings(DialHopTrace h) {
    final parts = <String>[];
    if (h.transportMs != null) parts.add('transport=${h.transportMs}ms');
    if (h.verifyMs != null) parts.add('verify=${h.verifyMs}ms');
    if (h.authMs != null) parts.add('auth=${h.authMs}ms');
    return parts.join(', ');
  }

  static String _substituteCaseInsensitive(
    String text,
    Map<String, String> identifiers,
  ) {
    final lowerMap = <String, String>{};
    for (final entry in identifiers.entries) {
      lowerMap.putIfAbsent(entry.key.toLowerCase(), () => entry.value);
    }
    if (lowerMap.isEmpty) return text;
    final keys = lowerMap.keys.toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    final pattern = RegExp(
      keys.map(RegExp.escape).join('|'),
      caseSensitive: false,
    );
    return text.replaceAllMapped(
      pattern,
      (m) => lowerMap[m[0]!.toLowerCase()] ?? m[0]!,
    );
  }

  static String _redactIpv6(String text) =>
      text.replaceAllMapped(_ipv6CandidatePattern, (m) {
        final raw = m[0]!;
        if (_isValidIpv6(raw)) return '<ip>';
        // Strip a single trailing `:` (e.g. `2001:db8::1: connection refused`).
        if (raw.endsWith(':') && !raw.endsWith('::')) {
          final trimmed = raw.substring(0, raw.length - 1);
          if (_isValidIpv6(trimmed)) return '<ip>:';
        }
        // Handle `fe80::1:22` where a `:port` suffix was absorbed as the last
        // group of a compressed IPv6 address.
        if (raw.contains('::') && !raw.contains('%')) {
          final lastColon = raw.lastIndexOf(':');
          if (lastColon > 1 && raw[lastColon - 1] != ':') {
            final hostPart = raw.substring(0, lastColon);
            final portPart = raw.substring(lastColon + 1);
            if (portPart.isNotEmpty &&
                RegExp(r'^\d{1,5}$').hasMatch(portPart) &&
                _isValidIpv6(hostPart)) {
              return '<ip>:$portPart';
            }
          }
        }
        return raw;
      });

  static String _redactUrlAuthority(Match m) {
    final scheme = m[1]!;
    final rawUserInfoWithAt = m[2];
    final hostPort = m[3]!;
    final String userInfo;
    if (rawUserInfoWithAt != null) {
      final rawUserInfo = rawUserInfoWithAt.substring(
        0,
        rawUserInfoWithAt.length - 1,
      );
      userInfo = rawUserInfo.contains(':') ? '<user>:<secret>@' : '<user>@';
    } else {
      userInfo = '';
    }

    if (hostPort.isEmpty) return '$scheme$userInfo';

    if (hostPort.startsWith('[')) {
      final close = hostPort.indexOf(']');
      if (close > 0) {
        final inner = hostPort.substring(1, close);
        final tail = hostPort.substring(close + 1);
        final port = RegExp(r'^:\d{1,5}$').hasMatch(tail) ? tail : '';
        final maskedHost = _knownPlaceholderPattern.hasMatch(inner)
            ? '[$inner]'
            : '[<ip>]';
        return '$scheme$userInfo$maskedHost$port';
      }
      return '$scheme$userInfo<host>';
    }

    final portMatch = _hostPortSuffixPattern.firstMatch(hostPort);
    final rawHost = portMatch != null ? portMatch[1]! : hostPort;
    final port = portMatch != null ? portMatch[2]! : '';
    final String maskedHost;
    if (_knownPlaceholderPattern.hasMatch(rawHost)) {
      maskedHost = rawHost;
    } else if (_isFullIpv4(rawHost)) {
      maskedHost = '<ip>';
    } else {
      maskedHost = '<host>';
    }
    return '$scheme$userInfo$maskedHost$port';
  }

  static bool _isFullIpv4(String raw) {
    final match = _ipv4Pattern.firstMatch(raw);
    return match != null && match.start == 0 && match.end == raw.length;
  }

  static bool _isValidIpv6(String raw) {
    final pct = raw.indexOf('%');
    final addr = pct >= 0 ? raw.substring(0, pct) : raw;
    if (addr == '::') return false;
    final parsed = InternetAddress.tryParse(addr);
    return parsed != null && parsed.type == InternetAddressType.IPv6;
  }

  static ({
    Map<String, String> identifiers,
    Map<String, String> secrets,
    bool scrubFailed,
  })
  _collectStoredRedactions() {
    var coreFailed = false;

    T readCore<T>(bool registered, T Function() read, T fallback, String label) {
      if (!registered) return fallback;
      try {
        return read();
      } catch (e, s) {
        coreFailed = true;
        Loggers.app.warning('DialTraceExporter: $label read failed', e, s);
        return fallback;
      }
    }

    T readOptional<T>(
      bool registered,
      T Function() read,
      T fallback,
      String label,
    ) {
      if (!registered) return fallback;
      try {
        return read();
      } catch (e, s) {
        coreFailed = true;
        Loggers.app.warning('DialTraceExporter: $label read failed', e, s);
        return fallback;
      }
    }

    final servers = readCore(
      getIt.isRegistered<ServerStore>(),
      () => Stores.server.fetch(),
      const <Spi>[],
      'ServerStore',
    );
    final nodes = readCore(
      getIt.isRegistered<NodeStore>(),
      () => Stores.node.fetch(),
      const <Node>[],
      'NodeStore',
    );
    final credentials = readCore(
      getIt.isRegistered<CredentialStore>(),
      () => Stores.credential.fetch(),
      const <route.Credential>[],
      'CredentialStore',
    );
    final privateKeys = readCore(
      getIt.isRegistered<PrivateKeyStore>(),
      () => Stores.key.fetch(),
      const <PrivateKeyInfo>[],
      'PrivateKeyStore',
    );
    final bmcTargets = readOptional(
      getIt.isRegistered<BmcTargetStore>(),
      () => Stores.bmcTarget.fetch(),
      const <BmcTarget>[],
      'BmcTargetStore',
    );
    final bmcCredentials = readOptional(
      getIt.isRegistered<BmcCredentialStore>(),
      () => Stores.bmcCredential.fetch(),
      const <BmcCredential>[],
      'BmcCredentialStore',
    );
    final tailscaleAccounts = readOptional(
      getIt.isRegistered<TailscaleAccountStore>(),
      () => Stores.tailscaleAccount.fetch(),
      const <TailscaleAccount>[],
      'TailscaleAccountStore',
    );
    final cfTokens = readOptional(
      getIt.isRegistered<CloudflareTokenStore>(),
      () => Stores.cloudflareToken.allRecords(),
      const <CloudflareAccessTokenRecord>[],
      'CloudflareTokenStore',
    );
    final keyPassphrases = readOptional(
      getIt.isRegistered<KeyPassphraseStore>(),
      () => Stores.keyPassphrase.getAllMapTyped<String>().values,
      const <String>[],
      'KeyPassphraseStore',
    );
    final sudoPasswords = readOptional(
      getIt.isRegistered<SudoPasswordStore>(),
      () => Stores.sudoPassword.getAllMapTyped<String>().values,
      const <String>[],
      'SudoPasswordStore',
    );

    final identifiers = collectIdentifiers(
      servers: servers,
      nodes: nodes,
      credentials: credentials,
      bmcTargets: bmcTargets,
      bmcCredentials: bmcCredentials,
      tailscaleAccounts: tailscaleAccounts,
      tailscaleStates: TailscaleManager.shared.currentStates,
      privateKeys: privateKeys,
    );
    final secrets = collectSecrets(
      credentials: credentials,
      privateKeys: privateKeys,
      tailscaleAccounts: tailscaleAccounts,
      cloudflareTokens: cfTokens,
      bmcCredentials: bmcCredentials,
      keyPassphrases: keyPassphrases,
      sudoPasswords: sudoPasswords,
    );
    return (
      identifiers: identifiers,
      secrets: secrets,
      scrubFailed: coreFailed,
    );
  }

  static String _singleLine(String raw) => raw
      .replaceAll(RegExp(r'[\r\n\t]+'), ' ')
      .replaceAll(RegExp(r' {2,}'), ' ')
      .trim();

  static String _truncate(String s, int max) =>
      s.length <= max ? s : '${s.substring(0, max - 1)}…';
}
