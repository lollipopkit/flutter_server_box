import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/view/page/setting/level.dart';
import 'package:server_box/view/page/setting/menu.dart';

import '../../helpers/test_db.dart';

SettingsNode _leaf(String id, String title) => SettingsNode.leaf(
  id: id,
  title: title,
  icon: Icons.tune,
  page: () => Center(child: Text('page:$id')),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(openTestDb);
  tearDown(closeTestDb);

  test('constants have expected geometry values', () {
    expect(kSettingsTabsHeight, 56.0);
    expect(kSettingsTabsMargin, 12.0);
    expect(kSettingsTabsCurve, Curves.easeOutBack);
  });

  group('SettingsTabs', () {
    testWidgets('renders nodes, marks selected branch descendant, and calls onTap', (
      tester,
    ) async {
      final childLeaf = _leaf('sub-a', 'Sub A');
      final branch = SettingsNode.branch(
        id: 'branch-1',
        title: 'Branch',
        icon: Icons.folder,
        children: [childLeaf],
      );
      final directLeaf = _leaf('leaf-2', 'Leaf Two');
      final tapped = <String>[];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SettingsTabs(
              nodes: [branch, directLeaf],
              selectedId: 'sub-a',
              onTap: (n) => tapped.add(n.id),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byKey(settingsTabsKey), findsOneWidget);
      expect(find.text('Branch'), findsOneWidget);
      expect(find.text('Leaf Two'), findsOneWidget);

      final branchSelected = tester
          .widgetList<Semantics>(
            find.ancestor(of: find.text('Branch'), matching: find.byType(Semantics)),
          )
          .any((s) => s.properties.selected == true);
      final leafSelected = tester
          .widgetList<Semantics>(
            find.ancestor(of: find.text('Leaf Two'), matching: find.byType(Semantics)),
          )
          .any((s) => s.properties.selected == true);
      expect(branchSelected, isTrue);
      expect(leafSelected, isFalse);

      await tester.tap(find.text('Leaf Two'));
      await tester.pump();
      expect(tapped, ['leaf-2']);
    });
  });

  group('SettingsContentHeader', () {
    testWidgets('hides pills when fewer than 2 nodes and renders leading and actions', (
      tester,
    ) async {
      final only = _leaf('only', 'Only');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SettingsContentHeader(
              title: 'General',
              leading: const Icon(Icons.arrow_back),
              nodes: [only],
              selectedId: 'only',
              onTap: (_) {},
              actions: const [Icon(Icons.search)],
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byKey(settingsHeaderKey), findsOneWidget);
      expect(find.text('General'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back), findsOneWidget);
      expect(find.byIcon(Icons.search), findsOneWidget);
      expect(find.text('Only'), findsNothing);
    });

    testWidgets('renders selectable pills when 2 or more nodes exist', (
      tester,
    ) async {
      final nodes = [_leaf('a', 'Alpha'), _leaf('b', 'Beta')];
      final tapped = <String>[];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SettingsContentHeader(
              title: 'Server',
              nodes: nodes,
              selectedId: 'a',
              onTap: (n) => tapped.add(n.id),
              actions: const [],
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Alpha'), findsOneWidget);
      expect(find.text('Beta'), findsOneWidget);

      final alphaSelected = tester
          .widgetList<Semantics>(
            find.ancestor(of: find.text('Alpha'), matching: find.byType(Semantics)),
          )
          .any((s) => s.properties.selected == true);
      final betaSelected = tester
          .widgetList<Semantics>(
            find.ancestor(of: find.text('Beta'), matching: find.byType(Semantics)),
          )
          .any((s) => s.properties.selected == true);
      expect(alphaSelected, isTrue);
      expect(betaSelected, isFalse);

      await tester.tap(find.text('Beta'));
      await tester.pump();
      expect(tapped, ['b']);
    });
  });

  group('SettingsPages', () {
    testWidgets('renders initial page, animates on selectedId change without intermediate reports', (
      tester,
    ) async {
      final leaves = [
        _leaf('p0', 'Zero'),
        _leaf('p1', 'One'),
        _leaf('p2', 'Two'),
      ];
      final changes = <String>[];
      var selected = 'p0';

      late StateSetter setHostState;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (_, setState) {
                setHostState = setState;
                return SettingsPages(
                  leaves: leaves,
                  selectedId: selected,
                  onChanged: (n) => changes.add(n.id),
                );
              },
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('page:p0'), findsOneWidget);

      // Jump from p0 to p2; p1 must not be reported in onChanged
      setHostState(() => selected = 'p2');
      await tester.pump();
      await tester.pump(Durations.medium2 + const Duration(milliseconds: 50));

      expect(find.text('page:p2'), findsOneWidget);
      expect(changes.contains('p1'), isFalse);
    });

    testWidgets('jumps immediately when reduceMotion is enabled', (tester) async {
      final leaves = [_leaf('p0', 'Zero'), _leaf('p1', 'One')];
      final changes = <String>[];
      var selected = 'p0';
      late StateSetter setHostState;

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            home: Scaffold(
              body: StatefulBuilder(
                builder: (_, setState) {
                  setHostState = setState;
                  return SettingsPages(
                    leaves: leaves,
                    selectedId: selected,
                    onChanged: (n) => changes.add(n.id),
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('page:p0'), findsOneWidget);

      setHostState(() => selected = 'p1');
      await tester.pump();
      expect(find.text('page:p1'), findsOneWidget);
      expect(changes, isEmpty);
    });

    testWidgets('swiping notifies onChanged with the newly landed leaf', (
      tester,
    ) async {
      final leaves = [_leaf('p0', 'Zero'), _leaf('p1', 'One')];
      final changes = <String>[];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SettingsPages(
              leaves: leaves,
              selectedId: 'unknown-id',
              onChanged: (n) => changes.add(n.id),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('page:p0'), findsOneWidget);

      await tester.fling(find.byType(PageView), const Offset(-400, 0), 1000);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('page:p1'), findsOneWidget);
      expect(changes, contains('p1'));
    });
  });
}
