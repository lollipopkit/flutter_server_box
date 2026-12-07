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
import 'package:server_box/view/page/virt/hardware_boot.dart';

import '../../helpers/rust_lib_helper.dart';

const _serverId = 'srv-hw-boot';

const _guest = VirtGuest(
  id: 'qemu/100',
  name: 'vm-boot',
  kind: VirtGuestKind.qemu,
  state: VirtGuestState.stopped,
  vmid: 100,
  node: 'pve1',
);

const _efiPool = VirtStoragePool(
  id: 'local-lvm',
  name: 'local-lvm',
  node: 'pve1',
  type: 'lvmthin',
  content: ['images'],
);

class _FakeBootHost extends VirtHostNotifier {
  _FakeBootHost({required this.hw, required this.changes});

  final VirtHardware hw;
  final List<VirtHwChange> changes;

  @override
  VirtHostState build(String serverId) => VirtHostState(
    serverId: serverId,
    kind: VirtHostKind.pve,
    data: const VirtSnapshot(
      host: VirtHost(serverId: _serverId, kind: VirtHostKind.pve),
      guests: [_guest],
      capabilities: VirtCapabilities(hardware: true),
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

class _BootHostWidget extends ConsumerStatefulWidget {
  const _BootHostWidget({required this.hw, this.busy = false});

  final VirtHardware hw;
  final bool busy;

  @override
  ConsumerState<_BootHostWidget> createState() => _BootHostWidgetState();
}

class _BootHostWidgetState extends ConsumerState<_BootHostWidget>
    with
        VirtPaneRows<_BootHostWidget>,
        VirtEditPane<_BootHostWidget>,
        VirtHardwareBaseMixin<_BootHostWidget>,
        VirtHardwareBootMixin<_BootHostWidget> {
  @override
  String get editServerId => _serverId;

  @override
  VirtGuest get editGuest => _guest;

  @override
  VirtCapabilities get editCaps => const VirtCapabilities(hardware: true);

  @override
  Widget build(BuildContext context) {
    return buildPaneGroups(
      [bootGroup(widget.hw, widget.busy)],
      onRefresh: () async {},
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initRustLibForTest);

  Future<void> pumpSheet(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> pumpBoot(
    WidgetTester tester,
    VirtHardware hw,
    List<VirtHwChange> changes, {
    bool busy = false,
    List<VirtStoragePool> pools = const [_efiPool],
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          virtHostProvider(_serverId).overrideWith(
            () => _FakeBootHost(hw: hw, changes: changes),
          ),
          virtStoragePoolsProvider(_serverId).overrideWith((_) async => pools),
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
                body: _BootHostWidget(hw: hw, busy: busy),
              );
            },
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('reorders boot devices, toggles device, cancels and saves VirtHwSetBoot', (
    tester,
  ) async {
    const hw = VirtHardware(
      kind: VirtGuestKind.qemu,
      running: false,
      cpu: VirtHwCpu(sockets: 1, cores: 2),
      memory: VirtHwMemory(mib: 2048),
      disks: [
        VirtHwDisk(key: 'scsi0', kind: VirtHwDiskKind.disk, size: 16 << 30),
        VirtHwDisk(key: 'ide2', kind: VirtHwDiskKind.cdrom, source: 'local:iso/deb.iso'),
      ],
      nics: [VirtHwNic(key: 'net0', source: 'vmbr0')],
      boot: ['scsi0', 'ide2'],
    );
    final changes = <VirtHwChange>[];
    await pumpBoot(tester, hw, changes);

    // Save button is hidden before any edit.
    expect(find.byKey(const ValueKey('hw:boot:save')), findsNothing);
    expect(find.text('scsi0 · ${libL10n.disk}'), findsOneWidget);
    expect(find.text('ide2 · ${app_locale.l10n.virtHwCdrom}'), findsOneWidget);

    // Move ide2 up to first place.
    await tester.tap(find.byKey(const ValueKey('hw:boot:ide2:up')));
    await tester.pump();
    expect(find.byKey(const ValueKey('hw:boot:save')), findsOneWidget);

    // Cancel discards draft.
    await tester.tap(find.text(libL10n.cancel));
    await tester.pump();
    expect(find.byKey(const ValueKey('hw:boot:save')), findsNothing);

    // Move ide2 up again and enable net0, then save.
    await tester.tap(find.byKey(const ValueKey('hw:boot:ide2:up')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('hw:boot:net0')));
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey('hw:boot:save')));
    await tester.pump();

    expect(changes, hasLength(1));
    final change = changes.single as VirtHwSetBoot;
    expect(change.order, ['ide2', 'scsi0', 'net0']);
  });

  testWidgets('running VM disables firmware switch and shows stopped hint & pending right label', (
    tester,
  ) async {
    const hw = VirtHardware(
      kind: VirtGuestKind.qemu,
      running: true,
      cpu: VirtHwCpu(sockets: 1, cores: 2),
      memory: VirtHwMemory(mib: 2048),
      firmware: VirtHwFirmware(uefi: true, secureBoot: true),
      support: VirtHwSupport(uefi: true, secureBoot: true),
      pending: [VirtPendingField(key: 'boot', current: 'scsi0', pending: 'ide2')],
      boot: ['scsi0'],
    );
    final changes = <VirtHwChange>[];
    await pumpBoot(tester, hw, changes);

    expect(find.text(app_locale.l10n.virtHwLater), findsOneWidget);
    expect(find.text(app_locale.l10n.virtHwFirmwareStopped), findsOneWidget);
    expect(find.byKey(const ValueKey('hw:toggle:hw:fw:secure')), findsOneWidget);
    expect(find.text(app_locale.l10n.virtHwFirmwareWarnTitle), findsOneWidget);

    // Tapping BIOS on a running VM does not open a firmware confirmation sheet.
    await tester.tap(find.byKey(const ValueKey('hw:fw:bios')));
    await pumpSheet(tester);
    expect(find.text(libL10n.ok), findsNothing);
    expect(find.text(libL10n.cancel), findsNothing);
    expect(changes, isEmpty);
  });

  testWidgets('stopped PVE VM switching BIOS to UEFI picks EFI storage and dispatches change', (
    tester,
  ) async {
    const hw = VirtHardware(
      kind: VirtGuestKind.qemu,
      running: false,
      cpu: VirtHwCpu(sockets: 1, cores: 2),
      memory: VirtHwMemory(mib: 2048),
      firmware: VirtHwFirmware(uefi: false),
      support: VirtHwSupport(uefi: true, secureBoot: true),
    );
    final changes = <VirtHwChange>[];
    await pumpBoot(tester, hw, changes);

    await tester.tap(find.byKey(const ValueKey('hw:fw:uefi')));
    await pumpSheet(tester);
    // Confirm firmware switch warning sheet.
    await tester.tap(find.text(libL10n.ok));
    await pumpSheet(tester);
    await pumpSheet(tester);

    // Pick EFI storage sheet opens.
    expect(find.text(app_locale.l10n.virtHwEfiStorage), findsOneWidget);
    await tester.tap(find.text('local-lvm · lvmthin'));
    await pumpSheet(tester);

    expect(changes, hasLength(1));
    final change = changes.single as VirtHwSetFirmware;
    expect(change.uefi, isTrue);
    expect(change.secureBoot, isFalse);
    expect(change.storage, _efiPool);
  });
}
