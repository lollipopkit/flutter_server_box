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
/// Installed on first launch with their declared first-party permissions
/// granted once (root operations still require sudo/confirmation), never
/// overwriting a locally mounted dev directory, respecting explicit user
/// removal via [BundledPluginTracker], and never re-granting permissions after
/// the user explicitly revokes them.
// TODO: switch bundled first-party plugins (`lk.*`) to Ed25519-signed
// `serverbox.*` packages once release signing covers bundled App `.fsba` assets.
const kBundledPlugins = <BundledPluginDef>[
  BundledPluginDef(
    id: 'lk.cron',
    version: '0.2.2',
    assetPath: 'assets/plugins/lk.cron.fsba',
  ),
  BundledPluginDef(
    id: 'lk.users',
    version: '0.2.1',
    assetPath: 'assets/plugins/lk.users.fsba',
  ),
  BundledPluginDef(
    id: 'lk.services',
    version: '0.2.2',
    assetPath: 'assets/plugins/lk.services.fsba',
  ),
  BundledPluginDef(
    id: 'lk.firewall',
    version: '0.2.1',
    assetPath: 'assets/plugins/lk.firewall.fsba',
  ),
  BundledPluginDef(
    id: 'lk.storage',
    version: '0.2.1',
    assetPath: 'assets/plugins/lk.storage.fsba',
  ),
  BundledPluginDef(
    id: 'lk.sensors',
    version: '0.2.2',
    assetPath: 'assets/plugins/lk.sensors.fsba',
  ),
  BundledPluginDef(
    id: 'lk.gpu',
    version: '0.2.1',
    assetPath: 'assets/plugins/lk.gpu.fsba',
  ),
  BundledPluginDef(
    id: 'lk.battery',
    version: '0.2.1',
    assetPath: 'assets/plugins/lk.battery.fsba',
  ),
  BundledPluginDef(
    id: 'lk.shares',
    version: '0.2.1',
    assetPath: 'assets/plugins/lk.shares.fsba',
  ),
  BundledPluginDef(
    id: 'lk.iperf',
    version: '0.2.2',
    assetPath: 'assets/plugins/lk.iperf.fsba',
  ),
  BundledPluginDef(
    id: 'lk.process',
    version: '0.2.1',
    assetPath: 'assets/plugins/lk.process.fsba',
  ),
  BundledPluginDef(
    id: 'lk.benchmark',
    version: '0.2.0',
    assetPath: 'assets/plugins/lk.benchmark.fsba',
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

/// Persists the set of bundled plugin IDs the user explicitly uninstalled
/// (so subsequent app launches do not reinstall them automatically) and the
/// set whose initial first-party permissions were auto-granted (so explicit
/// user revocations are never overwritten on later launches).
final class BundledPluginTracker {
  final File _file;
  final File _autoGrantedFile;
  Future<void> _serial = Future<void>.value();
  static int _tmpSeq = 0;

  BundledPluginTracker(String pluginRootDir)
    : _file = File(p.join(pluginRootDir, 'bundled_dismissed.json')),
      _autoGrantedFile = File(
        p.join(pluginRootDir, 'bundled_auto_granted.json'),
      );

  Future<T> _serialized<T>(Future<T> Function() fn) {
    final next = _serial.then((_) => fn());
    _serial = next.then((_) {}, onError: (_) {});
    return next;
  }

  Future<Set<String>> loadDismissed() =>
      _serialized(() => _loadSetUnlocked(_file));

  Future<Set<String>> loadAutoGranted() =>
      _serialized(() => _loadSetUnlocked(_autoGrantedFile));

  Future<Set<String>> _loadSetUnlocked(File target) async {
    try {
      final raw = await target.readAsString();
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

  Future<bool> markDismissed(String pluginId) => _serialized(() async {
    final set = await _loadSetUnlocked(_file);
    if (!set.add(pluginId)) return false;
    await _saveSetUnlocked(_file, set);
    return true;
  });

  Future<void> clearDismissed(String pluginId) => _serialized(() async {
    final set = await _loadSetUnlocked(_file);
    if (!set.remove(pluginId)) return;
    await _saveSetUnlocked(_file, set);
  });

  Future<void> markAutoGranted(String pluginId) => _serialized(() async {
    final set = await _loadSetUnlocked(_autoGrantedFile);
    if (!set.add(pluginId)) return;
    await _saveSetUnlocked(_autoGrantedFile, set);
  });

  Future<void> _saveSetUnlocked(File target, Set<String> set) async {
    await target.parent.create(recursive: true);
    final tmp = File('${target.path}.tmp.$pid.${++_tmpSeq}');
    final sorted = set.toList()..sort();
    await tmp.writeAsString(jsonEncode(sorted));
    await tmp.rename(target.path);
  }

  /// Returns whether a bundled [def] should be installed/upgraded over
  /// [installedVersion] (null if not installed). Never overwrites dev mounts,
  /// and never tries to replace a signed install with an unsigned or
  /// differently-signed bundled asset.
  static bool shouldSeed({
    required BundledPluginDef def,
    required Set<String> dismissed,
    required String? installedVersion,
    required bool installedIsDev,
    String? installedSigner,
    String? bundledSigner,
  }) {
    if (dismissed.contains(def.id)) return false;
    if (installedIsDev) return false;
    if (installedSigner != null && installedSigner != bundledSigner) {
      return false;
    }
    if (installedVersion == null) return true;
    return PluginCatalog.isUpdateAvailable(def.version, installedVersion);
  }
}
