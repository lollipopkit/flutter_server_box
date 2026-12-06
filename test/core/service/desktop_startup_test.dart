import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/service/desktop_startup.dart';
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

  group('DesktopStartup resolveProgram', () {
    test('handles regular binary, AppImage, and Flatpak on Linux', () {
      final regular = DesktopStartup.resolveProgram(
        minimized: false,
        isLinuxPlatform: true,
        environment: const {},
        executablePath: '/opt/ServerBox/ServerBox',
        isFlatpak: false,
      );
      expect(regular.executable, '/opt/ServerBox/ServerBox');
      expect(regular.args, isEmpty);

      final appImage = DesktopStartup.resolveProgram(
        minimized: true,
        isLinuxPlatform: true,
        environment: const {'APPIMAGE': '/home/u/ServerBox.AppImage'},
        executablePath: '/tmp/.mount_xyz/ServerBox',
        isFlatpak: false,
      );
      expect(appImage.executable, '/home/u/ServerBox.AppImage');
      expect(appImage.args, ['--minimized']);

      final flatpak = DesktopStartup.resolveProgram(
        minimized: true,
        isLinuxPlatform: true,
        environment: const {'FLATPAK_ID': 'tech.lolli.toolbox'},
        executablePath: '/app/bin/ServerBox',
        isFlatpak: true,
      );
      expect(flatpak.executable, 'flatpak');
      expect(flatpak.args, ['run', 'tech.lolli.toolbox', '--minimized']);

      final flatpakFallback = DesktopStartup.resolveProgram(
        minimized: false,
        isLinuxPlatform: true,
        environment: const {},
        executablePath: '/app/bin/ServerBox',
        isFlatpak: true,
      );
      expect(flatpakFallback.executable, 'flatpak');
      expect(flatpakFallback.args, ['run', Miscs.pkgName]);
    });

    test('ignores Linux env vars on non-Linux platforms', () {
      final win = DesktopStartup.resolveProgram(
        minimized: true,
        isLinuxPlatform: false,
        environment: const {
          'APPIMAGE': '/ignored',
          'FLATPAK_ID': 'ignored.id',
        },
        executablePath: r'C:\Program Files\ServerBox\ServerBox.exe',
      );
      expect(win.executable, r'C:\Program Files\ServerBox\ServerBox.exe');
      expect(win.args, ['--minimized']);
    });
  });

  group('DesktopStartup settings & native client', () {
    test('launchAtLogin and startMinimized are device-local keys', () {
      expect(SettingStore.deviceLocalKeys, contains('launchAtLogin'));
      expect(SettingStore.deviceLocalKeys, contains('startMinimized'));
    });

    test('getLaunchAtLogin and setLaunchAtLogin delegate and dispose client', () async {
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
