import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/virt/virt.dart';
import 'package:server_box/data/model/virt/virt_create.dart';
import 'package:server_box/data/model/virt/virt_hardware.dart';
import 'package:server_box/data/model/virt/virt_resources.dart';
import 'package:server_box/data/provider/virt/virt.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/virt/settings.dart';

import '../../helpers/rust_lib_helper.dart';
import '../../helpers/test_db.dart';

const _serverId = 'srv-set';

VirtGuest _guest({
  String id = 'qemu/100',
  String name = 'web-01',
  VirtGuestState state = VirtGuestState.stopped,
  bool template = false,
}) => VirtGuest(
  id: id,
  name: name,
  kind: VirtGuestKind.qemu,
  state: state,
  vmid: 100,
  node: 'pve',
  template: template,
);

const _baseHw = VirtHardware(
  kind: VirtGuestKind.qemu,
  running: false,
  cpu: VirtHwCpu(sockets: 1, cores: 2),
  memory: VirtHwMemory(mib: 2048),
  disks: [
    VirtHwDisk(
      key: 'scsi0',
      kind: VirtHwDiskKind.disk,
      source: 'local-lvm:vm-100-disk-0',
      storage: 'local-lvm',
    ),
    VirtHwDisk(
      key: 'ide2',
      kind: VirtHwDiskKind.cdrom,
      cloudInit: true,
    ),
  ],
  autostart: true,
  protection: false,
  name: 'web-01',
  description: 'initial note',
  revision: 'rev-1',
  pending: [
    VirtPendingField(key: 'description', current: 'old', pending: 'initial note'),
  ],
);

const _baseCi = VirtCloudInitState(
  user: 'ubuntu',
  sshKeys: ['ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAITest user@host'],
  passwordSet: true,
  network: true,
  foreign: true,
  revision: 'ci-1',
);

class _FakeSettingsHost extends VirtHostNotifier {
  final VirtHardware hw = _baseHw;
  final VirtCloudInitState ci = _baseCi;
  final List<VirtGuest> guests = const [];

  final hwChanges = <VirtHwChange>[];
  final ciEdits = <VirtCloudInitEdit>[];
  final cloneRequests = <VirtCloneRequest>[];
  var madeTemplate = false;

  @override
  VirtHostState build(String serverId) => VirtHostState(
    serverId: serverId,
    kind: VirtHostKind.pve,
    data: VirtSnapshot(
      host: const VirtHost(
        serverId: _serverId,
        kind: VirtHostKind.pve,
        nodes: [VirtNode(name: 'pve')],
      ),
      guests: guests,
      capabilities: const VirtCapabilities(
        hardware: true,
        hardwareRevert: true,
        clone: true,
        cloneTarget: true,
        template: true,
        create: true,
      ),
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
    hwChanges.add(change);
    return const VirtHwOutcome();
  }

  @override
  Future<VirtCloudInitState> cloudInit(String guestId) async => ci;

  @override
  Future<void> setCloudInit(
    String guestId,
    VirtCloudInitState base,
    VirtCloudInitEdit edit,
  ) async {
    ciEdits.add(edit);
  }

  @override
  Future<List<VirtStoragePool>> storagePools() async => const [
    VirtStoragePool(
      id: 'pve/local-lvm',
      name: 'local-lvm',
      node: 'pve',
      type: 'lvmthin',
      content: ['images'],
    ),
  ];

  @override
  Future<String> clone(String guestId, VirtCloneRequest request) async {
    cloneRequests.add(request);
    return 'qemu/150';
  }

  @override
  Future<void> makeTemplate(String guestId) async {
    madeTemplate = true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(initRustLibForTest);
  setUp(openTestDb);
  tearDown(closeTestDb);

  Future<void> pumpSettings(
    WidgetTester tester, {
    required _FakeSettingsHost host,
    VirtGuest? guest,
    VirtCapabilities caps = const VirtCapabilities(
      hardware: true,
      hardwareRevert: true,
      clone: true,
      cloneTarget: true,
      template: true,
      create: true,
    ),
    Future<void> Function({required bool removeDisks})? onDelete,
    ValueChanged<String>? onCloned,
  }) async {
    tester.view.physicalSize = const Size(1100, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          virtHostProvider(_serverId).overrideWith(() => host),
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
                body: VirtSettingsView(
                  serverId: _serverId,
                  guest: guest ?? _guest(),
                  caps: caps,
                  onDelete: onDelete ?? ({required removeDisks}) async {},
                  onCloned: onCloned ?? (_) {},
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  testWidgets('edits general name, description, autostart, and protection', (
    tester,
  ) async {
    final host = _FakeSettingsHost();
    await pumpSettings(tester, host: host);

    // Edit name and save
    await tester.enterText(find.byKey(const ValueKey('set:name')), 'web-02');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('set:name:save')));
    await tester.pump();

    expect(
      host.hwChanges.whereType<VirtHwSetName>().single.name,
      'web-02',
    );

    // Toggle autostart
    await tester.tap(find.byKey(const ValueKey('hw:toggle:autostart')));
    await tester.pump();
    expect(
      host.hwChanges.whereType<VirtHwSetAutostart>().single.on,
      isFalse,
    );

    // Toggle protection
    await tester.tap(find.byKey(const ValueKey('hw:toggle:protection')));
    await tester.pump();
    expect(
      host.hwChanges.whereType<VirtHwSetProtection>().single.on,
      isTrue,
    );

    // Pending settings row with revert button is visible
    expect(find.byKey(const ValueKey('hw:pending:description')), findsOneWidget);
    expect(find.byKey(const ValueKey('hw:revert:description')), findsOneWidget);
  });

  testWidgets('cloud-init group shows foreign callout and saves user edit', (
    tester,
  ) async {
    final host = _FakeSettingsHost();
    await pumpSettings(tester, host: host);

    expect(find.byKey(const ValueKey('ci:foreign')), findsOneWidget);
    expect(find.byKey(const ValueKey('ci:user')), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('ci:user')), 'admin');
    await tester.pump();

    await tester.ensureVisible(find.byKey(const ValueKey('ci:save')));
    await tester.tap(find.byKey(const ValueKey('ci:save')));
    await tester.pump();

    expect(host.ciEdits.length, 1);
    expect(host.ciEdits.single.values.user, 'admin');
  });

  testWidgets('template conversion confirms via sheet and calls makeTemplate', (
    tester,
  ) async {
    final host = _FakeSettingsHost();
    await pumpSettings(tester, host: host);

    await tester.ensureVisible(find.byKey(const ValueKey('template:go')));
    await tester.tap(find.byKey(const ValueKey('template:go')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(
      find.text(app_locale.l10n.virtToTemplateConfirm('web-01')),
      findsOneWidget,
    );
    await tester.tap(find.text(libL10n.ok));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(host.madeTemplate, isTrue);
  });

  testWidgets('clone group submits clone request and invokes onCloned', (
    tester,
  ) async {
    final host = _FakeSettingsHost();
    final clonedIds = <String>[];
    await pumpSettings(tester, host: host, onCloned: clonedIds.add);

    await tester.ensureVisible(find.byKey(const ValueKey('clone:go')));
    await tester.tap(find.byKey(const ValueKey('clone:go')));
    await tester.pump();

    expect(host.cloneRequests.length, 1);
    expect(host.cloneRequests.single.name, 'web-01-clone');
    expect(host.cloneRequests.single.full, isTrue);
    expect(clonedIds, ['qemu/150']);
  });

  testWidgets('delete group requires two presses and invokes onDelete', (
    tester,
  ) async {
    final host = _FakeSettingsHost();
    bool? removedDisks;
    await pumpSettings(
      tester,
      host: host,
      onDelete: ({required removeDisks}) async => removedDisks = removeDisks,
    );

    await tester.ensureVisible(find.byKey(const ValueKey('delete:go')));
    // First tap shows confirmation callout
    await tester.tap(find.byKey(const ValueKey('delete:go')));
    await tester.pump();

    expect(find.byKey(const ValueKey('delete:callout')), findsOneWidget);
    expect(removedDisks, isNull);

    // Second tap executes delete
    await tester.tap(find.byKey(const ValueKey('delete:go')));
    await tester.pump();

    expect(removedDisks, isTrue);
  });
}
