import 'dart:async';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/file/backend/sftp_timeout.dart';
import 'package:server_box/data/model/file/file_backend.dart';

void main() {
  test('an initial rename timeout starts no fallback or cleanup', () async {
    final calls = <String>[];

    await expectLater(
      replaceSftpPath(
        staging: 'new',
        destination: 'dest',
        aside: 'old',
        rename: (from, to, {required replace}) async {
          calls.add('$from->$to${replace ? '' : '!'}');
          throw TimeoutException('late rename');
        },
        remove: (path) async => calls.add('remove:$path'),
      ),
      throwsA(isA<TimeoutException>()),
    );

    expect(calls, ['new->dest']);
  });

  test('a fallback rename timeout starts no replacement', () async {
    final calls = <String>[];

    await expectLater(
      replaceSftpPath(
        staging: 'new',
        destination: 'dest',
        aside: 'old',
        rename: (from, to, {required replace}) async {
          calls.add('$from->$to${replace ? '' : '!'}');
          if (calls.length == 1) {
            throw SftpStatusError(SftpStatusCode.failure, 'destination exists');
          }
          throw TimeoutException('late rename');
        },
        remove: (path) async => calls.add('remove:$path'),
      ),
      throwsA(isA<TimeoutException>()),
    );

    expect(calls, ['new->dest', 'dest->old!']);
  });

  test('a replacement timeout is not followed by rollback', () async {
    final calls = <String>[];

    await expectLater(
      replaceSftpPath(
        staging: 'new',
        destination: 'dest',
        aside: 'old',
        rename: (from, to, {required replace}) async {
          calls.add('$from->$to${replace ? '' : '!'}');
          if (calls.length == 1) {
            throw SftpStatusError(SftpStatusCode.failure, 'destination exists');
          }
          if (calls.length == 3) throw TimeoutException('late rename');
        },
        remove: (path) async => calls.add('remove:$path'),
      ),
      throwsA(isA<TimeoutException>()),
    );

    expect(calls, ['new->dest', 'dest->old!', 'new->dest!']);
  });

  test('a definite replacement failure restores the old destination', () async {
    final calls = <String>[];

    await expectLater(
      replaceSftpPath(
        staging: 'new',
        destination: 'dest',
        aside: 'old',
        rename: (from, to, {required replace}) async {
          calls.add('$from->$to${replace ? '' : '!'}');
          if (calls.length == 1) {
            throw SftpStatusError(SftpStatusCode.failure, 'destination exists');
          }
          if (calls.length == 3) {
            throw SftpStatusError(SftpStatusCode.failure, 'replacement failed');
          }
        },
        remove: (path) async => calls.add('remove:$path'),
      ),
      throwsA(isA<SftpStatusError>()),
    );

    expect(calls, ['new->dest', 'dest->old!', 'new->dest!', 'old->dest!']);
  });

  test('a transport failure starts no fallback rename', () async {
    final calls = <String>[];

    await expectLater(
      replaceSftpPath(
        staging: 'new',
        destination: 'dest',
        aside: 'old',
        rename: (from, to, {required replace}) async {
          calls.add('$from->$to${replace ? '' : '!'}');
          throw SSHSocketError('connection lost');
        },
        remove: (path) async => calls.add('remove:$path'),
      ),
      throwsA(isA<SSHSocketError>()),
    );

    expect(calls, ['new->dest']);
  });

  test('a failed rollback says where the old file is', () async {
    final calls = <String>[];

    await expectLater(
      replaceSftpPath(
        staging: 'new',
        destination: 'dest',
        aside: 'old',
        rename: (from, to, {required replace}) async {
          calls.add('$from->$to${replace ? '' : '!'}');
          if (calls.length == 1) {
            throw SftpStatusError(SftpStatusCode.failure, 'destination exists');
          }
          if (calls.length >= 3) {
            throw SftpStatusError(SftpStatusCode.failure, 'taken since');
          }
        },
        remove: (path) async => calls.add('remove:$path'),
      ),
      throwsA(
        isA<ReplacedAsideException>()
            .having((e) => e.aside, 'aside', 'old')
            .having((e) => e.target, 'target', 'dest'),
      ),
    );

    expect(calls, ['new->dest', 'dest->old!', 'new->dest!', 'old->dest!']);
  });

  test('a rollback timeout is reported as one', () async {
    await expectLater(
      replaceSftpPath(
        staging: 'new',
        destination: 'dest',
        aside: 'old',
        rename: (from, to, {required replace}) async {
          if (from == 'new') {
            throw SftpStatusError(SftpStatusCode.failure, 'refused');
          }
          if (from == 'old') throw TimeoutException('late rollback');
        },
        remove: (_) async {},
      ),
      throwsA(isA<TimeoutException>()),
    );
  });
}
