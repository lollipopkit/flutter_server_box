/// A row in a side rail of servers and sessions, the same on every tab that
/// has one: a dot on the server's mark, or the bar on the edge where there is
/// no mark.
library;

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/view/widget/status/server_side_tile.dart';

import '../../helpers/test_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    await openTestDb();
    // Marks off, as a fresh install has them.
    Stores.setting.showDistMark.put(false);
  });

  tearDown(() async {
    await getIt.reset();
    await closeTestDb();
  });

  Widget rail(Widget child) => MaterialApp(home: Scaffold(body: child));

  testWidgets('without a mark, a state is the bar on the edge', (
    tester,
  ) async {
    await tester.pumpWidget(
      rail(ServerSideTile(spi: const Spi(name: 'box'), state: Colors.green)),
    );
    final tile = tester.widget<SideBarTile>(find.byType(SideBarTile));
    expect(tile.leading, isNull);
    expect(tile.live, isTrue);
    expect(tile.liveColor, Colors.green);
  });

  testWidgets('without a state, nothing at all', (tester) async {
    await tester.pumpWidget(rail(ServerSideTile(spi: const Spi(name: 'box'))));
    final tile = tester.widget<SideBarTile>(find.byType(SideBarTile));
    expect(tile.leading, isNull);
    expect(tile.live, isFalse);
  });

  test('a session on this device is a bar, whatever the marks', () {
    Stores.setting.showDistMark.put(true);
    final row = railRow(serverId: null, live: true, selected: true);
    expect(row.leading, isNull);
    expect(row.live, isTrue);
    expect(row.liveColor, isNull);
  });

  testWidgets('a badge sits on the corner of its mark', (tester) async {
    final mark = sideMark(
      mark: const Icon(Icons.dns, size: kSideMarkSize),
      badge: const SideMarkDot(color: Colors.orange),
    )!;
    await tester.pumpWidget(
      rail(SizedBox.square(dimension: kSideMarkSize, child: mark)),
    );
    expect(
      tester.getCenter(find.byType(SideMarkDot)).dx,
      greaterThan(tester.getCenter(find.byIcon(Icons.dns)).dx),
    );
  });

  testWidgets('sideMark stays mark-sized under loose ListTile leading constraints', (
    tester,
  ) async {
    final mark = sideMark(
      mark: const SizedBox.square(
        dimension: kSideMarkSize,
        child: Icon(Icons.dns, size: kSideMarkSize),
      ),
      badge: const SideMarkDot(color: Colors.orange),
    )!;
    await tester.pumpWidget(
      rail(
        SizedBox(
          width: 420,
          child: SheetChoiceTile(
            leading: mark,
            title: 'hcss-ecs-c466',
            subtitle: 'root@hcss-ecs-c466: ~',
            selected: true,
            action: Btn.icon(
              icon: const Icon(Icons.close, size: 18),
              text: 'Close',
              onTap: () {},
            ),
            onTap: () {},
          ),
        ),
      ),
    );

    final stackFinder = find.descendant(
      of: find.byType(SheetChoiceTile),
      matching: find.byType(Stack),
    );
    final stackSize = tester.getSize(stackFinder);
    expect(stackSize.width, kSideMarkSize);
    expect(stackSize.height, kSideMarkSize);

    final titleSize = tester.getSize(find.text('hcss-ecs-c466'));
    expect(titleSize.width, greaterThan(100));
    expect(titleSize.height, lessThan(40));

    final iconRect = tester.getRect(find.byIcon(Icons.dns));
    final dotRect = tester.getRect(find.byType(SideMarkDot));
    expect(dotRect.right, closeTo(iconRect.right + 2, 1));
    expect(dotRect.bottom, closeTo(iconRect.bottom + 2, 1));
  });

  testWidgets('sideMark mirrors badge to end edge in RTL and fits unbounded Row', (
    tester,
  ) async {
    final mark = sideMark(
      mark: const SizedBox.square(
        dimension: kSideMarkSize,
        child: Icon(Icons.dns, size: kSideMarkSize),
      ),
      badge: const SideMarkDot(color: Colors.orange),
    )!;
    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: Row(
              children: [
                mark,
                const Text('box'),
              ],
            ),
          ),
        ),
      ),
    );

    final iconRect = tester.getRect(find.byIcon(Icons.dns));
    final dotRect = tester.getRect(find.byType(SideMarkDot));
    expect(dotRect.left, closeTo(iconRect.left - 2, 1));
    expect(dotRect.bottom, closeTo(iconRect.bottom + 2, 1));
  });
}
