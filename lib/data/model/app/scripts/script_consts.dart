
import 'package:flutter/foundation.dart';
import 'package:server_box/src/rust/api/parser.dart' as rs show SystemType;
import 'package:server_box/src/rust/api/script.dart' as ffi;

/// Per-connection script directory state.
///
/// Script version, filenames, default directories, path assembly, content,
/// markers, headers, and output splitting live in `sbm_parser::script`.
class ScriptPaths {
  ScriptPaths._();

  /// Tracks only servers whose directory was switched away from the default
  /// temp dir (or explicitly toggled). Read-only lookups never populate this.
  static final Map<(String, bool), bool> _useHomeMap = <(String, bool), bool>{};

  static rs.SystemType _system(bool isWindows) =>
      isWindows ? rs.SystemType.windows : rs.SystemType.linux;

  /// Returns the current script directory for [id].
  ///
  /// Starts with the platform's temporary directory. [switchScriptDir] changes
  /// it to the home-directory location when the temporary path is unavailable.
  static String getScriptDir(String id, {bool isWindows = false}) {
    final dirs = ffi.scriptDefaultDirs(system: _system(isWindows));
    return (_useHomeMap[(id, isWindows)] ?? false) ? dirs.home : dirs.tmp;
  }

  /// Switches between the temporary and home script directories.
  static String switchScriptDir(String id, {bool isWindows = false}) {
    final key = (id, isWindows);
    final useHome = !(_useHomeMap[key] ?? false);
    _useHomeMap[key] = useHome;
    final dirs = ffi.scriptDefaultDirs(system: _system(isWindows));
    return useHome ? dirs.home : dirs.tmp;
  }

  /// Returns the full script path for [id].
  static String getScriptPath(String id, {bool isWindows = false}) {
    final system = _system(isWindows);
    final dir = getScriptDir(id, isWindows: isWindows);
    return ffi.scriptPath(system: system, dir: dir);
  }

  @visibleForTesting
  static bool hasEntryForTest(String id, {bool isWindows = false}) =>
      _useHomeMap.containsKey((id, isWindows));

  @visibleForTesting
  static void clearForTest() => _useHomeMap.clear();
}
