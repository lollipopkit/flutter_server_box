import 'dart:async';
import 'dart:typed_data';

import 'package:server_box/core/ssh/mosh.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/shell_backend.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/terminal/session_manager.dart';
import 'package:server_box/data/terminal/terminal_reconnect_coordinator.dart';
import 'package:server_box/data/terminal/terminal_session.dart';
import 'package:server_box/data/terminal/terminal_source.dart';
import 'package:server_box/data/terminal/tmux/tmux_export.dart';
import 'package:test/test.dart';

void main() {
  final source = ServerSource(
    Spi(
      id: 'srv-1',
      name: 'srv',
      ssh: const SshCredential(ip: '127.0.0.1'),
    ),
  );

  TerminalReconnectCoordinator makeCoordinator({
    required TerminalSession session,
    required List<TerminalReconnectEvent> events,
    Future<ShellBackend> Function()? connectBackend,
    Future<TmuxReattachResult> Function(String)? reattachTmux,
    bool isAdopted = false,
    bool canReconnect = true,
    bool openingTerminal = false,
    bool initialReady = true,
    bool Function()? moshFallback,
    Future<bool> Function()? confirmUserReconnect,
  }) {
    return TerminalReconnectCoordinator(
      session: session,
      isAdopted: isAdopted,
      connectBackend: connectBackend ?? () async => throw StateError('connect failed'),
      reattachTmux: reattachTmux ?? (_) async => TmuxReattachResult.missing,
      canReconnect: () => canReconnect,
      isOpeningTerminal: () => openingTerminal,
      isInitialConnectionReady: () => initialReady,
      isMoshFallbackAvailable: moshFallback ?? () => false,
      confirmUserReconnect: confirmUserReconnect ?? () async => true,
      onEvent: events.add,
      connectionCheckInterval: const Duration(hours: 1),
      connectionCheckTimeout: const Duration(milliseconds: 50),
      maxKeepAliveFailures: 2,
      connectionCheckRetryDelay: const Duration(milliseconds: 1),
      maxReconnectAttempts: 2,
      reconnectBaseInterval: const Duration(milliseconds: 1),
      reconnectMaxInterval: const Duration(milliseconds: 2),
    );
  }

  group('TerminalReconnectCoordinator', () {
    test('auto recovery restores raw shell and returns to idle', () async {
      final oldBackend = _FakeBackend();
      final newBackend = _FakeBackend();
      final session = _TestTerminalSession(source: source, backend: oldBackend);
      final events = <TerminalReconnectEvent>[];
      final coord = makeCoordinator(
        session: session,
        events: events,
        connectBackend: () async {
          session.installBackend(newBackend);
          return newBackend;
        },
      );

      await coord.onConnectionLossSuspected();

      expect(coord.phase, ReconnectPhase.idle);
      expect(events.whereType<ReconnectProgressVisible>().map((e) => e.visible), [
        true,
        false,
      ]);
      expect(events.whereType<ReconnectRestored>(), hasLength(1));
      expect(events.whereType<ReconnectRestored>().single.rawShell, isNotNull);
      expect(coord.isHealthTimerActive, isTrue);

      coord.dispose();
      session.dispose();
    });

    test('failed auto recovery enters askingLeave and resolves actions', () async {
      final backend = _FakeBackend()..isClosed = true;
      final session = _TestTerminalSession(source: source, backend: backend);
      final events = <TerminalReconnectEvent>[];
      final coord = makeCoordinator(
        session: session,
        events: events,
      );

      await coord.onConnectionLossSuspected();

      expect(coord.phase, ReconnectPhase.askingLeave);
      expect(events.whereType<ReconnectAskLeave>(), hasLength(1));

      coord.resolveLeavePrompt(DisconnectAction.leave);
      expect(coord.phase, ReconnectPhase.idle);
      expect(events.whereType<ReconnectLeaveRequested>(), hasLength(1));

      coord.dispose();
      session.dispose();
    });

    test('user reconnect asks confirmation without tmux and handles cancel', () async {
      final backend = _FakeBackend();
      final session = _TestTerminalSession(source: source, backend: backend);
      final events = <TerminalReconnectEvent>[];
      var confirmCalls = 0;
      late TerminalReconnectCoordinator coord;
      coord = makeCoordinator(
        session: session,
        events: events,
        confirmUserReconnect: () async {
          confirmCalls++;
          return true;
        },
        connectBackend: () async {
          coord.cancelReconnect();
          return backend;
        },
      );

      await coord.reconnectUser();

      expect(confirmCalls, 1);
      expect(coord.phase, ReconnectPhase.disconnected);
      expect(
        events.whereType<ReconnectTerminalNotice>().map((e) => e.notice),
        containsAllInOrder([ReconnectNotice.reconnecting, ReconnectNotice.failed]),
      );
      expect(
        events.whereType<ReconnectStatusChanged>().last.status,
        TermSessionStatus.disconnected,
      );

      coord.dispose();
      session.dispose();
    });

    test('requestEnd suppresses automatic reconnect on connection loss', () async {
      final backend = _FakeBackend()..isClosed = true;
      final session = _TestTerminalSession(source: source, backend: backend);
      final events = <TerminalReconnectEvent>[];
      final coord = makeCoordinator(session: session, events: events);

      coord.requestEnd();
      await coord.onConnectionLossSuspected();

      expect(coord.phase, ReconnectPhase.idle);
      expect(events, isEmpty);

      coord.dispose();
      session.dispose();
    });

    test('mosh failure on non-adopted page skips askingLeave', () async {
      final backend = _FakeBackend()
        ..openShellError = const MoshException(MoshErrType.udpTimeout, 'timeout');
      final session = _TestTerminalSession(source: source, backend: backend);
      final events = <TerminalReconnectEvent>[];
      var moshFallback = false;

      final wrapped = TerminalReconnectCoordinator(
        session: session,
        isAdopted: false,
        connectBackend: () async {
          session.installBackend(backend);
          return backend;
        },
        reattachTmux: (_) async => TmuxReattachResult.missing,
        canReconnect: () => true,
        isOpeningTerminal: () => false,
        isInitialConnectionReady: () => true,
        isMoshFallbackAvailable: () => moshFallback,
        confirmUserReconnect: () async => true,
        onEvent: (event) {
          events.add(event);
          if (event is ReconnectMoshFailed) moshFallback = true;
        },
        maxReconnectAttempts: 1,
        reconnectBaseInterval: const Duration(milliseconds: 1),
      );

      await wrapped.onConnectionLossSuspected();

      expect(wrapped.phase, ReconnectPhase.disconnected);
      expect(events.whereType<ReconnectMoshFailed>(), hasLength(1));
      expect(events.whereType<ReconnectAskLeave>(), isEmpty);

      // Reinstall a live backend and verify a successful ping returns
      // disconnected -> idle.
      session.installBackend(backend);
      await wrapped.checkConnectionHealth();
      expect(wrapped.phase, ReconnectPhase.idle);

      wrapped.dispose();
      session.dispose();
    });

    test(
      'failed reconnect of a tmux session detaches the disposed client while keeping restore metadata',
      () async {
        final backend = _FakeBackend();
        final session = _TestTerminalSession(source: source, backend: backend);
        final rawShell = _FakeShell();
        final client = TmuxControlClient(rawShell);
        final tmuxShell = TmuxControlShellSession(client, rawShell);
        session.tmux.attach(client);
        session.tmux.saveState(sessionName: 'dev', windowIndex: 1);
        session.bindForeground(tmuxShell);

        final coordinator = TerminalReconnectCoordinator(
          session: session,
          isAdopted: false,
          connectBackend: () async => throw StateError('offline'),
          reattachTmux: (name) async => TmuxReattachResult.failed,
          canReconnect: () => true,
          isOpeningTerminal: () => false,
          isInitialConnectionReady: () => true,
          isMoshFallbackAvailable: () => false,
          confirmUserReconnect: () async => true,
          onEvent: (_) {},
          maxReconnectAttempts: 1,
          reconnectBaseInterval: const Duration(milliseconds: 1),
        );

        await coordinator.reconnectUser();

        expect(coordinator.phase, ReconnectPhase.disconnected);
        expect(session.tmux.client, isNull);
        expect(session.tmux.currentSessionName, 'dev');
        expect(session.tmux.restoreState.sessionName, 'dev');

        coordinator.dispose();
        session.dispose();
      },
    );

    test(
      'reconnectUser ignores re-entrant calls while confirmUserReconnect is pending',
      () async {
        final backend = _FakeBackend();
        final session = _TestTerminalSession(source: source, backend: backend);
        final confirmGate = Completer<bool>();
        var confirmCalls = 0;

        final coordinator = TerminalReconnectCoordinator(
          session: session,
          isAdopted: false,
          connectBackend: () async => _FakeBackend(),
          reattachTmux: (_) async => TmuxReattachResult.missing,
          canReconnect: () => true,
          isOpeningTerminal: () => false,
          isInitialConnectionReady: () => true,
          isMoshFallbackAvailable: () => false,
          confirmUserReconnect: () {
            confirmCalls++;
            return confirmGate.future;
          },
          onEvent: (_) {},
          maxReconnectAttempts: 1,
          reconnectBaseInterval: const Duration(milliseconds: 1),
        );

        final first = coordinator.reconnectUser();
        final second = coordinator.reconnectUser();
        expect(confirmCalls, 1);

        confirmGate.complete(false);
        await Future.wait([first, second]);
        expect(coordinator.phase, ReconnectPhase.idle);

        coordinator.dispose();
        session.dispose();
      },
    );
  });
}

/// Subclass only to allow installing a fake backend during unit tests without
/// opening a real socket.
final class _TestTerminalSession extends TerminalSession {
  _TestTerminalSession({required super.source, ShellBackend? backend})
    : _overrideBackend = backend;

  ShellBackend? _overrideBackend;

  void installBackend(ShellBackend backend) {
    _overrideBackend = backend;
  }

  @override
  ShellBackend? get backend => _overrideBackend ?? super.backend;

  @override
  Future<ShellSession?> openShell() async {
    final b = _overrideBackend;
    if (b != null) {
      return b.openShell(width: 80, height: 24);
    }
    return super.openShell();
  }

  @override
  void dropBackend({required bool alive, ShellSession? unbound}) {
    _overrideBackend = null;
    super.dropBackend(alive: alive, unbound: unbound);
  }
}

final class _FakeBackend implements ShellBackend {
  @override
  bool isClosed = false;

  Object? openShellError;

  @override
  bool get supportsExec => false;

  @override
  bool get supportsTmux => false;

  @override
  Future<ShellSession> openShell({
    required int width,
    required int height,
    Map<String, String>? environment,
  }) async {
    if (openShellError != null) throw openShellError!;
    return _FakeShell();
  }

  @override
  Future<ShellSession> execute(
    String command, {
    required int width,
    required int height,
    Map<String, String>? environment,
  }) => throw UnsupportedError('execute');

  @override
  Future<void> ping() async {
    if (isClosed) throw StateError('closed');
  }

  @override
  void close() {
    isClosed = true;
  }
}

final class _FakeShell implements ShellSession {
  final _stdout = StreamController<Uint8List>.broadcast();
  final _done = Completer<void>();

  @override
  Stream<Uint8List>? get stdout => _stdout.stream;

  @override
  Stream<Uint8List>? get stderr => null;

  @override
  Future<void> get done => _done.future;

  @override
  void write(List<int> data) {}

  @override
  void resizeTerminal(int width, int height) {}

  @override
  void close() {
    if (!_done.isCompleted) _done.complete();
    unawaited(_stdout.close());
  }
}
