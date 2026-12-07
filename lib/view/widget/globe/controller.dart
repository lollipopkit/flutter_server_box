import 'dart:math' as math;

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/diag.dart';
import 'package:server_box/data/model/server/geo.dart';
import 'package:server_box/view/widget/globe/overlay.dart';
import 'package:server_box/view/widget/globe/projection.dart';

/// Camera orientation, zoom, inertial coasting, idle auto-rotation, and
/// pointer/gesture physics for [GlobeView].
class GlobeController extends ChangeNotifier {
  GlobeController({
    required this.vsync,
    required this.coords,
    GeoCoord? initialCoord,
  }) {
    if (initialCoord != null) {
      _lat = initialCoord.lat;
      _lon = initialCoord.lon;
      _faced = true;
    }
  }

  final TickerProvider vsync;
  final Iterable<GeoCoord> Function() coords;

  /// How far the globe may be pushed in and out.
  ///
  /// Out stops at 1: below it the sphere is a marble in a large empty box, and
  /// there is nothing further away to see — the whole map is already on it. In
  /// stops where the sphere is about twice the short side of its box, past
  /// which the cards have nowhere left to sit around it.
  static const minZoom = 1.0;
  static const maxZoom = 3.5;

  /// How many scroll pixels double the zoom, as the exponent's divisor.
  ///
  /// Tuned against a mouse notch, which macOS reports as a `dy` of about 40:
  /// that comes to roughly 15% a notch, so half a dozen of them cross the
  /// whole range. A trackpad's stream of small deltas covers the same distance
  /// for the same physical movement, which is what the exponent buys.
  static const _kZoomPerScrollPixel = 240.0;

  /// A revolution in half a minute, so the far side arrives within fifteen
  /// seconds and the near side is readable the whole time. Fast enough to be
  /// worth waiting for, slow enough not to read as a screensaver.
  static const _kAutoDegPerSecond = 12.0;

  /// Where the globe is facing. Only the angles: the centre and the radius
  /// come from the layout on every build.
  double _lat = 20;
  double _lon = 0;
  double _zoom = 1;

  double get lat => _lat;
  double get lon => _lon;
  double get zoom => _zoom;

  /// Degrees per second, while the globe is still coasting.
  Offset _spin = Offset.zero;

  /// Whether the globe has been pointed at something on purpose.
  ///
  /// Two things set it: finding a coordinate to open facing, and the user
  /// turning the globe. After either, where it opened is no longer a question
  /// anyone is asking.
  bool _faced = false;

  Ticker? _coast;
  Duration _lastTick = Duration.zero;

  /// Turns the globe on its own while a server is hidden round the back.
  ///
  /// Half the sphere is facing away at any moment, so a server on the far side
  /// is not merely small — it is *absent*, with no dot, no card and nothing to
  /// say it exists. A globe that never moves therefore silently omits servers,
  /// and the only way to know is to guess and drag.
  ///
  /// Stopped for good by the first touch, and never resumed: a globe that
  /// starts turning again after being aimed somewhere is a globe fighting the
  /// person using it. It also stops on its own once nothing is hidden, so an
  /// install whose servers all sit on one face turns until they are all in
  /// view and then holds still.
  Ticker? _auto;
  Duration _lastAutoTick = Duration.zero;
  bool _autoAllowed = true;

  /// Whether the device has asked for less movement.
  ///
  /// Then the globe moves only while a finger is on it: no idle turn, no coast
  /// after a flick, and the entrance is a fade without the zoom. Dragging still
  /// turns it — that movement is the user's own, and follows their hand.
  bool _reduceMotion = false;
  bool get reduceMotion => _reduceMotion;

  double _scaleAtStart = 1;

  /// Whether this globe has been touched, so it is said once rather than per
  /// gesture — a drag is a stream of them.
  bool _handled = false;

  GlobeCamera cameraFor(double radius, Offset center) =>
      GlobeCamera(lat: _lat, lon: _lon, center: center, radius: radius);

  void setReduceMotion(bool value) {
    _reduceMotion = value;
    if (_reduceMotion) _stopCoasting();
    syncAutoRotation();
  }

  /// Faces [coord] if the globe has not yet been aimed at anything or touched.
  bool faceIfUnfaced(GeoCoord? coord) {
    if (_faced || coord == null) return false;
    _faced = true;
    _lat = coord.lat;
    _lon = coord.lon;
    notifyListeners();
    return true;
  }

  void onScaleStart(ScaleStartDetails details) {
    _stopCoasting();
    // The first touch ends it, whatever the touch turns out to be — a drag, a
    // pinch, or a tap that selects a server. All three mean someone is looking
    // at something, and none of them wants the globe to keep moving.
    stopAutoRotation();
    _reportHandled('gesture');
    _scaleAtStart = _zoom;
    // Whatever it was going to open facing, it is being aimed by hand now.
    _faced = true;
  }

  /// That someone moved the globe by hand, and with what.
  ///
  /// The globe turns on its own precisely because half of it is facing away,
  /// and whether that is enough is whether people still reach for it. [how]
  /// separates the gesture path from the pointer-signal one, which are
  /// different code reached by different hardware — a wheel is not routed
  /// through the gesture arena at all, and for a while nothing handled it, so
  /// the globe did nothing on a desktop with a mouse.
  void _reportHandled(String how) {
    if (_handled) return;
    _handled = true;
    Diag.crumb(SbDiag.globe, 'turned', data: {'how': how});
  }

  void onScaleUpdate(ScaleUpdateDetails details, double radius) {
    if (details.scale != 1) {
      _zoom = (_scaleAtStart * details.scale).clamp(minZoom, maxZoom);
    }
    final moved = cameraFor(radius, Offset.zero).drag(details.focalPointDelta);
    _lat = moved.lat;
    _lon = moved.lon;
    notifyListeners();
  }

  /// Multiplies the zoom, which is the only way to change it that behaves.
  ///
  /// Zoom is a *ratio*, so a step has to be one too: adding a constant would
  /// move 1.0 → 1.2 by a fifth and 3.0 → 3.2 by a fifteenth, and a wheel notch
  /// would do visibly less the further in it got.
  void _zoomBy(double factor) {
    final next = (_zoom * factor).clamp(minZoom, maxZoom);
    if (next == _zoom) return;
    _zoom = next;
    notifyListeners();
  }

  /// A wheel, or a trackpad pinch that arrives as a signal rather than as a
  /// gesture.
  ///
  /// **The whole reason this exists**: `onScaleUpdate` never sees a mouse.
  /// `ScaleGestureRecognizer` is fed by pointers and trackpad pan-zoom events,
  /// and a wheel is neither — it is a `PointerSignalEvent`, which no gesture
  /// recognizer competes for. So the globe zoomed on a phone and on a
  /// trackpad, and did nothing at all on a desktop with a mouse.
  ///
  /// Not zoomed toward the cursor: the projection puts the sphere at the
  /// middle of the box and has nowhere to put it instead, so zooming anywhere
  /// but the centre would need a camera offset that does not exist. Zooming
  /// about the middle is the honest version of what this can do.
  void onPointerSignal(PointerSignalEvent event) {
    switch (event) {
      case final PointerScrollEvent e:
        // Up is in, which is the direction every map and every document
        // agrees on. `exp` rather than a fixed step per notch so a trackpad's
        // stream of small deltas and a mouse's few large ones cover the same
        // distance for the same physical movement.
        if (e.scrollDelta.dy == 0) return;
        _reportHandled('scroll');
        _zoomBy(math.exp(-e.scrollDelta.dy / _kZoomPerScrollPixel));
      case final PointerScaleEvent e:
        // A trackpad pinch on a platform that reports it as a signal instead
        // of as pan-zoom events. Where both arrive, the gesture wins and this
        // is never called.
        if (e.scale <= 0) return;
        _reportHandled('pinch');
        _zoomBy(e.scale);
      default:
        return;
    }
  }

  void onScaleEnd(ScaleEndDetails details, double radius) {
    final velocity = details.velocity.pixelsPerSecond;
    // Below this the globe is being let go rather than thrown, and coasting
    // from it reads as the globe drifting on its own.
    if (velocity.distance < 60 || radius <= 0 || _reduceMotion) return;
    const perRadian = 180 / math.pi;
    _spin = Offset(
      -velocity.dx / radius * perRadian,
      velocity.dy / radius * perRadian,
    );
    _startCoasting();
  }

  void _startCoasting() {
    _coast?.dispose();
    _lastTick = Duration.zero;
    _coast = vsync.createTicker(_onCoastTick)..start();
  }

  void _stopCoasting() {
    _coast?.dispose();
    _coast = null;
    _spin = Offset.zero;
  }

  /// Friction, integrated properly rather than multiplied once per frame.
  ///
  /// `v *= 0.92` per frame ties how far the globe coasts to the refresh rate:
  /// the same flick travels twice as far at 120 Hz as at 60. Raising the decay
  /// to the power of the elapsed time is the same curve at any frame rate.
  void _onCoastTick(Duration elapsed) {
    final dt = _lastTick == Duration.zero
        ? 1 / 60
        : (elapsed - _lastTick).inMicroseconds / 1e6;
    _lastTick = elapsed;
    if (dt <= 0) return;

    const decayPerSecond = 0.06;
    _lon = _wrapLon(_lon + _spin.dx * dt);
    _lat = (_lat + _spin.dy * dt).clamp(-90.0, 90.0);
    _spin = _spin * math.pow(decayPerSecond, dt).toDouble();
    notifyListeners();

    // A degree a second is slower than anyone can see, and a ticker that never
    // stops holds a frame callback and the screen awake for the life of the
    // page.
    if (_spin.distance < 1) _stopCoasting();
  }

  /// Whether any server is on the half of the sphere facing away.
  ///
  /// Radius-free: [GlobePoint.depth] comes out of the rotation applied to a
  /// unit vector, and the radius only scales where the point lands on screen.
  /// So this can be asked outside `build`, where the real camera is, which is
  /// what lets the ticker decide whether to keep running.
  bool get _anyHidden {
    final list = coords();
    if (list.isEmpty) return false;
    final projection = GlobeProjection(cameraFor(1, Offset.zero));
    for (final coord in list) {
      if (!projection.project(coord).visible) return true;
    }
    return false;
  }

  /// Starts or stops the idle rotation to match what is on screen.
  ///
  /// Called from the places the answer can change — the first build, a new
  /// list of servers, and each tick — rather than from `build`, which must not
  /// start tickers and would ask on every frame of an unrelated animation.
  void syncAutoRotation() {
    final want =
        _autoAllowed && !_reduceMotion && _coast == null && _anyHidden;
    if (want == (_auto != null)) return;
    if (want) {
      _lastAutoTick = Duration.zero;
      _auto = vsync.createTicker(_onAutoTick)..start();
    } else {
      _auto?.dispose();
      _auto = null;
    }
  }

  /// Refuses to turn the globe again for the life of this widget.
  void stopAutoRotation() {
    _autoAllowed = false;
    _auto?.dispose();
    _auto = null;
  }

  void _onAutoTick(Duration elapsed) {
    final dt = _lastAutoTick == Duration.zero
        ? 1 / 60
        : (elapsed - _lastAutoTick).inMicroseconds / 1e6;
    _lastAutoTick = elapsed;
    if (dt <= 0) return;

    // Longitude only. Drifting in latitude as well would wander towards a pole
    // and spend the trip showing ice.
    _lon = _wrapLon(_lon + _kAutoDegPerSecond * dt);
    notifyListeners();
    syncAutoRotation();
  }

  /// Finds the nearest visible item within a finger's radius of [localPosition].
  String? hitTest(
    Offset localPosition,
    double radius,
    Offset center,
    List<GlobeItem> items,
  ) {
    final projection = GlobeProjection(cameraFor(radius, center));
    String? hit;
    var best = double.infinity;
    for (final item in items) {
      final point = projection.project(item.coord);
      if (!point.visible) continue;
      final distance = (point.offset - localPosition).distance;
      // A dot is 3 px; the target around it is a finger.
      if (distance > 24 || distance >= best) continue;
      best = distance;
      hit = item.id;
    }
    return hit;
  }

  static double _wrapLon(double lon) {
    var wrapped = (lon + 180) % 360;
    if (wrapped < 0) wrapped += 360;
    return wrapped - 180;
  }

  @override
  void dispose() {
    _coast?.dispose();
    _auto?.dispose();
    super.dispose();
  }
}
