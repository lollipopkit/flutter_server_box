import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/virt/virt.dart';
import 'package:server_box/data/model/virt/virt_hardware.dart';
import 'package:server_box/data/provider/virt/virt.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/virt/edit_pane.dart';
import 'package:server_box/view/page/virt/hardware_base.dart';
import 'package:server_box/view/page/virt/hardware_cpu_mem.dart';

import '../../helpers/rust_lib_helper.dart';

const _serverId = 'srv-hw-cpumem';

const _qemuGuest = VirtGuest(
  id: 'qemu/100',
  name: 'vm-1',
  kind: VirtGuestKind.qemu,
  state: VirtGuestState.running,
  vmid: 100,
  node: 'pve1',
  vcpu: 4,
  memBytes: 4 << 30,
);

const _lxcGuest = VirtGuest(
  id: 'lxc/200',
  name: 'ct-1',
  kind: VirtGuestKind.lxc,
  state: VirtGuestState.stopped,
  vmid: 200,
  node: 'pve1',
  vcpu: 2,
  memBytes: 1 << 30,
);

class _FakeCpuMemHost extends VirtHostNotifier {
  _FakeCpuMemHost({
    required this.hw,
    required this.hostKind,
    required this.guest,
    required this.changes,
    this.stats = const {},
  });

  final VirtHardware hw;
  final VirtHostKind hostKind;
  final VirtGuest guest;
  final List<VirtHwChange> changes;
  final Map<String, VirtStats> stats;

  @override
  VirtHostState build(String serverId) => VirtHostState(
    serverId: serverId,
    kind: hostKind,
    data: VirtSnapshot(
      host: VirtHost(serverId: _serverId, kind: hostKind),
      guests: [guest],
      capabilities: const VirtCapabilities(hardware: true),
      stats: stats,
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

class _CpuMemHostWidget extends ConsumerStatefulWidget {
  const _CpuMemHostWidget({
    required this.hw,
    required this.guest,
    this.busy = false,
  });

  final VirtHardware hw;
  final VirtGuest guest;
  final bool busy;

  @override
  ConsumerState<_CpuMemHostWidget> createState() => _CpuMemHostWidgetState();
}

class _CpuMemHostWidgetState extends ConsumerState<_CpuMemHostWidget>
    with
        VirtPaneRows<_CpuMemHostWidget>,
        VirtEditPane<_CpuMemHostWidget>,
        VirtHardwareBaseMixin<_CpuMemHostWidget>,
        VirtHardwareCpuMemMixin<_CpuMemHostWidget> {
  @override
  String get editServerId => _serverId;

  @override
  VirtGuest get editGuest => widget.guest;

  @override
  VirtCapabilities get editCaps => const VirtCapabilities(hardware: true);

  @override
  Widget build(BuildContext context) {
    return buildPaneGroups(
      [
        cpuGroup(widget.hw, widget.busy),
        memGroup(widget.hw, widget.busy),
      ],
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

  Future<void> pumpCpuMem(
    WidgetTester tester, {
    required VirtHardware hw,
    required VirtHostKind hostKind,
    required VirtGuest guest,
    required List<VirtHwChange> changes,
    Map<String, VirtStats> stats = const {},
    bool busy = false,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          virtHostProvider(_serverId).overrideWith(
            () => _FakeCpuMemHost(
              hw: hw,
              hostKind: hostKind,
              guest: guest,
              changes: changes,
              stats: stats,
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
                body: _CpuMemHostWidget(
                  hw: hw,
                  guest: guest,
                  busy: busy,
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('QEMU cpuGroup edits cores/sockets/online, picks CPU type, and saves', (
    tester,
  ) async {
    const hw = VirtHardware(
      kind: VirtGuestKind.qemu,
      running: true,
      cpu: VirtHwCpu(sockets: 1, cores: 2, threads: 1, type: 'host'),
      memory: VirtHwMemory(mib: 2048, balloon: true, minMib: 1024),
      cpuTypes: ['host', 'kvm64'],
      limits: VirtHwLimits(hostCpus: 16, hostMemoryBytes: 32 << 30),
    );
    final changes = <VirtHwChange>[];
    await pumpCpuMem(
      tester,
      hw: hw,
      hostKind: VirtHostKind.pve,
      guest: _qemuGuest,
      changes: changes,
      stats: {
        'qemu/100': VirtStats(
          at: 0,
          memUsed: BigInt.from(512 << 20),
        ),
      },
    );

    // Running guest with memUsedBytes displays guest used row.
    expect(find.text(app_locale.l10n.virtHwGuestUsed), findsOneWidget);

    // Increment cores and decrement online vCPUs, then save.
    await tester.tap(find.byKey(const ValueKey('hw:step:cores:inc')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('hw:step:online:dec')));
    await tester.pump();

    expect(find.byKey(const ValueKey('hw:cpu:save')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('hw:cpu:save')));
    await tester.pump();

    expect(changes, hasLength(1));
    final cpuChange = changes.single as VirtHwSetCpu;
    expect(cpuChange.sockets, 1);
    expect(cpuChange.cores, 3);
    expect(cpuChange.online, 2);

    // Pick a different CPU type via sheet.
    await tester.tap(find.byKey(const ValueKey('hw:cputype')));
    await pumpSheet(tester);
    await tester.tap(find.byKey(const ValueKey('hw:cputype:kvm64')));
    await pumpSheet(tester);

    expect(changes, hasLength(2));
    final typeChange = changes.last as VirtHwSetCpu;
    expect(typeChange.type, 'kvm64');
  });

  testWidgets('PVE memGroup steps memory and toggles virtio-balloon', (
    tester,
  ) async {
    const hw = VirtHardware(
      kind: VirtGuestKind.qemu,
      running: false,
      cpu: VirtHwCpu(sockets: 1, cores: 2),
      memory: VirtHwMemory(mib: 1024, balloon: true, minMib: 512),
      limits: VirtHwLimits(hostCpus: 8, hostMemoryBytes: 16 << 30),
    );
    final changes = <VirtHwChange>[];
    await pumpCpuMem(
      tester,
      hw: hw,
      hostKind: VirtHostKind.pve,
      guest: _qemuGuest,
      changes: changes,
    );

    // Step memory down from 1024 MiB -> 768 MiB (256 MiB step at 1024).
    await tester.tap(find.byKey(const ValueKey('hw:step:memory:dec')));
    await tester.pump();
    expect(find.text('768 MiB'), findsOneWidget);

    // Toggle virtio-balloon off (minMib -> 0).
    await tester.ensureVisible(find.byKey(const ValueKey('hw:toggle:balloon')));
    await tester.tap(find.byKey(const ValueKey('hw:toggle:balloon')));
    await tester.pump();

    await tester.ensureVisible(find.byKey(const ValueKey('hw:memory:save')));
    await tester.tap(find.byKey(const ValueKey('hw:memory:save')));
    await tester.pump();

    expect(changes, hasLength(1));
    final memChange = changes.single as VirtHwSetMemory;
    expect(memChange.mib, 768);
    expect(memChange.minMib, 0);
  });

  testWidgets('libvirt memGroup uses balloon stepper instead of toggle', (
    tester,
  ) async {
    const hw = VirtHardware(
      kind: VirtGuestKind.qemu,
      running: false,
      cpu: VirtHwCpu(sockets: 1, cores: 2),
      memory: VirtHwMemory(mib: 2048, balloon: true),
      limits: VirtHwLimits(hostCpus: 8, hostMemoryBytes: 16 << 30),
    );
    final changes = <VirtHwChange>[];
    await pumpCpuMem(
      tester,
      hw: hw,
      hostKind: VirtHostKind.libvirt,
      guest: _qemuGuest,
      changes: changes,
    );

    expect(find.byKey(const ValueKey('hw:toggle:balloon')), findsNothing);
    expect(find.byKey(const ValueKey('hw:step:balloon:dec')), findsOneWidget);

    await tester.ensureVisible(find.byKey(const ValueKey('hw:step:balloon:dec')));
    await tester.tap(find.byKey(const ValueKey('hw:step:balloon:dec')));
    await tester.pump();

    await tester.ensureVisible(find.byKey(const ValueKey('hw:memory:save')));
    await tester.tap(find.byKey(const ValueKey('hw:memory:save')));
    await tester.pump();

    expect(changes, hasLength(1));
    final memChange = changes.single as VirtHwSetMemory;
    expect(memChange.mib, 2048);
    expect(memChange.minMib, 1792);
  });

  testWidgets('LXC shows single cores stepper and swap stepper', (
    tester,
  ) async {
    const hw = VirtHardware(
      kind: VirtGuestKind.lxc,
      running: false,
      cpu: VirtHwCpu(sockets: 1, cores: 2),
      memory: VirtHwMemory(mib: 1024, swapMib: 512),
      limits: VirtHwLimits(hostCpus: 8, hostMemoryBytes: 16 << 30),
    );
    final changes = <VirtHwChange>[];
    await pumpCpuMem(
      tester,
      hw: hw,
      hostKind: VirtHostKind.pve,
      guest: _lxcGuest,
      changes: changes,
    );

    // LXC omits sockets/online/topology.
    expect(find.byKey(const ValueKey('hw:step:sockets:inc')), findsNothing);
    expect(find.byKey(const ValueKey('hw:step:cores:inc')), findsOneWidget);
    expect(find.byKey(const ValueKey('hw:step:swap:inc')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('hw:step:swap:inc')));
    await tester.pump();

    await tester.ensureVisible(find.byKey(const ValueKey('hw:memory:save')));
    await tester.tap(find.byKey(const ValueKey('hw:memory:save')));
    await tester.pump();

    expect(changes, hasLength(1));
    final memChange = changes.single as VirtHwSetMemory;
    expect(memChange.swapMib, 1024);
  });
}
