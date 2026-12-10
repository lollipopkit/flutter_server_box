import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/monitor/terminal.dart';
import 'package:server_box/core/route/dial_cancel.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/server/monitor/monitor_access.dart';
import 'package:server_box/data/model/server/monitor/monitor_http_credential.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/model/terminal/shell_backend.dart';
import 'package:server_box/data/terminal/redrawing_shell.dart';
import 'package:server_box/data/terminal/terminal_session.dart';
import 'package:server_box/data/terminal/terminal_source.dart';

import '../../helpers/fake_agent_health.dart';
import '../../helpers/fake_shell.dart';
import '../../helpers/idle_ssh_socket.dart';
import '../../helpers/rust_lib_helper.dart';

/// A shell whose bytes the test writes itself.
class _FakeShell implements ShellSession {
  final _stdout = StreamController<Uint8List>();
  final _done = Completer<void>();

  final written = <int>[];
  var closed = false;
  (int, int)? resizedTo;

  @override
  Stream<Uint8List>? get stdout => _stdout.stream;

  /// Null, like a PTY: one stream, the way a real terminal has one.
  @override
  Stream<Uint8List>? get stderr => null;

  @override
  void write(List<int> data) => written.addAll(data);

  @override
  void resizeTerminal(int width, int height) => resizedTo = (width, height);

  @override
  Future<void> get done => _done.future;

  @override
  void close() {
    closed = true;
    finish();
  }

  void emit(String data) => _stdout.add(Uint8List.fromList(utf8.encode(data)));

  void emitBytes(List<int> data) => _stdout.add(Uint8List.fromList(data));

  void finish() {
    if (!_done.isCompleted) _done.complete();
  }
}

/// A shell that marks some of its output as redraws, as tmux's replays are.
class _RedrawingShell extends _FakeShell implements RedrawingShell {
  final _output = StreamController<ShellOutput>();

  @override
  Stream<ShellOutput> get output => _output.stream;

  @override
  void emitBytes(List<int> data) =>
      _output.add(ShellOutput(Uint8List.fromList(data)));

  void emitRedraw(String data, {bool switched = false}) => _output.add(
    ShellOutput(
      Uint8List.fromList(utf8.encode(data)),
      redraw: true,
      switched: switched,
    ),
  );
}

/// Long enough for the session's own output flush, which batches a frame's
/// worth rather than writing every packet straight through.
Future<void> flushed() =>
    Future<void>.delayed(const Duration(milliseconds: 50));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // `MonitorHttpClient` names its protocol from Rust.
  setUpAll(initRustLibForTest);
  setUp(() {
    final prevHttp = HttpOverrides.current;
    HttpOverrides.global = null;
    addTearDown(() => HttpOverrides.global = prevHttp);
  });

  final ssh = Spi(
    name: 'ssh',
    id: 'ssh',
    ssh: const SshCredential(ip: '10.0.0.1'),
  );
  final monitor = Spi(
    name: 'agent',
    id: 'agent',
    monitorHttp: const MonitorHttpCredential(addr: 'https://agent:3770'),
  );

  group('where the shell says it is', () {
    test('an OSC 7 report sets the working directory; a later one replaces it', () {
      final session = TerminalSession(source: ServerSource(ssh));
      expect(session.workingDirectory, isNull);
      session.terminal.write('\x1b]7;file://box/srv/www\x07');
      expect(session.workingDirectory, '/srv/www');
      // Percent-encoded, as the shells send a space.
      session.terminal.write('\x1b]7;file://box/home/me/My%20Files\x1b\\');
      expect(session.workingDirectory, '/home/me/My Files');
      // Not a file URL: the last one stands.
      session.terminal.write('\x1b]7;https://example.com/x\x07');
      expect(session.workingDirectory, '/home/me/My Files');
    });

    test('a report from another host is another machine: its path is not taken', () {
      final session = TerminalSession(source: ServerSource(ssh));
      session.terminal.write('\x1b]7;file://box/srv/www\x07');
      // `ssh other` typed into the shell; the far shell reports too.
      session.terminal.write('\x1b]7;file://other/var/log\x07');
      expect(session.workingDirectory, isNull);
      // Back on this one.
      session.terminal.write('\x1b]7;file://box/srv/www\x07');
      expect(session.workingDirectory, '/srv/www');
    });

    test('only a file URL with an absolute path is read', () {
      expect(TerminalSession.osc7Report(['file:///tmp']), (host: '', path: '/tmp'));
      expect(TerminalSession.osc7Report(['file://host/a;b']), (host: 'host', path: '/a;b'));
      expect(TerminalSession.osc7Report(['file://host/a', 'b']), (host: 'host', path: '/a;b'));
      expect(TerminalSession.osc7Report(['relative']), null);
      expect(TerminalSession.osc7Report(['']), null);
    });
  });

  group('the shell on screen', () {
    test('typing reaches every typed listener, and one leaving leaves the rest', () {
      final session = TerminalSession(source: ServerSource(ssh));
      final shell = _FakeShell();
      session.bindForeground(shell);
      final a = <String>[];
      final b = <String>[];
      void la(String d) => a.add(d);
      void lb(String d) => b.add(d);
      session
        ..addTypedListener(la)
        ..addTypedListener(lb);

      session.terminal.textInput('x');
      session.removeTypedListener(la);
      session.terminal.textInput('y');
      // Mirrored input is sent, not typed: nobody is told of it.
      session.sendTyped('z');

      expect(a, ['x']);
      expect(b, ['x', 'y']);
      expect(utf8.decode(shell.written), 'xyz');
      session.dispose();
    });

    test('what it prints reaches the terminal', () async {
      final session = TerminalSession(source: ServerSource(ssh));
      final shell = _FakeShell();
      session.bindForeground(shell);

      shell.emit('hello');
      await flushed();

      expect(session.terminal.buffer.currentLine.toString().trim(), 'hello');
      expect(session.outputTail, 'hello');
      session.dispose();
    });

    test('malformed UTF-8 does not end the shell stream', () async {
      final session = TerminalSession(source: ServerSource(ssh));
      final shell = _FakeShell();
      session.bindForeground(shell);

      shell.emitBytes([0xff, 0x41]);
      shell.emit('ok');
      await flushed();

      expect(session.outputTail, contains('A'));
      expect(session.outputTail.endsWith('ok'), isTrue);
      session.dispose();
    });

    test('a shell put in front drops what the last one had queued', () async {
      final session = TerminalSession(source: ServerSource(ssh));
      final old = _FakeShell();
      session.bindForeground(old);

      // Arrived, but not drawn yet: the flush is a frame away.
      old.emit('stale');
      await Future<void>.delayed(Duration.zero);
      expect(session.outputTail, 'stale');

      final fresh = _FakeShell();
      session.bindForeground(fresh);
      fresh.emit('fresh');
      await flushed();

      expect(session.terminal.buffer.currentLine.toString().trim(), 'fresh');
      expect(session.outputTail, 'fresh');
      session.dispose();
    });

    test('a redraw reaches the terminal whole, after a character cut off', () async {
      final session = TerminalSession(source: ServerSource(ssh));
      final shell = _RedrawingShell();
      session.bindForeground(shell);

      // The first two bytes of 中, then a replay longer than the output cap.
      shell.emitBytes([0xe4, 0xb8]);
      final rows = [for (var i = 0; i < 600; i++) '${'$i'.padLeft(4)}${'x' * 60}'];
      shell.emitRedraw('\x1bcfirst\r\n${rows.join('\r\n')}\r\nlast');
      await flushed();

      final lines = [
        for (var i = 0; i < session.terminal.buffer.lines.length; i++)
          session.terminal.buffer.lines[i].toString().trim(),
      ].where((line) => line.isNotEmpty).toList();
      expect(lines.first, 'first');
      expect(lines.last, 'last');
      expect(lines, hasLength(602));
      expect(lines.join(), isNot(contains('\uFFFD')));
      session.dispose();
    });

    test('only a redraw of another pane says the view switched', () async {
      final session = TerminalSession(source: ServerSource(ssh));
      final shell = _RedrawingShell();
      var switches = 0;
      session.onSwitched = () => switches++;
      session.bindForeground(shell);

      shell
        ..emitRedraw('\x1bcsame pane')
        ..emitBytes(utf8.encode('output'));
      await flushed();
      expect(switches, 0);

      shell.emitRedraw('\x1bcother pane', switched: true);
      await flushed();
      expect(switches, 1);
      session.dispose();
    });

    test('a new shell starts on the main screen in the default colors', () async {
      final session = TerminalSession(source: ServerSource(ssh));
      final old = _FakeShell();
      session.bindForeground(old);
      old.emit('\x1b[?1049h\x1b[31m\x1b[?2004hvim');
      await flushed();
      expect(session.terminal.isUsingAltBuffer, isTrue);

      session.bindForeground(_FakeShell()..emit('Last login'));
      await flushed();

      expect(session.terminal.isUsingAltBuffer, isFalse);
      expect(session.terminal.bracketedPasteMode, isFalse);
      final line = session.terminal.buffer.lines[0];
      expect(line.toString().trim(), 'Last login');
      expect(line.getForeground(0), 0);
      session.dispose();
    });

    test('what is typed reaches the shell', () async {
      final session = TerminalSession(source: ServerSource(ssh));
      final shell = _FakeShell();
      session.bindForeground(shell);

      session.terminal.textInput('ls');

      expect(utf8.decode(shell.written), 'ls');
      session.dispose();
    });

    test('the terminal resizing resizes the shell', () async {
      final session = TerminalSession(source: ServerSource(ssh));
      final shell = _FakeShell();
      session.bindForeground(shell);

      session.terminal.resize(100, 40);

      expect(shell.resizedTo, (100, 40));
      session.dispose();
    });

    test(
      'the end of the shell is announced once it has all been read',
      () async {
        final session = TerminalSession(source: ServerSource(ssh));
        final shell = _FakeShell();
        ShellSession? ended;
        session.onForegroundDone = (s) => ended = s;
        session.bindForeground(shell);

        // Printed and finished in the same breath, which is what a command that
        // says something and exits does. The last line must not be lost to the
        // flush that had not run yet.
        shell.emit('done');
        shell.finish();
        await flushed();

        expect(ended, same(shell));
        expect(session.foreground, isNull);
        expect(session.terminal.buffer.currentLine.toString().trim(), 'done');
        session.dispose();
      },
    );

    test('a shell that was replaced does not announce the end', () async {
      final session = TerminalSession(source: ServerSource(ssh));
      final first = _FakeShell();
      final second = _FakeShell();
      var ends = 0;
      session.onForegroundDone = (_) => ends++;

      session.bindForeground(first);
      // What a tmux attach and a reconnect both do: the old channel closes
      // once the new one has the terminal, and that is not the terminal ending.
      session.bindForeground(second);
      first.finish();
      await flushed();

      expect(ends, 0);
      expect(session.foreground, same(second));
      session.dispose();
    });

    test('a shell that was unbound does not announce the end', () async {
      final session = TerminalSession(source: ServerSource(ssh));
      final shell = _FakeShell();
      var ends = 0;
      session.onForegroundDone = (_) => ends++;

      session.bindForeground(shell);
      // What the tmux-to-raw-shell fallback does: detach before the old
      // channel reports done, so tmux ending does not end the terminal tab.
      session.unbindForeground();
      shell.finish();
      await flushed();

      expect(ends, 0);
      expect(session.foreground, isNull);
      session.dispose();
    });

    test('the old shell stops writing to the terminal once replaced', () async {
      final session = TerminalSession(source: ServerSource(ssh));
      final first = _FakeShell();
      final second = _FakeShell();

      session.bindForeground(first);
      session.bindForeground(second);
      first.emit('stale');
      second.emit('live');
      await flushed();

      expect(session.outputTail, 'live');
      session.dispose();
    });
  });

  group('what the tail keeps', () {
    test('it is bounded, keeping the end', () async {
      final session = TerminalSession(source: ServerSource(ssh));
      final shell = _FakeShell();
      session.bindForeground(shell);

      shell.emit('x' * 9000);
      shell.emit('tail');
      await flushed();

      // Read by the sudo prompt detector, which wants the last thing printed —
      // a cap that dropped the newest would answer with whatever scrolled past
      // instead.
      expect(session.outputTail.length, lessThanOrEqualTo(8192));
      expect(session.outputTail.endsWith('tail'), isTrue);
      session.dispose();
    });

    test('it can be forgotten, so one answer is not read twice', () async {
      final session = TerminalSession(source: ServerSource(ssh));
      final shell = _FakeShell();
      session.bindForeground(shell);

      shell.emit('[sudo] password:');
      await flushed();
      session.clearOutputTail();

      expect(session.outputTail, isEmpty);
      session.dispose();
    });
  });

  group('what the screen shows', () {
    test('escape sequences are applied, not quoted', () async {
      final session = TerminalSession(source: ServerSource(ssh));
      final shell = _FakeShell();
      session.bindForeground(shell);

      // fish's greeting and prompt, as it sends them: colours, a charset
      // selection, the working directory and title as OSC 7 and 0, and a
      // shell-integration mark as OSC 133.
      shell.emit(
        'Welcome to fish, the friendly interactive shell\r\n'
        'Type \x1b[32mhelp\x1b(B\x1b[m for instructions on how to use fish\r\n'
        '\x1b]7;file://hk/home/lk\x07\x1b]0;~\x07\x1b[30m\x1b(B\x1b[m'
        '\x1b]133;A;special_key=1\x07\x1b[92mlk\x1b(B\x1b[m@\x1b(B\x1b[mhk'
        '\x1b(B\x1b[m \x1b[32m~\x1b(B\x1b[m\x1b(B\x1b[m> \x1b[K\x1b[?2004h',
      );
      await flushed();

      expect(
        session.screenText,
        'Welcome to fish, the friendly interactive shell\n'
        'Type help for instructions on how to use fish\n'
        'lk@hk ~>',
      );
      session.dispose();
    });

    test('an autosuggestion erased is not read as typed', () async {
      final session = TerminalSession(source: ServerSource(ssh));
      final shell = _FakeShell();
      session.bindForeground(shell);

      // `l` typed, `s -la` suggested in grey with the cursor put back after
      // the `l`, then the suggestion cleared when the next key did not match.
      shell.emit('\$ l\x1b[90ms -la\x1b[0m\x1b[5D');
      shell.emit('\x1b[K');
      await flushed();

      expect(session.screenText, '\$ l');
      expect(session.outputTail, contains('s -la'));
      session.dispose();
    });

    test('a line redrawn in place is read once, as it ends', () async {
      final session = TerminalSession(source: ServerSource(ssh));
      final shell = _FakeShell();
      session.bindForeground(shell);

      shell.emit('progress 10%\rprogress 100%\r\ndone');
      await flushed();

      expect(session.screenText, 'progress 100%\ndone');
      session.dispose();
    });

    test('it is bounded, keeping the end in whole lines', () async {
      final session = TerminalSession(source: ServerSource(ssh));
      final shell = _FakeShell();
      session.bindForeground(shell);

      for (var i = 0; i < 200; i++) {
        shell.emit('${'$i'.padLeft(3, '0')} ${'x' * 60}\r\n');
      }
      await flushed();

      final text = session.screenText;
      expect(text.length, lessThanOrEqualTo(8192));
      expect(text, endsWith('199 ${'x' * 60}'));
      expect(text.split('\n').first, matches(RegExp(r'^\d{3} x{60}$')));
      session.dispose();
    });
  });

  group('this device', () {
    test('is a source of shells with nothing to connect to', () {
      final session = TerminalSession(source: const LocalSource());
      // Nothing to adopt: no connection anybody else could be holding, so the
      // shell is this session's own from the start.
      session.adopt(null, viaHop: false);

      expect(session.backend, isNotNull);
      // A local process can start another, so tmux and the AI probe are on the
      // table here in a way they are not over a monitor agent's single PTY.
      expect(session.canExec, isTrue);
      expect(session.client, isNull);
    });

    test('has no server behind it', () {
      final session = TerminalSession(source: const LocalSource());
      expect(session.spi, isNull);
      // Nothing to add to what a login shell already knows about its own
      // machine.
      expect(session.environment, isNull);
    });

    test('closing hangs up the shell it opened', () {
      final session = TerminalSession(source: const LocalSource());
      session.adopt(null, viaHop: false);

      session.close();

      expect(session.backend, isNull);
    });
  });

  group('where the shells come from', () {
    test(
      'a monitor-only terminal checks its grant when status has none yet',
      () async {
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => server.close(force: true));
        server.listen((request) async {
          if (await answerAgentHealth(request)) return;
          request.response.headers.contentType = ContentType.json;
          request.response.write(
            request.uri.path == '/api/v1/login'
                ? '{"token":"test"}'
                : '{"access":{"ok":true}}',
          );
          await request.response.close();
        });

        final spi = Spi(
          name: 'agent',
          id: 'agent-test',
          monitorHttp: MonitorHttpCredential(
            addr: 'http://127.0.0.1:${server.port}',
          ),
        );
        final session = TerminalSession(source: ServerSource(spi));
        addTearDown(session.close);

        expect(await session.connect(), isA<MonitorShellBackend>());
      },
    );

    test('a denied grant does not fall back to disabled SSH', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      server.listen((request) async {
        if (await answerAgentHealth(request)) return;
        request.response.headers.contentType = ContentType.json;
        request.response.write(
          request.uri.path == '/api/v1/login'
              ? '{"token":"test"}'
              : '{"access":{"ok":false,"why":"insecure_transport"}}',
        );
        await request.response.close();
      });

      final spi = Spi(
        name: 'agent',
        id: 'agent-denied',
        ssh: const SshCredential(ip: '127.0.0.1', port: 22, user: 'test'),
        sshEnabled: false,
        monitorHttp: MonitorHttpCredential(
          addr: 'http://127.0.0.1:${server.port}',
        ),
      );
      final session = TerminalSession(source: ServerSource(spi));
      addTearDown(session.close);

      await expectLater(
        session.connect(),
        throwsA(isA<TerminalRemoteAccessUnavailable>()),
      );
    });

    test(
      'SSH lead falls back to Monitor when SSH dial fails and agent grants access',
      () async {
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => server.close(force: true));
        server.listen((request) async {
          if (await answerAgentHealth(request)) return;
          request.response.headers.contentType = ContentType.json;
          request.response.write(
            request.uri.path == '/api/v1/login'
                ? '{"token":"test"}'
                : '{"platform":"linux","version":"2.1.0","access":{"ok":true}}',
          );
          await request.response.close();
        });

        final dual = Spi(
          name: 'dual',
          id: 'dual-term-ssh-lead',
          ssh: const SshCredential(ip: '10.0.0.1', port: 22, user: 'root'),
          monitorHttp: MonitorHttpCredential(
            addr: 'http://127.0.0.1:${server.port}',
          ),
          preferredTransport: ServerTransport.ssh,
        );
        var sshAttempts = 0;
        String? reportedVersion;
        final session = TerminalSession(
          source: ServerSource(dual),
          sshDialer: (spi, {onKeyboardInteractive}) async {
            sshAttempts++;
            throw const SocketException('jump host down');
          },
        );
        addTearDown(session.close);

        final backend = await session.connect(
          onAgentCapabilities: (caps) => reportedVersion = caps.version,
        );
        expect(sshAttempts, 1);
        expect(backend, isA<MonitorShellBackend>());
        expect(reportedVersion, '2.1.0');
      },
    );

    test(
      'SSH lead rethrows original SSH error when fallback Monitor refuses access',
      () async {
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => server.close(force: true));
        server.listen((request) async {
          if (await answerAgentHealth(request)) return;
          request.response.headers.contentType = ContentType.json;
          request.response.write(
            request.uri.path == '/api/v1/login'
                ? '{"token":"test"}'
                : '{"access":{"ok":false,"why":"insecure_transport"}}',
          );
          await request.response.close();
        });

        final dual = Spi(
          name: 'dual',
          id: 'dual-term-ssh-denied-fallback',
          ssh: const SshCredential(ip: '10.0.0.1', port: 22, user: 'root'),
          monitorHttp: MonitorHttpCredential(
            addr: 'http://127.0.0.1:${server.port}',
          ),
          preferredTransport: ServerTransport.ssh,
        );
        const sshError = SocketException('jump host down');
        final session = TerminalSession(
          source: ServerSource(dual),
          sshDialer: (spi, {onKeyboardInteractive}) async => throw sshError,
        );
        addTearDown(session.close);

        await expectLater(session.connect(), throwsA(same(sshError)));
      },
    );

    test(
      'SSH lead follows activeTransport=monitorHttp without dialling SSH, and falls back to SSH if Monitor fails',
      () async {
        var agentUp = true;
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => server.close(force: true));
        server.listen((request) async {
          if (await answerAgentHealth(request)) return;
          request.response.headers.contentType = ContentType.json;
          if (!agentUp) {
            request.response.statusCode = HttpStatus.serviceUnavailable;
            request.response.write('{"error":"down"}');
          } else {
            request.response.write(
              request.uri.path == '/api/v1/login'
                  ? '{"token":"test"}'
                  : '{"access":{"ok":true}}',
            );
          }
          await request.response.close();
        });

        final dual = Spi(
          name: 'dual',
          id: 'dual-term-active-monitor',
          ssh: const SshCredential(ip: '10.0.0.1', port: 22, user: 'root'),
          monitorHttp: MonitorHttpCredential(
            addr: 'http://127.0.0.1:${server.port}',
          ),
          preferredTransport: ServerTransport.ssh,
        );
        var sshAttempts = 0;
        final sshClient = SSHClient(IdleSshSocket(), username: 'root');
        addTearDown(sshClient.close);

        final first = TerminalSession(
          source: ServerSource(dual),
          sshDialer: (spi, {onKeyboardInteractive}) async {
            sshAttempts++;
            return sshClient;
          },
        );
        addTearDown(first.close);

        expect(
          await first.connect(activeTransport: ServerTransport.monitorHttp),
          isA<MonitorShellBackend>(),
        );
        expect(sshAttempts, 0);

        // If Monitor subsequently goes down, connect falls back to SSH.
        agentUp = false;
        final second = TerminalSession(
          source: ServerSource(dual),
          sshDialer: (spi, {onKeyboardInteractive}) async {
            sshAttempts++;
            return sshClient;
          },
        );
        addTearDown(second.close);

        expect(
          await second.connect(
            granted: MonitorAccess.granted,
            activeTransport: ServerTransport.monitorHttp,
          ),
          isA<SshShellBackend>(),
        );
        expect(sshAttempts, 1);
      },
    );

    test(
      'closing a session while SSH is dialling aborts without probing fallback Monitor',
      () async {
        var monitorHit = false;
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => server.close(force: true));
        server.listen((request) async {
          monitorHit = true;
          request.response.statusCode = HttpStatus.ok;
          await request.response.close();
        });

        final dual = Spi(
          name: 'dual',
          id: 'dual-term-close-race',
          ssh: const SshCredential(ip: '10.0.0.1', port: 22, user: 'root'),
          monitorHttp: MonitorHttpCredential(
            addr: 'http://127.0.0.1:${server.port}',
          ),
          preferredTransport: ServerTransport.ssh,
        );
        final gate = Completer<void>();
        final session = TerminalSession(
          source: ServerSource(dual),
          sshDialer: (spi, {onKeyboardInteractive}) async {
            await gate.future;
            throw const SocketException('closed');
          },
        );

        final connecting = session.connect();
        session.close();
        gate.complete();

        await expectLater(connecting, throwsA(isA<TerminalSessionClosed>()));
        expect(monitorHit, isFalse);
      },
    );

    test(
      'user-aborted SSH authentication does not silently fall back to Monitor PTY',
      () async {
        var monitorHit = false;
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => server.close(force: true));
        server.listen((request) async {
          monitorHit = true;
          request.response.statusCode = HttpStatus.ok;
          await request.response.close();
        });

        final dual = Spi(
          name: 'dual',
          id: 'dual-term-user-abort',
          ssh: const SshCredential(ip: '10.0.0.1', port: 22, user: 'root'),
          monitorHttp: MonitorHttpCredential(
            addr: 'http://127.0.0.1:${server.port}',
          ),
          preferredTransport: ServerTransport.ssh,
        );
        final abortErr = SSHAuthAbortError(
          'Hostkey verification failed',
          SSHHostkeyError('mismatch'),
        );
        final session = TerminalSession(
          source: ServerSource(dual),
          sshDialer: (spi, {onKeyboardInteractive}) async => throw abortErr,
        );
        addTearDown(session.close);

        await expectLater(session.connect(), throwsA(same(abortErr)));
        expect(monitorHit, isFalse);
      },
    );

    test(
      'a keyboard-interactive prompt that cannot be shown is no cancellation',
      () async {
        var monitorHit = false;
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => server.close(force: true));
        server.listen((request) async {
          monitorHit = true;
          request.response.statusCode = HttpStatus.ok;
          await request.response.close();
        });

        final dual = Spi(
          name: 'dual',
          id: 'dual-term-ki-cancel',
          ssh: const SshCredential(ip: '10.0.0.1', port: 22, user: 'root'),
          monitorHttp: MonitorHttpCredential(
            addr: 'http://127.0.0.1:${server.port}',
          ),
          preferredTransport: ServerTransport.ssh,
        );
        final session = TerminalSession(
          source: ServerSource(dual),
          sshDialer: (spi, {onKeyboardInteractive}) async {
            await onKeyboardInteractive?.call(
              spi,
              SSHUserInfoRequest('2FA', '', [
                SSHUserInfoPrompt('OTP: ', false),
              ]),
              DialCancel(),
            );
            throw SSHAuthFailError('All authentication methods failed');
          },
        );
        addTearDown(session.close);

        await expectLater(
          session.connect(),
          throwsA(isA<SSHAuthFailError>()),
        );
        expect(monitorHit, isTrue);
      },
    );

    test('connect on an already closed session throws TerminalSessionClosed immediately', () async {
      var dialCalled = false;
      final session = TerminalSession(
        source: ServerSource(ssh),
        sshDialer: (spi, {onKeyboardInteractive}) async {
          dialCalled = true;
          throw StateError('should not dial');
        },
      );
      session.close();

      await expectLater(
        session.connect(),
        throwsA(isA<TerminalSessionClosed>()),
      );
      expect(dialCalled, isFalse);
    });

    test(
      'SSH-first dual-transport server falls back to Monitor on network/timeout SSHAuthAbortError and reports active transport',
      () async {
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => server.close(force: true));
        server.listen((request) async {
          if (await answerAgentHealth(request)) return;
          request.response
            ..statusCode = HttpStatus.ok
            ..headers.contentType = ContentType.json
            ..write(
              request.uri.path == '/api/v1/login'
                  ? '{"token":"test"}'
                  : '{"access":{"ok":true}}',
            );
          await request.response.close();
        });

        final dual = Spi(
          name: 'dual',
          id: 'dual-term-abort-network',
          ssh: const SshCredential(ip: '10.0.0.1', port: 22, user: 'root'),
          monitorHttp: MonitorHttpCredential(
            addr: 'http://127.0.0.1:${server.port}',
          ),
          preferredTransport: ServerTransport.ssh,
        );
        for (final err in [
          SSHAuthAbortError('Authentication timed out'),
          SSHAuthAbortError(
            'Connection closed',
            SSHSocketError(const SocketException('reset by peer')),
          ),
        ]) {
          final reported = <ServerTransport>[];
          final session = TerminalSession(
            source: ServerSource(dual),
            sshDialer: (spi, {onKeyboardInteractive}) async => throw err,
          );
          addTearDown(session.close);

          final backend = await session.connect(
            onTransportConnected: reported.add,
          );
          expect(backend, isA<MonitorShellBackend>());
          expect(reported, [ServerTransport.monitorHttp]);
          expect(session.backendTransport, ServerTransport.monitorHttp);
        }

        // Excluding a failed Monitor transport forces failover to SSH even when
        // Monitor's capabilities probe still reports granted.
        final sshClient = SSHClient(IdleSshSocket(), username: 'root');
        addTearDown(sshClient.close);
        final excludedSession = TerminalSession(
          source: ServerSource(dual),
          sshDialer: (spi, {onKeyboardInteractive}) async => sshClient,
        );
        addTearDown(excludedSession.close);
        final sshBackend = await excludedSession.connect(
          activeTransport: ServerTransport.monitorHttp,
          excludeTransports: const {ServerTransport.monitorHttp},
        );
        expect(sshBackend, isA<SshShellBackend>());
        expect(excludedSession.backendTransport, ServerTransport.ssh);
      },
    );

    test('an agent granting access is a shell source', () {
      final session = TerminalSession(source: ServerSource(monitor));
      session.adopt(
        null,
        granted: MonitorAccess.granted,
        viaHop: false,
      );

      expect(session.backend, isNotNull);
      // One PTY, so nothing that needs a second channel — tmux, the AI helper's
      // probe — may be offered.
      expect(session.canExec, isFalse);
    });

    test('an agent that granted nothing is not', () {
      final session = TerminalSession(source: ServerSource(monitor));
      session.adopt(null, granted: MonitorAccess.none, viaHop: false);

      expect(session.backend, isNull);
    });

    test('an SSH server with no connection to adopt has none yet', () {
      final session = TerminalSession(source: ServerSource(ssh));
      session.adopt(
        null,
        granted: MonitorAccess.granted,
        viaHop: false,
      );

      // The grant is the agent's, and this server has no agent. Answering
      // otherwise would open the wrong machine's shell.
      expect(session.backend, isNull);
    });

    test('closing hangs up a connection this session opened', () {
      final session = TerminalSession(source: ServerSource(monitor));
      session.adopt(
        null,
        granted: MonitorAccess.granted,
        viaHop: false,
      );

      session.close();

      expect(session.backend, isNull);
    });

    test('closing closes the shell that was on screen', () {
      final session = TerminalSession(source: ServerSource(ssh));
      final shell = _FakeShell();
      session.bindForeground(shell);

      session.close();

      expect(shell.closed, isTrue);
      expect(session.foreground, isNull);
    });
  });

  group('after a failure', () {
    // The status poller's connection, adopted: open, and borrowed.
    (TerminalSession, SSHClient) adopted() {
      final client = SSHClient(IdleSshSocket(), username: 'test');
      final session = TerminalSession(source: ServerSource(ssh))..adopt(client, viaHop: false);
      return (session, client);
    }

    test('a borrowed connection that answers is kept; every shell goes', () {
      final (session, client) = adopted();
      final shell = _FakeShell();
      final unbound = _FakeShell();
      session.bindForeground(shell);

      session.dropBackend(alive: true, unbound: unbound);

      expect(client.isClosed, isFalse);
      expect(session.backend, isNull);
      expect(shell.closed, isTrue);
      expect(unbound.closed, isTrue);
      client.close();
    });

    test('a borrowed connection that does not answer is closed', () {
      final (session, client) = adopted();

      session.dropBackend(alive: false);

      expect(client.isClosed, isTrue);
      expect(session.backend, isNull);
    });

    test('a connection this session opened is closed, answering or not', () async {
      final owned = FakeShellBackend();
      final session = TerminalSession(
        source: ConsoleSource(id: 'c', label: 'web-01', connect: () async => owned),
      );
      await session.connect();

      session.dropBackend(alive: true);

      expect(owned.isClosed, isTrue);
      expect(session.backend, isNull);
    });
  });

  group('a guest console', () {
    test('is opened by its own connect, each time, and owned', () async {
      var connects = 0;
      final backends = <_ConsoleBackend>[];
      final source = ConsoleSource(
        id: 'virt-console:s:qemu/100',
        label: 'web-01',
        connect: () async {
          connects++;
          final backend = _ConsoleBackend();
          backends.add(backend);
          return backend;
        },
      );
      final session = TerminalSession(source: source);
      expect(session.spi, isNull, reason: 'nothing of the host applies');

      // Nothing to borrow: the status poller holds no console.
      session.adopt(null, viaHop: false);
      expect(session.backend, isNull);

      await session.connect();
      expect(connects, 1);
      expect(session.canExec, isFalse);

      // A reconnect is a new console, and the old one is let go.
      session.closeBackend();
      expect(backends.single.closed, isTrue);
      await session.connect();
      expect(connects, 2);

      session.close();
      expect(backends.last.closed, isTrue, reason: 'the session owned it');
    });

    test('closed while connecting: what arrives late is hung up', () async {
      final arriving = Completer<ShellBackend>();
      final arrived = _ConsoleBackend();
      final session = TerminalSession(
        source: ConsoleSource(
          id: 'virt-console:s:qemu/100',
          label: 'web-01',
          connect: () => arriving.future,
        ),
      );

      final connecting = session.connect();
      // The page left before the console answered, and parking a session
      // with no shell closes it.
      session.close();
      arriving.complete(arrived);

      await expectLater(connecting, throwsA(isA<TerminalSessionClosed>()));
      expect(arrived.closed, isTrue, reason: 'nothing else would close it');
      expect(session.backend, isNull);
      expect(
        isRetryableTerminalConnectionError(const TerminalSessionClosed()),
        isFalse,
      );
    });

    test('a failure retries only when it says it may', () {
      expect(
        isRetryableTerminalConnectionError(
          const TerminalConsoleErr('link dropped', retryable: true),
        ),
        isTrue,
      );
      expect(
        isRetryableTerminalConnectionError(
          const TerminalConsoleErr('ticket refused'),
        ),
        isFalse,
      );
    });
  });

  test('initial reconnect retries transport errors only', () {
    expect(
      isRetryableTerminalConnectionError(TimeoutException('slow')),
      isTrue,
    );
    expect(
      isRetryableTerminalConnectionError(
        const MonitorHttpErr(type: MonitorHttpErrType.net),
      ),
      isTrue,
    );
    // A relayed target that is not listening yet, typed apart from `net`.
    expect(
      isRetryableTerminalConnectionError(
        const MonitorHttpErr(type: MonitorHttpErrType.targetUnreachable),
      ),
      isTrue,
    );
    expect(
      isRetryableTerminalConnectionError(
        const MonitorHttpErr(type: MonitorHttpErrType.relayForbidden),
      ),
      isFalse,
    );
    expect(
      isRetryableTerminalConnectionError(
        const MonitorHttpErr(type: MonitorHttpErrType.auth),
      ),
      isFalse,
    );
    expect(
      isRetryableTerminalConnectionError(
        const TerminalRemoteAccessUnavailable(),
      ),
      isFalse,
    );
  });

  test('a connection turned away before authentication is retried', () {
    // What sshd's `MaxStartups` sends in place of its version line.
    expect(
      isRetryableTerminalConnectionError(
        SSHAuthAbortError(
          'Connection closed before authentication',
          SSHHandshakeError('Invalid version: Not allowed at this time'),
        ),
      ),
      isTrue,
    );
    // Authentication itself failing is still for the user.
    expect(
      isRetryableTerminalConnectionError(
        SSHAuthFailError('All authentication methods failed'),
      ),
      isFalse,
    );
    expect(
      isRetryableTerminalConnectionError(
        SSHAuthAbortError('Connection closed before authentication'),
      ),
      isFalse,
    );
  });
}

class _ConsoleBackend implements ShellBackend {
  var closed = false;

  @override
  bool get isClosed => closed;

  @override
  bool get supportsExec => false;

  @override
  bool get supportsTmux => false;

  @override
  Future<ShellSession> openShell({
    required int width,
    required int height,
    Map<String, String>? environment,
  }) async => _FakeShell();

  @override
  Future<ShellSession> execute(
    String command, {
    required int width,
    required int height,
    Map<String, String>? environment,
  }) => throw UnsupportedError('console');

  @override
  Future<void> ping() async {}

  @override
  void close() => closed = true;
}
