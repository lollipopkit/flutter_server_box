/// Structured error categories returned by the userspace Tailscale runtime.
///
/// Mirrors the integer status codes in `native/tailscale/bridge.go` so Dart
/// never classifies Tailscale failures by matching error text.
enum TailscaleErrType {
  invalidHandle,
  invalidArg,
  alreadyStarted,
  notStarted,
  authRequired,
  authFailed,
  timeout,
  dialFailed,
  eof,
  io,
  internal,
  accountNotFound,
  unavailable,
}

/// Typed exception raised by userspace Tailscale operations.
final class TailscaleErr implements Exception {
  const TailscaleErr({
    required this.type,
    required this.message,
    this.authUrl,
    this.cause,
  });

  final TailscaleErrType type;
  final String message;

  /// Interactive sign-in URL when [type] is [TailscaleErrType.authRequired]
  /// and the control server has already provided one.
  final String? authUrl;

  final Object? cause;

  /// Maps a C-ABI return code from `native/tailscale/bridge.go` to a
  /// [TailscaleErrType].
  static TailscaleErrType typeFromCode(int code) => switch (code) {
    -1 => TailscaleErrType.invalidHandle,
    -2 => TailscaleErrType.invalidArg,
    -3 => TailscaleErrType.alreadyStarted,
    -4 => TailscaleErrType.notStarted,
    -5 => TailscaleErrType.authRequired,
    -6 => TailscaleErrType.authFailed,
    -7 => TailscaleErrType.timeout,
    -8 => TailscaleErrType.dialFailed,
    -9 => TailscaleErrType.eof,
    -10 => TailscaleErrType.io,
    -11 => TailscaleErrType.internal,
    _ => TailscaleErrType.internal,
  };

  /// Fallback human-readable message when no lower-level error text exists.
  static String defaultMessage(TailscaleErrType type) => switch (type) {
    TailscaleErrType.invalidHandle =>
      'Tailscale node handle is invalid or closed.',
    TailscaleErrType.invalidArg => 'Invalid Tailscale configuration argument.',
    TailscaleErrType.alreadyStarted => 'Tailscale node is already running.',
    TailscaleErrType.notStarted => 'Tailscale node has not been started.',
    TailscaleErrType.authRequired =>
      'Tailscale sign-in or re-authentication required.',
    TailscaleErrType.authFailed => 'Tailscale authentication failed.',
    TailscaleErrType.timeout => 'Tailscale operation timed out.',
    TailscaleErrType.dialFailed => 'Failed to reach target over Tailscale.',
    TailscaleErrType.eof => 'Tailscale connection closed by peer.',
    TailscaleErrType.io => 'Tailscale connection I/O error.',
    TailscaleErrType.internal => 'Unexpected Tailscale runtime error.',
    TailscaleErrType.accountNotFound =>
      'Referenced Tailscale account was not found.',
    TailscaleErrType.unavailable =>
      'Userspace Tailscale runtime is unavailable on this build.',
  };

  /// Whether this failure represents an authentication or authorization stop
  /// that must not trigger `alterUrl` retries or jump-server failover.
  bool get isAuthDenial =>
      type == TailscaleErrType.authRequired ||
      type == TailscaleErrType.authFailed;

  /// Whether retrying another route or candidate is appropriate.
  bool get isRetryable =>
      type == TailscaleErrType.timeout ||
      type == TailscaleErrType.dialFailed ||
      type == TailscaleErrType.io;

  @override
  String toString() => 'TailscaleErr(${type.name}): $message';
}
