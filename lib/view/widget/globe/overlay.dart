import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:server_box/data/model/server/geo.dart';
import 'package:server_box/view/widget/globe/layout.dart';
import 'package:server_box/view/widget/globe/projection.dart';

/// One server as the globe needs it: a place, a colour, and a card.
final class GlobeItem {
  const GlobeItem({
    required this.id,
    required this.coord,
    required this.color,
    required this.card,
  });

  final String id;
  final GeoCoord coord;

  /// The status colour, used for the dot and nothing else.
  final Color color;

  /// What floats above the globe. Built by the caller, because a server card
  /// is the caller's business — this widget knows where things are, not what
  /// they say.
  final Widget card;
}

/// How far [GlobeView.action] sits from the two edges it is pinned to.
const kGlobeActionInset = 8.0;

/// Computes de-overlapped card placements around the globe, keeping cards out
/// of the unplaced strip along the bottom and the corner action control.
List<GlobePlacement> placeGlobeItems({
  required List<GlobeItem> items,
  required GlobeProjection projection,
  required Size size,
  required Offset center,
  required Size cardSize,
  required double unplacedHeight,
  required Size actionSize,
}) {
  final anchors = <GlobeAnchor>[];
  for (final item in items) {
    final point = projection.project(item.coord);
    // A card for a server on the far side would sit on the globe pointing at
    // nothing. It comes back when the server rotates into view.
    if (!point.visible) continue;
    anchors.add((
      id: item.id,
      at: point.offset,
      depth: point.depth,
      size: cardSize,
    ));
  }
  if (anchors.isEmpty) return const [];
  // Short of the unplaced strip, which is painted over this — it is the last
  // child of the `Stack` and `Positioned` against the bottom. A card laid out
  // under it was drawn beneath its gradient and its chips: unreadable,
  // untappable, and with its leader line running into the strip and stopping.
  //
  // Only the *cards* are kept out. The dots stay where the projection puts
  // them, because a dot is on the globe rather than beside it, and moving one
  // would be drawing the server somewhere it is not.
  final free = math.max(size.height - unplacedHeight, cardSize.height);
  return layoutGlobeCards(
    anchors: anchors,
    bounds: Rect.fromLTWH(0, 0, size.width, free),
    globeCenter: center,
    // The corner control, as something already sitting there. A corner is
    // not a band, so it is kept off rather than cut out of the bounds — see
    // [layoutGlobeCards].
    reserved: [
      if (!actionSize.isEmpty)
        Rect.fromLTWH(
          size.width - kGlobeActionInset - actionSize.width,
          kGlobeActionInset,
          actionSize.width,
          actionSize.height,
        ),
    ],
  );
}

/// The strip along the bottom for servers with nowhere to be drawn.
///
/// Scrolls horizontally rather than wrapping, so however many there are the
/// globe keeps the height it had — a strip that grew upward would change the
/// radius, which would move every card.
class GlobeUnplacedStrip extends StatelessWidget {
  const GlobeUnplacedStrip({
    super.key,
    required this.unplaced,
    this.label,
    this.action,
  });

  final List<Widget> unplaced;
  final String? label;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        // Fades in rather than sitting on a hard edge, so it reads as being
        // below the globe rather than as a panel over it.
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            scheme.surface.withValues(alpha: 0),
            scheme.surface.withValues(alpha: 0.9),
          ],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 20, 12, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 6),
              child: Row(
                children: [
                  if (label case final label?)
                    Flexible(
                      child: Text(
                        label,
                        style: TextStyle(fontSize: 11, color: scheme.outline),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ?action,
                ],
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                spacing: 8,
                children: unplaced,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
