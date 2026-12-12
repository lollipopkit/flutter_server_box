import 'dart:async';
import 'dart:io';

import 'package:dartssh2/dartssh2.dart';
import 'package:server_box/core/route/failures.dart';
import 'package:server_box/core/tailscale/errors.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/src/rust/api/control_master.dart' show MuxError;

enum GenSSHClientStatus { socket, key, pwd }

/// Whether [error] is a transient SSH transport failure worth retrying, as
/// opposed to an authentication, host key or proxy denial outcome.
bool isTransientSshError(Object error) {
  if (error is SSHAuthAbortError) {
    final reason = error.reason;
    if (reason == null) return false;
    return isTransientSshError(reason);
  }
  if (error is ProxyDenialException ||
      (error is SSHErr && error.type == SSHErrType.auth)) {
    return false;
  }
  if (error is SSHAuthFailError ||
      error is SSHAuthError ||
      error is SSHHostkeyError) {
    return false;
  }
  if (error is SSHErr) {
    if (error.cause case final cause?) {
      return (error.retryable || error.type == SSHErrType.connect) &&
          isTransientSshError(cause);
    }
    return error.retryable;
  }
  if (error is SSHSocketError) {
    final inner = error.error;
    if (inner is SSHErr ||
        inner is SSHAuthError ||
        inner is SSHHostkeyError ||
        inner is ProxyDenialException) {
      return isTransientSshError(inner);
    }
    return true;
  }
  if (error is TailscaleErr) {
    return error.isRetryable || error.type == TailscaleErrType.unavailable;
  }
  return error is TimeoutException ||
      error is SocketException ||
      error is SSHHandshakeError ||
      error is SSHChannelOpenError ||
      error is SSHKeepAliveError ||
      error is SSHStateError ||
      error is MuxError ||
      error is ProcessException;
}
