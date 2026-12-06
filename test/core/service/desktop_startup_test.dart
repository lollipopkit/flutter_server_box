import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/service/desktop_startup.dart';
import 'package:server_box/data/res/build_data.dart';
import 'package:server_box/data/res/misc.dart';
import 'package:server_box/data/store/setting.dart';

final class _FakeLaunchAtLoginClient implements LaunchAtLoginClient {
  _FakeLaunchAtLoginClient({this.enabled = false});

  bool enabled;
  bool disposed = false;
  String? programPath;
  List<String>? programArgs;

  @override
  bool get isEnabled => enabled;

  @override
  bool setProgram(String executablePath, List<String> arguments) {
    programPath = executablePath;
    programArgs = List.of(arguments);
    return true;
  }

  @override
  bool enable() {
    enabled = true;
    return true;
  }

  @override
  bool disable() {
    enabled = false;
    return true;
  }

  @override
  void dispose() {
    disposed = true;
  }
}

void main() {
  tearDown(() {
    DesktopStartup.clientFactoryOverride = null;
    DesktopStartup.flatpakPortalOverride = null;
    DesktopStartup.isFlatpakOverride = null;
    DesktopStartup.isLinuxOverride = null;
    DesktopStartup.environmentOverride = null;
  });

  group('DesktopStartup CLI flags', () {
    test('hasMinimizedFlag recognizes --minimized, --tray, and --hidden', () {
      expect(DesktopStartup.hasMinimizedFlag(const []), isFalse);
      expect(DesktopStartup.hasMinimizedFlag(const ['--verbose']), isFalse);
      expect(DesktopStartup.hasMinimizedFlag(const ['--minimized']), isTrue);
      expect(DesktopStartup.hasMinimizedFlag(const ['--tray']), isTrue);
      expect(DesktopStartup.hasMinimizedFlag(const ['--hidden']), isTrue);
      expect(
        DesktopStartup.hasMinimizedFlag(const ['--foo', '--minimized', 'bar']),
        isTrue,
      );
    });

    test('shouldStartMinimized combines setting and CLI flags', () {
      expect(
        DesktopStartup.shouldStartMinimized(
          args: const [],
          startMinimizedSetting: false,
        ),
        isFalse,
      );
      expect(
        DesktopStartup.shouldStartMinimized(
          args: const [],
          startMinimizedSetting: true,
        ),
        isTrue,
      );
      expect(
        DesktopStartup.shouldStartMinimized(
          args: const ['--tray'],
          startMinimizedSetting: false,
        ),
        isTrue,
      );
    });
  });

  group('DesktopStartup resolveProgram & Linux XDG inspection', () {
    test('handles regular binary and AppImage on Linux', () {
      final regular = DesktopStartup.resolveProgram(
        minimized: false,
        isLinuxPlatform: true,
        environment: const {},
        executablePath: '/opt/ServerBox/ServerBox',
      );
      expect(regular.executable, '/opt/ServerBox/ServerBox');
      expect(regular.args, isEmpty);

      final appImage = DesktopStartup.resolveProgram(
        minimized: true,
        isLinuxPlatform: true,
        environment: const {'APPIMAGE': '/home/u/ServerBox.AppImage'},
        executablePath: '/tmp/.mount_xyz/ServerBox',
      );
      expect(appImage.executable, '/home/u/ServerBox.AppImage');
      expect(appImage.args, ['--minimized']);
    });

    test('ignores Linux env vars on non-Linux platforms', () {
      final win = DesktopStartup.resolveProgram(
        minimized: true,
        isLinuxPlatform: false,
        environment: const {'APPIMAGE': '/ignored'},
        executablePath: r'C:\Program Files\ServerBox\ServerBox.exe',
      );
      expect(win.executable, r'C:\Program Files\ServerBox\ServerBox.exe');
      expect(win.args, ['--minimized']);
    });

    test('isLinuxDesktopEntryDisabled detects Hidden and GNOME disabled flags', () {
      expect(
        DesktopStartup.isLinuxDesktopEntryDisabled(
          '[Desktop Entry]\nExec=/usr/bin/ServerBox\nX-GNOME-Autostart-enabled=true\n',
        ),
        isFalse,
      );
      expect(
        DesktopStartup.isLinuxDesktopEntryDisabled(
          '[Desktop Entry]\nExec=/usr/bin/ServerBox\nHidden=true\n',
        ),
        isTrue,
      );
      expect(
        DesktopStartup.isLinuxDesktopEntryDisabled(
          '[Desktop Entry]\nExec=/usr/bin/ServerBox\nX-GNOME-Autostart-enabled=false\n',
        ),
        isTrue,
      );
      expect(
        DesktopStartup.isLinuxDesktopEntryDisabled(
          '[Desktop Entry]\n# Hidden=true\nExec=/usr/bin/ServerBox\n',
        ),
        isFalse,
      );
      expect(
        DesktopStartup.isLinuxDesktopEntryDisabled(
          '[Desktop Entry]\nExec=/usr/bin/ServerBox\n'
          '[Desktop Action extra]\nHidden=true\nX-GNOME-Autostart-enabled=false\n',
        ),
        isFalse,
      );
    });

    test('getLaunchAtLogin returns false when Linux .desktop is externally disabled', () async {
      final tmp = await Directory.systemTemp.createTemp('sb_autostart_');
      addTearDown(() => tmp.delete(recursive: true));

      final autostartDir = Directory('${tmp.path}/autostart');
      await autostartDir.create(recursive: true);
      final desktopFile = File('${autostartDir.path}/${Miscs.pkgName}.desktop');
      await desktopFile.writeAsString(
        '[Desktop Entry]\nExec=/usr/bin/ServerBox\nX-GNOME-Autostart-enabled=false\n',
      );

      DesktopStartup.isLinuxOverride = true;
      DesktopStartup.isFlatpakOverride = false;
      DesktopStartup.environmentOverride = {'XDG_CONFIG_HOME': tmp.path};
      DesktopStartup.clientFactoryOverride = () =>
          _FakeLaunchAtLoginClient(enabled: true);

      expect(await DesktopStartup.getLaunchAtLogin(), isFalse);
    });
  });

  group('DesktopStartup Flatpak portal', () {
    test('routes Flatpak registration through Background portal and returns null on read', () async {
      var nativeCalled = false;
      DesktopStartup.isLinuxOverride = true;
      DesktopStartup.isFlatpakOverride = true;
      DesktopStartup.clientFactoryOverride = () {
        nativeCalled = true;
        return _FakeLaunchAtLoginClient(enabled: true);
      };

      bool? requestedEnabled;
      List<String>? requestedCommandline;
      var portalResult = true;
      DesktopStartup.flatpakPortalOverride = ({
        required bool enabled,
        required List<String> commandline,
      }) async {
        requestedEnabled = enabled;
        requestedCommandline = commandline;
        return portalResult;
      };

      expect(await DesktopStartup.getLaunchAtLogin(), isNull);
      expect(
        await DesktopStartup.setLaunchAtLogin(enabled: true, minimized: true),
        isTrue,
      );
      expect(requestedEnabled, isTrue);
      expect(requestedCommandline, [BuildData.name, '--minimized']);

      portalResult = false;
      expect(
        await DesktopStartup.setLaunchAtLogin(enabled: true, minimized: false),
        isFalse,
      );
      expect(requestedCommandline, [BuildData.name]);
      expect(nativeCalled, isFalse);
    });
  });

  group('DesktopStartup settings & native client', () {
    test('launchAtLogin and startMinimized are device-local keys', () {
      expect(SettingStore.deviceLocalKeys, contains('launchAtLogin'));
      expect(SettingStore.deviceLocalKeys, contains('startMinimized'));
    });

    test('getLaunchAtLogin and setLaunchAtLogin delegate and dispose client', () async {
      DesktopStartup.isFlatpakOverride = false;
      DesktopStartup.isLinuxOverride = false;
      final clients = <_FakeLaunchAtLoginClient>[];
      var state = false;
      DesktopStartup.clientFactoryOverride = () {
        final client = _FakeLaunchAtLoginClient(enabled: state);
        clients.add(client);
        return client;
      };

      expect(await DesktopStartup.getLaunchAtLogin(), isFalse);
      expect(clients.last.disposed, isTrue);

      expect(
        await DesktopStartup.setLaunchAtLogin(enabled: true, minimized: true),
        isTrue,
      );
      state = clients.last.enabled;
      expect(state, isTrue);
      expect(clients.last.disposed, isTrue);

      expect(await DesktopStartup.getLaunchAtLogin(), isTrue);
      expect(clients.last.disposed, isTrue);

      expect(
        await DesktopStartup.setLaunchAtLogin(enabled: false, minimized: false),
        isTrue,
      );
      state = clients.last.enabled;
      expect(state, isFalse);
      expect(clients.last.disposed, isTrue);
    });
  });
}
