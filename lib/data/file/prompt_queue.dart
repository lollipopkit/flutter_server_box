import 'dart:async';

import 'package:server_box/core/route/dial_cancel.dart';

/// Runs questions one at a time, in the order they were asked.
///
/// For the dialogs a transfer or route dial raises. A server-to-server
/// transfer connects to two machines from one worker, and several dials or
/// transfers can be running at once — so without this the dialogs stack, and
/// what is on top is not what the text underneath is describing.
///
/// That is worse than untidy for a host key. The question is "does this
/// fingerprint belong to that host", and stacking makes the user answer it
/// about the wrong one — accepting a key they never saw, for a machine they
/// were not asked about, at the exact moment the app is trying to tell them
/// something changed.
class PromptQueue {
  /// The one every transfer and route dial shares, because the screen is shared too.
  static final shared = PromptQueue();

  /// What the next question waits for.
  Future<void> _tail = Future.value();

  /// Runs [ask] once everything asked before it has been answered.
  ///
  /// When [cancel] is provided and cancelled while waiting in the queue,
  /// [ask] is skipped without ever being shown and the returned future
  /// completes with [DialCancelledException] immediately (#2107).
  Future<T> add<T>(Future<T> Function() ask, {DialCancel? cancel}) {
    if (cancel != null && cancel.isCancelled) {
      return Future<T>.error(const DialCancelledException());
    }
    if (cancel == null) {
      final result = _tail.then((_) => ask());
      // Chained on the result and off its error: one question that was refused,
      // or that threw, must not leave every later one waiting for ever.
      _tail = result.then((_) {}, onError: (Object _) {});
      return result;
    }

    final completer = Completer<T>();
    final disposeCancel = cancel.listen(() {
      if (!completer.isCompleted) {
        completer.completeError(const DialCancelledException());
      }
    });

    final queued = _tail.then<void>((_) async {
      if (cancel.isCancelled || completer.isCompleted) return;
      try {
        final value = await ask();
        if (!completer.isCompleted) {
          completer.complete(value);
        }
      } catch (e, s) {
        if (!completer.isCompleted) {
          completer.completeError(e, s);
        }
      } finally {
        disposeCancel();
      }
    });

    _tail = queued.then((_) {}, onError: (Object _) {});
    return completer.future;
  }
}
