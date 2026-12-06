import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/model/terminal/shell_backend.dart';
import 'package:server_box/data/terminal/terminal_session.dart';
import 'package:server_box/data/terminal/terminal_source.dart';
import 'package:server_box/data/terminal/tmux/tmux_control_client.dart';
import 'package:server_box/data/terminal/tmux/tmux_control_shell_session.dart';
import 'package:server_box/data/terminal/tmux/tmux_ids.dart';
import 'package:xterm_plus/core.dart';

/// Runs the CC parser and command queue against the real tmux binary.
///
/// The fake-shell tests prove bookkeeping; this test proves the protocol bytes
/// a PTY actually emits, including the DCS handshake, escaped `%output`, stable
/// IDs, and command result guards.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('TmuxControlClient speaks real tmux control mode', () async {
    if (Platform.isWindows) {
      markTestSkipped('the real-PTY tmux harness is POSIX-only');
      return;
    }
    final ProcessResult version;
    try {
      version = Process.runSync('tmux', ['-V']);
    } on ProcessException {
      markTestSkipped('tmux is not installed');
      return;
    }
    if (version.exitCode != 0) {
      markTestSkipped('tmux is not installed');
      return;
    }

    final tempDir = await Directory.systemTemp.createTemp(
      'server-box-tmux-cc-',
    );
    final socketName =
        'sb${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}';
    final pty = await _startTmuxControlProcess(socketName, tempDir.path);
    final shell = _PtyShellSession(pty);
    final client = TmuxControlClient(shell);
    final output = StringBuffer();
    final echoed = Completer<void>();
    StreamSubscription<void>? subscription;

    try {
      subscription = client.paneOutput.listen((event) {
        if (event.paneId != client.snapshot?.activePaneId) return;
        output.write(utf8.decode(event.data, allowMalformed: true));
        if (output.toString().contains('serverbox-cc-real-input')) {
          if (!echoed.isCompleted) echoed.complete();
        }
      });

      await client.initialize().timeout(const Duration(seconds: 10));

      expect(client.snapshot, isNotNull);
      expect(client.snapshot!.session.id.value, startsWith(r'$'));
      expect(client.snapshot!.session.name, 'serverbox_real');
      expect(client.snapshot!.activeWindowId.value, startsWith('@'));
      expect(client.snapshot!.activePaneId.value, startsWith('%'));

      client.sendInput(utf8.encode('serverbox-cc-real-input\n'));
      await echoed.future.timeout(const Duration(seconds: 5));

      final created = await client.runRequired(
        "new-window -d -P -F '#{window_id}' -n second cat",
      );
      final secondWindowId = TmuxWindowId.parse(created.output.trim());
      expect(secondWindowId.value, startsWith('@'));
      await client.refreshState(captureActivePane: true);
      expect(client.snapshot!.windows, hasLength(2));

      await client.selectWindow(secondWindowId);
      expect(client.snapshot!.activeWindowId, secondWindowId);
      expect(
        client.snapshot!.windows
            .firstWhere((window) => window.id == secondWindowId)
            .name,
        'second',
      );

      final splitPane = await client.runRequired(
        "split-window -d -P -F '#{pane_id}' -t '$secondWindowId' cat",
      );
      final splitPaneId = TmuxPaneId.parse(splitPane.output.trim());
      expect(splitPaneId.value, startsWith('%'));
      await client.refreshState(captureActivePane: true);
      expect(client.snapshot!.activeWindow!.panes, hasLength(2));

      await client.selectPane(splitPaneId);
      expect(client.snapshot!.activePaneId, splitPaneId);
      expect(
        client.snapshot!.activeWindow!.panes
            .firstWhere((pane) => pane.id == splitPaneId)
            .active,
        isTrue,
      );

      // Older tmux stores ':' in a session name as '_', so compare with
      // the name tmux reports rather than the one requested.
      final special = await client.runRequired(
        "new-session -d -P -F '#{session_id} #{session_name}' -s 'a|b:c'",
      );
      final [specialIdRaw, specialName] = special.output.trim().split(' ');
      final specialId = TmuxSessionId.parse(specialIdRaw);
      expect(specialName, anyOf('a|b:c', 'a|b_c'));
      await client.switchSession(specialId);
      expect(client.snapshot!.session.id, specialId);
      expect(client.snapshot!.session.name, specialName);
      expect(
        client.snapshot!.sessions.map((session) => session.name),
        contains(specialName),
      );
    } finally {
      await subscription?.cancel();
      shell.close();
      await shell.done.timeout(const Duration(seconds: 5));
      await client.dispose();
      await Process.run(
        'tmux',
        ['-L', socketName, 'kill-server'],
        environment: {'TMUX_TMPDIR': tempDir.path},
      );
      try {
        await tempDir.delete(recursive: true);
      } on FileSystemException {
        // tmux can remove its socket directory concurrently with the test.
      }
    }
  });

  for (final (name, command, expected) in [
    (
      'at the bottom',
      'seq 1 200; exec cat',
      [for (var i = 1; i <= 200; i++) '$i'],
    ),
    (
      'above it, after a clear',
      r'seq 1 200; printf "\033[H\033[2J"; seq 301 303; exec cat',
      [for (var i = 1; i <= 200; i++) '$i', '301', '302', '303'],
    ),
  ]) {
    test('the replay after a height change keeps the history, cursor $name',
        () async {
      if (Platform.isWindows) {
        markTestSkipped('the real-PTY tmux harness is POSIX-only');
        return;
      }
      try {
        if (Process.runSync('tmux', ['-V']).exitCode != 0) {
          markTestSkipped('tmux is not installed');
          return;
        }
      } on ProcessException {
        markTestSkipped('tmux is not installed');
        return;
      }

      final tempDir = await Directory.systemTemp.createTemp(
        'server-box-tmux-cc-',
      );
      final socketName =
          'sb${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}';
      final pty = await _startTmuxControlProcess(
        socketName,
        tempDir.path,
        paneCommand: ['sh', '-c', command],
      );
      final shell = _PtyShellSession(pty);
      final client = TmuxControlClient(shell);
      final terminal = Terminal(maxLines: 1000)..resize(80, 24);
      var replays = 0;
      StreamSubscription<void>? subscription;

      List<String> rows() => [
        for (var i = 0; i < terminal.buffer.lines.length; i++)
          terminal.buffer.lines[i].toString().trim(),
      ].where((row) => row.isNotEmpty).toList();

      // The keyboard opening or closing: the terminal resizes itself first,
      // then tmux's window, and the layout change replays the pane.
      Future<void> resize(int height) async {
        final before = replays;
        terminal.resize(80, height);
        client.resizeWindow(80, height);
        for (var i = 0; i < 50 && replays == before; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 100));
        }
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }

      try {
        subscription = client.paneOutput.listen((event) {
          if (event.paneId != client.snapshot?.activePaneId) return;
          if (event.data.length >= 2 &&
              event.data[0] == 0x1b &&
              event.data[1] == 0x63) {
            replays++;
          }
          terminal.write(utf8.decode(event.data, allowMalformed: true));
        });
        await client.initialize().timeout(const Duration(seconds: 10));
        client.resizeWindow(80, 24);
        for (var i = 0; i < 50 && rows().length < expected.length; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 100));
        }
        await client.refreshState(captureActivePane: true);
        expect(rows(), expected);

        await resize(12);
        expect(rows(), expected);
        await resize(24);
        expect(rows(), expected);
      } finally {
        await subscription?.cancel();
        shell.close();
        await shell.done.timeout(const Duration(seconds: 5));
        await client.dispose();
        await Process.run(
          'tmux',
          ['-L', socketName, 'kill-server'],
          environment: {'TMUX_TMPDIR': tempDir.path},
        );
        try {
          await tempDir.delete(recursive: true);
        } on FileSystemException {
          // tmux can remove its socket directory concurrently with the test.
        }
      }
    });
  }

  test('closing the last window exits the control client cleanly', () async {
    if (Platform.isWindows) {
      markTestSkipped('the real-PTY tmux harness is POSIX-only');
      return;
    }
    final ProcessResult version;
    try {
      version = Process.runSync('tmux', ['-V']);
    } on ProcessException {
      markTestSkipped('tmux is not installed');
      return;
    }
    if (version.exitCode != 0) {
      markTestSkipped('tmux is not installed');
      return;
    }

    final tempDir = await Directory.systemTemp.createTemp(
      'sb-tmux-last-window-',
    );
    final socketName =
        'lw${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}';
    final pty = await _startTmuxControlProcess(
      socketName,
      tempDir.path,
      sessionName: 'serverbox_last_window',
      paneCommand: const ['sh', '-c', 'sleep 60'],
    );
    final shell = _PtyShellSession(pty);
    final client = TmuxControlClient(shell);
    final exited = Completer<bool>();
    client.onClosed = exited.complete;

    try {
      await client.initialize().timeout(const Duration(seconds: 10));
      final windowId = client.snapshot!.activeWindowId;
      await client.closeWindow(windowId);

      final cleanExit = await exited.future.timeout(const Duration(seconds: 5));
      expect(cleanExit, isTrue);
      await shell.done.timeout(const Duration(seconds: 5));
    } finally {
      await client.dispose();
      shell.close();
      await Process.run(
        'tmux',
        ['-L', socketName, 'kill-server'],
        environment: {'TMUX_TMPDIR': tempDir.path},
      );
      try {
        await tempDir.delete(recursive: true);
      } on FileSystemException {
        // tmux can remove its socket directory concurrently with the test.
      }
    }
  });

  test('detaching exits the control client cleanly', () async {
    if (Platform.isWindows) {
      markTestSkipped('the real-PTY tmux harness is POSIX-only');
      return;
    }
    final ProcessResult version;
    try {
      version = Process.runSync('tmux', ['-V']);
    } on ProcessException {
      markTestSkipped('tmux is not installed');
      return;
    }
    if (version.exitCode != 0) {
      markTestSkipped('tmux is not installed');
      return;
    }

    final tempDir = await Directory.systemTemp.createTemp('sb-tmux-detach-');
    final socketName =
        'dt${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}';
    final pty = await _startTmuxControlProcess(
      socketName,
      tempDir.path,
      sessionName: 'serverbox_detach',
      paneCommand: const ['sh', '-c', 'sleep 60'],
    );
    final shell = _PtyShellSession(pty);
    final client = TmuxControlClient(shell);
    final exited = Completer<bool>();
    client.onClosed = exited.complete;

    try {
      await client.initialize().timeout(const Duration(seconds: 10));
      await client.detach();

      final cleanExit = await exited.future.timeout(const Duration(seconds: 5));
      expect(cleanExit, isTrue);
      await shell.done.timeout(const Duration(seconds: 5));
    } finally {
      await client.dispose();
      shell.close();
      await Process.run(
        'tmux',
        ['-L', socketName, 'kill-server'],
        environment: {'TMUX_TMPDIR': tempDir.path},
      );
      try {
        await tempDir.delete(recursive: true);
      } on FileSystemException {
        // tmux can remove its socket directory concurrently with the test.
      }
    }
  });

  test('forwards real tmux OSC 52 into the system clipboard', () async {
    if (Platform.isWindows) {
      markTestSkipped('the real-PTY tmux harness is POSIX-only');
      return;
    }
    final ProcessResult version;
    try {
      version = Process.runSync('tmux', ['-V']);
    } on ProcessException {
      markTestSkipped('tmux is not installed');
      return;
    }
    if (version.exitCode != 0) {
      markTestSkipped('tmux is not installed');
      return;
    }

    final clipboardCalls = <MethodCall>[];
    final copied = Completer<void>();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method != 'Clipboard.setData') return null;
          clipboardCalls.add(call);
          if (!copied.isCompleted) copied.complete();
          return null;
        });

    final tempDir = await Directory.systemTemp.createTemp('sb-osc52-');
    final socketName =
        'clip${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';
    final pty = await _startTmuxControlProcess(
      socketName,
      tempDir.path,
      sessionName: 'serverbox_clipboard',
      paneCommand: const [
        'sh',
        '-c',
        "sleep 1; printf '\\033]52;c;aGk=\\007'; cat",
      ],
    );
    final shell = _PtyShellSession(pty);
    final client = TmuxControlClient(shell);
    final terminalSession = TerminalSession(
      source: ServerSource(
        Spi(
          name: 'agent',
          id: 'osc52-test',
          ssh: const SshCredential(ip: '10.0.0.1'),
        ),
      ),
    );
    final tmuxSession = TmuxControlShellSession(client, shell);
    terminalSession.bindForeground(tmuxSession);

    try {
      await client.initialize().timeout(const Duration(seconds: 10));
      await copied.future.timeout(const Duration(seconds: 10));

      expect(clipboardCalls.single.method, 'Clipboard.setData');
      expect(clipboardCalls.single.arguments['text'], 'hi');
    } finally {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
      terminalSession.dispose();
      await client.dispose();
      shell.close();
      await Process.run(
        'tmux',
        ['-L', socketName, 'kill-server'],
        environment: {'TMUX_TMPDIR': tempDir.path},
      );
      try {
        await tempDir.delete(recursive: true);
      } on FileSystemException {
        // tmux can remove its socket directory concurrently with the test.
      }
    }
  });

  test('reads real tmux panes\' program status, hidden ones too', () async {
    if (Platform.isWindows) {
      markTestSkipped('the real-PTY tmux harness is POSIX-only');
      return;
    }
    final ProcessResult version;
    try {
      version = Process.runSync('tmux', ['-V']);
    } on ProcessException {
      markTestSkipped('tmux is not installed');
      return;
    }
    if (version.exitCode != 0) {
      markTestSkipped('tmux is not installed');
      return;
    }

    final tempDir = await Directory.systemTemp.createTemp('sb-osc7501-');
    final socketName =
        'pst${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';
    final pty = await _startTmuxControlProcess(
      socketName,
      tempDir.path,
      sessionName: 'serverbox_status',
      paneCommand: const [
        'sh',
        '-c',
        "sleep 1; printf '\\033]7501;state=working:app=build\\033\\\\'; cat",
      ],
    );
    final shell = _PtyShellSession(pty);
    final client = TmuxControlClient(shell);
    final terminalSession = TerminalSession(
      source: ServerSource(
        Spi(
          name: 'agent',
          id: 'osc7501-test',
          ssh: const SshCredential(ip: '10.0.0.1'),
        ),
      ),
    );
    final tmuxSession = TmuxControlShellSession(client, shell);
    terminalSession.bindForeground(tmuxSession);
    final status = terminalSession.status;

    Future<void> until(bool Function() done) async {
      final deadline = DateTime.now().add(const Duration(seconds: 10));
      while (!done()) {
        if (DateTime.now().isAfter(deadline)) {
          fail('timed out; status: ${status.headline?.state}');
        }
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    }

    try {
      await client.initialize().timeout(const Duration(seconds: 10));
      final shown = client.snapshot!.activePaneId;
      await until(() => status.pane(shown)?.state == ProgramState.working);

      // A window never selected: its output is never on screen.
      final created = await client.runRequired(
        "new-window -d -P -F '#{pane_id}' "
        "'sleep 0.5; printf \"\\033]7501;state=blocked:kind=permission\\007\"; cat'",
      );
      final hidden = TmuxPaneId.parse(created.output.trim());
      await until(() => status.pane(hidden)?.state == ProgramState.blocked);
      expect(status.headline!.report!.kind, ProgramBlockKind.permission);

      await client.runRequired("kill-pane -t '$hidden'");
      await client.refreshState();
      await until(() => status.pane(hidden) == null);
      expect(status.state, ProgramState.working);

      // Only the replay of another pane moves the view to the bottom.
      var switches = 0;
      terminalSession.onSwitched = () => switches++;
      final split = await client.runRequired("split-window -d -P -F '#{pane_id}' 'cat'");
      final other = TmuxPaneId.parse(split.output.trim());
      await client.selectPane(other);
      await until(() => switches == 1);
      await client.selectPane(shown);
      await until(() => switches == 2);
    } finally {
      terminalSession.dispose();
      await client.dispose();
      shell.close();
      await Process.run(
        'tmux',
        ['-L', socketName, 'kill-server'],
        environment: {'TMUX_TMPDIR': tempDir.path},
      );
      try {
        await tempDir.delete(recursive: true);
      } on FileSystemException {
        // tmux can remove its socket directory concurrently with the test.
      }
    }
  });

  test('queries real Vim pane modes before capture replay', () async {
    if (Platform.isWindows) {
      markTestSkipped('the real-PTY tmux harness is POSIX-only');
      return;
    }
    try {
      final result = Process.runSync('vim', ['--version']);
      if (result.exitCode != 0) {
        markTestSkipped('vim is not installed');
        return;
      }
    } on ProcessException {
      markTestSkipped('vim is not installed');
      return;
    }

    final tempDir = await Directory.systemTemp.createTemp('sbvm-');
    final socketName = 'v${DateTime.now().microsecondsSinceEpoch % 1000000}';
    final pty = await _startTmuxControlProcess(
      socketName,
      tempDir.path,
      sessionName: 'serverbox_vim_mode',
      paneCommand: const ['vim -u NONE -n'],
    );
    final shell = _PtyShellSession(pty);
    final client = TmuxControlClient(shell);
    final output = <List<int>>[];
    StreamSubscription<void>? subscription;

    try {
      subscription = client.paneOutput.listen(
        (event) => output.add(event.data),
      );
      await client
          .initialize(captureActivePane: false)
          .timeout(const Duration(seconds: 10));

      // Ready means drawn, not only in its modes: Vim switches to the
      // alternate screen and keypad modes before it paints its `~` rows, and
      // on a slow runner a capture between the two replays a blank screen.
      var vimReady = false;
      for (var attempt = 0; attempt < 50; attempt++) {
        await client.refreshState(captureActivePane: false);
        final mode = client.snapshot!.mode;
        if (mode.alternateScreen &&
            mode.applicationCursorKeys &&
            mode.applicationKeypad) {
          final screen = await Process.run(
            'tmux',
            ['-L', socketName, 'capture-pane', '-p', '-t', 'serverbox_vim_mode'],
            environment: {'TMUX_TMPDIR': tempDir.path},
          );
          if ('${screen.stdout}'.contains('~')) {
            vimReady = true;
            break;
          }
        }
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      expect(vimReady, isTrue);
      output.clear();
      await client.refreshState(captureActivePane: true);
      await Future<void>.delayed(const Duration(milliseconds: 100));

      final mode = client.snapshot!.mode;
      expect(mode.alternateScreen, isTrue);
      expect(mode.applicationCursorKeys, isTrue);
      expect(mode.applicationKeypad, isTrue);

      final replay = utf8.decode(
        output.expand((chunk) => chunk).toList(),
        allowMalformed: true,
      );
      expect(replay, contains('\x1bc'));
      expect(replay, contains('\x1b[?1h'));
      expect(replay, contains('\x1b='));
      expect(replay, contains('\x1b[?1049h'));
      expect(replay.indexOf('\x1b[?1049h'), lessThan(replay.indexOf('~')));
    } finally {
      await subscription?.cancel();
      shell.close();
      try {
        await shell.done.timeout(const Duration(seconds: 2));
      } on TimeoutException {
        // Vim may still be running; the kill-server call below ends it.
      }
      await client.dispose();
      await Process.run(
        'tmux',
        ['-L', socketName, 'kill-server'],
        environment: {'TMUX_TMPDIR': tempDir.path},
      );
      try {
        await tempDir.delete(recursive: true);
      } on FileSystemException {
        // tmux can remove its socket directory concurrently with the test.
        // ignore: empty_catches
      }
    }
  });
}

Future<Process> _startTmuxControlProcess(
  String socketName,
  String tmpDir, {
  String sessionName = 'serverbox_real',
  List<String> paneCommand = const ['cat'],
}) async {
  final tmuxArgs = [
    '-L',
    socketName,
    '-u',
    '-CC',
    'new-session',
    '-s',
    sessionName,
    ...paneCommand,
  ];
  final environment = {
    ...Platform.environment,
    'TMUX_TMPDIR': tmpDir,
    // A test can itself run beneath tmux; the nested-session marker would make
    // this independent server look like a nested client.
    'TMUX': '',
    'TMUX_PANE': '',
    'TERM': 'xterm-256color',
  };
  if (Platform.isMacOS) {
    return Process.start('/usr/bin/script', [
      '-q',
      '/dev/null',
      'tmux',
      ...tmuxArgs,
    ], environment: environment);
  }
  final shellCommand = [
    'tmux',
    ...tmuxArgs,
  ].map((arg) => "'${arg.replaceAll("'", r"'\''")}'").join(' ');
  return Process.start('script', [
    '-q',
    '-c',
    shellCommand,
    '/dev/null',
  ], environment: environment);
}

final class _PtyShellSession implements ShellSession {
  final Process _process;

  _PtyShellSession(this._process);

  @override
  Stream<Uint8List>? get stdout => _process.stdout.cast<Uint8List>();

  @override
  Stream<Uint8List>? get stderr => null;

  @override
  Future<void> get done => _process.exitCode.then((_) {});

  @override
  void write(List<int> data) => _process.stdin.add(data);

  @override
  void resizeTerminal(int width, int height) {}

  @override
  void close() => _process.kill();
}
