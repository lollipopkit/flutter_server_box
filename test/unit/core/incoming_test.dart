import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/incoming.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('discardIncomingAfter', () {
    test('completes immediately when ends is null', () async {
      await expectLater(
        discardIncomingAfter(['/tmp/a', '/tmp/b'], null),
        completes,
      );
    });

    test('completes immediately when ends is empty', () async {
      await expectLater(
        discardIncomingAfter(['/tmp/a'], const []),
        completes,
      );
    });

    test('waits for all futures in ends before completing', () async {
      final first = Completer<bool>();
      final second = Completer<bool>();
      var done = false;

      final future = discardIncomingAfter(
        ['/tmp/a', '/tmp/b'],
        [first.future, second.future],
      ).then((_) => done = true);

      await pumpEventQueue();
      expect(done, isFalse);

      first.complete(true);
      await pumpEventQueue();
      expect(done, isFalse);

      second.complete(false);
      await future;
      expect(done, isTrue);
    });

    test('propagates error if any future in ends fails', () async {
      final failing = Completer<bool>();
      final ok = Completer<bool>()..complete(true);

      final future = discardIncomingAfter(
        ['/tmp/a'],
        [ok.future, failing.future],
      );

      failing.completeError(StateError('transfer aborted'));
      await expectLater(future, throwsStateError);
    });
  });
}
