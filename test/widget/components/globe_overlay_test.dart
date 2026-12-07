import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/data/model/server/geo.dart';
import 'package:server_box/view/widget/globe/overlay.dart';
import 'package:server_box/view/widget/globe/projection.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  GeoCoord coord(double lat, double lon) => GeoCoord.tryNew(lat, lon)!;

  group('placeGlobeItems', () {
    const size = Size(600, 500);
    const center = Offset(300, 220);
    const cardSize = Size(120, 44);

    GlobeProjection makeProjection() => GlobeProjection(
      const GlobeCamera(lat: 0, lon: 0, center: center, radius: 140),
    );

    test('returns empty list when no items are visible', () {
      final projection = makeProjection();
      expect(
        placeGlobeItems(
          items: const [],
          projection: projection,
          size: size,
          center: center,
          cardSize: cardSize,
          unplacedHeight: 0,
          actionSize: Size.zero,
        ),
        isEmpty,
      );

      final hidden = placeGlobeItems(
        items: [
          GlobeItem(
            id: 'far-side',
            coord: coord(0, 180),
            color: Colors.red,
            card: const SizedBox.shrink(),
          ),
        ],
        projection: projection,
        size: size,
        center: center,
        cardSize: cardSize,
        unplacedHeight: 0,
        actionSize: Size.zero,
      );
      expect(hidden, isEmpty);
    });

    test('keeps placed cards above unplacedHeight band and off corner action', () {
      final projection = makeProjection();
      const unplacedHeight = 110.0;
      const actionSize = Size(80, 40);
      final actionRect = Rect.fromLTWH(
        size.width - kGlobeActionInset - actionSize.width,
        kGlobeActionInset,
        actionSize.width,
        actionSize.height,
      );

      final placements = placeGlobeItems(
        items: [
          GlobeItem(
            id: 'a',
            coord: coord(0, 0),
            color: Colors.green,
            card: const SizedBox.shrink(),
          ),
          GlobeItem(
            id: 'b',
            coord: coord(-35, 25),
            color: Colors.blue,
            card: const SizedBox.shrink(),
          ),
          GlobeItem(
            id: 'c',
            coord: coord(45, 45),
            color: Colors.orange,
            card: const SizedBox.shrink(),
          ),
        ],
        projection: projection,
        size: size,
        center: center,
        cardSize: cardSize,
        unplacedHeight: unplacedHeight,
        actionSize: actionSize,
      );

      expect(placements, hasLength(3));
      for (final p in placements) {
        expect(p.rect.bottom, lessThanOrEqualTo(size.height - unplacedHeight + 0.01));
        expect(p.rect.overlaps(actionRect), isFalse);
      }
    });
  });

  group('GlobeUnplacedStrip', () {
    testWidgets('renders label, action, and horizontally scrollable items', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GlobeUnplacedStrip(
              label: 'Unplaced',
              action: const Icon(Icons.info_outline),
              unplaced: const [
                Chip(label: Text('srv-1')),
                Chip(label: Text('srv-2')),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Unplaced'), findsOneWidget);
      expect(find.byIcon(Icons.info_outline), findsOneWidget);
      expect(find.text('srv-1'), findsOneWidget);
      expect(find.text('srv-2'), findsOneWidget);

      final scroll = tester.widget<SingleChildScrollView>(
        find.byType(SingleChildScrollView),
      );
      expect(scroll.scrollDirection, Axis.horizontal);
    });

    testWidgets('omits label and action cleanly when null', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: GlobeUnplacedStrip(
              unplaced: [Text('only-item')],
            ),
          ),
        ),
      );

      expect(find.text('only-item'), findsOneWidget);
      expect(find.byType(Flexible), findsNothing);
    });
  });
}
