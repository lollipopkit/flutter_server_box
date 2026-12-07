import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/server/benchmark/benchmark_run.dart';
import 'package:server_box/data/model/server/benchmark/yabs_options.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/benchmark/estimate.dart';
import 'package:server_box/view/page/benchmark/log_view.dart';
import 'package:server_box/view/page/benchmark/phase.dart';
import 'package:server_box/view/page/benchmark/running_card.dart';
import 'package:server_box/view/widget/progress_line.dart';

import '../../helpers/test_db.dart';

void main() {
  setUp(openTestDb);
  tearDown(closeTestDb);

  Future<void> pumpCard(
    WidgetTester tester, {
    required BenchmarkRun run,
    required VoidCallback onCancel,
    bool busy = false,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: app_locale.appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) {
            app_locale.l10n = AppLocalizations.of(context)!;
            context.setLibL10n();
            return Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: BenchmarkRunningCard(
                  run: run,
                  onCancel: onCancel,
                  busy: busy,
                ),
              ),
            );
          },
        ),
      ),
    );
    await tester.pump();
  }

  BenchmarkRun makeRun({
    Duration elapsed = const Duration(seconds: 5),
    YabsOptions options = const YabsOptions(),
    String log = '',
    String pollError = '',
    String processes = '',
  }) {
    final now = DateTime.now();
    return BenchmarkRun(
      id: 'run-1',
      serverId: 'srv-1',
      startedAt: now.subtract(elapsed),
      finishedAt: now,
      status: BenchmarkStatus.running,
      options: options,
      runDir: '/tmp/yabs',
      log: log,
      pollError: pollError,
      processes: processes,
    );
  }

  testWidgets('renders starting phase, estimate, elapsed, stepper chips, and progress line', (tester) async {
    const options = YabsOptions(disk: true, network: true, cpu: false);
    final run = makeRun(elapsed: const Duration(seconds: 12), options: options);

    await pumpCard(tester, run: run, onCancel: () {});

    expect(find.text(BenchmarkPhase.starting.label), findsOneWidget);
    expect(
      find.text(app_locale.l10n.benchmarkEstimatedTime(const BenchmarkEstimate(options).minutes)),
      findsOneWidget,
    );
    expect(find.text(fmtDuration(run.elapsed)), findsOneWidget);
    expect(find.byType(ProgressLine), findsOneWidget);

    // Planned phases for disk+network (no CPU): starting, system, disk, network, finishing
    expect(find.text(BenchmarkPhase.starting.shortLabel), findsOneWidget);
    expect(find.text(BenchmarkPhase.system.shortLabel), findsOneWidget);
    expect(find.text(BenchmarkPhase.disk.shortLabel), findsOneWidget);
    expect(find.text(BenchmarkPhase.network.shortLabel), findsOneWidget);
    expect(find.text(BenchmarkPhase.cpu.shortLabel), findsNothing);
    expect(find.text(BenchmarkPhase.finishing.shortLabel), findsOneWidget);

    // Not past 20s yet: no slow-start warning banner, no raw log
    expect(find.text(app_locale.l10n.benchmarkNoOutputYet), findsNothing);
    expect(find.byType(BenchmarkLogView), findsNothing);
  });

  testWidgets('shows slow-start warning and processes when starting > 20s with empty log', (tester) async {
    final run = makeRun(
      elapsed: const Duration(seconds: 25),
      processes: '1234 curl -sL yabs.sh',
    );

    await pumpCard(tester, run: run, onCancel: () {});

    expect(find.byIcon(Icons.schedule), findsOneWidget);
    expect(find.text(app_locale.l10n.benchmarkNoOutputYet), findsOneWidget);
    expect(find.text('1234 curl -sL yabs.sh'), findsOneWidget);
  });

  testWidgets('shows pollError banner when pollError is non-empty', (tester) async {
    final run = makeRun(pollError: 'SSH connection timed out');

    await pumpCard(tester, run: run, onCancel: () {});

    expect(find.byIcon(Icons.sync_problem), findsOneWidget);
    expect(find.text('SSH connection timed out'), findsOneWidget);
  });

  testWidgets('marks earlier phases done, shows raw log, and copies log to clipboard', (tester) async {
    String? copiedText;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copiedText = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      );
    });

    const logText = 'Basic System Information:\nDisk Speed Tests\nNetwork Speed Tests\nTesting iperf3...';
    final run = makeRun(
      elapsed: const Duration(minutes: 3),
      log: logText,
    );

    await pumpCard(tester, run: run, onCancel: () {});

    expect(find.text(BenchmarkPhase.network.label), findsOneWidget);
    // starting, system, disk are all before network -> 3 check icons
    expect(find.byIcon(Icons.check), findsNWidgets(3));
    expect(find.text(app_locale.l10n.benchmarkRawLog), findsOneWidget);
    expect(find.byType(BenchmarkLogView), findsOneWidget);
    // Slow-start warning is hidden once log has content
    expect(find.text(app_locale.l10n.benchmarkNoOutputYet), findsNothing);

    await tester.tap(find.byIcon(Icons.copy));
    await tester.pump();
    expect(copiedText, logText);
  });

  testWidgets('stop button invokes onCancel when idle and is disabled when busy', (tester) async {
    var cancels = 0;
    final run = makeRun();

    await pumpCard(tester, run: run, onCancel: () => cancels++, busy: false);
    await tester.tap(find.text(libL10n.stop));
    await tester.pump();
    expect(cancels, 1);

    await pumpCard(tester, run: run, onCancel: () => cancels++, busy: true);
    await tester.tap(find.text(libL10n.stop));
    await tester.pump();
    expect(cancels, 1);
  });
}
