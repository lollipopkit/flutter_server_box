import 'package:dartssh2/dartssh2.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/core/ssh/noninteractive.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/server/connect_credential.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/store/server.dart' show ServerChangedConcurrently;

/// Thrown when the user explicitly dismisses an interactive SSH authentication
/// prompt (e.g. keyboard-interactive / 2FA), preventing silent failover to
/// another transport.
final class SshAuthCancelled implements Exception {
  const SshAuthCancelled();

  @override
  String toString() => 'SSH authentication cancelled';
}

/// Whether [error] is the person dismissing an SSH prompt just now — the
/// keyboard-interactive one, or a key's passphrase (`PrivateKeyUnlock`).
bool isSshAuthCancelled(Object error) => switch (error) {
  SshAuthCancelled() => true,
  SSHErr(:final cause?) => isSshAuthCancelled(cause),
  SSHAuthAbortError(:final reason?) => isSshAuthCancelled(reason),
  _ => false,
};

/// Whether [error] represents a security/verification rejection, explicit
/// cancellation, interaction gate, or superseded server change that must not
/// trigger silent failover to another transport.
///
/// Both `SSHHostkeyError` (including `SSHHostkeyMismatch` / `SSHHostkeyRejected`)
/// and Monitor's `certChanged` / `certUnconfirmed` block legacy single-address
/// transport failover symmetrically. Inside `RouteDialer`, `classifyDialFailure`
/// tells them apart: `SSHHostkeyMismatch` and `certChanged` are
/// `verificationMismatch` (the candidate is excluded), `SSHHostkeyRejected` is
/// `userDecision` (dialing stops), `certUnconfirmed` is `firstContact`.
bool isTransportFailoverBlocked(Object error) => switch (error) {
  ServerChangedConcurrently() => true,
  SSHHostkeyError() => true,
  SshInteractionRequired() => true,
  SshAuthCancelled() => true,
  SSHAuthAbortError(:final reason) =>
    reason != null && isTransportFailoverBlocked(reason),
  SSHSocketError(:final error) => isTransportFailoverBlocked(error),
  SSHErr(:final type, :final cause) =>
    type == SSHErrType.passwordChangeRequired ||
        (cause != null && isTransportFailoverBlocked(cause)),
  MonitorHttpErr(:final type) => switch (type) {
    MonitorHttpErrType.certChanged ||
    MonitorHttpErrType.certUnconfirmed ||
    MonitorHttpErrType.cancelled => true,
    _ => false,
  },
  _ => false,
};

/// Whether an SFTP error indicates a broken transport/session (rather than a
/// path-level refusal such as `noSuchFile` or `permissionDenied`).
bool isSftpTransportFailure(Object error) => switch (error) {
  SftpStatusError(:final code) =>
    code == SftpStatusCode.noConnection ||
        code == SftpStatusCode.connectionLost,
  SftpAbortError() => true,
  SftpExtensionError() => false,
  SftpError() => true,
  _ => false,
};

/// Result of [tryTransports]: the value returned, the credential that
/// succeeded, and whether an earlier candidate failed before it succeeded.
typedef TransportAttemptResult<T> = ({
  ServerConnectCredential credential,
  T value,
  bool failedOver,
});

/// Attempts [run] over each credential in [candidates] in order, falling back
/// to the next credential when an attempt fails and [shouldFallback] allows it.
///
/// Throws [StateError] if [candidates] is empty. When every candidate fails,
/// rethrows the last error by default, or the first error when
/// [rethrowFirst] is true (useful when the caller wants the primary transport's
/// failure semantics preserved).
Future<TransportAttemptResult<T>> tryTransports<T>(
  List<ServerConnectCredential> candidates, {
  required Future<T> Function(
    ServerConnectCredential credential, {
    required bool hasNext,
  })
  run,
  bool Function(Object error)? shouldFallback,
  void Function(
    ServerConnectCredential failed,
    ServerConnectCredential next,
    Object error,
    StackTrace stack,
  )?
  onFallback,
  void Function(ServerConnectCredential credential, T value)? onSuccess,
  String? logContext,
  bool rethrowFirst = false,
}) async {
  if (candidates.isEmpty) {
    throw StateError('No transport candidates available');
  }

  Object? firstError;
  StackTrace? firstStack;

  for (var i = 0; i < candidates.length; i++) {
    final current = candidates[i];
    final hasNext = i + 1 < candidates.length;
    try {
      final value = await run(current, hasNext: hasNext);
      onSuccess?.call(current, value);
      return (credential: current, value: value, failedOver: i > 0);
    } catch (e, s) {
      firstError ??= e;
      firstStack ??= s;
      final canContinue =
          hasNext &&
          !isTransportFailoverBlocked(e) &&
          (shouldFallback?.call(e) ?? true);
      if (!canContinue) {
        if (rethrowFirst && !isTransportFailoverBlocked(e)) {
          Error.throwWithStackTrace(firstError, firstStack);
        }
        rethrow;
      }
      final next = candidates[i + 1];
      if (onFallback != null) {
        onFallback(current, next, e, s);
      } else if (logContext != null) {
        Loggers.app.info(
          '$logContext over ${current.transport.name} failed, '
          'falling back to ${next.transport.name}',
          e,
          s,
        );
      }
    }
  }

  Error.throwWithStackTrace(firstError!, firstStack!);
}

/// Result of [tryServerTransports]: the value returned, the [ServerTransport]
/// that succeeded, and whether an earlier transport failed before it succeeded.
typedef ServerTransportAttemptResult<T> = ({
  ServerTransport transport,
  T value,
  bool failedOver,
});

/// Route-oriented counterpart to [tryTransports] over [ServerTransport]
/// candidates returned by `SpiRouteQuery.orderedTransportsOf` (#2107 PR 4).
Future<ServerTransportAttemptResult<T>> tryServerTransports<T>(
  List<ServerTransport> candidates, {
  required Future<T> Function(
    ServerTransport transport, {
    required bool hasNext,
  })
  run,
  bool Function(Object error)? shouldFallback,
  void Function(
    ServerTransport failed,
    ServerTransport next,
    Object error,
    StackTrace stack,
  )?
  onFallback,
  void Function(ServerTransport transport, T value)? onSuccess,
  String? logContext,
  bool rethrowFirst = false,
}) async {
  if (candidates.isEmpty) {
    throw StateError('No transport candidates available');
  }

  Object? firstError;
  StackTrace? firstStack;

  for (var i = 0; i < candidates.length; i++) {
    final current = candidates[i];
    final hasNext = i + 1 < candidates.length;
    try {
      final value = await run(current, hasNext: hasNext);
      onSuccess?.call(current, value);
      return (transport: current, value: value, failedOver: i > 0);
    } catch (e, s) {
      firstError ??= e;
      firstStack ??= s;
      final canContinue =
          hasNext &&
          !isTransportFailoverBlocked(e) &&
          (shouldFallback?.call(e) ?? true);
      if (!canContinue) {
        if (rethrowFirst && !isTransportFailoverBlocked(e)) {
          Error.throwWithStackTrace(firstError, firstStack);
        }
        rethrow;
      }
      final next = candidates[i + 1];
      if (onFallback != null) {
        onFallback(current, next, e, s);
      } else if (logContext != null) {
        Loggers.app.info(
          '$logContext over ${current.name} failed, '
          'falling back to ${next.name}',
          e,
          s,
        );
      }
    }
  }

  Error.throwWithStackTrace(firstError!, firstStack!);
}
