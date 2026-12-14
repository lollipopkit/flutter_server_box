import 'package:fl_lib/fl_lib.dart';
import 'package:meta/meta.dart';

/// Cached Cloudflare Access session token stored locally on this device.
///
/// Never synced or exported in backups: Access sessions are short-lived and
/// bound to this device's browser sign-in.
@immutable
final class CloudflareAccessTokenRecord {
  const CloudflareAccessTokenRecord({
    required this.appHostname,
    required this.authDomain,
    required this.aud,
    required this.appToken,
    this.orgToken = '',
    this.expiresAtSec,
    required this.savedAtMs,
  });

  /// Application hostname from verified Access metadata (may be a wildcard
  /// such as `*.example.com`).
  final String appHostname;
  final String authDomain;
  final String aud;
  final String appToken;
  final String orgToken;

  /// Unix epoch seconds from JWT `exp` claim, when present.
  final int? expiresAtSec;
  final int savedAtMs;

  DateTime? get expiresAt => expiresAtSec == null
      ? null
      : DateTime.fromMillisecondsSinceEpoch(expiresAtSec! * 1000, isUtc: true);

  /// Whether the token is expired (or within [margin] of expiry).
  bool isExpired({
    DateTime? now,
    Duration margin = const Duration(seconds: 30),
  }) {
    final exp = expiresAt;
    if (exp == null) return false;
    final current = (now ?? DateTime.now()).toUtc();
    return !exp.isAfter(current.add(margin));
  }

  Map<String, dynamic> toJson() => {
    'appHostname': appHostname,
    'authDomain': authDomain,
    'aud': aud,
    'appToken': appToken,
    if (orgToken.isNotEmpty) 'orgToken': orgToken,
    if (expiresAtSec != null) 'expiresAtSec': expiresAtSec,
    'savedAtMs': savedAtMs,
  };

  static CloudflareAccessTokenRecord? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    final appHostname = raw['appHostname'];
    final authDomain = raw['authDomain'];
    final aud = raw['aud'];
    final appToken = raw['appToken'];
    if (appHostname is! String ||
        appHostname.isEmpty ||
        authDomain is! String ||
        aud is! String ||
        appToken is! String ||
        appToken.isEmpty) {
      return null;
    }
    final orgToken = raw['orgToken'] is String ? raw['orgToken'] as String : '';
    final expiresAtSec = raw['expiresAtSec'] is int
        ? raw['expiresAtSec'] as int
        : null;
    final savedAtMs = raw['savedAtMs'] is int ? raw['savedAtMs'] as int : 0;
    return CloudflareAccessTokenRecord(
      appHostname: appHostname,
      authDomain: authDomain,
      aud: aud,
      appToken: appToken,
      orgToken: orgToken,
      expiresAtSec: expiresAtSec,
      savedAtMs: savedAtMs,
    );
  }

  @override
  String toString() =>
      'CloudflareAccessTokenRecord(app=$appHostname, authDomain=$authDomain, '
      'expiresAt=$expiresAtSec)';
}

/// Device-local encrypted store for Cloudflare Access session tokens (#2130).
///
/// Lives in the encrypted SQLite `kv` table under its own store name and is
/// intentionally excluded from `SyncedStores`, `SyncCategory`, `BackupArchive`,
/// and `Stores.lastModTime`.
class CloudflareTokenStore extends SqliteStore {
  CloudflareTokenStore([super.storeName = 'cloudflare_access_token'])
    : super(
        updateLastUpdateTsOnSet: false,
        updateLastUpdateTsOnRemove: false,
        updateLastUpdateTsOnClear: false,
      );

  static const _appPrefix = 'app:';
  static const _hostPrefix = 'host:';

  /// Normalizes a hostname or URL to a lowercase bare host without port or
  /// trailing dot.
  static String normalizeHost(String raw) {
    var text = raw.trim().toLowerCase();
    if (text.isEmpty) return '';
    if (text.contains('://')) {
      final parsed = Uri.tryParse(text);
      if (parsed != null && parsed.host.isNotEmpty) {
        text = parsed.host.toLowerCase();
      }
    } else {
      final slash = text.indexOf('/');
      if (slash >= 0) text = text.substring(0, slash);
      if (!text.startsWith('[')) {
        final colon = text.indexOf(':');
        if (colon >= 0) text = text.substring(0, colon);
      }
    }
    while (text.endsWith('.')) {
      text = text.substring(0, text.length - 1);
    }
    return text;
  }

  /// Whether [host] matches an Access application [pattern] (exact match or
  /// Cloudflare wildcard such as `*.example.com` matching `ssh.example.com`).
  static bool matchesAppHostname(String host, String pattern) {
    final h = normalizeHost(host);
    final p = normalizeHost(pattern);
    if (h.isEmpty || p.isEmpty) return false;
    if (h == p) return true;
    if (p.startsWith('*.')) {
      final suffix = p.substring(1); // '.example.com'
      return h.endsWith(suffix) && h.length > suffix.length;
    }
    return false;
  }

  /// Returns a valid (non-expired) cached token for [host], or null.
  CloudflareAccessTokenRecord? tokenForHost(String host, {DateTime? now}) {
    final norm = normalizeHost(host);
    if (norm.isEmpty) return null;

    // 1. Direct host -> app mapping recorded during login.
    final mappedApp = get<String>('$_hostPrefix$norm');
    if (mappedApp != null && mappedApp.isNotEmpty) {
      final rec = _readApp(mappedApp);
      if (rec != null && !rec.isExpired(now: now)) return rec;
    }

    // 2. Exact match on app hostname.
    final exact = _readApp(norm);
    if (exact != null && !exact.isExpired(now: now)) return exact;

    // 3. Wildcard match among cached Access apps (prefer longest matching suffix).
    CloudflareAccessTokenRecord? best;
    for (final rec in allRecords()) {
      if (rec.isExpired(now: now)) continue;
      if (!matchesAppHostname(norm, rec.appHostname)) continue;
      if (best == null || rec.appHostname.length > best.appHostname.length) {
        best = rec;
      }
    }
    return best;
  }

  /// Stores a freshly minted token for [appHostname] and associates [forHost]
  /// with it when provided.
  bool saveToken({
    required String appHostname,
    required String authDomain,
    required String aud,
    required String appToken,
    String orgToken = '',
    int? expiresAtSec,
    String? forHost,
  }) {
    final appKey = normalizeHost(appHostname);
    if (appKey.isEmpty || appToken.isEmpty) return false;
    final rec = CloudflareAccessTokenRecord(
      appHostname: appKey,
      authDomain: authDomain.trim().toLowerCase(),
      aud: aud.trim(),
      appToken: appToken,
      orgToken: orgToken,
      expiresAtSec: expiresAtSec,
      savedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    final ok = set('$_appPrefix$appKey', rec.toJson());
    if (!ok) return false;
    if (forHost != null) {
      final normHost = normalizeHost(forHost);
      if (normHost.isNotEmpty && normHost != appKey) {
        set('$_hostPrefix$normHost', appKey);
      }
    }
    return true;
  }

  /// Removes any cached token matching [host] (for example after Access
  /// rejects a revoked token or when the user signs out).
  void forgetForHost(String host) {
    final norm = normalizeHost(host);
    if (norm.isEmpty) return;
    final mappedApp = get<String>('$_hostPrefix$norm');
    if (mappedApp != null && mappedApp.isNotEmpty) {
      forgetApp(mappedApp);
    }
    forgetApp(norm);
    for (final rec in allRecords()) {
      if (matchesAppHostname(norm, rec.appHostname)) {
        forgetApp(rec.appHostname);
      }
    }
    remove('$_hostPrefix$norm');
  }

  /// Removes a cached token by [appHostname] and any host mappings pointing to it.
  void forgetApp(String appHostname) {
    final appKey = normalizeHost(appHostname);
    if (appKey.isEmpty) return;
    remove('$_appPrefix$appKey');
    for (final k in keys().toList()) {
      if (k.startsWith(_hostPrefix) && get<String>(k) == appKey) {
        remove(k);
      }
    }
  }

  /// All stored token records (including expired ones).
  List<CloudflareAccessTokenRecord> allRecords() {
    final out = <CloudflareAccessTokenRecord>[];
    for (final k in keys()) {
      if (!k.startsWith(_appPrefix)) continue;
      final rec = CloudflareAccessTokenRecord.tryFromJson(
        get<Map<Object?, Object?>>(k),
      );
      if (rec != null) out.add(rec);
    }
    return out;
  }

  CloudflareAccessTokenRecord? _readApp(String appKey) =>
      CloudflareAccessTokenRecord.tryFromJson(
        get<Map<Object?, Object?>>('$_appPrefix$appKey'),
      );
}
