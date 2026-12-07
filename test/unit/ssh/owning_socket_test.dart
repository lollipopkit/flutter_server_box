import 'dart:async';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/ssh/owning_socket.dart';

final class _FakeSSHSocket implements SSHSocket {
  _FakeSSHSocket({this.throwOnClose = false, this.throwOnDestroy = false});

  final bool throwOnClose;
  final bool throwOnDestroy;

  final StreamController<Uint8List> _in = StreamController<Uint8List>.broadcast();
  final StreamController<List<int>> _out = StreamController<List<int>>.broadcast();
  final Completer<void> _done = Completer<void>();

  int closeCalls = 0;
  int destroyCalls = 0;
  int flushCalls = 0;

  @override
  late final Stream<Uint8List> stream = _in.stream;

  @override
  late final StreamSink<List<int>> sink = _out.sink;

  @override
  Future<void> get done => _done.future;

  @override
  Future<void> close() async {
    closeCalls++;
    if (throwOnClose) throw StateError('close failed');
    await _in.close();
    await _out.close();
    if (!_done.isCompleted) _done.complete();
  }

  @override
  void destroy() {
    destroyCalls++;
    if (throwOnDestroy) throw StateError('destroy failed');
    if (!_done.isCompleted) _done.complete();
  }

  @override
  Future<void> flush() async {
    flushCalls++;
  }

  @override
  String toString() => 'FakeSSHSocket';
}

void main() {
  group('OwningSocket', () {
    test('delegates stream, sink, done, flush, and toString to inner socket', () async {
      final inner = _FakeSSHSocket();
      var releases = 0;
      final socket = OwningSocket(inner, () => releases++);

      expect(identical(socket.stream, inner.stream), isTrue);
      expect(identical(socket.sink, inner.sink), isTrue);
      expect(identical(socket.done, inner.done), isTrue);
      expect(socket.toString(), 'OwningSocket(FakeSSHSocket)');

      await socket.flush();
      expect(inner.flushCalls, 1);
      expect(releases, 0);

      await socket.close();
      expect(releases, 1);
    });

    test('close delegates to inner.close and invokes release once', () async {
      final inner = _FakeSSHSocket();
      var releases = 0;
      final socket = OwningSocket(inner, () => releases++);

      await socket.close();
      expect(inner.closeCalls, 1);
      expect(releases, 1);

      await socket.close();
      expect(inner.closeCalls, 2);
      expect(releases, 1);
    });

    test('destroy delegates to inner.destroy and invokes release once', () {
      final inner = _FakeSSHSocket();
      var releases = 0;
      final socket = OwningSocket(inner, () => releases++);

      socket.destroy();
      expect(inner.destroyCalls, 1);
      expect(releases, 1);

      socket.destroy();
      expect(inner.destroyCalls, 2);
      expect(releases, 1);
    });

    test('close followed by destroy releases only once', () async {
      final inner = _FakeSSHSocket();
      var releases = 0;
      final socket = OwningSocket(inner, () => releases++);

      await socket.close();
      socket.destroy();
      expect(releases, 1);
    });

    test('destroy followed by close releases only once', () async {
      final inner = _FakeSSHSocket();
      var releases = 0;
      final socket = OwningSocket(inner, () => releases++);

      socket.destroy();
      await socket.close();
      expect(releases, 1);
    });

    test('still releases when inner.close throws', () async {
      final inner = _FakeSSHSocket(throwOnClose: true);
      var releases = 0;
      final socket = OwningSocket(inner, () => releases++);

      await expectLater(socket.close(), throwsStateError);
      expect(releases, 1);
    });

    test('still releases when inner.destroy throws', () {
      final inner = _FakeSSHSocket(throwOnDestroy: true);
      var releases = 0;
      final socket = OwningSocket(inner, () => releases++);

      expect(socket.destroy, throwsStateError);
      expect(releases, 1);
    });
  });
}
