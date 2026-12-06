import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/foundation.dart';
import 'package:launch_at_startup/launch_at_startup.dart';
import 'package:server_box/data/res/build_data.dart';
import 'package:server_box/data/res/misc.dart';
import 'package:server_box/data/store/stores.dart';

/// Thin abstraction over `nativeapi`'s [LaunchAtLogin] so tests can stub it
/// without touching OS startup entries.
@visibleForTesting
abstract interface class LaunchAtLoginClient {
  bool get isEnabled;
  bool setProgram(String executablePath, List<String> arguments);
  bool enable();
  bool disable();
  void dispose();
}

final class _NativeLaunchAtLoginClient implements LaunchAtLoginClient {
  _NativeLaunchAtLoginClient(this._handle);

  final LaunchAtLogin _handle;

  @override
  bool get isEnabled => _handle.isEnabled;

  @override
  bool setProgram(String executablePath, List<String> arguments) =>
      _handle.setProgram(executablePath, arguments);

  @override
  bool enable() => _handle.enable();

  @override
  bool disable() => _handle.disable();

  @override
  void dispose() => _handle.dispose();
}

/// Manages desktop startup behavior: CLI minimized flags and per-user
/// launch-at-login via `launch_at_startup` (`nativeapi`).
abstract final class DesktopStartup {
  /// CLI flags that suppress showing the main window at launch.
  static const minimizedFlags = {'--minimized', '--tray', '--hidden'};

  @visibleForTesting
  static LaunchAtLoginClient? Function()? clientFactoryOverride;

  /// Returns whether [args] asks the app to start hidden in the system tray.
  static bool hasMinimizedFlag(List<String> args) {
    for (final arg in args) {
      if (minimizedFlags.contains(arg)) return true;
    }
    return false;
  }

  /// Returns whether the initial desktop window should remain hidden at launch.
  static bool shouldStartMinimized({
    required List<String> args,
    required bool startMinimizedSetting,
  }) => startMinimizedSetting || hasMinimizedFlag(args);

  /// Resolves the executable path and launch arguments for Windows/Linux.
  @visibleForTesting
  static ({String executable, List<String> args}) resolveProgram({
    required bool minimized,
    required bool isLinuxPlatform,
    Map<String, String>? environment,
    String? executablePath,
    bool? isFlatpak,
  }) {
    final extraArgs = minimized ? const ['--minimized'] : const <String>[];
    final env = environment ?? Platform.environment;

    if (isLinuxPlatform) {
      final flatpakId = env['FLATPAK_ID'];
      final inFlatpak =
          isFlatpak ??
          ((flatpakId != null && flatpakId.isNotEmpty) ||
              File('/.flatpak-info').existsSync());
      if (inFlatpak) {
        final id = (flatpakId != null && flatpakId.isNotEmpty)
            ? flatpakId
            : Miscs.pkgName;
        return (executable: 'flatpak', args: ['run', id, ...extraArgs]);
      }

      final appImage = env['APPIMAGE'];
      if (appImage != null && appImage.isNotEmpty) {
        return (executable: appImage, args: extraArgs);
      }
    }

    return (
      executable: executablePath ?? Platform.resolvedExecutable,
      args: extraArgs,
    );
  }

  static LaunchAtLoginClient? _createClient() {
    final override = clientFactoryOverride;
    if (override != null) return override();

    if (!isDesktop || !LaunchAtLogin.isSupported()) return null;

    // On macOS, `create()` registers `SMAppService.mainApp`, whereas
    // `createWithId` targets a bundled login-item helper.
    final LaunchAtLogin? handle;
    if (isMacOS) {
      handle = LaunchAtLogin.create();
    } else if (isWindows) {
      handle = LaunchAtLogin.createWithIdAndDisplayName(
        BuildData.name,
        BuildData.name,
      );
    } else {
      handle = LaunchAtLogin.createWithIdAndDisplayName(
        Miscs.pkgName,
        BuildData.name,
      );
    }
    return handle == null ? null : _NativeLaunchAtLoginClient(handle);
  }

  /// Queries the OS for whether launch-at-login is currently enabled.
  ///
  /// Returns `null` when unsupported or if the platform query fails.
  static Future<bool?> getLaunchAtLogin() async {
    if (!isDesktop && clientFactoryOverride == null) return null;
    LaunchAtLoginClient? client;
    try {
      client = _createClient();
      if (client == null) return null;
      return client.isEnabled;
    } catch (e, s) {
      Loggers.app.warning('Failed to read launch-at-login state', e, s);
      return null;
    } finally {
      client?.dispose();
    }
  }

  /// Enables or disables launch-at-login for the current user.
  ///
  /// [minimized] passes `--minimized` on Windows and Linux; macOS
  /// `SMAppService` does not deliver custom CLI arguments and relies on
  /// [SettingStore.startMinimized] at launch.
  static Future<bool> setLaunchAtLogin({
    required bool enabled,
    required bool minimized,
  }) async {
    if (!isDesktop && clientFactoryOverride == null) return false;
    LaunchAtLoginClient? client;
    try {
      client = _createClient();
      if (client == null) return false;
      if (!enabled) return client.disable();

      if (isWindows || isLinux) {
        final program = resolveProgram(
          minimized: minimized,
          isLinuxPlatform: isLinux,
        );
        if (!client.setProgram(program.executable, program.args)) {
          return false;
        }
      }
      return client.enable();
    } catch (e, s) {
      Loggers.app.warning('Failed to update launch-at-login', e, s);
      return false;
    } finally {
      client?.dispose();
    }
  }

  /// Aligns [SettingStore.launchAtLogin] with the OS login-item state.
  ///
  /// When both sides agree it is enabled on Windows/Linux, refreshes the entry
  /// so a relocated portable build or changed `startMinimized` setting stays
  /// in sync.
  static Future<void> reconcile() async {
    if (!isDesktop && clientFactoryOverride == null) return;
    final osEnabled = await getLaunchAtLogin();
    if (osEnabled == null) return;
    final stored = Stores.setting.launchAtLogin.fetch();
    if (osEnabled != stored) {
      await Stores.setting.launchAtLogin.set(osEnabled);
      return;
    }
    if (osEnabled && (isWindows || isLinux)) {
      await setLaunchAtLogin(
        enabled: true,
        minimized: Stores.setting.startMinimized.fetch(),
      );
    }
  }
}
