import 'dart:async';
import 'dart:io';

import 'package:dartssh2/dartssh2.dart';
import 'package:dio/dio.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:server_box/core/ssh/mosh.dart';
import 'package:server_box/data/model/app/error.dart';

part 'connection_stat.freezed.dart';
part 'connection_stat.g.dart';

@freezed
abstract class ConnectionStat with _$ConnectionStat {
  const factory ConnectionStat({
    required String serverId,
    required String serverName,
    required DateTime timestamp,
    required ConnectionResult result,
    @Default('') String errorMessage,
    required int durationMs,
  }) = _ConnectionStat;

  factory ConnectionStat.fromJson(Map<String, dynamic> json) =>
      _$ConnectionStatFromJson(json);
}

@freezed
abstract class ServerConnectionStats with _$ServerConnectionStats {
  const factory ServerConnectionStats({
    required String serverId,
    required String serverName,
    required int totalAttempts,
    required int successCount,
    required int failureCount,
    @Default(null) DateTime? lastSuccessTime,
    @Default(null) DateTime? lastFailureTime,
    @Default([]) List<ConnectionStat> recentConnections,
    required double successRate,
  }) = _ServerConnectionStats;

  factory ServerConnectionStats.fromJson(Map<String, dynamic> json) =>
      _$ServerConnectionStatsFromJson(json);
}

enum ConnectionResult {
  @JsonValue('success')
  success,
  @JsonValue('timeout')
  timeout,
  @JsonValue('auth_failed')
  authFailed,
  @JsonValue('network_error')
  networkError,
  @JsonValue('unknown_error')
  unknownError;

  static bool _mentionsTimeout(String text) {
    final lower = text.toLowerCase();
    return lower.contains('timed out') || lower.contains('timeout');
  }

  static bool _isSocketTimeout(SocketException e) {
    // POSIX ETIMEDOUT (macOS/BSD 60, Linux 110) and Windows WSAETIMEDOUT (10060).
    final code = e.osError?.errorCode;
    if (code == 60 || code == 110 || code == 10060) return true;
    if (_mentionsTimeout(e.message)) return true;
    final osMsg = e.osError?.message;
    return osMsg != null && _mentionsTimeout(osMsg);
  }

  /// What a failed connection attempt was. Known exception types are
  /// classified directly before any text fallback so hostnames or error
  /// details containing words like "auth" cannot misclassify transport errors.
  static ConnectionResult fromError(Object e) {
    switch (e) {
      case TimeoutException() || SSHKeepAliveError():
        return timeout;
      case SSHAuthAbortError(:final message, :final reason):
        if (reason != null) return fromError(reason);
        return _mentionsTimeout(message) ? timeout : authFailed;
      case SSHAuthError() || SSHHostkeyError():
        return authFailed;
      case SSHErr(:final type, :final cause):
        return switch (type) {
          SSHErrType.auth ||
          SSHErrType.interactiveAuth ||
          SSHErrType.passwordChangeRequired ||
          SSHErrType.noPrivateKey => authFailed,
          SSHErrType.connect => switch (cause != null
              ? fromError(cause)
              : networkError) {
            unknownError => networkError,
            final classified => classified,
          },
          SSHErrType.agent ||
          SSHErrType.segments ||
          SSHErrType.writeScript ||
          SSHErrType.getStatus ||
          SSHErrType.unknown => cause != null ? fromError(cause) : unknownError,
        };
      case MonitorHttpErr(:final type):
        return switch (type) {
          MonitorHttpErrType.auth ||
          MonitorHttpErrType.loginFailed ||
          MonitorHttpErrType.forbidden ||
          MonitorHttpErrType.reauth ||
          MonitorHttpErrType.notGranted ||
          MonitorHttpErrType.relayForbidden ||
          MonitorHttpErrType.sudoRefused => authFailed,
          MonitorHttpErrType.net ||
          MonitorHttpErrType.targetUnreachable => networkError,
          _ => unknownError,
        };
      case DioException(:final type, :final response, :final error):
        return switch (type) {
          DioExceptionType.connectionTimeout ||
          DioExceptionType.sendTimeout ||
          DioExceptionType.receiveTimeout => timeout,
          DioExceptionType.connectionError => networkError,
          DioExceptionType.badResponse => switch (response?.statusCode) {
            401 || 403 => authFailed,
            408 || 504 => timeout,
            _ => unknownError,
          },
          DioExceptionType.unknown when error != null => fromError(error),
          _ => unknownError,
        };
      case MoshException(:final type):
        return switch (type) {
          MoshErrType.udpTimeout => timeout,
          MoshErrType.sendBufferFull ||
          MoshErrType.connectFailed => networkError,
          MoshErrType.serverNotFound ||
          MoshErrType.invalidConfig => unknownError,
        };
      case SocketException():
        return _isSocketTimeout(e) ? timeout : networkError;
      case SSHHandshakeError(:final message):
        return _mentionsTimeout(message) ? timeout : networkError;
      case SSHSocketError(:final error):
        return switch (fromError(error)) {
          unknownError => networkError,
          final classified => classified,
        };
      default:
        break;
    }

    final said = e.toString().toLowerCase();
    if (_mentionsTimeout(said)) return timeout;
    if (said.contains('auth') ||
        said.contains('permission denied') ||
        said.contains('access denied')) {
      return authFailed;
    }
    if (said.contains('connection refused') ||
        said.contains('no route to host') ||
        said.contains('network') ||
        said.contains('socket')) {
      return networkError;
    }
    return unknownError;
  }
}

extension ConnectionResultExtension on ConnectionResult {
  String get displayName {
    switch (this) {
      case ConnectionResult.success:
        return libL10n.success;
      case ConnectionResult.timeout:
        return '${libL10n.error}(timeout)';
      case ConnectionResult.authFailed:
        return '${libL10n.error}(auth)';
      case ConnectionResult.networkError:
        return '${libL10n.error}(${libL10n.network})';
      case ConnectionResult.unknownError:
        return '${libL10n.error}(${libL10n.unknown})';
    }
  }

  bool get isSuccess => this == ConnectionResult.success;
}
