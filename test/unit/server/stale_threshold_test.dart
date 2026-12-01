import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/provider/server/metric.dart';
import 'package:server_box/data/store/stores.dart';

import '../../helpers/test_db.dart';

/// What interval the staleness threshold is built from.
///
/// The poller reads the setting through
/// [normalizeServerStatusRefreshSeconds]; the threshold once read it raw, so a
/// value outside the picker's `[0, 2..10]` range — hand-edited storage, an
/// older backup — polled at the fallback while the threshold computed three
/// polls of the raw number, and the badge almost never fired. The manual 0 is
/// not a poll length; it keeps the same half-a-minute floor every other value
/// bottoms out at, and a reading that stopped simply ages past it.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  setUpAll(() async {
    // `Paths.doc` is `late final`; the migration check inside `Stores.init`
    // reads it even when there is nothing to migrate.
    tempDir = await Directory.systemTemp.createTemp('sbm-stale-threshold-');
    Paths.doc = tempDir.path;
    await openTestDb();
    await Stores.init();
  });

  tearDownAll(() async {
    await closeTestDb();
    await tempDir.delete(recursive: true);
  });

  test('a manual choice keeps the half-a-minute floor', () async {
    Stores.setting.serverStatusUpdateInterval.put(0);

    // No polling, but a reading that stopped still reads as stopped after the
    // same floor every other value gets.
    expect(serverStaleAfter, const Duration(seconds: 30));
  });

  test('a picker value computes three polls, floored at half a minute', () async {
    Stores.setting.serverStatusUpdateInterval.put(5);

    // Three polls of five seconds is under the floor, so the floor applies.
    expect(serverStaleAfter, const Duration(seconds: 30));

    Stores.setting.serverStatusUpdateInterval.put(10);

    // Three polls of ten seconds reaches the floor exactly; not below it.
    expect(serverStaleAfter, const Duration(seconds: 30));
  });

  test('a value outside the picker matches what the poller runs at', () async {
    // The picker offers [0, 2..10]; anything else polls at the fallback
    // (3s). Three polls of that is 9s, so the floor applies either way —
    // the point is the threshold and the poller now read the same number.
    Stores.setting.serverStatusUpdateInterval.put(60);

    expect(serverStaleAfter, const Duration(seconds: 30));
  });

  test('a short value still floors at half a minute', () async {
    Stores.setting.serverStatusUpdateInterval.put(2);

    expect(serverStaleAfter, const Duration(seconds: 30));
  });
}