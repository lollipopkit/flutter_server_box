import 'dart:async';
import 'dart:io';

import 'package:dartssh2/dartssh2.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/ssh/mosh.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/server/connection_stat.dart';

void main() {
  test('a dial that ran out of time is a timeout, though it is a SocketException', () {
    expect(ConnectionResult.fromError(const SocketException('Connection timed out')), ConnectionResult.timeout);
    expect(ConnectionResult.fromError(TimeoutException('x')), ConnectionResult.timeout);
  });

  test('a refused or unreachable dial is a network error', () {
    expect(ConnectionResult.fromError(const SocketException('Connection refused')), ConnectionResult.networkError);
    expect(ConnectionResult.fromError(Exception('No route to host')), ConnectionResult.networkError);
  });

  test('a refused credential is an auth failure, anything else unknown', () {
    expect(ConnectionResult.fromError(Exception('Permission denied (publickey)')), ConnectionResult.authFailed);
    expect(ConnectionResult.fromError(StateError('odd')), ConnectionResult.unknownError);
  });

  test('typed exceptions are classified before text fallbacks', () {
    // Regression: hostname containing "auth" must not be misclassified as authFailed.
    expect(
      ConnectionResult.fromError(
        const SocketException("Failed host lookup: 'auth.example.com'"),
      ),
      ConnectionResult.networkError,
    );
    expect(
      ConnectionResult.fromError(
        SSHErr(
          type: SSHErrType.connect,
          cause: const SocketException("Failed host lookup: 'auth.example.com'"),
        ),
      ),
      ConnectionResult.networkError,
    );
    expect(
      ConnectionResult.fromError(
        const SSHErr(type: SSHErrType.auth, message: 'bad key'),
      ),
      ConnectionResult.authFailed,
    );
    expect(
      ConnectionResult.fromError(
        SSHAuthAbortError(
          'aborted',
          SSHHandshakeError("Connection reset by peer 'auth.example.com'"),
        ),
      ),
      ConnectionResult.networkError,
    );
    expect(
      ConnectionResult.fromError(
        const MonitorHttpErr(type: MonitorHttpErrType.net, message: 'auth host'),
      ),
      ConnectionResult.networkError,
    );
    expect(
      ConnectionResult.fromError(
        const MonitorHttpErr(type: MonitorHttpErrType.auth, message: 'denied'),
      ),
      ConnectionResult.authFailed,
    );
    expect(
      ConnectionResult.fromError(
        const MoshException(MoshErrType.udpTimeout, 'udp timeout'),
      ),
      ConnectionResult.timeout,
    );
    expect(
      ConnectionResult.fromError(
        DioException(
          requestOptions: RequestOptions(path: '/health'),
          type: DioExceptionType.connectionTimeout,
        ),
      ),
      ConnectionResult.timeout,
    );
    expect(
      ConnectionResult.fromError(
        const SocketException(
          'Connection failed',
          osError: OSError('Operation timed out', 60),
        ),
      ),
      ConnectionResult.timeout,
    );
    expect(
      ConnectionResult.fromError(SSHHandshakeError('Handshake timed out')),
      ConnectionResult.timeout,
    );
    expect(
      ConnectionResult.fromError(SSHAuthAbortError('Authentication timed out')),
      ConnectionResult.timeout,
    );
    expect(
      ConnectionResult.fromError(
        SSHSocketError(TimeoutException('socket timeout')),
      ),
      ConnectionResult.timeout,
    );
    expect(
      ConnectionResult.fromError(
        DioException(
          requestOptions: RequestOptions(path: '/health'),
          type: DioExceptionType.badResponse,
          response: Response(
            requestOptions: RequestOptions(path: '/health'),
            statusCode: 401,
          ),
        ),
      ),
      ConnectionResult.authFailed,
    );
    expect(
      ConnectionResult.fromError(
        DioException(
          requestOptions: RequestOptions(path: '/health'),
          type: DioExceptionType.unknown,
          error: const SocketException("Failed host lookup: 'auth.example.com'"),
        ),
      ),
      ConnectionResult.networkError,
    );
  });
}
