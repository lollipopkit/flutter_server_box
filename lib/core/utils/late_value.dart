import 'dart:async';

extension LateValueX<T> on Future<T> {
  /// [Future.timeout], with [dispose] for a value that arrives after it.
  ///
  /// A plain `timeout` drops a late value on the floor: a socket, a channel or
  /// a session that opened just past the limit stays open with no owner.
  Future<T> timeoutDisposing(
    Duration limit, {
    required FutureOr<void> Function(T value) dispose,
    required Never Function() onTimeout,
  }) {
    final completer = Completer<T>();
    final timer = Timer(limit, () {
      if (completer.isCompleted) return;
      try {
        onTimeout();
      } catch (e, s) {
        completer.completeError(e, s);
      }
    });
    then<void>(
      (value) {
        timer.cancel();
        if (completer.isCompleted) {
          unawaited(
            Future<void>.sync(() => dispose(value)).catchError((Object _) {}),
          );
        } else {
          completer.complete(value);
        }
      },
      onError: (Object e, StackTrace s) {
        timer.cancel();
        if (!completer.isCompleted) completer.completeError(e, s);
      },
    );
    return completer.future;
  }
}
