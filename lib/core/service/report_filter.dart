import 'dart:async';
import 'dart:io';

import 'package:dartssh2/dartssh2.dart';
import 'package:dio/dio.dart';
import 'package:fl_lib/fl_lib.dart'
    show
        LkcException,
        RemoteChangedException,
        SyncEngineErrorKind,
        SyncError,
        SyncKeyNotHere,
        SyncLogTooNew,
        SyncPasswordMismatch,
        SyncPasswordMissing,
        SyncRefused;
import 'package:fl_pi_llm_ui/fl_pi_llm_ui.dart' show McpTools;
import 'package:icloud_storage_plus/models/exceptions.dart';
import 'package:server_box/core/cloudflare/errors.dart';
import 'package:server_box/core/tailscale/errors.dart';
import 'package:server_box/data/file/backend/ssh.dart' show SftpUnavailable;
import 'package:server_box/data/model/app/error.dart';
import 'package:webdav_client_plus/webdav_client_plus.dart' show WebdavException;

/// Whether an error is a defect in this app, or the network's or the user's
/// account's doing: a host that does not answer, credentials it refuses,
/// iCloud signed out.
///
/// The fix for the second kind is where it is thrown — a failure the app
/// expects is handled there and never becomes uncaught. This is what those
/// places ask when they cannot tell which kind they caught (see
/// `BakSyncer.syncSoon`), and it is also the backstop in `beforeSend` for the
/// escapes whose path is not known yet: the dartssh2 handshake and auth
/// timeouts arrive with nothing but a timer on the stack.
///
/// By type, never by message: messages are localised and carry values, so
/// text breaks on the next translation. Anything not recognised is a defect —
/// letting an unknown through costs one report; filtering a real bug hides it.
abstract final class ReportFilter {
  static bool isDefect(Object error) => switch (error) {
    SftpUnavailable(:final cause) => isDefect(cause),
    AsyncError(:final error) => isDefect(error),
    // Connecting: nothing listening, nothing answering, a certificate the
    // server chose. `HandshakeException` is TLS, to a monitor agent or WebDAV.
    // A bare `OSError` is not here: the same class carries file-system errors,
    // and the network failures seen so far all arrived as the
    // `SocketException` wrapping one.
    SocketException() || HandshakeException() => false,
    // The SSH server refused, timed out, closed, or presented a different host
    // key. `SSHStateError` is deliberately absent: "transport is closed" is
    // this app writing to a connection it should know is gone.
    SSHAuthError() ||
    SSHHandshakeError() ||
    SSHSocketError() ||
    SSHHostkeyError() ||
    SSHChannelOpenError() ||
    SftpAbortError() => false,
    // HTTP to a sync remote, a monitor agent or an AI endpoint. `badResponse`
    // stays: a 500 from an agent can be the agent's own defect, which is ours.
    DioException(:final type) => !_dioNetwork.contains(type),
    WebdavException() => false,
    ICloudContainerAccessException() => false,
    // A password removed between `BakSyncer.sync`'s check and the upload.
    RemoteBackupPasswordMissing() || SyncPasswordMissing() => false,
    // A sync key the password here does not open, or one not arrived yet.
    SyncPasswordMismatch() || SyncKeyNotHere() => false,
    // The sync engine: the store out of reach, LK Cloud refusing (quota, no
    // plan), or a newer build's batch.
    SyncError(kind: SyncEngineErrorKind.remote || SyncEngineErrorKind.signedOut) || SyncRefused() || SyncLogTooNew() => false,
    // LK Cloud: unreachable, signed out, a plan without sync or its space
    // used up; and another device writing first three times in a row.
    LkcException() || RemoteChangedException() => false,
    // Userspace Tailscale network, auth, or account-configuration failures
    // are external/user conditions rather than app defects.
    TailscaleErr(:final type) when _tailscaleNonDefect.contains(type) => false,
    // Cloudflare Access network, auth, policy, or configuration failures are
    // external/user conditions rather than app defects.
    CloudflareAccessErr(:final type) when _cloudflareNonDefect.contains(type) =>
      false,
    // An MCP server the user added, wanting a sign-in or refusing a request.
    Object() when McpTools.isRemoteFailure(error) => false,
    _ => true,
  };

  static const _tailscaleNonDefect = {
    TailscaleErrType.authRequired,
    TailscaleErrType.authFailed,
    TailscaleErrType.timeout,
    TailscaleErrType.dialFailed,
    TailscaleErrType.eof,
    TailscaleErrType.io,
    TailscaleErrType.accountNotFound,
    TailscaleErrType.unavailable,
  };

  static const _cloudflareNonDefect = {
    CloudflareAccessErrType.loginRequired,
    CloudflareAccessErrType.denied,
    CloudflareAccessErrType.upgradeFailed,
    CloudflareAccessErrType.loginTimeout,
    CloudflareAccessErrType.loginCancelled,
    CloudflareAccessErrType.metadataInvalid,
    CloudflareAccessErrType.noAccessApp,
    CloudflareAccessErrType.invalidHost,
    CloudflareAccessErrType.invalidCredential,
    CloudflareAccessErrType.transport,
    CloudflareAccessErrType.closed,
  };

  static const _dioNetwork = {
    DioExceptionType.connectionTimeout,
    DioExceptionType.sendTimeout,
    DioExceptionType.receiveTimeout,
    DioExceptionType.connectionError,
    DioExceptionType.badCertificate,
  };
}
