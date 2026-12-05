import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/store/migrations/all.dart';
import 'package:server_box/data/store/migrations/m048_picker_sort_names.dart';
import 'package:server_box/data/store/schema.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/view/widget/server_picker_sort.dart';

import '../helpers/test_db.dart';

void main() {
  setUp(openTestDb);
  tearDown(closeTestDb);

  test('is registered at v48 and listed for backup restores', () {
    expect(const PickerSortNamesMigration().from, 48);
    expect(const PickerSortNamesMigration().olderBuildsRead, isFalse);
    expect(
      kSchemaMigrations.whereType<PickerSortNamesMigration>(),
      hasLength(1),
    );
    expect(
      kRestoreSettingsMigrations.whereType<PickerSortNamesMigration>(),
      hasLength(1),
    );
    expect(kSchemaMigrations.last.from, SchemaVersion.current - 1);
  });

  test('rewrites legacy integer indices to enum names without bumping ts', () async {
    Stores.setting.set('sshPageSortBy', 1, updateLastUpdateTsOnSet: false);
    Stores.setting.set('remoteDesktopSortBy', 0, updateLastUpdateTsOnSet: false);
    final beforeTs = Stores.setting.lastUpdateTs;

    await const PickerSortNamesMigration().apply();
    // Idempotent re-run.
    await const PickerSortNamesMigration().apply();

    expect(Stores.setting.get<Object>('sshPageSortBy'), 'added');
    expect(Stores.setting.get<Object>('remoteDesktopSortBy'), 'name');
    expect(Stores.setting.sshPageSortBy.fetch(), 'added');
    expect(Stores.setting.remoteDesktopSortBy.fetch(), 'name');
    expect(Stores.setting.lastUpdateTs, beforeTs);
  });

  test('out-of-range legacy integers fall back to name', () async {
    Stores.setting.set('sshPageSortBy', 99, updateLastUpdateTsOnSet: false);
    Stores.setting.set('remoteDesktopSortBy', -1, updateLastUpdateTsOnSet: false);

    await const PickerSortNamesMigration().apply();

    expect(Stores.setting.get<Object>('sshPageSortBy'), 'name');
    expect(Stores.setting.get<Object>('remoteDesktopSortBy'), 'name');
  });

  test('property reader decodes legacy int values before migration runs', () {
    Stores.setting.set('sshPageSortBy', 1, updateLastUpdateTsOnSet: false);
    final pref = ServerPickerSortPref(
      sortBy: Stores.setting.sshPageSortBy,
      sortAsc: Stores.setting.sshPageSortAsc,
    );

    expect(pref.read().field, ServerPickerSortField.added);

    pref.write(
      const ServerPickerSortOrder(ServerPickerSortField.added, ascending: false),
    );
    expect(Stores.setting.get<Object>('sshPageSortBy'), 'added');
    expect(pref.read().field, ServerPickerSortField.added);
    expect(pref.read().ascending, isFalse);
  });
}
