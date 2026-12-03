import 'dart:io';

import 'package:fl_lib/fl_lib.dart' hide Provider;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/app/tag_entry.dart';
import 'package:server_box/data/model/bmc/bmc_target.dart';
import 'package:server_box/data/model/server/server_sort.dart';
import 'package:server_box/data/model/server/snippet.dart';
import 'package:server_box/data/model/status/card_item.dart';
import 'package:server_box/data/provider/bmc/targets.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/sort.dart';
import 'package:server_box/data/provider/snippet.dart';
import 'package:server_box/data/provider/tag_registry.dart';
import 'package:server_box/data/provider/uptimer/client.dart';
import 'package:server_box/data/provider/uptimer/uptimer.dart';
import 'package:server_box/data/store/bmc_target.dart';
import 'package:server_box/data/store/connection_stats.dart';
import 'package:server_box/data/store/private_key.dart';
import 'package:server_box/data/store/self_addr.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/setting.dart';
import 'package:server_box/data/store/snippet.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/view/page/server/card/density.dart';

import '../helpers/spi_fixture.dart';
import '../helpers/test_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tmp;

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('tag-registry-test-');
    Paths.doc = tmp.path;
  });

  tearDownAll(() => tmp.delete(recursive: true));

  setUp(() async {
    await openTestDb();
    getIt.registerSingleton<SettingStore>(SettingStore('setting_test'));
    getIt.registerSingleton<ServerStore>(ServerStore());
    getIt.registerSingleton<BmcTargetStore>(BmcTargetStore());
    getIt.registerSingleton<SnippetStore>(SnippetStore());
    getIt.registerSingleton<ConnectionStatsStore>(ConnectionStatsStore());
    getIt.registerSingleton<PrivateKeyStore>(PrivateKeyStore());
    getIt.registerSingleton<SelfAddrStore>(SelfAddrStore('self_addr_test'));
  });

  tearDown(() async {
    await getIt.reset();
    await SqliteDb.close();
  });

  group('pure helpers', () {
    test('reconcileTagEntries preserves existing owner keys verbatim and appends discovered sorted', () {
      final out = reconcileTagEntries(
        const [
          TagEntry(name: 'temp', enabled: true),
          TagEntry(name: 'retired', enabled: false),
          TagEntry(name: 'temp', enabled: false),
        ],
        const ['zeta', 'alpha', ' padded ', 'temp', ''],
      );
      expect(out, const [
        TagEntry(name: 'temp', enabled: true),
        TagEntry(name: 'retired', enabled: false),
        TagEntry(name: ' padded ', enabled: true),
        TagEntry(name: 'alpha', enabled: true),
        TagEntry(name: 'zeta', enabled: true),
      ]);
      expect(
        TagEntry.fromJson(const {'name': ' padded ', 'enabled': false}),
        const TagEntry(name: ' padded ', enabled: false),
      );
      expect(sanitizeTagName('  newTag \u0000 '), 'newTag');
    });

    test('matchesTagFilter handles all, ungrouped, and named tags', () {
      expect(matchesTagFilter(TagSwitcher.kDefaultTag, null), isTrue);
      expect(matchesTagFilter(TagSwitcher.kDefaultTag, ['prod']), isTrue);
      expect(matchesTagFilter(kUngroupedTag, null), isTrue);
      expect(matchesTagFilter(kUngroupedTag, const []), isTrue);
      expect(matchesTagFilter(kUngroupedTag, ['prod']), isFalse);
      expect(matchesTagFilter('prod', ['prod', 'eu']), isTrue);
      expect(matchesTagFilter('prod', ['eu']), isFalse);
      expect(matchesTagFilter('prod', null), isFalse);
    });
  });

  group('TagRegistryNotifier (server scope)', () {
    test('preserves 0-device tag after removing it from the last server', () async {
      final spi = spiFixture(
        id: 'srv-1',
        name: 'web',
        ip: '10.0.0.1',
        user: 'root',
        tags: const ['temp', 'prod'],
      );
      Stores.server.put(spi);

      final container = ProviderContainer();
      addTearDown(container.dispose);

      // Initial read reconciles and persists existing tags.
      final initial = container.read(tagRegistryProvider(TagScope.server));
      expect(initial.allNames, ['prod', 'temp']);
      await Future<void>.delayed(Duration.zero);

      // Remove 'temp' from the only server carrying it.
      final loaded = container.read(serversProvider).servers['srv-1']!;
      await container
          .read(serversProvider.notifier)
          .updateServer(loaded, loaded.copyWith(tags: const ['prod']));

      final after = container.read(tagRegistryProvider(TagScope.server));
      expect(after.allNames, contains('temp'));
      expect(after.isEnabled('temp'), isTrue);
      expect(
        container.read(tagUsageCountsProvider(TagScope.server)).byTag['temp'],
        isNull,
      );
    });

    test('create, hide, reorder, rename (atomic listener), merge, and delete', () async {
      final spi = spiFixture(
        id: 'srv-1',
        name: 'web',
        ip: '10.0.0.1',
        user: 'root',
        tags: const ['prod'],
      );
      Stores.server.put(spi);
      Stores.bmcTarget.put(
        const BmcTarget(
          id: 'bmc-1',
          name: 'ipmi',
          addr: 'https://10.0.0.2',
          tags: ['prod'],
        ),
      );

      ServerDensityPref.put('prod', ServerListDensity.rows);
      const ServerSortOrder(ServerSortField.cpu, ascending: false).save('prod');
      ServerListGrouping.put('prod', ServerListGrouping.tag);

      final container = ProviderContainer();
      addTearDown(container.dispose);

      // Simulate active filter listener like ServerPage._onTagRegistryChanged.
      var activeFilter = 'prod';
      final observedFilters = <String>[];
      container.listen(tagRegistryProvider(TagScope.server), (prev, next) {
        final rename = next.lastRename;
        if (rename != null &&
            rename != prev?.lastRename &&
            activeFilter == rename.from) {
          activeFilter = next.resolveFilter(rename.to);
        } else {
          activeFilter = next.resolveFilter(activeFilter);
        }
        observedFilters.add(activeFilter);
      });

      final notifier =
          container.read(tagRegistryProvider(TagScope.server).notifier);

      // Immediate create before bootstrap microtask finishes must not be
      // overwritten when the microtask runs.
      expect(notifier.createTag('temp'), isTrue);
      await Future<void>.delayed(Duration.zero);
      expect(
        container.read(tagRegistryProvider(TagScope.server)).allNames,
        ['prod', 'temp'],
      );
      expect(notifier.createTag('temp'), isFalse); // duplicate rejected
      expect(notifier.createTag('   '), isFalse);

      // Reorder: move 'temp' (index 1) ahead of 'prod' (index 0).
      notifier.reorder(1, 0);
      expect(
        container.read(tagRegistryProvider(TagScope.server)).allNames,
        ['temp', 'prod'],
      );

      // Hide 'temp': hidden from enabledNames, retained in allNames.
      notifier.setEnabled('temp', false);
      var reg = container.read(tagRegistryProvider(TagScope.server));
      expect(reg.enabledNames, ['prod']);
      expect(reg.allNames, ['temp', 'prod']);
      expect(reg.resolveFilter('temp'), TagSwitcher.kDefaultTag);

      // Rename 'prod' -> 'production': listener must follow atomically without
      // ever flashing back to All ('').
      observedFilters.clear();
      expect(await notifier.renameTag('prod', 'production'), isTrue);
      expect(activeFilter, 'production');
      expect(observedFilters, isNot(contains(TagSwitcher.kDefaultTag)));

      reg = container.read(tagRegistryProvider(TagScope.server));
      expect(reg.allNames, ['temp', 'production']);
      expect(reg.lastRename?.from, 'prod');
      expect(reg.lastRename?.to, 'production');
      expect(
        container.read(serversProvider).servers['srv-1']?.tags,
        ['production'],
      );
      expect(
        container.read(bmcTargetsProvider).targets['bmc-1']?.tags,
        ['production'],
      );
      expect(ServerDensityPref.of('production'), ServerListDensity.rows);
      expect(ServerDensityPref.of('prod'), ServerListDensity.auto);
      expect(ServerSortOrder.of('production').field, ServerSortField.cpu);
      expect(ServerListGrouping.of('production'), ServerListGrouping.tag);

      // Merging into a hidden tag ('production' -> 'temp' with allowMerge: true)
      // must resolve activeFilter back to All instead of sticking on hidden 'temp'.
      expect(
        await notifier.renameTag('production', 'temp', allowMerge: true),
        isTrue,
      );
      expect(activeFilter, TagSwitcher.kDefaultTag);
      expect(
        container.read(tagRegistryProvider(TagScope.server)).allNames,
        ['temp'],
      );

      // Ungrouped filter follows showUngrouped & entries.isNotEmpty.
      expect(
        container.read(tagRegistryProvider(TagScope.server)).hasUngroupedFilter,
        isTrue,
      );
      notifier.setShowUngrouped(false);
      expect(
        container
            .read(tagRegistryProvider(TagScope.server))
            .resolveFilter(kUngroupedTag),
        TagSwitcher.kDefaultTag,
      );
      notifier.setShowUngrouped(true);

      // Delete last tag 'temp': clears server, BMC, prefs, registry, and
      // disables Ungrouped filter automatically.
      await notifier.deleteTag('temp');
      reg = container.read(tagRegistryProvider(TagScope.server));
      expect(reg.allNames, isEmpty);
      expect(reg.hasUngroupedFilter, isFalse);
      expect(reg.resolveFilter(kUngroupedTag), TagSwitcher.kDefaultTag);
      expect(container.read(serversProvider).servers['srv-1']?.tags, isNull);
      expect(container.read(bmcTargetsProvider).targets['bmc-1']?.tags, isNull);
      expect(ServerDensityPref.of('temp'), ServerListDensity.auto);
    });

    test('external SettingStore sync and syncTagSelectionOnRegistryChange', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      // Initialize the provider before external SettingStore writes occur so
      // this verifies live listener propagation rather than cold-start load.
      final sub = container.listen(
        tagRegistryProvider(TagScope.server),
        (_, _) {},
        fireImmediately: true,
      );
      addTearDown(sub.close);
      expect(sub.read().allNames, isEmpty);

      // Simulate external sync updating SettingStore directly.
      Stores.setting.serverTagRegistry.put([
        const TagEntry(name: 'synced', enabled: true).toJson(),
      ]);
      expect(
        container.read(tagRegistryProvider(TagScope.server)).allNames,
        ['synced'],
      );

      final selection = ValueNotifier<Set<String>>({'alpha', 'local'});
      addTearDown(selection.dispose);
      const prev = TagRegistryState(
        entries: [
          TagEntry(name: 'alpha', enabled: true),
          TagEntry(name: 'beta', enabled: true),
        ],
      );
      const renamed = TagRegistryState(
        entries: [
          TagEntry(name: 'gamma', enabled: true),
          TagEntry(name: 'beta', enabled: true),
        ],
        lastRename: (from: 'alpha', to: 'gamma', seq: 1),
      );
      syncTagSelectionOnRegistryChange(selection, prev, renamed);
      expect(selection.value, {'gamma', 'local'});

      const deleted = TagRegistryState(
        entries: [TagEntry(name: 'beta', enabled: true)],
      );
      syncTagSelectionOnRegistryChange(selection, renamed, deleted);
      expect(selection.value, {'local'});

      // applyTagRegistryChangeToList & resolveSingleTagOnRegistryChange
      expect(
        applyTagRegistryChangeToList(const ['alpha', 'beta'], prev, renamed),
        ['gamma', 'beta'],
      );
      expect(
        applyTagRegistryChangeToList(const ['gamma'], renamed, deleted),
        isNull,
      );
      expect(resolveSingleTagOnRegistryChange('alpha', prev, renamed), 'gamma');
      expect(resolveSingleTagOnRegistryChange('gamma', renamed, deleted), '');
    });

    test('renameTag rejects missing source and statusKindCountsProvider counts items', () async {
      Stores.server.put(
        spiFixture(
          id: 'srv-1',
          name: 'web-1',
          ip: '10.0.0.1',
          user: 'root',
          tags: const ['prod'],
        ),
      );
      Stores.bmcTarget.put(
        const BmcTarget(
          id: 'bmc-1',
          name: 'idrac-1',
          addr: 'https://10.0.0.9',
        ),
      );

      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(
        tagRegistryProvider(TagScope.server).notifier,
      );
      expect(await notifier.renameTag('nonexistent', 'ghost'), isFalse);
      expect(
        container.read(tagRegistryProvider(TagScope.server)).allNames,
        ['prod'],
      );
      expect(
        container.read(tagRegistryProvider(TagScope.server)).lastRename,
        isNull,
      );

      expect(container.read(statusKindCountsProvider), {
        StatusCardKind.server: 1,
        StatusCardKind.bmc: 1,
        StatusCardKind.uptimer: 0,
      });
    });

    test('renameTag uses saved Uptimer configs when monitor cards retain stale group after failed refresh', () async {
      final user = ValueNotifier<LkcUser?>(
        LkcUser(
          id: 'u1',
          name: 'Tester',
          group: 'user',
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ),
      );
      addTearDown(user.dispose);

      var failNextPageRefresh = false;
      var assignedGroup = 'oldGroup';
      final assignCalls = <({List<int> ids, String? group})>[];

      Map<String, dynamic> monitorCardJson(String group) => {
        'id': 1,
        'name': 'API',
        'type': 'http',
        'display_url': 'https://api.example.com',
        'group_name': group,
        'is_public': false,
        'status': 'up',
        'last_checked_at': 1700000000,
        'last_latency_ms': 20,
        'heartbeats': const <Map<String, dynamic>>[],
        'uptime_30d': const {'total_sec': 1, 'downtime_sec': 0, 'unknown_sec': 0},
        'uptime_days': const <Map<String, dynamic>>[],
      };

      Map<String, dynamic> monitorConfigJson(String group) => {
        'id': 1,
        'name': 'API',
        'type': 'http',
        'target': 'https://api.example.com',
        'group_name': group,
        'interval_sec': 60,
        'grace_sec': 0,
        'timeout_ms': 10000,
        'is_active': true,
        'show_on_status_page': false,
        'status': 'up',
      };

      final api = UptimerApi(
        call: (method, path, {query, body}) async {
          if (method == 'GET' && path == '/api/v1/me/page') {
            if (failNextPageRefresh) {
              failNextPageRefresh = false;
              throw const LkcException(status: 500, message: 'refresh failed');
            }
            return {
              'generated_at': 1700000000,
              'overall_status': 'operational',
              'monitors': [monitorCardJson(assignedGroup)],
              'active_incidents': const <Map<String, dynamic>>[],
              'active_maintenances': const <Map<String, dynamic>>[],
            };
          }
          if (method == 'GET' && path == '/api/v1/me/monitors') {
            return {
              'monitors': [monitorConfigJson(assignedGroup)],
            };
          }
          if (method == 'PATCH' && path == '/api/v1/me/monitors/1') {
            final map = (body as Map).cast<String, dynamic>();
            assignedGroup = (map['group_name'] as String?) ?? '';
            return {'monitor': monitorConfigJson(assignedGroup)};
          }
          if (method == 'POST' && path == '/api/v1/me/monitors/groups/assign') {
            final map = (body as Map).cast<String, dynamic>();
            final ids = (map['monitor_ids'] as List).cast<int>();
            final group = map['group_name'] as String?;
            assignCalls.add((ids: ids, group: group));
            assignedGroup = group ?? '';
            return {};
          }
          return {};
        },
      );

      final container = ProviderContainer(
        overrides: [
          uptimerAuthSourceProvider.overrideWithValue((
            enabled: true,
            user: user,
          )),
          uptimerApiProvider.overrideWithValue(api),
        ],
      );
      addTearDown(container.dispose);

      // Initial load: both card and config have 'oldGroup'.
      await container.read(uptimerProvider.notifier).refresh(force: true);
      await container.read(uptimerProvider.notifier).loadConfigs(force: true);
      expect(container.read(uptimerProvider).monitors[1]?.groupName, 'oldGroup');

      // Save updates config to 'savedGroup', while post-save page refresh fails
      // leaving the card stale on 'oldGroup'.
      failNextPageRefresh = true;
      await container.read(uptimerProvider.notifier).updateMonitor(1, {
        'group_name': 'savedGroup',
      });
      expect(container.read(uptimerProvider).configs[1]?.groupName, 'savedGroup');
      expect(container.read(uptimerProvider).monitors[1]?.groupName, 'oldGroup');

      final tagNotifier = container.read(
        tagRegistryProvider(TagScope.server).notifier,
      );
      tagNotifier.ensureRegistered(const ['savedGroup']);

      // Renaming 'savedGroup' -> 'renamedGroup' must include monitor #1 from configs.
      expect(await tagNotifier.renameTag('savedGroup', 'renamedGroup'), isTrue);
      expect(assignCalls, hasLength(1));
      expect(assignCalls.single.ids, [1]);
      expect(assignCalls.single.group, 'renamedGroup');
    });
  });

  group('TagRegistryNotifier (snippet scope)', () {
    test('supports 0-snippet tag retention, rename, and delete', () async {
      final snippet = Snippet(
        id: 'sn-1',
        name: 'uptime',
        script: 'uptime',
        tags: const ['ops'],
      );
      Stores.snippet.put(snippet);

      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier =
          container.read(tagRegistryProvider(TagScope.snippet).notifier);
      expect(notifier.createTag('draft'), isTrue);
      expect(
        container.read(tagRegistryProvider(TagScope.snippet)).allNames,
        ['ops', 'draft'],
      );

      expect(await notifier.renameTag('ops', 'infra'), isTrue);
      expect(
        container.read(snippetProvider).snippets.single.tags,
        ['infra'],
      );

      await notifier.deleteTag('infra');
      expect(
        container.read(tagRegistryProvider(TagScope.snippet)).allNames,
        ['draft'],
      );
      expect(container.read(snippetProvider).snippets.single.tags, isNull);
    });
  });
}
