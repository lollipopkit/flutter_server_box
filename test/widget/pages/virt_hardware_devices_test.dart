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
import 'package:server_box/view/page/virt/hardware_devices.dart';

import '../../helpers/rust_lib_helper.dart';
import '../../helpers/test_db.dart';

const _serverId = 'srv-hw-dev';

const _guest = VirtGuest(
  id: 'qemu/100',
  name: 'vm-dev',
  kind: VirtGuestKind.qemu,
  state: VirtGuestState.running,
  vmid: 100,
  node: 'pve',
);

const _isoPool = VirtStoragePool(
  id: 'pve/local',
  name: 'local',
  type: 'dir',
  node: 'pve',
  active: true,
  content: ['iso', 'images'],
);

const _isoVol = VirtVolume(
  id: 'local:iso/ubuntu.iso',
  name: 'ubuntu.iso',
  path: '/var/lib/vz/template/iso/ubuntu.iso',
  content: 'iso',
  capacity: 1024 * 1024 * 1024,
);

const _hostDevices = VirtHostDevices(
  iommu: false,
  mappingsOnly: true,
  usb: [
    VirtHostDevice(
      id: '1234:5678',
      label: 'YubiKey',
      detail: '1234:5678',
      usbBus: 1,
      usbPort: '2',
      usbDevice: 3,
    ),
    VirtHostDevice(
      id: 'abcd:ef01',
      label: 'NoAddrUSB',
      detail: 'abcd:ef01',
    ),
  ],
  pci: [
    VirtHostDevice(
      id: '0000:01:00.0',
      label: 'GPU Card',
      detail: '0000:01:00.0',
      iommuGroup: 12,
      groupSize: 2,
    ),
  ],
);

class _FakeDevicesHost extends VirtHostNotifier {
  _FakeDevicesHost({required this.hw});

  final VirtHardware hw;
  final changes = <VirtHwChange>[];

  @override
  VirtHostState build(String serverId) => const VirtHostState(
    serverId: _serverId,
    kind: VirtHostKind.pve,
    data: VirtSnapshot(
      host: VirtHost(serverId: _serverId, kind: VirtHostKind.pve),
      guests: [_guest],
      capabilities: VirtCapabilities(hardware: true, hardwareRevert: true),
    ),
  );

  @override
  Future<VirtHardware> hardware(String guestId) async => hw;

  @override
  Future<VirtHostDevices> hostDevices(String guestId) async => _hostDevices;

  @override
  Future<List<VirtVolume>> volumes(VirtStoragePool pool) async => const [_isoVol];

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

class _DevicesHostWidget extends ConsumerStatefulWidget {
  const _DevicesHostWidget({required this.guest});

  final VirtGuest guest;

  @override
  ConsumerState<_DevicesHostWidget> createState() => _DevicesHostWidgetState();
}

class _DevicesHostWidgetState extends ConsumerState<_DevicesHostWidget>
    with
        VirtPaneRows<_DevicesHostWidget>,
        VirtEditPane<_DevicesHostWidget>,
        VirtHardwareBaseMixin<_DevicesHostWidget>,
        VirtHardwareDevicesMixin<_DevicesHostWidget> {
  @override
  String get editServerId => _serverId;

  @override
  VirtGuest get editGuest => widget.guest;

  @override
  VirtCapabilities get editCaps =>
      const VirtCapabilities(hardware: true, hardwareRevert: true);

  @override
  Widget build(BuildContext context) {
    return buildEditPane((hw, busy) => [devicesGroup(hw, busy)]);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(initRustLibForTest);
  setUp(openTestDb);
  tearDown(closeTestDb);

  Future<void> pumpDevices(
    WidgetTester tester, {
    required _FakeDevicesHost host,
    List<VirtStoragePool> pools = const [_isoPool],
  }) async {
    tester.view.physicalSize = const Size(1100, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          virtHostProvider(_serverId).overrideWith(() => host),
          virtStoragePoolsProvider(_serverId).overrideWith((ref) async => pools),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: app_locale.appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              return const Scaffold(body: _DevicesHostWidget(guest: _guest));
            },
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  testWidgets('renders CD-ROM, cloud-init, and passthrough devices with actions', (
    tester,
  ) async {
    const hw = VirtHardware(
      kind: VirtGuestKind.qemu,
      running: true,
      cpu: VirtHwCpu(sockets: 1, cores: 2),
      memory: VirtHwMemory(mib: 2048),
      disks: [
        VirtHwDisk(
          key: 'ide2',
          kind: VirtHwDiskKind.cdrom,
          source: 'local:iso/ubuntu.iso',
        ),
        VirtHwDisk(
          key: 'ide0',
          kind: VirtHwDiskKind.cdrom,
          cloudInit: true,
          source: 'local-lvm:vm-100-cloudinit',
        ),
      ],
      devices: [
        VirtHwDevice(key: 'usb0', kind: VirtHwDeviceKind.usb, detail: '1234:5678'),
        VirtHwDevice(
          key: 'hostpci0',
          kind: VirtHwDeviceKind.pci,
          detail: '0000:01:00.0',
          mapping: true,
        ),
        VirtHwDevice(key: 'tpmstate0', kind: VirtHwDeviceKind.tpm, detail: 'v2.0'),
      ],
      support: VirtHwSupport(usb: true, pci: true, tpm: true),
      revision: 'r1',
    );
    final host = _FakeDevicesHost(hw: hw);
    await pumpDevices(tester, host: host);

    expect(find.text(app_locale.l10n.virtHwDevices.toUpperCase()), findsOneWidget);
    expect(find.text('ide2 · ${app_locale.l10n.virtHwCdrom}'), findsOneWidget);
    expect(find.text('ide0 · cloud-init'), findsOneWidget);
    expect(find.text('USB'), findsOneWidget);
    expect(find.text(app_locale.l10n.virtHwPci), findsOneWidget);
    expect(find.text('TPM'), findsOneWidget);

    // Open CD-ROM disclosure and eject media
    await tester.tap(find.byKey(const ValueKey('hw:disc:ide2')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byKey(const ValueKey('hw:media:ide2:eject')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('hw:media:ide2:eject')));
    await tester.pump();
    expect(host.changes.last, isA<VirtHwSetMedia>());
    expect((host.changes.last as VirtHwSetMedia).media, isNull);

    // Open cloud-init disclosure: shows note and remove
    await tester.tap(find.byKey(const ValueKey('hw:disc:ide0')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text(app_locale.l10n.virtHwCloudInitNote), findsOneWidget);

    // Open PCI device disclosure and remove with confirmation sheet
    await tester.ensureVisible(find.byKey(const ValueKey('hw:disc:hostpci0')));
    await tester.tap(find.byKey(const ValueKey('hw:disc:hostpci0')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('0000:01:00.0 (mapping)'), findsOneWidget);
    expect(find.text(app_locale.l10n.virtHwPciTitle), findsOneWidget);

    await tester.ensureVisible(find.byKey(const ValueKey('hw:dev:hostpci0:remove')));
    await tester.tap(find.byKey(const ValueKey('hw:dev:hostpci0:remove')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.tap(find.text(libL10n.ok));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(host.changes.last, isA<VirtHwRemoveDevice>());
    expect((host.changes.last as VirtHwRemoveDevice).key, 'hostpci0');
  });

  testWidgets('add device supports CD-ROM, USB naming filter, PCI IOMMU warning, and TPM', (
    tester,
  ) async {
    const hw = VirtHardware(
      kind: VirtGuestKind.qemu,
      running: true,
      cpu: VirtHwCpu(sockets: 1, cores: 2),
      memory: VirtHwMemory(mib: 2048),
      support: VirtHwSupport(usb: true, pci: true, tpm: true),
      revision: 'r1',
    );
    final host = _FakeDevicesHost(hw: hw);
    await pumpDevices(tester, host: host);

    // Open add device block (starts on CD-ROM since no non-cloud-init CD-ROM exists)
    await tester.tap(find.byKey(const ValueKey('hw:add:dev')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text(app_locale.l10n.virtHwCdromLater), findsOneWidget);
    expect(find.text('ubuntu.iso'), findsOneWidget);

    // Switch to USB
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('hw:seg:dev:add:kind')),
        matching: find.text('USB'),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('YubiKey'), findsOneWidget);
    expect(find.text('NoAddrUSB'), findsOneWidget);
    expect(find.text(app_locale.l10n.virtHwMappingsOnly), findsOneWidget);

    // Switch USB naming to by-address: filters out NoAddrUSB
    await tester.tap(find.text(app_locale.l10n.virtUsbByAddress));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('YubiKey'), findsOneWidget);
    expect(find.text('NoAddrUSB'), findsNothing);
    expect(find.text(app_locale.l10n.virtUsbAddressTip), findsOneWidget);

    // Pick YubiKey and add
    await tester.tap(find.text('YubiKey'));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('hw:dev:add')));
    await tester.pump();

    expect(host.changes.length, 1);
    final usbAdd = host.changes.single as VirtHwAddDevice;
    expect(usbAdd.kind, VirtHwDeviceKind.usb);
    expect(usbAdd.host?.id, '1234:5678');
    expect(usbAdd.usbNaming, VirtUsbNaming.address);

    // Re-open add device and switch to PCI to check IOMMU-off callout
    await tester.tap(find.byKey(const ValueKey('hw:add:dev')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text(app_locale.l10n.virtHwPci));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byKey(const ValueKey('hw:dev:iommu-off')), findsOneWidget);
    expect(find.text('GPU Card'), findsOneWidget);

    // Switch to TPM: shows PVE storage choices and TPM note
    await tester.tap(find.text('TPM'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text(app_locale.l10n.virtHwTpmNote), findsOneWidget);
    expect(find.text('local'), findsOneWidget);
  });
}
