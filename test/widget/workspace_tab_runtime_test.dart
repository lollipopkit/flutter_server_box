import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/terminal/shell_backend.dart';
import 'package:server_box/data/terminal/terminal_session.dart';
import 'package:server_box/data/terminal/terminal_source.dart';
import 'package:server_box/view/page/workspace/tab_host.dart';

void main() {
  const source = ServerSource(Spi(id: 'srv-1', name: 'web'));

  testWidgets('a held session with a shell is continued', (tester) async {
    final session = TerminalSession(source: source)..bindForeground(_Shell());
    final runtime = WsTabRuntime(handoff: session);
    addTearDown(runtime.dispose);

    expect(runtime.resumableSession(), same(session));
    await tester.pump();
    expect(session.isClosed, isFalse);
    session.close();
  });

  testWidgets('a held session its open left without a shell is ended', (tester) async {
    final session = TerminalSession(source: source);
    final runtime = WsTabRuntime()..session.value = session;
    addTearDown(runtime.dispose);

    expect(runtime.resumableSession(), isNull);
    tester.binding.scheduleFrame();
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(session.isClosed, isTrue);
  });
}

final class _Shell implements ShellSession {
  final _done = Completer<void>();

  @override
  Stream<Uint8List>? get stdout => const Stream.empty();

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
  }
}
