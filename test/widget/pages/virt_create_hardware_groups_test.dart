import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/virt/virt.dart';
import 'package:server_box/data/model/virt/virt_create.dart';
import 'package:server_box/data/model/virt/virt_resources.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/generated/l10n/l10n_en.dart';
import 'package:server_box/view/page/virt/create_hardware_groups.dart';
import 'package:server_box/view/page/virt/edit_pane.dart';

class _PaneHost extends StatefulWidget {
  const _PaneHost({required this.buildGroup});

  final VirtPaneGroup Function(VirtPaneRows<StatefulWidget> pane) buildGroup;

  @override
  State<_PaneHost> createState() => _PaneHostState();
}

class _PaneHostState extends State<_PaneHost> with VirtPaneRows<_PaneHost> {
  @override
  Widget build(BuildContext context) {
    return buildPaneGroups(
      [widget.buildGroup(this)],
      onRefresh: () async {},
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const pool = VirtStoragePool(
    id: 'local-lvm',
    name: 'local-lvm',
    type: 'lvmthin',
    available: 64 << 30,
    content: ['images', 'rootdir'],
  );

  const net = VirtNetwork(
    id: 'virbr0',
    name: 'default',
    mode: 'isolated',
    bridge: 'virbr0',
    cidrs: ['192.168.122.1/24'],
  );

  const validSpec = VirtCreateSpec(
    kind: VirtGuestKind.qemu,
    name: 'web-01',
    node: 'pve1',
    vmid: 100,
    cores: 2,
    memoryMiB: 2048,
    storage: pool,
    diskGiB: 16,
  );

  Future<void> pumpGroup(
    WidgetTester tester,
    VirtPaneGroup Function(VirtPaneRows<StatefulWidget> pane) buildGroup,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: app_locale.appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) {
            app_locale.l10n = AppLocalizations.of(context)!;
            context.setLibL10n();
            return Scaffold(body: _PaneHost(buildGroup: buildGroup));
          },
        ),
      ),
    );
    await tester.pump();
  }

  group('pure helpers', () {
    setUp(() {
      app_locale.l10n = AppLocalizationsEn();
    });

    test('virtCreateHostname uses typed hostname or sanitized guest name', () {
      expect(
        virtCreateHostname(
          hostnameTyped: true,
          typedHostname: '  custom-host  ',
          guestName: 'ignored_name',
        ),
        'custom-host',
      );
      expect(
        virtCreateHostname(
          hostnameTyped: false,
          typedHostname: 'ignored',
          guestName: '  web_01.prod  ',
        ),
        'web-01-prod',
      );
    });

    test('buildVirtCreateCloudInit handles static, DHCP, PVE, and no-NIC modes', () {
      final staticCi = buildVirtCreateCloudInit(
        pve: false,
        withNic: true,
        isStatic: true,
        user: ' debian ',
        password: 'secret',
        sshKeys: 'ssh-ed25519 AAAA',
        hostname: 'web-01',
        address: ' 10.0.0.5/24 ',
        gateway: ' 10.0.0.1 ',
        dns: '1.1.1.1, 9.9.9.9',
        searchDomains: 'lab.local  corp.local',
      );
      expect(staticCi.user, 'debian');
      expect(staticCi.password, 'secret');
      expect(staticCi.hostname, 'web-01');
      expect(staticCi.address, '10.0.0.5/24');
      expect(staticCi.gateway, '10.0.0.1');
      expect(staticCi.dns, ['1.1.1.1', '9.9.9.9']);
      expect(staticCi.searchDomains, ['lab.local', 'corp.local']);

      final pveNoNic = buildVirtCreateCloudInit(
        pve: true,
        withNic: false,
        isStatic: true,
        user: 'ubuntu',
        password: '',
        sshKeys: '',
        hostname: 'ignored',
        address: '10.0.0.5/24',
        gateway: '10.0.0.1',
        dns: '1.1.1.1',
        searchDomains: 'lab.local',
      );
      expect(pveNoNic.password, isNull);
      expect(pveNoNic.hostname, isNull);
      expect(pveNoNic.address, isNull);
      expect(pveNoNic.gateway, isNull);
      expect(pveNoNic.dns, isEmpty);
      expect(pveNoNic.searchDomains, isEmpty);

      final dhcpCi = buildVirtCreateCloudInit(
        pve: false,
        withNic: true,
        isStatic: false,
        user: 'debian',
        password: '',
        sshKeys: '',
        hostname: 'web-dhcp',
        address: '10.0.0.5/24',
        gateway: '10.0.0.1',
        dns: '1.1.1.1, 9.9.9.9',
        searchDomains: 'lab.local',
      );
      expect(dhcpCi.address, isNull);
      expect(dhcpCi.gateway, isNull);
      expect(dhcpCi.dns, ['1.1.1.1', '9.9.9.9']);
      expect(dhcpCi.searchDomains, ['lab.local']);
    });

    test('resolveVirtCreateIssue checks storage and image before spec validation', () {
      expect(
        resolveVirtCreateIssue(
          spec: null,
          fromImage: false,
          image: null,
          host: VirtHostKind.pve,
          guests: const [],
          nodes: const [],
          pools: const [],
          networks: const [],
          options: const VirtCreateOptions(),
        ),
        VirtCreateIssue.storage,
      );
      expect(
        resolveVirtCreateIssue(
          spec: validSpec,
          fromImage: true,
          image: null,
          host: VirtHostKind.pve,
          guests: const [],
          nodes: const [],
          pools: const [pool],
          networks: const [],
          options: const VirtCreateOptions(),
        ),
        VirtCreateIssue.image,
      );
    });

    test('virtCreateGroupOk maps issue categories to section dots', () {
      expect(
        virtCreateGroupOk(null),
        (generalOk: true, systemOk: true, ciOk: true),
      );
      expect(
        virtCreateGroupOk(VirtCreateIssue.vmidTaken),
        (generalOk: false, systemOk: true, ciOk: true),
      );
      expect(
        virtCreateGroupOk(VirtCreateIssue.image),
        (generalOk: true, systemOk: false, ciOk: true),
      );
      expect(
        virtCreateGroupOk(VirtCreateIssue.ciAddress),
        (generalOk: true, systemOk: true, ciOk: false),
      );
      expect(
        virtCreateGroupOk(VirtCreateIssue.sshKeys),
        (generalOk: true, systemOk: true, ciOk: false),
      );
    });

    testWidgets('reportVirtGuestCreated emits success notification on clean create', (
      tester,
    ) async {
      addTearDown(Toast.dismissAll);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: app_locale.appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (_, child) => ToastHost(child: child ?? const SizedBox()),
          home: Builder(
            builder: (context) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              return const Scaffold(body: SizedBox.shrink());
            },
          ),
        ),
      );
      await tester.pump();

      reportVirtGuestCreated(validSpec, const VirtCreated(id: 'qemu/100'));
      await tester.pump();
      expect(find.text(app_locale.l10n.virtCreated(validSpec.name)), findsOneWidget);
      expect(find.text(app_locale.l10n.virtCreatedNotStarted(validSpec.name)), findsNothing);
    });

    testWidgets('reportVirtGuestCreated emits warning with start error and kept disk size', (
      tester,
    ) async {
      addTearDown(Toast.dismissAll);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: app_locale.appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (_, child) => ToastHost(child: child ?? const SizedBox()),
          home: Builder(
            builder: (context) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              return const Scaffold(body: SizedBox.shrink());
            },
          ),
        ),
      );
      await tester.pump();

      reportVirtGuestCreated(
        validSpec,
        const VirtCreated(
          id: 'qemu/100',
          startError: 'failed to start',
          diskKeptBytes: 20 << 30,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text(app_locale.l10n.virtCreatedNotStarted(validSpec.name)), findsOneWidget);
      await tester.tap(find.byIcon(Icons.keyboard_arrow_down));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('failed to start'), findsOneWidget);
      expect(find.textContaining((20 << 30).bytes2Str), findsOneWidget);
    });
  });

  group('buildVirtCreateGeneralGroup', () {
    testWidgets('renders PVE kind choices, VMID stepper, nodes, and error states', (
      tester,
    ) async {
      final nameCtrl = TextEditingController(text: 'bad name');
      addTearDown(nameCtrl.dispose);

      VirtGuestKind? selectedKind;
      int? changedVmid;
      String? selectedNode;

      await pumpGroup(
        tester,
        (pane) => buildVirtCreateGeneralGroup(
          pane: pane,
          host: VirtHostKind.pve,
          kind: VirtGuestKind.qemu,
          lxcCapable: true,
          serverName: 'pve-box',
          nameController: nameCtrl,
          vmid: 105,
          issue: VirtCreateIssue.vmidTaken,
          node: 'pve1',
          nodes: const [
            VirtNode(name: 'pve1'),
            VirtNode(name: 'pve2'),
          ],
          ok: false,
          onSelectKind: (k) => selectedKind = k,
          onNameChanged: () {},
          onVmidChanged: (v) => changedVmid = v,
          onSelectNode: (n) => selectedNode = n,
        ),
      );

      expect(find.text(app_locale.l10n.virtCreateVmidTaken), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('create:kind:lxc')));
      await tester.pump();
      expect(selectedKind, VirtGuestKind.lxc);

      await tester.tap(find.byKey(const ValueKey('hw:step:create-vmid:inc')));
      await tester.pump();
      expect(changedVmid, 106);

      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('hw:seg:create:node')),
          matching: find.text('pve2'),
        ),
      );
      await tester.pump();
      expect(selectedNode, 'pve2');
    });
  });

  group('buildVirtCreateLoginGroup & buildVirtCreateResourcesGroup', () {
    testWidgets('renders login inputs with password/key errors', (tester) async {
      final pwdCtrl = TextEditingController();
      final keysCtrl = TextEditingController();
      addTearDown(() {
        pwdCtrl.dispose();
        keysCtrl.dispose();
      });

      var changed = 0;
      await pumpGroup(
        tester,
        (pane) => buildVirtCreateLoginGroup(
          pane: pane,
          passwordController: pwdCtrl,
          keysController: keysCtrl,
          issue: VirtCreateIssue.sshKeys,
          onChanged: () => changed++,
        ),
      );

      expect(find.text(app_locale.l10n.virtCreateSshKeysInvalid), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('create:password')), '123456');
      await tester.pump();
      expect(changed, greaterThan(0));
    });

    testWidgets('steps cores and memory and shows cores invalid message', (
      tester,
    ) async {
      int? newCores;
      int? newMemIdx;
      await pumpGroup(
        tester,
        (pane) => buildVirtCreateResourcesGroup(
          pane: pane,
          kind: VirtGuestKind.qemu,
          cores: 2,
          memoryIndex: 4,
          issue: VirtCreateIssue.cores,
          onStepCores: (d) => newCores = 2 + d,
          onStepMemory: (d) => newMemIdx = 4 + d,
        ),
      );

      expect(find.text(app_locale.l10n.virtCreateCoresInvalid), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('hw:step:create-cores:inc')));
      await tester.pump();
      expect(newCores, 3);
      await tester.tap(find.byKey(const ValueKey('hw:step:create-memory:dec')));
      await tester.pump();
      expect(newMemIdx, 3);
    });
  });

  group('buildVirtCreateStorageGroup, NetworkGroup & ConfirmGroup', () {
    testWidgets('renders storage choices, disk stepper floor, and bus selector', (
      tester,
    ) async {
      VirtStoragePool? pickedPool;
      int? nextDiskIdx;
      String? pickedBus;

      await pumpGroup(
        tester,
        (pane) => buildVirtCreateStorageGroup(
          pane: pane,
          kind: VirtGuestKind.qemu,
          isPve: true,
          disks: const [pool],
          storage: pool,
          diskIndex: 4, // 8 GiB
          bus: 'scsi',
          options: const VirtCreateOptions(buses: ['scsi', 'virtio']),
          issue: null,
          minBytes: 8 << 30, // prevents stepping down below 8 GiB
          onSelectStorage: (p) => pickedPool = p,
          onStepDisk: (d) => nextDiskIdx = 4 + d,
          onSelectBus: (b) => pickedBus = b,
        ),
      );

      await tester.tap(find.byKey(const ValueKey('create:storage:local-lvm')));
      await tester.pump();
      expect(pickedPool, pool);

      // Decrement is blocked by minBytes floor.
      await tester.tap(find.byKey(const ValueKey('hw:step:create-disk:dec')));
      await tester.pump();
      expect(nextDiskIdx, isNull);

      await tester.tap(find.byKey(const ValueKey('hw:step:create-disk:inc')));
      await tester.pump();
      expect(nextDiskIdx, 5);

      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('hw:seg:create:bus')),
          matching: find.text('virtio'),
        ),
      );
      await tester.pump();
      expect(pickedBus, 'virtio');
    });

    testWidgets('renders network choices, NIC model, and isolated tip', (
      tester,
    ) async {
      var nonePicked = false;
      String? pickedModel;

      await pumpGroup(
        tester,
        (pane) => buildVirtCreateNetworkGroup(
          pane: pane,
          kind: VirtGuestKind.qemu,
          nets: const [net],
          network: net,
          model: 'virtio',
          options: const VirtCreateOptions(nicModels: ['virtio', 'e1000']),
          onSelectNone: () => nonePicked = true,
          onSelectNetwork: (_) {},
          onSelectNicModel: (m) => pickedModel = m,
        ),
      );

      expect(find.text(app_locale.l10n.virtNetIsolatedTip), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('create:network:none')));
      await tester.pump();
      expect(nonePicked, isTrue);

      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('hw:seg:create:model')),
          matching: find.text('e1000'),
        ),
      );
      await tester.pump();
      expect(pickedModel, 'e1000');
    });

    testWidgets('confirm group submits when ready and disables when issue exists', (
      tester,
    ) async {
      VirtCreateSpec? submitted;
      var cancelled = false;
      bool? startToggled;

      await pumpGroup(
        tester,
        (pane) => buildVirtCreateConfirmGroup(
          pane: pane,
          host: VirtHostKind.pve,
          kind: VirtGuestKind.qemu,
          serverName: 'pve1',
          start: false,
          busy: false,
          spec: validSpec,
          issue: null,
          onStartChanged: (v) => startToggled = v,
          onCancel: () => cancelled = true,
          onSubmit: (s) => submitted = s,
        ),
      );

      await tester.tap(find.byKey(const ValueKey('hw:toggle:create:start')));
      await tester.pump();
      expect(startToggled, isTrue);

      await tester.tap(find.byKey(const ValueKey('create:submit')));
      await tester.pump();
      expect(submitted, validSpec);

      await tester.tap(find.text(libL10n.cancel));
      await tester.pump();
      expect(cancelled, isTrue);

      // When an issue is present, note is shown and submit is disabled.
      submitted = null;
      await pumpGroup(
        tester,
        (pane) => buildVirtCreateConfirmGroup(
          pane: pane,
          host: VirtHostKind.pve,
          kind: VirtGuestKind.lxc,
          serverName: 'pve1',
          start: true,
          busy: false,
          spec: validSpec,
          issue: VirtCreateIssue.template,
          onStartChanged: (_) {},
          onCancel: null,
          onSubmit: (s) => submitted = s,
        ),
      );

      expect(
        find.text(app_locale.l10n.virtCreateTemplateMissing),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('create:submit')));
      await tester.pump();
      expect(submitted, isNull);
    });
  });
}
