import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/data/model/bmc/bmc_target.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/uptimer/uptimer.dart';

/// Category of a [StatusCardItem], used for type filtering on the Status tab.
enum StatusCardKind { server, bmc, uptimer }

/// One entry rendered on the Status tab grid, search, grouping, sorting, and
/// bulk selection.
///
/// Each concrete subtype wraps an independent domain entity so adding future
/// card types (e.g. uptime probes) does not bloat `Spi` or host-only features.
sealed class StatusCardItem {
  const StatusCardItem();

  /// Category this card belongs to.
  StatusCardKind get kind;

  /// Stable, type-namespaced key used for widget keys, selection, and
  /// per-card UI preferences (`srv:<id>`, `bmc:<id>`, ...).
  String get cardKey;

  /// Underlying entity id within its own store.
  String get id;

  /// Display title used for alphabetical sorting and text search.
  String get name;

  /// Address or host string included in text search.
  String get displayAddr;

  /// Tags associated with this item for filtering and tag grouping.
  List<String> get tags;
}

final class ServerCardItem extends StatusCardItem {
  const ServerCardItem(this.spi);

  final Spi spi;

  static String keyOf(String id) => 'srv:$id';

  @override
  StatusCardKind get kind => StatusCardKind.server;

  @override
  String get cardKey => keyOf(spi.id);

  @override
  String get id => spi.id;

  @override
  String get name => spi.name;

  @override
  String get displayAddr => SpiRouteQuery.displayAddrOf(spi);

  @override
  List<String> get tags => spi.tags ?? const [];

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is ServerCardItem && other.spi == spi);

  @override
  int get hashCode => spi.hashCode;
}

final class BmcCardItem extends StatusCardItem {
  const BmcCardItem(this.target);

  final BmcTarget target;

  static String keyOf(String id) => 'bmc:$id';

  @override
  StatusCardKind get kind => StatusCardKind.bmc;

  @override
  String get cardKey => keyOf(target.id);

  @override
  String get id => target.id;

  @override
  String get name => target.name;

  @override
  String get displayAddr => target.displayAddr;

  @override
  List<String> get tags => target.tags ?? const [];

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BmcCardItem && other.target == target);

  @override
  int get hashCode => target.hashCode;
}

final class UptimerCardItem extends StatusCardItem {
  const UptimerCardItem(this.monitor);

  final UptimerMonitorCard monitor;

  static String keyOf(int id) => 'up:$id';

  @override
  StatusCardKind get kind => StatusCardKind.uptimer;

  @override
  String get cardKey => keyOf(monitor.id);

  @override
  String get id => '${monitor.id}';

  @override
  String get name => monitor.name;

  @override
  String get displayAddr => monitor.displayAddr;

  @override
  List<String> get tags =>
      monitor.groupName != null && monitor.groupName!.isNotEmpty
      ? [monitor.groupName!]
      : const [];

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is UptimerCardItem && other.monitor == monitor);

  @override
  int get hashCode => monitor.hashCode;
}
