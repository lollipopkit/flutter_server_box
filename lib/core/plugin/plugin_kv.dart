import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

/// Thrown when a plugin's KV store exceeds [PluginKvStore.maxStoreBytes].
final class PluginStorageFullException implements Exception {
  final int limitBytes;
  const PluginStorageFullException(this.limitBytes);

  @override
  String toString() => 'Plugin storage limit exceeded ($limitBytes bytes)';
}

/// Per-plugin JSON key-value store rooted under `<pluginRoot>/kv/`.
///
/// Server-bound plugin calls pass `scope: serverId` and isolate storage under
/// `<pluginRoot>/kv/<id>/<sha256(scope)>.json` (matching Monitor's per-host KV
/// semantics and preventing cross-host state leakage). Unscoped calls use
/// `<pluginRoot>/kv/<id>.json`. Server-scoped reads intentionally do not fall
/// back to the unscoped file so data from another host cannot leak across
/// servers.
///
/// Operations on the same bucket are serialized in FIFO order to prevent
/// concurrent load split-brain, torn `.part` rewrites, or stale rollbacks.
final class PluginKvStore {
  static const maxKeyBytes = 128;
  static const maxStoreBytes = 256 * 1024;
  static const defaultReadTimeout = Duration(seconds: 2);
  static const defaultWriteTimeout = Duration(seconds: 2);

  final Directory _dir;
  final Duration readTimeout;
  final Duration writeTimeout;
  final Map<String, Map<String, String>> _cache = {};
  final Map<String, Future<void>> _queues = {};
  int _tmpSeq = 0;

  PluginKvStore(
    Directory root, {
    this.readTimeout = defaultReadTimeout,
    this.writeTimeout = defaultWriteTimeout,
  }) : _dir = Directory('${root.path}/kv');

  static bool _validPluginId(String id) =>
      id.isNotEmpty &&
      id.length <= 64 &&
      RegExp(r'^[a-z0-9_]+(\.[a-z0-9_]+)+$').hasMatch(id);

  static String? _normalizeScope(String? scope) {
    if (scope == null || scope.isEmpty) return null;
    return sha256.convert(utf8.encode(scope)).toString();
  }

  static String _bucketKey(String pluginId, String? scopeHash) =>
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

  /// Runs [action] exclusively for [bucketKey] after all prior operations finish.
  ///
  /// When [timeout] is provided, if the deadline has already elapsed before this
  /// entry leaves the queue, [action] is skipped so timed-out writes cannot
  /// commit afterward. An action already in progress when the caller times out
  /// may still run to completion to preserve atomic file replacement.
  Future<T> _serialized<T>(
    String bucketKey,
    Future<T> Function() action, {
    Duration? timeout,
  }) {
    final deadline = timeout == null ? null : DateTime.now().add(timeout);
    final prev = _queues[bucketKey] ?? Future<void>.value();
    final completer = Completer<T>();
    final next = prev.catchError((_) {}).then((_) async {
      if (deadline != null && DateTime.now().isAfter(deadline)) {
        if (!completer.isCompleted) {
          completer.completeError(
            TimeoutException('Plugin KV operation timed out in queue', timeout),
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
    _queues[bucketKey] = next;
    next.whenComplete(() {
      if (identical(_queues[bucketKey], next)) {
        _queues.remove(bucketKey);
      }
    });
    return timeout == null ? completer.future : completer.future.timeout(timeout);
  }

  Future<Map<String, String>> _load(String pluginId, String? scopeHash) async {
    final bucket = _bucketKey(pluginId, scopeHash);
    final cached = _cache[bucket];
    if (cached != null) return cached;
    final file = _fileFor(pluginId, scopeHash);
    try {
      final raw = await file.readAsString();
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, Object?>) {
        final map = <String, String>{
          for (final e in decoded.entries)
            if (e.value is String) e.key: e.value! as String,
        };
        return _cache[bucket] = map;
      }
      // Confirmed non-object JSON payload: fall back to empty state.
      return _cache[bucket] = <String, String>{};
    } on FormatException {
      // Confirmed corrupt JSON on disk: fall back to empty state rather than crashing.
      return _cache[bucket] = <String, String>{};
    } on PathNotFoundException {
      return _cache[bucket] = <String, String>{};
    }
    // Transient read I/O errors propagate without caching an empty map so
    // subsequent writes cannot clobber existing data on disk.
  }

  Future<void> _save(
    String pluginId,
    String? scopeHash,
    Map<String, String> map,
  ) async {
    final encoded = utf8.encode(jsonEncode(map));
    if (encoded.length > maxStoreBytes) {
      throw const PluginStorageFullException(maxStoreBytes);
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

  Future<String?> get(String pluginId, String key, {String? scope}) {
    if (!_validPluginId(pluginId)) {
      return Future.error(
        ArgumentError.value(pluginId, 'pluginId', 'Invalid plugin id'),
      );
    }
    final scopeHash = _normalizeScope(scope);
    final bucket = _bucketKey(pluginId, scopeHash);
    return _serialized(
      bucket,
      () async {
        final map = await _load(pluginId, scopeHash);
        return map[key];
      },
      timeout: readTimeout,
    );
  }

  Future<void> set(
    String pluginId,
    String key,
    String value, {
    String? scope,
  }) {
    if (!_validPluginId(pluginId)) {
      return Future.error(
        ArgumentError.value(pluginId, 'pluginId', 'Invalid plugin id'),
      );
    }
    if (utf8.encode(key).length > maxKeyBytes) {
      return Future.error(ArgumentError('Key exceeds $maxKeyBytes bytes'));
    }
    try {
      // Match Monitor's `kv_set` contract: stored values must be valid JSON texts.
      jsonDecode(value);
    } on FormatException {
      return Future.error(const FormatException('KV value must be valid JSON'));
    }
    final scopeHash = _normalizeScope(scope);
    final bucket = _bucketKey(pluginId, scopeHash);
    return _serialized(
      bucket,
      () async {
        final map = await _load(pluginId, scopeHash);
        final prev = map[key];
        final hadPrev = map.containsKey(key);
        map[key] = value;
        try {
          await _save(pluginId, scopeHash, map);
        } catch (_) {
          if (hadPrev) {
            map[key] = prev!;
          } else {
            map.remove(key);
          }
          rethrow;
        }
      },
      timeout: writeTimeout,
    );
  }

  Future<void> remove(String pluginId, String key, {String? scope}) {
    if (!_validPluginId(pluginId)) {
      return Future.error(
        ArgumentError.value(pluginId, 'pluginId', 'Invalid plugin id'),
      );
    }
    final scopeHash = _normalizeScope(scope);
    final bucket = _bucketKey(pluginId, scopeHash);
    return _serialized(
      bucket,
      () async {
        final map = await _load(pluginId, scopeHash);
        if (!map.containsKey(key)) return;
        final prev = map.remove(key)!;
        try {
          await _save(pluginId, scopeHash, map);
        } catch (_) {
          map[key] = prev;
          rethrow;
        }
      },
      timeout: writeTimeout,
    );
  }

  Future<void> deletePlugin(String pluginId) {
    if (!_validPluginId(pluginId)) return Future<void>.value();
    final prefix = '$pluginId/';
    final pending = [
      for (final entry in _queues.entries)
        if (entry.key == pluginId || entry.key.startsWith(prefix))
          entry.value.catchError((_) {}),
    ];
    return _serialized(pluginId, () async {
      if (pending.isNotEmpty) {
        await Future.wait(pending);
      }
      _cache.removeWhere((k, _) => k == pluginId || k.startsWith(prefix));
      final file = _fileFor(pluginId, null);
      if (await file.exists()) {
        await file.delete();
      }
      final scopeDir = Directory('${_dir.path}/$pluginId');
      if (await scopeDir.exists()) {
        await scopeDir.delete(recursive: true);
      }
    });
  }
}
