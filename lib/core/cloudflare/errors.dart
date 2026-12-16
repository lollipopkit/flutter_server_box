import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/src/rust/api/cloudflare.dart';

/// Typed classification of Cloudflare Access tunnel/login failures (#2130).
///
/// Always matched exhaustively by enum variant — never by parsing strings.
enum CloudflareAccessErrType {
  /// Access redirected to login: no cached token, or token expired/revoked.
  loginRequired,

  /// Access refused credentials (HTTP 401/403).
  denied,

  /// WebSocket upgrade returned an unexpected HTTP status.
  upgradeFailed,

  /// Browser sign-in timed out before completion.
  loginTimeout,

  /// User cancelled browser sign-in.
  loginCancelled,

  /// Signed Access application metadata failed verification.
  metadataInvalid,

  /// The host asks for a sign-in but publishes no Access application.
  noAccessApp,

  /// Hostname or URL is invalid or not HTTPS.
  invalidHost,

  /// A service token is half filled in, or a credential holds characters an
  /// HTTP header cannot carry; nothing was sent.
  invalidCredential,

  /// Network, TLS, HTTP, transfer, or WebSocket transport failure.
  transport,

  /// A token was obtained but this device could not keep it.
  notSaved,

  /// Tunnel stream is closed.
  closed,
}

/// Typed exception raised by `CloudflareAccessManager` / `CloudflareNodeDialer`.
///
/// [message] is localized from [type]; [detail] carries the untranslated
/// diagnostic for logs.
final class CloudflareAccessErr implements Exception {
  const CloudflareAccessErr({
    required this.type,
    this.detail = '',
    this.host,
    this.status,
    this.cause,
    this.tokenRevision,
  });

  final CloudflareAccessErrType type;
  final String detail;
  final String? host;
  final int? status;
  final Object? cause;

  /// The token store's revision when a sign-in was found missing.
  final int? tokenRevision;

  /// The `loginRequired` error behind [error], through `SSHErr` causes.
  static CloudflareAccessErr? loginRequiredIn(Object? error) => switch (error) {
    CloudflareAccessErr(type: CloudflareAccessErrType.loginRequired) => error,
    SSHErr(:final cause) => loginRequiredIn(cause),
    _ => null,
  };

  String get message => switch (type) {
    CloudflareAccessErrType.loginRequired => l10n.cloudflareSignInRequired,
    CloudflareAccessErrType.denied => l10n.cloudflareAccessDenied,
    CloudflareAccessErrType.loginTimeout => l10n.cloudflareLoginTimeout,
    CloudflareAccessErrType.loginCancelled => libL10n.cancelled,
    CloudflareAccessErrType.metadataInvalid => l10n.cloudflareMetadataInvalid,
    CloudflareAccessErrType.noAccessApp => l10n.cloudflareNoPolicy,
    CloudflareAccessErrType.invalidHost => l10n.cloudflareInvalidHost,
    CloudflareAccessErrType.invalidCredential =>
      l10n.cloudflareInvalidCredential,
    CloudflareAccessErrType.upgradeFailed ||
    CloudflareAccessErrType.transport ||
    CloudflareAccessErrType.closed => l10n.cloudflareTunnelFailed,
    CloudflareAccessErrType.notSaved => libL10n.fail,
  };

  /// [message] with [detail], for an error shown where it can be acted on.
  String get messageWithDetail =>
      detail.isEmpty ? message : '$message ($detail)';

  bool get isAuthDenial => type == CloudflareAccessErrType.denied;

  bool get isConfiguration => switch (type) {
    CloudflareAccessErrType.invalidHost ||
    CloudflareAccessErrType.invalidCredential ||
    CloudflareAccessErrType.metadataInvalid ||
    CloudflareAccessErrType.noAccessApp => true,
    _ => false,
  };

  bool get isUserDecision => type == CloudflareAccessErrType.loginCancelled;

  bool get isRetryable => switch (type) {
    CloudflareAccessErrType.transport ||
    CloudflareAccessErrType.upgradeFailed ||
    CloudflareAccessErrType.loginTimeout ||
    CloudflareAccessErrType.notSaved ||
    CloudflareAccessErrType.closed => true,
    CloudflareAccessErrType.loginRequired ||
    CloudflareAccessErrType.denied ||
    CloudflareAccessErrType.loginCancelled ||
    CloudflareAccessErrType.metadataInvalid ||
    CloudflareAccessErrType.noAccessApp ||
    CloudflareAccessErrType.invalidHost ||
    CloudflareAccessErrType.invalidCredential => false,
  };

  factory CloudflareAccessErr.fromBridge(
    CloudflareBridgeError error, {
    String? host,
  }) {
    final (type, detail, status) = switch (error) {
      CloudflareBridgeError_LoginRequired() => (
        CloudflareAccessErrType.loginRequired,
        '',
        null,
      ),
      CloudflareBridgeError_Denied(:final message) => (
        CloudflareAccessErrType.denied,
        message,
        null,
      ),
      CloudflareBridgeError_InvalidCredential(:final message) => (
        CloudflareAccessErrType.invalidCredential,
        message,
        null,
      ),
      CloudflareBridgeError_Upgrade(:final status, :final message) => (
        CloudflareAccessErrType.upgradeFailed,
        message,
        status,
      ),
      CloudflareBridgeError_LoginTimeout() => (
        CloudflareAccessErrType.loginTimeout,
        '',
        null,
      ),
      CloudflareBridgeError_Transfer(:final status, :final message) => (
        CloudflareAccessErrType.transport,
        message,
        status,
      ),
      CloudflareBridgeError_LoginResponse(:final message) => (
        CloudflareAccessErrType.transport,
        message,
        null,
      ),
      CloudflareBridgeError_Metadata(:final message) => (
        CloudflareAccessErrType.metadataInvalid,
        message,
        null,
      ),
      CloudflareBridgeError_InvalidUrl(:final message) => (
        CloudflareAccessErrType.invalidHost,
        message,
        null,
      ),
      CloudflareBridgeError_Transport(:final message) => (
        CloudflareAccessErrType.transport,
        message,
        null,
      ),
      CloudflareBridgeError_Cancelled() => (
        CloudflareAccessErrType.loginCancelled,
        '',
        null,
      ),
      CloudflareBridgeError_Closed() => (
        CloudflareAccessErrType.closed,
        '',
        null,
      ),
    };
    return CloudflareAccessErr(
      type: type,
      detail: detail,
      host: host,
      status: status,
      cause: error,
    );
  }

  @override
  String toString() => detail.isEmpty
      ? 'CloudflareAccessErr(${type.name})'
      : 'CloudflareAccessErr(${type.name}): $detail';
}
