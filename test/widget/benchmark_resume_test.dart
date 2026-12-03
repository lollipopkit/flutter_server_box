/// Opening the benchmark page while a run is already going.
///
/// The whole point of detaching a run is that the app can be closed and come
/// back to it, so this is a first-class state — and it was the one state no
/// test covered. `build` starts polling a run it finds in storage, and doing
/// that by reading `state` threw `Tried to read the state of an uninitialized
/// provider` and took the page down with it. Nothing else exercised it: with no
/// active run, `build` never reached that line.
library;

import 'dart:convert';
import 'dart:io';

import 'package:fl_chart/fl_chart.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/route.dart';
import 'package:server_box/data/model/server/benchmark/benchmark_run.dart';
import 'package:server_box/data/model/server/benchmark/yabs_options.dart';
import 'package:server_box/data/model/server/server_exec.dart';
import 'package:server_box/data/provider/benchmark.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/store/benchmark.dart';
import 'package:server_box/data/store/private_key.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/setting.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/benchmark/compare.dart';
import 'package:server_box/view/page/benchmark/history_tile.dart';
import 'package:server_box/view/page/benchmark/result.dart';
import 'package:server_box/view/page/benchmark/run.dart';
import 'package:server_box/view/page/benchmark/tab.dart';

import '../helpers/rust_lib_helper.dart';
import '../helpers/spi_fixture.dart';
import '../helpers/test_db.dart';

void main() {
  setUpAll(initRustLibForTest);

  TestWidgetsFlutterBinding.ensureInitialized();

  const sid = 'srv-resume-1';
  final spi = spiFixture(
    id: sid,
    name: 'web',
    ip: 'h',
    user: 'u',
    autoConnect: false,
  );
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('server-box-resume-');
    await openTestDb();
    getIt.registerSingleton<SettingStore>(SettingStore('setting_test'));
    getIt.registerSingleton<ServerStore>(ServerStore());
    getIt.registerSingleton<BenchmarkStore>(BenchmarkStore());
    getIt.registerSingleton<PrivateKeyStore>(PrivateKeyStore());
    Stores.setting.serverStatusUpdateInterval.put(0);
    Stores.server.put(spi);
  });

  tearDown(() async {
    await getIt.reset();
    await SqliteDb.close();
    await tempDir.delete(recursive: true);
  });

  /// A run in flight, as one left behind by an earlier launch of the app.
  BenchmarkRun seedRunning({String log = '', DateTime? startedAt}) {
    final run = BenchmarkRun(
      id: 'bench_resume',
      serverId: sid,
      startedAt: startedAt ?? DateTime.now(),
      status: BenchmarkStatus.running,
      options: const YabsOptions(),
      runDir: '/tmp/x/.server_box_bench',
      log: log,
    );
    Stores.benchmark.put(run);
    return run;
  }

  /// A server that refuses to hand out a connection.
  ///
  /// Opening the page starts a poll — that is the behaviour under test — and a
  /// poll asks for one. Left alone, `ensureExec` opens a real socket, and a
  /// `testWidgets` body runs in a fake-async zone where real I/O completes on a
  /// callback that zone never pumps: the connect timeout then sits pending and
  /// the test fails with "a Timer is still pending" for a reason that has
  /// nothing to do with the page.
  ///
  /// Refusing is also the honest shape. A resumed run polls a server that may
  /// well be unreachable, and the runner is supposed to keep the record and try
  /// again rather than fail the benchmark.
  Future<void> pump(
    WidgetTester tester,
    Widget home, {
    Size size = const Size(1200, 2400),
  }) async {
    // The view, not `setSurfaceSize`: the split decision is a `MediaQuery`
    // question, and `setSurfaceSize` changes layout without changing what
    // `MediaQuery` reports — so a "phone" written that way exercises the
    // desktop layout.
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          serverProvider(sid).overrideWith(_OfflineServerNotifier.new),
        ],
        child: MaterialApp(
          localizationsDelegates: const [
            ...appLocalizationsDelegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          builder: ResponsivePoints.builder,
          home: home,
        ),
      ),
    );
    // Never `pumpAndSettle`: the page holds a one-second clock and the runner
    // re-arms a poll timer, so nothing here ever settles.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  /// Tears the tree down inside the test body, not from `addTearDown`.
  ///
  /// The binding checks for pending timers at the end of the body, and
  /// `addTearDown` callbacks run after that — so disposing there leaves the
  /// runner's poll timer and the page's clock still armed when the check runs.
  /// Both are cancelled on dispose; this is what makes dispose happen in time.
  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  }

  testWidgets('the page opens on a run that was already going', (tester) async {
    seedRunning();

    await pump(tester, const BenchmarkTabPage());

    expect(
      tester.takeException(),
      isNull,
      reason: 'building the page threw with a run in flight',
    );
    // The running card, not the configuration form: there is a run to show.
    expect(find.text(libL10n.stop), findsOneWidget);
    expect(find.text(libL10n.start), findsNothing);
    await close(tester);
  });

  testWidgets('an empty log does not claim a phase it cannot know', (
    tester,
  ) async {
    // The label came from the log's section headers, and an empty log fell
    // through to the first of them — so a run that had printed nothing at all
    // announced that it was reading system information.
    seedRunning();

    await pump(tester, const BenchmarkTabPage());

    expect(find.text(l10n.benchmarkPhaseStarting), findsOneWidget);
    expect(find.text(l10n.benchmarkPhaseSystem), findsNothing);
    await close(tester);
  });

  testWidgets('once there is output, the phase comes from it', (tester) async {
    seedRunning(log: 'Basic System Information:\nfio Disk Speed Tests (...):\n');

    await pump(tester, const BenchmarkTabPage());

    expect(find.text(l10n.benchmarkPhaseDisk), findsOneWidget);
    await close(tester);
  });

  testWidgets('a long silence is explained rather than left blank', (
    tester,
  ) async {
    seedRunning(
      startedAt: DateTime.now().subtract(const Duration(minutes: 5)),
    );

    await pump(tester, const BenchmarkTabPage());

    expect(find.text(l10n.benchmarkNoOutputYet), findsOneWidget);
    await close(tester);
  });

  testWidgets('a poll that cannot reach the server says so', (tester) async {
    // The override makes every poll fail, which is the situation this is about:
    // the run is untouched — it is in its own session on the far side — so the
    // record stays `running` forever and the card would otherwise show nothing
    // but a spinner, however long the server had been unreachable.
    seedRunning();

    await pump(tester, const BenchmarkTabPage());
    // Past the first poll and its retry.
    await tester.pump(const Duration(seconds: 4));

    expect(find.textContaining('offline'), findsOneWidget);
    // Still running, and still stoppable: a failed poll is not a failed run.
    expect(find.text(libL10n.stop), findsOneWidget);
    await close(tester);
  });

  testWidgets('both columns are drawn, and neither throws', (tester) async {
    // The tab is a two-column layout, and its detail is built inside the pane's
    // own `Builder` — a different element from the page's. `ref.watch` and
    // `ref.listen` are illegal there, and illegal loudly: the first version
    // threw on every frame that had a detail to draw, which is every frame.
    seedRunning();

    await pump(tester, const BenchmarkTabPage());

    expect(tester.takeException(), isNull);
    // Left: the history, naming the machine. Right: that machine's run.
    expect(find.text('web'), findsWidgets);
    expect(find.text(libL10n.stop), findsOneWidget);
    await close(tester);
  });

  testWidgets('the play button asks which machine, in a sheet', (tester) async {
    // The picker used to be a card above the history, which spent a permanent
    // row on a question answered once per run.
    seedRunning();

    await pump(tester, const BenchmarkTabPage());
    await tester.tap(find.byIcon(Icons.play_arrow));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(tester.takeException(), isNull);
    // The shared picker: search, tags and the arrangement the user made. Two
    // search icons now — the column's own bar button and the sheet's field.
    expect(find.text('web'), findsWidgets);
    expect(find.byIcon(Icons.search), findsWidgets);
    await close(tester);
  });

  testWidgets('tapping a past run shows it beside the list', (tester) async {
    final run = seedRunning();
    Stores.benchmark.put(
      run.copyWith(status: BenchmarkStatus.completed, exitCode: 0),
    );

    await pump(tester, const BenchmarkTabPage());
    await tester.tap(find.byType(BenchmarkHistoryTile).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(tester.takeException(), isNull);
    // The result took the right column; the list is still there beside it.
    expect(find.byType(BenchmarkHistoryTile), findsWidgets);
    expect(find.text(l10n.benchmarkRawLog), findsWidgets);
    await close(tester);
  });

  testWidgets('the run column has no back button, a result does', (
    tester,
  ) async {
    // `CustomAppBar` supplies one at the root of a detail pane, wired to
    // `onCloseDetail`. For a result that is right. For the run column it is
    // not: that column *is* the root, so the button had nowhere to go and did
    // nothing at all when pressed.
    final run = seedRunning();
    Stores.benchmark.put(
      run.copyWith(status: BenchmarkStatus.completed, exitCode: 0),
    );

    await pump(tester, const BenchmarkTabPage());
    expect(find.byType(BackButton), findsNothing);

    await tester.tap(find.byType(BenchmarkHistoryTile).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(BackButton), findsOneWidget);

    // And it goes back to the run column rather than nowhere. Pumped past the
    // transition: the page on its way out is still in the tree, back button and
    // all, for as long as it is animating.
    await tester.tap(find.byType(BackButton));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(BackButton), findsNothing);
    expect(find.text(libL10n.start), findsOneWidget);
    await close(tester);
  });

  testWidgets('leaving a result is a way back, not a way in', (tester) async {
    // `NestedNavigator` reads `rootId` becoming null as the detail closing, and
    // animates it as a way back. Keying it on the selected machine as well made
    // every return a non-null id replacing another non-null id — a way *in* —
    // so the result slid off the wrong edge. Asserted on the contract rather
    // than on the animation, which is the library's to run.
    final run = seedRunning();
    Stores.benchmark.put(
      run.copyWith(status: BenchmarkStatus.completed, exitCode: 0),
    );

    await pump(tester, const BenchmarkTabPage());
    AdaptivePanes panes() =>
        tester.widget<AdaptivePanes>(find.byType(AdaptivePanes));

    expect(
      panes().detailId,
      isNull,
      reason: 'the run column is the root, so there is nothing to go back from',
    );

    await tester.tap(find.byType(BenchmarkHistoryTile).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(panes().detailId, run.id);
    await close(tester);
  });

  testWidgets('the bar searches the history by machine', (tester) async {
    // A second server, so filtering has something to filter out.
    final other = spiFixture(
      id: 'srv-resume-2',
      name: 'db',
      ip: 'h2',
      user: 'u',
      autoConnect: false,
    );
    Stores.server.put(other);
    seedRunning();
    Stores.benchmark.put(
      BenchmarkRun(
        id: 'bench_other',
        serverId: other.id,
        startedAt: DateTime.now(),
        status: BenchmarkStatus.completed,
        options: const YabsOptions(),
        runDir: '/tmp/y/.server_box_bench',
        exitCode: 0,
      ),
    );

    await pump(tester, const BenchmarkTabPage());
    expect(find.byType(BenchmarkHistoryTile), findsNWidgets(2));

    // The bar becomes the field rather than a second control appearing, which
    // is how every other tab that searches behaves.
    await tester.tap(find.byIcon(Icons.search));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.enterText(find.byType(TextField).first, 'db');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(BenchmarkHistoryTile), findsOneWidget);
    expect(find.text('db'), findsWidgets);
    await close(tester);
  });

  testWidgets('a history row says how long ago, not when', (tester) async {
    seedRunning(startedAt: DateTime.now().subtract(const Duration(days: 3)));

    await pump(tester, const BenchmarkTabPage());

    expect(
      find.text(libL10n.agoFmt(libL10n.durationDays(3))),
      findsOneWidget,
    );
    // The timestamp is gone from the row.
    expect(find.textContaining(RegExp(r'\d{4}-\d{2}-\d{2}')), findsNothing);
    await close(tester);
  });

  testWidgets('a narrow window opens on the run, not the history', (
    tester,
  ) async {
    // A tab called Benchmark is opened to start one. With one column the
    // history is not what somebody came for — and when it *was* the single
    // column, there was no way to reach the run at all.
    await pump(tester, const BenchmarkTabPage(), size: const Size(420, 900));

    expect(tester.takeException(), isNull);
    expect(find.text(libL10n.start), findsOneWidget);
    expect(find.byType(BenchmarkHistoryTile), findsNothing);
    await close(tester);
  });

  testWidgets('a narrow window reaches the history from the bar', (
    tester,
  ) async {
    final run = seedRunning();
    Stores.benchmark.put(
      run.copyWith(status: BenchmarkStatus.completed, exitCode: 0),
    );

    await pump(tester, const BenchmarkTabPage(), size: const Size(420, 900));
    await tester.tap(find.byIcon(Icons.history));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(BenchmarkHistoryTile), findsOneWidget);

    // And a row there opens the result as a page, with the sheet gone rather
    // than left on top of it.
    await tester.tap(find.byType(BenchmarkHistoryTile).first);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(tester.takeException(), isNull);
    expect(find.text(l10n.benchmarkRawLog), findsWidgets);
    expect(find.byType(BenchmarkHistoryTile), findsNothing);
    await close(tester);
  });

  testWidgets('a narrow window can change machine from the bar', (
    tester,
  ) async {
    final other = spiFixture(
      id: 'srv-resume-3',
      name: 'db',
      ip: 'h3',
      user: 'u',
      autoConnect: false,
    );
    Stores.server.put(other);

    await pump(tester, const BenchmarkTabPage(), size: const Size(420, 900));
    // The switcher, not a swap icon: which machine is on screen, and the way
    // to the rest — the terminal tab's control, chevron and all.
    expect(find.byType(SessionSwitcherLabel), findsOneWidget);
    final chevron = find.descendant(
      of: find.byType(SessionSwitcherLabel),
      matching: find.byIcon(Icons.expand_more),
    );
    expect(chevron, findsOneWidget);
    // The chevron, not the widget's bounds: the label is `Align`ed to the
    // start inside an `Expanded`, so its box spans the bar while the ink only
    // covers the content — a tap at the centre lands on nothing.
    await tester.tap(chevron);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('db').last);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    // The picker answers once it is off the screen; the page follows after.
    await tester.pump();

    expect(tester.takeException(), isNull);
    // The same single column, now that machine's — not another copy of the run
    // stacked on top of the last one.
    expect(find.text('db'), findsWidgets);
    expect(find.text(libL10n.start), findsOneWidget);
    expect(
      find.byType(BenchmarkRunPage),
      findsOneWidget,
      reason: 'a page was pushed per machine chosen',
    );
    expect(find.byType(BackButton), findsNothing);
    await close(tester);
  });

  testWidgets('the pane follows a change of machine', (tester) async {
    // The two-column half of the test above, and the one that was missing. A
    // machine change leaves `detailId` null — that is what makes closing a
    // result read as a way back — so `NestedNavigator` mints no new page key
    // and rebuilds the run column in place. The column held its `Spi` in a
    // `late final`, so the element surviving meant the page went on naming, and
    // acting on, the machine chosen before.
    final other = spiFixture(
      id: 'srv-resume-4',
      name: 'db',
      ip: 'h4',
      user: 'u',
      autoConnect: false,
    );
    Stores.server.put(other);

    await pump(tester, const BenchmarkTabPage());
    expect(find.byType(BenchmarkRunPage), findsOneWidget);
    expect(find.text('web'), findsWidgets);

    // The list column's button, not the run form's Start: with no run in
    // flight the form is on screen beside it and carries the same icon.
    await tester.tap(
      find.descendant(
        of: find.byType(SideBarActions),
        matching: find.byIcon(Icons.play_arrow),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('db').last);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    // The picker answers once it is off the screen; the page follows after.
    await tester.pump();

    expect(tester.takeException(), isNull);
    final page = tester.widget<BenchmarkRunPage>(find.byType(BenchmarkRunPage));
    expect(
      page.args.spi.id,
      other.id,
      reason: 'the run column is still on the machine chosen before',
    );
    expect(
      find.descendant(
        of: find.byType(BenchmarkRunPage),
        matching: find.text('db'),
      ),
      findsOneWidget,
      reason: 'the column names the machine it was showing before',
    );
    await close(tester);
  });

  testWidgets('the run page reads its machine through its args, not a copy', (
    tester,
  ) async {
    // Whoever shows this keys it on `spi.id`, which a rename does not change:
    // the element and its state survive, and a `Spi` copied in at `initState`
    // would keep the old name in the bar for the life of the page. Asserted on
    // the page rather than through the tab, because the tab's own rebuild
    // trigger is a separate question — this is the part the page promises.
    // And the run it is watching outlives the edit, which is why
    // `benchmarkProvider` is keyed by the server's id and not by the `Spi`: on
    // the value, a rename built a second notifier — new `isBusy`, no error on
    // screen, poll cycle restarted — a quarter of an hour into a run.
    seedRunning();
    const key = ValueKey(sid);
    await pump(tester, BenchmarkRunPage(key: key, args: SpiRequiredArgs(spi)));
    final state = tester.state(find.byType(BenchmarkRunPage));
    final notifier = ProviderScope.containerOf(
      tester.element(find.byType(BenchmarkRunPage)),
    ).read(benchmarkProvider(sid).notifier);
    expect(find.text('web'), findsOneWidget);

    await pump(
      tester,
      BenchmarkRunPage(
        key: key,
        args: SpiRequiredArgs(spi.copyWith(name: 'web-renamed')),
      ),
    );

    expect(
      tester.state(find.byType(BenchmarkRunPage)),
      same(state),
      reason: 'the element was replaced, so this proves nothing',
    );
    expect(find.text('web-renamed'), findsOneWidget);
    expect(find.text('web'), findsNothing);
    expect(
      ProviderScope.containerOf(
        tester.element(find.byType(BenchmarkRunPage)),
      ).read(benchmarkProvider(sid).notifier),
      same(notifier),
      reason: 'the rename built a second notifier for the same machine',
    );
    // Still the running card, not the form: the run was not dropped.
    expect(find.text(libL10n.stop), findsOneWidget);
    await close(tester);
  });

  testWidgets('reading a second past run replaces the first', (tester) async {
    // Two results in the same pane. `detailId` is the run id, so this is the
    // case `NestedNavigator` does mint a fresh page key for — which is why the
    // result page needs no key of its own, and why that has to stay true.
    final first = seedRunning();
    Stores.benchmark.put(
      first.copyWith(status: BenchmarkStatus.completed, exitCode: 0),
    );
    Stores.benchmark.put(
      BenchmarkRun(
        id: 'bench_resume_2',
        serverId: sid,
        startedAt: DateTime.now().subtract(const Duration(hours: 2)),
        finishedAt: DateTime.now().subtract(const Duration(hours: 1)),
        status: BenchmarkStatus.completed,
        options: const YabsOptions(),
        runDir: '/tmp/y/.server_box_bench',
        log: 'second-run-log',
        exitCode: 0,
      ),
    );

    await pump(tester, const BenchmarkTabPage());
    expect(find.byType(BenchmarkHistoryTile), findsNWidgets(2));

    await tester.tap(find.byType(BenchmarkHistoryTile).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    var page = tester.widget<BenchmarkResultPage>(
      find.byType(BenchmarkResultPage),
    );
    expect(page.args.id, first.id, reason: 'the newest run is listed first');

    await tester.tap(find.byType(BenchmarkHistoryTile).last);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(tester.takeException(), isNull);
    page = tester.widget<BenchmarkResultPage>(
      find.byType(BenchmarkResultPage),
    );
    expect(
      page.args.id,
      'bench_resume_2',
      reason: 'the pane kept showing the run that was there before',
    );
    await close(tester);
  });

  testWidgets('a run that starts and fails inside one second still lists', (
    tester,
  ) async {
    // The history is cached and the tick decides when to re-read it. Keying
    // that on the set of machines with a run in flight is not enough: a start
    // whose first poll answers "the run directory is gone" writes the row
    // `running` and rewrites it `failed` between two ticks, so the set is empty
    // on both sides and the run would never appear.
    await pump(tester, const BenchmarkTabPage());
    expect(find.byType(BenchmarkHistoryTile), findsNothing);

    Stores.benchmark.put(
      BenchmarkRun(
        id: 'bench_fast_fail',
        serverId: sid,
        startedAt: DateTime.now(),
        finishedAt: DateTime.now(),
        status: BenchmarkStatus.failed,
        options: const YabsOptions(),
        runDir: '/tmp/z/.server_box_bench',
        error: 'The run directory is gone',
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();

    expect(find.byType(BenchmarkHistoryTile), findsOneWidget);
    await close(tester);
  });

  testWidgets('deleting a run clears it from the run form as well', (
    tester,
  ) async {
    // The delete used to go straight to the store, leaving the record in the
    // notifier's `history` — and the run form seeds its options from the newest
    // entry there, so a deleted run came back pre-filled.
    final run = seedRunning();
    Stores.benchmark.put(
      run.copyWith(status: BenchmarkStatus.completed, exitCode: 0),
    );

    await pump(tester, const BenchmarkTabPage());
    expect(find.byType(BenchmarkHistoryTile), findsOneWidget);

    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text(libL10n.ok).last);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    // The answer comes once the sheet is gone; the list redraws after it.
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.byType(BenchmarkHistoryTile), findsNothing);
    expect(
      ProviderScope.containerOf(
        tester.element(find.byType(BenchmarkRunPage)),
      ).read(benchmarkProvider(sid)).history,
      isEmpty,
      reason: 'the notifier still holds the deleted run',
    );
    await close(tester);
  });

  testWidgets('the result page shows a running run its elapsed time', (
    tester,
  ) async {
    // Reached from the history, which lists a run from the moment it starts.
    // The record handed to that page is a snapshot, so before this it had no
    // duration, no log and a status that could never change.
    final run = seedRunning(
      startedAt: DateTime.now().subtract(const Duration(minutes: 2)),
    );

    await pump(tester, BenchmarkResultPage(args: run));

    expect(tester.takeException(), isNull);
    expect(find.text(l10n.benchmarkRunning), findsOneWidget);
    expect(find.textContaining('2m'), findsWidgets);
    await close(tester);
  });

  testWidgets('the result page picks up what the poll has written since', (
    tester,
  ) async {
    final run = seedRunning();
    await pump(tester, BenchmarkResultPage(args: run));

    // What a poll does: it writes through the store rather than through the
    // page, so a page that only redrew would tick a clock over a log that never
    // filled in.
    Stores.benchmark.put(
      run.copyWith(
        status: BenchmarkStatus.completed,
        exitCode: 0,
        resultJson: json.encode({
          'version': 'v1',
          'cpu': {'model': 'Test CPU', 'cores': 4},
        }),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();

    expect(find.text('Test CPU'), findsOneWidget);
    expect(find.text(l10n.benchmarkRunning), findsNothing);
    await close(tester);
  });

  testWidgets('the disk tooltip takes the theme families, not its metrics', (
    tester,
  ) async {
    final run = seedRunning();
    await pump(tester, BenchmarkResultPage(args: run));

    Stores.benchmark.put(
      run.copyWith(
        status: BenchmarkStatus.completed,
        exitCode: 0,
        resultJson: json.encode({
          'version': 'v1',
          'fio': [
            {'bs': '4k', 'speed_r': 100, 'speed_w': 50},
          ],
        }),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();

    final chart = tester.widget<BarChart>(find.byType(BarChart));
    final tooltip = chart.data.barTouchData.touchTooltipData.getTooltipItem(
      BarChartGroupData(x: 0, barRods: [BarChartRodData(toY: 1)]),
      0,
      BarChartRodData(toY: 1),
      0,
    )!;
    expect(tooltip.text, contains('4k'));
    expect(tooltip.textStyle.fontSize, 12);
    // The label is drawn against the chart's own white, and the theme's body
    // metrics are a 14pt body's: `bodyMedium` carries a line height of 1.43
    // and a tracking of 0.25, which spread the two rows of the label apart.
    expect(tooltip.textStyle.height, isNull);
    expect(tooltip.textStyle.letterSpacing, isNull);
    await close(tester);
  });

  testWidgets('fio chart scales to peak single direction and switches to IOPS', (
    tester,
  ) async {
    final run = BenchmarkRun(
      id: 'bench_fio_scale',
      serverId: sid,
      startedAt: DateTime.now().subtract(const Duration(minutes: 10)),
      finishedAt: DateTime.now(),
      status: BenchmarkStatus.completed,
      options: const YabsOptions(),
      runDir: '/tmp/fio',
      exitCode: 0,
      resultJson: json.encode({
        'version': 'v1',
        'fio': [
          {
            'bs': '4k',
            'speed_r': 100000,
            'speed_w': 80000,
            'speed_rw': 180000,
            'iops_r': 25000,
            'iops_w': 20000,
          },
        ],
      }),
    );
    await pump(tester, BenchmarkResultPage(args: run));

    final chart = tester.widget<BarChart>(find.byType(BarChart));
    // Scaled to max(read, write) = 100 MB/s * 1.18, not total (180 MB/s).
    expect(chart.data.maxY, closeTo(1e8 * 1.18, 1));

    await tester.tap(find.text(l10n.benchmarkIops).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final iopsChart = tester.widget<BarChart>(find.byType(BarChart));
    expect(iopsChart.data.maxY, closeTo(25000 * 1.18, 1));
    await close(tester);
  });

  testWidgets('history filters by status and opens side-by-side compare', (
    tester,
  ) async {
    final other = spiFixture(
      id: 'srv-cmp-2',
      name: 'db',
      ip: 'h2',
      user: 'u',
      autoConnect: false,
    );
    Stores.server.put(other);
    final resA = json.encode({
      'fio': [
        {
          'bs': '1m',
          'speed_r': 1000000,
          'speed_w': 1000000,
          'speed_rw': 2000000,
        },
      ],
      'geekbench': [
        {'version': 6, 'single': 2000, 'multi': 6000},
      ],
    });
    final resB = json.encode({
      'fio': [
        {
          'bs': '1m',
          'speed_r': 500000,
          'speed_w': 500000,
          'speed_rw': 1000000,
        },
      ],
      'geekbench': [
        {'version': 6, 'single': 1000, 'multi': 3000},
      ],
    });
    Stores.benchmark.put(
      BenchmarkRun(
        id: 'cmp_a',
        serverId: sid,
        startedAt: DateTime.now().subtract(const Duration(hours: 1)),
        finishedAt: DateTime.now(),
        status: BenchmarkStatus.completed,
        options: const YabsOptions(),
        runDir: '/tmp/a',
        exitCode: 0,
        resultJson: resA,
      ),
    );
    Stores.benchmark.put(
      BenchmarkRun(
        id: 'cmp_b',
        serverId: other.id,
        startedAt: DateTime.now().subtract(const Duration(hours: 2)),
        finishedAt: DateTime.now(),
        status: BenchmarkStatus.completed,
        options: const YabsOptions(),
        runDir: '/tmp/b',
        exitCode: 0,
        resultJson: resB,
      ),
    );
    Stores.benchmark.put(
      BenchmarkRun(
        id: 'cmp_fail',
        serverId: sid,
        startedAt: DateTime.now().subtract(const Duration(hours: 3)),
        finishedAt: DateTime.now(),
        status: BenchmarkStatus.failed,
        options: const YabsOptions(),
        runDir: '/tmp/f',
        exitCode: 137,
      ),
    );

    await pump(tester, const BenchmarkTabPage());
    expect(find.byType(BenchmarkHistoryTile), findsNWidgets(3));

    // Filter to issues only (narrow 220px pane collapses SegmentedTabs to
    // icons with tooltips).
    await tester.tap(find.byTooltip(l10n.benchmarkFilterIssues));
    await tester.pump();
    expect(find.byType(BenchmarkHistoryTile), findsOneWidget);

    // Filter back to all and open Compare from the sidebar action.
    await tester.tap(find.byTooltip('${libL10n.all} (3)'));
    await tester.pump();
    expect(find.byType(BenchmarkHistoryTile), findsNWidgets(3));

    await tester.tap(
      find.descendant(
        of: find.byType(SideBarActions),
        matching: find.byIcon(Icons.compare_arrows),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(BenchmarkComparePage), findsOneWidget);
    expect(find.text('A +100%'), findsWidgets);
    await close(tester);
  });

  testWidgets('running history tile updates phase label as polls append log', (
    tester,
  ) async {
    final run = seedRunning();
    await pump(tester, const BenchmarkTabPage());

    expect(
      find.descendant(
        of: find.byType(BenchmarkHistoryTile),
        matching: find.textContaining(libL10n.init),
      ),
      findsOneWidget,
    );

    Stores.benchmark.put(
      run.copyWith(log: 'Basic System Information:\nfio Disk Speed Tests:\n'),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();

    expect(
      find.descendant(
        of: find.byType(BenchmarkHistoryTile),
        matching: find.textContaining(libL10n.disk),
      ),
      findsOneWidget,
    );
    await close(tester);
  });

  testWidgets('a wide pane can change machine from its header label', (
    tester,
  ) async {
    final other = spiFixture(
      id: 'srv-wide-pick-2',
      name: 'db',
      ip: 'h5',
      user: 'u',
      autoConnect: false,
    );
    Stores.server.put(other);

    await pump(tester, const BenchmarkTabPage());
    expect(find.byType(SessionSwitcherLabel), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byType(SessionSwitcherLabel),
        matching: find.byIcon(Icons.expand_more),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('db').last);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();

    expect(tester.takeException(), isNull);
    final page = tester.widget<BenchmarkRunPage>(find.byType(BenchmarkRunPage));
    expect(page.args.spi.id, other.id);
    await close(tester);
  });
}

/// See the note on `pump`: this exists so a poll cannot reach the network.
class _OfflineServerNotifier extends ServerNotifier {
  @override
  Future<CommandExec> ensureExec({VoidCallback? onSshDial}) async =>
      throw StateError('offline: this test does not connect');
}
