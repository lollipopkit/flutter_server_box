import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/app/menu/container.dart';
import 'package:server_box/data/model/container/ps.dart';
import 'package:server_box/data/model/container/status.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/container/resource_item_rows.dart';

import '../../helpers/rust_lib_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(initRustLibForTest);

  Future<void> pumpApp(
    WidgetTester tester,
    Widget child, {
    Size size = const Size(900, 600),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: app_locale.appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) {
            app_locale.l10n = AppLocalizations.of(context)!;
            context.setLibL10n();
            return Scaffold(body: child);
          },
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('containerTableLine renders all seven columns', (tester) async {
    await pumpApp(
      tester,
      containerTableLine(
        name: const Text('col-name'),
        cpu: const Text('col-cpu'),
        mem: const Text('col-mem'),
        net: const Text('col-net'),
        disk: const Text('col-disk'),
        uptime: const Text('col-up'),
        menu: const Text('col-menu'),
      ),
    );

    expect(find.text('col-name'), findsOneWidget);
    expect(find.text('col-cpu'), findsOneWidget);
    expect(find.text('col-mem'), findsOneWidget);
    expect(find.text('col-net'), findsOneWidget);
    expect(find.text('col-disk'), findsOneWidget);
    expect(find.text('col-up'), findsOneWidget);
    expect(find.text('col-menu'), findsOneWidget);
  });

  testWidgets('ContainerTableRow renders running container metrics without badge', (
    tester,
  ) async {
    const item = ContainerPs(
      id: 'c1',
      name: 'nginx',
      image: 'nginx:alpine',
      ports: '8080→80',
      rawStatus: 'Up 5 hours',
      status: ContainerStatus.running,
      cpuPercent: 12.5,
      memPercent: 34.0,
      netDown: '1.1 MB',
      netUp: '2.2 MB',
      diskRead: '10 MB',
      diskWrite: '5 MB',
    );

    await pumpApp(
      tester,
      ContainerTableRow(
        item: item,
        trailing: const Icon(Icons.more_vert),
      ),
    );

    expect(find.byKey(const ValueKey('container-table-row-c1')), findsOneWidget);
    expect(find.text('nginx'), findsOneWidget);
    expect(find.text('nginx:alpine · 8080→80'), findsOneWidget);
    expect(find.byKey(const ValueKey('container-state-badge-c1')), findsNothing);
    expect(find.text('12.5%'), findsOneWidget);
    expect(find.text('34.0%'), findsOneWidget);
    expect(find.text('1.1 MB'), findsOneWidget);
    expect(find.text('2.2 MB'), findsOneWidget);
    expect(find.text('10 MB'), findsOneWidget);
    expect(find.text('5 MB'), findsOneWidget);
    expect(find.text('5 h'), findsOneWidget);
    expect(find.byIcon(Icons.more_vert), findsOneWidget);
  });

  testWidgets('ContainerTableRow renders stopped container state badge and unknown fallback', (
    tester,
  ) async {
    const item = ContainerPs(
      id: 'c2',
      rawStatus: 'Exited (0) 2 days ago',
      status: ContainerStatus.exited,
    );

    await pumpApp(
      tester,
      ContainerTableRow(
        item: item,
        trailing: const SizedBox.shrink(),
      ),
    );

    expect(find.byKey(const ValueKey('container-state-badge-c2')), findsOneWidget);
    expect(find.text('Exited (0)'), findsOneWidget);
    expect(find.text('2 d ago'), findsOneWidget);
    expect(find.text(libL10n.unknown), findsNWidgets(2));
    expect(find.text('—'), findsNWidgets(4));
  });

  testWidgets('ContainerCompactRow shows compact metrics line for running container', (
    tester,
  ) async {
    const item = ContainerPs(
      id: 'c3',
      name: 'redis',
      image: 'redis:7',
      rawStatus: 'Up 3 days',
      status: ContainerStatus.running,
      cpuPercent: 1.5,
      memPercent: 20.0,
      netDown: '50 KB',
      netUp: '40 KB',
    );

    await pumpApp(
      tester,
      ContainerCompactRow(
        item: item,
        trailing: const Icon(Icons.more_vert),
        onQuickAction: (_, _) {},
      ),
      size: const Size(400, 600),
    );

    expect(find.byKey(const ValueKey('container-row-c3')), findsOneWidget);
    expect(find.text('redis'), findsOneWidget);
    expect(find.text('redis:7'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('container-metrics-line-c3')),
      findsOneWidget,
    );
    expect(find.text('CPU 1.5% · Mem 20.0% · ↓ 50 KB ↑ 40 KB'), findsOneWidget);
    expect(find.text('3 d'), findsOneWidget);
    expect(find.byType(ActionChip), findsNothing);
  });

  testWidgets('ContainerCompactRow offers Start and Logs quick actions for stopped container without Remove', (
    tester,
  ) async {
    const item = ContainerPs(
      id: 'c4',
      name: 'worker',
      image: 'app:latest',
      rawStatus: 'Exited (0) 4 hours ago',
      status: ContainerStatus.exited,
    );
    final tapped = <(ContainerMenu, ContainerPs)>[];

    await pumpApp(
      tester,
      ContainerCompactRow(
        item: item,
        trailing: const SizedBox.shrink(),
        onQuickAction: (menu, target) => tapped.add((menu, target)),
      ),
      size: const Size(400, 600),
    );

    final startChip = find.byKey(const ValueKey('container-quick-start-c4'));
    final logsChip = find.byKey(const ValueKey('container-quick-logs-c4'));
    final rmChip = find.byKey(const ValueKey('container-quick-rm-c4'));

    expect(startChip, findsOneWidget);
    expect(logsChip, findsOneWidget);
    expect(rmChip, findsNothing);

    await tester.tap(startChip);
    await tester.pump();
    await tester.tap(logsChip);
    await tester.pump();

    expect(tapped, [(ContainerMenu.start, item), (ContainerMenu.logs, item)]);
  });

  testWidgets('ContainerCompactRow hides quick actions when onQuickAction is null', (
    tester,
  ) async {
    const item = ContainerPs(
      id: 'c5',
      name: 'stopped-no-handler',
      image: 'busybox',
      rawStatus: 'Exited (1) 1 hour ago',
      status: ContainerStatus.exited,
    );

    await pumpApp(
      tester,
      ContainerCompactRow(
        item: item,
        trailing: const SizedBox.shrink(),
        onQuickAction: null,
      ),
      size: const Size(400, 600),
    );

    expect(find.byType(ActionChip), findsNothing);
  });
}
