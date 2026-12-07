import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/data/res/chart_palette.dart';
import 'package:server_box/view/page/server/card/style.dart';
import 'package:server_box/view/widget/status/density.dart';
import 'package:server_box/view/widget/status/sizes.dart';
import 'package:server_box/view/widget/status/status_shell.dart';

void main() {
  Widget wrap(Widget child, {double width = 600}) => MaterialApp(
    home: Scaffold(
      body: Center(
        child: SizedBox(width: width, child: child),
      ),
    ),
  );

  testWidgets('ServerCardCheck toggles checked and unchecked icons', (
    tester,
  ) async {
    await tester.pumpWidget(wrap(const ServerCardCheck(selected: true)));
    expect(find.byIcon(Icons.check_box), findsOneWidget);

    await tester.pumpWidget(wrap(const ServerCardCheck(selected: false)));
    expect(find.byIcon(Icons.check_box_outline_blank), findsOneWidget);
  });

  testWidgets('StatusDensityCard handles taps, long press, styles, and accent border', (
    tester,
  ) async {
    var tapped = 0;
    var longPressed = 0;

    await tester.pumpWidget(
      wrap(
        StatusDensityCard(
          density: ServerListDensity.cards,
          style: StatusLayoutStyle.bento,
          leftAccentColor: StatePalette.failed,
          onTap: () => tapped++,
          onLongPress: () => longPressed++,
          child: const Padding(
            padding: EdgeInsets.all(12),
            child: Text('Bento card'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Bento card'));
    await tester.longPress(find.text('Bento card'));
    expect(tapped, 1);
    expect(longPressed, 1);

    // Crisp row highlighted
    await tester.pumpWidget(
      wrap(
        StatusDensityCard(
          density: ServerListDensity.rows,
          style: StatusLayoutStyle.crisp,
          highlighted: true,
          rowPosition: RowCardPosition.middle,
          onTap: () => tapped++,
          child: const Text('Crisp row'),
        ),
      ),
    );
    expect(find.text('Crisp row'), findsOneWidget);
  });

  testWidgets('StatusMarkBadge and StatusBentoMark render status tones', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            StatusMarkBadge(icon: Icons.dns, dotColor: StatePalette.running),
            StatusBentoMark(icon: Icon(Icons.memory), dotColor: StatePalette.failed),
            StatusBentoMark(icon: Icon(Icons.warning), dotColor: StatePalette.warn),
            StatusBentoMark(icon: Icon(Icons.pause), dotColor: StatePalette.idle),
          ],
        ),
      ),
    );

    expect(find.byIcon(Icons.dns), findsOneWidget);
    expect(find.byIcon(Icons.memory), findsOneWidget);
    expect(find.byIcon(Icons.warning), findsOneWidget);
    expect(find.byIcon(Icons.pause), findsOneWidget);
    expect(find.byType(Opacity), findsOneWidget);
  });

  testWidgets('StatusCardActionSlot invokes onPressed only when not in selection mode', (
    tester,
  ) async {
    var pressed = 0;

    await tester.pumpWidget(
      wrap(
        StatusCardActionSlot(
          semanticLabel: 'Refresh',
          onPressed: () => pressed++,
          child: const Icon(Icons.refresh, size: 16),
        ),
      ),
    );

    expect(find.byType(Tooltip), findsOneWidget);
    await tester.tap(find.byIcon(Icons.refresh));
    expect(pressed, 1);

    // In bulk selection mode (`selected != null`), the action is not tappable.
    await tester.pumpWidget(
      wrap(
        StatusCardActionSlot(
          semanticLabel: 'Refresh',
          selected: true,
          onPressed: () => pressed++,
          child: const Icon(Icons.refresh, size: 16),
        ),
      ),
    );
    await tester.tap(find.byIcon(Icons.refresh));
    expect(pressed, 1);
  });

  testWidgets('StatusCardShell renders bento and crisp variants', (tester) async {
    await tester.pumpWidget(
      wrap(
        const StatusCardShell(
          name: 'node-1',
          subtitle: '10.0.0.1',
          mark: Icon(Icons.dns),
          dotColor: StatePalette.running,
          action: Icon(Icons.more_vert),
          style: StatusLayoutStyle.bento,
          selected: true,
          rightText: '99.9%',
          body: Text('Card body'),
        ),
      ),
    );

    expect(find.text('node-1'), findsOneWidget);
    expect(find.text('10.0.0.1'), findsOneWidget);
    expect(find.text('99.9%'), findsOneWidget);
    expect(find.text('Card body'), findsOneWidget);
    expect(find.byType(ServerCardCheck), findsOneWidget);

    await tester.pumpWidget(
      wrap(
        const StatusCardShell(
          name: 'node-2',
          subtitle: 'hidden in crisp',
          mark: Icon(Icons.dns),
          dotColor: StatePalette.running,
          action: Icon(Icons.more_vert),
          style: StatusLayoutStyle.crisp,
          rightText: 'UP',
        ),
      ),
    );

    expect(find.text('node-2'), findsOneWidget);
    expect(find.text('hidden in crisp'), findsNothing);
    expect(find.text('UP'), findsOneWidget);
  });

  testWidgets('StatusRowShell switches between narrow and wide layouts', (
    tester,
  ) async {
    Widget buildRow(double width, StatusLayoutStyle style) => wrap(
      StatusRowShell(
        name: 'edge-1',
        subtitle: 'eu-west',
        leadingIcon: const Icon(Icons.cloud, size: 14),
        dotColor: StatePalette.running,
        style: style,
        rowPosition: RowCardPosition.middle,
        middleBuilder: (_) => const Text('middle-metrics'),
        extraWideColumnsBuilder: (_) => const [Text('extra-col')],
        narrowBottom: const Text('narrow-bottom'),
        rightWord: '42ms',
        rightColor: StatePalette.running,
        action: const Icon(Icons.chevron_right),
      ),
      width: width,
    );

    // Narrow (< rowNarrowBreakpoint)
    await tester.pumpWidget(
      buildRow(ServerCardSizes.rowNarrowBreakpoint - 40, StatusLayoutStyle.bento),
    );
    expect(find.text('edge-1'), findsOneWidget);
    expect(find.text('narrow-bottom'), findsOneWidget);
    expect(find.text('extra-col'), findsNothing);
    expect(find.text('42ms'), findsOneWidget);

    // Wide bento
    await tester.pumpWidget(
      buildRow(ServerCardSizes.rowNarrowBreakpoint + 120, StatusLayoutStyle.bento),
    );
    expect(find.text('edge-1'), findsOneWidget);
    expect(find.text('eu-west'), findsOneWidget);
    expect(find.text('middle-metrics'), findsOneWidget);
    expect(find.text('extra-col'), findsOneWidget);
    expect(find.byIcon(Icons.cloud), findsOneWidget);

    // Wide crisp hides subtitle and leadingIcon
    await tester.pumpWidget(
      buildRow(ServerCardSizes.rowNarrowBreakpoint + 120, StatusLayoutStyle.crisp),
    );
    expect(find.text('eu-west'), findsNothing);
    expect(find.byIcon(Icons.cloud), findsNothing);
  });

  testWidgets('StatusGridTileShell renders compact, crisp, and bento layouts', (
    tester,
  ) async {
    // Compact
    await tester.pumpWidget(
      wrap(
        StatusGridTileShell(
          compact: true,
          dotColor: StatePalette.running,
          borderColor: StatePalette.warn,
          title: StatusGridTileShell.defaultTitle('compact-host'),
          valueText: '12%',
          action: const Icon(Icons.refresh, size: 14),
          bentoBottom: const SizedBox.shrink(),
          crispEdgeColor: StatePalette.running,
        ),
        width: 220,
      ),
    );
    expect(find.text('compact-host'), findsOneWidget);
    expect(find.text('12%'), findsOneWidget);
    expect(find.byIcon(Icons.refresh), findsOneWidget);

    // Crisp
    await tester.pumpWidget(
      wrap(
        StatusGridTileShell(
          style: StatusLayoutStyle.crisp,
          dotColor: StatePalette.running,
          title: StatusGridTileShell.defaultTitle('crisp-host'),
          valueText: '99.5%',
          bentoBottom: const SizedBox.shrink(),
          crispSubLeft: '24h',
          crispSubRight: '18ms',
          crispEdgeValue: 0.75,
          crispEdgeColor: StatePalette.running,
        ),
        width: 220,
      ),
    );
    expect(find.text('crisp-host'), findsOneWidget);
    expect(find.text('99.5%'), findsOneWidget);
    expect(find.text('24h'), findsOneWidget);
    expect(find.text('18ms'), findsOneWidget);
    expect(find.byType(FractionallySizedBox), findsOneWidget);

    // Bento
    await tester.pumpWidget(
      wrap(
        StatusGridTileShell(
          style: StatusLayoutStyle.bento,
          dotColor: StatePalette.running,
          title: StatusGridTileShell.defaultTitle('bento-host'),
          tagText: 'PROD',
          valueText: '64%',
          rightNote: '4C',
          bentoBottom: const Text('bottom-bar'),
          crispEdgeColor: StatePalette.running,
        ),
        width: 220,
      ),
    );
    expect(find.text('bento-host'), findsOneWidget);
    expect(find.text('PROD'), findsOneWidget);
    expect(find.text('64%'), findsOneWidget);
    expect(find.text('4C'), findsOneWidget);
    expect(find.text('bottom-bar'), findsOneWidget);
  });

  testWidgets('StatusNoticeBanner renders child and handles optional onTap', (
    tester,
  ) async {
    var tapped = 0;

    await tester.pumpWidget(
      wrap(const StatusNoticeBanner(child: Text('Read-only notice'))),
    );
    expect(find.text('Read-only notice'), findsOneWidget);
    expect(find.byType(InkWell), findsNothing);

    await tester.pumpWidget(
      wrap(
        StatusNoticeBanner(
          onTap: () => tapped++,
          child: const Text('Clickable notice'),
        ),
      ),
    );
    await tester.tap(find.text('Clickable notice'));
    expect(tapped, 1);
  });
}
