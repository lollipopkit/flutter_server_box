import 'dart:async';

/// Thrown when an in-flight route dial, hop acquisition, or queued prompt is
/// cancelled (e.g. a sibling candidate won a race or the caller aborted).
final class DialCancelledException implements Exception {
  const DialCancelledException([this.reason = 'Dial cancelled']);

  final String reason;

  @override
  String toString() => 'DialCancelledException: $reason';
}

/// Cooperative cancellation token threaded through every [NodeDialer.open],
/// hop acquisition, prompt queue entry, and race branch (#2107).
///
/// Cancelling a token synchronously invokes registered listeners (aborts
/// sockets, removes queued prompts, releases leases) and completes [onCancel].
/// Creating a [child] lets a race cancel losing candidates independently while
/// propagating caller cancellation to every branch.
final class DialCancel {
  DialCancel();

  /// Creates a child token that cancels automatically when [parent] cancels,
  /// without cancelling [parent] when the child is cancelled.
  factory DialCancel.child(DialCancel? parent) {
    final token = DialCancel();
    if (parent != null) {
      if (parent.isCancelled) {
        token.cancel();
      } else {
        final dispose = parent.listen(token.cancel);
        // Clean up the parent listener once the child is cancelled or closed.
        token._parentDispose = dispose;
      }
    }
    return token;
  }

  final _completer = Completer<void>();
  final Set<void Function()> _listeners = {};
  void Function()? _parentDispose;
  var _cancelled = false;

  bool get isCancelled => _cancelled;

  Future<void> get onCancel => _completer.future;

  /// Throws [DialCancelledException] immediately if already cancelled.
  void throwIfCancelled() {
    if (_cancelled) throw const DialCancelledException();
  }

  /// Registers [callback] to run on cancellation (or immediately if already
  /// cancelled). Returns a disposer that removes [callback] once the operation
  /// completes normally.
  void Function() listen(void Function() callback) {
    if (_cancelled) {
      callback();
      return () {};
    }
    _listeners.add(callback);
    return () => _listeners.remove(callback);
  }

  /// Detaches this child token from its parent once the operation has finished
  /// normally (so finished children do not accumulate on long-lived parents).
  void detach() {
    final dispose = _parentDispose;
    _parentDispose = null;
    dispose?.call();
  }

  /// Cancels this token idempotently and notifies every listener.
  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    detach();
    if (!_completer.isCompleted) {
      _completer.complete();
    }
    final snapshot = List<void Function()>.of(_listeners);
    _listeners.clear();
    for (final cb in snapshot) {
      try {
        cb();
      } catch (_) {}
    }
  }
}
