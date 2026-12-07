import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/data/model/server/geo.dart';
import 'package:server_box/view/widget/globe/controller.dart';
import 'package:server_box/view/widget/globe/overlay.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  GeoCoord coord(double lat, double lon) => GeoCoord.tryNew(lat, lon)!;

  GlobeController makeController({
    List<GeoCoord> coords = const [],
    GeoCoord? initialCoord,
  }) => GlobeController(
    vsync: const TestVSync(),
    coords: () => coords,
    initialCoord: initialCoord,
  );

  group('GlobeController initialization & facing', () {
    test('uses default orientation when no initialCoord is given', () {
      final ctrl = makeController();
      addTearDown(ctrl.dispose);

      expect(ctrl.lat, 20);
      expect(ctrl.lon, 0);
      expect(ctrl.zoom, 1);
      expect(ctrl.reduceMotion, isFalse);
    });

    test('faces initialCoord and ignores subsequent faceIfUnfaced calls', () {
      final ctrl = makeController(
        initialCoord: coord(35.6, 139.7),
      );
      addTearDown(ctrl.dispose);

      expect(ctrl.lat, 35.6);
      expect(ctrl.lon, 139.7);
      expect(
        ctrl.faceIfUnfaced(coord(51.5, -0.1)),
        isFalse,
      );
      expect(ctrl.lat, 35.6);
    });

    test('faceIfUnfaced sets orientation once and notifies listeners', () {
      final ctrl = makeController();
      addTearDown(ctrl.dispose);

      var notifications = 0;
      ctrl.addListener(() => notifications++);

      expect(ctrl.faceIfUnfaced(null), isFalse);
      expect(notifications, 0);

      expect(
        ctrl.faceIfUnfaced(coord(-33.9, 151.2)),
        isTrue,
      );
      expect(ctrl.lat, -33.9);
      expect(ctrl.lon, 151.2);
      expect(notifications, 1);

      expect(
        ctrl.faceIfUnfaced(coord(40.7, -74.0)),
        isFalse,
      );
      expect(notifications, 1);
    });
  });

  group('GlobeController gestures & pointer signals', () {
    test('onScaleStart/Update drags camera and clamps zoom', () {
      final ctrl = makeController();
      addTearDown(ctrl.dispose);

      ctrl.onScaleStart(ScaleStartDetails());
      // Once touched, faceIfUnfaced must not override manual aim.
      expect(
        ctrl.faceIfUnfaced(coord(10, 20)),
        isFalse,
      );

      final startLat = ctrl.lat;
      final startLon = ctrl.lon;
      ctrl.onScaleUpdate(
        ScaleUpdateDetails(
          focalPointDelta: const Offset(40, 20),
          scale: 2.0,
        ),
        200,
      );
      expect(ctrl.zoom, 2.0);
      expect(ctrl.lon, isNot(startLon));
      expect(ctrl.lat, isNot(startLat));

      // Zoom clamps at maxZoom and minZoom.
      ctrl.onScaleUpdate(ScaleUpdateDetails(scale: 10.0), 200);
      expect(ctrl.zoom, GlobeController.maxZoom);
      ctrl.onScaleUpdate(ScaleUpdateDetails(scale: 0.1), 200);
      expect(ctrl.zoom, GlobeController.minZoom);
    });

    test('onPointerSignal zooms on scroll and pinch signals', () {
      final ctrl = makeController();
      addTearDown(ctrl.dispose);

      // Zero scroll delta is a no-op.
      ctrl.onPointerSignal(const PointerScrollEvent(scrollDelta: Offset.zero));
      expect(ctrl.zoom, 1.0);

      // Negative dy scrolls in (zoom > 1).
      ctrl.onPointerSignal(
        const PointerScrollEvent(scrollDelta: Offset(0, -120)),
      );
      final afterScrollIn = ctrl.zoom;
      expect(afterScrollIn, greaterThan(1.0));

      // Positive dy scrolls out back toward minZoom.
      ctrl.onPointerSignal(
        const PointerScrollEvent(scrollDelta: Offset(0, 1200)),
      );
      expect(ctrl.zoom, GlobeController.minZoom);

      // Pinch scale signal multiplies zoom; non-positive scale is ignored.
      ctrl.onPointerSignal(const PointerScaleEvent(scale: 0));
      expect(ctrl.zoom, GlobeController.minZoom);
      ctrl.onPointerSignal(const PointerScaleEvent(scale: 2.2));
      expect(ctrl.zoom, closeTo(2.2, 1e-6));
    });
  });

  group('GlobeController coasting & auto-rotation', () {
    testWidgets('coasts after fast flick and decays to a stop', (
      tester,
    ) async {
      final ctrl = makeController(initialCoord: coord(0, 0));
      addTearDown(ctrl.dispose);

      ctrl.onScaleStart(ScaleStartDetails());
      ctrl.onScaleEnd(
        ScaleEndDetails(velocity: const Velocity(pixelsPerSecond: Offset(600, 0))),
        200,
      );
      final initialLon = ctrl.lon;

      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));
      expect(ctrl.lon, isNot(initialLon));

      // Setting reduceMotion stops coasting immediately.
      ctrl.setReduceMotion(true);
      final stoppedLon = ctrl.lon;
      await tester.pump(const Duration(milliseconds: 100));
      expect(ctrl.lon, stoppedLon);
    });

    testWidgets('ignores slow flicks and radius <= 0', (tester) async {
      final ctrl = makeController(initialCoord: coord(0, 0));
      addTearDown(ctrl.dispose);

      ctrl.onScaleEnd(
        ScaleEndDetails(velocity: const Velocity(pixelsPerSecond: Offset(20, 0))),
        200,
      );
      ctrl.onScaleEnd(
        ScaleEndDetails(velocity: const Velocity(pixelsPerSecond: Offset(500, 0))),
        0,
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(ctrl.lon, 0);
    });

    testWidgets('auto-rotates when a coord is hidden and stops on stopAutoRotation', (
      tester,
    ) async {
      final ctrl = makeController(
        initialCoord: coord(0, 0),
        coords: [coord(0, 180)],
      );
      addTearDown(ctrl.dispose);

      ctrl.syncAutoRotation();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 100));
      expect(ctrl.lon, greaterThan(0));

      ctrl.stopAutoRotation();
      final stoppedLon = ctrl.lon;
      ctrl.syncAutoRotation();
      await tester.pump(const Duration(milliseconds: 100));
      expect(ctrl.lon, stoppedLon);
    });

    testWidgets('does not auto-rotate when all coords are visible', (
      tester,
    ) async {
      final ctrl = makeController(
        initialCoord: coord(0, 0),
        coords: [coord(0, 0)],
      );
      addTearDown(ctrl.dispose);

      ctrl.syncAutoRotation();
      await tester.pump(const Duration(milliseconds: 100));
      expect(ctrl.lon, 0);
    });
  });

  group('GlobeController.hitTest', () {
    test('returns nearest visible item within 24px and ignores back-side items', () {
      final ctrl = makeController(initialCoord: coord(0, 0));
      addTearDown(ctrl.dispose);

      const center = Offset(200, 200);
      const radius = 150.0;
      final items = [
        GlobeItem(
          id: 'front',
          coord: coord(0, 0),
          color: Colors.green,
          card: const SizedBox.shrink(),
        ),
        GlobeItem(
          id: 'back',
          coord: coord(0, 180),
          color: Colors.red,
          card: const SizedBox.shrink(),
        ),
      ];

      expect(ctrl.hitTest(center, radius, center, items), 'front');
      expect(
        ctrl.hitTest(center + const Offset(10, 0), radius, center, items),
        'front',
      );
      expect(
        ctrl.hitTest(center + const Offset(40, 0), radius, center, items),
        isNull,
      );
    });
  });
}
