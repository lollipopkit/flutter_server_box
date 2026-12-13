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

  final String id;
  final String version;
  final String title;
  final String? description;
  final String downloadUrl;
  final String? sha256;
  final String? signedBy;
  final List<String> permissions;

  const PluginCatalogEntry({
    required this.id,
    required this.version,
    required this.title,
    required this.downloadUrl,
    this.description,
    this.sha256,
    this.signedBy,
    this.permissions = const [],
  });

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
    final resolvedUrl = rawUrl is String && rawUrl.trim().isNotEmpty
        ? baseUri.resolve(rawUrl.trim())
        : baseUri.resolve('$id.fsba');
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

    return PluginCatalogEntry(
      id: id,
      version: version.trim(),
      title: title,
      description: description,
      downloadUrl: resolvedUrl.toString(),
      sha256: normalizedSha,
      signedBy: signedBy,
      permissions: perms,
    );
  }

  static String? _localized(Object? field, String locale) {
    if (field is String && field.isNotEmpty) return field;
    if (field is Map) {
      final exact = field[locale];
      if (exact is String && exact.isNotEmpty) return exact;
      final lang = locale.split(RegExp(r'[-_]')).first;
      final base = field[lang];
      if (base is String && base.isNotEmpty) return base;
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

  /// Downloads and parses a remote catalog index using [PluginService]'s
  /// bounded streaming HTTP client, resolving relative download URLs against
  /// the post-redirect final URI.
  static Future<List<PluginCatalogEntry>> fetch(
    PluginService service,
    String catalogUrl, {
    String locale = 'en',
  }) async {
    final res = await service.downloadBoundedWithUri(
      catalogUrl,
      maxBytes: maxCatalogBytes,
    );
    return parseBytes(res.bytes, res.finalUri, locale: locale);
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
    for (final item in rawList) {
      if (out.length >= maxEntries) break;
      if (item is! Map) continue;
      final entry = PluginCatalogEntry.tryParse(
        item.cast<String, Object?>(),
        baseUri,
        locale: locale,
      );
      if (entry != null && seen.add(entry.id)) {
        out.add(entry);
      }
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
