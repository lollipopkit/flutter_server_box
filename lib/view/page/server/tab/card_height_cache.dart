import 'dart:async';
import 'dart:math' as math;

import 'package:fl_lib/fl_lib.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/data/model/status/card_item.dart';
import 'package:server_box/view/widget/status/density.dart';

/// Caches laid-out `cards`-density heights per [StatusCardItem.cardKey] and
/// debounces commits so mid-animation heights never pollute auto-density.
final class CardHeightCache {
  CardHeightCache({
    required this.isMounted,
    required this.onCommit,
  });

  final bool Function() isMounted;
  final VoidCallback onCommit;

  final _heights = <String, ({Object state, double height})>{};
  final _pending = <String, ({Object state, double height})>{};
  int _epoch = 0;
  double? _textScale;
  double? _colWidth;
  Timer? _commitTimer;

  /// Most recently laid-out grid viewport size, or null when the grid is hidden.
  Size? lastViewport;

  /// Held density while a card is morphing into or out of detail view.
  ServerListDensity? heroDensity;

  /// What [ServerListDensity.auto] last resolved to in the grid.
  final autoDensity = ValueNotifier<ServerListDensity?>(null);
  ServerListDensity? _pendingAuto;
  bool _autoPublishScheduled = false;

  int get epoch => _epoch;

  void invalidate() {
    _heights.clear();
    _pending.clear();
    _commitTimer?.cancel();
    _epoch++;
  }

  void clearViewport() {
    lastViewport = null;
    publishAuto(null);
  }

  /// Syncs cached measurements with the current grid viewport and text scale,
  /// invalidating when column width or text scale shifts significantly.
  void syncLayout(Size viewport, double textScale) {
    lastViewport = viewport;
    final availWidth = math.max(
      0.0,
      viewport.width - MasonryList.kPadding.horizontal,
    );
    final cols = ServerListDensity.columnsFor(availWidth);
    final colWidth = (availWidth - MasonryList.kSpacing * (cols - 1)) / cols;
    final scaleChanged =
        _textScale != null && (_textScale! - textScale).abs() > 0.01;
    final widthChanged =
        _colWidth != null && (_colWidth! - colWidth).abs() > 48.0;
    if (scaleChanged || widthChanged) {
      invalidate();
      _textScale = textScale;
      _colWidth = colWidth;
    } else {
      _textScale ??= textScale;
      _colWidth ??= colWidth;
    }
  }

  /// Coalesces multiple layout passes in one frame and publishes [auto] after
  /// layout completes.
  void publishAuto(ServerListDensity? auto) {
    _pendingAuto = auto;
    if (_autoPublishScheduled) return;
    if (autoDensity.value == auto) return;
    _autoPublishScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _autoPublishScheduled = false;
      if (isMounted() && autoDensity.value != _pendingAuto) {
        autoDensity.value = _pendingAuto;
      }
    });
  }

  /// Looks up a cached height for [cardKey] if its state signature matches.
  double? lookup(String cardKey, Object state) {
    final cached = _heights[cardKey];
    if (cached != null && cached.state == state) return cached.height;
    return null;
  }

  /// Records a measured card height and schedules a trailing debounced commit.
  void record(
    String cardKey, {
    required Object state,
    required double height,
  }) {
    final pending = _pending[cardKey];
    if (pending != null) {
      if (pending.state == state && (pending.height - height).abs() <= 1.5) {
        return;
      }
    } else if (_heights[cardKey] case final cached?) {
      if (cached.state == state && (cached.height - height).abs() <= 1.5) {
        return;
      }
    }
    _pending[cardKey] = (state: state, height: height);
    // Trailing debounce waits for `ServerCard`'s `AnimatedSize` transitions to
    // settle so intermediate heights never pollute `_heights`.
    _commitTimer?.cancel();
    _commitTimer = Timer(const Duration(milliseconds: 120), _handleTimer);
  }

  void _handleTimer() {
    _commitTimer = null;
    if (!isMounted() || _pending.isEmpty) return;
    onCommit();
  }

  /// Commits pending heights whose card state is still unchanged, and prunes
  /// stale entries once the cache outgrows the visible list.
  void commitPending(
    Map<String, StatusCardItem> itemsByKey,
    Object Function(StatusCardItem item) stateOf,
  ) {
    for (final entry in _pending.entries) {
      final item = itemsByKey[entry.key];
      if (item == null) continue;
      if (stateOf(item) == entry.value.state) {
        _heights[entry.key] = entry.value;
      }
    }
    _pending.clear();
    if (_heights.length > itemsByKey.length * 2 + 32) {
      _heights.removeWhere((k, _) => !itemsByKey.containsKey(k));
    }
  }

  void dispose() {
    _commitTimer?.cancel();
    autoDensity.dispose();
  }
}
