/// The states the detail page has to be legible in besides "a machine that is
/// answering": before the first sample, after the answers stopped, and when
/// there is nothing to show at all.
///
/// Each of them used to be the same placeholder. What matters here is that the
/// page says which one it is in — a page waiting for its first answer must not
/// read like one whose server is gone — and that a figure nobody should act on
/// says when it was taken.
library;

import 'dart:async';
import 'dart:convert';

import 'package:fl_chart/fl_chart.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/core/plugin/plugin_service.dart';
import 'package:server_box/core/route.dart';
import 'package:server_box/data/model/app/scripts/cmd_types.dart';
import 'package:server_box/data/model/server/server.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/status/disk.dart';
import 'package:server_box/data/model/server/status/memory.dart';
import 'package:server_box/data/model/server/status/status_history.dart';
import 'package:server_box/data/provider/plugin/plugins.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/res/status.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/src/rust/api/plugin.dart' as ffi;
import 'package:server_box/view/page/server/detail/detail_parts.dart';
import 'package:server_box/view/page/server/detail/focus_parts.dart';
import 'package:server_box/view/page/server/detail/info_card.dart';
import 'package:server_box/view/page/server/detail/view.dart';
import 'package:server_box/view/page/server/widget/server_func_btns.dart';

import '../helpers/l10n.dart';
import '../helpers/route_fixture.dart';
import '../helpers/test_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const sid = 'srv-states';
  late Spi spi;

  setUp(() async {
    await openTestDb();
    Stores.setting.serverStatusUpdateInterval.put(0);
    spi = seedSshServer(
      id: sid,
      name: 'web',
      host: 'h',
      user: 'u',
      autoConnect: false,
    );
  });

  tearDown(closeTestDb);

  Future<ServerNotifier> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          localizationsDelegates: const [
            ...app_locale.appLocalizationsDelegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          builder: ResponsivePoints.builder,
          home: Builder(
            builder: (context) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              return ServerDetailPage(args: SpiRequiredArgs(spi));
            },
          ),
        ),
      ),
    );
    addTearDown(() => tester.pumpWidget(const SizedBox.shrink()));

    return ProviderScope.containerOf(
      tester.element(find.byType(ServerDetailPage)),
    ).read(serverProvider(sid).notifier);
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// The page is a widget, not a route: choosing another server in a pane
  /// hands the same state a different one, and everything on it that belongs
  /// to a particular machine has to go with it.
  testWidgets('another server is another page, not this one with new numbers', (
    tester,
  ) async {
    const other = 'srv-states-2';
    final otherSpi = seedSshServer(
      id: other,
      name: 'db',
      host: 'h2',
      user: 'u',
      autoConnect: false,
    );

    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final shown = ValueNotifier<Spi>(spi);
    addTearDown(shown.dispose);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          localizationsDelegates: const [
            ...app_locale.appLocalizationsDelegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          builder: ResponsivePoints.builder,
          home: Builder(
            builder: (context) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              return ValueListenableBuilder(
                valueListenable: shown,
                builder: (_, spi, _) =>
                    ServerDetailPage(args: SpiRequiredArgs(spi)),
              );
            },
          ),
        ),
      ),
    );
    addTearDown(() => tester.pumpWidget(const SizedBox.shrink()));

    final container = ProviderScope.containerOf(
      tester.element(find.byType(ServerDetailPage)),
    );

    final first = InitStatus.status;
    first.more[StatusCmdType.host] = 'first-host';
    container.read(serverProvider(sid).notifier).updateStatus(first);
    await settle(tester);
    expect(find.text('first-host'), findsOneWidget);

    // The same state, a different machine.
    final state = tester.state(find.byType(ServerDetailPage));
    shown.value = otherSpi;
    await settle(tester);

    expect(
      tester.state(find.byType(ServerDetailPage)),
      same(state),
      reason: 'the page was rebuilt rather than reused; this proves nothing',
    );
    expect(tester.takeException(), isNull);
    expect(
      find.text('first-host'),
      findsNothing,
      reason: "the previous machine's readings stayed on the new one's page",
    );
  });

  testWidgets('connecting draws the rows it is waiting for', (tester) async {
    final notifier = await pump(tester);
    notifier.updateConnection(ServerConn.connecting);
    await settle(tester);

    expect(tester.takeException(), isNull);
    // The six every machine has, with no values yet — not a spinner in place
    // of the page.
    expect(find.text('CPU'), findsWidgets);
    expect(find.text(libL10n.memory), findsWidgets);
    expect(find.text('Swap'), findsWidgets);
    expect(find.text(app_locale.l10n.netSpeed), findsWidgets);
    expect(find.text(libL10n.traffic), findsWidgets);
    expect(find.text(app_locale.l10n.waitingFirstSample), findsOneWidget);
    // And a progress line saying the first answer is on its way.
    expect(find.byType(LinearProgressIndicator), findsWidgets);
  });

  testWidgets('a disconnected server says so and keeps its row of tools', (
    tester,
  ) async {
    await pump(tester);
    await settle(tester);

    expect(tester.takeException(), isNull);
    // Nothing was tried, so it offers to connect rather than to try again.
    expect(find.text(app_locale.l10n.workspaceAsleep), findsOneWidget);
    expect(find.text(app_locale.l10n.connect), findsOneWidget);
    expect(find.text(libL10n.retry), findsNothing);
    // The entries stay where they are, all of them unusable: what cannot be
    // done through a connection that is not there is all of it.
    final bar = tester.widget<ServerFuncBtns>(find.byType(ServerFuncBtns));
    expect(bar.btns, isNotEmpty);
    expect(bar.btns.every((e) => !e.available), isTrue);
  });

  /// One reading failing is not the page failing. The row that has no number
  /// says why it has none, in the machine's own words, and the nine that
  /// worked are untouched.
  testWidgets('a section that failed to parse says so in its own row', (
    tester,
  ) async {
    final notifier = await pump(tester);

    final status = InitStatus.status;
    status.more[StatusCmdType.host] = 'test-host';
    status.mem = const Memory(total: 134217728, free: 8388608, avail: 16777216);
    status.disk = [
      Disk(
        path: '/dev/sda1',
        mount: '/',
        usedPercent: 50,
        used: BigInt.from(50 << 20),
        size: BigInt.from(100 << 20),
        avail: BigInt.from(50 << 20),
      ),
    ];
    status.diskUsage = DiskUsage(
      used: BigInt.from(50 << 20),
      size: BigInt.from(100 << 20),
    );
    status.sectionErrs['mem'] = 'sensors: command not found';
    notifier.updateStatus(status);
    await settle(tester);

    expect(tester.takeException(), isNull);
    expect(find.text(app_locale.l10n.unavailable), findsOneWidget);
    expect(find.text('sensors: command not found'), findsOneWidget);
    // The CPU row still has its reading.
    expect(find.text('CPU'), findsWidgets);
    expect(find.textContaining('%'), findsWidgets);
  });

  testWidgets('and drawn in full, says it where the chart would be', (
    tester,
  ) async {
    // It was the machine's words in grey monospace, centred in a box the
    // height of the chart they replaced — 216 points with one line in the
    // middle, which reads as a chart that has not loaded rather than as
    // something having gone wrong. That it failed, what was said, what to do
    // and the way to all of it, from the left and as tall as they are.
    final notifier = await pump(tester);

    Rect focus() => tester.getRect(
      find
          .ancestor(
            of: find.byType(DetailMetricPills),
            matching: find.byType(CardX),
          )
          .first,
    );

    final working = InitStatus.status;
    working.more[StatusCmdType.host] = 'test-host';
    working.mem = const Memory(total: 134217728, free: 8388608, avail: 16777216);
    notifier.updateStatus(working);
    await settle(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(DetailMetricPills),
        matching: find.text(libL10n.memory),
      ),
    );
    await settle(tester);
    final whole = focus().height;

    Future<void> fail(String said) async {
      final failed = InitStatus.status;
      failed.more[StatusCmdType.host] = 'test-host';
      failed.sectionErrs['mem'] = said;
      notifier.updateStatus(failed);
      await settle(tester);
      await settle(tester);
    }

    // What a missing command says is one line, and the card is shorter for it
    // than it is round a chart.
    await fail('cat: /proc/meminfo: Permission denied');
    expect(focus().height, lessThan(whole));

    const said = 'Traceback (most recent call last):\n'
        '  File "status.py", line 12, in mem\n'
        '  File "status.py", line 40, in read\n'
        '  File "status.py", line 44, in open\n'
        'PermissionError: /proc/meminfo';
    await fail(said);

    expect(tester.takeException(), isNull);
    final title = find.text(libL10n.fail);
    expect(title, findsOneWidget);
    expect(
      tester.widget<Text>(title).style?.color,
      Theme.of(tester.element(title)).colorScheme.error,
    );
    // From the left, under the number — not centred in a chart's worth.
    expect(
      tester.getRect(title).left,
      lessThan(tester.getRect(find.byType(ServerDetailPage)).width / 3),
    );
    expect(find.text(app_locale.l10n.metricUnavailableTip), findsOneWidget);
    // Cut to a few lines on the focus error block, whatever it ran to.
    expect(
      tester
          .widget<Text>(
            find.descendant(
              of: find.byType(ServerDetailReadingFailed),
              matching: find.text(said),
            ),
          )
          .maxLines,
      4,
    );

    // All of what was said is a press away, where it can be copied: the card
    // cuts it to a few lines, and the last of a traceback is the useful one.
    await tester.tap(find.text(app_locale.l10n.viewError));
    await settle(tester);
    expect(find.byType(SelectableText), findsOneWidget);
    expect(
      tester.widget<SelectableText>(find.byType(SelectableText)).data,
      said,
    );
    await tester.tap(find.text(libL10n.close));
    await settle(tester);
    expect(find.byType(SelectableText), findsNothing);
    // The page under the dialog is still the page.
    expect(find.byType(ServerDetailPage), findsOneWidget);
  });

  /// A row that vanishes says this machine has no memory. The five every
  /// machine has stay where they are and say what happened to the reading.
  testWidgets('a failed section keeps its row even with no reading', (
    tester,
  ) async {
    final notifier = await pump(tester);

    final status = InitStatus.status;
    status.more[StatusCmdType.host] = 'test-host';
    status.sectionErrs['mem'] = 'cat: /proc/meminfo: Permission denied';
    notifier.updateStatus(status);
    await settle(tester);

    expect(tester.takeException(), isNull);
    expect(find.text(libL10n.memory), findsWidgets);
    expect(find.text(app_locale.l10n.unavailable), findsWidgets);
    expect(find.text('cat: /proc/meminfo: Permission denied'), findsWidgets);
  });

  testWidgets('readings nobody should act on say when they were taken', (
    tester,
  ) async {
    final notifier = await pump(tester);

    final status = InitStatus.status;
    status.more[StatusCmdType.host] = 'test-host';
    status.mem = const Memory(total: 134217728, free: 8388608, avail: 16777216);
    // Two samples, both from long enough ago that nothing on this page is
    // current — what a backgrounded app comes back to.
    final old = DateTime.now().subtract(const Duration(minutes: 9));
    for (var i = 0; i < 2; i++) {
      status.history.add(StatusHistorySample(
        timeMs: old.add(Duration(seconds: i)).millisecondsSinceEpoch,
        cpu: 2 + i.toDouble(),
        mem: 30 + i.toDouble(),
      ));
    }
    notifier.updateStatus(status);
    await settle(tester);

    expect(tester.takeException(), isNull);
    // Said at the top of the page, once, with the way to ask again.
    final said = find.textContaining(
      startOf(app_locale.l10n.staleSinceFmt(l10nHole, l10nHole)),
    );
    expect(said, findsOneWidget);
    expect(find.text(libL10n.refresh), findsOneWidget);
    // In a card about as tall as the way to ask again, which is the tallest
    // thing in it. That was a `TextButton`, held to 48 on a phone, with 9
    // more over and under it: 66 points of card round one line of text.
    final card = tester.getRect(
      find.ancestor(of: said, matching: find.byType(CardX)).first,
    );
    final line = tester.getRect(said);
    // Its own margin included, which is 4 on each side.
    expect(card.height, lessThan(56));
    // And the sentence is in the middle of it, not over a gap.
    expect(
      line.center.dy,
      moreOrLessEquals(card.center.dy, epsilon: 1),
    );
    // And in the rows, where the note is the timestamp rather than what the
    // figure is of.
    final at = startOf(app_locale.l10n.atTimeFmt(l10nHole)).pattern;
    expect(find.textContaining(RegExp('$at\\d')), findsWidgets);
    // The chart stops where the samples do, and says so.
    final band = find.text(app_locale.l10n.noData);
    expect(band, findsOneWidget);

    // And the band is where the gap is. The samples span a couple of seconds
    // nine minutes ago, so the window is nine minutes of which all but the
    // first moments are empty: a band drawn from the samples' own extent, or
    // across the whole plot, lands somewhere else entirely.
    final chart = find.byType(LineChart);
    final plot = tester.getRect(chart.first);
    // The band itself, not its label: the label is centred in it and says
    // nothing about where it starts.
    final rect = tester.getRect(
      find.ancestor(of: band, matching: find.byType(DecoratedBox)).first,
    );
    expect(
      rect.left,
      lessThan(plot.left + plot.width * 0.25),
      reason: 'the band should start where the samples stop, near the left',
    );
    expect(
      rect.right,
      closeTo(plot.right, plot.width * 0.2),
      reason: 'the band should run to the end of the window',
    );
  });

  testWidgets(
    'blends slot plugins into native host cards, falls back when host is absent, and honors placement overrides',
    (tester) async {
      ffi.PluginInfo mkCardPlugin(String id, String title, String cardSlot) =>
          ffi.PluginInfo(
            id: id,
            version: '1.0.0',
            title: title,
            description: '',
            glyph: 'layers',
            tone: 'ok',
            cardSlot: cardSlot,
            permissions: const [],
            approvedPermissions: const [],
            pendingPermissions: const [],
            os: const [],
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
            sourcePath: '/tmp/$id.fsba',
          );

      final svc = PluginService(ffiAdapter: _StaticCardFfiAdapter());
      addTearDown(svc.dispose);

      final sysPlugin = mkCardPlugin('serverbox.services', 'Services', 'system');
      final netPlugin = mkCardPlugin('serverbox.firewall', 'Firewall', 'network');

      tester.view.physicalSize = const Size(1200, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            pluginServiceProvider.overrideWithValue(svc),
            pluginsProvider.overrideWith(
              () => _StaticPluginsNotifier([sysPlugin, netPlugin]),
            ),
          ],
          child: MaterialApp(
            localizationsDelegates: const [
              ...app_locale.appLocalizationsDelegates,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            builder: ResponsivePoints.builder,
            home: Builder(
              builder: (context) {
                app_locale.l10n = AppLocalizations.of(context)!;
                context.setLibL10n();
                return ServerDetailPage(args: SpiRequiredArgs(spi));
              },
            ),
          ),
        ),
      );
      addTearDown(() => tester.pumpWidget(const SizedBox.shrink()));

      final container = ProviderScope.containerOf(
        tester.element(find.byType(ServerDetailPage)),
      );
      final status = InitStatus.status
        ..mem = const Memory(total: 16 * 1024 * 1024, free: 8 * 1024 * 1024, avail: 8 * 1024 * 1024)
        ..more[StatusCmdType.uptime] = '2 days';
      container
          .read(serverProvider(sid).notifier)
          .updateStatus(status, latency: (ms: 12, transport: ServerTransport.ssh));
      await settle(tester);

      // `serverbox.services` declares `system` -> embedded inline inside ServerDetailInfoCard.
      expect(
        find.descendant(
          of: find.byType(ServerDetailInfoCard),
          matching: find.byKey(const ValueKey('plugin_inline_serverbox.services')),
        ),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('plugin_card_serverbox.services')), findsNothing);

      // `serverbox.firewall` declares `network`, but no network interfaces exist on this
      // snapshot -> falls back to a standalone PluginServerCard.
      expect(find.byKey(const ValueKey('plugin_card_serverbox.firewall')), findsOneWidget);

      // Override `serverbox.services` to standalone card.
      container
          .read(pluginCardPlacementsProvider.notifier)
          .setPlacement('serverbox.services', PluginCardPlacement.card);
      await settle(tester);
      expect(find.byKey(const ValueKey('plugin_inline_serverbox.services')), findsNothing);
      expect(find.byKey(const ValueKey('plugin_card_serverbox.services')), findsOneWidget);

      // Override `serverbox.services` to hidden.
      container
          .read(pluginCardPlacementsProvider.notifier)
          .setPlacement('serverbox.services', PluginCardPlacement.hidden);
      await settle(tester);
      expect(find.byKey(const ValueKey('plugin_inline_serverbox.services')), findsNothing);
      expect(find.byKey(const ValueKey('plugin_card_serverbox.services')), findsNothing);
    },
  );
}

final class _StaticPluginsNotifier extends PluginsNotifier {
  final List<ffi.PluginInfo> _plugins;
  _StaticPluginsNotifier(this._plugins);

  @override
  Future<PluginsState> build() async => PluginsState(plugins: _plugins);
}

final class _StaticCardFfiAdapter implements PluginFfiAdapter {
  @override
  Future<String> invoke(
    ffi.PluginInvokeRequest req,
    FutureOr<ffi.PluginHostReply> Function(ffi.PluginHostCall) hostCall,
  ) async => jsonEncode({
    'type': 'badge',
    'text': '12 active',
    'tone': 'success',
  });

  @override
  Future<String> invokeCancellable(
    ffi.PluginInvokeRequest req,
    PluginCancelHandle cancel,
    FutureOr<ffi.PluginHostReply> Function(ffi.PluginHostCall) hostCall,
  ) => invoke(req, hostCall);

  @override
  PluginCancelHandle createCancelHandle() => _NoopCancel();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _NoopCancel implements PluginCancelHandle {
  final _c = Completer<void>();
  @override
  bool isCancelled = false;
  @override
  Future<void> get onCancel => _c.future;
  @override
  void cancel() {
    isCancelled = true;
    if (!_c.isCompleted) _c.complete();
  }
  @override
  void dispose() => cancel();
}
