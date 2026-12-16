import 'dart:async';
import 'dart:io';

import 'package:dartssh2/dartssh2.dart';
import 'package:dio/dio.dart';
import 'package:fl_pi_llm_ui/fl_pi_llm_ui.dart' show McpError, UnauthorizedError;
import 'package:flutter_test/flutter_test.dart';
import 'package:icloud_storage_plus/models/exceptions.dart';
import 'package:server_box/core/cloudflare/errors.dart';
import 'package:server_box/core/service/report_filter.dart';
import 'package:server_box/data/model/app/error.dart';

/// What reaches a crash report. The not-defects are the ones that arrived by
/// the thousand; the defects are the ones filtering must never hide.
void main() {
  DioException dio(DioExceptionType type) =>
      DioException(requestOptions: RequestOptions(), type: type);

  test("the user's network and settings are not defects", () {
    final notDefects = <Object>[
      const SocketException('Connection refused'),
      SSHAuthFailError('All authentication methods failed'),
      SSHAuthAbortError('Authentication timed out'),
      SSHHandshakeError('Handshake timed out'),
      SSHChannelOpenError(2, 'open failed'),
      SftpAbortError('Connection closed'),
      const RemoteBackupPasswordMissing(),
      dio(DioExceptionType.connectionTimeout),
      dio(DioExceptionType.connectionError),
      const ICloudContainerAccessException(
        operation: 'download',
        retryable: false,
        message: 'not signed in',
      ),
      UnauthorizedError('Authentication required'),
      McpError(0, 'Error POSTing to endpoint (HTTP 401): {}'),
      const CloudflareAccessErr(
        type: CloudflareAccessErrType.loginRequired,
        detail: 'Sign in required',
      ),
      const CloudflareAccessErr(
        type: CloudflareAccessErrType.transport,
        detail: 'Network unreachable',
      ),
      const CloudflareAccessErr(
        type: CloudflareAccessErrType.denied,
        detail: 'Rejected token',
      ),
    ];
    for (final e in notDefects) {
      expect(ReportFilter.isDefect(e), isFalse, reason: '$e');
    }
  });

  test('defects are still reported', () {
    final defects = <Object>[
      // Writing to a connection the app should know is gone.
      SSHStateError('Transport is closed'),
      // A bare `OSError` could be a file error of the app's own, whatever
      // its code says.
      const OSError('No such file or directory', 2),
      const OSError('Connection timed out', 110),
      // A timeout of the app's own could be a hang here.
      TimeoutException('something'),
      // An agent's 500 can be the agent's own defect.
      dio(DioExceptionType.badResponse),
      StateError('Bad state'),
      TypeError(),
      ArgumentError('index'),
      // An MCP protocol error is not the server's refusal: a request this
      // app built wrong would be one.
      McpError(-32602, 'Invalid params'),
      // Local persistence failure while saving a Cloudflare token is a defect.
      const CloudflareAccessErr(
        type: CloudflareAccessErrType.notSaved,
        detail: 'SQLite write failed',
      ),
    ];
    for (final e in defects) {
      expect(ReportFilter.isDefect(e), isTrue, reason: '$e');
    }
  });
}
