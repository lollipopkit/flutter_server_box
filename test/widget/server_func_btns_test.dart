import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/app/menu/server_func.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/provider/plugin/plugins.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/src/rust/api/plugin.dart' as ffi;
import 'package:server_box/view/page/server/widget/server_func_btns.dart';
import 'package:server_box/view/widget/plugin_picker_sheet.dart';
import 'package:server_box/view/widget/search_pill.dart';

/// The function row is a list, not a picture of one.
///
/// It outlives the machine it acts on — the server tab floats one over every
/// machine it opens — so a machine that cannot serve one of the entries takes
/// that entry out of the row and puts it back at the end. What that has to
/// look like is a list being taken from and added to: the place closes, the
/// entries after it slide up, and a place opens where it lands.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const spi = Spi(id: 'srv', name: 'web');

  List<ServerFuncEntry> entries(List<ServerFuncBtn> btns, {Set<ServerFuncBtn> off = const {}}) => [
    for (final btn in btns) (btn: btn, available: !off.contains(btn), reason: null),
  ];

  Future<void> pump(WidgetTester tester, List<ServerFuncEntry> btns) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          localizationsDelegates: const [
            ...appLocalizationsDelegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 600,
                height: kFuncBarHeight,
                child: ServerFuncBtns(spi: spi, btns: btns),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The place one entry holds in the row, which is what opens and closes.
  /// The icon inside it keeps its own size and is clipped, so measuring that
  /// says nothing about how far along the movement is.
  Rect slot(WidgetTester tester, ServerFuncBtn btn) => tester.getRect(
    find.ancestor(
      of: find.byIcon(btn.icon),
      matching: find.byType(SizeTransition),
    ),
  );

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  const all = [
    ServerFuncBtn.terminal,
    ServerFuncBtn.files,
    ServerFuncBtn.container,
  ];

  testWidgets('the row does not deal itself out when it first appears', (
    tester,
  ) async {
    await pump(tester, entries(all));
    await tester.pump();

    // Every entry at its full width on the first frame. A list animation on
    // arrival would mean the bar playing itself in once per machine opened.
    final first = [for (final btn in all) slot(tester, btn)];
    await settle(tester);
    expect([for (final btn in all) slot(tester, btn)], first);
  });

  testWidgets('an entry that goes closes its place, and the rest slide up', (
    tester,
  ) async {
    await pump(tester, entries(all));
    await settle(tester);

    final full = slot(tester, ServerFuncBtn.files);
    final before = tester.getRect(find.byIcon(ServerFuncBtn.container.icon)).left;

    // The middle one is taken out.
    await pump(tester, entries(const [
      ServerFuncBtn.terminal,
      ServerFuncBtn.container,
    ]));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // Still there, part way closed rather than gone between two frames.
    final closing = slot(tester, ServerFuncBtn.files);
    expect(closing.width, greaterThan(0));
    expect(closing.width, lessThan(full.width));
    // And what was after it has started moving into the room it is giving up.
    final moving = tester.getRect(find.byIcon(ServerFuncBtn.container.icon)).left;
    expect(moving, lessThan(before));

    await settle(tester);
    expect(find.byIcon(ServerFuncBtn.files.icon), findsNothing);
    expect(
      tester.getRect(find.byIcon(ServerFuncBtn.container.icon)).left,
      lessThan(moving),
    );
  });

  testWidgets('and one that arrives opens a place for itself', (tester) async {
    await pump(tester, entries(const [ServerFuncBtn.terminal]));
    await settle(tester);

    await pump(tester, entries(all));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final opening = slot(tester, ServerFuncBtn.files);
    expect(opening.width, greaterThan(0));
    await settle(tester);
    expect(slot(tester, ServerFuncBtn.files).width, greaterThan(opening.width));
    expect(find.byIcon(ServerFuncBtn.container.icon), findsOneWidget);
  });

  testWidgets('an entry asked for again while it is going turns around', (
    tester,
  ) async {
    await pump(tester, entries(all));
    await settle(tester);

    await pump(tester, entries(const [
      ServerFuncBtn.terminal,
      ServerFuncBtn.container,
    ]));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byIcon(ServerFuncBtn.files.icon), findsOneWidget);

    // Back before it finished leaving: it opens back up from where it had got
    // to rather than being built afresh at nothing.
    await pump(tester, entries(all));
    await settle(tester);
    expect(find.byIcon(ServerFuncBtn.files.icon), findsOneWidget);
    expect(
      tester.getRect(find.byIcon(ServerFuncBtn.files.icon)).left,
      lessThan(tester.getRect(find.byIcon(ServerFuncBtn.container.icon)).left),
    );
  });

  testWidgets('an entry that only loses what it can do keeps its place', (
    tester,
  ) async {
    await pump(tester, entries(all));
    await settle(tester);
    final at = slot(tester, ServerFuncBtn.files);

    await pump(tester, entries(all, off: const {ServerFuncBtn.files}));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 40));
      expect(slot(tester, ServerFuncBtn.files), at);
    }
  });

  testWidgets('folds runnable plugins into a single sheet trigger above two', (
    tester,
  ) async {
    ffi.PluginInfo mkPlugin(String id, String title) => ffi.PluginInfo(
      id: id,
      version: '1.0.0',
      title: title,
      description: '',
      glyph: 'cpu',
      tone: 'info',
      permissions: const [],
      approvedPermissions: const [],
      pendingPermissions: const [],
      os: const [],
      enabled: true,
      isDev: false,
      generation: BigInt.one,
      wasmDigest: 'digest',
      hasNativeUi: true,
      hasServerCard: false,
      hasProbes: false,
      hasHooks: false,
      subscribedHooks: const [],
      hasWebUi: false,
      methods: const [],
      sourcePath: '/tmp/$id.fsba',
    );

    Future<void> pumpWithPlugins(List<ffi.PluginInfo> plugins) async {
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            pluginsProvider.overrideWith(() => _FixedPluginsNotifier(plugins)),
          ],
          child: MaterialApp(
            localizationsDelegates: const [...appLocalizationsDelegates],
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: 600,
                  height: kFuncBarHeight,
                  child: ServerFuncBtns(spi: spi, btns: entries(all)),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await pumpWithPlugins([
      mkPlugin('lk.one', 'One'),
      mkPlugin('lk.two', 'Two'),
    ]);
    expect(find.byKey(const ValueKey('plugin_func_lk.one')), findsOneWidget);
    expect(find.byKey(const ValueKey('plugin_func_lk.two')), findsOneWidget);
    expect(find.byKey(const ValueKey('plugin_func_group')), findsNothing);

    await pumpWithPlugins([
      mkPlugin('lk.one', 'One'),
      mkPlugin('lk.two', 'Two'),
      mkPlugin('lk.three', 'Three'),
    ]);
    expect(find.byKey(const ValueKey('plugin_func_lk.one')), findsNothing);
    expect(find.byKey(const ValueKey('plugin_func_group')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('plugin_func_group')));
    await tester.pumpAndSettle();
    expect(find.text('One'), findsOneWidget);
    expect(find.text('Two'), findsOneWidget);
    expect(find.text('Three'), findsOneWidget);
  });

  test('filterAndSortPlugins supports frequent, installed, name, direction, and search', () {
    ffi.PluginInfo mk(String id, String title, {String? desc}) => ffi.PluginInfo(
      id: id,
      version: '1.0.0',
      title: title,
      description: desc,
      glyph: 'cpu',
      tone: 'info',
      permissions: const [],
      approvedPermissions: const [],
      pendingPermissions: const [],
      os: const [],
      enabled: true,
      isDev: false,
      generation: BigInt.one,
      wasmDigest: 'digest',
      hasNativeUi: true,
      hasServerCard: false,
      hasProbes: false,
      hasHooks: false,
      subscribedHooks: const [],
      hasWebUi: false,
      methods: const [],
      sourcePath: '/tmp/$id.fsba',
    );

    final plugins = [
      mk('lk.zeta', 'Zeta', desc: 'Network monitor'),
      mk('lk.alpha', 'Alpha', desc: 'Disk SMART'),
      mk('lk.mid', 'Middle', desc: 'CPU thermal'),
    ];
    final usage = {'lk.zeta': 2, 'lk.mid': 15};
    final order = ['lk.alpha', 'lk.zeta', 'lk.mid'];

    expect(
      filterAndSortPlugins(
        plugins: plugins,
        query: '',
        sort: PluginPickerSort.frequent,
        descending: true,
        usageCounts: usage,
        installOrder: order,
      ).map((p) => p.id),
      ['lk.mid', 'lk.zeta', 'lk.alpha'],
    );
    expect(
      filterAndSortPlugins(
        plugins: plugins,
        query: '',
        sort: PluginPickerSort.installed,
        descending: false,
        usageCounts: usage,
        installOrder: order,
      ).map((p) => p.id),
      ['lk.alpha', 'lk.zeta', 'lk.mid'],
    );
    expect(
      filterAndSortPlugins(
        plugins: plugins,
        query: '',
        sort: PluginPickerSort.installed,
        descending: true,
        usageCounts: usage,
        installOrder: order,
      ).map((p) => p.id),
      ['lk.mid', 'lk.zeta', 'lk.alpha'],
    );
    expect(
      filterAndSortPlugins(
        plugins: plugins,
        query: '',
        sort: PluginPickerSort.name,
        descending: false,
        usageCounts: usage,
        installOrder: order,
      ).map((p) => p.id),
      ['lk.alpha', 'lk.mid', 'lk.zeta'],
    );
    expect(
      filterAndSortPlugins(
        plugins: plugins,
        query: 'smart',
        sort: PluginPickerSort.name,
        descending: false,
        usageCounts: usage,
        installOrder: order,
      ).map((p) => p.id),
      ['lk.alpha'],
    );
  });

  testWidgets('floating dock renders detached plugins orb and searchable sortable sheet', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    ffi.PluginInfo mkPlugin(String id, String title) => ffi.PluginInfo(
      id: id,
      version: '1.0.0',
      title: title,
      description: null,
      glyph: 'cpu',
      tone: 'info',
      permissions: const [],
      approvedPermissions: const [],
      pendingPermissions: const [],
      os: const [],
      enabled: true,
      isDev: false,
      generation: BigInt.one,
      wasmDigest: 'digest',
      hasNativeUi: true,
      hasServerCard: false,
      hasProbes: false,
      hasHooks: false,
      subscribedHooks: const [],
      hasWebUi: false,
      methods: const [],
      sourcePath: '/tmp/$id.fsba',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          pluginsProvider.overrideWith(
            () => _FixedPluginsNotifier([
              mkPlugin('lk.zebra', 'Zebra'),
              mkPlugin('lk.alpha', 'Alpha'),
              mkPlugin('lk.mid', 'Middle'),
            ]),
          ),
        ],
        child: MaterialApp(
          localizationsDelegates: const [...appLocalizationsDelegates],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: ServerFuncBar(spi: spi, btns: entries(all)),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Split frosted dock renders 2 frosted surfaces: main capsule + detached plugins orb.
    expect(find.byType(BackdropFilter), findsNWidgets(2));
    expect(find.byKey(const ValueKey('plugin_func_group')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('plugin_func_group')));
    await tester.pumpAndSettle();

    expect(find.byType(SearchPill), findsOneWidget);
    expect(find.byKey(const ValueKey('plugin_picker_sort_btn')), findsOneWidget);

    // Open sort menu and switch to Name sort -> Alpha appears above Zebra.
    await tester.tap(find.byKey(const ValueKey('plugin_picker_sort_btn')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(libL10n.name));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Alpha')).dy,
      lessThan(tester.getTopLeft(find.text('Zebra')).dy),
    );

    // Re-open sort menu and tap active Name item to flip direction -> Zebra above Alpha.
    await tester.tap(find.byKey(const ValueKey('plugin_picker_sort_btn')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(libL10n.name).last);
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Zebra')).dy,
      lessThan(tester.getTopLeft(find.text('Alpha')).dy),
    );

    // Filter via SearchPill.
    await tester.enterText(find.byType(TextField), 'mid');
    await tester.pumpAndSettle();
    expect(find.text('Middle'), findsOneWidget);
    expect(find.text('Alpha'), findsNothing);
    expect(find.text('Zebra'), findsNothing);

    // Non-matching query renders EmptyMark.
    await tester.enterText(find.byType(TextField), 'does-not-exist');
    await tester.pumpAndSettle();
    expect(find.byType(EmptyMark), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('floating dock falls back to single capsule when btns is empty and handles 320px RTL 2x text', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    ffi.PluginInfo mkPlugin(String id, String title) => ffi.PluginInfo(
      id: id,
      version: '1.0.0',
      title: title,
      description: null,
      glyph: 'cpu',
      tone: 'info',
      permissions: const [],
      approvedPermissions: const [],
      pendingPermissions: const [],
      os: const [],
      enabled: true,
      isDev: false,
      generation: BigInt.one,
      wasmDigest: 'digest',
      hasNativeUi: true,
      hasServerCard: false,
      hasProbes: false,
      hasHooks: false,
      subscribedHooks: const [],
      hasWebUi: false,
      methods: const [],
      sourcePath: '/tmp/$id.fsba',
    );

    final threePlugins = [
      mkPlugin('lk.a', 'Alpha'),
      mkPlugin('lk.b', 'Beta'),
      mkPlugin('lk.c', 'Gamma'),
    ];

    // Empty btns + >2 plugins -> single capsule with inline Plugins button (no lone circle).
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          pluginsProvider.overrideWith(
            () => _FixedPluginsNotifier(threePlugins),
          ),
        ],
        child: MaterialApp(
          localizationsDelegates: const [...appLocalizationsDelegates],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Directionality(
              textDirection: TextDirection.rtl,
              child: MediaQuery(
                data: const MediaQueryData(textScaler: TextScaler.linear(2.0)),
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: ServerFuncBar(spi: spi, btns: const []),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(BackdropFilter), findsOneWidget);
    expect(find.byKey(const ValueKey('plugin_func_group')), findsOneWidget);
    expect(tester.takeException(), isNull);

    // 320px + 2.0x text + RTL with core btns + >2 plugins renders cleanly without overflow.
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          pluginsProvider.overrideWith(
            () => _FixedPluginsNotifier(threePlugins),
          ),
        ],
        child: MaterialApp(
          localizationsDelegates: const [...appLocalizationsDelegates],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Directionality(
              textDirection: TextDirection.rtl,
              child: MediaQuery(
                data: const MediaQueryData(textScaler: TextScaler.linear(2.0)),
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: ServerFuncBar(spi: spi, btns: entries(all)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(BackdropFilter), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('floating dock animates detached plugins orb smoothly when plugins resolve', (
    tester,
  ) async {
    ffi.PluginInfo mkPlugin(String id, String title) => ffi.PluginInfo(
      id: id,
      version: '1.0.0',
      title: title,
      description: null,
      glyph: 'cpu',
      tone: 'info',
      permissions: const [],
      approvedPermissions: const [],
      pendingPermissions: const [],
      os: const [],
      enabled: true,
      isDev: false,
      generation: BigInt.one,
      wasmDigest: 'digest',
      hasNativeUi: true,
      hasServerCard: false,
      hasProbes: false,
      hasHooks: false,
      subscribedHooks: const [],
      hasWebUi: false,
      methods: const [],
      sourcePath: '/tmp/$id.fsba',
    );

    final controller = _MutablePluginsNotifier(const []);
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          pluginsProvider.overrideWith(() => controller),
        ],
        child: MaterialApp(
          localizationsDelegates: const [...appLocalizationsDelegates],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: ServerFuncBar(spi: spi, btns: entries(all)),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Initially no plugins -> single capsule, no detached orb.
    expect(find.byType(BackdropFilter), findsOneWidget);
    expect(find.byKey(const ValueKey('plugin_func_group')), findsNothing);
    final capsuleScroll = tester.state<ScrollableState>(
      find.byType(Scrollable),
    );

    // Resolve even a single plugin -> detached orb animates in smoothly.
    controller.setPlugins([
      mkPlugin('lk.a', 'Alpha'),
    ]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));

    final orbFinder = find.byKey(const ValueKey('plugin_func_group'));
    expect(orbFinder, findsOneWidget);
    final alignFinder = find.ancestor(
      of: orbFinder,
      matching: find.byWidgetPredicate((w) => w is Align && w.widthFactor != null),
    );
    expect(alignFinder, findsOneWidget);
    final midWidth = tester.getRect(alignFinder).width;
    expect(midWidth, greaterThan(0));
    expect(midWidth, lessThan(kFuncBarHeight + 8));
    // Main capsule stays mounted (same ScrollableState instance).
    expect(
      identical(tester.state<ScrollableState>(find.byType(Scrollable)), capsuleScroll),
      isTrue,
    );

    await tester.pumpAndSettle();
    expect(find.byType(BackdropFilter), findsNWidgets(2));
    expect(alignFinder, findsNothing);
    expect(tester.getRect(orbFinder).width, closeTo(kFuncBarHeight, 0.5));
    expect(tester.takeException(), isNull);
  });
}

final class _FixedPluginsNotifier extends PluginsNotifier {
  final List<ffi.PluginInfo> _items;
  _FixedPluginsNotifier(this._items);

  @override
  Future<PluginsState> build() async => PluginsState(plugins: _items);
}

final class _MutablePluginsNotifier extends PluginsNotifier {
  List<ffi.PluginInfo> _items;
  _MutablePluginsNotifier(this._items);

  @override
  Future<PluginsState> build() async => PluginsState(plugins: _items);

  void setPlugins(List<ffi.PluginInfo> next) {
    _items = next;
    state = AsyncData(PluginsState(plugins: next));
  }
}
