import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/provider/server/metric.dart';
import 'package:server_box/data/store/stores.dart';

import '../../helpers/test_db.dart';

/// The threshold counts polls at the interval the poller runs at, not the
/// stored number: one the picker does not offer polls at the fallback.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await openTestDb();
  });

  tearDownAll(() async {
    await closeTestDb();
  });

  test('a value the picker does not offer counts the fallback polls', () {
    // Three polls of 60s would be 180s; the poller runs every 3s.
    Stores.setting.serverStatusUpdateInterval.put(60);
    expect(serverStaleAfter, const Duration(seconds: 30));
  });

  test('manual refresh gets the half-a-minute floor', () {
    Stores.setting.serverStatusUpdateInterval.put(0);
    expect(serverStaleAfter, const Duration(seconds: 30));
  });
}
