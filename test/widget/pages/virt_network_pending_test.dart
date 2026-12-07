import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/virt/virt.dart';
import 'package:server_box/data/model/virt/virt_manage.dart';
import 'package:server_box/data/model/virt/virt_resources.dart';
import 'package:server_box/data/provider/virt/virt.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/virt/network_pending.dart';

import '../../helpers/test_db.dart';

const _serverId = 'srv-net-pending';

class _FakePendingHost extends VirtHostNotifier {
  _FakePendingHost({this.resourceOps = const {}});

  final Set<String> resourceOps;
  final managed = <VirtResourceChange>[];

  @override
  VirtHostState build(String serverId) => VirtHostState(
    serverId: serverId,
    kind: VirtHostKind.pve,
    resourceOps: resourceOps,
    data: const VirtSnapshot(
      host: VirtHost(serverId: _serverId, kind: VirtHostKind.pve),
      guests: [],
      capabilities: VirtCapabilities(networkApply: true),
    ),
  );

  @override
  Future<void> manage(VirtResourceChange change) async {
    managed.add(change);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(openTestDb);
  tearDown(closeTestDb);

  Future<BuildContext> pumpApp(
    WidgetTester tester, {
    required Widget child,
    List<dynamic> overrides = const [],
  }) async {
    late BuildContext ctx;
    await tester.pumpWidget(
      ProviderScope(
        overrides: overrides.cast(),
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: app_locale.appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              ctx = context;
              return Scaffold(body: child);
            },
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    return ctx;
  }

  group('virtNetworkConfigText', () {
    test('returns raw XML for libvirt network when present', () {
      const net = VirtNetwork(
        id: 'default',
        name: 'default',
        mode: 'nat',
        xml: '<network><name>default</name></network>',
      );
      expect(virtNetworkConfigText(net), '<network><name>default</name></network>');
    });

    test('returns null for non-PVE network without XML', () {
      const net = VirtNetwork(id: 'default', name: 'default', mode: 'nat');
      expect(virtNetworkConfigText(net), isNull);
    });

    test('formats PVE /etc/network/interfaces stanza with IPv4, IPv6, gateway, ports, VLAN', () {
      const net = VirtNetwork(
        id: 'pve1/vmbr0',
        name: 'vmbr0',
        node: 'pve1',
        mode: 'bridge',
        cidrs: ['10.0.0.1/24', 'fd00::1/64'],
        gateway: '10.0.0.254',
        ports: ['eno1', 'eno2'],
        vlanAware: true,
      );
      final text = virtNetworkConfigText(net)!;
      expect(text, contains('auto vmbr0'));
      expect(text, contains('iface vmbr0 inet static'));
      expect(text, contains(' address 10.0.0.1/24'));
      expect(text, contains(' gateway 10.0.0.254'));
      expect(text, contains(' bridge-ports eno1 eno2'));
      expect(text, contains(' bridge-vlan-aware yes'));
      expect(text, contains('iface vmbr0 inet6 static'));
      expect(text, contains(' address fd00::1/64'));
    });

    test('formats PVE manual bridge with no ports', () {
      const net = VirtNetwork(
        id: 'pve1/vmbr1',
        name: 'vmbr1',
        node: 'pve1',
        mode: 'bridge',
      );
      final text = virtNetworkConfigText(net)!;
      expect(text, contains('iface vmbr1 inet manual'));
      expect(text, contains(' bridge-ports none'));
      expect(text, isNot(contains('bridge-vlan-aware')));
    });
  });

  testWidgets('VirtNetworkPendingCard filters by node, shows diff, and applies/reverts', (
    tester,
  ) async {
    final host = _FakePendingHost();
    const pending = [
      VirtNetworkChanges(node: 'pve1', diff: '+auto vmbr2\n+iface vmbr2 inet manual\n'),
      VirtNetworkChanges(node: 'pve2', diff: '+auto vmbr3\n'),
    ];

    // Filtered to pve1 only
    await pumpApp(
      tester,
      overrides: [
        virtHostProvider(_serverId).overrideWith(() => host),
        virtNetworkChangesProvider(_serverId).overrideWith((ref) async => pending),
      ],
      child: const VirtNetworkPendingCard(serverId: _serverId, node: 'pve1'),
    );

    expect(find.text(app_locale.l10n.virtNetPendingTitle('pve1')), findsOneWidget);
    expect(find.text(app_locale.l10n.virtNetPendingTitle('pve2')), findsNothing);

    // Show diff sheet
    await tester.tap(find.text(app_locale.l10n.virtNetPendingShow));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('+auto vmbr2\n+iface vmbr2 inet manual'), findsOneWidget);
    await tester.tap(find.text(libL10n.ok));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    // Apply with confirmation
    await tester.tap(find.byKey(const ValueKey('net:pending:pve1:apply')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.tap(find.text(libL10n.ok));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(host.managed.last, isA<VirtNetworkApply>());
    expect((host.managed.last as VirtNetworkApply).node, 'pve1');

    // Revert with confirmation
    await tester.tap(find.byKey(const ValueKey('net:pending:pve1:revert')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.tap(find.text(libL10n.ok));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(host.managed.last, isA<VirtNetworkRevert>());
    expect((host.managed.last as VirtNetworkRevert).node, 'pve1');
  });

  testWidgets('VirtNetworkPendingCard disables buttons when node scope is busy', (
    tester,
  ) async {
    final host = _FakePendingHost(
      resourceOps: {VirtResourceChange.netNodeScope('pve1')},
    );
    await pumpApp(
      tester,
      overrides: [
        virtHostProvider(_serverId).overrideWith(() => host),
        virtNetworkChangesProvider(_serverId).overrideWith(
          (ref) async => const [VirtNetworkChanges(node: 'pve1', diff: '+x')],
        ),
      ],
      child: const VirtNetworkPendingCard(serverId: _serverId),
    );

    await tester.tap(find.byKey(const ValueKey('net:pending:pve1:apply')));
    await tester.pump();
    expect(find.text(app_locale.l10n.virtNetApplyAsk('pve1')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('net:pending:pve1:revert')));
    await tester.pump();
    expect(find.text(app_locale.l10n.virtNetRevertAsk('pve1')), findsNothing);
    expect(host.managed, isEmpty);
  });

  testWidgets('network confirmation and pick sheets return expected results', (
    tester,
  ) async {
    final ctx = await pumpApp(tester, child: const SizedBox.shrink());
    const netA = VirtNetwork(
      id: 'default',
      name: 'default',
      mode: 'nat',
      users: [VirtGuestRef(guestId: 'g1')],
    );
    const netB = VirtNetwork(
      id: 'pve1/vmbr0',
      name: 'vmbr0',
      node: 'pve1',
      mode: 'bridge',
    );

    // Restart sheet confirm
    final restartFuture = showVirtNetRestartSheet(ctx, netA);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text(app_locale.l10n.virtNetRestartAsk('default', 1)), findsOneWidget);
    await tester.tap(find.text(libL10n.ok));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(await restartFuture, isTrue);

    // Stop sheet cancel
    final stopFuture = showVirtNetStopSheet(ctx, netA);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text(app_locale.l10n.virtNetStopAsk('default', 1)), findsOneWidget);
    await tester.tap(find.text(libL10n.cancel));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(await stopFuture, isFalse);

    // Delete sheet (PVE)
    final delFuture = showVirtNetDeleteSheet(
      ctx,
      netB,
      const VirtCapabilities(networkApply: true),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(
      find.text(app_locale.l10n.virtNetDeleteAskPve('vmbr0', 'pve1')),
      findsOneWidget,
    );
    await tester.tap(find.text(libL10n.ok));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(await delFuture, isTrue);

    // Pick sheet
    final pickFuture = showVirtNetPickSheet(ctx, const [netA, netB], 'default');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.tap(find.text('vmbr0'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(await pickFuture, 'pve1/vmbr0');
  });
}
