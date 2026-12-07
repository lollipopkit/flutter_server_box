import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/virt/virt.dart';
import 'package:server_box/data/model/virt/virt_hardware.dart';
import 'package:server_box/data/model/virt/virt_manage.dart';
import 'package:server_box/data/model/virt/virt_resources.dart';
import 'package:server_box/data/provider/virt/virt.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/virt/edit_pane.dart';
import 'package:server_box/view/page/virt/storage_volumes.dart';

import '../../helpers/rust_lib_helper.dart';
import '../../helpers/test_db.dart';

const _serverId = 'srv-pool-vols';

const _guest = VirtGuest(
  id: 'qemu/100',
  name: 'vm-alpha',
  kind: VirtGuestKind.qemu,
  state: VirtGuestState.stopped,
  vmid: 100,
  node: 'pve1',
);

const _guestHw = VirtHardware(
  kind: VirtGuestKind.qemu,
  running: false,
  cpu: VirtHwCpu(sockets: 1, cores: 2),
  memory: VirtHwMemory(mib: 2048),
  disks: [
    VirtHwDisk(key: 'ide0', kind: VirtHwDiskKind.cdrom, cloudInit: true),
    VirtHwDisk(key: 'ide2', kind: VirtHwDiskKind.cdrom),
  ],
  revision: 'r1',
);

class _FakeVolumesHost extends VirtHostNotifier {
  _FakeVolumesHost({
    this.hostKind = VirtHostKind.libvirt,
    this.uploads = const {},
    this.vmid = 105,
  });

  final VirtHostKind hostKind;
  final Map<String, VirtUploadProgress> uploads;
  final int? vmid;

  final hwChanges = <VirtHwChange>[];
  final cancelledUploads = <String>[];

  @override
  VirtHostState build(String serverId) => VirtHostState(
    serverId: serverId,
    kind: hostKind,
    uploads: uploads,
    data: VirtSnapshot(
      host: VirtHost(serverId: _serverId, kind: hostKind),
      guests: const [_guest],
      capabilities: const VirtCapabilities(
        storageEdit: true,
        volumeResize: true,
        volumeClone: true,
        upload: true,
      ),
    ),
  );

  @override
  Future<int?> nextVmid() async => vmid;

  @override
  void cancelUpload(String poolId) {
    cancelledUploads.add(poolId);
  }

  @override
  Future<VirtHardware> hardware(String guestId) async => _guestHw;

  @override
  Future<VirtHwOutcome> changeHardware(
    String guestId,
    VirtHardware base,
    VirtHwChange change,
  ) async {
    hwChanges.add(change);
    return const VirtHwOutcome();
  }
}

class _VolumesHarness extends ConsumerStatefulWidget {
  const _VolumesHarness({
    required this.pool,
    required this.vols,
    required this.caps,
    required this.isPve,
    required this.onManage,
  });

  final VirtStoragePool pool;
  final AsyncValue<List<VirtVolume>> vols;
  final VirtCapabilities caps;
  final bool isPve;
  final Future<bool> Function(VirtResourceChange change) onManage;

  @override
  ConsumerState<_VolumesHarness> createState() => _VolumesHarnessState();
}

class _VolumesHarnessState extends ConsumerState<_VolumesHarness>
    with VirtPaneRows<_VolumesHarness>, VirtPoolVolumesMixin<_VolumesHarness> {
  @override
  String get poolServerId => _serverId;

  @override
  bool get poolIsPve => widget.isPve;

  @override
  VirtHostNotifier get poolNotifier =>
      ref.read(virtHostProvider(_serverId).notifier);

  @override
  List<VirtGuestRef> poolVolumeUsers(VirtHostState host, VirtVolume v) => v.users;

  @override
  Future<bool> managePool(VirtResourceChange change, {bool quiet = false}) =>
      widget.onManage(change);

  @override
  void dispose() {
    disposeVolumeDraft();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final host = ref.watch(virtHostProvider(_serverId));
    ref.watch(virtVolumesProvider(_serverId, widget.pool.id));
    return buildPaneGroups([
      volumesGroup(widget.pool, widget.vols, host, widget.caps, false),
    ], onRefresh: () async {});
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(initRustLibForTest);
  setUp(openTestDb);
  tearDown(closeTestDb);

  Future<void> pumpVolumes(
    WidgetTester tester, {
    required _FakeVolumesHost host,
    required VirtStoragePool pool,
    required AsyncValue<List<VirtVolume>> vols,
    VirtCapabilities caps = const VirtCapabilities(
      storageEdit: true,
      volumeResize: true,
      volumeClone: true,
      upload: true,
    ),
    bool isPve = false,
    Future<bool> Function(VirtResourceChange)? onManage,
    List<VirtVolume>? providerVols,
  }) async {
    tester.view.physicalSize = const Size(1100, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          virtHostProvider(_serverId).overrideWith(() => host),
          virtVolumesProvider(_serverId, pool.id).overrideWith(
            (ref) async => providerVols ?? vols.value ?? const [],
          ),
          virtHardwareProvider(_serverId, _guest.id).overrideWith(
            (ref) async => _guestHw,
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
                body: _VolumesHarness(
                  pool: pool,
                  vols: vols,
                  caps: caps,
                  isPve: isPve,
                  onManage: onManage ?? (_) async => true,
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

  testWidgets('renders inactive pool, empty pool, and upload progress with cancel', (
    tester,
  ) async {
    const inactivePool = VirtStoragePool(
      id: 'default',
      name: 'default',
      type: 'dir',
      active: false,
    );
    await pumpVolumes(
      tester,
      host: _FakeVolumesHost(),
      pool: inactivePool,
      vols: const AsyncData([]),
    );
    expect(find.text(app_locale.l10n.virtPoolInactive), findsOneWidget);

    // Active pool with active upload progress
    const activePool = VirtStoragePool(
      id: 'default',
      name: 'default',
      type: 'dir',
      active: true,
    );
    final host = _FakeVolumesHost(
      uploads: const {
        'default': VirtUploadProgress(
          name: 'debian.iso',
          size: 1000,
          sent: 500,
        ),
      },
    );
    await pumpVolumes(
      tester,
      host: host,
      pool: activePool,
      vols: const AsyncData([]),
    );
    expect(find.byKey(const ValueKey('pool:upload:progress')), findsOneWidget);
    expect(find.text('debian.iso'), findsOneWidget);
    expect(find.text(app_locale.l10n.virtVolNone), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('pool:upload:cancel')));
    await tester.pump();
    expect(host.cancelledUploads, ['default']);
  });

  testWidgets('new volume form steps size, prefills PVE VMID, and dispatches VirtVolumeCreate', (
    tester,
  ) async {
    final managed = <VirtResourceChange>[];
    const pool = VirtStoragePool(
      id: 'pve1/local-lvm',
      name: 'local-lvm',
      type: 'lvmthin',
      node: 'pve1',
      active: true,
    );
    final host = _FakeVolumesHost(hostKind: VirtHostKind.pve, vmid: 105);
    final inventory = <VirtVolume>[];
    final volsNotifier = ValueNotifier<AsyncValue<List<VirtVolume>>>(
      const AsyncData([]),
    );
    addTearDown(volsNotifier.dispose);

    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          virtHostProvider(_serverId).overrideWith(() => host),
          virtVolumesProvider(_serverId, pool.id).overrideWith(
            (ref) async => List<VirtVolume>.of(inventory),
          ),
          virtHardwareProvider(_serverId, _guest.id).overrideWith(
            (ref) async => _guestHw,
          ),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: app_locale.appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Consumer(
            builder: (context, ref, _) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              return Scaffold(
                body: ValueListenableBuilder<AsyncValue<List<VirtVolume>>>(
                  valueListenable: volsNotifier,
                  builder: (_, vols, _) => _VolumesHarness(
                    pool: pool,
                    vols: vols,
                    caps: const VirtCapabilities(
                      storageEdit: true,
                      volumeResize: true,
                      volumeClone: true,
                      upload: true,
                    ),
                    isPve: true,
                    onManage: (c) async {
                      managed.add(c);
                      if (c is VirtVolumeCreate) {
                        final added = VirtVolume(
                          id: 'local-lvm:${c.name}',
                          name: c.name,
                          capacity: c.gib << 30,
                          format: 'raw',
                        );
                        inventory.add(added);
                        ref.invalidate(virtVolumesProvider(_serverId, pool.id));
                        volsNotifier.value = AsyncData(List.of(inventory));
                      }
                      return true;
                    },
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    await tester.tap(find.byKey(const ValueKey('pool:vol:new:empty')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final nameInput = tester.widget<Input>(find.byKey(const ValueKey('pool:vol:name')));
    expect(nameInput.controller?.text, 'vm-105-disk-0');
    expect(find.text(app_locale.l10n.virtVolPveName), findsOneWidget);

    // Step size up: 20 GiB -> 30 GiB
    await tester.tap(find.byKey(const ValueKey('hw:step:pool:vol:size:inc')));
    await tester.pump();
    expect(find.text('30 GiB'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('pool:vol:create')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(managed.single, isA<VirtVolumeCreate>());
    final created = managed.single as VirtVolumeCreate;
    expect(created.name, 'vm-105-disk-0');
    expect(created.gib, 30);

    // Created volume is automatically expanded so its details appear without another tap.
    expect(find.text('vm-105-disk-0'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('pool:vol:vm-105-disk-0:delete')),
      findsOneWidget,
    );
  });

  testWidgets('volume rows support resize, clone, delete, attach disk, and insert ISO', (
    tester,
  ) async {
    final managed = <VirtResourceChange>[];
    const pool = VirtStoragePool(
      id: 'default',
      name: 'default',
      type: 'dir',
      active: true,
    );
    const diskVol = VirtVolume(
      id: 'v-disk',
      name: 'data.qcow2',
      path: '/var/lib/libvirt/images/data.qcow2',
      format: 'qcow2',
      capacity: 16 << 30,
      allocation: 4 << 30,
    );
    const existingClone = VirtVolume(
      id: 'v-clone',
      name: 'data-clone.qcow2',
      capacity: 16 << 30,
    );
    const isoVol = VirtVolume(
      id: 'v-iso',
      name: 'ubuntu.iso',
      content: 'iso',
      capacity: 2 << 30,
    );
    const baseVol = VirtVolume(
      id: 'v-base',
      name: 'base.qcow2',
      capacity: 10 << 30,
      backs: ['/var/lib/libvirt/images/child.qcow2'],
    );
    const vols = [diskVol, existingClone, isoVol, baseVol];
    final host = _FakeVolumesHost(hostKind: VirtHostKind.libvirt);

    await pumpVolumes(
      tester,
      host: host,
      pool: pool,
      vols: const AsyncData(vols),
      onManage: (c) async {
        managed.add(c);
        return true;
      },
    );

    // Open disk volume
    await tester.tap(find.byKey(const ValueKey('hw:disc:vol:v-disk')));
    await tester.pump();

    // Grow disk volume by 8 GiB
    await tester.tap(find.byKey(const ValueKey('hw:step:vol:data.qcow2:size:inc')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('pool:vol:data.qcow2:grow')));
    await tester.pump();
    expect(managed.last, isA<VirtVolumeResize>());
    expect((managed.last as VirtVolumeResize).bytes, 24 << 30);

    // Clone skips existing data-clone.qcow2 and picks data-clone-2.qcow2
    await tester.ensureVisible(find.byKey(const ValueKey('pool:vol:data.qcow2:clone')));
    await tester.tap(find.byKey(const ValueKey('pool:vol:data.qcow2:clone')));
    await tester.pump();
    expect(managed.last, isA<VirtVolumeClone>());
    expect((managed.last as VirtVolumeClone).name, 'data-clone-2.qcow2');

    // Attach disk to guest
    await tester.ensureVisible(find.byKey(const ValueKey('pool:vol:data.qcow2:attach')));
    await tester.tap(find.byKey(const ValueKey('pool:vol:data.qcow2:attach')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(host.hwChanges.last, isA<VirtHwAttachVolume>());

    // Delete volume via confirmation sheet
    await tester.ensureVisible(find.byKey(const ValueKey('pool:vol:data.qcow2:delete')));
    await tester.tap(find.byKey(const ValueKey('pool:vol:data.qcow2:delete')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.tap(find.text(libL10n.ok));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(managed.last, isA<VirtVolumeDelete>());

    // Open ISO volume and insert into guest CD-ROM
    await tester.ensureVisible(find.byKey(const ValueKey('hw:disc:vol:v-iso')));
    await tester.tap(find.byKey(const ValueKey('hw:disc:vol:v-iso')));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const ValueKey('pool:vol:ubuntu.iso:insert')));
    await tester.tap(find.byKey(const ValueKey('pool:vol:ubuntu.iso:insert')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(host.hwChanges.last, isA<VirtHwSetMedia>());
    expect((host.hwChanges.last as VirtHwSetMedia).key, 'ide2');

    // Open base volume: shows base note
    await tester.ensureVisible(find.byKey(const ValueKey('hw:disc:vol:v-base')));
    await tester.tap(find.byKey(const ValueKey('hw:disc:vol:v-base')));
    await tester.pump();
    expect(find.text(app_locale.l10n.virtVolIsBase), findsOneWidget);
  });
}
