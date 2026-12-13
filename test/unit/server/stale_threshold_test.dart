import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/status/status_history.dart';
import 'package:server_box/data/provider/server/metric.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/res/status.dart';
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

  test('serverStaleAgo reports seconds between 30s and 60s instead of Just now', () {
    final now = DateTime.utc(2026, 6, 1, 12, 1, 0);
    final thirtyFiveSecsAgo = now.subtract(const Duration(seconds: 35));
    expect(
      serverStaleAgo(thirtyFiveSecsAgo, now: now),
      libL10n.agoFmt(libL10n.durationSeconds(35)),
    );
    expect(serverStaleAgo(thirtyFiveSecsAgo, now: now), isNot(libL10n.justNow));
    final twoMinsAgo = now.subtract(const Duration(minutes: 2));
    expect(
      serverStaleAgo(twoMinsAgo, now: now),
      libL10n.agoFmt(libL10n.durationMinutes(2)),
    );
    // Negative / sub-second elapsed falls back safely to Just now.
    expect(
      serverStaleAgo(now.add(const Duration(seconds: 5)), now: now),
      libL10n.justNow,
    );
  });

  test('serverStaleSince ignores seeded-only history and prefers lastSampleAt', () {
    Stores.setting.serverStatusUpdateInterval.put(3);
    final now = DateTime(2026, 6, 1, 12, 1, 0);
    final seededAt = now.subtract(const Duration(seconds: 45));
    const spi = Spi(id: 's1', name: 's1');

    // History populated solely by seed() before the first live poll must not
    // flash stale.
    final seededOnly = InitStatus.status;
    seededOnly.history.seed([
      StatusHistorySample(timeMs: seededAt.millisecondsSinceEpoch, cpu: 10),
    ]);
    expect(seededOnly.history.hasLive, isFalse);
    expect(
      serverStaleSince(ServerState(spi: spi, status: seededOnly), now: now),
      isNull,
    );

    // Live history added via add() (without lastSampleAt) still falls back to
    // history.time.last.
    final status = InitStatus.status;
    status.history.add(
      StatusHistorySample(timeMs: seededAt.millisecondsSinceEpoch, cpu: 10),
    );
    expect(status.history.hasLive, isTrue);
    expect(
      serverStaleSince(ServerState(spi: spi, status: status), now: now),
      seededAt,
    );

    // With a fresh live sample receipt time, older history is not stale.
    status.lastSampleAt = now.subtract(const Duration(seconds: 2));
    expect(
      serverStaleSince(ServerState(spi: spi, status: status), now: now),
      isNull,
    );

    // Once lastSampleAt itself ages past serverStaleAfter, it turns stale.
    final staleAt = now.subtract(const Duration(seconds: 35));
    status.lastSampleAt = staleAt;
    expect(
      serverStaleSince(ServerState(spi: spi, status: status), now: now),
      staleAt,
    );
  });

  test('serverStaleChartUntil projects local outage onto skewed remote clock', () {
    final now = DateTime.utc(2026, 6, 1, 12, 1, 0);
    final staleAt = now.subtract(const Duration(seconds: 45));

    // Remote clock 10 minutes behind local clock: trailing gap is still 45s.
    final behindLast = now.subtract(const Duration(minutes: 10)).millisecondsSinceEpoch;
    expect(
      serverStaleChartUntil(behindLast, staleAt, now: now),
      behindLast + const Duration(seconds: 45).inMilliseconds,
    );

    // Remote clock 5 minutes ahead of local clock: trailing gap is still 45s.
    final aheadLast = now.add(const Duration(minutes: 5)).millisecondsSinceEpoch;
    expect(
      serverStaleChartUntil(aheadLast, staleAt, now: now),
      aheadLast + const Duration(seconds: 45).inMilliseconds,
    );

    expect(serverStaleChartUntil(behindLast, null, now: now), isNull);
  });
}
