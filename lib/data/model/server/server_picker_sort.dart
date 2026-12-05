import 'package:fl_lib/fl_lib.dart';

/// How a server picker orders its list.
///
/// Stored by [name] under `sshPageSortBy` / `remoteDesktopSortBy`; legacy
/// `Enum.index` integers from older builds are still accepted on read.
enum ServerPickerSortField {
  name,
  added;

  static ServerPickerSortField fromStored(Object? stored) => switch (stored) {
    final String raw =>
      values.firstWhereOrNull((field) => field.name == raw) ?? name,
    // TODO: remove once no device syncs legacy int indices.
    final int index when index >= 0 && index < values.length => values[index],
    _ => name,
  };
}
