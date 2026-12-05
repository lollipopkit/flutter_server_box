import 'package:dartssh2/dartssh2.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/terminal/shell_backend.dart';

void main() {
  test('resizing a session whose transport closed does not throw', () {
    // The terminal resizes from its layout, and a throw there left xterm's
    // buffers at the old size (SERVERBOX-M). A window-change is advisory; the
    // session reports its end through `done`.
    final session = SshShellSession(_ClosedSession());

    expect(() => session.resizeTerminal(80, 24), returnsNormally);
  });

  test('any other failure still reaches the caller', () {
    final session = SshShellSession(_ClosedSession());

    expect(() => session.resizeTerminal(-1, 24), throwsArgumentError);
  });

  test('writing or closing a closed session does not throw', () {
    final session = SshShellSession(_ClosedSession());

    expect(() => session.write([0x61]), returnsNormally);
    expect(() => session.close(), returnsNormally);
    // Repeated writes/resizes after close are ignored without touching session.
    expect(() => session.write([0x62]), returnsNormally);
    expect(() => session.resizeTerminal(-1, 24), returnsNormally);
  });
}

final class _ClosedSession implements SSHSession {
  @override
  void write(data) {
    throw StateError('Cannot add event after closing');
  }

  @override
  void close() {
    throw SSHStateError('Transport is closed');
  }

  @override
  void resizeTerminal(
    int width,
    int height, [
    int pixelWidth = 0,
    int pixelHeight = 0,
  ]) {
    if (width < 0) throw ArgumentError.value(width, 'width');
    throw SSHStateError('Transport is closed');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
