import 'package:fl_lib/fl_lib.dart';
import 'package:meta/meta.dart';
import 'package:server_box/data/model/route/node.dart' show CloudflareNode;
import 'package:sqlite3/sqlite3.dart';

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
    this.expiresAtSec,
    required this.savedAtMs,
  });

  /// Application hostname from verified Access metadata (may be a wildcard
  /// such as `*.example.com`).
  final String appHostname;
  final String authDomain;
  final String aud;
  final String appToken;

  /// Unix epoch seconds from JWT `exp` claim, when present.
  final int? expiresAtSec;
  final int savedAtMs;

  DateTime? get expiresAt => expiresAtSec == null
      ? null
      : DateTime.fromMillisecondsSinceEpoch(expiresAtSec! * 1000, isUtc: true);

  /// How long before its expiry a token stops being handed out.
  static const expiryMargin = Duration(seconds: 30);

  /// Whether the token is expired (or within [margin] of expiry).
  bool isExpired({
    DateTime? now,
    Duration margin = expiryMargin,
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
    final expiresAtSec = raw['expiresAtSec'] is int
        ? raw['expiresAtSec'] as int
        : null;
    final savedAtMs = raw['savedAtMs'] is int ? raw['savedAtMs'] as int : 0;
    return CloudflareAccessTokenRecord(
      appHostname: appHostname,
      authDomain: authDomain,
      aud: aud,
      appToken: appToken,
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

  /// Moves on every token saved in this process, so a server that failed for
  /// want of one knows when to try again (`CloudflareAccessErr.tokenRevision`).
  int get revision => _revision;
  var _revision = 0;
  static const _hostPrefix = 'host:';

  /// Normalizes a hostname or URL to a lowercase bare host without port or
  /// trailing dot.
  static String normalizeHost(String raw) =>
      CloudflareNode.normalizeHostname(raw);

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

    // 1. Direct host -> app mapping recorded during login. The host's own
    // app expired is no reason to try another's.
    final mappedApp = get<String>('$_hostPrefix$norm');
    if (mappedApp != null && mappedApp.isNotEmpty) {
      final rec = _readApp(mappedApp);
      if (rec != null) return rec.isExpired(now: now) ? null : rec;
    }

    // 2. Exact match on app hostname.
    final exact = _readApp(norm);
    if (exact != null) return exact.isExpired(now: now) ? null : exact;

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

  /// The valid token saved for the Access app [appHostname] itself.
  CloudflareAccessTokenRecord? tokenForApp(String appHostname, {DateTime? now}) {
    final rec = _readApp(normalizeHost(appHostname));
    return rec == null || rec.isExpired(now: now) ? null : rec;
  }

  /// Stores a freshly minted token for [appHostname] and associates [forHost]
  /// with it when provided. False when any of it was not written.
  bool saveToken({
    required String appHostname,
    required String authDomain,
    required String aud,
    required String appToken,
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
      expiresAtSec: expiresAtSec,
      savedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    // All of it or none: a token without its binding would leave an older
    // binding to win.
    try {
      SqliteStore.transact(() {
        if (!set('$_appPrefix$appKey', rec.toJson())) throw const _NotWritten();
        // A host named like an exact app is that app's.
        if (!appKey.startsWith('*.') && !remove('$_hostPrefix$appKey')) {
          throw const _NotWritten();
        }
        if (forHost != null && !_bindHost(forHost, appKey)) {
          throw const _NotWritten();
        }
      });
    } on _NotWritten {
      return false;
    } on SqliteException catch (e, s) {
      Loggers.app.warning('Failed to persist Cloudflare token for $appKey', e, s);
      return false;
    }
    _revision++;
    return true;
  }

  /// Records that [host] is protected by the Access app [appHostname]. False
  /// when the binding was not written.
  bool bindHost(String host, String appHostname) {
    if (!_bindHost(host, appHostname)) return false;
    _revision++;
    return true;
  }

  bool _bindHost(String host, String appHostname) {
    final normHost = normalizeHost(host);
    final appKey = normalizeHost(appHostname);
    if (normHost.isEmpty || appKey.isEmpty) return false;
    // The host's own app needs no binding, and an older one would win.
    return normHost == appKey
        ? remove('$_hostPrefix$normHost')
        : set('$_hostPrefix$normHost', appKey);
  }

  /// Whether [rec] is known to be [host]'s own app (its exact hostname or a
  /// recorded binding), not only a wildcard that happens to match.
  bool isBoundTo(String host, CloudflareAccessTokenRecord rec) {
    final norm = normalizeHost(host);
    return norm == rec.appHostname ||
        get<String>('$_hostPrefix$norm') == rec.appHostname;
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

/// Rolls a [CloudflareTokenStore.saveToken] back.
final class _NotWritten implements Exception {
  const _NotWritten();
}
