import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/file/backend/sftp_timeout.dart';

void main() {
  test('a resource that arrives after an SFTP timeout is cleaned up', () async {
    final opened = Completer<Object>();
    final cleaned = Completer<Object>();

    await expectLater(
      withSftpLateCleanupTimeout(
        'open test resource',
        opened.future,
        const Duration(milliseconds: 1),
        cleanup: cleaned.complete,
      ),
      throwsA(isA<TimeoutException>()),
    );

    final resource = Object();
    opened.complete(resource);
    expect(await cleaned.future.timeout(const Duration(seconds: 1)), resource);
  });
}
