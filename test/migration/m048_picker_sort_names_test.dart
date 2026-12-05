import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/store/migrations/all.dart';
import 'package:server_box/data/store/migrations/m048_picker_sort_names.dart';
import 'package:server_box/data/store/schema.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/data/store/tables.dart';
import 'package:server_box/view/widget/server_picker_sort.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  test(
    'upgrades a real v47 database file and converts both picker sort preferences',
    () async {
      await closeTestDb();

      TestWidgetsFlutterBinding.ensureInitialized();
      final rng = Random(47);
      FlutterSecureStorage.setMockInitialValues({
        'hivePwd': base64UrlEncode(
          Uint8List.fromList(List<int>.generate(32, (_) => rng.nextInt(256))),
        ),
      });
      SharedPreferences.setMockInitialValues({});
      await PrefStore.shared.init();

      final tmp = await Directory.systemTemp.createTemp('sb-m048-v47-');
      addTearDown(() async {
        await getIt.reset();
        await closeTables();
        await SqliteDb.close();
        if (tmp.existsSync()) await tmp.delete(recursive: true);
      });
      Paths.doc = tmp.path;
      final dbDir = Directory('${tmp.path}/store')..createSync();
      await File(
        'test/fixtures/schema/v47_store.db',
      ).copy('${dbDir.path}/${SqliteDb.fileName}');

      await SqliteDb.open(dbDir.path);
      expect(SchemaVersion.stored, 47);

      await Stores.init();
      await SchemaVersion.migrate(kSchemaMigrations);
      expect(SchemaVersion.stored, SchemaVersion.current);

      // Both picker sort settings written as ints by v47 are converted to enum names.
      expect(Stores.setting.get<Object>('sshPageSortBy'), 'added');
      expect(Stores.setting.get<Object>('remoteDesktopSortBy'), 'name');
      expect(Stores.setting.sshPageSortBy.fetch(), 'added');
      expect(Stores.setting.remoteDesktopSortBy.fetch(), 'name');
      expect(
        ServerPickerSortPref(
          sortBy: Stores.setting.sshPageSortBy,
          sortAsc: Stores.setting.sshPageSortAsc,
        ).read().field,
        ServerPickerSortField.added,
      );
      expect(
        ServerPickerSortPref(
          sortBy: Stores.setting.remoteDesktopSortBy,
          sortAsc: Stores.setting.remoteDesktopSortAsc,
        ).read().field,
        ServerPickerSortField.name,
      );
      expect(Stores.setting.timeout.fetch(), 15);
    },
  );
}
