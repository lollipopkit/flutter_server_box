import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/utils/late_value.dart';

void main() {
  test('a value in time is the answer, and nothing is disposed', () async {
    final disposed = <int>[];
    final v = await Future.value(1).timeoutDisposing(
      const Duration(seconds: 1),
      dispose: disposed.add,
      onTimeout: () => throw TimeoutException('t'),
    );
    expect(v, 1);
    expect(disposed, isEmpty);
  });

  test('a value after the timeout is disposed', () {
    fakeAsync((async) {
      final source = Completer<int>();
      final disposed = <int>[];
      Object? error;
      source.future
          .timeoutDisposing(
            const Duration(seconds: 1),
            dispose: disposed.add,
            onTimeout: () => throw TimeoutException('t'),
          )
          .catchError((Object e) {
            error = e;
            return 0;
          });
      async.elapse(const Duration(seconds: 2));
      expect(error, isA<TimeoutException>());
      source.complete(7);
      async.flushMicrotasks();
      expect(disposed, [7]);
    });
  });

  test('an error after the timeout goes nowhere', () {
    fakeAsync((async) {
      final uncaught = <Object>[];
      runZonedGuarded(() {
        // In the zone: an error does not cross into another error zone.
        final source = Completer<int>();
        source.future
            .timeoutDisposing(
              const Duration(seconds: 1),
              dispose: (_) {},
              onTimeout: () => throw TimeoutException('t'),
            )
            .catchError((Object _) => 0);
        async.elapse(const Duration(seconds: 2));
        source.completeError(StateError('late'));
        async.flushMicrotasks();
      }, (e, _) => uncaught.add(e));
      expect(uncaught, isEmpty);
    });
  });

  test('a synchronous or async error in dispose does not escape', () {
    fakeAsync((async) {
      final uncaught = <Object>[];
      runZonedGuarded(() {
        final syncSource = Completer<int>();
        syncSource.future
            .timeoutDisposing(
              const Duration(seconds: 1),
              dispose: (_) => throw StateError('sync dispose failed'),
              onTimeout: () => throw TimeoutException('t'),
            )
            .catchError((Object _) => 0);

        final asyncSource = Completer<int>();
        asyncSource.future
            .timeoutDisposing(
              const Duration(seconds: 1),
              dispose: (_) => Future<void>.error(StateError('async dispose failed')),
              onTimeout: () => throw TimeoutException('t'),
            )
            .catchError((Object _) => 0);

        async.elapse(const Duration(seconds: 2));
        syncSource.complete(1);
        asyncSource.complete(2);
        async.flushMicrotasks();
      }, (e, _) => uncaught.add(e));
      expect(uncaught, isEmpty);
    });
  });
}
