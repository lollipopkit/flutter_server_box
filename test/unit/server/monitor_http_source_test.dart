import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/route/route_dial_service.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/system.dart';
import 'package:server_box/data/provider/server/metric.dart';
import 'package:server_box/data/provider/server/monitor_http_source.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/res/status.dart';

import '../../helpers/fake_agent_health.dart';
import '../../helpers/route_fixture.dart';
import '../../helpers/rust_lib_helper.dart';
import '../../helpers/test_db.dart';

void main() {
  setUpAll(initRustLibForTest);

  late HttpServer server;
  late Map<String, Object?> metricsBody;
  late List<Map<String, Object?>> historyBody;
  late Map<String, Object?> capabilitiesBody;
  String? lastHistoryQuery;

  setUp(() async {
    await openTestDb();
    lastHistoryQuery = null;
    metricsBody = {
      'timestamp': '2026-06-01T12:00:00Z',
      'server_name': 'box-1',
      'cpu_usage': 37.5,
      'memory': {
        'total': 8 * 1024 * 1024 * 1024,
        'used': 2 * 1024 * 1024 * 1024,
        'free': 6 * 1024 * 1024 * 1024,
        'usage_percent': 25.0,
      },
      'swap': {'total': 0, 'used': 0, 'usage_percent': 0.0},
      'disk': {
        'total': 100 * 1024 * 1024 * 1024,
        'used': 40 * 1024 * 1024 * 1024,
        'free': 60 * 1024 * 1024 * 1024,
        'usage_percent': 40.0,
      },
      'network': {'rx_bytes': 1024, 'tx_bytes': 512},
    };
    historyBody = [
      {
        'timestamp': '2026-06-01T11:55:00Z',
        'cpu': 22.5,
        'memory': 40.0,
        'swap': 5.0,
        'disk': 60.0,
        'net_rx_speed': 1024.0,
        'net_tx_speed': 512.0,
        'diskio_read_speed': 100.0,
        'diskio_write_speed': 200.0,
        'temperature': 48.5,
        'battery_percent': 88.0,
        'temps': [
          {'device': 'coretemp', 'celsius': 48.5},
        ],
        'ifaces': [
          {'name': 'eth0', 'rx_bytes_per_sec': 1024.0, 'tx_bytes_per_sec': 512.0},
        ],
        'mounts': [
          {'mount': '/', 'used': 1000, 'total': 2000},
        ],
        'gpus': [
          {
            'id': '0',
            'name': 'GPU-A',
            'usage_percent': 15.0,
            'memory_used': 512,
            'memory_total': 4096,
          },
          {
            'id': '1',
            'name': 'GPU-B',
            'usage_percent': 82.5,
            'memory_used': 2048,
            'memory_total': 4096,
          },
        ],
      },
      {
        'timestamp': 'not-a-timestamp',
        'cpu': 10.0,
        'memory': 20.0,
        'disk': 30.0,
        'net_rx_speed': 0.0,
        'net_tx_speed': 0.0,
        'diskio_read_speed': 0.0,
        'diskio_write_speed': 0.0,
      },
    ];
    capabilitiesBody = {
      'platform': 'linux',
      'version': '1.2.3',
      'features': ['metrics', 'exec'],
    };

    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      if (await answerAgentHealth(req)) return;
      await req.drain<void>();
      Object? data;
      switch (req.uri.path) {
        case '/api/v1/login':
          data = {'token': 'tok-1'};
        case '/api/v1/metrics':
          data = metricsBody;
        case '/api/v1/metrics/history':
          lastHistoryQuery = req.uri.query;
          data = historyBody;
        case '/api/v1/capabilities':
          data = capabilitiesBody;
      }
      req.response
        ..statusCode = data == null ? 404 : 200
        ..headers.contentType = ContentType.json
        ..write(jsonEncode(data ?? {'error': 'not_found'}));
      await req.response.close();
    });
  });

  tearDown(() async {
    await RouteDialService.resetPoolsForTesting();
    await server.close(force: true);
    await closeTestDb();
  });

  Spi makeSpi({String pwd = 'pw'}) => seedMonitorServer(
    id: 'srv-1',
    name: 'Box',
    url: 'http://127.0.0.1:${server.port}',
    pwd: pwd,
  );

  Future<MonitorHttpDataSource> openSource({
    String pwd = 'pw',
    DateTime Function()? clock,
  }) async {
    final spi = makeSpi(pwd: pwd);
    final lease = await RouteDialService.acquireMonitor(spi);
    return MonitorHttpDataSource.fromRouteLease(
      lease,
      spi: spi,
      clock: clock,
    );
  }

  test('matches compares underlying Monitor route config digest', () async {
    final s1 = makeSpi(pwd: 'pw1');
    final lease = await RouteDialService.acquireMonitor(s1);
    final source = MonitorHttpDataSource.fromRouteLease(lease, spi: s1);
    addTearDown(source.close);

    final s2 = makeSpi(pwd: 'pw1');
    expect(source.matches(s2), isTrue);

    final s3 = makeSpi(pwd: 'pw2');
    expect(source.matches(s3), isFalse);
  });

  test('fetchStatus applies metrics, skips baseline-only history gap, and records once counters have a window', () async {
    final source = await openSource();
    addTearDown(source.close);

    expect(source.lastRequestMs, isNull);
    final status = InitStatus.status;
    final first = await source.fetchStatus(status);

    expect(source.lastRequestMs, isNotNull);
    expect(source.lastRequestMs, greaterThanOrEqualTo(0));
    expect(first.cpu.usedPercent(), closeTo(37.5, 0.1));
    expect(first.history.isEmpty, isTrue);

    // Seed agent history before poll #2, mirroring real app startup.
    final seeded = await source.fetchHistory(minutes: 30, maxPoints: 50);
    first.history.seed([seeded.first]);

    metricsBody = {
      ...metricsBody,
      'timestamp': '2026-06-01T12:00:05Z',
      'network': {'rx_bytes': 6024, 'tx_bytes': 3012},
    };
    final second = await source.fetchStatus(first);

    expect(second.history.length, 2);
    expect(
      second.history.time.last,
      DateTime.parse('2026-06-01T12:00:05Z').millisecondsSinceEpoch,
    );
    expect(second.history.cpu.toList(), [22.5, closeTo(37.5, 0.1)]);
    expect(second.history.netRx.toList(), [1024.0, closeTo(1000.0, 0.1)]);
    expect(second.history.netTx.toList(), [512.0, closeTo(500.0, 0.1)]);
  });

  test('fetchHistory maps all fields, picks busiest GPU, and handles empty nested lists', () async {
    final source = await openSource();
    addTearDown(source.close);

    final samples = await source.fetchHistory(minutes: 30, maxPoints: 50);
    expect(lastHistoryQuery, contains('minutes=30'));
    expect(samples, hasLength(2));

    final first = samples[0];
    expect(
      first.timeMs,
      DateTime.parse('2026-06-01T11:55:00Z').millisecondsSinceEpoch,
    );
    expect(first.cpu, 22.5);
    expect(first.mem, 40.0);
    expect(first.swap, 5.0);
    expect(first.disk, 60.0);
    expect(first.netRx, 1024.0);
    expect(first.netTx, 512.0);
    expect(first.diskRead, 100.0);
    expect(first.diskWrite, 200.0);
    expect(first.temp, 48.5);
    expect(first.battery, 88.0);
    expect(first.gpu, 82.5);
    expect(first.temps, {'coretemp': 48.5});
    expect(first.netRxs, {'eth0': 1024.0});
    expect(first.netTxs, {'eth0': 512.0});
    expect(first.mounts, hasLength(1));
    expect(first.mounts!.single.mount, '/');
    expect(first.gpus, hasLength(2));

    final second = samples[1];
    expect(second.timeMs, 0);
    expect(second.gpu, isNull);
    expect(second.temps, isNull);
    expect(second.netRxs, isNull);
    expect(second.netTxs, isNull);
    expect(second.mounts, isNull);
    expect(second.gpus, isNull);
  });

  test('capabilities forwards agent capabilities and exec is initialized', () async {
    final source = await openSource();
    addTearDown(source.close);

    final caps = await source.capabilities();
    expect(caps.platform, SystemType.linux);
    expect(caps.version, '1.2.3');
    expect(source.exec, isNotNull);
  });

  test(
    'lastSampleAt prevents false staleness after baseline poll + seeded history and detects frozen agent timestamps',
    () async {
      var now = DateTime.utc(2026, 6, 1, 12, 1, 0);
      final source = await openSource(clock: () => now);
      addTearDown(source.close);

      // Poll #1 has a skewed remote timestamp and awaits counter baseline.
      final first = await source.fetchStatus(InitStatus.status);
      expect(first.history.isEmpty, isTrue);
      expect(first.lastSampleAt, now);

      // Seed older agent history (from 6 minutes earlier).
      final seeded = await source.fetchHistory(minutes: 30, maxPoints: 50);
      first.history.seed([seeded.first]);
      expect(
        serverStaleSince(ServerState(spi: source.spi, status: first), now: now),
        isNull,
      );

      // Polling again while the agent returns the exact same instant (even
      // formatted differently as +00:00 instead of Z) does not advance
      // lastSampleAt, so a frozen collector turns stale after 30s.
      metricsBody = {
        ...metricsBody,
        'timestamp': '2026-06-01T12:00:00+00:00',
      };
      now = now.add(const Duration(seconds: 35));
      final frozen = await source.fetchStatus(first);
      expect(frozen.lastSampleAt, DateTime.utc(2026, 6, 1, 12, 1, 0));
      expect(
        serverStaleSince(
          ServerState(spi: source.spi, status: frozen),
          now: now,
        ),
        DateTime.utc(2026, 6, 1, 12, 1, 0),
      );

      // Once the agent advances its timestamp (even still behind local clock),
      // lastSampleAt advances and staleness clears.
      metricsBody = {
        ...metricsBody,
        'timestamp': '2026-06-01T12:00:05Z',
        'network': {'rx_bytes': 6024, 'tx_bytes': 3012},
      };
      final recovered = await source.fetchStatus(frozen);
      expect(recovered.lastSampleAt, now);
      expect(
        serverStaleSince(
          ServerState(spi: source.spi, status: recovered),
          now: now,
        ),
        isNull,
      );

      // Non-empty unparseable timestamps fall back to receipt time instead of
      // being mistaken for a frozen collector.
      now = now.add(const Duration(seconds: 40));
      metricsBody = {
        ...metricsBody,
        'timestamp': 'not-a-timestamp',
      };
      final unparseable1 = await source.fetchStatus(recovered);
      expect(unparseable1.lastSampleAt, now);
      now = now.add(const Duration(seconds: 40));
      final unparseable2 = await source.fetchStatus(unparseable1);
      expect(unparseable2.lastSampleAt, now);
    },
  );
}
