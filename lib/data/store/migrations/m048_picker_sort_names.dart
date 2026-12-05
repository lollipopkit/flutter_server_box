import 'package:server_box/data/model/server/server_picker_sort.dart';
import 'package:server_box/data/store/schema.dart';
import 'package:server_box/data/store/setting.dart';

/// Rewrites `sshPageSortBy` and `remoteDesktopSortBy` from legacy `Enum.index`
/// integers to `ServerPickerSortField.name` strings.
class PickerSortNamesMigration extends SettingsMigration {
  const PickerSortNamesMigration();

  static const appliedAt = 48;
  static const keys = ['sshPageSortBy', 'remoteDesktopSortBy'];

  @override
  int get from => appliedAt;

  @override
  Future<void> apply() async => applySync();

  @override
  void applySync() {
    final store = SettingStore.resolve();
    for (final key in keys) {
      final raw = store.get<Object>(key);
      if (raw is int) {
        final ok = store.set(
          key,
          ServerPickerSortField.fromStored(raw).name,
          updateLastUpdateTsOnSet: false,
        );
        if (!ok) throw StateError('m048: writing "$key" failed');
      }
    }
  }
}
