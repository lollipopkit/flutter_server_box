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
import 'package:server_box/view/page/virt/edit_pane.dart';
import 'package:server_box/view/page/virt/network_edit.dart';

import '../../helpers/rust_lib_helper.dart';
import '../../helpers/test_db.dart';

const _serverId = 'srv-net-edit';

class _FakeNetEditHost extends VirtHostNotifier {
  _FakeNetEditHost({required this.hostKind, List<VirtResourceChange>? managed})
    : managed = managed ?? <VirtResourceChange>[];

  final VirtHostKind hostKind;
  final List<VirtResourceChange> managed;

  @override
  VirtHostState build(String serverId) => VirtHostState(
    serverId: serverId,
    kind: hostKind,
    data: VirtSnapshot(
      host: VirtHost(serverId: _serverId, kind: hostKind),
      guests: const [],
      capabilities: const VirtCapabilities(networkStart: true),
    ),
  );

  @override
  Future<void> manage(VirtResourceChange change) async {
    managed.add(change);
  }
}

class _NetEditHarness extends ConsumerStatefulWidget {
  const _NetEditHarness({
    required this.net,
    required this.all,
    required this.caps,
    required this.onManage,
    this.pve = false,
  });

  final VirtNetwork net;
  final List<VirtNetwork> all;
  final VirtCapabilities caps;
  final Future<bool> Function(VirtResourceChange change) onManage;
  final bool pve;

  @override
  ConsumerState<_NetEditHarness> createState() => _NetEditHarnessState();
}

class _NetEditHarnessState extends ConsumerState<_NetEditHarness>
    with VirtPaneRows<_NetEditHarness>, VirtNetworkEditMixin<_NetEditHarness> {
  @override
  String get netServerId => _serverId;

  @override
  Future<bool> manageNet(VirtResourceChange change) => widget.onManage(change);

  @override
  void dispose() {
    disposeNetDraft();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    syncNetDraft(widget.net);
    return buildPaneGroups([
      VirtPaneGroup(
        key: 'cfg',
        title: 'Config',
        right: '',
        warn: false,
        indexNote: widget.net.mode,
        rows: widget.pve
            ? pveEditRows(widget.net, widget.all, netSaving)
            : libvirtEditRows(widget.net, widget.all, widget.caps, netSaving),
      ),
    ], onRefresh: () async {});
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(initRustLibForTest);
  setUp(openTestDb);
  tearDown(closeTestDb);

  Future<void> pumpEdit(
    WidgetTester tester, {
    required _FakeNetEditHost host,
    required VirtNetwork net,
    List<VirtNetwork>? all,
    VirtCapabilities caps = const VirtCapabilities(networkStart: true),
    Future<bool> Function(VirtResourceChange)? onManage,
    bool pve = false,
  }) async {
    tester.view.physicalSize = const Size(1100, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          virtHostProvider(_serverId).overrideWith(
            () => _FakeNetEditHost(
              hostKind: host.hostKind,
              managed: host.managed,
            ),
          ),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: app_locale.appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              return Scaffold(
                body: _NetEditHarness(
                  net: net,
                  all: all ?? [net],
                  caps: caps,
                  onManage: onManage ?? (_) async => true,
                  pve: pve,
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  testWidgets('libvirt edit shows restart callout on CIDR change, reverts, and saves', (
    tester,
  ) async {
    final autostartChanges = <VirtResourceChange>[];
    const net = VirtNetwork(
      id: 'default',
      name: 'default',
      mode: 'nat',
      bridge: 'virbr0',
      cidrs: ['192.168.122.1/24'],
      dhcpRanges: ['192.168.122.2-192.168.122.254'],
      active: true,
      autostart: true,
      xml: '<network/>',
    );
    final host = _FakeNetEditHost(hostKind: VirtHostKind.libvirt);
    await pumpEdit(
      tester,
      host: host,
      net: net,
      onManage: (c) async {
        autostartChanges.add(c);
        return true;
      },
    );

    // Clean state: no save/revert buttons
    expect(find.byKey(const ValueKey('net:edit:save')), findsNothing);
    expect(find.byKey(const ValueKey('net:edit:revert')), findsNothing);

    // Toggle autostart dispatches VirtNetworkSetAutostart immediately
    await tester.tap(find.byKey(const ValueKey('hw:toggle:net:autostart')));
    await tester.pump();
    expect(autostartChanges.single, isA<VirtNetworkSetAutostart>());
    expect((autostartChanges.single as VirtNetworkSetAutostart).on, isFalse);

    // Edit CIDR then Revert restores original CIDR and hides Save/Revert
    await tester.enterText(
      find.byKey(const ValueKey('net:edit:cidr')),
      '192.168.140.1/24',
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('net:edit:save')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('net:edit:revert')));
    await tester.tap(find.byKey(const ValueKey('net:edit:revert')));
    await tester.pump();
    expect(find.byKey(const ValueKey('net:edit:save')), findsNothing);

    // Edit CIDR + DHCP range, toggle restart off, and save -> restart: false
    await tester.enterText(
      find.byKey(const ValueKey('net:edit:cidr')),
      '192.168.130.1/24',
    );
    await tester.enterText(
      find.byKey(const ValueKey('net:edit:dhcp:start')),
      '192.168.130.10',
    );
    await tester.enterText(
      find.byKey(const ValueKey('net:edit:dhcp:end')),
      '192.168.130.200',
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('net:edit:save')), findsOneWidget);
    expect(find.byKey(const ValueKey('hw:toggle:net:edit:restart')), findsOneWidget);

    await tester.ensureVisible(find.byKey(const ValueKey('hw:toggle:net:edit:restart')));
    await tester.tap(find.byKey(const ValueKey('hw:toggle:net:edit:restart')));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const ValueKey('net:edit:save')));
    await tester.tap(find.byKey(const ValueKey('net:edit:save')));
    await tester.pumpAndSettle();
    expect(host.managed.last, isA<VirtNetworkEdit>());
    final cidrEdit = host.managed.last as VirtNetworkEdit;
    expect(cidrEdit.address, '192.168.130.1');
    expect(cidrEdit.prefix, 24);
    expect(cidrEdit.restart, isFalse);

    // Add a static host entry (does not require restart)
    await tester.ensureVisible(find.byKey(const ValueKey('net:edit:host:add')));
    await tester.tap(find.byKey(const ValueKey('net:edit:host:add')));
    await tester.pump();
    await tester.enterText(
      find.byKey(const ValueKey('net:edit:host:0:mac')),
      '52:54:00:00:00:10',
    );
    await tester.enterText(
      find.byKey(const ValueKey('net:edit:host:0:ip')),
      '192.168.122.50',
    );
    await tester.enterText(
      find.byKey(const ValueKey('net:edit:host:0:name')),
      'db01',
    );
    await tester.pump();

    // Host-only edit does not show restart toggle
    expect(find.byKey(const ValueKey('hw:toggle:net:edit:restart')), findsNothing);

    // Save dispatches VirtNetworkEdit via virtManageFor
    await tester.ensureVisible(find.byKey(const ValueKey('net:edit:save')));
    await tester.tap(find.byKey(const ValueKey('net:edit:save')));
    await tester.pumpAndSettle();
    expect(host.managed.length, 2);
    expect(host.managed.last, isA<VirtNetworkEdit>());
    final edit = host.managed.last as VirtNetworkEdit;
    expect(edit.hosts.length, 1);
    expect(edit.hosts.single.name, 'db01');
  });

  testWidgets('PVE edit displays IPv6, gateway, comment and saves bridge changes', (
    tester,
  ) async {
    const net = VirtNetwork(
      id: 'pve1/vmbr0',
      name: 'vmbr0',
      node: 'pve1',
      mode: 'bridge',
      ports: ['eno1'],
      cidrs: ['10.0.0.1/24', 'fd00::1/64'],
      gateway: '10.0.0.254',
      vlanAware: false,
      autostart: true,
      comment: 'LAN bridge',
    );
    final host = _FakeNetEditHost(hostKind: VirtHostKind.pve);
    await pumpEdit(tester, host: host, net: net, pve: true);

    expect(find.text('fd00::1/64'), findsOneWidget);
    expect(find.text('10.0.0.254'), findsOneWidget);
    expect(find.text('LAN bridge'), findsOneWidget);
    expect(find.text(app_locale.l10n.virtNetPveApplyNote), findsOneWidget);

    // Toggle VLAN-aware and save
    await tester.tap(find.byKey(const ValueKey('hw:toggle:net:edit:vlan')));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const ValueKey('net:edit:save')));
    await tester.tap(find.byKey(const ValueKey('net:edit:save')));
    await tester.pump();

    expect(host.managed.single, isA<VirtNetworkEditBridge>());
    final edit = host.managed.single as VirtNetworkEditBridge;
    expect(edit.vlanAware, isTrue);
    expect(edit.ports, isNull);
    expect(edit.cidr, isNull);
    expect(edit.autostart, isNull);
  });
}
