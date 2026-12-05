import 'dart:async';
import 'dart:typed_data';

import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/shell_backend.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/terminal/terminal_session.dart';
import 'package:server_box/data/terminal/terminal_source.dart';
import 'package:server_box/data/terminal/tmux/tmux_export.dart';
import 'package:server_box/data/terminal/tmux/tmux_ids.dart';
import 'package:server_box/view/page/ssh/page/tmux_page_controller.dart';
import 'package:server_box/view/page/ssh/widget/tmux_session_picker_sheet.dart';
import 'package:test/test.dart';

import '../../../../../helpers/rust_lib_helper.dart';

void main() {
  setUpAll(() => initRustLibForTest());

  final source = ServerSource(
    Spi(
      id: 'srv-1',
      name: 'srv',
      ssh: const SshCredential(ip: '127.0.0.1'),
    ),
  );

  group('TerminalTmuxState', () {
    test('attach, detach, saveState, clear, and disposeClient lifecycle', () async {
      final shell = _FakeShellSession();
      final client = TmuxControlClient(shell);
      final state = TerminalTmuxState();
      var notifications = 0;
      state.addListener(() => notifications++);

      state.attach(client);
      expect(state.isAttached, isTrue);
      expect(state.client, same(client));
      expect(notifications, 1);

      state.saveState(sessionName: 'main', windowIndex: 2);
      expect(state.currentSessionName, 'main');
      expect(state.currentWindowIndex, 2);
      expect(state.restoreState.sessionName, 'main');
      expect(state.restoreState.windowIndex, 2);

      // detach drops the live client without clearing restore metadata.
      state.detach();
      expect(state.isAttached, isFalse);
      expect(state.client, isNull);
      expect(state.restorableSessionName, 'main');
      expect(state.restorableWindowIndex, 2);

      state.clear();
      expect(state.currentSessionName, isNull);
      expect(state.currentWindowIndex, isNull);
      expect(state.restorableSessionName, isNull);
      expect(state.restorableWindowIndex, isNull);

      state.attach(client);
      await state.disposeClient();
      expect(state.client, isNull);
      expect(state.isAttached, isFalse);

      shell.close();
    });
  });

  group('TmuxPageController', () {
    test('launchPlanFromPick maps all picker results', () {
      final existing = TmuxPageController.launchPlanFromPick(
        TmuxPickExisting(
          sessionId: TmuxSessionId(r'$1'),
          sessionName: 'work',
        ),
        tmuxBin: '/usr/bin/tmux',
      );
      expect(existing.shouldLaunchTmux, isTrue);
      expect(existing.sessionName, 'work');
      expect(existing.command, contains('/usr/bin/tmux'));

      final created = TmuxPageController.launchPlanFromPick(
        const TmuxPickNew('dev'),
        tmuxBin: 'tmux',
      );
      expect(created.shouldLaunchTmux, isTrue);
      expect(created.sessionName, 'dev');

      expect(
        TmuxPageController.launchPlanFromPick(
          const TmuxPickSkip(),
          tmuxBin: 'tmux',
        ).shouldLaunchTmux,
        isFalse,
      );
      expect(
        TmuxPageController.launchPlanFromPick(
          const TmuxPickDetach(),
          tmuxBin: 'tmux',
        ).shouldLaunchTmux,
        isFalse,
      );
      expect(
        TmuxPageController.launchPlanFromPick(
          null,
          tmuxBin: 'tmux',
        ).shouldLaunchTmux,
        isFalse,
      );
    });

    test('detachFromPage preserves live client on TerminalSession', () async {
      final shell = _FakeShellSession();
      final client = TmuxControlClient(shell);
      final session = TerminalSession(source: source);
      session.tmux.attach(client);
      session.tmux.saveState(sessionName: 'main', windowIndex: 1);

      var redraws = 0;
      final controllerA = TmuxPageController(
        session: session,
        isMounted: () => true,
        onRedraw: () => redraws++,
        bindForeground: (_) {},
        focusTerminal: () {},
        onFallbackShellFailed: () {},
        pickSession: ({
          required sessions,
          required defaultSessionName,
          selectedSessionId,
          showSkip = false,
          showDetach = false,
        }) async => null,
        showUnavailableToast: () {},
        showErrorToast: (_) {},
      );

      // A second page adopts the same session before page A detaches.
      final controllerB = TmuxPageController(
        session: session,
        isMounted: () => true,
        onRedraw: () {},
        bindForeground: (_) {},
        focusTerminal: () {},
        onFallbackShellFailed: () {},
        pickSession: ({
          required sessions,
          required defaultSessionName,
          selectedSessionId,
          showSkip = false,
          showDetach = false,
        }) async => null,
        showUnavailableToast: () {},
        showErrorToast: (_) {},
      );

      final handlerB = session.tmux.onClientClosed;
      controllerA.detachFromPage();

      // Page A detaching must not dispose the client or clear page B's handler.
      expect(session.tmux.client, same(client));
      expect(session.tmux.currentSessionName, 'main');
      expect(session.tmux.onClientClosed, same(handlerB));

      // Updates no longer notify page A.
      final before = redraws;
      session.tmux.saveState(sessionName: 'main', windowIndex: 2);
      expect(redraws, before);

      controllerB.detachFromPage();
      expect(session.tmux.onClientClosed, isNull);
      session.dispose();
      shell.close();
    });
  });
}

final class _FakeShellSession implements ShellSession {
  final _stdout = StreamController<Uint8List>.broadcast(sync: true);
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
