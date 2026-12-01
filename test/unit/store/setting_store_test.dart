/// The settings fixups, now that they are a schema step rather than two
/// methods each gating themselves on a flag key of their own.
///
/// Both bodies are idempotent against data they have already converted, but
/// that is not the whole of it: somebody who took Agent back out of their home
/// tabs holds exactly the legacy four again, and the flag is the only thing
/// that tells "never offered" from "offered and declined".
library;

import 'package:fl_lib/fl_lib.dart' as lib show isMacOS;
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/terminal/theme_mode.dart';
import 'package:server_box/data/store/migrations/m008_settings_fixups.dart';
import 'package:server_box/data/store/setting.dart';
import '../../helpers/test_db.dart';

void main() {
  late SettingStore store;
  late SettingsFixupsMigration migration;

  setUp(() async {
    await openTestDb();
    store = SettingStore();
    migration = SettingsFixupsMigration();
  });

  tearDown(closeTestDb);

  test('it is the step that follows the one before it', () {
    // A gap between `from` and `SchemaVersion.current` is a launch that throws
    // `Missing schema migration`, and an overlap is a step that never runs.
    expect(migration.from, 8);
  });

  group('home tabs', () {
    test('adds Agent to the legacy default set', () async {
      store.set('homeTabs', ['server', 'ssh', 'file', 'snippet']);

      await migration.apply();

      expect(store.get<List<Object?>>('homeTabs'), [
        'server',
        'ssh',
        'file',
        'snippet',
        'agent',
      ]);
    });

    test('leaves a custom configuration alone', () async {
      store.set('homeTabs', ['server', 'ssh']);

      await migration.apply();

      expect(store.get<List<Object?>>('homeTabs'), ['server', 'ssh']);
    });

    test('leaves a set that already contains Agent alone', () async {
      store.set('homeTabs', ['server', 'ssh', 'file', 'snippet', 'agent']);

      await migration.apply();

      expect(store.get<List<Object?>>('homeTabs'), [
        'server',
        'ssh',
        'file',
        'snippet',
        'agent',
      ]);
    });

    test('does not put Agent back after somebody removed it', () async {
      // The case the flag exists for. The tab set is the legacy four again, so
      // the body alone cannot tell this apart from an install that was never
      // offered Agent — and re-adding it would overrule a deliberate choice.
      store.set('homeTabsAgentMigrated', true);
      store.set('homeTabs', ['server', 'ssh', 'file', 'snippet']);

      await migration.apply();

      expect(store.get<List<Object?>>('homeTabs'), ['server', 'ssh', 'file', 'snippet']);
    });

    test('and running the step twice is the same as running it once', () async {
      store.set('homeTabs', ['server', 'ssh', 'file', 'snippet']);
      await migration.apply();
      // The flag is gone by now, so the second pass is carried entirely by the
      // body's own idempotence.
      expect(store.get<bool>('homeTabsAgentMigrated'), isNull);

      await migration.apply();

      expect(store.get<List<Object?>>('homeTabs'), [
        'server',
        'ssh',
        'file',
        'snippet',
        'agent',
      ]);
    });
  });

  group('sshConnectionMode', () {
    test('0 was the built-in client', () async {
      store.set('sshConnectionMode', 0);

      await migration.apply();

      expect(store.get<bool>('sshConnectionMode'), isFalse);
    });

    test('1 was the system one', () async {
      store.set('sshConnectionMode', 1);

      await migration.apply();

      expect(store.get<bool>('sshConnectionMode'), isTrue);
    });

    test('-1 was auto, which is per platform', () async {
      store.set('sshConnectionMode', -1);

      await migration.apply();

      expect(store.get<bool>('sshConnectionMode'), !lib.isMacOS);
    });

    test('a value already converted is left as it is', () async {
      store.set('sshConnectionMode', true);

      await migration.apply();

      expect(store.get<bool>('sshConnectionMode'), isTrue);
    });

    test('an int is converted even where the flag says it was done', () async {
      // The flag answers "has this device been offered it already", which is
      // the tab set's question, not this one — there is nothing here for the
      // user to have undone. An `int` is a value written before the
      // conversion, whatever any flag says.
      //
      // Reading the flag made the answer wrong on the path that needs this
      // most: a restore of a pre-v9 file writes the flag back *alongside* the
      // int, so the step declared itself done over a value it had never seen,
      // and `sshConnectionMode` stayed an int that
      // `propertyDefault('sshConnectionMode', false)` cannot read.
      store.set('sshConnectionModeMigrated', true);
      store.set('sshConnectionMode', 0);

      await migration.apply();

      expect(store.get<bool>('sshConnectionMode'), isFalse);
    });

    test('nothing stored is nothing to do', () async {
      await migration.apply();

      expect(store.get<Object>('sshConnectionMode'), isNull);
    });
  });

  group('retiring the flags', () {
    test('the step itself leaves them alone', () async {
      store.set('homeTabsAgentMigrated', true);
      store.set('sshConnectionModeMigrated', true);

      await migration.apply();

      // `migrate` records the version *after* `apply` returns, so a process
      // that stopped in between would come back at v8 with the flags gone —
      // and this step would then read somebody who removed Agent as somebody
      // who was never offered it.
      expect(store.get<bool>('homeTabsAgentMigrated'), isTrue);
      expect(store.get<bool>('sshConnectionModeMigrated'), isTrue);
    });

    test(
      'and removeRetiredKeys drops them once the version has moved',
      () async {
        store.set('homeTabsAgentMigrated', true);
        store.set('sshConnectionModeMigrated', true);
        store.schemaVersion.put(SettingsFixupsMigration.appliedAt + 1);

        await store.removeRetiredKeys();

        // One key per fixup, each exported by a backup and read by nothing else.
        expect(store.get<bool>('homeTabsAgentMigrated'), isNull);
        expect(store.get<bool>('sshConnectionModeMigrated'), isNull);
      },
    );

    test('but not before, since that launch still has to read them', () async {
      // `removeRetiredKeys` runs from `Stores.init`, which is before
      // `SchemaVersion.migrate`. Dropping them unconditionally would delete
      // them in the very launch whose migration depends on them.
      store.set('homeTabsAgentMigrated', true);
      store.schemaVersion.put(SettingsFixupsMigration.appliedAt);

      await store.removeRetiredKeys();

      expect(store.get<bool>('homeTabsAgentMigrated'), isTrue);
    });

    test(
      'and a restore that brings them back is cleaned up next launch',
      () async {
        // The reason this lives in removeRetiredKeys rather than at the tail of
        // the step: an older backup writes the flags back long after the step
        // can run again.
        store.schemaVersion.put(SettingsFixupsMigration.appliedAt + 2);
        store.set('sshConnectionModeMigrated', true);

        await store.removeRetiredKeys();

        expect(store.get<bool>('sshConnectionModeMigrated'), isNull);
      },
    );
  });

  test('none of it counts as a user edit', () async {
    store.set('homeTabs', [
      'server',
      'ssh',
      'file',
      'snippet',
    ], updateLastUpdateTsOnSet: false);
    store.set('sshConnectionMode', 0, updateLastUpdateTsOnSet: false);

    await migration.apply();

    // Sync compares this number, so a device that had only ever run a
    // migration would otherwise claim the newer copy of everything.
    expect(store.lastUpdateTs, anyOf(isNull, isEmpty));
  });

  test(
    'removes retired setting keys without touching active settings',
    () async {
      store.setAll({
        'moveOutServerTabFuncBtns': true,
        'forceSinglePane': true,
        'fgService': true,
        'noNotiPerm': true,
        'showDistIcon': true,
        'featureIntroVer': 1,
        'serverPageSortBy': 'uptime',
        'serverPageSortAsc': false,
        'detailCardOrder': ['about', 'cpu'],
        'recordHistory': false,
      });

      await store.removeRetiredKeys();

      expect(store.get<bool>('moveOutServerTabFuncBtns'), isNull);
      expect(store.get<bool>('forceSinglePane'), isNull);
      expect(store.get<bool>('fgService'), isNull);
      expect(store.get<bool>('noNotiPerm'), isNull);
      expect(store.get<bool>('showDistIcon'), isNull);
      expect(store.get<int>('featureIntroVer'), isNull);
      expect(store.get<String>('serverPageSortBy'), isNull);
      expect(store.get<bool>('serverPageSortAsc'), isNull);
      expect(store.serverListSort.fetch()[''], 'uptime:desc');
      expect(store.get<List<dynamic>>('detailCardOrder'), isNull);
      expect(store.get<bool>('recordHistory'), isFalse);
    },
  );

  test(
    'removeRetiredKeys preserves existing all-list sort when dropping legacy sort keys',
    () async {
      store.setAll({
        'serverListSort': {'': 'cpu:asc', 'prod': 'mem:desc'},
        'serverPageSortBy': 'uptime',
        'serverPageSortAsc': false,
      });

      await store.removeRetiredKeys();

      expect(store.get<String>('serverPageSortBy'), isNull);
      expect(store.get<bool>('serverPageSortAsc'), isNull);
      expect(store.serverListSort.fetch(), {'': 'cpu:asc', 'prod': 'mem:desc'});
    },
  );

  test('termTheme reads legacy ints, writes enum names, and falls back on invalid values', () {
    expect(store.termTheme.get(), TerminalThemeMode.followApp);

    store.set('termTheme', 0);
    expect(store.termTheme.get(), TerminalThemeMode.followApp);
    store.set('termTheme', 1);
    expect(store.termTheme.get(), TerminalThemeMode.light);
    store.set('termTheme', 2);
    expect(store.termTheme.get(), TerminalThemeMode.dark);
    store.set('termTheme', 99);
    expect(store.termTheme.get(), TerminalThemeMode.followApp);
    store.set('termTheme', 'invalid');
    expect(store.termTheme.get(), TerminalThemeMode.followApp);

    store.termTheme.put(TerminalThemeMode.dark);
    expect(store.get<String>('termTheme'), 'dark');
    expect(store.termTheme.get(), TerminalThemeMode.dark);
  });
}
