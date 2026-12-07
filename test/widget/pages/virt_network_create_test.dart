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
import 'package:server_box/view/page/virt/network_create.dart';

import '../../helpers/rust_lib_helper.dart';
import '../../helpers/test_db.dart';

const _serverId = 'srv-net-create';

class _FakeNetCreateHost extends VirtHostNotifier {
  _FakeNetCreateHost({
    required this.hostKind,
    required this.caps,
    this.nodes = const [],
  });

  final VirtHostKind hostKind;
  final VirtCapabilities caps;
  final List<VirtNode> nodes;
  final managed = <VirtResourceChange>[];

  @override
  VirtHostState build(String serverId) => VirtHostState(
    serverId: serverId,
    kind: hostKind,
    data: VirtSnapshot(
      host: VirtHost(serverId: _serverId, kind: hostKind, nodes: nodes),
      guests: const [],
      capabilities: caps,
    ),
  );

  @override
  Future<void> manage(VirtResourceChange change) async {
    managed.add(change);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(initRustLibForTest);
  setUp(openTestDb);
  tearDown(closeTestDb);

  Future<void> pumpCreate(
    WidgetTester tester, {
    required _FakeNetCreateHost host,
    List<VirtNetwork> nets = const [],
    List<VirtNetworkChanges> pending = const [],
    VoidCallback? onCancel,
    ValueChanged<String>? onCreated,
  }) async {
    tester.view.physicalSize = const Size(1100, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          virtHostProvider(_serverId).overrideWith(() => host),
          virtNetworksProvider(_serverId).overrideWith((ref) async => nets),
          virtNetworkChangesProvider(_serverId).overrideWith((ref) async => pending),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: app_locale.appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              return VirtNetworkCreateView(
                serverId: _serverId,
                onCancel: onCancel ?? () {},
                onCreated: onCreated ?? (_) {},
              );
            },
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  testWidgets('libvirt prefills next free subnet and DHCP range, submits NAT network', (
    tester,
  ) async {
    String? createdId;
    final host = _FakeNetCreateHost(
      hostKind: VirtHostKind.libvirt,
      caps: const VirtCapabilities(
        networkModes: ['nat', 'route', 'isolated', 'bridge'],
      ),
    );
    await pumpCreate(
      tester,
      host: host,
      nets: const [
        VirtNetwork(
          id: 'default',
          name: 'default',
          mode: 'nat',
          cidrs: ['192.168.150.1/24'],
        ),
      ],
      onCreated: (id) => createdId = id,
    );

    // 192.168.150.1/24 is taken, so prefill picks 192.168.151.1/24
    final cidrField = tester.widget<Input>(find.byKey(const ValueKey('net:new:cidr')));
    expect(cidrField.controller?.text, '192.168.151.1/24');
    final startField = tester.widget<Input>(
      find.byKey(const ValueKey('net:new:dhcp:start')),
    );
    final endField = tester.widget<Input>(
      find.byKey(const ValueKey('net:new:dhcp:end')),
    );
    expect(startField.controller?.text, '192.168.151.100');
    expect(endField.controller?.text, '192.168.151.200');

    // Enter valid name and create
    await tester.enterText(find.byKey(const ValueKey('net:new:name')), 'lab-net');
    await tester.pump();

    await tester.ensureVisible(find.byKey(const ValueKey('net:new:create')));
    await tester.tap(find.byKey(const ValueKey('net:new:create')));
    await tester.pump();

    expect(createdId, 'lab-net');
    expect(host.managed.single, isA<VirtNetworkCreate>());
    final created = host.managed.single as VirtNetworkCreate;
    expect(created.name, 'lab-net');
    expect(created.mode, 'nat');
    expect(created.cidr, '192.168.151.1/24');
    expect(created.dhcpStart, '192.168.151.100');
  });

  testWidgets('libvirt bridge mode hides CIDR/DHCP and shows host bridge field', (
    tester,
  ) async {
    var cancelled = false;
    final host = _FakeNetCreateHost(
      hostKind: VirtHostKind.libvirt,
      caps: const VirtCapabilities(
        networkModes: ['nat', 'bridge'],
      ),
    );
    await pumpCreate(
      tester,
      host: host,
      onCancel: () => cancelled = true,
    );

    await tester.tap(find.byKey(const ValueKey('net:new:mode:bridge')));
    await tester.pump();

    expect(find.byKey(const ValueKey('net:new:bridge')), findsOneWidget);
    expect(find.byKey(const ValueKey('net:new:cidr')), findsNothing);
    expect(find.byKey(const ValueKey('hw:toggle:net:new:dhcp')), findsNothing);

    await tester.tap(find.text(libL10n.cancel).first);
    await tester.pump();
    expect(cancelled, isTrue);
  });

  testWidgets('PVE prefills next vmbrN, supports node selector and VLAN toggle', (
    tester,
  ) async {
    String? createdId;
    final host = _FakeNetCreateHost(
      hostKind: VirtHostKind.pve,
      caps: const VirtCapabilities(
        networkApply: true,
        networkModes: ['bridge'],
      ),
      nodes: const [
        VirtNode(name: 'pve1', online: true),
        VirtNode(name: 'pve2', online: true),
      ],
    );
    await pumpCreate(
      tester,
      host: host,
      nets: const [
        VirtNetwork(id: 'pve1/vmbr1', name: 'vmbr1', node: 'pve1', mode: 'bridge'),
      ],
      onCreated: (id) => createdId = id,
    );

    final nameField = tester.widget<Input>(find.byKey(const ValueKey('net:new:name')));
    expect(nameField.controller?.text, 'vmbr2');
    expect(find.text(app_locale.l10n.virtNetPveApplyNote), findsOneWidget);

    // Switch node to pve2 and enable VLAN-aware
    await tester.tap(find.text('pve2'));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('hw:toggle:net:new:vlan')));
    await tester.pump();

    await tester.ensureVisible(find.byKey(const ValueKey('net:new:create')));
    await tester.tap(find.byKey(const ValueKey('net:new:create')));
    await tester.pump();

    expect(createdId, 'pve2/vmbr2');
    final created = host.managed.single as VirtNetworkCreate;
    expect(created.node, 'pve2');
    expect(created.vlanAware, isTrue);
  });
}
