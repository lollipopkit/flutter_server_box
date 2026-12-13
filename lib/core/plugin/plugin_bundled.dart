import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:server_box/core/plugin/plugin_catalog.dart';

/// Metadata for a first-party `.fsba` plugin bundled in Flutter assets.
final class BundledPluginDef {
  final String id;
  final String version;
  final String assetPath;

  const BundledPluginDef({
    required this.id,
    required this.version,
    required this.assetPath,
  });
}

/// First-party pilot plugins shipped with the App binary.
///
/// `.fsba` bundles are gitignored build artifacts generated into
/// `assets/plugins/` via `python3 scripts/plugin-dev.py build-bundled` prior to
/// building release/profile binaries (missing bundles are skipped cleanly on
/// fresh checkouts).
///
/// Installed on first launch without silently granting permissions (the user
/// reviews permissions before execution), never overwriting a locally mounted
/// dev directory, and respecting explicit user removal via
/// [BundledPluginTracker].
// TODO: invoke `python3 scripts/plugin-dev.py build-bundled` in release CI workflows
// and switch bundled pilot plugins (`lk.cron`) to Ed25519-signed `serverbox.*`
// packages once first-party release signing covers bundled App `.fsba` assets.
const kBundledPlugins = <BundledPluginDef>[
  BundledPluginDef(
    id: 'lk.cron',
    version: '0.2.0',
    assetPath: 'assets/plugins/lk.cron.fsba',
  ),
  BundledPluginDef(
    id: 'lk.users',
    version: '0.1.0',
    assetPath: 'assets/plugins/lk.users.fsba',
  ),
  BundledPluginDef(
    id: 'lk.services',
    version: '0.1.0',
    assetPath: 'assets/plugins/lk.services.fsba',
  ),
  BundledPluginDef(
    id: 'lk.firewall',
    version: '0.1.0',
    assetPath: 'assets/plugins/lk.firewall.fsba',
  ),
];

/// Asset loader hook overridable in unit tests.
typedef BundledAssetLoader = Future<Uint8List?> Function(String assetPath);

Future<Uint8List?> defaultBundledAssetLoader(String assetPath) async {
  try {
    final data = await rootBundle.load(assetPath);
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  } catch (_) {
    return null;
  }
}

/// Persists the set of bundled plugin IDs the user explicitly uninstalled so
/// subsequent app launches do not reinstall them automatically.
final class BundledPluginTracker {
  final File _file;
  Future<void> _serial = Future<void>.value();
  static int _tmpSeq = 0;

  BundledPluginTracker(String pluginRootDir)
    : _file = File(p.join(pluginRootDir, 'bundled_dismissed.json'));

  Future<T> _serialized<T>(Future<T> Function() fn) {
    final next = _serial.then((_) => fn());
    _serial = next.then((_) {}, onError: (_) {});
    return next;
  }

  Future<Set<String>> loadDismissed() => _serialized(_loadDismissedUnlocked);

  Future<Set<String>> _loadDismissedUnlocked() async {
    try {
      final raw = await _file.readAsString();
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return {for (final e in decoded) if (e is String) e};
      }
      return {};
    } on PathNotFoundException {
      return {};
    } catch (_) {
      return {};
    }
  }

  Future<void> markDismissed(String pluginId) => _serialized(() async {
    final set = await _loadDismissedUnlocked();
    if (!set.add(pluginId)) return;
    await _saveUnlocked(set);
  });

  Future<void> clearDismissed(String pluginId) => _serialized(() async {
    final set = await _loadDismissedUnlocked();
    if (!set.remove(pluginId)) return;
    await _saveUnlocked(set);
  });

  Future<void> _saveUnlocked(Set<String> set) async {
    await _file.parent.create(recursive: true);
    final tmp = File('${_file.path}.tmp.$pid.${++_tmpSeq}');
    final sorted = set.toList()..sort();
    await tmp.writeAsString(jsonEncode(sorted));
    await tmp.rename(_file.path);
  }

  /// Returns whether a bundled [def] should be installed/upgraded over
  /// [installedVersion] (null if not installed). Never overwrites dev mounts.
  static bool shouldSeed({
    required BundledPluginDef def,
    required Set<String> dismissed,
    required String? installedVersion,
    required bool installedIsDev,
  }) {
    if (dismissed.contains(def.id)) return false;
    if (installedIsDev) return false;
    if (installedVersion == null) return true;
    return PluginCatalog.isUpdateAvailable(def.version, installedVersion);
  }
}
