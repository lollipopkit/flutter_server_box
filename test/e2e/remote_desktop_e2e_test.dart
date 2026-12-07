// End-to-end Remote Desktop tests against a real Alpine container running
// OpenSSH, TigerVNC (Xvnc), and xrdp (TLS). Run via
// `scripts/remote-desktop-e2e.sh`, which builds the image and sets the opt-in
// flag.

import 'dart:async';
import 'dart:io';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/src/rust/api/remote_desktop.dart' as ffi;

import '../helpers/rust_lib_helper.dart';

const _imageName = 'serverbox-remote-desktop-e2e';
const _runFlag = 'SBM_E2E_REMOTE_DESKTOP';

bool _hasImage() {
  try {
    final res = Process.runSync('docker', ['image', 'inspect', _imageName]);
    return res.exitCode == 0;
  } catch (_) {
    return false;
  }
}

int _mappedPort(String container, int containerPort) {
  final res = Process.runSync('docker', [
    'port',
    container,
    '$containerPort/tcp',
  ]);
  expect(
    res.exitCode,
    0,
    reason: 'docker port $container $containerPort failed: ${res.stderr}',
  );
  final line = (res.stdout as String).trim().split('\n').first;
  return int.parse(line.split(':').last);
}

Future<void> _waitForContainerServices(
  String container, {
  Duration timeout = const Duration(seconds: 20),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    final res = await Process.run('docker', [
      'exec',
      container,
      'sh',
      '-c',
      'nc -z 127.0.0.1 2222 && nc -z 127.0.0.1 3389 && nc -z 127.0.0.1 5901 && nc -z 127.0.0.1 5902',
    ]);
    if (res.exitCode == 0) return;
    await Future<void>.delayed(const Duration(milliseconds: 150));
  }
  throw TimeoutException('container $container services did not become ready in $timeout');
}

/// Pumps events from [handle] until [predicate] returns true or [timeout]
/// expires, returning all observed events.
Future<List<ffi.RemoteDesktopEvent>> _collectUntil(
  ffi.RemoteDesktopSessionHandle handle,
  bool Function(ffi.RemoteDesktopEvent event) predicate, {
  Duration timeout = const Duration(seconds: 12),
}) async {
  final events = <ffi.RemoteDesktopEvent>[];
  final deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    final remaining = deadline.difference(DateTime.now());
    if (remaining <= Duration.zero) break;
    final ffi.RemoteDesktopEvent? ev;
    try {
      ev = await handle.nextEvent().timeout(remaining);
    } on TimeoutException {
      break;
    }
    if (ev == null) break;
    events.add(ev);
    if (predicate(ev)) return events;
  }
  return events;
}

/// Starts a real SSH local TCP tunnel via [client] forwarding loopback traffic
/// to `127.0.0.1:[remotePort]` inside the container.
Future<(ServerSocket, int)> _openSshTunnel(
  SSHClient client,
  int remotePort,
) async {
  final listener = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  listener.listen((local) async {
    try {
      final channel = await client.forwardLocal('127.0.0.1', remotePort);
      unawaited(
        local.cast<List<int>>().pipe(channel.sink).catchError((Object _) {}),
      );
      unawaited(
        channel.stream.cast<List<int>>().pipe(local).catchError((Object _) {}),
      );
    } catch (_) {
      local.destroy();
    }
  });
  return (listener, listener.port);
}

void main() {
  final optedIn = Platform.environment[_runFlag] == '1';
  final skipReason = !optedIn
      ? 'set $_runFlag=1 (or run scripts/remote-desktop-e2e.sh)'
      : null;

  group('Remote Desktop real Docker E2E (sshd + TigerVNC + xrdp)', skip: skipReason, () {
    String? containerName;
    late int sshPort;
    late int rdpPort;
    late int vncPort1;
    late int vncPort2;
    late String expectedRdpCertSha256;

    setUpAll(() async {
      if (!_hasImage()) {
        fail(
          'docker image $_imageName not built (run scripts/remote-desktop-e2e.sh)',
        );
      }
      await initRustLibForTest();
      final name = 'sb-rd-e2e-$pid-${DateTime.now().millisecondsSinceEpoch}';
      final run = Process.runSync('docker', [
        'run',
        '-d',
        '--rm',
        '--name',
        name,
        '-p',
        '127.0.0.1::2222',
        '-p',
        '127.0.0.1::3389',
        '-p',
        '127.0.0.1::5901',
        '-p',
        '127.0.0.1::5902',
        _imageName,
      ]);
      expect(run.exitCode, 0, reason: 'docker run failed: ${run.stderr}');
      containerName = name;

      sshPort = _mappedPort(name, 2222);
      rdpPort = _mappedPort(name, 3389);
      vncPort1 = _mappedPort(name, 5901);
      vncPort2 = _mappedPort(name, 5902);

      await _waitForContainerServices(name);

      final fp = Process.runSync('docker', [
        'exec',
        name,
        'sh',
        '-c',
        'openssl x509 -in /etc/xrdp/cert.pem -noout -fingerprint -sha256 | cut -d= -f2',
      ]);
      expect(fp.exitCode, 0, reason: 'cert fingerprint failed: ${fp.stderr}');
      expectedRdpCertSha256 = (fp.stdout as String).trim().toUpperCase();
    });

    tearDownAll(() {
      if (containerName case final name?) {
        Process.runSync('docker', ['rm', '-f', name]);
      }
    });

    test('VNC direct: connects to TigerVNC, receives 800x600 BGRA frame, handles input & clipboard', () async {
      final handle = ffi.RemoteDesktopSessionHandle.startVnc(
        params: ffi.VncSessionParams(
          connectHost: '127.0.0.1',
          connectPort: vncPort1,
          password: 'testpass',
          shared: true,
        ),
      );
      addTearDown(handle.close);

      final events = await _collectUntil(
        handle,
        (e) => e is ffi.RemoteDesktopEvent_Frame,
      );
      final frame = events.whereType<ffi.RemoteDesktopEvent_Frame>().firstOrNull;
      expect(frame, isNotNull, reason: 'events: $events');
      expect(frame!.width, 800);
      expect(frame.height, 600);
      expect(frame.bgra.length, 800 * 600 * 4);
      expect(frame.sequence >= BigInt.one, isTrue);

      // Exercise real pointer, key, and clipboard commands against Xvnc.
      handle.sendPointer(x: 100, y: 100, buttons: 0);
      handle.sendKey(code: 0x0061, down: true, extended: false);
      handle.sendKey(code: 0x0061, down: false, extended: false);
      handle.sendClipboardText(text: 'serverbox-e2e');
      handle.close();

      final closing = await _collectUntil(
        handle,
        (e) => e is ffi.RemoteDesktopEvent_Ended,
        timeout: const Duration(seconds: 5),
      );
      final ended = closing.whereType<ffi.RemoteDesktopEvent_Ended>().lastOrNull;
      expect(ended?.reason, ffi.RemoteDesktopEndReason.closedByUser);
    });

    test('VNC wrong password: fails with AuthenticationFailed', () async {
      final handle = ffi.RemoteDesktopSessionHandle.startVnc(
        params: ffi.VncSessionParams(
          connectHost: '127.0.0.1',
          connectPort: vncPort1,
          password: 'wrongpwd',
          shared: true,
        ),
      );
      addTearDown(handle.close);

      final events = await _collectUntil(
        handle,
        (e) => e is ffi.RemoteDesktopEvent_Ended,
      );
      final ended = events.whereType<ffi.RemoteDesktopEvent_Ended>().lastOrNull;
      expect(ended, isNotNull, reason: 'events: $events');
      expect(ended!.reason, ffi.RemoteDesktopEndReason.authenticationFailed);
    });

    test('VNC reconnect: second handle starts fresh sequence and delivers 640x480 frame', () async {
      final first = ffi.RemoteDesktopSessionHandle.startVnc(
        params: ffi.VncSessionParams(
          connectHost: '127.0.0.1',
          connectPort: vncPort1,
          password: 'testpass',
          shared: true,
        ),
      );
      addTearDown(first.close);
      final ev1 = await _collectUntil(first, (e) => e is ffi.RemoteDesktopEvent_Frame);
      final f1 = ev1.whereType<ffi.RemoteDesktopEvent_Frame>().firstOrNull;
      expect(f1, isNotNull, reason: 'first session events: $ev1');
      expect((f1!.width, f1.height), (800, 600));
      first.close();

      final second = ffi.RemoteDesktopSessionHandle.startVnc(
        params: ffi.VncSessionParams(
          connectHost: '127.0.0.1',
          connectPort: vncPort2,
          password: 'testpass',
          shared: true,
        ),
      );
      addTearDown(second.close);
      final ev2 = await _collectUntil(second, (e) => e is ffi.RemoteDesktopEvent_Frame);
      final f2 = ev2.whereType<ffi.RemoteDesktopEvent_Frame>().firstOrNull;
      expect(f2, isNotNull, reason: 'second session events: $ev2');
      expect((f2!.width, f2.height), (640, 480));
      expect(f2.sequence >= BigInt.one, isTrue);
    });

    test('RDP direct (xrdp TLS): prompts untrusted cert, pins SHA-256, and streams real frames', () async {
      // 1. First attempt without trustedCertSha256 must surface CertificateRequest.
      final probe = ffi.RemoteDesktopSessionHandle.startRdp(
        params: ffi.RdpSessionParams(
          connectHost: '127.0.0.1',
          connectPort: rdpPort,
          serverName: 'serverbox-rdp-e2e',
          serverPort: 3389,
          username: 'testuser',
          password: 'testpass',
          width: 800,
          height: 600,
          scaleFactor: 100,
        ),
      );
      addTearDown(probe.close);

      final probeEvents = await _collectUntil(
        probe,
        (e) =>
            e is ffi.RemoteDesktopEvent_CertificateRequest ||
            e is ffi.RemoteDesktopEvent_Ended,
      );
      final certReq = probeEvents
          .whereType<ffi.RemoteDesktopEvent_CertificateRequest>()
          .firstOrNull;
      expect(certReq, isNotNull, reason: 'probe events: $probeEvents');
      expect(certReq!.sha256.toUpperCase(), expectedRdpCertSha256);
      probe.close();

      // 2. Second attempt pinning the reported SHA-256 connects and draws frames.
      final session = ffi.RemoteDesktopSessionHandle.startRdp(
        params: ffi.RdpSessionParams(
          connectHost: '127.0.0.1',
          connectPort: rdpPort,
          serverName: 'serverbox-rdp-e2e',
          serverPort: 3389,
          username: 'testuser',
          password: 'testpass',
          trustedCertSha256: certReq.sha256,
          width: 800,
          height: 600,
          scaleFactor: 100,
        ),
      );
      addTearDown(session.close);

      final rdpEvents = await _collectUntil(
        session,
        (e) => e is ffi.RemoteDesktopEvent_Frame || e is ffi.RemoteDesktopEvent_Ended,
        timeout: const Duration(seconds: 15),
      );
      final frame = rdpEvents.whereType<ffi.RemoteDesktopEvent_Frame>().firstOrNull;
      expect(frame, isNotNull, reason: 'rdp events: $rdpEvents');
      expect(frame!.width, greaterThan(0));
      expect(frame.height, greaterThan(0));
      expect(frame.bgra.length, frame.width * frame.height * 4);

      session.sendPointer(x: 120, y: 120, buttons: 0);
      session.sendKey(code: 0x1e, down: true, extended: false);
      session.sendKey(code: 0x1e, down: false, extended: false);
      session.close();
    });

    test('SSH tunnel: VNC and RDP both connect and stream frames over real sshd forwardLocal', () async {
      final socket = await SSHSocket.connect('127.0.0.1', sshPort);
      final client = SSHClient(
        socket,
        username: 'testuser',
        onPasswordRequest: () => 'testpass',
        onVerifyHostKey: (_, _) => true,
      );
      addTearDown(client.close);
      await client.authenticated;

      // VNC over SSH tunnel
      final (vncListener, vncTunnelPort) = await _openSshTunnel(client, 5901);
      addTearDown(vncListener.close);
      final vnc = ffi.RemoteDesktopSessionHandle.startVnc(
        params: ffi.VncSessionParams(
          connectHost: '127.0.0.1',
          connectPort: vncTunnelPort,
          password: 'testpass',
          shared: true,
        ),
      );
      addTearDown(vnc.close);
      final vncEvents = await _collectUntil(vnc, (e) => e is ffi.RemoteDesktopEvent_Frame);
      final vncFrame = vncEvents.whereType<ffi.RemoteDesktopEvent_Frame>().firstOrNull;
      expect(vncFrame, isNotNull, reason: 'tunneled vnc events: $vncEvents');
      expect((vncFrame!.width, vncFrame.height), (800, 600));
      vnc.close();

      // RDP over SSH tunnel
      final (rdpListener, rdpTunnelPort) = await _openSshTunnel(client, 3389);
      addTearDown(rdpListener.close);
      final rdp = ffi.RemoteDesktopSessionHandle.startRdp(
        params: ffi.RdpSessionParams(
          connectHost: '127.0.0.1',
          connectPort: rdpTunnelPort,
          serverName: 'serverbox-rdp-e2e',
          serverPort: 3389,
          username: 'testuser',
          password: 'testpass',
          trustedCertSha256: expectedRdpCertSha256,
          width: 800,
          height: 600,
          scaleFactor: 100,
        ),
      );
      addTearDown(rdp.close);
      final rdpEvents = await _collectUntil(
        rdp,
        (e) => e is ffi.RemoteDesktopEvent_Frame || e is ffi.RemoteDesktopEvent_Ended,
        timeout: const Duration(seconds: 15),
      );
      final rdpFrame = rdpEvents.whereType<ffi.RemoteDesktopEvent_Frame>().firstOrNull;
      expect(rdpFrame, isNotNull, reason: 'tunneled rdp events: $rdpEvents');
      expect(rdpFrame!.bgra.length, rdpFrame.width * rdpFrame.height * 4);
      rdp.close();
    });
  });
}
