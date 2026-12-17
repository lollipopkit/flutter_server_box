import 'dart:io';

/// Connects a TCP [Socket] to [host]:[port] and normalizes asynchronous connect
/// [SocketException]s so [SocketException.port] reports the target [port]
/// rather than the ephemeral local source port populated by `dart:io`.
Future<Socket> connectTcpSocket(
  Object host,
  int port, {
  Object? sourceAddress,
  int sourcePort = 0,
  Duration? timeout,
}) async {
  try {
    return await Socket.connect(
      host,
      port,
      sourceAddress: sourceAddress,
      sourcePort: sourcePort,
      timeout: timeout,
    );
  } on SocketException catch (e, st) {
    final normalized = normalizeConnectSocketException(e, targetPort: port);
    if (identical(normalized, e)) rethrow;
    Error.throwWithStackTrace(normalized, st);
  }
}

/// Replaces the ephemeral local source port that `dart:io` attaches to
/// asynchronous connect failures (`_NativeSocket.reportError`) with
/// [targetPort], while preserving the original message, [OSError], and
/// resolved [InternetAddress].
SocketException normalizeConnectSocketException(
  SocketException error, {
  required int targetPort,
}) {
  if (error.address == null || error.port == null || error.port == targetPort) {
    return error;
  }
  return SocketException(
    error.message,
    osError: error.osError,
    address: error.address,
    port: targetPort,
  );
}
