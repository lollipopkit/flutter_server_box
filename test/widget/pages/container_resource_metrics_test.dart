import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/container/ps.dart';
import 'package:server_box/data/model/container/status.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/container/resource_metrics.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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
            return Scaffold(body: Center(child: child));
          },
        ),
      ),
    );
    await tester.pump();
  }

  group('containerUptimeLabel', () {
    test('shortens all supported time units with and without ago', () {
      const cases = [
        ('Up 12 seconds', '12 s'),
        ('Up 5 minutes', '5 m'),
        ('Up 3 hours', '3 h'),
        ('Up 11 days', '11 d'),
        ('Up 2 weeks', '2 w'),
        ('Up 4 months', '4 mo'),
        ('Up 1 year', '1 y'),
        ('Exited (0) 2 days ago', '2 d ago'),
        ('Exited (137) 45 seconds ago', '45 s ago'),
      ];
      for (final (raw, expected) in cases) {
        final item = ContainerPs(
          status: ContainerStatus.running,
          rawStatus: raw,
        );
        expect(containerUptimeLabel(item), expected, reason: raw);
      }
    });

    test('falls back to rawStatus or status.displayName when unrecognized', () {
      const unrecognized = ContainerPs(
        status: ContainerStatus.created,
        rawStatus: 'Created',
      );
      expect(containerUptimeLabel(unrecognized), 'Created');

      const emptyRaw = ContainerPs(
        status: ContainerStatus.paused,
        rawStatus: '   ',
      );
      expect(containerUptimeLabel(emptyRaw), ContainerStatus.paused.displayName);
    });
  });

  group('containerStateBadge', () {
    test('returns null for running containers', () {
      const item = ContainerPs(
        status: ContainerStatus.running,
        rawStatus: 'Up 3 hours',
      );
      expect(containerStateBadge(item), isNull);
    });

    test('strips trailing time phrase for stopped containers', () {
      const exited = ContainerPs(
        status: ContainerStatus.exited,
        rawStatus: 'Exited (0) 2 days ago',
      );
      expect(containerStateBadge(exited), 'Exited (0)');

      const restarting = ContainerPs(
        status: ContainerStatus.restarting,
        rawStatus: 'Restarting (1) 5 seconds ago',
      );
      expect(containerStateBadge(restarting), 'Restarting (1)');
    });

    test('keeps full text when no time suffix and returns null if only time', () {
      const noTime = ContainerPs(
        status: ContainerStatus.dead,
        rawStatus: 'Dead',
      );
      expect(containerStateBadge(noTime), 'Dead');

      const onlyTime = ContainerPs(
        status: ContainerStatus.exited,
        rawStatus: '2 days ago',
      );
      expect(containerStateBadge(onlyTime), isNull);
    });
  });

  group('ContainerResourceData', () {
    test('clamps percents and filters invalid values', () {
      const item = ContainerPs(
        cpuPercent: 145.6,
        memPercent: -1.0,
        netDown: ' 12 MB ',
        netUp: ' 3 MB ',
        diskRead: '  ',
        diskWrite: '5 MB',
      );
      final data = ContainerResourceData.from(item);
      expect(data.cpuPercent, 100.0);
      expect(data.memoryPercent, isNull);
      expect(data.network?.first, '12 MB');
      expect(data.network?.second, '3 MB');
      expect(data.disk, isNull);
    });

    test('rejects NaN and infinite percents', () {
      const item = ContainerPs(
        cpuPercent: double.nan,
        memPercent: double.infinity,
      );
      final data = ContainerResourceData.from(item);
      expect(data.cpuPercent, isNull);
      expect(data.memoryPercent, isNull);
      expect(data.compactLine(), isNull);
    });

    test('compactLine formats cpu, mem, and network while omitting disk', () {
      const data = ContainerResourceData(
        cpuPercent: 12.34,
        memoryPercent: 45.6,
        network: MetricPair(first: '1.2MB', second: '3.4MB'),
        disk: MetricPair(first: '9GB', second: '8GB'),
      );
      expect(data.compactLine(), 'CPU 12.3% · Mem 45.6% · ↓ 1.2MB ↑ 3.4MB');

      const singleNet = ContainerResourceData(
        cpuPercent: null,
        memoryPercent: 8.0,
        network: MetricPair(first: '500KB', second: null),
        disk: null,
      );
      expect(singleNet.compactLine(), 'Mem 8.0% · ↓ 500KB');
    });
  });

  testWidgets('StatusDot uses primary color when running and outline when stopped', (
    tester,
  ) async {
    await pumpApp(
      tester,
      const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          StatusDot(key: ValueKey('run'), running: true),
          StatusDot(key: ValueKey('stop'), running: false),
        ],
      ),
    );

    final ctx = tester.element(find.byKey(const ValueKey('run')));
    final scheme = Theme.of(ctx).colorScheme;

    final runBox = tester.widget<Container>(
      find.descendant(
        of: find.byKey(const ValueKey('run')),
        matching: find.byType(Container),
      ),
    );
    final stopBox = tester.widget<Container>(
      find.descendant(
        of: find.byKey(const ValueKey('stop')),
        matching: find.byType(Container),
      ),
    );

    expect((runBox.decoration as BoxDecoration).color, scheme.primary);
    expect((stopBox.decoration as BoxDecoration).color, scheme.outline);
  });

  testWidgets('StateBadge renders provided label text', (tester) async {
    await pumpApp(tester, const StateBadge(label: 'Exited (0)'));
    expect(find.text('Exited (0)'), findsOneWidget);
  });

  testWidgets('PercentCell renders formatted percent and bar or dash when null', (
    tester,
  ) async {
    await pumpApp(
      tester,
      const SizedBox(
        width: 100,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PercentCell(key: ValueKey('some'), percent: 62.5),
            PercentCell(key: ValueKey('none'), percent: null),
          ],
        ),
      ),
    );

    expect(find.text('62.5%'), findsOneWidget);
    final bar = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(bar.value, closeTo(0.625, 1e-6));

    expect(
      find.descendant(
        of: find.byKey(const ValueKey('none')),
        matching: find.text('—'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('PairCell renders two values, single value, or dash when null', (
    tester,
  ) async {
    await pumpApp(
      tester,
      const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PairCell(
            key: ValueKey('both'),
            values: MetricPair(first: '10 MB', second: '2 MB'),
          ),
          PairCell(
            key: ValueKey('one'),
            values: MetricPair(first: '7 KB', second: null),
          ),
          PairCell(key: ValueKey('none'), values: null),
        ],
      ),
    );

    expect(find.text('10 MB'), findsOneWidget);
    expect(find.text('2 MB'), findsOneWidget);
    expect(find.text('7 KB'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('none')),
        matching: find.text('—'),
      ),
      findsOneWidget,
    );
  });
}
