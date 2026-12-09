import 'dart:io';

import 'package:flutter/foundation.dart' show kDebugMode, visibleForTesting;

/// One connection `MonitorHttpClient` opens to [uri]'s host and port, through
/// [tailscaleAccountId] when set.
final class MonitorDialAttempt {
  const MonitorDialAttempt({required this.uri, this.tailscaleAccountId});

  final Uri uri;
  final String? tailscaleAccountId;
}

/// Stands in for the network under `MonitorHttpClient`, for a test that
/// records the order it dials in (`test/fixtures/route/`). Null outside such a
/// test.
///
/// TODO: remove with `MonitorHttpClient`'s fallback address once the route
/// layer (#2107) replaces it.
abstract interface class MonitorDialHooks {
  static MonitorDialHooks? _current;

  /// Debug builds only: a connection from here skips the certificate check.
  static MonitorDialHooks? get current => kDebugMode ? _current : null;

  @visibleForTesting
  static set current(MonitorDialHooks? hooks) => _current = hooks;

  /// A connection, or a throw the network would make.
  Future<Socket> connect(MonitorDialAttempt attempt);
}
