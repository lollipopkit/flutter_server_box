import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/virt/virt.dart';
import 'package:server_box/data/model/virt/virt_hardware.dart';
import 'package:server_box/data/model/virt/virt_resources.dart';
import 'package:server_box/data/provider/virt/virt.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/generated/l10n/l10n_en.dart';
import 'package:server_box/view/page/virt/common.dart';
import 'package:server_box/view/page/virt/edit_pane.dart';
import 'package:server_box/view/page/virt/hardware_base.dart';

import '../../helpers/rust_lib_helper.dart';

const _serverId = 'srv-hw-base';

const _guest = VirtGuest(
  id: 'qemu/100',
  name: 'vm-1',
  kind: VirtGuestKind.qemu,
  state: VirtGuestState.running,
  vmid: 100,
  node: 'pve1',
  vcpu: 4,
  memBytes: 4 << 30,
);

const _otherGuest = VirtGuest(
  id: 'qemu/101',
  name: 'vm-2',
  kind: VirtGuestKind.qemu,
  state: VirtGuestState.stopped,
  vmid: 101,
  node: 'pve1',
  vcpu: 2,
  memBytes: 2 << 30,
);

const _hw = VirtHardware(
  kind: VirtGuestKind.qemu,
  running: true,
  cpu: VirtHwCpu(sockets: 1, cores: 2, type: 'host'),
  memory: VirtHwMemory(mib: 2048),
  cpuTypes: ['host', 'x86-64-v2-AES', 'kvm64'],
  pending: [VirtPendingField(key: 'cores', current: '2', pending: '4')],
  revision: 'rev-1',
);

const _pool = VirtStoragePool(
  id: 'local-lvm',
  name: 'local-lvm',
  node: 'pve1',
  type: 'lvmthin',
  content: ['images'],
);

class _FakeHost extends VirtHostNotifier {
  _FakeHost({
    required this.appliedBases,
    required this.appliedChanges,
    this.outcomes,
  });

  final List<String?> appliedBases;
  final List<VirtHwChange> appliedChanges;
  final List<Future<VirtHwOutcome> Function()>? outcomes;

  @override
  VirtHostState build(String serverId) => VirtHostState(
    serverId: serverId,
    kind: VirtHostKind.pve,
    data: const VirtSnapshot(
      host: VirtHost(serverId: _serverId, kind: VirtHostKind.pve),
      guests: [_guest, _otherGuest],
      capabilities: VirtCapabilities(hardware: true),
    ),
  );

  @override
  Future<VirtHardware> hardware(String guestId) async => _hw;

  @override
  Future<VirtHwOutcome> changeHardware(
    String guestId,
    VirtHardware base,
    VirtHwChange change,
  ) async {
    appliedBases.add(base.revision);
    appliedChanges.add(change);
    final queue = outcomes;
    if (queue != null && queue.isNotEmpty) {
      return queue.removeAt(0)();
    }
    return const VirtHwOutcome();
  }
}

class _BaseHost extends ConsumerStatefulWidget {
  const _BaseHost({required this.onReady, this.extraBody});

  final void Function(_BaseHostState state) onReady;
  final Widget Function(_BaseHostState state)? extraBody;

  @override
  ConsumerState<_BaseHost> createState() => _BaseHostState();
}

class _BaseHostState extends ConsumerState<_BaseHost>
    with
        VirtPaneRows<_BaseHost>,
        VirtEditPane<_BaseHost>,
        VirtHardwareBaseMixin<_BaseHost> {
  @override
  String get editServerId => _serverId;

  @override
  VirtGuest get editGuest => _guest;

  @override
  VirtCapabilities get editCaps => const VirtCapabilities(hardware: true);

  void update(VoidCallback fn) => setState(fn);

  @override
  Widget build(BuildContext context) {
    widget.onReady(this);
    return widget.extraBody?.call(this) ?? const SizedBox.shrink();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initRustLibForTest);

  Future<void> pumpSheet(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<BuildContext> pumpPlainHost(WidgetTester tester) async {
    late BuildContext captured;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: app_locale.appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) {
            app_locale.l10n = AppLocalizations.of(context)!;
            context.setLibL10n();
            captured = context;
            return const Scaffold(body: SizedBox.shrink());
          },
        ),
      ),
    );
    await tester.pump();
    return captured;
  }

  group('pure helpers', () {
    setUp(() {
      app_locale.l10n = AppLocalizationsEn();
    });

    test('hwBaseName, hwDeviceName, and hwDeviceIcon', () {
      expect(hwBaseName('/var/lib/libvirt/images/disk.qcow2'), 'disk.qcow2');
      expect(hwBaseName('plain.iso'), 'plain.iso');

      expect(hwDeviceName(VirtHwDeviceKind.usb), 'USB');
      expect(hwDeviceName(VirtHwDeviceKind.pci), app_locale.l10n.virtHwPci);
      expect(hwDeviceName(VirtHwDeviceKind.tpm), 'TPM');

      expect(hwDeviceIcon(VirtHwDeviceKind.usb), Icons.usb);
      expect(hwDeviceIcon(VirtHwDeviceKind.pci), Icons.developer_board);
      expect(hwDeviceIcon(VirtHwDeviceKind.tpm), Icons.shield_outlined);
    });
  });

  group('hardware sheets', () {
    testWidgets('showVirtCpuTypeSheet returns selected type or null on cancel', (
      tester,
    ) async {
      final ctx = await pumpPlainHost(tester);

      final picked = showVirtCpuTypeSheet(ctx, _hw);
      await pumpSheet(tester);
      await tester.tap(find.byKey(const ValueKey('hw:cputype:kvm64')));
      await pumpSheet(tester);
      expect(await picked, 'kvm64');

      final cancelled = showVirtCpuTypeSheet(ctx, _hw);
      await pumpSheet(tester);
      await tester.tap(find.text(libL10n.cancel));
      await pumpSheet(tester);
      expect(await cancelled, isNull);
    });

    testWidgets('showVirtRemoveDiskSheet handles disk deleteVolume and cdrom', (
      tester,
    ) async {
      final ctx = await pumpPlainHost(tester);
      const disk = VirtHwDisk(
        key: 'scsi0',
        kind: VirtHwDiskKind.disk,
        source: 'local-lvm:vm-100-disk-0',
      );
      const cdrom = VirtHwDisk(
        key: 'ide2',
        kind: VirtHwDiskKind.cdrom,
        source: 'local:iso/deb.iso',
      );

      final f1 = showVirtRemoveDiskSheet(ctx, disk, 'vm-1');
      await pumpSheet(tester);
      await tester.tap(find.byKey(const ValueKey('hw:disk:delete-volume')));
      await tester.pump();
      await tester.tap(find.text(libL10n.ok));
      await pumpSheet(tester);
      expect(await f1, (confirmed: true, deleteVolume: true));

      final f2 = showVirtRemoveDiskSheet(ctx, cdrom, 'vm-1');
      await pumpSheet(tester);
      expect(find.byKey(const ValueKey('hw:disk:delete-volume')), findsNothing);
      await tester.tap(find.text(libL10n.cancel));
      await pumpSheet(tester);
      expect(await f2, (confirmed: false, deleteVolume: false));
    });

    testWidgets('showVirtEditMacSheet validates, generates PVE/libvirt MAC, and saves', (
      tester,
    ) async {
      final ctx = await pumpPlainHost(tester);
      const nic = VirtHwNic(key: 'net0', mac: 'not-a-mac');

      final future = showVirtEditMacSheet(ctx, nic, isPve: true);
      await pumpSheet(tester);
      expect(find.text(app_locale.l10n.virtHwIssueMac), findsOneWidget);

      await tester.tap(find.text(app_locale.l10n.virtHwMacGenerate));
      await tester.pump();
      expect(find.text(app_locale.l10n.virtHwIssueMac), findsNothing);

      await tester.tap(find.text(libL10n.save));
      await pumpSheet(tester);
      final pveMac = await future;
      expect(pveMac, isNotNull);
      expect(pveMac!.startsWith('bc:24:11:'), isTrue);

      // Libvirt mode generates 52:54:00: prefix.
      final libvirtFuture = showVirtEditMacSheet(ctx, nic, isPve: false);
      await pumpSheet(tester);
      await tester.tap(find.text(app_locale.l10n.virtHwMacGenerate));
      await tester.pump();
      await tester.tap(find.text(libL10n.save));
      await pumpSheet(tester);
      final libvirtMac = await libvirtFuture;
      expect(libvirtMac, isNotNull);
      expect(libvirtMac!.startsWith('52:54:00:'), isTrue);
    });

    testWidgets('confirmation sheets for device, nic, and firmware switch', (
      tester,
    ) async {
      final ctx = await pumpPlainHost(tester);

      final devF = showVirtRemoveDeviceSheet(
        ctx,
        const VirtHwDevice(key: 'usb0', kind: VirtHwDeviceKind.usb, detail: '1234:5678'),
        'vm-1',
      );
      await pumpSheet(tester);
      await tester.tap(find.text(libL10n.ok));
      await pumpSheet(tester);
      expect(await devF, isTrue);

      final nicF = showVirtRemoveNicSheet(ctx, 'net0', 'vm-1');
      await pumpSheet(tester);
      await tester.tap(find.text(libL10n.cancel));
      await pumpSheet(tester);
      expect(await nicF, isFalse);

      final fwF = showVirtSwitchFirmwareSheet(ctx, 'vm-1', 'UEFI');
      await pumpSheet(tester);
      expect(find.text(app_locale.l10n.virtHwFirmwareWarnTitle), findsOneWidget);
      await tester.tap(find.text(libL10n.ok));
      await pumpSheet(tester);
      expect(await fwF, isTrue);
    });
  });

  group('VirtHardwareBaseMixin', () {
    testWidgets('hwWaits, hwAllocated, and hwSaveDraft base resolution', (
      tester,
    ) async {
      final appliedBases = <String?>[];
      final appliedChanges = <VirtHwChange>[];
      late _BaseHostState state;

      final outcomes = <Future<VirtHwOutcome> Function()>[
        () async => const VirtHwOutcome(),
        () async => throw const VirtErr(
          type: VirtErrType.conflict,
          message: 'stale',
        ),
        () async => throw const VirtErr(
          type: VirtErrType.unreachable,
          message: 'timeout',
        ),
        () async => const VirtHwOutcome(),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            virtHostProvider(_serverId).overrideWith(
              () => _FakeHost(
                appliedBases: appliedBases,
                appliedChanges: appliedChanges,
                outcomes: outcomes,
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
                  body: _BaseHost(onReady: (s) => state = s),
                );
              },
            ),
          ),
        ),
      );
      await tester.pump();

      expect(state.hwWaits(_hw, const ['cores']), isTrue);
      expect(state.hwWaits(_hw, const ['memory']), isFalse);
      expect(state.hwAllocated((g) => g.vcpu), 6);

      // When draft fields still match newer hw, newer hw is used as base.
      const started = VirtHardware(
        kind: VirtGuestKind.qemu,
        running: true,
        cpu: VirtHwCpu(sockets: 1, cores: 2),
        memory: VirtHwMemory(mib: 2048),
        revision: 'rev-old',
      );
      const newerSameCpu = VirtHardware(
        kind: VirtGuestKind.qemu,
        running: true,
        cpu: VirtHwCpu(sockets: 1, cores: 2),
        memory: VirtHwMemory(mib: 4096),
        revision: 'rev-new',
      );
      state.hwDrafted['cpu'] = started;
      var cleared = false;
      await state.hwSaveDraft(
        'cpu',
        newerSameCpu,
        (h) => h.cpu.cores,
        const VirtHwSetCpu(sockets: 1, cores: 4),
        () => cleared = true,
      );
      expect(cleared, isTrue);
      expect(state.hwDrafted.containsKey('cpu'), isFalse);
      expect(appliedBases.last, 'rev-new');

      // Conflict: started base is sent back, and draft is cleared.
      const newerDiffCpu = VirtHardware(
        kind: VirtGuestKind.qemu,
        running: true,
        cpu: VirtHwCpu(sockets: 1, cores: 8),
        memory: VirtHwMemory(mib: 2048),
        revision: 'rev-conflict',
      );
      state.hwDrafted['cpu'] = started;
      var conflictCleared = false;
      await state.hwSaveDraft(
        'cpu',
        newerDiffCpu,
        (h) => h.cpu.cores,
        const VirtHwSetCpu(sockets: 1, cores: 4),
        () => conflictCleared = true,
      );
      expect(appliedBases.last, 'rev-old');
      expect(conflictCleared, isTrue);
      expect(state.hwDrafted.containsKey('cpu'), isFalse);

      // Transient failure preserves the draft for a subsequent retry.
      state.hwDrafted['cpu'] = started;
      var retryCleared = false;
      await state.hwSaveDraft(
        'cpu',
        newerSameCpu,
        (h) => h.cpu.cores,
        const VirtHwSetCpu(sockets: 1, cores: 4),
        () => retryCleared = true,
      );
      expect(retryCleared, isFalse);
      expect(state.hwDrafted.containsKey('cpu'), isTrue);

      // Subsequent retry succeeds and clears the draft.
      await state.hwSaveDraft(
        'cpu',
        newerSameCpu,
        (h) => h.cpu.cores,
        const VirtHwSetCpu(sockets: 1, cores: 4),
        () => retryCleared = true,
      );
      expect(retryCleared, isTrue);
      expect(state.hwDrafted.containsKey('cpu'), isFalse);
    });

    testWidgets('hwStorageChoice and hwIsoPicker render loading, error, and data', (
      tester,
    ) async {
      final appliedBases = <String?>[];
      final appliedChanges = <VirtHwChange>[];
      late _BaseHostState state;
      final isoCompleter = Completer<VirtHwIsos>();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            virtHostProvider(_serverId).overrideWith(
              () => _FakeHost(
                appliedBases: appliedBases,
                appliedChanges: appliedChanges,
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
                  body: _BaseHost(
                    onReady: (s) => state = s,
                    extraBody: (s) => ListView(
                      children: [
                        ...s.hwStorageChoice(),
                        s.hwIsoPicker(
                          (isos) => Text('isos:${isos.length}'),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.pump();

      // Initially both storage pools and ISOs are loading.
      expect(find.byType(SizedLoading), findsNWidgets(2));

      // Populate pools and complete ISOs with a failed storage warning.
      state.update(() {
        state.hwAddPools = const [_pool];
        state.hwIsos = isoCompleter.future;
      });
      isoCompleter.complete((
        isos: const [
          (
            pool: _pool,
            volume: VirtVolume(id: 'v1', name: 'deb.iso', format: 'iso'),
          ),
        ],
        failed: const ['nfs: timeout'],
      ));
      await tester.pump();
      await tester.pump();

      expect(find.byKey(const ValueKey('hw:pool:local-lvm')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('hw:pool:local-lvm')));
      expect(state.hwAddPool, _pool);

      expect(find.text('nfs: timeout'), findsOneWidget);
      expect(find.text('isos:1'), findsOneWidget);

      // Error state in hwIsoPicker renders retry button.
      const isoErr = VirtErr(
        type: VirtErrType.unreachable,
        message: 'offline',
      );
      state.update(() {
        state.hwIsos = Future<VirtHwIsos>.error(isoErr)..ignore();
      });
      await tester.pump();
      await tester.pump();
      expect(find.text([isoErr.title, ?isoErr.detail].join('\n')), findsOneWidget);
      expect(find.byKey(const ValueKey('hw:isos:retry')), findsOneWidget);
    });
  });
}
