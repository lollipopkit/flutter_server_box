import 'package:fl_lib/fl_lib.dart' show SqliteDb;
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/route/failures.dart';
import 'package:server_box/core/route/route_dial_service.dart';
import 'package:server_box/data/store/pending_ref.dart';

import '../../helpers/route_fixture.dart';
import '../../helpers/test_db.dart';

void main() {
  setUp(openTestDb);
  tearDown(closeTestDb);

  test('a pending first route fails closed rather than building the next', () async {
    final spi = seedSshServer(
      id: 'pending-first',
      name: 'pending-first',
      host: '127.0.0.1',
      port: 22,
      user: 'u',
      pwd: 'p',
      alterHost: 'localhost',
      alterPort: 22,
      alterUser: 'u',
    );
    PendingRefs.setNodeVia(SqliteDb.instance, spi.routes.first.nodeId, 'gone');

    await expectLater(
      RouteDialService.buildSshClient(spi),
      throwsA(isA<RouteConfigurationException>()),
    );
  });

  test('a server with no SSH route is a configuration error', () async {
    final spi = seedMonitorServer(id: 'monitor-only', name: 'monitor-only');

    await expectLater(
      RouteDialService.buildSshClient(spi),
      throwsA(isA<RouteConfigurationException>()),
    );
  });
}
