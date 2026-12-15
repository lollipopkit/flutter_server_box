import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/monitor/terminal.dart';
import 'package:server_box/core/route/route_dial_service.dart';
import 'package:server_box/data/model/server/monitor/monitor_capabilities.dart';
import 'package:server_box/data/terminal/tmux/tmux_export.dart';

import '../helpers/route_fixture.dart';
import '../helpers/rust_lib_helper.dart';

/// End-to-end against a live `monitor` agent over HTTPS or loopback.
///
/// This path has no SSH in it: the agent runs the PTY itself, so the only
/// thing that can prove the client speaks the protocol correctly is a real
/// agent on the other end.
///
/// ```sh
/// SBM_E2E_MONITOR_URL=http://127.0.0.1:3771 \
/// SBM_E2E_MONITOR_PASSWORD=... \
/// flutter test test/e2e/monitor_terminal_e2e_test.dart
/// ```
///
/// Credentials come from the environment, never from the repo. Silently
/// skipped when unset.
void main() {
  final env = Platform.environment;
  final url = env['SBM_E2E_MONITOR_URL'];
  final pwd = env['SBM_E2E_MONITOR_PASSWORD'];

  if (url == null || pwd == null) {
    test(
      'monitor terminal e2e (skipped: SBM_E2E_MONITOR_* unset)',
      () {},
      skip: true,
    );
    return;
  }

  setUpAll(initRustLibForTest);

  final fx = monitorServerFixture(id: 'monitor-e2e', name: 'monitor-e2e', url: url, pwd: pwd);
  tearDown(RouteDialService.resetPoolsForTesting);
  MonitorShellBackend backendFor({bool supportsTmux = false}) =>
      MonitorShellBackend.forServer(
        fx.spi,
        routeGraph: fx.graph,
        supportsTmux: supportsTmux,
      );

  /// Opens a shell and returns it together with a buffer of everything it has
  /// written so far.
  Future<(MonitorShellBackend, MonitorShellSession, StringBuffer)> open() async {
    final backend = backendFor();
    final session = await backend.openShell(width: 80, height: 24) as MonitorShellSession;
    final seen = StringBuffer();
    session.stdout.listen((data) => seen.write(utf8.decode(data, allowMalformed: true)));
    return (backend, session, seen);
  }

  /// Polls rather than matching a single frame: a PTY splits output wherever
  /// it likes, so the marker can arrive across two of them.
  Future<void> waitFor(StringBuffer seen, String marker, {String? because}) {
    return Future.doWhile(() async {
      if (seen.toString().contains(marker)) return false;
      await Future.delayed(const Duration(milliseconds: 100));
      return true;
    }).timeout(
      const Duration(seconds: 20),
      onTimeout: () =>
          fail('${because ?? 'expected "$marker"'}; saw "$seen"'),
    );
  }

  test('opens a shell with no credentials at all', () async {
    final (backend, session, seen) = await open();
    addTearDown(backend.close);

    session.write(utf8.encode('echo passwordless-marker\n'));
    await waitFor(seen, 'passwordless-marker');

    // The shell runs as the agent's own account — the whole reason this needs
    // the agent to be an ordinary user rather than root. Which account that is
    // depends on where the agent was installed, so it is named explicitly
    // rather than guessed from this machine's environment.
    final shellUser = env['SBM_E2E_SHELL_USER'];
    if (shellUser != null) {
      expect(session.connectedUser, shellUser);
      session.write(utf8.encode('id -un\n'));
      await waitFor(seen, shellUser,
          because: 'the shell should be the agent account');
    } else {
      expect(session.connectedUser, isNotNull);
    }
  }, timeout: const Timeout(Duration(seconds: 60)));

  test('carries a resize to the shell', () async {
    final (backend, session, seen) = await open();
    addTearDown(backend.close);

    session.write(utf8.encode('echo ready\n'));
    await waitFor(seen, 'ready');

    session.resizeTerminal(100, 40);
    // Asked of the shell rather than assumed: a resize is a control message,
    // so nothing in the byte stream would otherwise show it arrived. `stty`
    // rather than `tput`, which needs ncurses and is absent on a stock Alpine.
    session.write(utf8.encode('stty size\n'));
    await waitFor(seen, '40 100',
        because: 'the shell should see the new size as rows then columns');
  }, timeout: const Timeout(Duration(seconds: 60)));

  test('ends the session when the shell exits', () async {
    final (backend, session, _) = await open();
    addTearDown(backend.close);

    session.write(utf8.encode('exit\n'));
    await session.done.timeout(
      const Duration(seconds: 20),
      onTimeout: () => fail('the page must learn the shell is gone, not hang'),
    );
  }, timeout: const Timeout(Duration(seconds: 60)));

  test('closing ends it too, and reports the source as unusable', () async {
    final (backend, session, seen) = await open();
    addTearDown(backend.close);

    session.write(utf8.encode('echo alive\n'));
    await waitFor(seen, 'alive');

    session.close();
    await session.done.timeout(const Duration(seconds: 10));
    // The keep-alive must fail once the session is over, or the page would
    // sit on a dead terminal believing it is healthy
    await expectLater(backend.ping(), throwsA(isA<StateError>()));
  }, timeout: const Timeout(Duration(seconds: 60)));

  test('refuses to run a second command on the one PTY', () async {
    final backend = backendFor();
    addTearDown(backend.close);

    expect(backend.supportsExec, isFalse);
    expect(
      () => backend.execute('id', width: 80, height: 24),
      throwsA(isA<UnsupportedError>()),
    );
  });

  group('tmux -CC control mode', () {
    test(
      'advertises tmux_control, discovers sessions via /exec, attaches, creates windows, and reattaches to a specific window',
      () async {
        final lease = await RouteDialService.acquireMonitor(
          fx.spi,
          graph: fx.graph,
        );
        addTearDown(lease.release);
        final caps = await lease.client.capabilities();
        expect(caps.access.ok, isTrue);
        expect(caps.features, contains(MonitorFeature.tmuxControl));
        expect(lease.client.supportsTmuxControl, isTrue);

        final backend = backendFor(supportsTmux: true);
        addTearDown(backend.close);

        final discovery = TmuxSession.runner(backend.runExec);
        addTearDown(discovery.dispose);
        final hasTmux = await discovery.isAvailable();
        if (!hasTmux) {
          markTestSkipped('tmux is not installed on the target Monitor host');
          return;
        }
        final tmuxBin = discovery.scanner.tmuxBin!;
        expect(await discovery.tryListSessions(), isNotNull);

        final sessionName =
            'sbm_e2e_${DateTime.now().millisecondsSinceEpoch}';
        addTearDown(() async {
          try {
            await backend.runExec(
              "'$tmuxBin' kill-session -t '$sessionName' 2>/dev/null || true",
              timeout: const Duration(seconds: 5),
            );
          } catch (_) {}
        });

        // 1. Open a new tmux -CC session by name.
        final raw1 = await backend.openTmuxControl(
          width: 100,
          height: 30,
          newSessionName: sessionName,
        );
        final client1 = TmuxControlClient(raw1);
        final shell1 = TmuxControlShellSession(client1, raw1);
        addTearDown(shell1.close);

        final out1 = StringBuffer();
        final sub1 = shell1.output.listen(
          (chunk) => out1.write(utf8.decode(chunk.data, allowMalformed: true)),
        );
        addTearDown(sub1.cancel);

        await client1.initialize(captureActivePane: false);
        shell1.resizeTerminal(100, 30);
        await client1.refreshState(captureActivePane: true);

        final snap1 = client1.snapshot;
        expect(snap1, isNotNull);
        expect(snap1!.session.name, sessionName);
        expect(snap1.windows.length, 1);
        expect(snap1.activePane, isNotNull);
        final sessionId = snap1.session.id;
        final firstWindow = snap1.activeWindow!;

        // 2. Drive interactive I/O through control mode.
        shell1.write(utf8.encode('echo sbm-monitor-tmux-e2e\n'));
        await waitFor(
          out1,
          'sbm-monitor-tmux-e2e',
          because: 'tmux -CC pane output should arrive over Monitor WebSocket',
        );

        // 3. Create a second window, verify it, then switch back to the first
        // window before detaching so reattaching with `secondWindowIndex`
        // proves explicit window selection rather than preserving the prior
        // active window.
        await client1.newWindow();
        await client1.refreshState(captureActivePane: true);
        final snap2 = client1.snapshot!;
        expect(snap2.windows.length, 2);
        final secondWindowIndex = snap2.activeWindow!.index;
        expect(secondWindowIndex, isNot(firstWindow.index));

        await client1.selectWindow(firstWindow.id);
        await client1.refreshState(captureActivePane: true);
        expect(client1.snapshot!.activeWindow?.id, firstWindow.id);
        expect(client1.snapshot!.activeWindow?.index, firstWindow.index);

        // 4. Close the first -CC attachment without killing the tmux session.
        shell1.close();
        await raw1.done.timeout(const Duration(seconds: 10));

        // 5. Discover the surviving session and windows over Monitor /exec.
        final sessions = await discovery.tryListSessions();
        expect(sessions, isNotNull);
        expect(
          sessions!.any((s) => s.id == sessionId && s.name == sessionName),
          isTrue,
        );
        final windows = await discovery.tryListWindows(sessionId.value);
        expect(windows, isNotNull);
        expect(windows!.length, 2);

        // 6. Reattach directly to the exact $id and second window index.
        final raw2 = await backend.openTmuxControl(
          width: 100,
          height: 30,
          sessionId: sessionId.value,
          windowIndex: secondWindowIndex,
        );
        final client2 = TmuxControlClient(raw2);
        final shell2 = TmuxControlShellSession(client2, raw2);
        addTearDown(shell2.close);

        await client2.initialize(captureActivePane: false);
        shell2.resizeTerminal(100, 30);
        await client2.refreshState(captureActivePane: true);

        final snap3 = client2.snapshot;
        expect(snap3, isNotNull);
        expect(snap3!.session.id, sessionId);
        expect(snap3.activeWindow?.index, secondWindowIndex);
      },
      timeout: const Timeout(Duration(seconds: 60)),
    );
  });
}
