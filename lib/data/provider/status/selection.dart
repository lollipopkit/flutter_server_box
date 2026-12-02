import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:server_box/data/model/status/card_item.dart';
import 'package:server_box/data/provider/bmc/selection.dart';
import 'package:server_box/data/provider/server/selection.dart';
import 'package:server_box/data/provider/uptimer/selection.dart';

/// Which Status tab item is open in the wide two-pane detail host.
///
/// Backed by `serverSelectionProvider` (kept untouched for existing deep links,
/// tray, Agent screen awareness, and tests), `bmcSelectionProvider`, and
/// `uptimerSelectionProvider`, mutually exclusive.
abstract final class StatusSelection {
  static String? watchCardKey(WidgetRef ref) {
    final serverId = ref.watch(serverSelectionProvider);
    final bmcId = ref.watch(bmcSelectionProvider);
    final uptimerId = ref.watch(uptimerSelectionProvider);
    if (serverId != null) return ServerCardItem.keyOf(serverId);
    if (bmcId != null) return BmcCardItem.keyOf(bmcId);
    if (uptimerId != null) return UptimerCardItem.keyOf(uptimerId);
    return null;
  }

  static void selectItem(WidgetRef ref, StatusCardItem? item) {
    switch (item) {
      case null:
        ref.read(serverSelectionProvider.notifier).select(null);
        ref.read(bmcSelectionProvider.notifier).select(null);
        ref.read(uptimerSelectionProvider.notifier).select(null);
      case ServerCardItem(:final spi):
        ref.read(bmcSelectionProvider.notifier).select(null);
        ref.read(uptimerSelectionProvider.notifier).select(null);
        ref.read(serverSelectionProvider.notifier).select(spi.id);
      case BmcCardItem(:final target):
        ref.read(serverSelectionProvider.notifier).select(null);
        ref.read(uptimerSelectionProvider.notifier).select(null);
        ref.read(bmcSelectionProvider.notifier).select(target.id);
      case UptimerCardItem(:final monitor):
        ref.read(serverSelectionProvider.notifier).select(null);
        ref.read(bmcSelectionProvider.notifier).select(null);
        ref.read(uptimerSelectionProvider.notifier).select(monitor.id);
    }
  }
}
