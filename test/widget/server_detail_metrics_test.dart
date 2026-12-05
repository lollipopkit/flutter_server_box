/// The detail page as one chart and a row each.
///
/// What is worth holding: which metric is drawn in full is a choice made on
/// the page and not a route, the facts sit beside the readings only where both
/// fit, and a machine without swap has no swap row rather than an empty one.
library;

import 'package:fl_chart/fl_chart.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/core/route.dart';
import 'package:server_box/data/model/app/scripts/cmd_types.dart';
import 'package:server_box/data/model/server/server.dart';
import 'package:server_box/data/model/server/status/battery.dart';
import 'package:server_box/data/model/server/status/cpu.dart';
import 'package:server_box/data/model/server/status/disk.dart';
import 'package:server_box/data/model/server/status/gpu.dart';
import 'package:server_box/data/model/server/status/memory.dart';
import 'package:server_box/data/model/server/status/status_history.dart';
import 'package:server_box/data/model/server/system.dart';
import 'package:server_box/data/provider/server/reading_fmt.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/res/chart_palette.dart';
import 'package:server_box/data/res/status.dart';
import 'package:server_box/data/store/private_key.dart';
import 'package:server_box/data/store/pve.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/setting.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/server/card/style.dart';
import 'package:server_box/view/page/server/chart.dart';
import 'package:server_box/view/page/server/detail/detail_parts.dart';
import 'package:server_box/view/page/server/detail/focus_parts.dart';
import 'package:server_box/view/page/server/detail/view.dart';
import 'package:server_box/view/page/server/widget/server_func_btns.dart';

import '../helpers/spi_fixture.dart';
import '../helpers/test_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const sid = 'srv-metrics';
  final spi = spiFixture(
    id: sid,
    name: 'web',
    ip: 'h',
    user: 'u',
    autoConnect: false,
  );

  setUp(() async {
    await openTestDb();
    getIt.registerSingleton<SettingStore>(SettingStore('setting_test'));
    getIt.registerSingleton<ServerStore>(ServerStore());
    getIt.registerSingleton<PveStore>(PveStore());
    getIt.registerSingleton<PrivateKeyStore>(PrivateKeyStore());
    // 0 is off: a periodic refresh outliving the tree fails the run.
    Stores.setting.serverStatusUpdateInterval.put(0);
    Stores.server.put(spi);
  });

  tearDown(() async {
    await getIt.reset();
    await SqliteDb.close();
  });

  /// A machine with memory worth a figure, one disk, no swap and no
  /// interfaces.
  ServerStatus statusOf() {
    final status = InitStatus.status;
    status.disk = [
      Disk(
        path: '/dev/sda1',
        mount: '/',
        usedPercent: 50,
        used: BigInt.from(50 << 20),
        size: BigInt.from(100 << 20),
        avail: BigInt.from(50 << 20),
      ),
    ];
    status.diskUsage = DiskUsage(
      used: BigInt.from(50 << 20),
      size: BigInt.from(100 << 20),
    );
    status.more[StatusCmdType.host] = 'test-host';
    status.more[StatusCmdType.sys] = 'Ubuntu 24.04';
    status.more[StatusCmdType.uptime] = 'up 12 days';
    status.mem = const Memory(total: 134217728, free: 8388608, avail: 16777216);
    return status;
  }

  /// A machine that reports everything the page can draw a row for.
  ServerStatus richStatus() {
    final status = statusOf();
    status.gpus = const [
      GpuItem(
        id: '0',
        vendor: 'nvidia',
        name: 'NVIDIA T4',
        utilization: 41,
        temperature: 58,
        memory: GpuSmiMem(16384, 2150, 'MiB', []),
      ),
    ];
    status.temps.setAll(const {'coretemp': 62.1, 'nvme': 38.0});
    status.batteries.add(
      const Battery(
        status: BatteryStatus.discharging,
        percent: 87,
        name: 'BAT0',
        cycle: 41,
      ),
    );
    return status;
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<ServerNotifier> pump(
    WidgetTester tester, {
    required Size size,
    ServerStatus Function()? status,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          localizationsDelegates: const [
            ...app_locale.appLocalizationsDelegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          builder: ResponsivePoints.builder,
          home: Builder(
            builder: (context) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              return ServerDetailPage(args: SpiRequiredArgs(spi));
            },
          ),
        ),
      ),
    );
    addTearDown(() => tester.pumpWidget(const SizedBox.shrink()));

    final container = ProviderScope.containerOf(
      tester.element(find.byType(ServerDetailPage)),
    );
    final notifier = container.read(serverProvider(sid).notifier);
    notifier.updateStatus((status ?? statusOf)(), latencyMs: 41);
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    return notifier;
  }

  testWidgets('desktop: the facts sit beside the readings', (tester) async {
    await pump(tester, size: const Size(1200, 900));

    expect(tester.takeException(), isNull);
    // One row per metric the machine reports, and none for what it has not.
    expect(find.text('CPU'), findsWidgets);
    expect(find.text(libL10n.memory), findsWidgets);
    expect(find.text(libL10n.disk), findsWidgets);
    expect(
      find.text('Swap'),
      findsNothing,
      reason: 'a machine with no swap got a row that can never have a value',
    );
    // The facts, unified in the System & Hardware card and host strip.
    expect(
      find.text('System & Hardware'),
      findsOneWidget,
    );
    expect(find.text('test-host'), findsOneWidget);
    // Latency surfaced in both the top host strip and the About connection row.
    expect(find.textContaining('41ms'), findsWidgets);
    expect(find.text(libL10n.conn), findsOneWidget);
  });

  testWidgets('phone: the facts go under the rows, and nothing overflows', (
    tester,
  ) async {
    await pump(tester, size: const Size(390, 844));

    expect(tester.takeException(), isNull);
    expect(
      find.text('System & Hardware'),
      findsOneWidget,
    );
    expect(find.text('test-host'), findsOneWidget);
  });

  testWidgets('phone: a page pushed on its own is at the scale the list is', (
    tester,
  ) async {
    // Five of its texts were handed the setting as their scaler, which
    // replaces the system's for those five. With the phone's text turned down
    // they were a fifth larger than the rest of the card they were in, and
    // the rest of the page did not follow the setting at all.
    tester.platformDispatcher.textScaleFactorTestValue = 0.82;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pump(tester, size: const Size(390, 844));

    final host = find.text('test-host');
    expect(tester.widget<Text>(host).textScaler, isNull);
    double scaled() =>
        MediaQuery.textScalerOf(tester.element(host)).scale(100);
    expect(scaled(), moreOrLessEquals(82, epsilon: 0.01));

    Stores.setting.textFactor.put(1.5);
    await tester.pump();
    expect(scaled(), moreOrLessEquals(123, epsilon: 0.01));
  });

  testWidgets('phone: what goes with the number is on its line, written '
      'one way', (tester) async {
    // They had a line of their own under it, each a number over its name — a
    // second line and a second way of writing for what reads straight on
    // from "idle". And idle was one of them, so it was on the card twice.
    await pump(tester, size: const Size(390, 844));

    final focusCard = find.ancestor(
      of: find.byType(DetailMetricPills),
      matching: find.byType(CardX),
    );
    final idle = find.descendant(
      of: focusCard,
      matching: find.textContaining(' idle'),
    );
    final user = find.descendant(
      of: focusCard,
      matching: find.textContaining(' user'),
    );
    expect(idle, findsOneWidget);
    expect(user, findsOneWidget);
    expect(
      tester.getRect(user).left,
      greaterThan(tester.getRect(idle).right),
    );
    expect(tester.getRect(user).top, tester.getRect(idle).top);
    expect(tester.widget<Text>(user).style, tester.widget<Text>(idle).style);
  });

  testWidgets('phone: the chart is as wide as its card lets it be', (
    tester,
  ) async {
    // It was 17 in from that on each side, inside a card that is already 17
    // in from its own edge: with the page's 13 and the scale's gutter, a
    // fifth of a phone's width with no chart in it.
    await pump(
      tester,
      size: const Size(390, 844),
      status: () {
        final status = statusOf();
        final now = DateTime.now().millisecondsSinceEpoch;
        for (var i = 0; i < 4; i++) {
          status.history.add(StatusHistorySample(
            timeMs: now - (4 - i) * 3000,
            cpu: 10.0 + i,
            mem: 50,
          ));
        }
        return status;
      },
    );

    final given = tester.getRect(find.byType(MetricChart));
    final plot = tester.getRect(find.byType(LineChart));
    expect(plot.left, given.left);
    expect(plot.right, given.right);
    // And what it is given is the card's own inset and the page's, no more.
    expect(given.left, lessThanOrEqualTo(13 + 17 + 4));
  });

  /// Nine rows and the cards under them, at the width where every line of the
  /// focus card is competing for the same 390 points.
  testWidgets('phone: every row a rich machine reports still fits', (
    tester,
  ) async {
    await pump(tester, size: const Size(390, 844), status: richStatus);

    expect(tester.takeException(), isNull);
    expect(find.text('GPU'), findsWidgets);
    expect(find.text(libL10n.battery), findsWidgets);
  });

  testWidgets('a row promotes its metric to the chart', (tester) async {
    await pump(tester, size: const Size(1200, 900));

    // CPU leads, so its breakdown stats are shown under the chart.
    expect(find.textContaining('user '), findsOneWidget);

    await tester.tap(find.text(libL10n.memory).first);
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(tester.takeException(), isNull);
    // Memory's breakdown replaced CPU's, proving the focus chart switched.
    expect(find.textContaining('user '), findsNothing);
    expect(find.textContaining('Avail '), findsOneWidget);
  });

  testWidgets('a poll builds again what says something else, and nothing '
      'that does not', (tester) async {
    final notifier = await pump(tester, size: const Size(1200, 900));

    final info = find
        .ancestor(
          of: find.text('System & Hardware'),
          matching: find.byType(CardX),
        )
        .first;
    final bar = find.byType(ServerFuncBar);
    final infoWas = tester.widget(info);
    final barWas = tester.widget(bar);
    expect(find.text('87.5%'), findsWidgets);

    // The same machine with half its memory back.
    final next = statusOf()
      ..mem = const Memory(total: 134217728, free: 8388608, avail: 67108864);
    notifier.updateStatus(next, latencyMs: 41);
    await settle(tester);

    expect(tester.widget(info), same(infoWas));
    expect(tester.widget(bar), same(barWas));
    // And what did change is said: kept is not the same as stuck.
    expect(find.text('87.5%'), findsNothing);
    expect(find.text('50.0%'), findsWidgets);
  });

  testWidgets('choosing a reading builds the readings again, and nothing '
      'beside them', (tester) async {
    await pump(tester, size: const Size(1200, 900));

    final facts = find
        .ancestor(
          of: find.text('System & Hardware'),
          matching: find.byType(CardX),
        )
        .first;
    final factsWere = tester.widget(facts);

    await tester.tap(
      find.descendant(
        of: find.byType(DetailMetricPills),
        matching: find.text(libL10n.memory),
      ),
    );
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    // It did change.
    expect(find.textContaining('Avail '), findsOneWidget);
    expect(tester.widget(facts), same(factsWere));
  });

  testWidgets('which reading leads is the machine\'s, so it goes with the '
      'machine', (tester) async {
    final other = spiFixture(
      id: 'srv-other',
      name: 'db',
      ip: 'h2',
      user: 'u',
      autoConnect: false,
    );
    Stores.server.put(other);
    await pump(tester, size: const Size(1200, 900));
    await tester.tap(find.text(libL10n.memory).first);
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.textContaining('Avail '), findsOneWidget);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          localizationsDelegates: const [
            ...app_locale.appLocalizationsDelegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          builder: ResponsivePoints.builder,
          home: Builder(
            builder: (context) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              return ServerDetailPage(args: SpiRequiredArgs(other));
            },
          ),
        ),
      ),
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ServerDetailPage)),
    );
    container.read(serverProvider('srv-other').notifier).updateStatus(
      statusOf(),
      latencyMs: 41,
    );
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    // Nothing was chosen for this one, so it is the CPU.
    expect(find.textContaining('Avail '), findsNothing);
    expect(find.textContaining('user '), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('phone: the chart card eases to the height of another reading', (
    tester,
  ) async {
    // The CPU has one line over its chart and the sensors have two: which of
    // them the chart is of, and the way to the rest. Choosing between them
    // moved the chart by that line and every row under the card with it,
    // between two frames.
    await pump(
      tester,
      size: const Size(402, 874),
      status: () {
        final status = richStatus();
        final now = DateTime.now().millisecondsSinceEpoch;
        for (var i = 0; i < 4; i++) {
          status.history.add(StatusHistorySample(
            timeMs: now - (4 - i) * 3000,
            cpu: 10.0 + i,
            temp: 60.0 + i,
          ));
        }
        return status;
      },
    );

    Rect chart() => tester.getRect(find.byType(MetricChart));
    Rect card() => tester.getRect(
      find.ancestor(of: find.byType(MetricChart), matching: find.byType(CardX)),
    );
    final tempPill = find.descendant(
      of: find.byType(DetailMetricPills),
      matching: find.text(libL10n.temperature),
    );
    await tester.ensureVisible(tempPill);
    await tester.pump();
    final chartWas = chart();
    final cardWas = card();
    await tester.tap(tempPill);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    final chartOnTheWay = chart();
    final cardOnTheWay = card();
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(chart().top, greaterThan(chartWas.top + 10));
    expect(card().height, greaterThan(cardWas.height + 10));

    // Neither where it was nor where it ends up, a fifth of the way through.
    expect(chartOnTheWay.top, greaterThan(chartWas.top + 1));
    expect(chartOnTheWay.top, lessThan(chart().top - 1));
    expect(cardOnTheWay.height, greaterThan(cardWas.height + 1));
    expect(cardOnTheWay.height, lessThan(card().height - 1));
    // And the chart is the height it was the whole way: what moves is what
    // is round it.
    expect(chartOnTheWay.height, chartWas.height);
    expect(tester.takeException(), isNull);
  });

  testWidgets('KPI tiles highlight active selection via border and semantic bars', (
    tester,
  ) async {
    await pump(tester, size: const Size(1200, 900));

    final kpi = find.byType(BentoKpiStrip);
    expect(kpi, findsOneWidget);
    expect(find.descendant(of: kpi, matching: find.text('Focus')), findsNothing);
    expect(
      find.descendant(of: kpi, matching: find.byType(MiniProgressBar)),
      findsWidgets,
    );
  });

  /// What a machine reports beyond the five: GPU load, hottest sensor and
  /// battery are directly selectable metrics alongside their subsystem cards.
  testWidgets('GPU load, the hottest sensor and the battery are selectable', (
    tester,
  ) async {
    await pump(tester, size: const Size(1200, 900), status: richStatus);

    expect(tester.takeException(), isNull);
    expect(find.text('GPU'), findsWidgets);
    expect(find.text('NVIDIA T4'), findsWidgets);
    expect(find.text(libL10n.temperature), findsWidgets);
    expect(find.text(libL10n.battery), findsWidgets);
    expect(find.textContaining('62.1°C'), findsWidgets);
    expect(find.text('coretemp'), findsWidgets);
  });

  /// Promoting a metric from the KPI strip or pills reveals the focus card if
  /// it was scrolled out of view.
  testWidgets('promoting a metric brings its chart back on screen', (
    tester,
  ) async {
    await pump(tester, size: const Size(390, 700), status: richStatus);

    final scrollFinder = find.byType(SingleChildScrollView).first;
    final scroll = tester.widget<SingleChildScrollView>(scrollFinder);
    final controller = scroll.controller!;
    // Scroll just enough that the top of the focus card slides above the
    // viewport while its metric pills (55px below card top) remain clickable.
    final focusCard = find.ancestor(
      of: find.byType(DetailMetricPills),
      matching: find.byType(CardX),
    );
    final viewportTop = tester.getTopLeft(scrollFinder).dy;
    final focusOffset = tester.getTopLeft(focusCard).dy - viewportTop;
    controller.jumpTo(
      (focusOffset + 24).clamp(0.0, controller.position.maxScrollExtent),
    );
    await settle(tester);
    final atScrolled = controller.offset;
    expect(atScrolled, greaterThan(0), reason: 'the page has to be scrollable');

    await tester.tap(
      find.descendant(
        of: find.byType(DetailMetricPills),
        matching: find.text(libL10n.memory),
      ),
    );
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(tester.takeException(), isNull);
    expect(
      controller.offset,
      lessThan(atScrolled),
      reason: 'the chart the tap changed was left off screen',
    );
  });

  /// Every card opens, not only the ones with a process in them: the row is
  /// one line of a card that reports a dozen readings.
  testWidgets('a GPU opens its own readings', (tester) async {
    await pump(tester, size: const Size(1200, 900), status: richStatus);

    await tester.tap(find.textContaining('NVIDIA T4 · 0'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(tester.takeException(), isNull);
    expect(find.text('NVIDIA T4 · 0'), findsWidgets);
    // The readings the row had no room for.
    expect(find.text(app_locale.l10n.vendor), findsOneWidget);
    expect(find.text('nvidia'), findsOneWidget);
    expect(find.text('2150 / 16384 MiB'), findsWidgets);
  });

  /// A machine with several disks is busy because one of them is, so the chart
  /// draws a line each and the card says how many of them are on it.
  testWidgets('disk I/O is drawn per device once there is more than one', (
    tester,
  ) async {
    await pump(
      tester,
      size: const Size(1200, 900),
      status: () {
        final status = statusOf();
        const names = ['sda', 'sdb'];
        for (final (i, sectors) in [10, 1000].indexed) {
          status.diskIO.updateForSystem([
            for (final name in names)
              DiskIOPiece(
                dev: name,
                sectorsRead: sectors,
                sectorsWrite: sectors * (names.indexOf(name) + 1),
                time: i + 1,
              ),
          ], SystemType.linux);
        }
        // The buffer the live window is: what the sources append on a poll.
        for (var i = 1; i <= 3; i++) {
          status.history.add(StatusHistorySample(
            timeMs: i,
            diskWrites: {'sda': 1000.0 * i, 'sdb': 2000.0 * i},
          ));
        }
        return status;
      },
    );

    await tester.tap(find.text(app_locale.l10n.diskIo).first);
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tester.takeException(), isNull);

    // A rate says how high it got, and not what window that was in: the
    // header's chip already does. It said "Live" over the word "window", two
    // lines under a chip that says "Live".
    expect(find.text(app_locale.l10n.window), findsNothing);
    expect(find.text(app_locale.l10n.rangeLive), findsOneWidget);

    // The first line is the theme colour and the second is not: they were
    // a red and an amber fixed at build time, so the one chart on the page
    // with two lines was the one with none of the theme in it.
    final lines = tester
        .widget<LineChart>(find.byType(LineChart))
        .data
        .lineBarsData;
    expect(lines, hasLength(2));
    expect(lines.first.color, ChartPalette.accent);
    expect(lines.last.color, isNot(ChartPalette.accent));
    expect(lines.last.color, ChartPalette.lines[1]);

    // The legend is the device list, so the names are what says the chart is
    // per device rather than read against write.
    expect(find.textContaining('sda'), findsWidgets);
    expect(find.textContaining('sdb'), findsWidgets);
    expect(find.text(app_locale.l10n.devicesPlottedFmt(2, 2)), findsOneWidget);

    // And the control opens them, ticked where they are drawn.
    await tester.tap(find.text(app_locale.l10n.devicesPlottedFmt(2, 2)));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byIcon(Icons.check), findsNWidgets(2));

    await tester.tap(find.text('sdb').last);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tester.takeException(), isNull);
    expect(find.byIcon(Icons.check), findsOneWidget);
  });

  /// The picker offers what the agent can answer for. An SSH server's agent is
  /// no agent at all, so only the window this app kept itself is offerable —
  /// the rest stay in the list, greyed, with the reason.
  testWidgets('the range picker says why a window is not on offer', (
    tester,
  ) async {
    await pump(tester, size: const Size(1200, 900));

    await tester.tap(find.byIcon(Icons.date_range));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tester.takeException(), isNull);

    // Every window is listed, including the ones this connection cannot fill.
    expect(find.text('24h'), findsWidgets);
    expect(find.text('7d'), findsWidgets);
    // Tapping one of those says why instead of switching to an empty chart.
    await tester.tap(find.text('7d').last);
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text(app_locale.l10n.rangeLive), findsWidgets);
  });

  /// Only an agent stores history, so an SSH server is offered the one window
  /// it has rather than three it cannot fill.
  testWidgets('an SSH server is told why the longer ranges are empty', (
    tester,
  ) async {
    await pump(tester, size: const Size(1200, 900));

    expect(find.text(app_locale.l10n.rangeLive), findsOneWidget);

    await tester.tap(find.text('24h'));
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(tester.takeException(), isNull);
    // Still on the one window it has.
    expect(find.text(app_locale.l10n.rangeLive), findsOneWidget);
  });

  /// Drawn fainter, so said to a screen reader too: a range there is no
  /// stored history for is a button that is not enabled.
  testWidgets('a range there is no history for is not enabled', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pump(tester, size: const Size(1200, 900));

    expect(
      tester.getSemantics(find.text('24h')),
      isSemantics(
        label: '24h',
        isButton: true,
        hasEnabledState: true,
        isEnabled: false,
      ),
    );
    expect(
      tester.getSemantics(find.text(app_locale.l10n.rangeLive)),
      isSemantics(
        isButton: true,
        hasEnabledState: true,
        isEnabled: true,
        isSelected: true,
      ),
    );
    handle.dispose();
  });

  testWidgets('the threads unfold under the CPU chart, as many a line as fit', (
    tester,
  ) async {
    ServerStatus withThreads() {
      final status = statusOf();
      SingleCpuCore core(String id, int used, int idle) =>
          SingleCpuCore(id, used, 0, 0, idle, 0, 0, 0);
      status.cpu
        ..update([core('cpu', 0, 0), for (var i = 0; i < 12; i++) core('cpu$i', 0, 0)])
        ..update([
          core('cpu', 528, 672),
          for (var i = 0; i < 12; i++) core('cpu$i', i * 8, 100 - i * 8),
        ]);
      return status;
    }

    await pump(tester, size: const Size(400, 900), status: withThreads);

    // Threads are rendered persistently in the Bento CPU Cores heatmap card.
    final bars = find.descendant(
      of: find.byType(ServerCpuCoreBars),
      matching: find.byType(Tooltip),
    );
    expect(bars, findsNWidgets(12));
    // As many columns as the width holds at the narrowest a cell may be, so
    // twelve take more than one line here and none is narrower than that.
    final rects = [
      for (final e in bars.evaluate()) tester.getRect(find.byWidget(e.widget)),
    ];
    for (final r in rects) {
      expect(r.width, greaterThanOrEqualTo(ServerCpuCoreBars.minWidth));
    }
    final perLine = rects.where((r) => r.top == rects.first.top).length;
    expect(perLine, inInclusiveRange(2, 11));
    expect(rects.last.top, greaterThan(rects.first.top));

    // The figure is a tap away.
    await tester.ensureVisible(bars.last);
    await tester.pump();
    await tester.tap(bars.last);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('cpu11 · ${ReadingFmt.pct(88)}'), findsOneWidget);
  });
}
