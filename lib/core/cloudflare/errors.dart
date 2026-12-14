import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/src/rust/api/cloudflare.dart';

/// Typed classification of Cloudflare Access tunnel/login failures (#2130).
///
/// Always matched exhaustively by enum variant — never by parsing strings.
enum CloudflareAccessErrType {
  /// Access redirected to login: no cached token, or token expired/revoked.
  loginRequired,

  /// Access refused credentials (HTTP 401/403 or invalid service token).
  denied,

  /// WebSocket upgrade returned an unexpected HTTP status.
  upgradeFailed,

  /// Browser sign-in timed out before completion.
  loginTimeout,

  /// User cancelled browser sign-in.
  loginCancelled,

  /// Signed Access application metadata failed verification.
  metadataInvalid,

  /// Hostname or URL is invalid or not HTTPS.
  invalidHost,

  /// Network, TLS, HTTP, transfer, or WebSocket transport failure.
  transport,

  /// Tunnel stream is closed.
  closed,
}

/// Typed exception raised by `CloudflareAccessManager` / `CloudflareNodeDialer`.
final class CloudflareAccessErr implements Exception {
  const CloudflareAccessErr({
    required this.type,
    required this.message,
    this.host,
    this.status,
    this.cause,
  });

  final CloudflareAccessErrType type;
  final String message;
  final String? host;
  final int? status;
  final Object? cause;

  bool get isAuthDenial => type == CloudflareAccessErrType.denied;

  bool get isConfiguration =>
      type == CloudflareAccessErrType.invalidHost ||
      type == CloudflareAccessErrType.metadataInvalid;

  bool get isUserDecision => type == CloudflareAccessErrType.loginCancelled;

  bool get isRetryable => switch (type) {
    CloudflareAccessErrType.transport ||
    CloudflareAccessErrType.upgradeFailed ||
    CloudflareAccessErrType.loginTimeout ||
    CloudflareAccessErrType.closed => true,
    CloudflareAccessErrType.loginRequired ||
    CloudflareAccessErrType.denied ||
    CloudflareAccessErrType.loginCancelled ||
    CloudflareAccessErrType.metadataInvalid ||
    CloudflareAccessErrType.invalidHost => false,
  };

  factory CloudflareAccessErr.fromBridge(
    CloudflareBridgeError error, {
    String? host,
  }) => switch (error) {
    CloudflareBridgeError_LoginRequired() => CloudflareAccessErr(
      type: CloudflareAccessErrType.loginRequired,
      message: l10n.cloudflareSignInRequired,
      host: host,
      cause: error,
    ),
    CloudflareBridgeError_Denied(:final message) => CloudflareAccessErr(
      type: CloudflareAccessErrType.denied,
      message: message.isEmpty ? l10n.cloudflareAccessDenied : message,
      host: host,
      cause: error,
    ),
    CloudflareBridgeError_Upgrade(:final status, :final message) =>
      CloudflareAccessErr(
        type: CloudflareAccessErrType.upgradeFailed,
        message: message,
        host: host,
        status: status,
        cause: error,
      ),
    CloudflareBridgeError_LoginTimeout() => CloudflareAccessErr(
      type: CloudflareAccessErrType.loginTimeout,
      message: 'Cloudflare Access login timed out',
      host: host,
      cause: error,
    ),
    CloudflareBridgeError_Transfer(:final status, :final message) =>
      CloudflareAccessErr(
        type: CloudflareAccessErrType.transport,
        message: message,
        host: host,
        status: status,
        cause: error,
      ),
    CloudflareBridgeError_LoginResponse(:final message) => CloudflareAccessErr(
      type: CloudflareAccessErrType.transport,
      message: message,
      host: host,
      cause: error,
    ),
    CloudflareBridgeError_Metadata(:final message) => CloudflareAccessErr(
      type: CloudflareAccessErrType.metadataInvalid,
      message: message,
      host: host,
      cause: error,
    ),
    CloudflareBridgeError_InvalidUrl(:final message) => CloudflareAccessErr(
      type: CloudflareAccessErrType.invalidHost,
      message: message,
      host: host,
      cause: error,
    ),
    CloudflareBridgeError_Transport(:final message) => CloudflareAccessErr(
      type: CloudflareAccessErrType.transport,
      message: message,
      host: host,
      cause: error,
    ),
    CloudflareBridgeError_Cancelled() => CloudflareAccessErr(
      type: CloudflareAccessErrType.loginCancelled,
      message: 'Cloudflare Access sign-in cancelled',
      host: host,
      cause: error,
    ),
    CloudflareBridgeError_Closed() => CloudflareAccessErr(
      type: CloudflareAccessErrType.closed,
      message: 'Cloudflare tunnel closed',
      host: host,
      cause: error,
    ),
  };

  @override
  String toString() => 'CloudflareAccessErr(${type.name}): $message';
}
