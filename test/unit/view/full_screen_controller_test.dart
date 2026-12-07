import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/view/page/server/tab/full_screen_controller.dart';

import '../../helpers/test_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    await openTestDb();
    Stores.setting.fullScreenJitter.put(false);
  });

  tearDown(closeTestDb);

  FullScreenController makeController({
    bool Function()? isMounted,
    VoidCallback? onChanged,
    void Function(bool)? onPublish,
  }) {
    final ctrl = FullScreenController(
      isMounted: isMounted ?? () => true,
      onChanged: onChanged ?? () {},
      onPublish: onPublish ?? (_) {},
    );
    addTearDown(ctrl.dispose);
    return ctrl;
  }

  test('burnInShift constant is 7.0', () {
    expect(FullScreenController.burnInShift, 7.0);
  });

  testWidgets('showsAllFor respects explicit override and viewport shortestSide', (
    tester,
  ) async {
    final ctrl = makeController();
    late BuildContext narrowCtx;
    late BuildContext wideCtx;

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: Size(400, 800)),
        child: Builder(
          builder: (context) {
            narrowCtx = context;
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(ctrl.showsAllFor(narrowCtx), isFalse);

    ctrl.showAll = true;
    expect(ctrl.showsAllFor(narrowCtx), isTrue);

    ctrl.showAll = null;
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: Size(800, 650)),
        child: Builder(
          builder: (context) {
            wideCtx = context;
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(ctrl.showsAllFor(wideCtx), isTrue);

    ctrl.showAll = false;
    expect(ctrl.showsAllFor(wideCtx), isFalse);
  });

  testWidgets('publish deduplicates, runs post-frame, hides bar when on, and checks mounted', (
    tester,
  ) async {
    await tester.pumpWidget(const SizedBox.shrink());
    var mounted = true;
    final published = <bool>[];
    final ctrl = makeController(
      isMounted: () => mounted,
      onPublish: published.add,
    );

    ctrl.barVisible.value = true;
    // Initial _published is false, so publish(false) is a no-op
    ctrl.publish(false);
    WidgetsBinding.instance.scheduleFrame();
    await tester.pump();
    expect(published, isEmpty);

    ctrl.publish(true);
    ctrl.publish(true); // deduplicated
    expect(published, isEmpty);
    WidgetsBinding.instance.scheduleFrame();
    await tester.pump();
    expect(published, [true]);
    expect(ctrl.barVisible.value, isFalse);

    // Unmounted skips callback
    mounted = false;
    ctrl.publish(false);
    WidgetsBinding.instance.scheduleFrame();
    await tester.pump();
    expect(published, [true]);
  });

  testWidgets('showOne, showAllServers, onPageChanged, clearPager, and syncSelection manage pager state', (
    tester,
  ) async {
    var changes = 0;
    final ctrl = makeController(onChanged: () => changes++);

    // showOne sets seenId and showAll=false
    ctrl.showOne('b');
    expect(ctrl.seenId, 'b');
    expect(ctrl.showAll, isFalse);
    expect(changes, 1);

    // showAllServers sets showAll=true
    ctrl.showAllServers();
    expect(ctrl.showAll, isTrue);
    expect(changes, 2);

    // onPageChanged updates seenId for valid index and ignores out-of-bounds
    ctrl.onPageChanged(2, const ['a', 'b', 'c']);
    expect(ctrl.seenId, 'c');
    expect(changes, 3);

    ctrl.onPageChanged(-1, const ['a', 'b', 'c']);
    ctrl.onPageChanged(5, const ['a', 'b', 'c']);
    expect(ctrl.seenId, 'c');
    expect(changes, 3);

    // syncSelection when seenId is null picks first
    ctrl.clearPager();
    await tester.pump();
    expect(ctrl.seenId, isNull);
    ctrl.syncSelection(const ['x', 'y']);
    expect(ctrl.seenId, 'x');

    // syncSelection when seenId was deleted clamps to valid element
    ctrl.seenId = 'deleted';
    ctrl.syncSelection(const ['x', 'y']);
    expect(ctrl.seenId, 'x');
  });

  testWidgets('pageControllerFor, jumpToId, and syncSelection work with an attached PageView', (
    tester,
  ) async {
    final ctrl = makeController();
    var order = ['a', 'b', 'c'];
    ctrl.seenId = 'b';

    Future<void> pumpPager() async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: PageView.builder(
            controller: ctrl.pageControllerFor(order),
            itemCount: order.length,
            itemBuilder: (_, i) => Text(order[i]),
          ),
        ),
      );
      await tester.pump();
    }

    await pumpPager();
    expect(find.text('b'), findsOneWidget);

    // jumpToId moves to 'c' and ignores unknown id
    ctrl.jumpToId(order, 'missing');
    await tester.pump();
    expect(find.text('b'), findsOneWidget);

    ctrl.jumpToId(order, 'c');
    await tester.pump();
    expect(find.text('c'), findsOneWidget);

    // Reorder so 'b' is now at index 0; syncSelection jumps controller to index 0
    order = ['b', 'c', 'a'];
    ctrl.seenId = 'b';
    ctrl.syncSelection(order);
    await tester.pump();
    await tester.pump();
    expect(ctrl.pageControllerFor(order).page?.round(), 0);

    // Dispose PageView before tearing down controller
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('enter and exit toggle manual state safely', (tester) async {
    final ctrl = makeController();

    expect(ctrl.manual.value, isFalse);
    // exit when not manual is a no-op
    ctrl.exit(window: false);
    expect(ctrl.manual.value, isFalse);

    ctrl.enter();
    await tester.pump();
    expect(ctrl.manual.value, isTrue);

    ctrl.exit(window: false);
    expect(ctrl.manual.value, isFalse);
  });

  testWidgets('burn-in jitter setting updates offset and deactivate/activate manage timer', (
    tester,
  ) async {
    var changes = 0;
    final ctrl = makeController(onChanged: () => changes++);
    ctrl.init();

    expect(ctrl.offset.value, Offset.zero);

    // Turning jitter on updates offset within [-burnInShift, burnInShift]
    Stores.setting.fullScreenJitter.put(true);
    await tester.pump();
    expect(changes, 1);
    expect(ctrl.offset.value.dx.abs(), lessThanOrEqualTo(FullScreenController.burnInShift));
    expect(ctrl.offset.value.dy.abs(), lessThanOrEqualTo(FullScreenController.burnInShift));

    // onDependenciesChanged updates offset when jitter is enabled
    ctrl.onDependenciesChanged();
    expect(ctrl.offset.value.dx.abs(), lessThanOrEqualTo(FullScreenController.burnInShift));

    // deactivate / activate cycle cleanly
    ctrl.deactivate();
    ctrl.activate();

    // Turning jitter off resets offset to zero
    Stores.setting.fullScreenJitter.put(false);
    await tester.pump();
    expect(ctrl.offset.value, Offset.zero);
    expect(changes, 2);
  });
}
