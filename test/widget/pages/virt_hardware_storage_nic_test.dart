import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/virt/virt.dart';
import 'package:server_box/data/model/virt/virt_hardware.dart';
import 'package:server_box/data/model/virt/virt_resources.dart';
import 'package:server_box/data/provider/virt/virt.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/virt/edit_pane.dart';
import 'package:server_box/view/page/virt/hardware_base.dart';
import 'package:server_box/view/page/virt/hardware_storage_nic.dart';

import '../../helpers/rust_lib_helper.dart';
import '../../helpers/test_db.dart';

const _serverId = 'srv-hw-sn';

const _qemuGuest = VirtGuest(
  id: 'qemu/100',
  name: 'vm-sn',
  kind: VirtGuestKind.qemu,
  state: VirtGuestState.stopped,
  vmid: 100,
  node: 'pve',
);

const _lxcGuest = VirtGuest(
  id: 'lxc/200',
  name: 'ct-sn',
  kind: VirtGuestKind.lxc,
  state: VirtGuestState.running,
  vmid: 200,
  node: 'pve',
);

const _pools = [
  VirtStoragePool(
    id: 'pve/local-lvm',
    name: 'local-lvm',
    type: 'lvmthin',
    node: 'pve',
    active: true,
    available: 100 << 30,
    content: ['images', 'rootdir'],
  ),
];

const _nets = [
  VirtNetwork(
    id: 'pve/vmbr0',
    name: 'vmbr0',
    node: 'pve',
    mode: 'bridge',
    active: true,
  ),
  VirtNetwork(
    id: 'pve/vmbr1',
    name: 'vmbr1',
    node: 'pve',
    mode: 'bridge',
    active: true,
  ),
];

class _FakeStorageNicHost extends VirtHostNotifier {
  _FakeStorageNicHost({required this.hw, required this.guest});

  final VirtHardware hw;
  final VirtGuest guest;
  final changes = <VirtHwChange>[];

  @override
  VirtHostState build(String serverId) => VirtHostState(
    serverId: serverId,
    kind: VirtHostKind.pve,
    data: VirtSnapshot(
      host: const VirtHost(serverId: _serverId, kind: VirtHostKind.pve),
      guests: [guest],
      capabilities: const VirtCapabilities(hardware: true, hardwareRevert: true),
    ),
  );

  @override
  Future<VirtHardware> hardware(String guestId) async => hw;

  @override
  Future<VirtHwOutcome> changeHardware(
    String guestId,
    VirtHardware base,
    VirtHwChange change,
  ) async {
    changes.add(change);
    return const VirtHwOutcome();
  }
}

class _StorageNicHostWidget extends ConsumerStatefulWidget {
  const _StorageNicHostWidget({required this.guest});

  final VirtGuest guest;

  @override
  ConsumerState<_StorageNicHostWidget> createState() =>
      _StorageNicHostWidgetState();
}

class _StorageNicHostWidgetState extends ConsumerState<_StorageNicHostWidget>
    with
        VirtPaneRows<_StorageNicHostWidget>,
        VirtEditPane<_StorageNicHostWidget>,
        VirtHardwareBaseMixin<_StorageNicHostWidget>,
        VirtHardwareStorageNicMixin<_StorageNicHostWidget> {
  @override
  String get editServerId => _serverId;

  @override
  VirtGuest get editGuest => widget.guest;

  @override
  VirtCapabilities get editCaps =>
      const VirtCapabilities(hardware: true, hardwareRevert: true);

  @override
  void initState() {
    super.initState();
    initStorageNic();
  }

  @override
  void dispose() {
    disposeStorageNic();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return buildEditPane(
      (hw, busy) => [diskGroup(hw, busy), nicGroup(hw, busy)],
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(initRustLibForTest);
  setUp(openTestDb);
  tearDown(closeTestDb);

  Future<void> pumpStorageNic(
    WidgetTester tester, {
    required _FakeStorageNicHost host,
    required VirtGuest guest,
  }) async {
    tester.view.physicalSize = const Size(1100, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          virtHostProvider(_serverId).overrideWith(() => host),
          virtStoragePoolsProvider(_serverId).overrideWith((ref) async => _pools),
          virtNetworksProvider(_serverId).overrideWith((ref) async => _nets),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: app_locale.appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              return Scaffold(body: _StorageNicHostWidget(guest: guest));
            },
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  testWidgets('disk group supports growing, bus/cache updates, and adding disk', (
    tester,
  ) async {
    const hw = VirtHardware(
      kind: VirtGuestKind.qemu,
      running: false,
      cpu: VirtHwCpu(sockets: 1, cores: 2),
      memory: VirtHwMemory(mib: 2048),
      disks: [
        VirtHwDisk(
          key: 'scsi0',
          kind: VirtHwDiskKind.disk,
          source: 'local-lvm:vm-100-disk-0',
          size: 16 << 30,
          bus: 'scsi',
          cache: 'none',
          format: 'raw',
        ),
      ],
      support: VirtHwSupport(
        buses: ['scsi', 'virtio'],
        caches: ['default', 'none', 'writeback'],
      ),
      revision: 'r1',
    );
    final host = _FakeStorageNicHost(hw: hw, guest: _qemuGuest);
    await pumpStorageNic(tester, host: host, guest: _qemuGuest);

    // Open disk disclosure
    await tester.tap(find.byKey(const ValueKey('hw:disc:scsi0')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    // Grow disk by 8 GiB and confirm
    await tester.tap(find.byKey(const ValueKey('hw:step:grow:scsi0:inc')));
    await tester.pump();
    expect(find.byKey(const ValueKey('hw:disk:scsi0:grow')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('hw:disk:scsi0:grow')));
    await tester.pump();
    expect(host.changes.last, isA<VirtHwGrowDisk>());
    expect((host.changes.last as VirtHwGrowDisk).bytes, 24 << 30);

    // Change bus to virtio
    await tester.tap(find.text('virtio'));
    await tester.pump();
    expect(host.changes.last, isA<VirtHwUpdateDisk>());
    expect((host.changes.last as VirtHwUpdateDisk).bus, 'virtio');

    // Change cache to writeback
    await tester.tap(find.text('writeback'));
    await tester.pump();
    expect(host.changes.last, isA<VirtHwUpdateDisk>());
    expect((host.changes.last as VirtHwUpdateDisk).cache, 'writeback');

    // Open add disk block, increment size, and add
    await tester.ensureVisible(find.byKey(const ValueKey('hw:disk:add')));
    await tester.tap(find.byKey(const ValueKey('hw:disk:add')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('local-lvm'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('hw:step:add:size:inc')));
    await tester.pump();
    expect(find.text('40 GiB'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('hw:disk:add:ok')));
    await tester.pump();
    expect(host.changes.last, isA<VirtHwAddDisk>());
    expect((host.changes.last as VirtHwAddDisk).gib, 40);
  });

  testWidgets('LXC disk group hides detach on rootfs and shows mount point on add', (
    tester,
  ) async {
    const hw = VirtHardware(
      kind: VirtGuestKind.lxc,
      running: true,
      cpu: VirtHwCpu(sockets: 1, cores: 1),
      memory: VirtHwMemory(mib: 512),
      disks: [
        VirtHwDisk(
          key: 'rootfs',
          kind: VirtHwDiskKind.rootfs,
          source: 'local-lvm:subvol-200-disk-0',
          size: 8 << 30,
          mountPoint: '/',
        ),
      ],
      revision: 'r1',
    );
    final host = _FakeStorageNicHost(hw: hw, guest: _lxcGuest);
    await pumpStorageNic(tester, host: host, guest: _lxcGuest);

    expect(find.text(app_locale.l10n.virtHwDisksLxc.toUpperCase()), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('hw:disc:rootfs')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byKey(const ValueKey('hw:disk:rootfs:detach')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('hw:disk:add')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const ValueKey('hw:disk:mount')), findsOneWidget);
    expect(find.text(app_locale.l10n.virtHwHotplugNow), findsOneWidget);
  });

  testWidgets('NIC group supports link/firewall toggle, model change, remove, and add NIC', (
    tester,
  ) async {
    const hw = VirtHardware(
      kind: VirtGuestKind.qemu,
      running: false,
      cpu: VirtHwCpu(sockets: 1, cores: 2),
      memory: VirtHwMemory(mib: 2048),
      nics: [
        VirtHwNic(
          key: 'net0',
          type: 'bridge',
          source: 'vmbr0',
          model: 'virtio',
          mac: 'bc:24:11:aa:bb:cc',
          linkUp: true,
          firewall: false,
        ),
      ],
      support: VirtHwSupport(nicModels: ['virtio', 'e1000'], mac: true),
      revision: 'r1',
    );
    final host = _FakeStorageNicHost(hw: hw, guest: _qemuGuest);
    await pumpStorageNic(tester, host: host, guest: _qemuGuest);

    await tester.ensureVisible(find.byKey(const ValueKey('hw:disc:net0')));
    await tester.tap(find.byKey(const ValueKey('hw:disc:net0')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    // Toggle link down
    await tester.ensureVisible(find.byKey(const ValueKey('hw:toggle:nic:net0:link')));
    await tester.tap(find.byKey(const ValueKey('hw:toggle:nic:net0:link')));
    await tester.pump();
    expect(host.changes.last, isA<VirtHwUpdateNic>());
    expect((host.changes.last as VirtHwUpdateNic).linkUp, isFalse);

    // Toggle firewall on
    await tester.ensureVisible(find.byKey(const ValueKey('hw:toggle:nic:net0:firewall')));
    await tester.tap(find.byKey(const ValueKey('hw:toggle:nic:net0:firewall')));
    await tester.pump();
    expect((host.changes.last as VirtHwUpdateNic).firewall, isTrue);

    // Change model to e1000
    await tester.ensureVisible(find.text('e1000'));
    await tester.tap(find.text('e1000'));
    await tester.pump();
    expect(host.changes.last, isA<VirtHwSetNicHardware>());
    expect((host.changes.last as VirtHwSetNicHardware).model, 'e1000');

    // Remove NIC via confirmation sheet
    await tester.ensureVisible(find.byKey(const ValueKey('hw:nic:net0:remove')));
    await tester.tap(find.byKey(const ValueKey('hw:nic:net0:remove')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.tap(find.text(libL10n.ok));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(host.changes.last, isA<VirtHwRemoveNic>());
    expect((host.changes.last as VirtHwRemoveNic).key, 'net0');

    // Add NIC
    await tester.ensureVisible(find.byKey(const ValueKey('hw:nic:add')));
    await tester.tap(find.byKey(const ValueKey('hw:nic:add')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.ensureVisible(find.byKey(const ValueKey('hw:nic:add:ok')));
    await tester.tap(find.byKey(const ValueKey('hw:nic:add:ok')));
    await tester.pump();
    expect(host.changes.last, isA<VirtHwAddNic>());
    expect((host.changes.last as VirtHwAddNic).network.name, 'vmbr0');
  });
}
