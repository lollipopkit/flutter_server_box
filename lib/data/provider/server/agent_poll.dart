import 'dart:async';

import 'package:flutter/widgets.dart';

/// Whether the app is in the foreground (or has no lifecycle state yet) and
/// periodic polls should run.
bool isAppForeground() {
  final lifecycle = WidgetsBinding.instance.lifecycleState;
  return lifecycle == null || lifecycle == AppLifecycleState.resumed;
}

/// One server's periodic poll while a provider is alive: one read at a time,
/// none while the app is in the background, and an answer for a disposed
/// provider dropped.
///
/// The provider makes one in `build`, hands [dispose] to `ref.onDispose`,
/// and writes its state in [read] only while the `current` it is given
/// answers true.
final class AgentPoll {
  AgentPoll({
    required Duration every,
    required this._read,
  }) {
    // After `build` has returned its state: [read] may write it at once.
    scheduleMicrotask(() => unawaited(refresh()));
    _timer = Timer.periodic(every, (_) {
      // Polled for what is on screen; a resumed app is read again by then.
      if (!isAppForeground()) return;
      // A tick with a read in flight has nothing to add to it.
      if (_reading == null) unawaited(refresh());
    });
  }

  final Future<void> Function(bool Function() current) _read;
  late final Timer _timer;
  Future<void>? _reading;
  Future<void>? _again;
  var _disposed = false;

  /// Reads now. With a read in flight — sent before whatever this is asked
  /// after (a change, a pull to refresh) — one more follows it, shared by
  /// everyone who asks meanwhile; never two at once.
  Future<void> refresh() {
    if (_disposed) return Future.value();
    final reading = _reading;
    if (reading == null) {
      return _reading = _read(() => !_disposed).whenComplete(() => _reading = null);
    }
    // After it however it ended: its failure is its own caller's.
    return _again ??= reading.then<void>((_) {}, onError: (_) {}).then((_) {
      _again = null;
      return refresh();
    });
  }

  void dispose() {
    _disposed = true;
    _timer.cancel();
  }
}
