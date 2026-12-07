import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/sync/failure.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/store/schema.dart';
import 'package:server_box/generated/l10n/l10n_en.dart';
import 'package:webdav_client_plus/webdav_client_plus.dart' show WebdavException;

void main() {
  setUpAll(() {
    l10n = AppLocalizationsEn();
  });

  group('syncFailureText', () {
    test('maps password mismatch errors to syncPasswordMismatch', () {
      expect(
        syncFailureText(const WrongPasswordException()),
        l10n.syncPasswordMismatch,
      );
      expect(
        syncFailureText(const SyncPasswordMismatch('webdav:main')),
        l10n.syncPasswordMismatch,
      );
    });

    test('maps schema/log too-new errors to syncRemoteTooNew', () {
      expect(
        syncFailureText(const SchemaTooNewException(stored: 99, supported: 10)),
        l10n.syncRemoteTooNew,
      );
      expect(
        syncFailureText(const SyncLogTooNew('99')),
        l10n.syncRemoteTooNew,
      );
    });

    test('maps missing password errors to RemoteBackupPasswordMissing message', () {
      const missing = RemoteBackupPasswordMissing();
      expect(syncFailureText(missing), missing.toString());
      expect(syncFailureText(const SyncPasswordMissing()), missing.toString());
    });

    test('maps SyncError remote with 4xx/5xx prefix to detail, otherwise syncUnreachable', () {
      expect(
        syncFailureText(const SyncError(SyncEngineErrorKind.remote, '404 Not Found')),
        '404 Not Found',
      );
      expect(
        syncFailureText(
          const SyncError(SyncEngineErrorKind.remote, '503 Service Unavailable'),
        ),
        '503 Service Unavailable',
      );
      expect(
        syncFailureText(
          const SyncError(SyncEngineErrorKind.remote, 'connection reset by peer'),
        ),
        l10n.syncUnreachable,
      );
      // Must enforce word boundary after 3-digit status code.
      expect(
        syncFailureText(
          const SyncError(SyncEngineErrorKind.remote, '4040 custom error'),
        ),
        l10n.syncUnreachable,
      );
      // 3xx is not a 4xx/5xx error prefix.
      expect(
        syncFailureText(
          const SyncError(SyncEngineErrorKind.remote, '302 Found'),
        ),
        l10n.syncUnreachable,
      );
    });

    test('maps SyncError signedOut to libL10n.lkcNotSignedIn', () {
      expect(
        syncFailureText(const SyncError(SyncEngineErrorKind.signedOut, '')),
        libL10n.lkcNotSignedIn,
      );
    });

    test('maps SyncRefused to l10n.syncRefused(reason)', () {
      expect(
        syncFailureText(const SyncRefused('sync_quota')),
        l10n.syncRefused('sync_quota'),
      );
    });

    test('formats WebdavException via Webdav.formatError', () {
      final err = WebdavException<String>(
        message: 'PROPFIND failed',
        statusCode: 405,
        statusMessage: 'Method Not Allowed',
      );
      expect(syncFailureText(err), Webdav.formatError(err));
    });

    test('maps LkcSyncError when its exception is LkcException, and null otherwise', () {
      const signedOut = LkcSyncError(
        kind: LkcSyncErrorKind.signedOut,
        detail: 'no session',
      );
      expect(
        syncFailureText(signedOut),
        const LkcException(code: LkcCode.perm).text(libL10n),
      );

      // LkcSyncErrorKind.invalid converts to FormatException, not LkcException.
      const invalid = LkcSyncError(
        kind: LkcSyncErrorKind.invalid,
        detail: 'malformed json',
      );
      expect(syncFailureText(invalid), isNull);
    });

    test('maps LkcException directly via text(libL10n)', () {
      const err = LkcException(code: LkcCode.perm);
      expect(syncFailureText(err), err.text(libL10n));
    });

    test('maps transport exceptions to syncUnreachable', () {
      expect(
        syncFailureText(const SocketException('failed')),
        l10n.syncUnreachable,
      );
      expect(
        syncFailureText(const HttpException('bad gateway')),
        l10n.syncUnreachable,
      );
      expect(
        syncFailureText(TimeoutException('timed out')),
        l10n.syncUnreachable,
      );
    });

    test('maps transient DioException types to syncUnreachable and others to null', () {
      final opts = RequestOptions(path: '/sync');
      for (final type in [
        DioExceptionType.connectionError,
        DioExceptionType.connectionTimeout,
        DioExceptionType.sendTimeout,
        DioExceptionType.receiveTimeout,
      ]) {
        expect(
          syncFailureText(DioException(requestOptions: opts, type: type)),
          l10n.syncUnreachable,
          reason: type.name,
        );
      }

      for (final type in [
        DioExceptionType.badResponse,
        DioExceptionType.cancel,
        DioExceptionType.badCertificate,
        DioExceptionType.unknown,
      ]) {
        expect(
          syncFailureText(DioException(requestOptions: opts, type: type)),
          isNull,
          reason: type.name,
        );
      }
    });

    test('returns null for unrecognized errors', () {
      expect(syncFailureText(StateError('unexpected')), isNull);
      expect(syncFailureText(const FormatException('bad')), isNull);
      expect(syncFailureText('plain string'), isNull);
    });
  });
}
