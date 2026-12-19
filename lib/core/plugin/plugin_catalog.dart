import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:server_box/core/plugin/plugin_service.dart';

/// Single plugin entry offered by a static `.fsba` catalog JSON index.
final class PluginCatalogEntry {
  /// Matches `sbm_app_runtime::package::Manifest::validate` (`publisher.name`).
  static final _idPattern = RegExp(
    r'^[a-z][a-z0-9_]{1,23}\.[a-z][a-z0-9_]{0,23}$',
  );
  static final _sha256Pattern = RegExp(r'^[0-9a-fA-F]{64}$');
  static const _knownHosts = <String>{'app', 'monitor'};

  final String id;
  final String version;
  final String title;
  final String? description;
  final String downloadUrl;
  final String? sha256;
  final String? signedBy;
  final String glyph;
  final String tone;
  final List<String> os;
  final List<String> hosts;
  final String kind;
  final int? size;
  final List<String> permissions;

  const PluginCatalogEntry({
    required this.id,
    required this.version,
    required this.title,
    required this.downloadUrl,
    this.description,
    this.sha256,
    this.signedBy,
    this.glyph = 'extension',
    this.tone = 'sky',
    this.os = const [],
    this.hosts = const [],
    this.kind = 'wasm',
    this.size,
    this.permissions = const [],
  });

  bool supportsHost(String host) {
    if (hosts.isNotEmpty) return hosts.contains(host);
    return switch (host) {
      'monitor' => true,
      'app' => kind == 'wasm',
      _ => false,
    };
  }

  bool get hasTrustedFirstPartyClaim =>
      signedBy != null && PluginCatalog.trustedFirstPartyKeys.contains(signedBy);

  /// Parses an entry from a static catalog JSON index, rejecting invalid IDs,
  /// malformed SHA-256 digests, and HTTPS->HTTP download URL downgrades.
  static PluginCatalogEntry? tryParse(
    Map<String, Object?> raw,
    Uri baseUri, {
    String locale = 'en',
  }) {
    final id = raw['id'];
    final version = raw['version'];
    if (id is! String || !_idPattern.hasMatch(id)) return null;
    if (version is! String || version.trim().isEmpty) return null;

    final rawSha = raw['sha256'];
    String? normalizedSha;
    if (rawSha != null) {
      if (rawSha is! String || !_sha256Pattern.hasMatch(rawSha.trim())) {
        return null;
      }
      normalizedSha = rawSha.trim().toLowerCase();
    }

    final manifest = raw['manifest'] is Map
        ? (raw['manifest'] as Map).cast<String, Object?>()
        : const <String, Object?>{};

    final title =
        _localized(raw['title'], locale) ??
        _localized(manifest['title'], locale) ??
        id;
    final description =
        _localized(raw['description'], locale) ??
        _localized(manifest['description'], locale);

    final rawUrl = raw['url'] ?? raw['downloadUrl'];
    final Uri resolvedUrl;
    try {
      resolvedUrl = rawUrl is String && rawUrl.trim().isNotEmpty
          ? baseUri.resolve(rawUrl.trim())
          : baseUri.resolve('$id.fsba');
    } on FormatException {
      return null;
    }
    if ((resolvedUrl.scheme != 'http' && resolvedUrl.scheme != 'https') ||
        resolvedUrl.host.isEmpty) {
      return null;
    }
    if (baseUri.scheme == 'https' && resolvedUrl.scheme != 'https') {
      return null;
    }

    final rawPerms = raw['permissions'] ?? manifest['permissions'];
    final perms = rawPerms is List
        ? [for (final p in rawPerms) if (p is String) p]
        : const <String>[];

    final rawSigner = raw['signedBy'] ?? raw['signed_by'];
    final signedBy = rawSigner is String && rawSigner.trim().isNotEmpty
        ? rawSigner.trim()
        : null;

    final rawGlyph = raw['glyph'] ?? manifest['glyph'];
    final glyph = rawGlyph is String && rawGlyph.trim().isNotEmpty
        ? rawGlyph.trim()
        : 'extension';

    final rawTone = raw['tone'] ?? manifest['tone'];
    final tone = rawTone is String && rawTone.trim().isNotEmpty
        ? rawTone.trim()
        : 'sky';

    final rawOs = raw['os'] ?? manifest['os'];
    final os = rawOs is List
        ? [for (final o in rawOs) if (o is String && o.isNotEmpty) o]
        : const <String>[];

    final rawKind = raw['kind'] ?? manifest['kind'];
    final kind = rawKind is String && rawKind.trim().isNotEmpty
        ? rawKind.trim()
        : 'wasm';

    final rawHosts = raw['hosts'] ?? manifest['hosts'];
    final hosts = <String>[];
    if (rawHosts != null) {
      if (rawHosts is! List) return null;
      final seenHosts = <String>{};
      for (final h in rawHosts) {
        if (h is! String || !_knownHosts.contains(h) || !seenHosts.add(h)) {
          return null;
        }
        hosts.add(h);
      }
    }

    final rawSize = raw['size'];
    final size = rawSize is int && rawSize > 0 ? rawSize : null;

    return PluginCatalogEntry(
      id: id,
      version: version.trim(),
      title: title,
      description: description,
      downloadUrl: resolvedUrl.toString(),
      sha256: normalizedSha,
      signedBy: signedBy,
      glyph: glyph,
      tone: tone,
      os: os,
      hosts: hosts,
      kind: kind,
      size: size,
      permissions: perms,
    );
  }

  static String? _localized(Object? field, String locale) {
    if (field is String && field.isNotEmpty) return field;
    if (field is Map) {
      final norm = locale.trim().replaceAll('_', '-').toLowerCase();
      if (norm.isNotEmpty) {
        for (final entry in field.entries) {
          final k = entry.key;
          final v = entry.value;
          if (k is String &&
              v is String &&
              v.isNotEmpty &&
              k.replaceAll('_', '-').toLowerCase() == norm) {
            return v;
          }
        }
        if (norm == 'zh-hk' || norm == 'zh-mo' || norm.startsWith('zh-hant')) {
          for (final entry in field.entries) {
            final k = entry.key;
            final v = entry.value;
            if (k is String &&
                v is String &&
                v.isNotEmpty &&
                k.replaceAll('_', '-').toLowerCase() == 'zh-tw') {
              return v;
            }
          }
        }
        final lang = norm.split('-').first;
        for (final entry in field.entries) {
          final k = entry.key;
          final v = entry.value;
          if (k is String &&
              v is String &&
              v.isNotEmpty &&
              k.toLowerCase() == lang) {
            return v;
          }
        }
      }
      final en = field['en'];
      if (en is String && en.isNotEmpty) return en;
      for (final v in field.values) {
        if (v is String && v.isNotEmpty) return v;
      }
    }
    return null;
  }
}

final class _Semver implements Comparable<_Semver> {
  static final _digits = RegExp(r'^[0-9]+$');

  final List<int> core;
  final List<String> prerelease;

  const _Semver(this.core, this.prerelease);

  static _Semver? tryParse(String raw) {
    final trimmed = raw.trim().replaceFirst(RegExp(r'^[vV]'), '');
    if (trimmed.isEmpty) return null;
    // Strip optional +build metadata per SemVer 2.0.0.
    final withoutBuild = trimmed.split('+').first;
    final dashIdx = withoutBuild.indexOf('-');
    final coreStr = dashIdx == -1
        ? withoutBuild
        : withoutBuild.substring(0, dashIdx);
    final preStr = dashIdx == -1 ? '' : withoutBuild.substring(dashIdx + 1);

    final parts = coreStr.split('.');
    if (parts.isEmpty || parts.length > 3) return null;
    final nums = <int>[0, 0, 0];
    for (var i = 0; i < parts.length; i++) {
      if (!_digits.hasMatch(parts[i])) return null;
      nums[i] = int.parse(parts[i]);
    }
    final pre = preStr.isEmpty ? const <String>[] : preStr.split('.');
    if (pre.any((p) => p.isEmpty)) return null;
    return _Semver(nums, pre);
  }

  @override
  int compareTo(_Semver other) {
    for (var i = 0; i < 3; i++) {
      if (core[i] != other.core[i]) return core[i].compareTo(other.core[i]);
    }
    if (prerelease.isEmpty && other.prerelease.isEmpty) return 0;
    if (prerelease.isEmpty) return 1; // release > pre-release
    if (other.prerelease.isEmpty) return -1;
    final len = prerelease.length < other.prerelease.length
        ? prerelease.length
        : other.prerelease.length;
    for (var i = 0; i < len; i++) {
      final a = prerelease[i];
      final b = other.prerelease[i];
      if (a == b) continue;
      final aNum = _digits.hasMatch(a);
      final bNum = _digits.hasMatch(b);
      if (aNum && bNum) return int.parse(a).compareTo(int.parse(b));
      if (aNum != bNum) return aNum ? -1 : 1; // numeric < non-numeric
      return a.compareTo(b);
    }
    return prerelease.length.compareTo(other.prerelease.length);
  }
}

/// Parses static `.fsba` catalog JSON indices, verifies downloaded packages
/// against declared digests, and compares SemVer 2.0.0 versions for updates.
final class PluginCatalog {
  static const maxCatalogBytes = 2 * 1024 * 1024;
  static const maxEntries = 200;

  /// First-party Ed25519 key IDs trusted for official catalog entries (must
  /// stay aligned with `crates/sbm_app_runtime/src/sign.rs`).
  static const trustedFirstPartyKeys = <String>{'serverbox-2026'};

  /// Chooses the base URI for resolving relative `.fsba` links in a catalog
  /// index. Same-origin redirects (e.g. canonical directory or HTTP->HTTPS)
  /// advance the base URI, while cross-origin redirects to signed object
  /// storage (e.g. GitHub Releases -> `release-assets.githubusercontent.com`)
  /// keep [initialUri] so relative filenames resolve back through the release
  /// endpoint instead of dropping SAS query parameters.
  static Uri resolveBaseUri(Uri initialUri, Uri finalUri) {
    final sameHost =
        finalUri.host.toLowerCase() == initialUri.host.toLowerCase() &&
        finalUri.port == initialUri.port;
    if (sameHost && !finalUri.hasQuery) {
      return finalUri;
    }
    return initialUri;
  }

  /// Downloads and parses a remote catalog index using [PluginService]'s
  /// bounded streaming HTTP client.
  static Future<List<PluginCatalogEntry>> fetch(
    PluginService service,
    String catalogUrl, {
    String locale = 'en',
    bool requireOfficialSignature = false,
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final initialUri = Uri.parse(catalogUrl.trim());
    final res = await service.downloadBoundedWithUri(
      catalogUrl,
      maxBytes: maxCatalogBytes,
      timeout: timeout,
    );
    final baseUri = resolveBaseUri(initialUri, res.finalUri);
    return parseBytes(
      res.bytes,
      baseUri,
      locale: locale,
      requireOfficialSignature: requireOfficialSignature,
    );
  }

  /// Tries each catalog URL in order (e.g. primary CDN then GitHub Release
  /// fallback) and returns the first set of entries that parses cleanly.
  static Future<({String sourceUrl, List<PluginCatalogEntry> entries})>
  fetchWithFallback(
    PluginService service,
    List<String> catalogUrls, {
    String locale = 'en',
    bool requireOfficialSignature = false,
  }) async {
    if (catalogUrls.isEmpty) {
      throw const FormatException('No catalog URLs provided');
    }
    final perMirrorTimeout = catalogUrls.length > 1
        ? const Duration(seconds: 12)
        : const Duration(seconds: 30);
    Object? lastError;
    StackTrace? lastTrace;
    for (final url in catalogUrls) {
      try {
        final entries = await fetch(
          service,
          url,
          locale: locale,
          requireOfficialSignature: requireOfficialSignature,
          timeout: perMirrorTimeout,
        );
        return (sourceUrl: url, entries: entries);
      } catch (e, st) {
        lastError = e;
        lastTrace = st;
      }
    }
    Error.throwWithStackTrace(lastError!, lastTrace!);
  }

  /// Downloads [entry.downloadUrl] and verifies its SHA-256 digest when
  /// declared in the catalog entry.
  static Future<Uint8List> downloadAndVerify(
    PluginService service,
    PluginCatalogEntry entry,
  ) async {
    final bytes = await service.downloadFsba(entry.downloadUrl);
    final expected = entry.sha256;
    if (expected != null) {
      final actual = crypto.sha256.convert(bytes).toString().toLowerCase();
      if (actual != expected) {
        throw FormatException(
          'SHA-256 mismatch for ${entry.id}: expected $expected, got $actual',
        );
      }
    }
    return bytes;
  }

  static List<PluginCatalogEntry> parseBytes(
    List<int> bytes,
    Uri baseUri, {
    String locale = 'en',
    bool requireOfficialSignature = false,
  }) {
    final decoded = jsonDecode(utf8.decode(bytes));
    final rawList = switch (decoded) {
      {'apps': final List<Object?> items} => items,
      {'plugins': final List<Object?> items} => items,
      final List<Object?> items => items,
      _ => throw const FormatException('Invalid catalog JSON shape'),
    };
    final out = <PluginCatalogEntry>[];
    final seen = <String>{};
    var validSeen = 0;
    for (final item in rawList) {
      if (out.length >= maxEntries) break;
      if (item is! Map) continue;
      final entry = PluginCatalogEntry.tryParse(
        item.cast<String, Object?>(),
        baseUri,
        locale: locale,
      );
      if (entry == null) continue;
      if (requireOfficialSignature &&
          (entry.sha256 == null || !entry.hasTrustedFirstPartyClaim)) {
        continue;
      }
      validSeen += 1;
      if (!entry.supportsHost('app')) continue;
      if (seen.add(entry.id)) {
        out.add(entry);
      }
    }
    if (rawList.isNotEmpty && validSeen == 0) {
      throw const FormatException('Catalog contains no valid plugin entries');
    }
    return out;
  }

  /// Returns `true` when [remote] is strictly newer than [installed] under
  /// SemVer 2.0.0 (`major[.minor[.patch]][-prerelease][+build]`). Unparseable
  /// versions return `false`.
  static bool isUpdateAvailable(String remote, String installed) {
    final r = _Semver.tryParse(remote);
    final l = _Semver.tryParse(installed);
    if (r == null || l == null) return false;
    return r.compareTo(l) > 0;
  }
}
