import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/plugin/plugin_bundled.dart';
import 'package:server_box/core/plugin/plugin_metrics.dart';
import 'package:server_box/core/plugin/plugin_service.dart';
import 'package:server_box/data/model/plugin/ui_node.dart';
import 'package:server_box/data/provider/plugin/plugins.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/generated/l10n/l10n_en.dart';
import 'package:server_box/src/rust/api/plugin.dart' as ffi;
import 'package:server_box/view/page/plugin/list.dart';
import 'package:server_box/view/page/plugin/run.dart';
import 'package:server_box/view/page/server/card/style.dart';
import 'package:server_box/view/page/server/chart.dart' show MetricChart;
import 'package:server_box/view/widget/plugin_glyph.dart';
import 'package:server_box/view/widget/plugin_permission_sheet.dart';
import 'package:server_box/view/widget/plugin_reactive_view.dart';
import 'package:server_box/view/widget/plugin_server_card.dart';
import 'package:server_box/view/widget/plugin_ui.dart';
import 'package:server_box/view/widget/progress_line.dart';
import 'package:server_box/view/widget/search_pill.dart';
import 'package:server_box/view/widget/sort_menu_button.dart';
import 'package:server_box/view/widget/surface_widgets.dart';

import '../helpers/route_fixture.dart';
import '../helpers/test_db.dart';

final class _NoopCancelHandle implements PluginCancelHandle {
  final Completer<void> _cancelled = Completer<void>();
  @override
  bool isCancelled = false;

  @override
  Future<void> get onCancel => _cancelled.future;

  @override
  void cancel() {
    isCancelled = true;
    if (!_cancelled.isCompleted) _cancelled.complete();
  }

  @override
  void dispose() => cancel();
}

final class _CardFfiAdapter implements PluginFfiAdapter {
  int cardCalls = 0;
  final Set<String> failServerIds;
  final String? cardResponse;
  final List<(String method, String? serverId)> invocations = [];

  _CardFfiAdapter({this.failServerIds = const {}, this.cardResponse});

  @override
  Future<void> init(String rootDir) async {}

  @override
  Future<ffi.PluginEventCursor> subscribeEvents() => throw UnimplementedError();

  @override
  Future<ffi.PluginPreview> inspectFsba(List<int> bytes, String locale) =>
      throw UnimplementedError();

  @override
  Future<ffi.PluginPreview> inspectDevDir(String dir, String locale) =>
      throw UnimplementedError();

  @override
  Future<ffi.PluginInfo> installFsba(
    List<int> bytes,
    String locale, {
    required bool approvePermissions,
    List<String>? reviewedPermissions,
    List<String>? preApprovedPermissions,
    bool? initialEnabled,
  }) => throw UnimplementedError();

  @override
  Future<ffi.PluginInfo> mountDevDir(
    String dir,
    String locale, {
    required bool approvePermissions,
    List<String>? reviewedPermissions,
  }) => throw UnimplementedError();

  @override
  Future<ffi.PluginInfo> reload(String id, String locale) =>
      throw UnimplementedError();

  @override
  Future<ffi.PluginInfo> approvePermissions(
    String id,
    String locale, {
    List<String>? expectedPermissions,
  }) => throw UnimplementedError();

  @override
  Future<void> setEnabled(String id, bool enabled) async {}

  @override
  Future<void> remove(String id) async {}

  @override
  Future<List<ffi.PluginInfo>> list(String locale) async => const [];

  @override
  Future<bool> hasKnownId(String id) async => false;

  @override
  Future<bool> hasLiveOrUnresolvedDev(String id) async => false;

  @override
  Future<String> invoke(
    ffi.PluginInvokeRequest req,
    FutureOr<ffi.PluginHostReply> Function(ffi.PluginHostCall) hostCall,
  ) async {
    cardCalls++;
    final args = jsonDecode(req.argsJson) as Map<String, Object?>;
    final sid = (args['serverId'] as String?) ?? req.targetId;
    invocations.add((req.method, sid));
    if (sid != null && failServerIds.contains(sid)) {
      throw const ffi.PluginBridgeError.trap(detail: 'server unreachable');
    }
    if (cardResponse != null) return cardResponse!;
    final statNode = {
      'type': 'stat',
      'label': sid == null ? 'Card load' : 'Server $sid',
      'value': '#$cardCalls',
      'tone': 'success',
    };
    if (req.method == 'spec') {
      return jsonEncode({
        'version': 1,
        'root': statNode,
        'initialState': const <String, Object?>{},
      });
    }
    return jsonEncode(statNode);
  }

  @override
  PluginCancelHandle createCancelHandle() => _NoopCancelHandle();

  @override
  Future<String> invokeCancellable(
    ffi.PluginInvokeRequest req,
    PluginCancelHandle cancel,
    FutureOr<ffi.PluginHostReply> Function(ffi.PluginHostCall) hostCall,
  ) => invoke(req, hostCall);

  @override
  Future<List<String>> dispatchHook(
    ffi.PluginHookEvent event,
    FutureOr<ffi.PluginHostReply> Function(String pluginId, ffi.PluginHostCall)
    hostCall, {
    String? targetId,
    List<String>? excludedPlugins,
  }) async => const [];

  @override
  Future<int> trimIdleInstances(Duration maxAge) async => 0;

  @override
  Future<bool> hasProbePlugins() async => false;

  @override
  Future<ffi.PluginProbeBatch?> planSshProbes({
    required String targetId,
    required String targetOs,
    required bool focused,
    List<String>? excludedPlugins,
  }) async => null;

  @override
  Future<ffi.PluginProbeRunSummary> completeSshProbes({
    required ffi.PluginProbeBatch batch,
    required Uint8List stdout,
    required String targetId,
    List<String>? excludedPlugins,
    required FutureOr<ffi.PluginHostReply> Function(
      String pluginId,
      ffi.PluginHostCall,
    )
    hostCall,
  }) async => ffi.PluginProbeRunSummary(
    parsedPlugins: const [],
    failedPlugins: const [],
    timings: const [],
    metricsRevision: BigInt.zero,
  );

  @override
  Future<ffi.PluginProbeRunSummary> runLocalProbes({
    required String targetId,
    required String targetOs,
    required bool focused,
    List<String>? excludedPlugins,
    required FutureOr<ffi.PluginHostReply> Function(
      String pluginId,
      ffi.PluginHostCall,
    )
    hostCall,
  }) async => ffi.PluginProbeRunSummary(
    parsedPlugins: const [],
    failedPlugins: const [],
    timings: const [],
    metricsRevision: BigInt.zero,
  );

  @override
  Future<void> removeProbeTarget(String targetId) async {}

  @override
  String validateUiJson(String jsonStr) => jsonStr;
}

final class _EmptyServersNotifier extends ServersNotifier {
  final ServersState _state;

  _EmptyServersNotifier([this._state = const ServersState()]);

  @override
  ServersState build() => _state;
}

final class _StaticPluginsNotifier extends PluginsNotifier {
  final PluginsState _initial;
  int reloadCalls = 0;
  int approveCalls = 0;

  _StaticPluginsNotifier(this._initial);

  @override
  Future<PluginsState> build() async => _initial;

  @override
  Future<ffi.PluginInfo> approvePermissions(
    String id, {
    List<String>? expectedPermissions,
  }) async {
    approveCalls++;
    final prev = state.asData!.value.byId(id)!;
    final next = ffi.PluginInfo(
      id: prev.id,
      version: prev.version,
      title: prev.title,
      description: prev.description,
      glyph: prev.glyph,
      tone: prev.tone,
      permissions: prev.permissions,
      os: prev.os,
      approvedPermissions: prev.permissions,
      pendingPermissions: const [],
      signer: prev.signer,
      wasmDigest: prev.wasmDigest,
      generation: prev.generation,
      enabled: prev.enabled,
      isDev: prev.isDev,
      hasNativeUi: prev.hasNativeUi,
      hasServerCard: prev.hasServerCard,
      hasProbes: prev.hasProbes,
      hasHooks: prev.hasHooks,
      subscribedHooks: prev.subscribedHooks,
      hasWebUi: prev.hasWebUi,
      methods: prev.methods,
      sourcePath: prev.sourcePath,
    );
    final current = state.asData!.value.plugins;
    state = AsyncData(
      PluginsState(
        plugins: [for (final p in current) p.id == id ? next : p],
      ),
    );
    return next;
  }

  @override
  Future<ffi.PluginInfo> reloadPlugin(String id) async {
    reloadCalls++;
    final prev = state.asData!.value.byId(id)!;
    final next = ffi.PluginInfo(
      id: prev.id,
      version: prev.version,
      title: prev.title,
      description: prev.description,
      glyph: prev.glyph,
      tone: prev.tone,
      permissions: prev.permissions,
      os: prev.os,
      approvedPermissions: prev.approvedPermissions,
      pendingPermissions: prev.pendingPermissions,
      signer: prev.signer,
      wasmDigest: prev.wasmDigest,
      generation: prev.generation + BigInt.one,
      enabled: prev.enabled,
      isDev: prev.isDev,
      hasNativeUi: prev.hasNativeUi,
      hasServerCard: prev.hasServerCard,
      hasProbes: prev.hasProbes,
      hasHooks: prev.hasHooks,
      subscribedHooks: prev.subscribedHooks,
      hasWebUi: prev.hasWebUi,
      methods: prev.methods,
      sourcePath: prev.sourcePath,
    );
    final current = state.asData!.value.plugins;
    state = AsyncData(
      PluginsState(
        plugins: [for (final p in current) p.id == id ? next : p],
      ),
    );
    return next;
  }
}

void main() {
  testWidgets(
    'PluginUiView renders native primitives, syncs unfocused values, and drops removed inputs',
    (tester) async {
      String? firedId;
      Map<String, Object?>? firedPayload;

      Widget wrap(PluginUiNode tree) => MaterialApp(
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            child: PluginUiView(
              root: tree,
              onAction: (id, payload) {
                firedId = id;
                firedPayload = payload;
              },
            ),
          ),
        ),
      );

      const tree1 = PluginUiColumn(
        children: [
          PluginUiCard(
            title: 'Uptime',
            children: [
              PluginUiStat(
                label: 'CPU',
                value: '12.5%',
                tone: PluginUiTone.success,
              ),
              PluginUiKvRow(label: 'Host', value: 'node-1', monospace: true),
              PluginUiInput(id: 'cmd', label: 'Command', value: 'who'),
              PluginUiInput(
                id: 'secret',
                label: 'Token',
                value: 's3cr3t',
                obscure: true,
              ),
              PluginUiButton(id: 'run', label: 'Run', primary: true),
            ],
          ),
        ],
      );

      await tester.pumpWidget(wrap(tree1));
      await tester.pump();
      await tester.tap(find.text('Run'));
      await tester.pump();

      expect(firedId, 'run');
      expect((firedPayload?['values'] as Map?)?['cmd'], 'who');
      expect((firedPayload?['values'] as Map?)?['secret'], 's3cr3t');

      // Remove `secret` and update `cmd` to verify controller cleanup & sync.
      const tree2 = PluginUiColumn(
        children: [
          PluginUiInput(id: 'cmd', label: 'Command', value: 'uname -a'),
          PluginUiButton(id: 'run', label: 'Run', icon: 'play'),
        ],
      );
      await tester.pumpWidget(wrap(tree2));
      await tester.pump();
      await tester.tap(find.text('Run'));
      await tester.pump();

      final values = firedPayload?['values'] as Map?;
      expect(values?['cmd'], 'uname -a');
      expect(values?.containsKey('secret'), isFalse);
    },
  );

  testWidgets('PluginsPage displays plugin card, pending banner, and approves via sheet', (
    tester,
  ) async {
    final plugin = ffi.PluginInfo(
      id: 'example.uptime',
      version: '1.0.0',
      title: 'Uptime',
      description: null,
      glyph: 'timer',
      tone: 'teal',
      permissions: const ['status', 'process'],
      os: const [],
      approvedPermissions: const ['status'],
      pendingPermissions: const ['process'],
      signer: null,
      wasmDigest: 'abc',
      generation: BigInt.one,
      enabled: true,
      isDev: true,
      hasNativeUi: false,
      hasServerCard: false,
      hasProbes: false,
      hasHooks: false,
      subscribedHooks: const [],
      hasWebUi: false,
      methods: const [],
      sourcePath: '/tmp/uptime',
    );
    final notifier = _StaticPluginsNotifier(PluginsState(plugins: [plugin]));

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [pluginsProvider.overrideWith(() => notifier)],
        child: MaterialApp(
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const PluginsPage(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('Uptime'), findsOneWidget);
    expect(find.textContaining('DEV · gen 1'), findsOneWidget);
    expect(
      find.text(AppLocalizationsEn().pluginPermissionsPending),
      findsOneWidget,
    );

    // Tap the pending-permission strip action to open the risk-grouped sheet,
    // then confirm approval on a 390px narrow screen with zero overflow.
    await tester.tap(find.text(AppLocalizationsEn().pluginGrant).first);
    await tester.pumpAndSettle();
    expect(find.text('process'), findsWidgets);
    await tester.tap(find.text(AppLocalizationsEn().pluginGrant).last);
    await tester.pumpAndSettle();

    expect(notifier.approveCalls, 1);
    expect(
      find.text(AppLocalizationsEn().pluginPermissionsPending),
      findsNothing,
    );
  });

  testWidgets('PluginRunPage approves pending permissions and renders native UI on 390px', (
    tester,
  ) async {
    final adapter = _CardFfiAdapter();
    final svc = PluginService(ffiAdapter: adapter);
    final plugin = ffi.PluginInfo(
      id: 'example.native_demo',
      version: '1.0.0',
      title: 'Native Demo',
      description: null,
      glyph: 'dashboard',
      tone: 'teal',
      permissions: const ['status'],
      os: const [],
      approvedPermissions: const [],
      pendingPermissions: const ['status'],
      signer: null,
      wasmDigest: 'digest',
      generation: BigInt.one,
      enabled: true,
      isDev: false,
      hasNativeUi: true,
      hasServerCard: true,
      hasProbes: false,
      hasHooks: false,
      subscribedHooks: const [],
      hasWebUi: false,
      methods: const [
        ffi.PluginMethodInfo(
          kind: ffi.PluginExportKind.ui,
          name: 'spec',
          params: [],
        ),
      ],
      sourcePath: '/tmp/native_demo.fsba',
    );
    final notifier = _StaticPluginsNotifier(PluginsState(plugins: [plugin]));

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          pluginServiceProvider.overrideWithValue(svc),
          pluginsProvider.overrideWith(() => notifier),
          serversProvider.overrideWith(_EmptyServersNotifier.new),
        ],
        child: MaterialApp(
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const PluginRunPage(
            args: PluginRunArgs('example.native_demo'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Native Demo'), findsOneWidget);
    expect(adapter.cardCalls, 1);

    await tester.tap(find.text(AppLocalizationsEn().pluginGrant).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppLocalizationsEn().pluginGrant).last);
    await tester.pumpAndSettle();
    expect(notifier.approveCalls, 1);
    expect(adapter.cardCalls, greaterThanOrEqualTo(2));
  });

  testWidgets('PluginRunPage clears stale UI tree when switching to a failing server', (
    tester,
  ) async {
    addTearDown(closeTestDb);
    await openTestDb();
    Stores.setting.serverStatusUpdateInterval.put(0);
    final spiA = seedSshServer(id: 'srv-a', name: 'Alpha', host: '10.0.0.1');
    final spiB = seedSshServer(id: 'srv-b', name: 'Beta', host: '10.0.0.2');

    final adapter = _CardFfiAdapter(failServerIds: const {'srv-b'});
    final svc = PluginService(ffiAdapter: adapter);
    final plugin = ffi.PluginInfo(
      id: 'example.native_demo',
      version: '1.0.0',
      title: 'Native Demo',
      description: null,
      glyph: 'dashboard',
      tone: 'teal',
      permissions: const ['status'],
      os: const [],
      approvedPermissions: const ['status'],
      pendingPermissions: const [],
      signer: null,
      wasmDigest: 'digest',
      generation: BigInt.one,
      enabled: true,
      isDev: false,
      hasNativeUi: true,
      hasServerCard: false,
      hasProbes: false,
      hasHooks: false,
      subscribedHooks: const [],
      hasWebUi: false,
      methods: const [
        ffi.PluginMethodInfo(
          kind: ffi.PluginExportKind.ui,
          name: 'spec',
          params: [],
        ),
      ],
      sourcePath: '/tmp/native_demo.fsba',
    );
    final notifier = _StaticPluginsNotifier(PluginsState(plugins: [plugin]));
    final servers = ServersState(
      servers: {'srv-a': spiA, 'srv-b': spiB},
      serverOrder: const ['srv-a', 'srv-b'],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          pluginServiceProvider.overrideWithValue(svc),
          pluginsProvider.overrideWith(() => notifier),
          serversProvider.overrideWith(() => _EmptyServersNotifier(servers)),
        ],
        child: MaterialApp(
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const PluginRunPage(
            args: PluginRunArgs('example.native_demo', initialServerId: 'srv-a'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('SERVER SRV-A'), findsOneWidget);
    expect(find.text('Native Demo'), findsOneWidget);
    expect(find.text('Alpha'), findsOneWidget);
    expect(find.byIcon(Icons.expand_more), findsOneWidget);

    // Switch target server to Beta via the shared server picker: Alpha's stale UI must disappear.
    await tester.tap(find.text('Alpha'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Beta'));
    await tester.pumpAndSettle();

    expect(find.text('SERVER SRV-A'), findsNothing);
    expect(find.textContaining('server unreachable'), findsOneWidget);
    expect(find.text('Beta'), findsOneWidget);
    expect(find.text('Alpha'), findsNothing);

    // Tapping the top title line also opens the server picker.
    await tester.tap(find.text('Native Demo'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Alpha'), findsOneWidget);
    await tester.tap(find.text('Alpha'));
    await tester.pumpAndSettle();
    expect(find.text('SERVER SRV-A'), findsOneWidget);
    expect(find.text('Alpha'), findsOneWidget);
  });

  testWidgets('PluginRunPage two-line title handles narrow width, text scaling, and button semantics', (
    tester,
  ) async {
    addTearDown(closeTestDb);
    await openTestDb();
    Stores.setting.serverStatusUpdateInterval.put(0);
    final spiA = seedSshServer(
      id: 'srv-a',
      name: 'Very Long Production Cluster Node Name Alpha-01',
      host: '10.0.0.1',
    );
    final spiB = seedSshServer(id: 'srv-b', name: 'Beta', host: '10.0.0.2');

    final adapter = _CardFfiAdapter();
    final svc = PluginService(ffiAdapter: adapter);
    final plugin = ffi.PluginInfo(
      id: 'example.native_demo',
      version: '1.0.0',
      title: 'Very Long Plugin Title For Narrow Viewport Overflow Check',
      description: null,
      glyph: 'dashboard',
      tone: 'teal',
      permissions: const ['status'],
      os: const [],
      approvedPermissions: const ['status'],
      pendingPermissions: const [],
      signer: null,
      wasmDigest: 'digest',
      generation: BigInt.one,
      enabled: true,
      isDev: false,
      hasNativeUi: true,
      hasServerCard: false,
      hasProbes: false,
      hasHooks: false,
      subscribedHooks: const [],
      hasWebUi: false,
      methods: const [
        ffi.PluginMethodInfo(
          kind: ffi.PluginExportKind.ui,
          name: 'spec',
          params: [],
        ),
      ],
      sourcePath: '/tmp/native_demo.fsba',
    );
    final notifier = _StaticPluginsNotifier(PluginsState(plugins: [plugin]));
    final servers = ServersState(
      servers: {'srv-a': spiA, 'srv-b': spiB},
      serverOrder: const ['srv-a', 'srv-b'],
    );

    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final semanticsHandle = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            pluginServiceProvider.overrideWithValue(svc),
            pluginsProvider.overrideWith(() => notifier),
            serversProvider.overrideWith(() => _EmptyServersNotifier(servers)),
          ],
          child: MaterialApp(
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(2.0),
              ),
              child: child!,
            ),
            home: const PluginRunPage(
              args: PluginRunArgs('example.native_demo', initialServerId: 'srv-a'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final appBarRect = tester.getRect(find.byType(CustomAppBar));
      final titleRect = tester.getRect(
        find.text('Very Long Plugin Title For Narrow Viewport Overflow Check'),
      );
      final subtitleFinder = find.text(
        'Very Long Production Cluster Node Name Alpha-01',
      );
      final subtitleRect = tester.getRect(subtitleFinder);
      expect(subtitleRect.left, closeTo(titleRect.left, 0.5));
      final subCtx = tester.element(subtitleFinder);
      expect(
        tester.widget<Text>(subtitleFinder).style?.color,
        Theme.of(subCtx).colorScheme.onSurfaceVariant,
      );
      final chevronRect = tester.getRect(find.byIcon(Icons.expand_more));
      expect(chevronRect.right, lessThanOrEqualTo(appBarRect.right));
      final semantics = tester.getSemantics(find.byType(InkWell).first);
      final data = semantics.getSemanticsData();
      expect(semantics.flagsCollection.isButton, isTrue);
      expect(data.hasAction(SemanticsAction.tap), isTrue);
      expect(data.tooltip, isNotEmpty);
    } finally {
      semanticsHandle.dispose();
    }
  });

  testWidgets('PluginRunPage falls back to plain Text title when no targets exist', (
    tester,
  ) async {
    addTearDown(closeTestDb);
    await openTestDb();
    Stores.setting.serverStatusUpdateInterval.put(0);

    final adapter = _CardFfiAdapter();
    final svc = PluginService(ffiAdapter: adapter);
    final plugin = ffi.PluginInfo(
      id: 'example.native_demo',
      version: '1.0.0',
      title: 'Native Demo',
      description: null,
      glyph: 'dashboard',
      tone: 'teal',
      permissions: const ['status'],
      os: const [],
      approvedPermissions: const ['status'],
      pendingPermissions: const [],
      signer: null,
      wasmDigest: 'digest',
      generation: BigInt.one,
      enabled: true,
      isDev: false,
      hasNativeUi: true,
      hasServerCard: false,
      hasProbes: false,
      hasHooks: false,
      subscribedHooks: const [],
      hasWebUi: false,
      methods: const [
        ffi.PluginMethodInfo(
          kind: ffi.PluginExportKind.ui,
          name: 'spec',
          params: [],
        ),
      ],
      sourcePath: '/tmp/native_demo.fsba',
    );
    final notifier = _StaticPluginsNotifier(PluginsState(plugins: [plugin]));
    const emptyServers = ServersState(servers: {}, serverOrder: []);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          pluginServiceProvider.overrideWithValue(svc),
          pluginsProvider.overrideWith(() => notifier),
          serversProvider.overrideWith(() => _EmptyServersNotifier(emptyServers)),
        ],
        child: MaterialApp(
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const PluginRunPage(
            args: PluginRunArgs('example.native_demo'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Native Demo'), findsOneWidget);
    expect(find.byType(TwoLineText), findsNothing);
    expect(find.byIcon(Icons.expand_more), findsNothing);
  });

  testWidgets('PluginRunPage uses TwoLineText instead of switcher when only one target exists', (
    tester,
  ) async {
    addTearDown(closeTestDb);
    await openTestDb();
    Stores.setting.serverStatusUpdateInterval.put(0);
    final spiA = seedSshServer(id: 'srv-a', name: 'Alpha', host: '10.0.0.1');

    final adapter = _CardFfiAdapter();
    final svc = PluginService(ffiAdapter: adapter);
    final plugin = ffi.PluginInfo(
      id: 'example.native_demo',
      version: '1.0.0',
      title: 'Native Demo',
      description: null,
      glyph: 'dashboard',
      tone: 'teal',
      permissions: const ['status'],
      os: const [],
      approvedPermissions: const ['status'],
      pendingPermissions: const [],
      signer: null,
      wasmDigest: 'digest',
      generation: BigInt.one,
      enabled: true,
      isDev: false,
      hasNativeUi: true,
      hasServerCard: false,
      hasProbes: false,
      hasHooks: false,
      subscribedHooks: const [],
      hasWebUi: false,
      methods: const [
        ffi.PluginMethodInfo(
          kind: ffi.PluginExportKind.ui,
          name: 'spec',
          params: [],
        ),
      ],
      sourcePath: '/tmp/native_demo.fsba',
    );
    final notifier = _StaticPluginsNotifier(PluginsState(plugins: [plugin]));
    final servers = ServersState(
      servers: {'srv-a': spiA},
      serverOrder: const ['srv-a'],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          pluginServiceProvider.overrideWithValue(svc),
          pluginsProvider.overrideWith(() => notifier),
          serversProvider.overrideWith(() => _EmptyServersNotifier(servers)),
        ],
        child: MaterialApp(
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const PluginRunPage(
            args: PluginRunArgs('example.native_demo', initialServerId: 'srv-a'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.expand_more), findsNothing);
    expect(find.byType(TwoLineText), findsOneWidget);
    expect(find.text('Alpha'), findsOneWidget);
  });

  testWidgets('PluginUiView renders table, tabs, select, and divider primitives', (
    tester,
  ) async {
    String? firedId;
    Map<String, Object?>? firedPayload;

    const tree = PluginUiColumn(
      children: [
        PluginUiTabs(
          id: 'view_tab',
          selected: 'overview',
          options: [
            PluginUiOption(value: 'overview', label: 'Overview'),
            PluginUiOption(value: 'procs', label: 'Processes'),
          ],
        ),
        PluginUiDivider(),
        PluginUiTable(
          columns: ['PID', 'CMD'],
          rows: [
            ['1', 'systemd'],
            ['99', 'nginx'],
          ],
        ),
        PluginUiSelect(
          id: 'sort',
          label: 'Sort',
          value: 'cpu',
          options: [
            PluginUiOption(value: 'cpu', label: 'CPU'),
            PluginUiOption(value: 'mem', label: 'Memory'),
          ],
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            child: PluginUiView(
              root: tree,
              onAction: (id, payload) {
                firedId = id;
                firedPayload = payload;
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('PID'), findsOneWidget);
    expect(find.text('nginx'), findsOneWidget);
    expect(find.text('Sort'), findsOneWidget);
    expect(find.text('CPU'), findsOneWidget);
    expect(find.byType(Divider), findsOneWidget);

    await tester.tap(find.text('Processes'));
    await tester.pumpAndSettle();
    expect(firedId, 'view_tab');
    expect(firedPayload?['value'], 'procs');
  });

  testWidgets('PluginUiView renders grid and multi-select chipGroup', (
    tester,
  ) async {
    String? firedId;
    Map<String, Object?>? firedPayload;

    const tree = PluginUiGrid(
      columns: 2,
      spacing: 8,
      children: [
        PluginUiStat(label: 'Nodes', value: '4'),
        PluginUiChipGroup(
          id: 'filters',
          multi: true,
          selected: ['prod'],
          options: [
            PluginUiOption(value: 'prod', label: 'Prod'),
            PluginUiOption(value: 'edge', label: 'Edge'),
          ],
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: PluginUiView(
            root: tree,
            onAction: (id, payload) {
              firedId = id;
              firedPayload = payload;
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('NODES'), findsOneWidget);
    await tester.tap(find.text('Edge'));
    await tester.pumpAndSettle();
    expect(firedId, 'filters');
    expect(firedPayload?['selected'], ['prod', 'edge']);

    // Single-select chipGroup emits `value` and 3-column fractional-width grid renders cleanly.
    const singleTree = PluginUiGrid(
      columns: 3,
      spacing: 8,
      children: [
        PluginUiStat(label: 'A', value: '1'),
        PluginUiStat(label: 'B', value: '2'),
        PluginUiChipGroup(
          id: 'mode',
          multi: false,
          selected: ['fast'],
          options: [
            PluginUiOption(value: 'fast', label: 'Fast'),
            PluginUiOption(value: 'safe', label: 'Safe'),
          ],
        ),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SizedBox(
            width: 376.1,
            child: PluginUiView(
              root: singleTree,
              onAction: (id, payload) {
                firedId = id;
                firedPayload = payload;
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Safe'));
    await tester.pumpAndSettle();
    expect(firedId, 'mode');
    expect(firedPayload?['value'], 'safe');
  });

  testWidgets('PluginServerCard loads ui.card and reloads in place on generation bump', (
    tester,
  ) async {
    final adapter = _CardFfiAdapter();
    final svc = PluginService(ffiAdapter: adapter);

    ffi.PluginInfo makePlugin(
      int gen, {
      List<String> approved = const ['status'],
    }) => ffi.PluginInfo(
      id: 'example.native_demo',
      version: '1.0.0',
      title: 'Native Demo',
      description: null,
      glyph: 'dashboard',
      tone: 'teal',
      permissions: const ['status', 'process'],
      os: const [],
      approvedPermissions: approved,
      pendingPermissions: const [],
      signer: null,
      wasmDigest: 'digest-$gen',
      generation: BigInt.from(gen),
      enabled: true,
      isDev: false,
      hasNativeUi: true,
      hasServerCard: true,
      hasProbes: false,
      hasHooks: false,
      subscribedHooks: const [],
      hasWebUi: false,
      methods: const [
        ffi.PluginMethodInfo(
          kind: ffi.PluginExportKind.ui,
          name: 'card',
          params: [],
        ),
      ],
      sourcePath: '/tmp/native_demo.fsba',
    );

    Widget buildHost(
      int gen, {
      String serverId = 'srv-1',
      List<String> approved = const ['status'],
    }) => ProviderScope(
      overrides: [pluginServiceProvider.overrideWithValue(svc)],
      child: MaterialApp(
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: PluginServerCard(
            plugin: makePlugin(gen, approved: approved),
            serverId: serverId,
          ),
        ),
      ),
    );

    await tester.pumpWidget(buildHost(1));
    await tester.pumpAndSettle();
    expect(find.text('Native Demo'), findsOneWidget);
    expect(find.text('#1'), findsOneWidget);
    expect(adapter.cardCalls, 1);

    // Hot reload advances generation and refreshes card in place.
    await tester.pumpWidget(buildHost(2));
    await tester.pumpAndSettle();
    expect(find.text('#2'), findsOneWidget);
    expect(adapter.cardCalls, 2);

    // Permission approval without a generation bump also refreshes the card.
    await tester.pumpWidget(buildHost(2, approved: const ['status', 'process']));
    await tester.pumpAndSettle();
    expect(find.text('#3'), findsOneWidget);
    expect(adapter.cardCalls, 3);

    // Switching serverId triggers a clean reload for the new server.
    await tester.pumpWidget(
      buildHost(2, serverId: 'srv-2', approved: const ['status', 'process']),
    );
    await tester.pumpAndSettle();
    expect(find.text('#4'), findsOneWidget);
    expect(adapter.cardCalls, 4);

    // Crisp style renders uppercase title without nested CardX.
    await tester.pumpWidget(
      ProviderScope(
        overrides: [pluginServiceProvider.overrideWithValue(svc)],
        child: MaterialApp(
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: PluginServerCard(
              plugin: makePlugin(2),
              serverId: 'srv-2',
              style: StatusLayoutStyle.crisp,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('NATIVE DEMO'), findsOneWidget);
    expect(find.byType(CardX), findsNothing);
  });

  testWidgets('PluginUiView compact mode avoids nested CardX and SelectableText', (
    tester,
  ) async {
    const root = PluginUiColumn(
      children: [
        PluginUiStat(label: 'Running', value: '12', delta: 'ok'),
        PluginUiKvRow(label: 'Uptime', value: '3d'),
        PluginUiMarkdown(data: '**Summary**'),
        PluginUiEmpty(title: 'Nothing running', icon: 'info'),
      ],
    );
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: PluginUiView(root: root, compact: true),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Running'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.text('Nothing running'), findsOneWidget);
    expect(find.byType(CardX), findsNothing);
    expect(find.byType(EmptyMark), findsNothing);
    expect(find.byType(SelectableText), findsNothing);
  });

  testWidgets(
    'PluginReactiveView runs 0ms local search/sort, opens row sheet with confirm, and preserves state on hot reload',
    (tester) async {
      final remoteCalls = <(String, Map<String, Object?>)>[];

      PluginUiSpec makeSpec({String title = 'Tasks'}) => PluginUiSpec(
        initialState: {
          'query': '',
          'sortKey': 'cpu',
          'sortDesc': true,
          'selectedPid': '',
          'selectedCmd': '',
          'rows': [
            {'pid': '101', 'cmd': 'nginx', 'cpu': 0.8},
            {'pid': '202', 'cmd': 'redis', 'cpu': 0.2},
            // Duplicate itemKey & NaN progress must never crash Flutter.
            {'pid': '202', 'cmd': 'redis-dup', 'cpu': 'NaN'},
          ],
        },
        derived: const [
          PluginUiDerived(
            id: 'visibleRows',
            source: 'rows',
            ops: [
              PluginUiDerivedSearch(queryKey: 'query', fields: ['cmd', 'pid']),
              PluginUiDerivedSort(
                fieldKey: 'sortKey',
                descKey: 'sortDesc',
                numeric: true,
              ),
            ],
          ),
          PluginUiDerived(
            id: 'visibleCount',
            source: 'visibleRows',
            ops: [PluginUiDerivedCount()],
          ),
        ],
        root: PluginUiColumn(
          spacing: 8,
          children: [
            PluginUiText(text: title),
            const PluginUiStat(
              label: 'Matches',
              value: '0',
              valueKey: 'visibleCount',
            ),
            const PluginUiSearchBar(
              id: 'q',
              bind: 'query',
              placeholder: 'Filter procs',
            ),
            const PluginUiDataTable(
              id: 'tbl',
              itemsKey: 'visibleRows',
              itemKey: 'pid',
              columns: [
                PluginUiDataColumn(key: 'pid', label: 'PID', monospace: true),
                PluginUiDataColumn(
                  key: 'cmd',
                  label: 'CMD',
                  flex: 2,
                  sortable: true,
                ),
                PluginUiDataColumn(
                  key: 'cpu',
                  label: 'CPU',
                  progress: true,
                  numeric: true,
                  sortable: true,
                ),
              ],
              sortKeyBind: 'sortKey',
              sortDescBind: 'sortDesc',
              rowAction: PluginUiActionOpenSheet(
                sheet: 'detail',
                fromRow: {'selectedPid': 'pid', 'selectedCmd': 'cmd'},
              ),
            ),
          ],
        ),
        sheets: const {
          'detail': PluginUiSheetSpec(
            title: 'Process {{selectedPid}}',
            body: PluginUiKvRow(
              label: 'Command',
              value: '',
              valueKey: 'selectedCmd',
              monospace: true,
            ),
            submitLabel: 'Kill',
            submitAction: PluginUiActionRemote(
              action: 'kill',
              sendKeys: ['selectedPid'],
              confirm: PluginUiConfirmSpec(
                title: 'Confirm Kill',
                message: 'Kill {{selectedPid}}?',
                destructive: true,
              ),
            ),
            destructive: true,
          ),
        },
      );

      Widget host(PluginUiSpec spec) => ProviderScope(
        child: MaterialApp(
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: PluginReactiveView(
                sessionId: 'reactive-widget-test',
                spec: spec,
                onRemoteAction: (action, payload, {required isPoll}) async {
                  remoteCalls.add((action, payload));
                  return const PluginUiActionResult(
                    patch: {
                      'rows': [
                        {'pid': '202', 'cmd': 'redis', 'cpu': 0.2},
                      ],
                    },
                    effects: [PluginUiEffectCloseSheet()],
                  );
                },
              ),
            ),
          ),
        ),
      );

      await tester.pumpWidget(host(makeSpec()));
      await tester.pumpAndSettle();

      expect(find.text('nginx'), findsOneWidget);
      expect(find.text('redis'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);

      // 0ms local search: filters to nginx with ZERO remote calls.
      await tester.enterText(find.byType(TextField), 'ngi');
      await tester.pumpAndSettle();
      expect(find.text('nginx'), findsOneWidget);
      expect(find.text('redis'), findsNothing);
      expect(find.text('1'), findsOneWidget);
      expect(remoteCalls, isEmpty);

      // Stateful Hot Reload: new spec updates title while keeping typed `ngi` query!
      await tester.pumpWidget(host(makeSpec(title: 'Tasks v2')));
      await tester.pumpAndSettle();
      expect(find.text('Tasks v2'), findsOneWidget);
      expect(find.text('nginx'), findsOneWidget);
      expect(find.text('redis'), findsNothing);

      // Tap row -> opens sheet hydrated via `fromRow`, then confirm Kill -> remote call with ONLY `selectedPid`.
      await tester.tap(find.text('nginx'));
      await tester.pumpAndSettle();
      expect(find.text('Process 101'), findsOneWidget);
      await tester.tap(find.text('Kill'));
      await tester.pumpAndSettle();
      expect(find.text('Kill 101?'), findsOneWidget);
      await tester.tap(find.text(libL10n.ok).last);
      await tester.pumpAndSettle();

      expect(remoteCalls, hasLength(1));
      expect(remoteCalls.first.$1, 'kill');
      expect(remoteCalls.first.$2, {'selectedPid': '101'});
      // Sparse patch removed nginx; since query is still 'ngi', table is now empty!
      expect(find.text('nginx'), findsNothing);
      expect(find.text('0'), findsOneWidget);
    },
  );

  testWidgets('PluginReactiveView expands SearchBar beside Button in Row', (
    tester,
  ) async {
    final spec = PluginUiSpec(
      initialState: const {'query': ''},
      root: const PluginUiRow(
        spacing: 8,
        children: [
          PluginUiSearchBar(
            id: 'q',
            bind: 'query',
            placeholder: 'Filter items',
          ),
          PluginUiButton(id: 'add', label: 'New', icon: 'add', primary: true),
        ],
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SizedBox(
              width: 390,
              child: PluginReactiveView(
                sessionId: 'row-search-expand-test',
                spec: spec,
                onRemoteAction: (_, _, {required isPoll}) async =>
                    const PluginUiActionResult(),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final searchRect = tester.getRect(find.byType(SearchPill));
    final buttonRect = tester.getRect(find.text('New'));
    expect(searchRect.width, greaterThan(250));
    expect(buttonRect.right, greaterThan(340));
  });

  testWidgets('PluginReactiveView reuses fl_lib widgets for Markdown, Select, ChipGroup, Switch, Progress, and SectionHeader', (
    tester,
  ) async {
    final remoteCalls = <(String, Map<String, Object?>)>[];
    final spec = PluginUiSpec(
      initialState: const {
        'q': 'hello',
        'mode': 'fast',
        'filter': 'all',
        'tags': ['a'],
        'enabled': false,
        'progress': 0.5,
      },
      root: const PluginUiColumn(
        children: [
          PluginUiSectionHeader(
            label: 'Very Long Section Title For Narrow Viewport',
            countKey: 'mode',
          ),
          PluginUiSearchBar(id: 'sb', bind: 'q'),
          PluginUiMarkdown(data: '![remote](https://example.com/a.png)'),
          PluginUiSelect(
            id: 'mode_sel',
            label: 'Mode',
            value: 'fast',
            bind: 'mode',
            options: [
              PluginUiOption(value: 'fast', label: 'Fast'),
              PluginUiOption(value: 'safe', label: 'Safe'),
              PluginUiOption(value: 'safe', label: 'Safe Duplicate'),
            ],
            action: PluginUiActionRemote(action: 'mode_changed', sendKeys: ['mode']),
          ),
          PluginUiChipGroup(
            id: 'filter_chips',
            selected: ['all'],
            bind: 'filter',
            multi: false,
            options: [
              PluginUiOption(value: 'all', label: 'All'),
              PluginUiOption(value: 'all', label: 'All Duplicate'),
              PluginUiOption(value: 'err', label: 'Errors'),
            ],
            action: PluginUiActionRemote(action: 'filter_changed', sendKeys: ['filter']),
          ),
          PluginUiChipGroup(
            id: 'tag_chips',
            selected: ['a'],
            bind: 'tags',
            multi: true,
            options: [
              PluginUiOption(value: 'a', label: 'Alpha'),
              PluginUiOption(value: 'b', label: 'Beta'),
            ],
          ),
          PluginUiSwitch(
            id: 'en_sw',
            label: 'Enable feature',
            value: false,
            bind: 'enabled',
          ),
          PluginUiProgress(label: 'Sync', valueKey: 'progress'),
          PluginUiEmpty(title: 'Nothing here'),
        ],
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(
              child: PluginReactiveView(
                sessionId: 'fllib-reuse-test',
                spec: spec,
                onRemoteAction: (action, payload, {required isPoll}) async {
                  remoteCalls.add((action, payload));
                  return const PluginUiActionResult();
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(SectionHeader), findsOneWidget);
    expect(find.byType(PluginSafeMarkdown), findsOneWidget);
    expect(find.byType(InputDropdown<String>), findsOneWidget);
    expect(find.byType(SegmentedTabs<String?>), findsOneWidget);
    expect(find.byType(ChoiceWidget<String>), findsOneWidget);
    expect(find.byType(ProgressLine), findsOneWidget);
    expect(find.byType(EmptyMark), findsOneWidget);
    expect(tester.takeException(), isNull);

    // SearchPill clear button resets the bound store key to empty string.
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(find.text('hello'), findsNothing);

    // Re-tapping active single-select chip must not dispatch a spurious remote action.
    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();
    expect(remoteCalls, isEmpty);

    // Selecting a different single-select chip dispatches once with the new value.
    await tester.tap(find.text('Errors'));
    await tester.pumpAndSettle();
    expect(remoteCalls, hasLength(1));
    expect(remoteCalls.last.$1, 'filter_changed');
    expect(remoteCalls.last.$2, {'filter': 'err'});

    // InputDropdown opens menu and updates bound key + dispatches action.
    await tester.tap(find.byType(InputDropdown<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Safe'));
    await tester.pumpAndSettle();
    expect(remoteCalls, hasLength(2));
    expect(remoteCalls.last.$1, 'mode_changed');
    expect(remoteCalls.last.$2, {'mode': 'safe'});

    // Tapping the switch's ListTile label toggles SwitchX via row tap.
    expect(tester.widget<SwitchX>(find.byType(SwitchX)).value, isFalse);
    await tester.tap(find.text('Enable feature'));
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchX>(find.byType(SwitchX)).value, isTrue);
  });

  testWidgets('ProgressLine handles NaN, out-of-range values, and percentage semantics', (tester) async {
    final handle = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                ProgressLine(value: 0.5),
                ProgressLine(value: double.nan),
                ProgressLine(value: 2.5),
                ProgressLine(value: -0.5),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(
        tester.getSemantics(find.byType(ProgressLine).first).getSemanticsData().value,
        '50%',
      );
      expect(
        tester.getSemantics(find.byType(ProgressLine).at(1)).getSemanticsData().value,
        isEmpty,
      );
    } finally {
      handle.dispose();
    }
  });

  testWidgets(
    'PluginReactiveView renders SectionHeader, Banner, Expand, and ItemList with inline switch and menu',
    (tester) async {
      final remoteCalls = <(String, Map<String, Object?>)>[];
      final spec = PluginUiSpec(
        initialState: const {
          'user': 'root',
          'nextTitle': '0 * * * * · /usr/bin/uptime',
          'nextWhen': 'in 30m · 17:00',
          'preserved': ['MAILTO=ops@example.com'],
          'tasks': [
            {
              'id': 'line-0-abc',
              'summary': 'Every hour',
              'schedule': '0 * * * *',
              'command': '/usr/bin/uptime',
              'nextRun': 'in 30m · 17:00',
              'enabled': true,
              'disabledTag': '',
            },
          ],
        },
        derived: const [
          PluginUiDerived(
            id: 'taskCount',
            source: 'tasks',
            ops: [PluginUiDerivedCount()],
          ),
        ],
        root: const PluginUiColumn(
          children: [
            PluginUiRow(
              justify: 'between',
              children: [
                PluginUiBadge(text: '', textKey: 'user', icon: 'person'),
                PluginUiText(text: '1 enabled · 1 total', style: 'caption'),
              ],
            ),
            PluginUiBanner(
              icon: 'alarm',
              label: 'Next run',
              title: '',
              titleKey: 'nextTitle',
              trailingKey: 'nextWhen',
              monospace: true,
              tone: PluginUiTone.primary,
            ),
            PluginUiSectionHeader(label: 'Enabled', countKey: 'taskCount'),
            PluginUiItemList(
              id: 'list',
              itemsKey: 'tasks',
              itemKey: 'id',
              titleField: 'summary',
              subtitleField: 'command',
              subtitlePrefix: r'$',
              subtitleMonospace: true,
              badgeField: 'schedule',
              metaField: 'nextRun',
              enabledField: 'enabled',
              toggleAction: PluginUiActionRemote(
                action: 'set_enabled',
                fromRow: {'id': 'id', 'enabled': '__value'},
              ),
              menuActions: [
                PluginUiItemMenuAction(
                  label: 'Run now',
                  icon: 'play_arrow',
                  action: PluginUiActionRemote(
                    action: 'run_now',
                    fromRow: {'id': 'id'},
                  ),
                ),
              ],
            ),
            PluginUiExpand(
              title: 'Preserved lines',
              subtitle: '1 preserved',
              icon: 'notes',
              children: [PluginUiLogView(lines: [], linesKey: 'preserved')],
            ),
          ],
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(12),
                child: PluginReactiveView(
                  sessionId: 'native-cron-primitives-test',
                  spec: spec,
                  onRemoteAction: (action, payload, {required isPoll}) async {
                    remoteCalls.add((action, payload));
                    return const PluginUiActionResult();
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('root'), findsOneWidget);
      expect(find.text('Enabled'), findsOneWidget);
      expect(find.text('1'), findsOneWidget);
      expect(find.text('NEXT RUN'), findsOneWidget);
      expect(find.text('Every hour'), findsOneWidget);
      expect(find.text('/usr/bin/uptime'), findsOneWidget);
      expect(find.text('0 * * * *'), findsOneWidget);
      expect(find.text('Preserved lines'), findsOneWidget);

      // Flipping the inline SwitchX dispatches `set_enabled` with `id` and `enabled: false`.
      await tester.tap(find.byType(SwitchX));
      await tester.pumpAndSettle();
      expect(remoteCalls, hasLength(1));
      expect(remoteCalls.first.$1, 'set_enabled');
      expect(remoteCalls.first.$2, {'id': 'line-0-abc', 'enabled': false});
    },
  );

  testWidgets(
    'PluginUiView and PluginReactiveView render Sparkline, TimeSeriesChart, and HeatGrid backed by MetricStore',
    (tester) async {
      final fakeMetrics = _FakePluginMetricsBackend();
      fakeMetrics.series[('srv-1', 'core.cpu.total')] = [
        ffi.PluginSeriesPoint(tsMs: BigInt.from(1700000000000), value: 22.0),
        ffi.PluginSeriesPoint(tsMs: BigInt.from(1700000005000), value: 48.5),
      ];
      fakeMetrics.latest['srv-1'] = [
        ffi.PluginMetricSample(
          key: 'core.disk.usage',
          labels: const [('mount', '/')],
          value: const ffi.PluginMetricValue.ratio(value: 0.42),
          tsMs: BigInt.from(1700000005000),
        ),
        ffi.PluginMetricSample(
          key: 'core.disk.usage',
          labels: const [('mount', '/data')],
          value: const ffi.PluginMetricValue.ratio(value: 0.88),
          tsMs: BigInt.from(1700000005000),
        ),
      ];

      final container = ProviderContainer(
        overrides: [
          pluginMetricsBackendProvider.overrideWithValue(fakeMetrics),
        ],
      );
      addTearDown(container.dispose);

      const tree = PluginUiColumn(
        spacing: 10,
        children: [
          PluginUiSparkline(
            metricKey: 'core.cpu.total',
            label: 'CPU Live',
            tone: PluginUiTone.primary,
          ),
          PluginUiTimeSeriesChart(
            title: 'CPU History',
            unit: '%',
            yMax: 100,
            series: [
              PluginUiChartSeries(
                label: 'CPU',
                metricKey: 'core.cpu.total',
                tone: PluginUiTone.primary,
              ),
            ],
          ),
          PluginUiHeatGrid(
            title: 'Mounts',
            metricPrefix: 'core.disk.usage',
            columns: 2,
          ),
        ],
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(
              body: SingleChildScrollView(
                padding: EdgeInsets.all(12),
                child: PluginUiView(root: tree, serverId: 'srv-1'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(MiniSparkline), findsOneWidget);
      expect(find.byType(MetricChart), findsOneWidget);
      expect(find.text('CPU Live'), findsOneWidget);
      expect(find.text('48.5'), findsOneWidget);
      expect(find.text('CPU History'), findsOneWidget);
      expect(find.text('Mounts'), findsOneWidget);
      expect(find.text('/'), findsOneWidget);
      expect(find.text('42.0%'), findsOneWidget);
      expect(find.text('/data'), findsOneWidget);
      expect(find.text('88.0%'), findsOneWidget);

      // Push a new metric point and bump revision -> chart updates zero-copy.
      fakeMetrics.series[('srv-1', 'core.cpu.total')]!.add(
        ffi.PluginSeriesPoint(tsMs: BigInt.from(1700000010000), value: 73.0),
      );
      container
          .read(pluginMetricsRevisionsProvider.notifier)
          .setRevision('srv-1', 2);
      await tester.pumpAndSettle();
      expect(find.text('73'), findsOneWidget);
    },
  );

  testWidgets(
    'PluginReactiveView renders Sparkline, TimeSeriesChart, and HeatGrid from reactive store keys',
    (tester) async {
      final spec = PluginUiSpec(
        initialState: {
          'spark': [10.0, 25.0, 40.0],
          'seriesA': [12.0, 30.0, 55.0],
          'cells': [
            {'label': 'core0', 'value': 0.35, 'display': '35%'},
            {'label': 'core1', 'value': 0.90, 'display': '90%'},
          ],
        },
        root: const PluginUiColumn(
          spacing: 10,
          children: [
            PluginUiSparkline(valuesKey: 'spark', label: 'Reactive Spark'),
            PluginUiTimeSeriesChart(
              title: 'Reactive Series',
              unit: '%',
              series: [
                PluginUiChartSeries(label: 'Load', valuesKey: 'seriesA'),
              ],
            ),
            PluginUiHeatGrid(title: 'Cores', cellsKey: 'cells', columns: 2),
          ],
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(12),
                child: PluginReactiveView(
                  sessionId: 'reactive-charts-test',
                  spec: spec,
                  onRemoteAction: (_, _, {required isPoll}) async =>
                      const PluginUiActionResult(),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(MiniSparkline), findsOneWidget);
      expect(find.byType(MetricChart), findsOneWidget);
      expect(find.text('Reactive Spark'), findsOneWidget);
      expect(find.text('40'), findsOneWidget);
      expect(find.text('Reactive Series'), findsOneWidget);
      expect(find.text('core0'), findsOneWidget);
      expect(find.text('35%'), findsOneWidget);
      expect(find.text('core1'), findsOneWidget);
      expect(find.text('90%'), findsOneWidget);
    },
  );

  testWidgets(
    'Chart primitives handle unbounded Row width, extreme values, and malformed store heat cells safely',
    (tester) async {
      final spec = PluginUiSpec(
        initialState: {
          'badCells': [
            {'label': 123, 'value': '0.5', 'display': 99},
            {'label': 'nan', 'value': double.nan},
          ],
        },
        root: const PluginUiColumn(
          spacing: 10,
          children: [
            PluginUiRow(
              children: [
                PluginUiSparkline(
                  label: 'Very long sparkline label that must ellipsize cleanly',
                  values: [0.1, 0.4, 0.8],
                ),
                PluginUiTimeSeriesChart(
                  title: 'Extreme Bounds',
                  series: [
                    PluginUiChartSeries(label: 'Huge', values: [0, 1.7e308]),
                  ],
                ),
              ],
            ),
            PluginUiHeatGrid(title: 'Tolerant', cellsKey: 'badCells'),
          ],
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(12),
                child: PluginReactiveView(
                  sessionId: 'charts-edge-cases-test',
                  spec: spec,
                  onRemoteAction: (_, _, {required isPoll}) async =>
                      const PluginUiActionResult(),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(MiniSparkline), findsOneWidget);
      expect(find.byType(MetricChart), findsOneWidget);
      expect(find.text('123'), findsOneWidget);
      expect(find.text('99'), findsOneWidget);
      expect(find.text('nan'), findsOneWidget);
    },
  );

  testWidgets('PluginServerCard hides completely when ui.card returns hidden', (
    tester,
  ) async {
    final adapter = _CardFfiAdapter(
      cardResponse: '{"type":"hidden"}',
    );
    final svc = PluginService(ffiAdapter: adapter, bundledDefs: const []);
    final plugin = ffi.PluginInfo(
      id: 'serverbox.gpu',
      version: '0.1.0',
      title: 'GPU',
      description: null,
      glyph: 'memory',
      tone: 'purple',
      permissions: const ['process', 'metrics'],
      os: const [],
      approvedPermissions: const ['process', 'metrics'],
      pendingPermissions: const [],
      signer: null,
      wasmDigest: 'digest-gpu',
      generation: BigInt.one,
      enabled: true,
      isDev: false,
      hasNativeUi: true,
      hasServerCard: true,
      hasProbes: true,
      hasHooks: false,
      subscribedHooks: const [],
      hasWebUi: false,
      methods: const [
        ffi.PluginMethodInfo(
          kind: ffi.PluginExportKind.ui,
          name: 'card',
          params: [],
        ),
      ],
      sourcePath: '/tmp/serverbox.gpu.fsba',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          pluginServiceProvider.overrideWithValue(svc),
          serversProvider.overrideWith(() => _EmptyServersNotifier()),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: PluginServerCard(
              plugin: plugin,
              serverId: 'srv-headless',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('GPU'), findsNothing);
    expect(find.byType(CardX), findsNothing);
    expect(tester.getSize(find.byType(PluginServerCard)), Size.zero);
  });

  testWidgets(
    'PluginServerCard inline mode renders compact summary, alert banners, and rich progress without outer CardX',
    (tester) async {
      final summaryAdapter = _CardFfiAdapter(
        cardResponse: jsonEncode({
          'type': 'column',
          'children': [
            {
              'type': 'row',
              'children': [
                {'type': 'stat', 'label': 'Running', 'value': '145'},
                {
                  'type': 'stat',
                  'label': 'Failed',
                  'value': '2',
                  'tone': 'danger',
                },
              ],
            },
            {
              'type': 'banner',
              'label': 'Alert',
              'title': 'nginx.service failed',
              'tone': 'danger',
            },
          ],
        }),
      );
      final svc = PluginService(ffiAdapter: summaryAdapter);
      addTearDown(svc.dispose);

      final servicesPlugin = ffi.PluginInfo(
        id: 'serverbox.services',
        version: '1.0.0',
        title: 'Services',
        description: 'System services',
        glyph: 'layers',
        tone: 'ok',
        cardSlot: 'system',
        permissions: const ['process'],
        approvedPermissions: const ['process'],
        pendingPermissions: const [],
        os: const ['linux'],
        enabled: true,
        isDev: false,
        generation: BigInt.one,
        wasmDigest: 'digest',
        hasNativeUi: true,
        hasServerCard: true,
        hasProbes: false,
        hasHooks: false,
        subscribedHooks: const [],
        hasWebUi: false,
        methods: const [
          ffi.PluginMethodInfo(
            kind: ffi.PluginExportKind.ui,
            name: 'card',
            params: [],
          ),
        ],
        sourcePath: '/tmp/serverbox.services.fsba',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            pluginServiceProvider.overrideWithValue(svc),
            serversProvider.overrideWith(() => _EmptyServersNotifier()),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: PluginInlineSlotGroup(
                plugins: [servicesPlugin],
                serverId: 'srv-1',
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(CardX), findsNothing);
      expect(find.text('Services'), findsOneWidget);
      expect(find.text('2 failed'), findsOneWidget);
      expect(find.text('145 running'), findsOneWidget);
      expect(find.text('nginx.service failed'), findsOneWidget);

      // Rich node (Progress) renders borderless inline with progress bar.
      final richAdapter = _CardFfiAdapter(
        cardResponse: jsonEncode({
          'type': 'column',
          'children': [
            {
              'type': 'progress',
              'label': 'RTX 4090',
              'value': 0.62,
              'detail': '62%',
            },
          ],
        }),
      );
      final richSvc = PluginService(ffiAdapter: richAdapter);
      addTearDown(richSvc.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            pluginServiceProvider.overrideWithValue(richSvc),
            serversProvider.overrideWith(() => _EmptyServersNotifier()),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: PluginServerCard(
                plugin: servicesPlugin,
                serverId: 'srv-1',
                presentation: PluginCardPresentation.inline,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(CardX), findsNothing);
      expect(find.text('RTX 4090'), findsOneWidget);
      expect(find.byType(ProgressLine), findsOneWidget);
    },
  );

  testWidgets(
    'readStorageSmartSummary and readProcessSummary project MetricStore samples',
    (tester) async {
      final metrics = _FakePluginMetricsBackend();
      metrics.latest['srv-1'] = [
        ffi.PluginMetricSample(
          key: 'plugin.serverbox.storage.smart_healthy',
          labels: const [],
          value: const ffi.PluginMetricValue.gauge(value: 2),
          tsMs: BigInt.from(1000),
        ),
        ffi.PluginMetricSample(
          key: 'plugin.serverbox.storage.smart_warning',
          labels: const [],
          value: const ffi.PluginMetricValue.gauge(value: 1),
          tsMs: BigInt.from(1000),
        ),
        ffi.PluginMetricSample(
          key: 'plugin.serverbox.storage.smart_max_temp',
          labels: const [],
          value: const ffi.PluginMetricValue.gauge(value: 44.6),
          tsMs: BigInt.from(1000),
        ),
        ffi.PluginMetricSample(
          key: 'plugin.serverbox.process.tasks_total',
          labels: const [],
          value: const ffi.PluginMetricValue.gauge(value: 304),
          tsMs: BigInt.from(1000),
        ),
        ffi.PluginMetricSample(
          key: 'plugin.serverbox.process.load_1m',
          labels: const [],
          value: const ffi.PluginMetricValue.gauge(value: 6.77),
          tsMs: BigInt.from(1000),
        ),
      ];

      PluginStorageSmartSummary? smart;
      PluginProcessSummary? proc;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [pluginMetricsBackendProvider.overrideWithValue(metrics)],
          child: Consumer(
            builder: (context, ref, _) {
              smart = readStorageSmartSummary(ref, 'srv-1');
              proc = readProcessSummary(ref, 'srv-1');
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(smart, isNotNull);
      expect(smart!.total, 3);
      expect(smart!.hasIssues, isTrue);
      expect(smart!.badgeText(AppLocalizationsEn()), '1 SMART warning · 45°C');

      expect(proc, isNotNull);
      expect(proc!.totalTasks, 304);
      expect(
        proc!.badgeText(AppLocalizationsEn()),
        '304 processes · load 6.77',
      );
      expect(
        const PluginProcessSummary(
          totalTasks: 1,
        ).badgeText(AppLocalizationsEn()),
        '1 process',
      );
    },
  );

  testWidgets(
    'PluginReactiveView renders Bento unified hairline ItemList card, KPI stat tile, and framed TimeSeriesChart',
    (tester) async {
      final spec = PluginUiSpec(
        root: PluginUiColumn(
          spacing: 10,
          children: [
            const PluginUiGrid(
              columns: 2,
              children: [
                PluginUiStat(
                  label: 'Processes',
                  value: '304',
                  delta: '2 running',
                ),
                PluginUiStat(
                  label: 'Load',
                  value: '3.07',
                  tone: PluginUiTone.primary,
                ),
              ],
            ),
            const PluginUiTimeSeriesChart(
              title: 'Peak Temp',
              unit: '°C',
              series: [
                PluginUiChartSeries(
                  label: 'Peak',
                  values: [48.0, 50.5, 52.0],
                  tone: PluginUiTone.warning,
                ),
              ],
            ),
            const PluginUiSectionHeader(
              label: 'Services',
              countKey: 'svcCount',
            ),
            const PluginUiItemList(
              id: 'svc_list',
              itemsKey: 'svcs',
              itemKey: 'name',
              titleField: 'name',
              subtitleField: 'desc',
              badgeField: 'status',
              metaField: 'meta',
            ),
          ],
        ),
        initialState: const {
          'svcCount': 3,
          'svcs': [
            {
              'name': 'pveproxy.service',
              'desc': 'PVE API Proxy',
              'status': 'running',
              'meta': '34d',
            },
            {
              'name': 'nginx.service',
              'desc': 'Web server',
              'status': 'failed',
              'meta': '2m ago',
            },
            {
              'name': 'smbd.service',
              'desc': 'Samba daemon',
              'status': 'running',
              'meta': '34d',
            },
          ],
        },
      );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: SingleChildScrollView(
                child: PluginReactiveView(
                  sessionId: 'bento-subpage-test',
                  spec: spec,
                  onRemoteAction: (_, _, {required isPoll}) async =>
                      const PluginUiActionResult(),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // KPI tiles render uppercase labels + tabular figures inside cards.
      expect(find.byType(StatTile), findsNWidgets(2));
      expect(find.text('PROCESSES'), findsOneWidget);
      expect(find.text('304'), findsOneWidget);

      // Chart is framed in a card with live latest reading.
      expect(find.text('Peak Temp'), findsOneWidget);
      expect(find.text('52°C'), findsWidgets);

      // Section header displays right-aligned count meta.
      expect(find.byType(SectionHeader), findsOneWidget);
      expect(find.text('3'), findsOneWidget);

      // All 3 ItemList rows share ONE unified CardX (4 total cards:
      // 2 KPI tiles + 1 chart + 1 unified ItemList card, NOT 6 separate cards).
      expect(find.byType(CardX), findsNWidgets(4));
      expect(find.text('pveproxy.service'), findsOneWidget);
      expect(find.text('nginx.service'), findsOneWidget);
      expect(find.text('smbd.service'), findsOneWidget);
      expect(find.byType(StatusChip), findsNWidgets(3));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Bento sub-page handles >50-row virtualized ItemList in ListView, long banner trailing, and narrow form grids without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(360, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final manyRows = [
        for (var i = 0; i < 65; i++)
          {
            'id': 'svc-$i',
            'name': 'service-$i.service',
            'desc': 'Background daemon $i',
            'status': i == 0 ? 'failed' : 'running',
            'meta': '${i}m',
          },
      ];
      final spec = PluginUiSpec(
        root: PluginUiColumn(
          spacing: 10,
          children: [
            const PluginUiBanner(
              icon: 'warning',
              label: 'Notice',
              title: 'Unit listing truncated on remote host',
              trailing:
                  'Very long trailing diagnostic detail exceeding phone width to verify ellipsis truncation without RenderFlex overflow',
              tone: PluginUiTone.warning,
            ),
            const PluginUiCard(
              title: 'Form',
              children: [
                PluginUiGrid(
                  columns: 2,
                  children: [
                    PluginUiInput(id: 'f_port', label: 'Port', value: '5201'),
                    PluginUiSelect(
                      id: 'f_proto',
                      label: 'Protocol',
                      value: 'tcp',
                      options: [
                        PluginUiOption(value: 'tcp', label: 'TCP'),
                        PluginUiOption(value: 'udp', label: 'UDP'),
                      ],
                    ),
                  ],
                ),
              ],
            ),
            const PluginUiItemList(
              id: 'many_svcs',
              itemsKey: 'rows',
              itemKey: 'id',
              titleField: 'name',
              subtitleField: 'desc',
              badgeField: 'status',
              metaField: 'meta',
            ),
          ],
        ),
        initialState: {'rows': manyRows},
      );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: ListView(
                padding: const EdgeInsets.all(13),
                children: [
                  PluginReactiveView(
                    sessionId: 'bento-stress-test',
                    spec: spec,
                    onRemoteAction: (_, _, {required isPoll}) async =>
                        const PluginUiActionResult(),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(NoticeBanner), findsOneWidget);
      expect(find.text('service-0.service'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'PluginReactiveView(scrollable: true) virtualizes 200-row ItemList as full-page slivers without nested ListView',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final manyRows = [
        for (var i = 0; i < 200; i++)
          {
            'id': 'svc-$i',
            'name': 'unit-$i.service',
            'desc': 'Daemon #$i',
            'status': i.isEven ? 'Running' : 'Stopped',
            'tag': 'user · service',
            'meta': 'up ${i}d',
          },
      ];
      final spec = PluginUiSpec(
        root: const PluginUiColumn(
          spacing: 10,
          children: [
            PluginUiChipGroup(
              id: 'status_filter',
              selected: ['all'],
              bind: 'filter',
              multi: false,
              options: [
                PluginUiOption(value: 'all', label: 'All'),
                PluginUiOption(value: 'running', label: 'Running'),
                PluginUiOption(value: 'stopped', label: 'Stopped'),
              ],
            ),
            PluginUiCond(
              key: 'showList',
              truthy: true,
              then: [
                PluginUiSectionHeader(label: 'Services', countKey: 'count'),
                PluginUiItemList(
                  id: 'sliver_svcs',
                  itemsKey: 'rows',
                  itemKey: 'id',
                  titleField: 'name',
                  subtitleField: 'desc',
                  badgeField: 'status',
                  tagField: 'tag',
                  metaField: 'meta',
                ),
              ],
            ),
          ],
        ),
        initialState: {
          'filter': 'all',
          'showList': true,
          'count': '200',
          'rows': manyRows,
        },
      );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: PluginReactiveView(
                sessionId: 'sliver-full-page-test',
                spec: spec,
                scrollable: true,
                onRemoteAction: (_, _, {required isPoll}) async =>
                    const PluginUiActionResult(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(SegmentedTabs<String?>), findsOneWidget);
      expect(find.byType(SliverCard), findsOneWidget);
      expect(find.byType(ListView), findsNothing);
      expect(find.text('unit-0.service'), findsOneWidget);
      expect(find.text('unit-199.service'), findsNothing);

      final verticalScrollable = find.byWidgetPredicate(
        (w) => w is Scrollable && w.axis == Axis.vertical,
      );
      await tester.scrollUntilVisible(
        find.text('unit-199.service'),
        500,
        scrollable: verticalScrollable,
      );
      await tester.pumpAndSettle();
      expect(find.text('unit-199.service'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Sliver DataTable, RefreshIndicator, headerSlivers, narrow/680px rows, and empty-selected SegmentedTabs render without overflow',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(260, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final rows = [
        for (var i = 0; i < 40; i++)
          {'id': 'r$i', 'name': 'row-$i', 'val': '$i%'},
      ];
      final itemRows = [
        {
          'id': 'i0',
          'title': 'Extremely Long Service Unit Name For Boundary Layout Testing',
          'sub': '/usr/bin/example --flag=very-long-argument-value',
          'badge': 'Running Long Status',
          'tag': 'user · socket · enabled · extra',
          'meta': 'in 10h 6m · Tomorrow 03:00',
          'enabled': true,
        },
      ];
      final spec = PluginUiSpec(
        root: const PluginUiColumn(
          spacing: double.nan,
          children: [
            PluginUiRow(
              children: [
                PluginUiChipGroup(
                  id: 'unset_single',
                  selected: [],
                  bind: 'unset',
                  multi: false,
                  options: [
                    PluginUiOption(value: 'a', label: 'Alpha'),
                    PluginUiOption(value: 'b', label: 'Beta'),
                  ],
                ),
                PluginUiButton(
                  id: 'ord',
                  label: 'Desc',
                  action: PluginUiActionSet(key: 'unset', value: 'a'),
                ),
              ],
            ),
            PluginUiSectionHeader(
              label: 'Very Long Section Title On Tiny Screen',
              countKey: 'longMeta',
            ),
            PluginUiItemList(
              id: 'boundary_items',
              itemsKey: 'items',
              itemKey: 'id',
              titleField: 'title',
              subtitleField: 'sub',
              badgeField: 'badge',
              tagField: 'tag',
              metaField: 'meta',
              enabledField: 'enabled',
              toggleAction: PluginUiActionSet(key: 'toggled', value: true),
              menuActions: [
                PluginUiItemMenuAction(
                  label: 'Inspect',
                  action: PluginUiActionSet(key: 'inspected', value: true),
                ),
              ],
            ),
            PluginUiDataTable(
              id: 'sliver_tbl',
              itemsKey: 'rows',
              itemKey: 'id',
              sortKeyBind: 'sortKey',
              sortDescBind: 'sortDesc',
              columns: [
                PluginUiDataColumn(key: 'name', label: 'Name', sortable: true),
                PluginUiDataColumn(
                  key: 'val',
                  label: 'Value',
                  numeric: true,
                  sortable: true,
                ),
              ],
            ),
          ],
        ),
        initialState: {
          'unset': null,
          'longMeta': '141 running · 321 total units',
          'items': itemRows,
          'rows': rows,
          'sortKey': 'name',
          'sortDesc': false,
        },
      );

      Widget buildApp() => ProviderScope(
        child: MaterialApp(
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: PluginReactiveView(
              sessionId: 'sliver-boundary-test',
              spec: spec,
              scrollable: true,
              headerSlivers: const [
                SliverToBoxAdapter(child: Text('HEADER_BANNER')),
              ],
              onRefresh: () async {},
              onRemoteAction: (_, _, {required isPoll}) async =>
                  const PluginUiActionResult(),
            ),
          ),
        ),
      );

      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      expect(find.text('HEADER_BANNER'), findsOneWidget);
      expect(find.byType(RefreshIndicator), findsOneWidget);
      expect(find.byType(SegmentedTabs<String?>), findsOneWidget);
      expect(find.byType(SliverCard), findsNWidgets(2));
      expect(tester.takeException(), isNull);

      // Re-test right at the 680px wide-row breakpoint.
      await tester.binding.setSurfaceSize(const Size(720, 844));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Trailing PluginUiEmpty centers inside SliverFillRemaining with subtitle and tonal CTA button',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final calls = <String>[];
      final spec = PluginUiSpec(
        initialState: const {'tab': 'a', 'otherVisible': false},
        root: const PluginUiColumn(
          children: [
            PluginUiBadge(text: 'ufw · Inactive', icon: 'shield'),
            PluginUiCond(
              key: 'tab',
              equals: 'a',
              then: [
                PluginUiEmpty(
                  title: 'Root required',
                  subtitle:
                      'Root privileges are required to read firewall rules.',
                  icon: 'lock',
                  actionLabel: 'Unlock',
                  action: PluginUiActionRemote(action: 'load'),
                ),
              ],
            ),
            // Trailing inactive sibling must not prevent centering the visible Empty.
            PluginUiCond(
              key: 'otherVisible',
              truthy: true,
              then: [PluginUiText(text: 'Hidden sibling')],
            ),
          ],
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: PluginReactiveView(
                sessionId: 'centered-empty-test',
                spec: spec,
                scrollable: true,
                onRemoteAction: (action, _, {required isPoll}) async {
                  calls.add(action);
                  return const PluginUiActionResult();
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(SliverFillRemaining), findsOneWidget);
      expect(find.byType(EmptyMark), findsOneWidget);
      expect(find.text('Root required'), findsOneWidget);
      expect(
        find.text('Root privileges are required to read firewall rules.'),
        findsOneWidget,
      );
      final unlockFinder = find.widgetWithText(FilledButton, 'Unlock');
      expect(unlockFinder, findsOneWidget);

      // Verify exact viewport fit (zero phantom 24px scroll extent) & centering.
      final scrollableState = tester.state<ScrollableState>(
        find.byWidgetPredicate(
          (w) => w is Scrollable && w.axis == Axis.vertical,
        ),
      );
      expect(scrollableState.position.maxScrollExtent, 0.0);
      final center = tester.getCenter(find.byType(EmptyMark));
      expect(center.dy, greaterThan(300));

      await tester.tap(unlockFinder);
      await tester.pumpAndSettle();
      expect(calls, ['load']);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'PluginReactiveView shows centered circular LoadingRing during initAction with zero bare LinearProgressIndicator',
    (tester) async {
      final completer = Completer<PluginUiActionResult>();
      final spec = PluginUiSpec(
        initAction: 'load',
        initialState: const {'ready': ''},
        root: const PluginUiText(text: '', textKey: 'ready'),
      );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: PluginReactiveView(
                sessionId: 'init-loading-ring-test',
                spec: spec,
                scrollable: true,
                onRemoteAction: (_, _, {required isPoll}) => completer.future,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(LoadingRing), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);

      completer.complete(
        const PluginUiActionResult(patch: {'ready': 'Loaded rows'}),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LoadingRing), findsNothing);
      expect(find.text('Loaded rows'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Narrow ItemList row with menuActions aligns bottom-right meta padding symmetrically with menu icon and left edge',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final spec = PluginUiSpec(
        initialState: const {
          'disks': [
            {
              'id': 'nvme0n1',
              'name': 'nvme0n1',
              'sub': '/dev/nvme0n1 · 932 GiB · NVME · SSD',
              'badge': 'System partition',
              'meta': '3 parts',
            },
          ],
        },
        root: const PluginUiItemList(
          id: 'disks',
          itemsKey: 'disks',
          itemKey: 'id',
          titleField: 'name',
          subtitleField: 'sub',
          badgeField: 'badge',
          metaField: 'meta',
          menuActions: [
            PluginUiItemMenuAction(
              label: 'Details',
              action: PluginUiActionRemote(action: 'details'),
            ),
          ],
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: PluginReactiveView(
                sessionId: 'narrow-item-list-padding-test',
                spec: spec,
                scrollable: true,
                onRemoteAction: (_, _, {required isPoll}) async =>
                    const PluginUiActionResult(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final rowRect = tester.getRect(
        find.ancestor(
          of: find.text('nvme0n1'),
          matching: find.byWidgetPredicate(
            (w) =>
                w is Padding &&
                w.padding is EdgeInsetsDirectional &&
                (w.padding as EdgeInsetsDirectional).start == 15,
          ),
        ),
      );
      final titleRect = tester.getRect(find.text('nvme0n1'));
      final metaRect = tester.getRect(find.text('3 parts'));
      final menuIconRect = tester.getRect(find.byIcon(Icons.more_horiz));

      final leftInset = titleRect.left - rowRect.left;
      final metaRightInset = rowRect.right - metaRect.right;
      final menuRightInset = rowRect.right - menuIconRect.right;
      final bottomInset = rowRect.bottom - metaRect.bottom;

      expect(leftInset, closeTo(15.0, 0.5));
      expect(metaRightInset, closeTo(15.0, 0.5));
      expect(menuRightInset, closeTo(15.0, 0.5));
      expect(bottomInset, greaterThanOrEqualTo(11.5));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'PluginRunPage renders spec.fab as standard Btn.icon in CustomAppBar and uses LoadingRing while loading',
    (tester) async {
      final specGate = Completer<String>();
      final adapter = _GatedSpecFfiAdapter(specGate.future);
      final svc = PluginService(ffiAdapter: adapter);
      final plugin = ffi.PluginInfo(
        id: 'serverbox.cron',
        version: '1.0.0',
        title: 'Cron Tasks',
        description: null,
        glyph: 'schedule',
        tone: 'info',
        permissions: const [],
        os: const [],
        approvedPermissions: const [],
        pendingPermissions: const [],
        signer: null,
        wasmDigest: 'digest',
        generation: BigInt.one,
        enabled: true,
        isDev: false,
        hasNativeUi: true,
        hasServerCard: false,
        hasProbes: false,
        hasHooks: false,
        subscribedHooks: const [],
        hasWebUi: false,
        methods: const [
          ffi.PluginMethodInfo(
            kind: ffi.PluginExportKind.ui,
            name: 'spec',
            params: [],
          ),
        ],
        sourcePath: '/tmp/cron.fsba',
      );
      final notifier = _StaticPluginsNotifier(PluginsState(plugins: [plugin]));

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            pluginServiceProvider.overrideWithValue(svc),
            pluginsProvider.overrideWith(() => notifier),
            serversProvider.overrideWith(_EmptyServersNotifier.new),
          ],
          child: MaterialApp(
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const PluginRunPage(args: PluginRunArgs('serverbox.cron')),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(LoadingRing), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);

      specGate.complete(
        jsonEncode({
          'version': 1,
          'fab': {
            'icon': 'add',
            'label': 'Add job',
            'action': {'kind': 'set', 'key': 'added', 'value': true},
          },
          'root': {'type': 'text', 'text': 'Cron list'},
          'initialState': const <String, Object?>{},
        }),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LoadingRing), findsNothing);
      final addIconFinder = find.descendant(
        of: find.byType(CustomAppBar),
        matching: find.byIcon(Icons.add),
      );
      expect(addIconFinder, findsOneWidget);
      expect(
        find.ancestor(of: addIconFinder, matching: find.byType(Btn)),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'PluginRunPage and PluginsPage show Built-in badge for verified bundled plugins and Unsigned for unverified ones',
    (tester) async {
      final tmp = Directory.systemTemp.createTempSync('plugin_ui_builtin_');
      addTearDown(() => tmp.deleteSync(recursive: true));
      final bundledBytes = Uint8List.fromList([0x1f, 0x8b, 9, 8, 7]);
      final bundledFile = File('${tmp.path}/serverbox.firewall.fsba')
        ..writeAsBytesSync(bundledBytes);

      final adapter = _CardFfiAdapter();
      final svc = PluginService(
        ffiAdapter: adapter,
        bundledDefs: const [
          BundledPluginDef(
            id: 'serverbox.firewall',
            version: '0.2.1',
            assetPath: 'assets/plugins/serverbox.firewall.fsba',
          ),
        ],
        bundledLoader: (path) async =>
            path == 'assets/plugins/serverbox.firewall.fsba' ? bundledBytes : null,
      );
      final plugin = ffi.PluginInfo(
        id: 'serverbox.firewall',
        version: '0.2.1',
        title: 'Firewall',
        description: null,
        glyph: 'shield',
        tone: 'warn',
        permissions: const ['process', 'root'],
        os: const [],
        approvedPermissions: const [],
        pendingPermissions: const ['process', 'root'],
        signer: null,
        wasmDigest: 'digest',
        generation: BigInt.one,
        enabled: true,
        isDev: false,
        hasNativeUi: true,
        hasServerCard: true,
        hasProbes: false,
        hasHooks: false,
        subscribedHooks: const [],
        hasWebUi: false,
        methods: const [],
        sourcePath: bundledFile.path,
      );
      final notifier = _StaticPluginsNotifier(PluginsState(plugins: [plugin]));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            pluginServiceProvider.overrideWithValue(svc),
            pluginsProvider.overrideWith(() => notifier),
            serversProvider.overrideWith(_EmptyServersNotifier.new),
          ],
          child: MaterialApp(
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const PluginRunPage(args: PluginRunArgs('serverbox.firewall')),
          ),
        ),
      );
      await tester.pumpAndSettle();

      Future<void> drainIoAndPump(Finder target) async {
        for (var i = 0; i < 40 && target.evaluate().isEmpty; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
          await tester.pump();
        }
        await tester.pumpAndSettle();
      }

      await tester.tap(find.text(AppLocalizationsEn().pluginGrant).first);
      final builtInFinder = find.text(AppLocalizationsEn().pluginBuiltIn);
      await drainIoAndPump(builtInFinder);
      expect(builtInFinder, findsOneWidget);
      expect(find.text(AppLocalizationsEn().pluginUnsigned), findsNothing);
      final ctx = tester.element(find.byType(PluginRunPage));
      final okColor = PluginGlyphBadge.resolveTone(ctx, 'ok');
      final warnColor = PluginGlyphBadge.resolveTone(ctx, 'warn');
      expect(tester.widget<Text>(builtInFinder).style?.color, okColor);

      // Dismiss sheet, then verify signed takes precedence over isBuiltIn and
      // unverified unsigned shows Unsigned in warnColor.
      await tester.tap(find.text(libL10n.cancel));
      await tester.pumpAndSettle();

      unawaited(
        showPluginPermissionSheet(
          ctx,
          title: 'Firewall',
          id: 'serverbox.firewall',
          version: '0.2.1',
          permissions: const ['process'],
          signer: 'serverbox-2026',
          isBuiltIn: true,
          readOnly: true,
        ),
      );
      await tester.pumpAndSettle();
      final signedFinder = find.text('serverbox-2026');
      expect(signedFinder, findsOneWidget);
      expect(tester.widget<Text>(signedFinder).style?.color, okColor);
      expect(find.text(AppLocalizationsEn().pluginBuiltIn), findsNothing);
      await tester.tap(find.text(libL10n.ok));
      await tester.pumpAndSettle();

      unawaited(
        showPluginPermissionSheet(
          ctx,
          title: 'ThirdParty',
          id: 'thirdparty.tool',
          version: '1.0.0',
          permissions: const ['process'],
          signer: null,
          isBuiltIn: false,
          readOnly: true,
        ),
      );
      await tester.pumpAndSettle();
      final unsignedFinder = find.text(AppLocalizationsEn().pluginUnsigned);
      expect(unsignedFinder, findsOneWidget);
      expect(tester.widget<Text>(unsignedFinder).style?.color, warnColor);
      expect(find.text(AppLocalizationsEn().pluginBuiltIn), findsNothing);
      await tester.tap(find.text(libL10n.ok));
      await tester.pumpAndSettle();

      // PluginsPage pending-permissions sheet also displays Built-in for verified bundled plugin.
      final listNotifier = _StaticPluginsNotifier(
        PluginsState(plugins: [plugin]),
      );
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            pluginServiceProvider.overrideWithValue(svc),
            pluginsProvider.overrideWith(() => listNotifier),
          ],
          child: const MaterialApp(
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: PluginsPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppLocalizationsEn().pluginGrant).first);
      await drainIoAndPump(builtInFinder);
      expect(builtInFinder, findsOneWidget);
      expect(find.text(AppLocalizationsEn().pluginUnsigned), findsNothing);
      await tester.tap(find.text(libL10n.cancel));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'PluginReactiveView renders SortMenuButton beside SearchBar, toggles direction, and switches field with defaultDesc',
    (tester) async {
      final spec = PluginUiSpec.fromMap({
        'version': 1,
        'initialState': {
          'query': '',
          'sortField': 'cpu',
          'sortDesc': true,
          'procs': [
            {'key': '1', 'name': 'zeta', 'cpu': 10},
            {'key': '2', 'name': 'alpha', 'cpu': 90},
          ],
        },
        'derived': [
          {
            'id': 'sortedProcs',
            'source': 'procs',
            'ops': [
              {'op': 'sort', 'fieldKey': 'sortField', 'descKey': 'sortDesc'},
            ],
          },
        ],
        'root': {
          'type': 'column',
          'spacing': 10,
          'children': [
            {
              'type': 'row',
              'spacing': 8,
              'children': [
                {'type': 'searchBar', 'id': 'q', 'bind': 'query'},
                {
                  'type': 'sort',
                  'id': 'proc_sort',
                  'bind': 'sortField',
                  'descBind': 'sortDesc',
                  'value': 'cpu',
                  'descending': true,
                  'options': [
                    {'value': 'cpu', 'label': 'CPU', 'defaultDesc': true},
                    {'value': 'name', 'label': 'Name', 'defaultDesc': false},
                  ],
                },
              ],
            },
            {
              'type': 'itemList',
              'id': 'list',
              'itemsKey': 'sortedProcs',
              'itemKey': 'key',
              'titleField': 'name',
            },
          ],
        },
      });

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: PluginReactiveView(
                sessionId: 'sort_menu_test',
                spec: spec,
                onRemoteAction: (_, _, {required isPoll}) async =>
                    const PluginUiActionResult(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Initially CPU descending -> alpha (90) above zeta (10).
      expect(find.byType(SortMenuButton<String>), findsOneWidget);
      expect(find.byType(SearchPill), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('alpha')).dy,
        lessThan(tester.getTopLeft(find.text('zeta')).dy),
      );
      expect(find.byIcon(Icons.arrow_downward_rounded), findsOneWidget);

      // Tap sort button, tap active CPU -> flips to ascending (zeta above alpha).
      await tester.tap(find.byType(SortMenuButton<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('CPU').last);
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.arrow_upward_rounded), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('zeta')).dy,
        lessThan(tester.getTopLeft(find.text('alpha')).dy),
      );

      // Tap sort button, switch to Name (defaultDesc: false -> ascending -> alpha above zeta).
      await tester.tap(find.byType(SortMenuButton<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Name').last);
      await tester.pumpAndSettle();
      expect(find.text('Name'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_upward_rounded), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('alpha')).dy,
        lessThan(tester.getTopLeft(find.text('zeta')).dy),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'SortMenuButton handles unknown value fallback flip, tight width, large text scale, disabled, and field-only modes',
    (tester) async {
      (String, bool)? lastChange;
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(2.0),
            ),
            child: Scaffold(
              body: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Empty options collapses to shrink.
                  SortMenuButton<String>(
                    options: const [],
                    value: 'cpu',
                    onChanged: (_, _) {},
                  ),
                  // Tight 90px width with unknown value still fits cleanly and flips fallback.
                  SizedBox(
                    width: 90,
                    child: SortMenuButton<String>(
                      buttonKey: const ValueKey('tight_sort'),
                      value: 'unknown_field',
                      descending: true,
                      options: const [
                        SortMenuOption(
                          value: 'cpu',
                          label: 'VeryLongSortLabel',
                          defaultDescending: true,
                        ),
                        SortMenuOption(
                          value: 'name',
                          label: 'Name',
                          defaultDescending: false,
                        ),
                      ],
                      onChanged: (v, d) => lastChange = (v, d),
                    ),
                  ),
                  // Disabled button ignores taps.
                  SortMenuButton<String>(
                    buttonKey: const ValueKey('disabled_sort'),
                    value: 'cpu',
                    options: const [
                      SortMenuOption(value: 'cpu', label: 'CPU'),
                    ],
                    onChanged: null,
                  ),
                  // Field-only mode hides direction arrow.
                  SortMenuButton<String>(
                    buttonKey: const ValueKey('nodir_sort'),
                    value: 'cpu',
                    showDirection: false,
                    options: const [
                      SortMenuOption(value: 'cpu', label: 'CPU'),
                      SortMenuOption(value: 'name', label: 'Name'),
                    ],
                    onChanged: (v, d) => lastChange = (v, d),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Tapping fallback item ('VeryLongSortLabel') flips descending true -> false.
      await tester.tap(find.byKey(const ValueKey('tight_sort')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('VeryLongSortLabel').last);
      await tester.pumpAndSettle();
      expect(lastChange, ('cpu', false));

      // Disabled sort button does not open menu.
      await tester.tap(find.byKey(const ValueKey('disabled_sort')));
      await tester.pumpAndSettle();
      expect(find.text('Name'), findsNothing);

      // Field-only sort hides direction arrow inside its button.
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('nodir_sort')),
          matching: find.byIcon(Icons.arrow_downward_rounded),
        ),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );
}

final class _GatedSpecFfiAdapter extends _CardFfiAdapter {
  final Future<String> _specJson;

  _GatedSpecFfiAdapter(this._specJson);

  @override
  Future<String> invoke(
    ffi.PluginInvokeRequest req,
    FutureOr<ffi.PluginHostReply> Function(ffi.PluginHostCall) hostCall,
  ) {
    if (req.method == 'spec') return _specJson;
    return super.invoke(req, hostCall);
  }
}

final class _FakePluginMetricsBackend implements PluginMetricsBackend {
  final Map<(String, String), List<ffi.PluginSeriesPoint>> series = {};
  final Map<String, List<ffi.PluginMetricSample>> latest = {};
  final Map<String, int> revs = {};

  @override
  int publishCore(String targetId, List<ffi.PluginMetricSample> samples) => 0;

  @override
  List<ffi.PluginMetricSample> queryLatest(String targetId, String prefix) =>
      (latest[targetId] ?? const [])
          .where((s) => s.key.startsWith(prefix))
          .toList();

  @override
  List<ffi.PluginSeriesPoint> querySeries(
    String targetId,
    String key, {
    List<(String, String)> labels = const [],
    int windowSecs = 0,
  }) => List.of(series[(targetId, key)] ?? const []);

  @override
  int revision(String targetId) => revs[targetId] ?? 0;

  @override
  void removeTarget(String targetId) {}
}
