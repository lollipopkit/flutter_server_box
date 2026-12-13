import 'dart:io';

import 'package:flutter/foundation.dart' show kDebugMode, visibleForTesting;

/// One connection `MonitorHttpClient` opens straight to [uri]'s host and port
/// (a `MonitorNode` without `via`; one through hops is the route layer's,
/// `SshDialHooks`).
final class MonitorDialAttempt {
  const MonitorDialAttempt({required this.uri});

  final Uri uri;
}

/// Stands in for the network under `MonitorHttpClient`, for a test that
/// records the order it dials in (`test/fixtures/route/`). Null outside such a
/// test.
abstract interface class MonitorDialHooks {
  static MonitorDialHooks? _current;

  /// Debug builds only. Every connection under it is plain HTTP, one through
  /// hops included: no certificate is checked.
  static MonitorDialHooks? get current => kDebugMode ? _current : null;

  @visibleForTesting
  static set current(MonitorDialHooks? hooks) => _current = hooks;

  /// A connection, or a throw the network would make.
  Future<Socket> connect(MonitorDialAttempt attempt);
}
