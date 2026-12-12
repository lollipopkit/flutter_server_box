import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/file/file_ref.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/view/page/file/send_to.dart';

import '../../helpers/route_fixture.dart';
import '../../helpers/test_db.dart';

void main() {
  setUp(openTestDb);
  tearDown(closeTestDb);

  test('one server stays one filesystem across a credential edit', () {
    final spi = seedSshServer(
      id: 'fs',
      name: 'fs',
      host: '127.0.0.1',
      user: 'u',
      pwd: 'before',
    );
    final before = SshFileRef.forServer(spi, '/srv');

    final cred = Stores.credential.fetch().whereType<route.SshCredential>().single;
    Stores.credential.put(cred.copyWith(pwd: () => 'after'));
    final after = SshFileRef.forServer(spi, '/srv/inner');

    expect(
      before.creds.routeGraph.endpointKey,
      isNot(after.creds.routeGraph.endpointKey),
    );
    // Containment checks run on this: a copy into its own descendant is
    // still refused after the edit.
    expect(sameFileSystem(before, after), isTrue);
  });
}
