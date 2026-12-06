import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dbus/dbus.dart';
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

typedef _PortalRequest = ({
  DBusObjectPath expected,
  DBusObjectPath handle,
  Map<String, DBusValue> options,
});

/// `org.freedesktop.portal.Background` on an in-process bus.
final class _FakePortal extends DBusObject {
  _FakePortal() : super(DBusObjectPath('/org/freedesktop/portal/desktop'));

  final requests = StreamController<_PortalRequest>.broadcast();

  /// Overrides the request handle returned to the caller.
  DBusObjectPath? handle;

  /// Leaves the bus before answering the call.
  bool exitOnRequest = false;

  /// Runs before the call is answered.
  Future<void> Function(_PortalRequest request)? beforeReply;

  @override
  Future<DBusMethodResponse> handleMethodCall(DBusMethodCall call) async {
    if (call.interface != 'org.freedesktop.portal.Background' ||
        call.name != 'RequestBackground') {
      return DBusMethodErrorResponse.unknownMethod();
    }
    if (exitOnRequest) {
      await client!.close();
      return DBusMethodErrorResponse.failed();
    }
    final options = call.values[1].asStringVariantDict();
    final sender = call.sender!.replaceFirst(':', '').replaceAll('.', '_');
    final token = options['handle_token']!.asString();
    final expected = DBusObjectPath(
      '/org/freedesktop/portal/desktop/request/$sender/$token',
    );
    final returned = handle ?? expected;
    final request = (expected: expected, handle: returned, options: options);
    requests.add(request);
    await beforeReply?.call(request);
    return DBusMethodSuccessResponse([returned]);
  }

  Future<void> respond(DBusObjectPath path, int code, {bool? autostart}) =>
      client!.emitSignal(
        path: path,
        interface: 'org.freedesktop.portal.Request',
        name: 'Response',
        values: [
          DBusUint32(code),
          DBusDict.stringVariant({
            if (autostart != null) 'autostart': DBusBoolean(autostart),
          }),
        ],
      );
}

/// Starts a bus owning the portal name and points [DesktopStartup] at it.
Future<
  ({_FakePortal portal, DBusClient owner, DBusServer server, DBusAddress bus})
>
_startPortal({bool coalesce = false}) async {
  final dir = Directory.systemTemp.createTempSync('sbx_dbus');
  final server = DBusServer();
  final address = await server.listenAddress(
    DBusAddress.unix(path: '${dir.path}/bus'),
  );
  final proxy = coalesce
      ? await _CoalescingProxy.start('${dir.path}/bus', '${dir.path}/proxy')
      : null;
  final appAddress = proxy == null
      ? address
      : DBusAddress.unix(path: '${dir.path}/proxy');
  // dbus.dart reads the uid for EXTERNAL on Linux only; its server ignores it.
  DBusClient connect(DBusAddress address) =>
      DBusClient(address, authClient: DBusAuthClient(uid: '0'));
  final owner = connect(address);
  final portal = _FakePortal();
  await owner.requestName('org.freedesktop.portal.Desktop');
  await owner.registerObject(portal);
  addTearDown(() async {
    await owner.close();
    await proxy?.close();
    await server.close();
    dir.deleteSync(recursive: true);
  });
  DesktopStartup.isLinuxOverride = true;
  DesktopStartup.isFlatpakOverride = true;
  DesktopStartup.dbusClientOverride = () => connect(appAddress);
  return (portal: portal, owner: owner, server: server, bus: address);
}

/// Relays a unix socket to the bus at [busPath], handing on what the bus
/// sends in one write once it has been quiet for a moment, so messages sent
/// together arrive in one read.
final class _CoalescingProxy {
  _CoalescingProxy._(this._server);

  static const _quiet = Duration(milliseconds: 50);

  final ServerSocket _server;
  final _sockets = <Socket>[];

  static Future<_CoalescingProxy> start(String busPath, String path) async {
    final proxy = _CoalescingProxy._(
      await ServerSocket.bind(
        InternetAddress(path, type: InternetAddressType.unix),
        0,
      ),
    );
    proxy._server.listen((app) async {
      final bus = await Socket.connect(
        InternetAddress(busPath, type: InternetAddressType.unix),
        0,
      );
      proxy._sockets.addAll([app, bus]);
      // A write after the other side closed fails there; nothing to report.
      app.done.ignore();
      bus.done.ignore();
      final pending = BytesBuilder(copy: false);
      Timer? flush;
      var open = true;
      void close() {
        if (!open) return;
        open = false;
        flush?.cancel();
        app.destroy();
        bus.destroy();
      }

      app.listen(bus.add, onDone: close, onError: (_) => close());
      bus.listen(
        (data) {
          pending.add(data);
          flush?.cancel();
          flush = Timer(_quiet, () {
            if (open) app.add(pending.takeBytes());
          });
        },
        onDone: () {
          if (open && pending.isNotEmpty) app.add(pending.takeBytes());
          close();
        },
        onError: (_) => close(),
      );
    });
    return proxy;
  }

  Future<void> close() async {
    await _server.close();
    for (final socket in _sockets) {
      socket.destroy();
    }
  }
}

void main() {
  tearDown(() {
    DesktopStartup.clientFactoryOverride = null;
    DesktopStartup.flatpakPortalOverride = null;
    DesktopStartup.dbusClientOverride = null;
    DesktopStartup.busCheckInterval = const Duration(seconds: 5);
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
      expect(requestedCommandline, ['serverbox', '--minimized']);

      portalResult = false;
      expect(
        await DesktopStartup.setLaunchAtLogin(enabled: true, minimized: false),
        isFalse,
      );
      expect(requestedCommandline, ['serverbox']);
      expect(nativeCalled, isFalse);
    });

    test('launcher is the Flatpak manifest command', () {
      final manifest = File(
        'linux/packaging/flatpak/tech.lolli.toolbox.yml',
      ).readAsLinesSync();
      final command = manifest
          .firstWhere((l) => l.startsWith('command:'))
          .substring('command:'.length)
          .trim();
      expect(command, 'serverbox');
      expect(DesktopStartup.flatpakCommand, command);
    });

    test('waits for consent however long it takes', () async {
      final (:portal, owner: _, server: _, bus: _) = await _startPortal();
      final requested = portal.requests.stream.first;
      var done = false;
      final result = DesktopStartup.setLaunchAtLogin(
        enabled: true,
        minimized: true,
      ).whenComplete(() => done = true);

      final request = await requested;
      expect(
        request.options['commandline']!.asStringArray(),
        ['serverbox', '--minimized'],
      );
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(done, isFalse);

      await portal.respond(request.handle, 0, autostart: true);
      expect(await result, isTrue);
    });

    test('matches the response to the returned handle', () async {
      final (:portal, owner: _, server: _, bus: _) = await _startPortal();
      portal.handle = DBusObjectPath(
        '/org/freedesktop/portal/desktop/request/legacy/1',
      );
      portal.requests.stream.listen((request) async {
        await portal.respond(request.expected, 0, autostart: false);
        await portal.respond(request.handle, 0, autostart: true);
      });

      expect(
        await DesktopStartup.setLaunchAtLogin(enabled: true, minimized: false),
        isTrue,
      );
    });

    test('takes a response read together with the name lookup', () async {
      final (:portal, owner: _, server: _, bus: _) = await _startPortal(
        coalesce: true,
      );
      portal.beforeReply = (request) =>
          portal.respond(request.handle, 0, autostart: true);

      expect(
        await DesktopStartup.setLaunchAtLogin(enabled: true, minimized: false),
        isTrue,
      );
    });

    test('ignores a response from another connection', () async {
      final (:portal, :owner, server: _, :bus) = await _startPortal();
      final imposter = DBusClient(
        bus,
        authClient: DBusAuthClient(uid: '0'),
      );
      addTearDown(imposter.close);
      // The forged success comes last, so only the sender check rejects it.
      portal.beforeReply = (request) async {
        await portal.respond(request.handle, 1);
        await owner.ping();
        await imposter.emitSignal(
          path: request.handle,
          interface: 'org.freedesktop.portal.Request',
          name: 'Response',
          values: [
            const DBusUint32(0),
            DBusDict.stringVariant({'autostart': const DBusBoolean(true)}),
          ],
        );
        await imposter.ping();
      };

      expect(
        await DesktopStartup.setLaunchAtLogin(enabled: true, minimized: false),
        isFalse,
      );
    });

    test('fails on denial', () async {
      final (:portal, owner: _, server: _, bus: _) = await _startPortal();
      portal.requests.stream.listen(
        (request) => portal.respond(request.handle, 1),
      );

      expect(
        await DesktopStartup.setLaunchAtLogin(enabled: true, minimized: false),
        isFalse,
      );
    });

    test('fails when the portal exits before answering', () async {
      final (:portal, :owner, server: _, bus: _) = await _startPortal();
      final requested = portal.requests.stream.first;
      final result = DesktopStartup.setLaunchAtLogin(
        enabled: true,
        minimized: false,
      );

      await requested;
      await owner.close();
      expect(await result, isFalse);
    });

    test('fails when the session bus is lost', () async {
      final (:portal, owner: _, :server, bus: _) = await _startPortal();
      DesktopStartup.busCheckInterval = const Duration(milliseconds: 50);
      final requested = portal.requests.stream.first;
      final result = DesktopStartup.setLaunchAtLogin(
        enabled: true,
        minimized: false,
      );

      await requested;
      await server.close();
      expect(await result, isFalse);
    });

    test('fails when the portal exits during the call', () async {
      final (:portal, owner: _, server: _, bus: _) = await _startPortal();
      portal.exitOnRequest = true;

      expect(
        await DesktopStartup.setLaunchAtLogin(enabled: true, minimized: false),
        isFalse,
      );
    });

    test('asks one request at a time, in order', () async {
      final (:portal, owner: _, server: _, bus: _) = await _startPortal();
      final requests = StreamIterator(portal.requests.stream);
      final first = DesktopStartup.setLaunchAtLogin(
        enabled: true,
        minimized: false,
      );
      final second = DesktopStartup.setLaunchAtLogin(
        enabled: true,
        minimized: true,
      );

      expect(await requests.moveNext(), isTrue);
      final asked = requests.current;
      expect(asked.options['commandline']!.asStringArray(), ['serverbox']);
      var secondAsked = false;
      final next = requests.moveNext().then((_) => secondAsked = true);
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(secondAsked, isFalse);

      await portal.respond(asked.handle, 0, autostart: true);
      expect(await first, isTrue);
      await next;
      expect(
        requests.current.options['commandline']!.asStringArray(),
        ['serverbox', '--minimized'],
      );
      await portal.respond(requests.current.handle, 0, autostart: true);
      expect(await second, isTrue);
      await requests.cancel();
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
