import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/terminal/shell_backend.dart';
import 'package:server_box/data/terminal/tmux/terminal_tmux_state.dart';
import 'package:server_box/data/terminal/tmux/tmux_control_client.dart';
import 'package:server_box/data/terminal/tmux/tmux_ids.dart';

final class _FakeShellSession implements ShellSession {
  final _stdout = StreamController<Uint8List>.broadcast();
  final _done = Completer<void>();
  bool closed = false;

  @override
  Stream<Uint8List>? get stdout => _stdout.stream;

  @override
  Stream<Uint8List>? get stderr => null;

  @override
  Future<void> get done => _done.future;

  void emit(String text) {
    if (!_stdout.isClosed) {
      _stdout.add(Uint8List.fromList(utf8.encode(text)));
    }
  }

  void closeStdout() {
    if (!_stdout.isClosed) _stdout.close();
  }

  @override
  void write(List<int> data) {}

  @override
  void resizeTerminal(int width, int height) {}

  @override
  void close() {
    closed = true;
    if (!_stdout.isClosed) _stdout.close();
    if (!_done.isCompleted) _done.complete();
  }
}

void main() {
  group('TerminalTmuxState', () {
    test('starts detached with empty restore state', () {
      final state = TerminalTmuxState();
      addTearDown(state.dispose);

      expect(state.isAttached, isFalse);
      expect(state.client, isNull);
      expect(state.currentSessionName, isNull);
      expect(state.currentWindowIndex, isNull);
      expect(state.restorableSessionName, isNull);
      expect(state.restorableWindowIndex, isNull);
      expect(state.restoreState.sessionName, isNull);
      expect(state.restoreState.windowIndex, isNull);
      expect(state.paneLabel(TmuxPaneId('%0')), isNull);
    });

    test('saveState records session and window and notifies listeners', () {
      final state = TerminalTmuxState();
      addTearDown(state.dispose);

      var notifications = 0;
      state.addListener(() => notifications++);

      state.saveState(sessionName: 'dev', windowIndex: 2);
      expect(state.currentSessionName, 'dev');
      expect(state.currentWindowIndex, 2);
      expect(state.restorableSessionName, 'dev');
      expect(state.restorableWindowIndex, 2);
      expect(state.restoreState.sessionName, 'dev');
      expect(state.restoreState.windowIndex, 2);
      expect(notifications, 1);
    });

    test('attach, detach, and clear manage client lifecycle and restore state', () async {
      final state = TerminalTmuxState();
      final shell = _FakeShellSession();
      final client = TmuxControlClient(shell);
      addTearDown(() async {
        await client.dispose();
        state.dispose();
      });

      var notifications = 0;
      state.addListener(() => notifications++);

      state.saveState(sessionName: 'work', windowIndex: 1);
      state.attach(client);
      // Re-attaching identical client is a no-op.
      state.attach(client);

      expect(state.isAttached, isTrue);
      expect(state.client, same(client));
      expect(notifications, 2);

      // detach drops client but preserves restore metadata.
      state.detach();
      expect(state.isAttached, isFalse);
      expect(state.client, isNull);
      expect(state.restorableSessionName, 'work');
      expect(state.restorableWindowIndex, 1);
      expect(notifications, 3);

      // detach again is a no-op.
      state.detach();
      expect(notifications, 3);

      // clear wipes restore metadata and notifies once.
      state.clear();
      expect(state.restorableSessionName, isNull);
      expect(state.restorableWindowIndex, isNull);
      expect(notifications, 4);

      // clear on already empty state does not notify.
      state.clear();
      expect(notifications, 4);
    });

    test('clean exit without handler clears state; unclean exit drops client but keeps restore state', () async {
      final state1 = TerminalTmuxState();
      final shell1 = _FakeShellSession();
      final client1 = TmuxControlClient(shell1);
      state1.saveState(sessionName: 'clean-sess', windowIndex: 0);
      state1.attach(client1);

      shell1.emit('\x1bP1000p%exit\n');
      await Future<void>.delayed(Duration.zero);

      expect(state1.isAttached, isFalse);
      expect(state1.restorableSessionName, isNull);
      state1.dispose();

      final state2 = TerminalTmuxState();
      final shell2 = _FakeShellSession();
      final client2 = TmuxControlClient(shell2);
      state2.saveState(sessionName: 'drop-sess', windowIndex: 3);
      state2.attach(client2);

      shell2.closeStdout();
      await Future<void>.delayed(Duration.zero);

      expect(state2.isAttached, isFalse);
      expect(state2.restorableSessionName, 'drop-sess');
      expect(state2.restorableWindowIndex, 3);
      state2.dispose();
    });

    test('onClientClosed handler is invoked and unclean exit still drops client', () async {
      final state = TerminalTmuxState();
      final shell = _FakeShellSession();
      final client = TmuxControlClient(shell);
      TmuxControlClient? closedClient;
      bool? wasClean;

      state.onClientClosed = (c, clean) {
        closedClient = c;
        wasClean = clean;
      };
      state.attach(client);

      shell.closeStdout();
      await Future<void>.delayed(Duration.zero);

      expect(closedClient, same(client));
      expect(wasClean, isFalse);
      expect(state.isAttached, isFalse);
      state.dispose();
    });

    test('disposeClient is idempotent and prevents further mutations', () async {
      final state = TerminalTmuxState();
      final shell = _FakeShellSession();
      final client = TmuxControlClient(shell);
      state.attach(client);

      final f1 = state.disposeClient();
      final f2 = state.disposeClient();
      expect(identical(f1, f2), isTrue);
      await f1;

      expect(state.isAttached, isFalse);
      // Post-dispose calls are safe no-ops.
      state.saveState(sessionName: 'ignored', windowIndex: 9);
      expect(state.currentSessionName, isNull);
    });
  });
}
