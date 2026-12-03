import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:fl_lib/fl_lib.dart' hide Provider;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/app/tag_entry.dart';
import 'package:server_box/data/model/bmc/bmc_target.dart';
import 'package:server_box/data/model/server/snippet.dart';
import 'package:server_box/data/model/status/card_item.dart';
import 'package:server_box/data/provider/server/sort.dart';
import 'package:server_box/data/provider/tag_registry.dart';
import 'package:server_box/data/store/bmc_target.dart';
import 'package:server_box/data/store/connection_stats.dart';
import 'package:server_box/data/store/private_key.dart';
import 'package:server_box/data/store/self_addr.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/setting.dart';
import 'package:server_box/data/store/snippet.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/server/tab/empty.dart';
import 'package:server_box/view/widget/tag_manager_sheet.dart';
import 'package:server_box/view/widget/tag_switcher.dart';

import '../helpers/spi_fixture.dart';
import '../helpers/test_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tmp;

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('tag-manager-sheet-');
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
    Stores.setting.serverStatusUpdateInterval.put(0);
  });

  tearDown(() async {
    await getIt.reset();
    await SqliteDb.close();
  });

  Future<void> settleFrames(WidgetTester tester, [int count = 15]) async {
    for (var i = 0; i < count; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<ProviderContainer> pumpHarness(
    WidgetTester tester, {
    required TagScope scope,
    required List<String> picked,
    String initialCurrent = TagSwitcher.kDefaultTag,
  }) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: const [...appLocalizationsDelegates],
          supportedLocales: AppLocalizations.supportedLocales,
          builder: ResponsivePoints.builder,
          home: Scaffold(
            body: Builder(
              builder: (context) {
                l10n = AppLocalizations.of(context)!;
                context.setLibL10n();
                return Center(
                  child: ElevatedButton(
                    onPressed: () => showManagedTagSheet(
                      context,
                      scope: scope,
                      current: initialCurrent,
                      onPick: picked.add,
                    ),
                    child: const Text('OpenTags'),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
    await settleFrames(tester);
    return container;
  }

  testWidgets(
    'manages server tags on one SheetStack: create, duplicate check, rename, hide-instead, delete, and ungrouped filter',
    (tester) async {
      Stores.server.put(
        spiFixture(
          id: 'srv-1',
          name: 'web-1',
          ip: '10.0.0.1',
          user: 'root',
          tags: const ['prod'],
        ),
      );
      Stores.server.put(
        spiFixture(
          id: 'srv-2',
          name: 'lab-1',
          ip: '10.0.0.2',
          user: 'root',
        ),
      );

      final picked = <String>[];
      final container = await pumpHarness(
        tester,
        scope: TagScope.server,
        picked: picked,
        initialCurrent: 'prod',
      );

      // Open tag picker sheet.
      await tester.tap(find.text('OpenTags'));
      await settleFrames(tester);
      expect(find.text('prod'), findsOneWidget);
      expect(find.text(l10n.ungrouped), findsOneWidget);
      expect(find.text(l10n.groupByTag), findsOneWidget);

      // Toggle Group by tag in outer Tag sheet.
      await tester.tap(find.byType(Switch).first);
      await settleFrames(tester, 5);
      expect(ServerListGrouping.of('prod'), ServerListGrouping.tag);

      // Push Manage Tags on the same SheetStack.
      await tester.tap(find.text(libL10n.manage));
      await settleFrames(tester);
      expect(find.text(l10n.tagManage), findsOneWidget);
      expect(find.text('#prod'), findsOneWidget);

      // Create a 0-device tag 'temp' and verify duplicate validation.
      await tester.tap(find.text(libL10n.create));
      await settleFrames(tester);
      await tester.enterText(find.byType(TextField), 'prod');
      await settleFrames(tester, 5);
      expect(find.text(l10n.tagDuplicate), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'temp');
      await settleFrames(tester, 5);
      expect(find.text(l10n.tagDuplicate), findsNothing);
      await tester.tap(find.widgetWithText(Btn, libL10n.create).last);
      await settleFrames(tester);
      expect(find.text('#temp'), findsOneWidget);

      // Rename 'prod' -> 'production'.
      await tester.tap(find.byIcon(Icons.edit_outlined).first);
      await settleFrames(tester);
      await tester.enterText(find.byType(TextField), 'production');
      await settleFrames(tester, 5);
      await tester.tap(find.widgetWithText(Btn, libL10n.save));
      await settleFrames(tester);
      expect(find.text('#production'), findsOneWidget);
      expect(find.text('#prod'), findsNothing);

      // Open Delete sheet for 'temp' and choose 'Hide instead'.
      await tester.tap(find.byIcon(Icons.delete_outline).last);
      await settleFrames(tester);
      expect(find.text(l10n.tagHideInstead), findsOneWidget);
      expect(find.text(libL10n.cancel), findsOneWidget);
      await tester.tap(find.text(l10n.tagHideInstead));
      await settleFrames(tester);
      expect(
        container.read(tagRegistryProvider(TagScope.server)).isEnabled('temp'),
        isFalse,
      );

      // Delete already-hidden 'temp': shows hidden tip (not "turn off switch"),
      // has Cancel button, and Delete removes it permanently.
      await tester.tap(find.byIcon(Icons.delete_outline).last);
      await settleFrames(tester);
      expect(find.text(l10n.tagHideInstead), findsNothing);
      expect(find.text(l10n.tagDeleteHiddenTip('temp')), findsOneWidget);
      expect(find.text(libL10n.cancel), findsOneWidget);
      await tester.tap(find.widgetWithText(Btn, libL10n.delete));
      await settleFrames(tester);
      expect(find.text('#temp'), findsNothing);
      expect(
        container.read(tagRegistryProvider(TagScope.server)).allNames,
        ['production'],
      );

      // Pop back to picker: 'production' is shown (following rename) and selected.
      await tester.tap(find.byType(BackButtonIcon));
      await settleFrames(tester);
      expect(find.text('production'), findsOneWidget);

      // Pick 'Ungrouped' filter.
      await tester.tap(find.text(l10n.ungrouped));
      await settleFrames(tester);
      expect(picked, [kUngroupedTag]);

      // Drain bakSync's debounce timer before test teardown.
      await tester.pump(const Duration(seconds: 6));
    },
  );

  testWidgets('snippet tag scope supports toggle hide, all-hidden state, and re-enable', (
    tester,
  ) async {
    Stores.snippet.put(
      Snippet(
        id: 'sn-1',
        name: 'df',
        script: 'df -h',
        tags: const ['disk'],
      ),
    );
    final picked = <String>[];
    final container = await pumpHarness(
      tester,
      scope: TagScope.snippet,
      picked: picked,
    );

    await tester.tap(find.text('OpenTags'));
    await settleFrames(tester);
    await tester.tap(find.text(libL10n.manage));
    await settleFrames(tester);

    // Turn off both Ungrouped (first Switch) and #disk (second Switch).
    final switches = find.byType(Switch);
    expect(switches, findsNWidgets(2));
    await tester.tap(switches.at(0));
    await settleFrames(tester, 5);
    await tester.tap(switches.at(1));
    await settleFrames(tester, 5);
    expect(
      container.read(tagRegistryProvider(TagScope.snippet)).enabledNames,
      isEmpty,
    );

    // Back in picker: shows "All tags are hidden" rather than "No tags yet".
    await tester.tap(find.byType(BackButtonIcon));
    await settleFrames(tester);
    expect(find.text(l10n.tagAllHidden), findsOneWidget);

    // Re-open Manage from the all-hidden CTA and re-enable #disk.
    await tester.tap(find.text(libL10n.manage).last);
    await settleFrames(tester);
    await tester.tap(find.byType(Switch).at(1));
    await settleFrames(tester, 5);
    expect(
      container.read(tagRegistryProvider(TagScope.snippet)).enabledNames,
      ['disk'],
    );
    await tester.tap(find.byType(BackButtonIcon));
    await settleFrames(tester);
    expect(find.text('disk'), findsOneWidget);

    // Drain bakSync's debounce timer before test teardown.
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets(
    'showManagedTagPicker creates, toggles, shows hidden badge, and follows live renames from Manage tags',
    (tester) async {
      Stores.server.put(
        spiFixture(
          id: 'srv-1',
          name: 'web-1',
          ip: '10.0.0.1',
          user: 'root',
          tags: const ['prod', 'archive'],
        ),
      );
      final tags = ValueNotifier<Set<String>>({'prod'});
      addTearDown(tags.dispose);

      final container = ProviderContainer();
      addTearDown(container.dispose);
      container
          .read(tagRegistryProvider(TagScope.server).notifier)
          .setEnabled('archive', false);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: const [...appLocalizationsDelegates],
            supportedLocales: AppLocalizations.supportedLocales,
            builder: ResponsivePoints.builder,
            home: Scaffold(
              body: Builder(
                builder: (context) {
                  l10n = AppLocalizations.of(context)!;
                  context.setLibL10n();
                  return Center(
                    child: ElevatedButton(
                      onPressed: () => showManagedTagPicker(
                        context,
                        scope: TagScope.server,
                        tags: tags,
                      ),
                      child: const Text('PickTags'),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );
      await settleFrames(tester);

      await tester.tap(find.text('PickTags'));
      await settleFrames(tester);

      // Both enabled and hidden tags appear in a Wrap, with hidden indicator on 'archive'.
      expect(find.text('prod'), findsOneWidget);
      expect(find.text('archive'), findsOneWidget);
      expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);

      // Type a new tag name and create via quick-create row.
      await tester.enterText(find.byType(TextField), 'edge');
      await settleFrames(tester, 5);
      expect(find.text(l10n.tagCreateFmt('edge')), findsOneWidget);
      await tester.tap(find.text(l10n.tagCreateFmt('edge')));
      await settleFrames(tester);
      expect(tags.value, {'prod', 'edge'});
      expect(
        container.read(tagRegistryProvider(TagScope.server)).allNames,
        contains('edge'),
      );

      // Push Manage tags onto the same SheetStack and rename 'prod' -> 'live'.
      await tester.tap(find.text(libL10n.manage));
      await settleFrames(tester);
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('prod')),
          matching: find.byIcon(Icons.edit_outlined),
        ),
      );
      await settleFrames(tester);
      await tester.enterText(find.byType(TextField), 'live');
      await settleFrames(tester, 5);
      await tester.tap(find.widgetWithText(Btn, libL10n.save));
      await settleFrames(tester);
      expect(tags.value, {'live', 'edge'});

      // Pop back to picker and toggle 'live' off, then tap Done.
      await tester.tap(find.byType(BackButtonIcon));
      await settleFrames(tester);
      expect(find.text('live'), findsOneWidget);
      await tester.tap(find.text('live'));
      await settleFrames(tester, 5);
      expect(tags.value, {'edge'});

      await tester.tap(find.text(libL10n.done));
      await settleFrames(tester);

      // Drain bakSync's debounce timer before test teardown.
      await tester.pump(const Duration(seconds: 6));
    },
  );

  testWidgets(
    'showManagedTagSheet toggles Server, BMC, and Uptimer category filters',
    (tester) async {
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

      final kinds = ValueNotifier<Set<StatusCardKind>>(const {});
      addTearDown(kinds.dispose);
      final picked = <String>[];

      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: const [...appLocalizationsDelegates],
            supportedLocales: AppLocalizations.supportedLocales,
            builder: ResponsivePoints.builder,
            home: Scaffold(
              body: Builder(
                builder: (context) {
                  l10n = AppLocalizations.of(context)!;
                  context.setLibL10n();
                  return Center(
                    child: ElevatedButton(
                      onPressed: () => showManagedTagSheet(
                        context,
                        scope: TagScope.server,
                        current: TagSwitcher.kDefaultTag,
                        kinds: kinds,
                        onPick: picked.add,
                      ),
                      child: const Text('OpenFilter'),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );
      await settleFrames(tester);

      await tester.tap(find.text('OpenFilter'));
      await settleFrames(tester);

      // All 3 category chips are visible.
      expect(find.byKey(const ValueKey(StatusCardKind.server)), findsOneWidget);
      expect(find.byKey(const ValueKey(StatusCardKind.bmc)), findsOneWidget);
      expect(
        find.byKey(const ValueKey(StatusCardKind.uptimer)),
        findsOneWidget,
      );

      // Toggle Server, then BMC -> multi-select, with selected semantics exposed.
      final serverChip = find.byKey(const ValueKey(StatusCardKind.server));
      expect(
        tester.getSemantics(serverChip).flagsCollection.isSelected,
        Tristate.isFalse,
      );
      await tester.tap(serverChip);
      await settleFrames(tester, 5);
      expect(kinds.value, {StatusCardKind.server});
      expect(
        tester.getSemantics(serverChip).flagsCollection.isSelected,
        Tristate.isTrue,
      );

      await tester.tap(find.byKey(const ValueKey(StatusCardKind.bmc)));
      await settleFrames(tester, 5);
      expect(kinds.value, {StatusCardKind.server, StatusCardKind.bmc});

      // Selecting all 3 normalizes back to empty (all kinds).
      await tester.tap(find.byKey(const ValueKey(StatusCardKind.uptimer)));
      await settleFrames(tester, 5);
      expect(kinds.value, isEmpty);

      // Selecting one kind then tapping 'All' clears the kind filter.
      await tester.tap(find.byKey(const ValueKey(StatusCardKind.bmc)));
      await settleFrames(tester, 5);
      expect(kinds.value, {StatusCardKind.bmc});

      await tester.tap(find.text(libL10n.all));
      await settleFrames(tester);
      expect(kinds.value, isEmpty);
      expect(picked, [TagSwitcher.kDefaultTag]);

      // Drain bakSync's debounce timer before test teardown.
      await tester.pump(const Duration(seconds: 6));
    },
  );

  testWidgets(
    'showManagedTagSinglePicker syncs live rename/delete without ghost chips and clears to None',
    (tester) async {
      Stores.server.put(
        spiFixture(
          id: 'srv-1',
          name: 'web-1',
          ip: '10.0.0.1',
          user: 'root',
          tags: const ['ops'],
        ),
      );
      String? pickedResult;
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: const [...appLocalizationsDelegates],
            supportedLocales: AppLocalizations.supportedLocales,
            builder: ResponsivePoints.builder,
            home: Scaffold(
              body: Builder(
                builder: (context) {
                  l10n = AppLocalizations.of(context)!;
                  context.setLibL10n();
                  return Center(
                    child: ElevatedButton(
                      onPressed: () async {
                        pickedResult = await showManagedTagSinglePicker(
                          context,
                          scope: TagScope.server,
                          current: 'ops',
                          allowClear: true,
                        );
                      },
                      child: const Text('SinglePick'),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );
      await settleFrames(tester);

      await tester.tap(find.text('SinglePick'));
      await settleFrames(tester);
      expect(find.text('ops'), findsOneWidget);

      // Push Manage tags, rename 'ops' -> 'infra', pop back: no ghost 'ops' chip.
      await tester.tap(find.text(libL10n.manage));
      await settleFrames(tester);
      await tester.tap(find.byIcon(Icons.edit_outlined).first);
      await settleFrames(tester);
      await tester.enterText(find.byType(TextField), 'infra');
      await settleFrames(tester, 5);
      await tester.tap(find.widgetWithText(Btn, libL10n.save));
      await settleFrames(tester);

      await tester.tap(find.byType(BackButtonIcon));
      await settleFrames(tester);
      expect(find.text('infra'), findsOneWidget);
      expect(find.text('ops'), findsNothing);

      // Tap 'infra' to pick it.
      await tester.tap(find.text('infra'));
      await settleFrames(tester);
      expect(pickedResult, 'infra');

      // Drain bakSync's debounce timer before test teardown.
      await tester.pump(const Duration(seconds: 6));
    },
  );

  testWidgets('tagSwitcherLabel and ServerListEmpty format kinds and ungrouped', (
    tester,
  ) async {
    var cleared = false;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: const [...appLocalizationsDelegates],
        supportedLocales: AppLocalizations.supportedLocales,
        builder: ResponsivePoints.builder,
        home: Scaffold(
          body: Builder(
            builder: (context) {
              l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              final label = tagSwitcherLabel(
                tags: const ['prod'],
                current: 'prod',
                kinds: const {StatusCardKind.bmc},
                onTap: () {},
              );
              return Column(
                children: [
                  label,
                  Expanded(
                    child: ServerListEmpty(
                      query: '',
                      tag: kUngroupedTag,
                      kinds: const {StatusCardKind.server, StatusCardKind.bmc},
                      onClearSearch: () {},
                      onClearFilter: () => cleared = true,
                      onAdd: (_) {},
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
    await settleFrames(tester);

    expect(find.text('#prod · BMC'), findsOneWidget);
    expect(
      find.text('${l10n.ungrouped} · ${libL10n.server}, BMC'),
      findsOneWidget,
    );
    await tester.tap(find.text(libL10n.clear));
    expect(cleared, isTrue);
  });
}
