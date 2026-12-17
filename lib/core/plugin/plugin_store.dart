import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// Thrown when a plugin's store exceeds [PluginStore.maxStoreBytes] or
/// [PluginStore.maxValueBytes].
final class PluginStorageFullException implements Exception {
  final int limitBytes;
  const PluginStorageFullException(this.limitBytes);

  @override
  String toString() => 'Plugin storage limit exceeded ($limitBytes bytes)';
}

/// Single key-value entry returned by [PluginStore.listEntries].
final class PluginStoreEntryData {
  final String key;
  final Uint8List value;
  final int updatedAtMs;
  final int? expiresAtMs;

  const PluginStoreEntryData({
    required this.key,
    required this.value,
    required this.updatedAtMs,
    this.expiresAtMs,
  });
}

/// Current byte usage and hard quota for a plugin store.
final class PluginStoreUsageData {
  final int usedBytes;
  final int maxBytes;

  const PluginStoreUsageData({
    required this.usedBytes,
    required this.maxBytes,
  });
}

final class _StoredValue {
  final Uint8List value;
  final int updatedAtMs;
  final int? expiresAtMs;

  const _StoredValue({
    required this.value,
    required this.updatedAtMs,
    this.expiresAtMs,
  });

  bool isExpired(int nowMs) => expiresAtMs != null && expiresAtMs! <= nowMs;

  Map<String, Object?> toJson() => {
    'v': base64Encode(value),
    'u': updatedAtMs,
    if (expiresAtMs != null) 'e': expiresAtMs,
  };

  static _StoredValue? fromJson(Object? raw) {
    if (raw is! Map<String, Object?>) return null;
    final encoded = raw['v'];
    final updated = raw['u'];
    final expires = raw['e'];
    if (encoded is! String || updated is! int || updated < 0) return null;
    if (expires != null && (expires is! int || expires < 0)) return null;
    try {
      return _StoredValue(
        value: base64Decode(encoded),
        updatedAtMs: updated,
        expiresAtMs: expires as int?,
      );
    } on FormatException {
      return null;
    }
  }
}

/// Per-plugin isolated bucket/key-value store rooted under `<pluginRoot>/store/`.
///
/// Mirrors Monitor's `sbm:app/store` KV semantics (bucket namespaces, arbitrary
/// byte blobs, optional relative TTLs, prefix listing, and hard byte quotas).
/// Server-bound calls pass `scope: serverId` and isolate storage under
/// `<pluginRoot>/store/<pluginId>/<sha256(scope)>.json`, while unscoped calls
/// use `<pluginRoot>/store/<pluginId>.json`.
///
/// Operations on the same `(pluginId, scope)` file are serialized in FIFO order
/// to prevent concurrent load split-brain, torn `.part` rewrites, or stale
/// rollbacks.
final class PluginStore {
  static const defaultBucket = 'default';
  static const maxBucketBytes = 128;
  static const maxKeyBytes = 256;
  static const maxValueBytes = 2 * 1024 * 1024;
  static const defaultMaxStoreBytes = 4 * 1024 * 1024;
  static const maxTtlSecs = 0xFFFFFFFF;
  static const _maxInt64 = 0x7fffffffffffffff;
  static const maxListLimit = 256;
  static const maxListTotalBytes = 4 * 1024 * 1024;
  static const defaultReadTimeout = Duration(seconds: 2);
  static const defaultWriteTimeout = Duration(seconds: 2);

  final Directory _dir;
  final Directory _legacyKvDir;
  final int maxStoreBytes;
  final int maxEncodedBytes;
  final Duration readTimeout;
  final Duration writeTimeout;
  final DateTime Function() _now;
  final Map<String, Map<String, Map<String, _StoredValue>>> _cache = {};
  final Map<String, Future<void>> _queues = {};
  final Map<String, Future<void>> _deleting = {};
  int _tmpSeq = 0;

  PluginStore(
    Directory root, {
    this.maxStoreBytes = defaultMaxStoreBytes,
    int? maxEncodedBytes,
    this.readTimeout = defaultReadTimeout,
    this.writeTimeout = defaultWriteTimeout,
    DateTime Function()? now,
  }) : _dir = Directory('${root.path}/store'),
       _legacyKvDir = Directory('${root.path}/kv'),
       maxEncodedBytes = maxEncodedBytes ?? maxStoreBytes * 2,
       _now = now ?? DateTime.now;

  static bool _validPluginId(String id) =>
      id.isNotEmpty &&
      id.length <= 64 &&
      RegExp(r'^[a-z0-9_]+(\.[a-z0-9_]+)+$').hasMatch(id);

  static bool _hasControlChar(String s) {
    for (var i = 0; i < s.length; i++) {
      final code = s.codeUnitAt(i);
      if (code < 0x20 || (code >= 0x7f && code <= 0x9f)) return true;
    }
    return false;
  }

  static void _validateIdent(String label, String value, int maxBytes) {
    if (value.isEmpty ||
        utf8.encode(value).length > maxBytes ||
        _hasControlChar(value)) {
      throw ArgumentError('invalid$label');
    }
  }

  static void _validatePrefix(String prefix) {
    if (utf8.encode(prefix).length > maxKeyBytes || _hasControlChar(prefix)) {
      throw ArgumentError('invalidPrefix');
    }
  }

  static String? _normalizeScope(String? scope) {
    if (scope == null || scope.isEmpty) return null;
    return sha256.convert(utf8.encode(scope)).toString();
  }

  static String _slotKey(String pluginId, String? scopeHash) =>
      scopeHash == null ? pluginId : '$pluginId/$scopeHash';

  File _fileFor(String pluginId, String? scopeHash) {
    if (!_validPluginId(pluginId)) {
      throw ArgumentError.value(pluginId, 'pluginId', 'Invalid plugin id');
    }
    if (scopeHash == null) {
      return File('${_dir.path}/$pluginId.json');
    }
    return File('${_dir.path}/$pluginId/$scopeHash.json');
  }

  int _nowMs() {
    final ms = _now().millisecondsSinceEpoch;
    return ms < 0 ? 0 : ms;
  }

  /// Runs [action] exclusively for [slotKey] after any active [deletePlugin]
  /// barrier for [pluginId] and all prior operations on [slotKey] finish.
  Future<T> _serialized<T>(
    String pluginId,
    String slotKey,
    Future<T> Function() action, {
    Duration? timeout,
  }) async {
    final deadline = timeout == null ? null : DateTime.now().add(timeout);
    while (true) {
      final deleting = _deleting[pluginId];
      if (deleting == null) break;
      if (deadline != null) {
        final remaining = deadline.difference(DateTime.now());
        if (remaining <= Duration.zero) {
          throw TimeoutException(
            'Plugin store operation timed out waiting for delete',
            timeout,
          );
        }
        await deleting.catchError((_) {}).timeout(remaining);
      } else {
        await deleting.catchError((_) {});
      }
    }

    if (deadline != null && DateTime.now().isAfter(deadline)) {
      throw TimeoutException('Plugin store operation timed out in queue', timeout);
    }

    final prev = _queues[slotKey] ?? Future<void>.value();
    final completer = Completer<T>();
    final next = prev.catchError((_) {}).then((_) async {
      if (deadline != null && DateTime.now().isAfter(deadline)) {
        if (!completer.isCompleted) {
          completer.completeError(
            TimeoutException('Plugin store operation timed out in queue', timeout),
          );
        }
        return;
      }
      try {
        final result = await action();
        if (!completer.isCompleted) completer.complete(result);
      } catch (e, s) {
        if (!completer.isCompleted) completer.completeError(e, s);
      }
    });
    _queues[slotKey] = next;
    unawaited(
      next.whenComplete(() {
        if (identical(_queues[slotKey], next)) {
          _queues.remove(slotKey);
        }
      }),
    );
    if (timeout == null) return completer.future;
    final remaining = deadline!.difference(DateTime.now());
    if (remaining <= Duration.zero) {
      throw TimeoutException('Plugin store operation timed out', timeout);
    }
    return completer.future.timeout(remaining);
  }

  Future<Map<String, Map<String, _StoredValue>>> _load(
    String pluginId,
    String? scopeHash,
  ) async {
    final slot = _slotKey(pluginId, scopeHash);
    final cached = _cache[slot];
    if (cached != null) return cached;
    final file = _fileFor(pluginId, scopeHash);
    try {
      final raw = await file.readAsString();
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, Object?> &&
          decoded['buckets'] is Map<String, Object?>) {
        final rawBuckets = decoded['buckets']! as Map<String, Object?>;
        final buckets = <String, Map<String, _StoredValue>>{};
        for (final bucketEntry in rawBuckets.entries) {
          if (bucketEntry.value is! Map<String, Object?>) continue;
          final rawKeys = bucketEntry.value! as Map<String, Object?>;
          final entries = <String, _StoredValue>{};
          for (final kv in rawKeys.entries) {
            final parsed = _StoredValue.fromJson(kv.value);
            if (parsed != null) entries[kv.key] = parsed;
          }
          if (entries.isNotEmpty) buckets[bucketEntry.key] = entries;
        }
        return _cache[slot] = buckets;
      }
      return _cache[slot] = <String, Map<String, _StoredValue>>{};
    } on FormatException {
      return _cache[slot] = <String, Map<String, _StoredValue>>{};
    } on PathNotFoundException {
      return _cache[slot] = <String, Map<String, _StoredValue>>{};
    }
  }

  static void _purgeExpired(
    Map<String, Map<String, _StoredValue>> buckets,
    int nowMs,
  ) {
    final emptyBuckets = <String>[];
    for (final entry in buckets.entries) {
      entry.value.removeWhere((_, v) => v.isExpired(nowMs));
      if (entry.value.isEmpty) emptyBuckets.add(entry.key);
    }
    for (final b in emptyBuckets) {
      buckets.remove(b);
    }
  }

  static int _entryBytes(String bucket, String key, Uint8List value) =>
      utf8.encode(bucket).length + utf8.encode(key).length + value.length;

  static int _logicalUsedBytes(
    Map<String, Map<String, _StoredValue>> buckets,
    int nowMs,
  ) {
    var total = 0;
    for (final bEntry in buckets.entries) {
      final bLen = utf8.encode(bEntry.key).length;
      for (final kEntry in bEntry.value.entries) {
        if (kEntry.value.isExpired(nowMs)) continue;
        total += bLen + utf8.encode(kEntry.key).length + kEntry.value.value.length;
      }
    }
    return total;
  }

  Future<void> _save(
    String pluginId,
    String? scopeHash,
    Map<String, Map<String, _StoredValue>> buckets,
  ) async {
    final payload = <String, Object?>{
      'v': 1,
      'buckets': {
        for (final bEntry in buckets.entries)
          if (bEntry.value.isNotEmpty)
            bEntry.key: {
              for (final kEntry in bEntry.value.entries)
                kEntry.key: kEntry.value.toJson(),
            },
      },
    };
    final encoded = utf8.encode(jsonEncode(payload));
    if (encoded.length > maxEncodedBytes) {
      throw PluginStorageFullException(maxStoreBytes);
    }
    final file = _fileFor(pluginId, scopeHash);
    await file.parent.create(recursive: true);
    final seq = _tmpSeq++;
    final tmp = File('${file.path}.$pid.$seq.part');
    try {
      await tmp.writeAsBytes(encoded, flush: true);
      await tmp.rename(file.path);
    } catch (_) {
      if (await tmp.exists()) {
        await tmp.delete();
      }
      rethrow;
    }
  }

  Future<Uint8List?> get(
    String pluginId,
    String bucket,
    String key, {
    String? scope,
  }) {
    if (!_validPluginId(pluginId)) {
      return Future.error(
        ArgumentError.value(pluginId, 'pluginId', 'Invalid plugin id'),
      );
    }
    try {
      _validateIdent('Bucket', bucket, maxBucketBytes);
      _validateIdent('Key', key, maxKeyBytes);
    } catch (e) {
      return Future.error(e);
    }
    final scopeHash = _normalizeScope(scope);
    final slot = _slotKey(pluginId, scopeHash);
    return _serialized(
      pluginId,
      slot,
      () async {
        final buckets = await _load(pluginId, scopeHash);
        final entry = buckets[bucket]?[key];
        if (entry == null || entry.isExpired(_nowMs())) return null;
        return Uint8List.fromList(entry.value);
      },
      timeout: readTimeout,
    );
  }

  Future<void> set(
    String pluginId,
    String bucket,
    String key,
    Uint8List value, {
    int? ttlSecs,
    String? scope,
  }) {
    if (!_validPluginId(pluginId)) {
      return Future.error(
        ArgumentError.value(pluginId, 'pluginId', 'Invalid plugin id'),
      );
    }
    try {
      _validateIdent('Bucket', bucket, maxBucketBytes);
      _validateIdent('Key', key, maxKeyBytes);
    } catch (e) {
      return Future.error(e);
    }
    if (ttlSecs != null && (ttlSecs < 0 || ttlSecs > maxTtlSecs)) {
      return Future.error(ArgumentError('invalidTtl'));
    }
    if (value.length > maxValueBytes) {
      return Future.error(const PluginStorageFullException(maxValueBytes));
    }
    final scopeHash = _normalizeScope(scope);
    final slot = _slotKey(pluginId, scopeHash);
    final copy = Uint8List.fromList(value);
    return _serialized(
      pluginId,
      slot,
      () async {
        final nowMs = _nowMs();
        final buckets = await _load(pluginId, scopeHash);
        _purgeExpired(buckets, nowMs);

        final currentUsed = _logicalUsedBytes(buckets, nowMs);
        final existing = buckets[bucket]?[key];
        final existingBytes = existing == null
            ? 0
            : _entryBytes(bucket, key, existing.value);
        final incomingBytes = _entryBytes(bucket, key, copy);
        final projected = currentUsed - existingBytes + incomingBytes;
        if (projected > maxStoreBytes) {
          throw PluginStorageFullException(maxStoreBytes);
        }

        int? expiresAtMs;
        if (ttlSecs != null) {
          final ttlMs = ttlSecs * 1000;
          expiresAtMs = ttlMs > _maxInt64 - nowMs ? _maxInt64 : nowMs + ttlMs;
        }
        final bucketMap = buckets.putIfAbsent(bucket, () => {});
        bucketMap[key] = _StoredValue(
          value: copy,
          updatedAtMs: nowMs,
          expiresAtMs: expiresAtMs,
        );
        try {
          await _save(pluginId, scopeHash, buckets);
        } catch (_) {
          if (existing != null) {
            bucketMap[key] = existing;
          } else {
            bucketMap.remove(key);
            if (bucketMap.isEmpty) buckets.remove(bucket);
          }
          rethrow;
        }
      },
      timeout: writeTimeout,
    );
  }

  Future<void> delete(
    String pluginId,
    String bucket,
    String key, {
    String? scope,
  }) {
    if (!_validPluginId(pluginId)) {
      return Future.error(
        ArgumentError.value(pluginId, 'pluginId', 'Invalid plugin id'),
      );
    }
    try {
      _validateIdent('Bucket', bucket, maxBucketBytes);
      _validateIdent('Key', key, maxKeyBytes);
    } catch (e) {
      return Future.error(e);
    }
    final scopeHash = _normalizeScope(scope);
    final slot = _slotKey(pluginId, scopeHash);
    return _serialized(
      pluginId,
      slot,
      () async {
        final buckets = await _load(pluginId, scopeHash);
        final bucketMap = buckets[bucket];
        if (bucketMap == null || !bucketMap.containsKey(key)) return;
        final prev = bucketMap.remove(key)!;
        if (bucketMap.isEmpty) buckets.remove(bucket);
        try {
          await _save(pluginId, scopeHash, buckets);
        } catch (_) {
          buckets.putIfAbsent(bucket, () => {})[key] = prev;
          rethrow;
        }
      },
      timeout: writeTimeout,
    );
  }

  Future<int> clearBucket(
    String pluginId,
    String bucket, {
    String? scope,
  }) {
    if (!_validPluginId(pluginId)) {
      return Future.error(
        ArgumentError.value(pluginId, 'pluginId', 'Invalid plugin id'),
      );
    }
    try {
      _validateIdent('Bucket', bucket, maxBucketBytes);
    } catch (e) {
      return Future.error(e);
    }
    final scopeHash = _normalizeScope(scope);
    final slot = _slotKey(pluginId, scopeHash);
    return _serialized(
      pluginId,
      slot,
      () async {
        final buckets = await _load(pluginId, scopeHash);
        final prev = buckets.remove(bucket);
        if (prev == null || prev.isEmpty) return 0;
        try {
          await _save(pluginId, scopeHash, buckets);
          return prev.length;
        } catch (_) {
          buckets[bucket] = prev;
          rethrow;
        }
      },
      timeout: writeTimeout,
    );
  }

  Future<List<PluginStoreEntryData>> listEntries(
    String pluginId,
    String bucket, {
    String? prefix,
    int limit = maxListLimit,
    String? scope,
  }) {
    if (!_validPluginId(pluginId)) {
      return Future.error(
        ArgumentError.value(pluginId, 'pluginId', 'Invalid plugin id'),
      );
    }
    try {
      _validateIdent('Bucket', bucket, maxBucketBytes);
      if (prefix != null) _validatePrefix(prefix);
    } catch (e) {
      return Future.error(e);
    }
    final capped = limit <= 0
        ? maxListLimit
        : (limit > maxListLimit ? maxListLimit : limit);
    final scopeHash = _normalizeScope(scope);
    final slot = _slotKey(pluginId, scopeHash);
    return _serialized(
      pluginId,
      slot,
      () async {
        final nowMs = _nowMs();
        final buckets = await _load(pluginId, scopeHash);
        final bucketMap = buckets[bucket];
        if (bucketMap == null || bucketMap.isEmpty) return const [];
        final keys = bucketMap.keys.where((k) {
          if (prefix != null && !k.startsWith(prefix)) return false;
          final v = bucketMap[k];
          return v != null && !v.isExpired(nowMs);
        }).toList()..sort();

        final result = <PluginStoreEntryData>[];
        var totalBytes = 0;
        for (final key in keys) {
          if (result.length >= capped) break;
          final entry = bucketMap[key]!;
          final entryLen = utf8.encode(key).length + entry.value.length;
          if (result.isNotEmpty && totalBytes + entryLen > maxListTotalBytes) {
            break;
          }
          totalBytes += entryLen;
          result.add(
            PluginStoreEntryData(
              key: key,
              value: Uint8List.fromList(entry.value),
              updatedAtMs: entry.updatedAtMs,
              expiresAtMs: entry.expiresAtMs,
            ),
          );
        }
        return result;
      },
      timeout: readTimeout,
    );
  }

  Future<PluginStoreUsageData> usage(String pluginId, {String? scope}) {
    if (!_validPluginId(pluginId)) {
      return Future.error(
        ArgumentError.value(pluginId, 'pluginId', 'Invalid plugin id'),
      );
    }
    final scopeHash = _normalizeScope(scope);
    final slot = _slotKey(pluginId, scopeHash);
    return _serialized(
      pluginId,
      slot,
      () async {
        final buckets = await _load(pluginId, scopeHash);
        return PluginStoreUsageData(
          usedBytes: _logicalUsedBytes(buckets, _nowMs()),
          maxBytes: maxStoreBytes,
        );
      },
      timeout: readTimeout,
    );
  }

  Future<void> deletePlugin(String pluginId) async {
    if (!_validPluginId(pluginId)) return;
    while (true) {
      final active = _deleting[pluginId];
      if (active == null) break;
      await active.catchError((_) {});
    }
    final barrier = Completer<void>();
    _deleting[pluginId] = barrier.future;
    final prefix = '$pluginId/';
    try {
      while (true) {
        final pending = [
          for (final entry in _queues.entries)
            if (entry.key == pluginId || entry.key.startsWith(prefix))
              entry.value.catchError((_) {}),
        ];
        if (pending.isEmpty) break;
        await Future.wait(pending);
      }
      _cache.removeWhere((k, _) => k == pluginId || k.startsWith(prefix));
      for (final root in [_dir, _legacyKvDir]) {
        // TODO: remove `_legacyKvDir` cleanup after legacy kv/ directories are retired.
        final unscoped = File('${root.path}/$pluginId.json');
        if (await unscoped.exists()) await unscoped.delete();
        final scopedDir = Directory('${root.path}/$pluginId');
        if (await scopedDir.exists()) await scopedDir.delete(recursive: true);
      }
    } finally {
      if (identical(_deleting[pluginId], barrier.future)) {
        unawaited(_deleting.remove(pluginId));
      }
      barrier.complete();
    }
  }
}
