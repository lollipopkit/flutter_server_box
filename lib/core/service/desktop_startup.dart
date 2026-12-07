import 'dart:async';
import 'dart:io';

import 'package:dbus/dbus.dart';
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
/// launch-at-login via `launch_at_startup` (`nativeapi`) or the XDG Background
/// portal inside a Flatpak sandbox.
abstract final class DesktopStartup {
  /// CLI flags that suppress showing the main window at launch.
  static const minimizedFlags = {'--minimized', '--tray', '--hidden'};

  static const _portalDestination = 'org.freedesktop.portal.Desktop';
  static const _portalPath = '/org/freedesktop/portal/desktop';
  static const _backgroundInterface = 'org.freedesktop.portal.Background';
  static const _requestInterface = 'org.freedesktop.portal.Request';

  /// The launcher the Flatpak manifest installs as `/app/bin/serverbox`
  /// (`linux/packaging/flatpak/tech.lolli.toolbox.yml`, `command:`).
  @visibleForTesting
  static const flatpakCommand = 'serverbox';

  @visibleForTesting
  static LaunchAtLoginClient? Function()? clientFactoryOverride;

  @visibleForTesting
  static Future<bool> Function({
    required bool enabled,
    required List<String> commandline,
  })?
  flatpakPortalOverride;

  @visibleForTesting
  static bool? isFlatpakOverride;

  @visibleForTesting
  static DBusClient Function()? dbusClientOverride;

  static Future<bool>? _flatpakRequest;

  @visibleForTesting
  static Duration busCheckInterval = const Duration(seconds: 5);

  @visibleForTesting
  static bool? isLinuxOverride;

  @visibleForTesting
  static Map<String, String>? environmentOverride;

  static bool get _effectiveIsLinux => isLinuxOverride ?? isLinux;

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

  /// Returns whether the current process is running inside a Flatpak sandbox.
  @visibleForTesting
  static bool isFlatpakSandbox({
    Map<String, String>? environment,
    bool? isFlatpak,
  }) {
    if (isFlatpak != null) return isFlatpak;
    if (isFlatpakOverride != null) return isFlatpakOverride!;
    if (!_effectiveIsLinux) return false;
    final env = environment ?? environmentOverride ?? Platform.environment;
    final flatpakId = env['FLATPAK_ID'];
    if (flatpakId != null && flatpakId.isNotEmpty) return true;
    return File('/.flatpak-info').existsSync();
  }

  /// Resolves the per-user XDG autostart `.desktop` path on unsandboxed Linux.
  @visibleForTesting
  static String? resolveLinuxAutostartPath({
    Map<String, String>? environment,
  }) {
    final env = environment ?? environmentOverride ?? Platform.environment;
    final xdgConfig = env['XDG_CONFIG_HOME'];
    final String? configDir;
    if (xdgConfig != null && xdgConfig.isNotEmpty) {
      configDir = xdgConfig;
    } else {
      final home = env['HOME'];
      if (home == null || home.isEmpty) return null;
      configDir = '$home/.config';
    }
    final normalized = configDir.endsWith('/')
        ? configDir.substring(0, configDir.length - 1)
        : configDir;
    return '$normalized/autostart/${Miscs.pkgName}.desktop';
  }

  /// Returns whether a Linux `.desktop` autostart entry has been disabled by
  /// the user via `Hidden=true` or `X-GNOME-Autostart-enabled=false` inside
  /// the `[Desktop Entry]` group.
  @visibleForTesting
  static bool isLinuxDesktopEntryDisabled(String content) {
    var inDesktopEntry = false;
    for (final rawLine in content.split('\n')) {
      final line = rawLine.trim();
      if (line.isEmpty || line.startsWith('#')) continue;
      if (line.startsWith('[') && line.endsWith(']')) {
        inDesktopEntry = line == '[Desktop Entry]';
        continue;
      }
      if (!inDesktopEntry) continue;
      final eq = line.indexOf('=');
      if (eq <= 0) continue;
      final key = line.substring(0, eq).trim();
      final value = line.substring(eq + 1).trim().toLowerCase();
      if (key == 'Hidden' && value == 'true') return true;
      if (key == 'X-GNOME-Autostart-enabled' && value == 'false') return true;
    }
    return false;
  }

  /// Checks the existing Linux XDG `.desktop` file on disk for an external
  /// disable flag (`Hidden=true` or `X-GNOME-Autostart-enabled=false`).
  static Future<bool> _isLinuxAutostartExternallyDisabled() async {
    final path = resolveLinuxAutostartPath();
    if (path == null) return false;
    try {
      final file = File(path);
      if (!await file.exists()) return false;
      final content = await file.readAsString();
      return isLinuxDesktopEntryDisabled(content);
    } catch (e, s) {
      Loggers.app.warning('Failed to inspect Linux autostart entry', e, s);
      return false;
    }
  }

  /// Resolves the executable path and launch arguments for unsandboxed
  /// Windows/Linux builds.
  @visibleForTesting
  static ({String executable, List<String> args}) resolveProgram({
    required bool minimized,
    required bool isLinuxPlatform,
    Map<String, String>? environment,
    String? executablePath,
  }) {
    final extraArgs = minimized ? const ['--minimized'] : const <String>[];
    final env = environment ?? environmentOverride ?? Platform.environment;

    if (isLinuxPlatform) {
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

  /// Registers or removes autostart inside a Flatpak sandbox via the host
  /// `org.freedesktop.portal.Background` D-Bus portal.
  static Future<bool> _setFlatpakLaunchAtLogin({
    required bool enabled,
    required bool minimized,
  }) async {
    final commandline = [
      flatpakCommand,
      if (minimized) '--minimized',
    ];
    final override = flatpakPortalOverride;
    if (override != null) {
      return override(enabled: enabled, commandline: commandline);
    }

    final client = dbusClientOverride?.call() ?? DBusClient.session();
    StreamSubscription<DBusSignal>? responses;
    StreamSubscription<DBusNameOwnerChangedEvent>? owners;
    Timer? busCheck;
    try {
      // Connects inside the `try`: dbus.dart 0.7 does not report a failed
      // connection to the signal streams below.
      await client.ping();
      final requestHandle =
          'serverbox_${DateTime.now().microsecondsSinceEpoch}';

      // The portal's unique name, looked up before anything is sent. A
      // stream filtered by the well-known name learns the owner only after
      // its own lookup's reply is handled, dropping a `Response` read with it.
      // The request goes to this owner alone, and only it may answer.
      var portalOwner = await client.getNameOwner(_portalDestination);
      if (portalOwner == null) {
        await client.startServiceByName(_portalDestination);
        portalOwner = await client.getNameOwner(_portalDestination);
      }
      if (portalOwner == null) return false;
      final owner = portalOwner;

      // Subscribed before the call, without a path: the portal may answer
      // before its reply arrives. Signals are matched to the returned handle
      // once it is known.
      final early = <DBusObjectPath, DBusSignal>{};
      DBusObjectPath? requestPath;
      final response = Completer<DBusSignal>();
      void fail(Object e, [StackTrace? s]) {
        if (!response.isCompleted) response.completeError(e, s);
      }

      responses = DBusSignalStream(
        client,
        interface: _requestInterface,
        name: 'Response',
      ).listen((signal) {
        if (signal.sender != owner) return;
        final path = requestPath;
        if (path == null) {
          early[signal.path] = signal;
        } else if (signal.path == path && !response.isCompleted) {
          response.complete(signal);
        }
      }, onError: fail);
      // A portal that exits never answers.
      owners = client.nameOwnerChanged
          .where((e) => e.name == _portalDestination && e.oldOwner == owner)
          .listen(
            (_) => fail(StateError('Background portal exited')),
            onError: fail,
          );
      // dbus.dart reports a lost bus only to calls sent after it.
      busCheck = Timer.periodic(busCheckInterval, (_) {
        client.ping().catchError(fail);
      });

      final portal = DBusRemoteObject(
        client,
        name: owner,
        path: DBusObjectPath(_portalPath),
      );
      final options = <String, DBusValue>{
        'handle_token': DBusString(requestHandle),
        'autostart': DBusBoolean(enabled),
        'dbus-activatable': const DBusBoolean(false),
        if (enabled) 'commandline': DBusArray.string(commandline),
      };

      // Not awaited on its own: a portal exiting mid-call fails [response].
      unawaited(
        portal
            .callMethod(
              _backgroundInterface,
              'RequestBackground',
              [const DBusString(''), DBusDict.stringVariant(options)],
              replySignature: DBusSignature('o'),
            )
            .then((reply) {
              final path = reply.returnValues.first.asObjectPath();
              requestPath = path;
              final answered = early[path];
              if (answered != null && !response.isCompleted) {
                response.complete(answered);
              }
            }, onError: fail),
      );

      // No timeout: consent takes as long as the person needs, and failing
      // early would let a later grant apply after failure was reported.
      // `Request.Close` cannot withdraw a shown dialog either; the portal
      // handles it only once the dialog is answered.
      final signal = await response.future;
      if (signal.values.length < 2) return false;
      final code = signal.values[0].asUint32();
      if (code != 0) return false;
      final results = signal.values[1].asStringVariantDict();
      final grantedAutostart = results['autostart']?.asBoolean() ?? false;
      return enabled ? grantedAutostart : !grantedAutostart;
    } catch (e, s) {
      Loggers.app.warning('Flatpak Background portal request failed', e, s);
      return false;
    } finally {
      busCheck?.cancel();
      await responses?.cancel();
      await owners?.cancel();
      await client.close();
    }
  }

  /// Queries the OS for whether launch-at-login is currently enabled.
  ///
  /// Returns `null` when unsupported, inside a Flatpak sandbox (where the
  /// Background portal has no read-only status query), or if the query fails.
  static Future<bool?> getLaunchAtLogin() async {
    if (!isDesktop && clientFactoryOverride == null && isLinuxOverride != true) {
      return null;
    }
    if (isFlatpakSandbox()) return null;

    LaunchAtLoginClient? client;
    try {
      client = _createClient();
      if (client == null) return null;
      final enabled = client.isEnabled;
      if (enabled && _effectiveIsLinux) {
        if (await _isLinuxAutostartExternallyDisabled()) {
          return false;
        }
      }
      return enabled;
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
    if (!isDesktop &&
        clientFactoryOverride == null &&
        flatpakPortalOverride == null) {
      return false;
    }
    if (isFlatpakSandbox()) {
      // One request at a time: the last one answered is the entry kept, so
      // it must be the last one asked.
      final previous = _flatpakRequest;
      final request = () async {
        await previous;
        return _setFlatpakLaunchAtLogin(enabled: enabled, minimized: minimized);
      }();
      _flatpakRequest = request;
      return request;
    }

    LaunchAtLoginClient? client;
    try {
      client = _createClient();
      if (client == null) return false;
      if (!enabled) return client.disable();

      if (isWindows || _effectiveIsLinux) {
        final program = resolveProgram(
          minimized: minimized,
          isLinuxPlatform: _effectiveIsLinux,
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
  /// When both sides agree it is enabled on unsandboxed Windows/Linux,
  /// refreshes the entry so a relocated portable build or changed
  /// `startMinimized` setting stays in sync, without re-enabling a Linux
  /// `.desktop` entry that the user disabled externally.
  static Future<void> reconcile() async {
    if (!isDesktop && clientFactoryOverride == null) return;
    if (isFlatpakSandbox()) return;
    final osEnabled = await getLaunchAtLogin();
    if (osEnabled == null) return;
    final stored = Stores.setting.launchAtLogin.fetch();
    if (osEnabled != stored) {
      await Stores.setting.launchAtLogin.set(osEnabled);
      return;
    }
    if (osEnabled && (isWindows || _effectiveIsLinux)) {
      if (_effectiveIsLinux && await _isLinuxAutostartExternallyDisabled()) {
        await Stores.setting.launchAtLogin.set(false);
        return;
      }
      await setLaunchAtLogin(
        enabled: true,
        minimized: Stores.setting.startMinimized.fetch(),
      );
    }
  }
}
