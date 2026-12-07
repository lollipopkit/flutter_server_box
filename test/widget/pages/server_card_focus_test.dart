import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/provider/server/metric.dart';
import 'package:server_box/data/res/chart_palette.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/server/card/focus.dart';
import 'package:server_box/view/page/server/chart.dart';
import 'package:server_box/view/widget/status/metric_row.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  ServerMetric makeMetric({
    ServerMetricKind kind = ServerMetricKind.cpu,
    String label = 'CPU',
    String value = '42.5%',
    String note = '8 cores',
    String bigNote = '8c',
    double? percent = 0.425,
    List<double?> samples = const [20.0, 35.0, 42.5],
    List<int> times = const [1000, 2000, 3000],
    bool binary = false,
  }) {
    return ServerMetric(
      kind: kind,
      label: label,
      icon: Icons.memory,
      value: value,
      note: note,
      bigNote: bigNote,
      samples: samples,
      times: times,
      format: (v) => '${v.toStringAsFixed(0)}%',
      percent: percent,
      binary: binary,
    );
  }

  Future<void> pumpApp(WidgetTester tester, Widget child) async {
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
              body: SizedBox(width: 360, child: child),
            );
          },
        ),
      ),
    );
    await tester.pump();
  }

  test('ServerCardFocus.chartSpec picks accent, warn, and idle colors', () {
    final normal = makeMetric(percent: 0.4);
    final normalSpec = ServerCardFocus.chartSpec(
      normal,
      stale: false,
      height: 50,
      axis: 0.5,
      areaFill: false,
      showEndDot: true,
    );
    expect(normalSpec.series.single.color, ChartPalette.accent);
    expect(normalSpec.height, 50);
    expect(normalSpec.axis, 0.5);
    expect(normalSpec.areaFill, isFalse);
    expect(normalSpec.showEndDot, isTrue);

    final over = makeMetric(percent: 0.92, binary: true);
    final overSpec = ServerCardFocus.chartSpec(over, stale: false, height: 60);
    expect(overSpec.series.single.color, StatePalette.warn);
    expect(overSpec.binaryScale, isTrue);

    final staleSpec = ServerCardFocus.chartSpec(over, stale: true, height: 60);
    expect(staleSpec.series.single.color, StatePalette.idle);
  });

  testWidgets('ServerCardFocus renders at rest, open, and without samples', (
    tester,
  ) async {
    final cpu = makeMetric();
    final mem = makeMetric(
      kind: ServerMetricKind.mem,
      label: 'Memory',
      value: '60%',
      note: '12/20G',
      bigNote: '12G',
      percent: 0.6,
    );

    // At rest (openness == 0): shows value, label, note, chart, switch; no FadingCard
    await pumpApp(
      tester,
      ServerCardFocus(
        metric: cpu,
        others: [mem],
        name: 'HostA',
        openness: 0.0,
        stale: false,
        twoColumns: false,
        onTap: () {},
        onPromote: (_) {},
      ),
    );

    expect(find.text('42.5%'), findsOneWidget);
    expect(find.text('CPU'), findsOneWidget);
    expect(find.text('8 cores'), findsOneWidget);
    expect(find.byType(MetricChart), findsOneWidget);
    expect(find.byType(ServerCardSwitch), findsOneWidget);
    expect(find.byType(FadingCard), findsNothing);

    // Open (openness == 1): wraps in FadingCard, shows headline bigNote & icon, hides note
    await pumpApp(
      tester,
      ServerCardFocus(
        metric: cpu,
        others: const [],
        name: 'HostA',
        openness: 1.0,
        stale: false,
        twoColumns: true,
        hideChart: true,
        onTap: () {},
        onPromote: (_) {},
      ),
    );

    expect(find.byType(FadingCard), findsOneWidget);
    expect(find.byType(ServerCardSwitch), findsNothing);
    expect(find.text('8c'), findsOneWidget);
    expect(find.text('8 cores'), findsNothing);
    expect(find.byIcon(Icons.memory), findsOneWidget);
    final vis = tester.widget<Visibility>(find.byType(Visibility));
    expect(vis.visible, isFalse);

    // No finite samples at rest omits MetricChart
    final emptySamples = makeMetric(samples: const [null, double.nan]);
    await pumpApp(
      tester,
      ServerCardFocus(
        metric: emptySamples,
        others: const [],
        name: 'HostA',
        openness: 0.0,
        stale: false,
        twoColumns: false,
        onTap: () {},
        onPromote: (_) {},
      ),
    );
    expect(find.byType(MetricChart), findsNothing);
  });

  testWidgets('ServerCardSwitch opens reading picker when unselected and calls onTap when selected', (
    tester,
  ) async {
    ServerMetricKind? promoted;
    var tapped = 0;

    final mem = makeMetric(
      kind: ServerMetricKind.mem,
      label: 'Memory',
      value: '55%',
    );
    final disk = makeMetric(
      kind: ServerMetricKind.disk,
      label: 'Disk',
      value: '70%',
    );

    await pumpApp(
      tester,
      Center(
        child: ServerCardSwitch(
          lead: const Text('CPU'),
          others: [mem, disk],
          title: 'HostA',
          onTap: () => tapped++,
          onPromote: (k) => promoted = k,
        ),
      ),
    );

    await tester.tap(find.text('CPU'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Memory'), findsOneWidget);
    expect(find.text('Disk'), findsOneWidget);

    await tester.tap(find.text('Disk'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(promoted, ServerMetricKind.disk);
    expect(tapped, 0);

    // When selected != null, tap calls onTap directly
    await pumpApp(
      tester,
      Center(
        child: ServerCardSwitch(
          lead: const Text('CPU'),
          others: [mem],
          title: 'HostA',
          selected: true,
          onTap: () => tapped++,
          onPromote: (k) => promoted = k,
        ),
      ),
    );

    await tester.tap(find.text('CPU'));
    await tester.pump();
    expect(tapped, 1);

    // When moving == true, pointer events are ignored
    await pumpApp(
      tester,
      Center(
        child: ServerCardSwitch(
          lead: const Text('CPU'),
          others: [mem],
          title: 'HostA',
          selected: true,
          moving: true,
          onTap: () => tapped++,
          onPromote: (k) => promoted = k,
        ),
      ),
    );
    await tester.tap(find.text('CPU'), warnIfMissed: false);
    await tester.pump();
    expect(tapped, 1);
  });
}
