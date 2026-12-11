import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Thrown when a plugin's KV store exceeds [PluginKvStore.maxStoreBytes].
final class PluginStorageFullException implements Exception {
  final int limitBytes;
  const PluginStorageFullException(this.limitBytes);

  @override
  String toString() => 'Plugin storage limit exceeded ($limitBytes bytes)';
}

/// Per-plugin JSON key-value store rooted under `<pluginRoot>/kv/<id>.json`.
///
/// Operations on the same plugin are serialized in FIFO order to prevent
/// concurrent load split-brain, torn `.part` rewrites, or stale rollbacks.
final class PluginKvStore {
  static const maxKeyBytes = 128;
  static const maxStoreBytes = 256 * 1024;

  final Directory _dir;
  final Map<String, Map<String, String>> _cache = {};
  final Map<String, Future<void>> _queues = {};
  int _tmpSeq = 0;

  PluginKvStore(Directory root) : _dir = Directory('${root.path}/kv');

  static bool _validPluginId(String id) =>
      id.isNotEmpty &&
      id.length <= 64 &&
      RegExp(r'^[a-z0-9_]+(\.[a-z0-9_]+)+$').hasMatch(id);

  File _fileFor(String pluginId) {
    if (!_validPluginId(pluginId)) {
      throw ArgumentError.value(pluginId, 'pluginId', 'Invalid plugin id');
    }
    return File('${_dir.path}/$pluginId.json');
  }

  /// Runs [action] exclusively for [pluginId] after all prior operations finish.
  Future<T> _serialized<T>(String pluginId, Future<T> Function() action) {
    final prev = _queues[pluginId] ?? Future<void>.value();
    final completer = Completer<T>();
    final next = prev.catchError((_) {}).then((_) async {
      try {
        completer.complete(await action());
      } catch (e, s) {
        completer.completeError(e, s);
      }
    });
    _queues[pluginId] = next;
    next.whenComplete(() {
      if (identical(_queues[pluginId], next)) {
        _queues.remove(pluginId);
      }
    });
    return completer.future;
  }

  Future<Map<String, String>> _load(String pluginId) async {
    final cached = _cache[pluginId];
    if (cached != null) return cached;
    final file = _fileFor(pluginId);
    try {
      final raw = await file.readAsString();
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, Object?>) {
        final map = <String, String>{
          for (final e in decoded.entries)
            if (e.value is String) e.key: e.value! as String,
        };
        return _cache[pluginId] = map;
      }
      // Confirmed non-object JSON payload: fall back to empty state.
      return _cache[pluginId] = <String, String>{};
    } on FormatException {
      // Confirmed corrupt JSON on disk: fall back to empty state rather than crashing.
      return _cache[pluginId] = <String, String>{};
    } on PathNotFoundException {
      return _cache[pluginId] = <String, String>{};
    }
    // Transient read I/O errors propagate without caching an empty map so
    // subsequent writes cannot clobber existing data on disk.
  }

  Future<void> _save(String pluginId, Map<String, String> map) async {
    final encoded = utf8.encode(jsonEncode(map));
    if (encoded.length > maxStoreBytes) {
      throw const PluginStorageFullException(maxStoreBytes);
    }
    await _dir.create(recursive: true);
    final file = _fileFor(pluginId);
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

  Future<String?> get(String pluginId, String key) {
    if (!_validPluginId(pluginId)) {
      return Future.error(
        ArgumentError.value(pluginId, 'pluginId', 'Invalid plugin id'),
      );
    }
    return _serialized(pluginId, () async {
      final map = await _load(pluginId);
      return map[key];
    });
  }

  Future<void> set(String pluginId, String key, String value) {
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
    return _serialized(pluginId, () async {
      final map = await _load(pluginId);
      final prev = map[key];
      final hadPrev = map.containsKey(key);
      map[key] = value;
      try {
        await _save(pluginId, map);
      } catch (_) {
        if (hadPrev) {
          map[key] = prev!;
        } else {
          map.remove(key);
        }
        rethrow;
      }
    });
  }

  Future<void> remove(String pluginId, String key) {
    if (!_validPluginId(pluginId)) {
      return Future.error(
        ArgumentError.value(pluginId, 'pluginId', 'Invalid plugin id'),
      );
    }
    return _serialized(pluginId, () async {
      final map = await _load(pluginId);
      if (!map.containsKey(key)) return;
      final prev = map.remove(key)!;
      try {
        await _save(pluginId, map);
      } catch (_) {
        map[key] = prev;
        rethrow;
      }
    });
  }

  Future<void> deletePlugin(String pluginId) {
    if (!_validPluginId(pluginId)) return Future<void>.value();
    return _serialized(pluginId, () async {
      _cache.remove(pluginId);
      final file = _fileFor(pluginId);
      if (await file.exists()) {
        await file.delete();
      }
    });
  }
}
