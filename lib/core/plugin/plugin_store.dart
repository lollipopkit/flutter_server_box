import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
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
  static const defaultMaxCachedSlots = 32;
  static const _isolateEncodeThresholdBytes = 32 * 1024;

  final Directory root;
  final Directory _dir;
  final Directory _legacyKvDir;
  final int maxStoreBytes;
  final int maxEncodedBytes;
  final int maxCachedSlots;
  final Duration readTimeout;
  final Duration writeTimeout;
  final DateTime Function() _now;
  final void Function()? onNonSensitiveChanged;
  final Map<String, Map<String, Map<String, _StoredValue>>> _cache = {};
  final Map<String, Future<void>> _queues = {};
  final Map<String, Future<void>> _deleting = {};
  final Map<String, Future<void>> _scopeBarriers = {};
  int _tmpSeq = 0;

  PluginStore(
    Directory root, {
    this.maxStoreBytes = defaultMaxStoreBytes,
    int? maxEncodedBytes,
    this.maxCachedSlots = defaultMaxCachedSlots,
    this.readTimeout = defaultReadTimeout,
    this.writeTimeout = defaultWriteTimeout,
    DateTime Function()? now,
    this.onNonSensitiveChanged,
  }) : root = root,
       _dir = Directory('${root.path}/store'),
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
    final scopeHash = slotKey.contains('/')
        ? slotKey.substring(slotKey.indexOf('/') + 1)
        : null;
    while (true) {
      final deleting =
          _deleting[pluginId] ??
          (scopeHash != null ? _scopeBarriers[scopeHash] : null);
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

  Map<String, Map<String, _StoredValue>> _putCache(
    String slot,
    Map<String, Map<String, _StoredValue>> value,
  ) {
    _cache.remove(slot);
    _cache[slot] = value;
    while (_cache.length > maxCachedSlots) {
      final oldest = _cache.keys.first;
      if (oldest == slot) break;
      _cache.remove(oldest);
    }
    return value;
  }

  Future<Map<String, Map<String, _StoredValue>>> _load(
    String pluginId,
    String? scopeHash,
  ) async {
    final slot = _slotKey(pluginId, scopeHash);
    final cached = _cache.remove(slot);
    if (cached != null) {
      _cache[slot] = cached;
      return cached;
    }
    final file = _fileFor(pluginId, scopeHash);
    try {
      final raw = await file.readAsBytes();
      final buckets = raw.length >= _isolateEncodeThresholdBytes
          ? await _decodeInIsolate(raw)
          : _decodeBuckets(raw);
      return _putCache(slot, buckets);
    } on FormatException {
      return _putCache(slot, <String, Map<String, _StoredValue>>{});
    } on PathNotFoundException {
      return _putCache(slot, <String, Map<String, _StoredValue>>{});
    }
  }

  static Future<Map<String, Map<String, _StoredValue>>> _decodeInIsolate(
    Uint8List raw,
  ) => Isolate.run(() => _decodeBuckets(raw));

  static Map<String, Map<String, _StoredValue>> _decodeBuckets(Uint8List raw) {
    final decoded = jsonDecode(utf8.decode(raw));
    final buckets = <String, Map<String, _StoredValue>>{};
    if (decoded is! Map<String, Object?>) return buckets;
    final rawBuckets = decoded['buckets'];
    if (rawBuckets is! Map<String, Object?>) return buckets;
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
    return buckets;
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

  static Uint8List _encodeBuckets(
    Map<String, Map<String, _StoredValue>> buckets,
  ) => utf8.encode(
    jsonEncode({
      'v': 1,
      'buckets': {
        for (final bEntry in buckets.entries)
          if (bEntry.value.isNotEmpty)
            bEntry.key: {
              for (final kEntry in bEntry.value.entries)
                kEntry.key: kEntry.value.toJson(),
            },
      },
    }),
  );

  // Static so the closure captures only [buckets], never `this`.
  static Future<Uint8List> _encodeInIsolate(
    Map<String, Map<String, _StoredValue>> buckets,
  ) => Isolate.run(() => _encodeBuckets(buckets));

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
    Map<String, Map<String, _StoredValue>> buckets, {
    int? logicalBytes,
  }) async {
    final used = logicalBytes ?? _logicalUsedBytes(buckets, _nowMs());
    final encoded = used >= _isolateEncodeThresholdBytes
        ? await _encodeInIsolate(buckets)
        : _encodeBuckets(buckets);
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
        final valueChanged =
            existing == null ||
            existing.expiresAtMs != expiresAtMs ||
            !_bytesEqual(existing.value, copy);
        try {
          await _save(pluginId, scopeHash, buckets, logicalBytes: projected);
        } catch (_) {
          if (existing != null) {
            bucketMap[key] = existing;
          } else {
            bucketMap.remove(key);
            if (bucketMap.isEmpty) buckets.remove(bucket);
          }
          rethrow;
        }
        if (valueChanged && ttlSecs == null && !isSensitiveKey(bucket, key)) {
          onNonSensitiveChanged?.call();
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
        if (!isSensitiveKey(bucket, key)) {
          onNonSensitiveChanged?.call();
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
        } catch (_) {
          buckets[bucket] = prev;
          rethrow;
        }
        if (prev.keys.any((k) => !isSensitiveKey(bucket, k))) {
          onNonSensitiveChanged?.call();
        }
        return prev.length;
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

  static final _sensitiveKeyRe = RegExp(
    r'(?:token|secret|password|passwd|passphrase|credential|api[_-]?key|access[_-]?key|ssh[_-]?key|private[_-]?key|bearer|jwt|pem|auth|cookie|session)',
    caseSensitive: false,
  );

  /// Whether [key] or [bucket] looks sensitive and must be excluded from backups.
  static bool isSensitiveKey(String bucket, String key) =>
      _sensitiveKeyRe.hasMatch(bucket) || _sensitiveKeyRe.hasMatch(key);

  /// Exports non-sensitive, unexpired KV entries across all plugins for
  /// encrypted backup/sync, bounded by [maxPluginBytes] and [maxTotalBytes].
  Future<Map<String, Object?>> exportSnapshot({
    int maxTotalBytes = 4 * 1024 * 1024,
    int maxPluginBytes = 512 * 1024,
  }) async {
    final nowMs = _nowMs();
    final out = <String, Object?>{};
    var totalBytes = 0;
    if (!await _dir.exists()) return out;

    final entities = <FileSystemEntity>[];
    try {
      await for (final entity in _dir.list()) {
        entities.add(entity);
      }
    } on FileSystemException {
      return out;
    }
    entities.sort((a, b) => a.path.compareTo(b.path));

    Future<Map<String, Object?>?> exportSlot(
      String pluginId,
      String? scopeHash,
      int budget,
    ) async {
      final slot = _slotKey(pluginId, scopeHash);
      return _serialized(
        pluginId,
        slot,
        () async {
          final buckets = await _load(pluginId, scopeHash);
          final slotOut = <String, Object?>{};
          var used = 0;
          for (final bEntry in buckets.entries) {
            final bucketOut = <String, Object?>{};
            for (final kEntry in bEntry.value.entries) {
              if (kEntry.value.isExpired(nowMs)) continue;
              if (isSensitiveKey(bEntry.key, kEntry.key)) continue;
              final encoded = kEntry.value.toJson();
              final approx =
                  utf8.encode(bEntry.key).length +
                  utf8.encode(kEntry.key).length +
                  (encoded['v'] as String).length +
                  64;
              if (used + approx > budget || totalBytes + used + approx > maxTotalBytes) {
                continue;
              }
              used += approx;
              bucketOut[kEntry.key] = encoded;
            }
            if (bucketOut.isNotEmpty) {
              slotOut[bEntry.key] = bucketOut;
            }
          }
          totalBytes += used;
          return slotOut.isEmpty ? null : slotOut;
        },
        timeout: readTimeout,
      );
    }

    final pluginUsedById = <String, int>{};
    for (final entity in entities) {
      final name = entity.uri.pathSegments.where((s) => s.isNotEmpty).last;
      if (entity is File && name.endsWith('.json')) {
        final pluginId = name.substring(0, name.length - 5);
        if (!_validPluginId(pluginId)) continue;
        final remainingGlobal = maxTotalBytes - totalBytes;
        final remainingPlugin =
            maxPluginBytes - (pluginUsedById[pluginId] ?? 0);
        if (remainingGlobal <= 0 || remainingPlugin <= 0) continue;
        final before = totalBytes;
        final data = await exportSlot(
          pluginId,
          null,
          remainingGlobal < remainingPlugin ? remainingGlobal : remainingPlugin,
        );
        pluginUsedById[pluginId] =
            (pluginUsedById[pluginId] ?? 0) + (totalBytes - before);
        if (data != null) {
          final entry = (out[pluginId] as Map<String, Object?>?) ?? {};
          entry['global'] = data;
          out[pluginId] = entry;
        }
      } else if (entity is Directory && _validPluginId(name)) {
        final scopedOut = <String, Object?>{};
        final files = <File>[];
        try {
          await for (final f in entity.list()) {
            if (f is File) files.add(f);
          }
        } on FileSystemException {
          continue;
        }
        files.sort((a, b) => a.path.compareTo(b.path));
        for (final f in files) {
          final fname = f.uri.pathSegments.last;
          if (!fname.endsWith('.json')) continue;
          final hash = fname.substring(0, fname.length - 5);
          if (!_scopeHashRe.hasMatch(hash)) continue;
          final remainingGlobal = maxTotalBytes - totalBytes;
          final remainingPlugin = maxPluginBytes - (pluginUsedById[name] ?? 0);
          if (remainingGlobal <= 0 || remainingPlugin <= 0) break;
          final before = totalBytes;
          final data = await exportSlot(
            name,
            hash,
            remainingGlobal < remainingPlugin ? remainingGlobal : remainingPlugin,
          );
          pluginUsedById[name] =
              (pluginUsedById[name] ?? 0) + (totalBytes - before);
          if (data != null) {
            scopedOut[hash] = data;
          }
        }
        if (scopedOut.isNotEmpty) {
          final entry = (out[name] as Map<String, Object?>?) ?? {};
          entry['scoped'] = scopedOut;
          out[name] = entry;
        }
      }
    }
    return out;
  }

  /// Imports a snapshot previously produced by [exportSnapshot]. Sensitive keys,
  /// invalid identifiers, malformed base64 values, and oversized entries are
  /// skipped without failing the rest of the restore.
  Future<void> importSnapshot(
    Map<String, Object?> snapshot, {
    bool force = false,
  }) async {
    final nowMs = _nowMs();
    Future<void> mergeSlot(
      String pluginId,
      String? scopeHash,
      Map<String, Object?> incoming,
    ) async {
      final slot = _slotKey(pluginId, scopeHash);
      await _serialized(
        pluginId,
        slot,
        () async {
          final buckets = await _load(pluginId, scopeHash);
          final updates = <(String, String, _StoredValue)>[];
          final maxExpiresAt = nowMs + maxTtlSecs * 1000;
          for (final bEntry in incoming.entries) {
            final bucket = bEntry.key;
            if (bucket.isEmpty ||
                utf8.encode(bucket).length > maxBucketBytes ||
                _hasControlChar(bucket)) {
              continue;
            }
            final rawKeys = bEntry.value;
            if (rawKeys is! Map) continue;
            final existingBucket = buckets[bucket];
            for (final kEntry in rawKeys.entries) {
              final key = kEntry.key;
              if (key is! String ||
                  key.isEmpty ||
                  utf8.encode(key).length > maxKeyBytes ||
                  _hasControlChar(key) ||
                  isSensitiveKey(bucket, key)) {
                continue;
              }
              final rawVal = kEntry.value;
              if (rawVal is! Map) continue;
              final valMap = <String, Object?>{
                for (final e in rawVal.entries)
                  if (e.key is String) e.key as String: e.value,
              };
              final parsed = _StoredValue.fromJson(valMap);
              if (parsed == null ||
                  parsed.isExpired(nowMs) ||
                  (parsed.expiresAtMs != null &&
                      parsed.expiresAtMs! > maxExpiresAt) ||
                  parsed.value.length > maxValueBytes) {
                continue;
              }
              final existing = existingBucket?[key];
              if (force ||
                  existing == null ||
                  existing.isExpired(nowMs) ||
                  parsed.updatedAtMs > existing.updatedAtMs) {
                updates.add((bucket, key, parsed));
              }
            }
          }
          if (updates.isEmpty) return;
          final nextBuckets = <String, Map<String, _StoredValue>>{
            for (final e in buckets.entries)
              e.key: Map<String, _StoredValue>.from(e.value),
          };
          _purgeExpired(nextBuckets, nowMs);
          var applied = false;
          for (final (bucket, key, value) in updates) {
            final bucketMap = nextBuckets.putIfAbsent(bucket, () => {});
            final prev = bucketMap[key];
            bucketMap[key] = value;
            if (_logicalUsedBytes(nextBuckets, nowMs) > maxStoreBytes) {
              if (prev == null) {
                bucketMap.remove(key);
                if (bucketMap.isEmpty) nextBuckets.remove(bucket);
              } else {
                bucketMap[key] = prev;
              }
              continue;
            }
            applied = true;
          }
          if (!applied) return;
          final nextUsed = _logicalUsedBytes(nextBuckets, nowMs);
          await _save(pluginId, scopeHash, nextBuckets, logicalBytes: nextUsed);
          _putCache(slot, nextBuckets);
        },
        timeout: writeTimeout,
      );
    }

    for (final entry in snapshot.entries) {
      final pluginId = entry.key;
      if (!_validPluginId(pluginId)) continue;
      final payload = entry.value;
      if (payload is! Map) continue;
      final map = payload.cast<String, Object?>();
      final global = map['global'];
      if (global is Map) {
        final safeGlobal = <String, Object?>{
          for (final e in global.entries)
            if (e.key is String) e.key as String: e.value,
        };
        await mergeSlot(pluginId, null, safeGlobal);
      }
      final scoped = map['scoped'];
      if (scoped is Map) {
        for (final sEntry in scoped.entries) {
          final hash = sEntry.key;
          if (hash is! String || !_scopeHashRe.hasMatch(hash)) continue;
          final sVal = sEntry.value;
          if (sVal is Map) {
            final safeScoped = <String, Object?>{
              for (final e in sVal.entries)
                if (e.key is String) e.key as String: e.value,
            };
            await mergeSlot(pluginId, hash, safeScoped);
          }
        }
      }
    }
  }

  /// Migrates persisted store data from [fromId] to [toId] (used when renaming
  /// bundled `lk.*` IDs to `serverbox.*`). When [action] is supplied, the dual
  /// plugin barrier remains held across copy, [action], and optional retirement
  /// via [deleteLegacy] so concurrent legacy writes cannot be dropped.
  ///
  /// Call [commit] once the canonical install succeeds (before removing legacy
  /// files) so rollback only deletes newly staged files on pre-install errors.
  // TODO: remove once legacy `lk.*` bundled plugin migration is retired.
  Future<void> migratePlugin(
    String fromId,
    String toId, {
    bool overwrite = false,
    Future<void> Function(
      Future<void> Function() deleteLegacy,
      void Function() commit,
    )? action,
  }) async {
    if (!_validPluginId(fromId) || !_validPluginId(toId) || fromId == toId) {
      if (action != null) {
        await action(() async {}, () {});
      }
      return;
    }
    final ids = [fromId, toId]..sort();
    while (true) {
      final active = [
        for (final id in ids)
          if (_deleting[id] case final f?) f.catchError((_) {}),
      ];
      if (active.isEmpty) break;
      await Future.wait(active);
    }
    final barrier = Completer<void>();
    for (final id in ids) {
      _deleting[id] = barrier.future;
    }
    final fromPrefix = '$fromId/';
    final toPrefix = '$toId/';
    final createdFiles = <File>[];
    var committed = false;
    void markCommitted() {
      committed = true;
    }
    try {
      while (true) {
        final pending = [
          for (final entry in _queues.entries)
            if (entry.key == fromId ||
                entry.key.startsWith(fromPrefix) ||
                entry.key == toId ||
                entry.key.startsWith(toPrefix))
              entry.value.catchError((_) {}),
        ];
        if (pending.isEmpty) break;
        await Future.wait(pending);
      }
      _cache.removeWhere(
        (k, _) =>
            k == fromId ||
            k.startsWith(fromPrefix) ||
            k == toId ||
            k.startsWith(toPrefix),
      );
      await _dir.create(recursive: true);
      final srcFile = File('${_dir.path}/$fromId.json');
      final dstFile = File('${_dir.path}/$toId.json');
      if (await _atomicCopy(srcFile, dstFile, overwrite: overwrite)) {
        createdFiles.add(dstFile);
      }
      final srcDir = Directory('${_dir.path}/$fromId');
      final dstDir = Directory('${_dir.path}/$toId');
      if (await srcDir.exists()) {
        await dstDir.create(recursive: true);
        await for (final entity in srcDir.list()) {
          if (entity is! File) continue;
          final name = entity.uri.pathSegments.last;
          if (!name.endsWith('.json')) continue;
          final hash = name.substring(0, name.length - 5);
          if (!_scopeHashRe.hasMatch(hash)) continue;
          final target = File('${dstDir.path}/$name');
          if (await _atomicCopy(entity, target, overwrite: overwrite)) {
            createdFiles.add(target);
          }
        }
      }
      if (action != null) {
        await action(() => _removePluginFilesUnlocked(fromId), markCommitted);
      } else {
        committed = true;
      }
    } finally {
      if (!committed && createdFiles.isNotEmpty) {
        _cache.removeWhere((k, _) => k == toId || k.startsWith(toPrefix));
        for (final f in createdFiles) {
          try {
            if (await f.exists()) await f.delete();
          } on PathNotFoundException {
            // Already removed.
          } catch (_) {
            // Preserve the original failure.
          }
        }
      }
      for (final id in ids) {
        if (identical(_deleting[id], barrier.future)) {
          unawaited(_deleting.remove(id));
        }
      }
      barrier.complete();
    }
  }

  static bool _bytesEqual(Uint8List a, Uint8List b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  /// Copies [src] to [dst] atomically; returns `true` when [dst] did not
  /// previously exist (so callers can roll back newly staged files on failure).
  Future<bool> _atomicCopy(
    File src,
    File dst, {
    bool overwrite = false,
  }) async {
    if (!await src.exists()) return false;
    final existed = await dst.exists();
    if (!overwrite && existed) return false;
    final tmp = File('${dst.path}.$pid.${_tmpSeq++}.part');
    try {
      await src.copy(tmp.path);
      await tmp.rename(dst.path);
      return !existed;
    } catch (_) {
      if (await tmp.exists()) {
        await tmp.delete();
      }
      rethrow;
    }
  }

  Future<void> _removePluginFilesUnlocked(String pluginId) async {
    final prefix = '$pluginId/';
    _cache.removeWhere((k, _) => k == pluginId || k.startsWith(prefix));
    for (final root in [_dir, _legacyKvDir]) {
      // TODO: remove `_legacyKvDir` cleanup after legacy kv/ directories are retired.
      try {
        final unscoped = File('${root.path}/$pluginId.json');
        if (await unscoped.exists()) await unscoped.delete();
      } on PathNotFoundException {
        // Concurrent removal already deleted this file.
      }
      try {
        final scopedDir = Directory('${root.path}/$pluginId');
        if (await scopedDir.exists()) await scopedDir.delete(recursive: true);
      } on PathNotFoundException {
        // Concurrent removal already deleted this directory.
      }
    }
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
      await _removePluginFilesUnlocked(pluginId);
    } finally {
      if (identical(_deleting[pluginId], barrier.future)) {
        unawaited(_deleting.remove(pluginId));
      }
      barrier.complete();
    }
  }

  /// Removes all cached and on-disk store files scoped to [scope] (e.g. a
  /// deleted server ID) across every plugin.
  Future<void> deleteScope(String scope) async {
    final scopeHash = _normalizeScope(scope);
    if (scopeHash == null) return;
    await _withScopeBarriers([scopeHash], () async {
      for (final dir in await _pluginDirs()) {
        await _deleteIfExists(File('${dir.path}/$scopeHash.json'));
      }
    });
  }

  /// Moves every plugin's data scoped to [from] under [to] (server ID change).
  /// Existing data under [to] wins; the [from] copy is then dropped.
  Future<void> renameScope(String from, String to) async {
    final fromHash = _normalizeScope(from);
    final toHash = _normalizeScope(to);
    if (fromHash == null || toHash == null || fromHash == toHash) return;
    await _withScopeBarriers([fromHash, toHash], () async {
      for (final dir in await _pluginDirs()) {
        final src = File('${dir.path}/$fromHash.json');
        final dst = File('${dir.path}/$toHash.json');
        try {
          if (!await src.exists()) continue;
          if (await dst.exists()) {
            await src.delete();
          } else {
            await src.rename(dst.path);
          }
        } on FileSystemException catch (e) {
          if (e is! PathNotFoundException) rethrow;
        }
      }
    });
  }

  /// Deletes scoped files whose scope is not in [liveScopes], catching data
  /// left by deletions that bypassed [deleteScope] (sync, late writes).
  ///
  /// [liveScopes] is queried before scanning and re-queried after acquiring
  /// scope barriers so a concurrent add or [renameScope] is never pruned.
  /// Returning `null` aborts pruning cleanly (e.g. after caller disposal).
  Future<void> retainScopes(Iterable<String>? Function() liveScopes) async {
    final initial = liveScopes();
    if (initial == null) return;
    final initialKeep = {
      for (final s in initial) ?_normalizeScope(s),
    };
    final orphans = <String>{};
    for (final dir in await _pluginDirs()) {
      try {
        await for (final f in dir.list()) {
          if (f is! File) continue;
          final name = f.uri.pathSegments.last;
          if (!name.endsWith('.json')) continue;
          final hash = name.substring(0, name.length - 5);
          if (_scopeHashRe.hasMatch(hash) && !initialKeep.contains(hash)) {
            orphans.add(hash);
          }
        }
      } on FileSystemException {
        // Plugin directory removed concurrently.
      }
    }
    if (orphans.isEmpty) return;
    await _withScopeBarriers(orphans, () async {
      final fresh = liveScopes();
      if (fresh == null) return;
      final freshKeep = {
        for (final s in fresh) ?_normalizeScope(s),
      };
      final toDelete = orphans.difference(freshKeep);
      if (toDelete.isEmpty) return;
      for (final dir in await _pluginDirs()) {
        for (final hash in toDelete) {
          await _deleteIfExists(File('${dir.path}/$hash.json'));
        }
      }
    });
  }

  static final _scopeHashRe = RegExp(r'^[0-9a-f]{64}$');

  /// Per-plugin directories holding scoped files.
  Future<List<Directory>> _pluginDirs() async {
    final dirs = <Directory>[];
    // TODO: remove `_legacyKvDir` after legacy kv/ directories are retired.
    for (final root in [_dir, _legacyKvDir]) {
      try {
        await for (final entity in root.list()) {
          if (entity is Directory) dirs.add(entity);
        }
      } on FileSystemException {
        // Missing or concurrently removed root.
      }
    }
    return dirs;
  }

  static Future<void> _deleteIfExists(File file) async {
    try {
      await file.delete();
    } on PathNotFoundException {
      // Already gone.
    }
  }

  /// Blocks new ops on [scopeHashes], drains queued ones, drops their cache
  /// entries, then runs [action].
  Future<void> _withScopeBarriers(
    Iterable<String> scopeHashes,
    Future<void> Function() action,
  ) async {
    final hashes = scopeHashes.toSet();
    while (true) {
      final active = hashes.map((h) => _scopeBarriers[h]).nonNulls.firstOrNull;
      if (active == null) break;
      await active.catchError((_) {});
    }
    final barrier = Completer<void>();
    for (final h in hashes) {
      _scopeBarriers[h] = barrier.future;
    }
    bool inScope(String slot) {
      final i = slot.indexOf('/');
      return i >= 0 && hashes.contains(slot.substring(i + 1));
    }

    try {
      while (true) {
        final pending = [
          for (final entry in _queues.entries)
            if (inScope(entry.key)) entry.value.catchError((_) {}),
        ];
        if (pending.isEmpty) break;
        await Future.wait(pending);
      }
      _cache.removeWhere((k, _) => inScope(k));
      await action();
    } finally {
      for (final h in hashes) {
        if (identical(_scopeBarriers[h], barrier.future)) {
          unawaited(_scopeBarriers.remove(h));
        }
      }
      barrier.complete();
    }
  }
}
