import 'dart:async';
import 'dart:typed_data';

import 'package:server_box/core/ssh/mosh.dart';
import 'package:server_box/core/utils/transport_failover.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/terminal/shell_backend.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/data/terminal/session_manager.dart';
import 'package:server_box/data/terminal/terminal_reconnect_coordinator.dart';
import 'package:server_box/data/terminal/terminal_session.dart';
import 'package:server_box/data/terminal/terminal_source.dart';
import 'package:server_box/data/terminal/tmux/tmux_export.dart';
import 'package:test/test.dart';

import '../../helpers/test_db.dart';

void main() {
  const source = ServerSource(Spi(id: 'srv-1', name: 'srv'));

  TerminalReconnectCoordinator makeCoordinator({
    required TerminalSession session,
    required List<TerminalReconnectEvent> events,
    Future<ShellBackend> Function()? connectBackend,
    Future<TmuxReattachResult> Function(String, {required bool Function() isCurrent})? reattachTmux,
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
      reattachTmux: reattachTmux ?? (_, {required isCurrent}) async => TmuxReattachResult.missing,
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

    test('a dismissed SSH prompt ends the reconnect without retrying', () async {
      final backend = _FakeBackend()..isClosed = true;
      final session = _TestTerminalSession(source: source, backend: backend);
      final events = <TerminalReconnectEvent>[];
      var attempts = 0;
      final coord = makeCoordinator(
        session: session,
        events: events,
        connectBackend: () async {
          attempts++;
          throw const SshAuthCancelled();
        },
      );

      await coord.reconnectUser();

      expect(attempts, 1);
      expect(coord.phase, ReconnectPhase.disconnected);
      expect(session.backend, isNull);

      coord.dispose();
      session.dispose();
    });

    test('a dismissed key passphrase prompt also ends the reconnect', () async {
      final backend = _FakeBackend()..isClosed = true;
      final session = _TestTerminalSession(source: source, backend: backend);
      var attempts = 0;
      final coord = makeCoordinator(
        session: session,
        events: [],
        connectBackend: () async {
          attempts++;
          throw const SSHErr(
            type: SSHErrType.noPrivateKey,
            cause: SshAuthCancelled(),
          );
        },
      );

      await coord.reconnectUser();
      expect(attempts, 1);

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
        reattachTmux: (_, {required isCurrent}) async => TmuxReattachResult.missing,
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
          reattachTmux: (name, {required isCurrent}) async => TmuxReattachResult.failed,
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
          reattachTmux: (_, {required isCurrent}) async => TmuxReattachResult.missing,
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
  _abortTests(source);
  _dualTransportTmuxFailoverTests();
}

void _dualTransportTmuxFailoverTests() {
  group('dual-transport tmux reconnect failover', () {
    setUp(() async => openTestDb());
    tearDown(() async => closeTestDb());

    Spi seedDualTransportServer() {
      final spi = const Spi(
        id: 'srv-dual-tmux',
        name: 'dual',
        routes: [
          ServerRoute(nodeId: 'n-ssh'),
          ServerRoute(nodeId: 'n-mon'),
        ],
      );
      Stores.server.saveWithOwned(
        spi,
        credentials: const [
          route.SshCredential(id: 'c-ssh', ownerServerId: 'srv-dual-tmux', user: 'root'),
          route.MonitorCredential(id: 'c-mon', ownerServerId: 'srv-dual-tmux', pwd: 'pw'),
        ],
        nodes: [
          const SshNode(
            id: 'n-ssh',
            ownerServerId: 'srv-dual-tmux',
            host: '10.0.0.1',
            port: 22,
            credentialId: 'c-ssh',
          ),
          MonitorNode(
            id: 'n-mon',
            ownerServerId: 'srv-dual-tmux',
            url: Uri.parse('https://10.0.0.1:3770'),
            credentialId: 'c-mon',
          ),
        ],
      );
      return spi;
    }

    test('primary drop during tmux reattach fails over and reattaches tmux on alternate transport', () async {
      final spi = seedDualTransportServer();
      final primary = _FakeBackend(supportsTmux: true)..pingError = StateError('dead link');
      final secondary = _FakeBackend(supportsTmux: true);
      final session = _TestTerminalSession(
        source: ServerSource(spi),
        backend: primary,
        transport: ServerTransport.ssh,
      );
      session.tmux.saveState(sessionName: 'work', windowIndex: 2);

      final excluded = <Set<ServerTransport>>[];
      final reattachOn = <ServerTransport?>[];
      final events = <TerminalReconnectEvent>[];

      final coordinator = TerminalReconnectCoordinator(
        session: session,
        isAdopted: false,
        connectBackend: () async {
          session.installBackend(primary, transport: ServerTransport.ssh);
          return primary;
        },
        connectBackendExcluding: (ex) async {
          excluded.add(Set<ServerTransport>.of(ex));
          session.installBackend(secondary, transport: ServerTransport.monitorHttp);
          return secondary;
        },
        reattachTmux: (name, {required isCurrent}) async {
          reattachOn.add(session.backendTransport);
          if (session.backendTransport == ServerTransport.ssh) {
            return TmuxReattachResult.failed;
          }
          return TmuxReattachResult.attached;
        },
        canReconnect: () => true,
        isOpeningTerminal: () => false,
        isInitialConnectionReady: () => true,
        isMoshFallbackAvailable: () => false,
        confirmUserReconnect: () async => true,
        onEvent: events.add,
        maxReconnectAttempts: 1,
        reconnectBaseInterval: const Duration(milliseconds: 1),
      );

      await coordinator.onConnectionLossSuspected();

      expect(coordinator.phase, ReconnectPhase.idle);
      expect(excluded, [{ServerTransport.ssh}]);
      expect(reattachOn, [ServerTransport.ssh, ServerTransport.monitorHttp]);
      expect(session.tmux.restoreState.sessionName, 'work');
      final restoredEvent = events.whereType<ReconnectRestored>().single;
      expect(restoredEvent.rawShell, isNull);

      coordinator.dispose();
      session.dispose();
    });

    test('failover to non-tmux alternate transport falls back to raw shell and clears tmux', () async {
      final spi = seedDualTransportServer();
      final primary = _FakeBackend(supportsTmux: true)..pingError = StateError('dead link');
      final secondary = _FakeBackend(supportsTmux: false);
      final session = _TestTerminalSession(
        source: ServerSource(spi),
        backend: primary,
        transport: ServerTransport.ssh,
      );
      session.tmux.saveState(sessionName: 'work', windowIndex: 2);

      final events = <TerminalReconnectEvent>[];
      final coordinator = TerminalReconnectCoordinator(
        session: session,
        isAdopted: false,
        connectBackend: () async {
          session.installBackend(primary, transport: ServerTransport.ssh);
          return primary;
        },
        connectBackendExcluding: (_) async {
          session.installBackend(secondary, transport: ServerTransport.monitorHttp);
          return secondary;
        },
        reattachTmux: (_, {required isCurrent}) async => TmuxReattachResult.failed,
        canReconnect: () => true,
        isOpeningTerminal: () => false,
        isInitialConnectionReady: () => true,
        isMoshFallbackAvailable: () => false,
        confirmUserReconnect: () async => true,
        onEvent: events.add,
        maxReconnectAttempts: 1,
        reconnectBaseInterval: const Duration(milliseconds: 1),
      );

      await coordinator.onConnectionLossSuspected();

      expect(coordinator.phase, ReconnectPhase.idle);
      expect(session.tmux.restoreState.sessionName, isNull);
      final restoredEvent = events.whereType<ReconnectRestored>().single;
      expect(restoredEvent.rawShell, isNotNull);

      coordinator.dispose();
      session.dispose();
    });

    test('shell-open failover reattaches tmux on the alternate transport without opening a raw shell', () async {
      final spi = seedDualTransportServer();
      final primary = _FakeBackend(supportsTmux: false)..openShellError = StateError('pty dead');
      final secondary = _FakeBackend(supportsTmux: true);
      final session = _TestTerminalSession(
        source: ServerSource(spi),
        backend: primary,
        transport: ServerTransport.monitorHttp,
      );
      session.tmux.saveState(sessionName: 'work', windowIndex: 2);

      final reattachCalls = <String>[];
      final events = <TerminalReconnectEvent>[];
      final coordinator = TerminalReconnectCoordinator(
        session: session,
        isAdopted: false,
        connectBackend: () async {
          session.installBackend(primary, transport: ServerTransport.monitorHttp);
          return primary;
        },
        connectBackendExcluding: (_) async {
          session.installBackend(secondary, transport: ServerTransport.ssh);
          return secondary;
        },
        reattachTmux: (name, {required isCurrent}) async {
          reattachCalls.add(name);
          return TmuxReattachResult.attached;
        },
        canReconnect: () => true,
        isOpeningTerminal: () => false,
        isInitialConnectionReady: () => true,
        isMoshFallbackAvailable: () => false,
        confirmUserReconnect: () async => true,
        onEvent: events.add,
        maxReconnectAttempts: 1,
        reconnectBaseInterval: const Duration(milliseconds: 1),
      );

      await coordinator.onConnectionLossSuspected();

      expect(coordinator.phase, ReconnectPhase.idle);
      expect(reattachCalls, ['work']);
      final restored = events.whereType<ReconnectRestored>().single;
      expect(restored.rawShell, isNull);

      coordinator.dispose();
      session.dispose();
    });

    test('shell-open failover with failed tmux reattach keeps saved tmux target and enters askingLeave', () async {
      final spi = seedDualTransportServer();
      final primary = _FakeBackend(supportsTmux: false)..openShellError = StateError('pty dead');
      final secondary = _FakeBackend(supportsTmux: true);
      final session = _TestTerminalSession(
        source: ServerSource(spi),
        backend: primary,
        transport: ServerTransport.monitorHttp,
      );
      session.tmux.saveState(sessionName: 'work', windowIndex: 2);

      final events = <TerminalReconnectEvent>[];
      final coordinator = TerminalReconnectCoordinator(
        session: session,
        isAdopted: false,
        connectBackend: () async {
          session.installBackend(primary, transport: ServerTransport.monitorHttp);
          return primary;
        },
        connectBackendExcluding: (_) async {
          session.installBackend(secondary, transport: ServerTransport.ssh);
          return secondary;
        },
        reattachTmux: (_, {required isCurrent}) async => TmuxReattachResult.failed,
        canReconnect: () => true,
        isOpeningTerminal: () => false,
        isInitialConnectionReady: () => true,
        isMoshFallbackAvailable: () => false,
        confirmUserReconnect: () async => false,
        onEvent: events.add,
        maxReconnectAttempts: 1,
        reconnectBaseInterval: const Duration(milliseconds: 1),
      );

      await coordinator.onConnectionLossSuspected();

      expect(coordinator.phase, ReconnectPhase.askingLeave);
      expect(events.whereType<ReconnectAskLeave>(), hasLength(1));
      expect(events.whereType<ReconnectRestored>(), isEmpty);
      expect(session.tmux.restoreState.sessionName, 'work');

      coordinator.dispose();
      session.dispose();
    });
  });
}

void _abortTests(ServerSource source) {
  group('reconnect abort', () {
    TerminalReconnectCoordinator coordinatorFor(
      TerminalSession session, {
      required Future<ShellBackend> Function() connectBackend,
      Future<TmuxReattachResult> Function(String, {required bool Function() isCurrent})? reattachTmux,
    }) => TerminalReconnectCoordinator(
      session: session,
      isAdopted: false,
      connectBackend: connectBackend,
      reattachTmux: reattachTmux ?? (_, {required isCurrent}) async => TmuxReattachResult.missing,
      canReconnect: () => true,
      isOpeningTerminal: () => false,
      isInitialConnectionReady: () => true,
      isMoshFallbackAvailable: () => false,
      confirmUserReconnect: () async => true,
      onEvent: (_) {},
      maxReconnectAttempts: 1,
      reconnectBaseInterval: const Duration(milliseconds: 1),
    );

    test('an end requested during the ping tears nothing down', () async {
      final backend = _FakeBackend()..pingGate = Completer<void>();
      final session = _TestTerminalSession(source: source, backend: backend);
      final shell = _FakeShell();
      session.bindForeground(shell);
      var connects = 0;
      final coordinator = coordinatorFor(
        session,
        connectBackend: () async {
          connects++;
          return backend;
        },
      );

      final reconnect = coordinator.reconnectUser();
      await Future<void>.delayed(Duration.zero);
      expect(coordinator.isBusy, isTrue);
      coordinator.requestEnd();
      backend.pingGate!.complete();
      await reconnect;

      expect(coordinator.phase, ReconnectPhase.idle);
      expect(coordinator.isBusy, isFalse);
      expect(session.foreground, same(shell));
      expect(backend.isClosed, isFalse);
      expect(connects, 0);

      coordinator.dispose();
      session.dispose();
    });

    test('a reconnect cancelled during the ping watches the link again', () async {
      final backend = _FakeBackend()..pingGate = Completer<void>();
      final session = _TestTerminalSession(source: source, backend: backend);
      session.bindForeground(_FakeShell());
      final coordinator = coordinatorFor(session, connectBackend: () async => backend);
      coordinator.startHealthTimer();

      final reconnect = coordinator.reconnectUser();
      await Future<void>.delayed(Duration.zero);
      expect(coordinator.isHealthTimerActive, isFalse);
      coordinator.cancelReconnect();
      backend.pingGate!.complete();
      await reconnect;

      expect(coordinator.phase, ReconnectPhase.idle);
      expect(coordinator.isHealthTimerActive, isTrue);

      coordinator.dispose();
      session.dispose();
    });

    test('a reconnect cancelled during a failing ping reports the link down', () async {
      final backend = _FakeBackend()..pingGate = Completer<void>();
      final session = _TestTerminalSession(source: source, backend: backend);
      session.bindForeground(_FakeShell());
      final events = <TerminalReconnectEvent>[];
      final coordinator = TerminalReconnectCoordinator(
        session: session,
        isAdopted: false,
        connectBackend: () async => backend,
        reattachTmux: (_, {required isCurrent}) async => TmuxReattachResult.missing,
        canReconnect: () => true,
        isOpeningTerminal: () => false,
        isInitialConnectionReady: () => true,
        isMoshFallbackAvailable: () => false,
        confirmUserReconnect: () async => true,
        onEvent: events.add,
      );

      final reconnect = coordinator.reconnectUser();
      await Future<void>.delayed(Duration.zero);
      coordinator.cancelReconnect();
      backend.isClosed = true;
      backend.pingGate!.complete();
      await reconnect;

      expect(coordinator.phase, ReconnectPhase.disconnected);
      expect(
        events.whereType<ReconnectStatusChanged>().last.status,
        TermSessionStatus.disconnected,
      );
      expect(coordinator.isHealthTimerActive, isTrue);

      coordinator.dispose();
      session.dispose();
    });

    test('an aborted reattach leaves a client the session took since', () async {
      final backend = _FakeBackend();
      final session = _TestTerminalSession(source: source, backend: backend);
      session.tmux.saveState(sessionName: 'dev');
      final otherShell = _FakeShell();
      final other = TmuxControlClient(otherShell);
      late final TerminalReconnectCoordinator coordinator;
      coordinator = coordinatorFor(
        session,
        connectBackend: () async {
          session.installBackend(backend);
          return backend;
        },
        reattachTmux: (_, {required isCurrent}) async {
          final rawShell = _FakeShell();
          final mine = TmuxControlClient(rawShell);
          session.tmux.attach(mine);
          session.bindForeground(TmuxControlShellSession(mine, rawShell));
          // Another page takes the session over before this one returns.
          session.tmux.attach(other);
          coordinator.cancelReconnect();
          return TmuxReattachResult.attached;
        },
      );

      await coordinator.reconnectUser();

      expect(session.tmux.client, same(other));

      coordinator.dispose();
      session.dispose();
    });

    test(
      'tmux reconnect falling back to a backend without tmux clears tmux state and opens a raw shell',
      () async {
        final sshBackend = _FakeBackend(supportsTmux: true);
        final monitorBackend = _FakeBackend(supportsTmux: false);
        final session = _TestTerminalSession(
          source: source,
          backend: sshBackend,
        );
        session.tmux.saveState(sessionName: 'work');
        var reattachCalls = 0;
        final events = <TerminalReconnectEvent>[];

        final coordinator = TerminalReconnectCoordinator(
          session: session,
          isAdopted: false,
          connectBackend: () async {
            session.installBackend(monitorBackend);
            return monitorBackend;
          },
          reattachTmux: (_, {required isCurrent}) async {
            reattachCalls++;
            return TmuxReattachResult.failed;
          },
          canReconnect: () => true,
          isOpeningTerminal: () => false,
          isInitialConnectionReady: () => true,
          isMoshFallbackAvailable: () => false,
          confirmUserReconnect: () async => true,
          onEvent: events.add,
          maxReconnectAttempts: 1,
          reconnectBaseInterval: const Duration(milliseconds: 1),
        );

        await coordinator.reconnectUser();

        expect(reattachCalls, 0);
        expect(session.tmux.currentSessionName, isNull);
        expect(
          events.whereType<ReconnectRestored>().single.rawShell,
          isNotNull,
        );

        coordinator.dispose();
        session.dispose();
      },
    );
  });
}

/// Subclass only to allow installing a fake backend during unit tests without
/// opening a real socket.
final class _TestTerminalSession extends TerminalSession {
  _TestTerminalSession({
    required super.source,
    ShellBackend? backend,
    ServerTransport? transport,
  }) : _overrideBackend = backend,
       _overrideTransport = transport;

  ShellBackend? _overrideBackend;
  ServerTransport? _overrideTransport;

  void installBackend(ShellBackend backend, {ServerTransport? transport}) {
    _overrideBackend = backend;
    if (transport != null) _overrideTransport = transport;
  }

  @override
  ShellBackend? get backend => _overrideBackend ?? super.backend;

  @override
  ServerTransport? get backendTransport =>
      _overrideTransport ?? super.backendTransport;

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
    _overrideTransport = null;
    super.dropBackend(alive: alive, unbound: unbound);
  }
}

final class _FakeBackend implements ShellBackend {
  _FakeBackend({this.supportsTmux = true});

  @override
  bool isClosed = false;

  Object? openShellError;
  Object? pingError;

  /// Holds [ping] until completed.
  Completer<void>? pingGate;

  @override
  bool get supportsExec => false;

  @override
  final bool supportsTmux;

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
    await pingGate?.future;
    if (pingError != null) throw pingError!;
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
