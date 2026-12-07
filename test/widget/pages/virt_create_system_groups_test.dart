import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/virt/virt.dart';
import 'package:server_box/data/model/virt/virt_create.dart';
import 'package:server_box/data/model/virt/virt_resources.dart';
import 'package:server_box/data/res/chart_palette.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/virt/common.dart';
import 'package:server_box/view/page/virt/create_system_groups.dart';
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
    id: 'local',
    name: 'local',
    type: 'dir',
    content: ['iso', 'vztmpl', 'images'],
  );

  const isoWin = VirtVolume(
    id: 'local:iso/win11.iso',
    name: 'win11.iso',
    format: 'iso',
    content: 'iso',
    capacity: 5 << 30,
  );

  const cloudImg = VirtVolume(
    id: 'local:iso/debian-12.qcow2',
    name: 'debian-12.qcow2',
    format: 'qcow2',
    capacity: 2 << 30,
  );

  const lxcTmpl = VirtVolume(
    id: 'local:vztmpl/debian-12_12.7-1_amd64.tar.zst',
    name: 'debian-12_12.7-1_amd64.tar.zst',
    content: 'vztmpl',
  );

  const net = VirtNetwork(
    id: 'vmbr0',
    name: 'vmbr0',
    mode: 'bridge',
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
    test('virtCreatePicked and virtCreateDot', () {
      const pv = (key: 'local/a', volume: isoWin, pool: pool);
      expect(virtCreatePicked(null), isNull);
      expect(virtCreatePicked(pv), (pool: pool, volume: isoWin));
      expect(virtCreateDot(true), StatePalette.running);
      expect(virtCreateDot(false), StatePalette.warn);
    });

    test('virtCreateDiskIndexForImage picks smallest step >= needBytes', () {
      // virtCreateDiskSteps = [1, 2, 3, 4, 8, 16, ...]
      expect(virtCreateDiskIndexForImage(2, null), 2);
      expect(virtCreateDiskIndexForImage(4, 4 << 30), 4); // 8 GiB >= 4 GiB
      expect(virtCreateDiskIndexForImage(1, 5 << 30), 4); // bumps 2 GiB -> 8 GiB
      // Larger than max step keeps current.
      expect(virtCreateDiskIndexForImage(3, 1 << 50), 3);
    });

    test('filterVirtCreateVolumes filters and sorts by volume name', () {
      const b = VirtVolume(id: 'b', name: 'b.iso', format: 'iso');
      const a = VirtVolume(id: 'a', name: 'a.iso', format: 'iso');
      const other = VirtVolume(id: 'c', name: 'disk.qcow2', format: 'qcow2');

      expect(
        filterVirtCreateVolumes(
          const {'local': [b, a, other]},
          const [pool],
          loaded: false,
          keep: (_) => true,
        ),
        isEmpty,
      );

      final filtered = filterVirtCreateVolumes(
        const {'local': [b, a, other]},
        const [pool],
        loaded: true,
        keep: (v) => v.format == 'iso',
      );
      expect(filtered.map((e) => e.volume.name), ['a.iso', 'b.iso']);
      expect(filtered.first.key, 'local/a');
    });
  });

  group('buildVirtCreateSystemGroup', () {
    testWidgets('LXC mode renders templates, error state, and unprivileged toggle', (
      tester,
    ) async {
      String? selectedMedia;
      bool? unprivileged;
      const pv = (key: 'local/t1', volume: lxcTmpl, pool: pool);

      await pumpGroup(
        tester,
        (pane) => buildVirtCreateSystemGroup(
          pane: pane,
          host: VirtHostKind.pve,
          kind: VirtGuestKind.lxc,
          options: const VirtCreateOptions(),
          snap: const AsyncSnapshot.withData(ConnectionState.done, Object()),
          loaded: true,
          media: const [pv],
          images: const [],
          chosenMedia: pv,
          image: null,
          fromImage: false,
          unprivileged: true,
          uefi: false,
          secureBoot: false,
          tpm: false,
          issue: null,
          ok: true,
          onSelectMedia: (k) => selectedMedia = k,
          onUnprivilegedChanged: (v) => unprivileged = v,
          onSelectSource: (_) {},
          onSelectImage: (_, _) {},
          onUefiChanged: (_) {},
          onSecureBootChanged: (_) {},
          onTpmChanged: (_) {},
        ),
      );

      await tester.tap(find.byKey(const ValueKey('create:media:local/t1')));
      expect(selectedMedia, 'local/t1');

      await tester.tap(find.byKey(const ValueKey('hw:toggle:create:unprivileged')));
      expect(unprivileged, isFalse);

      // Error snapshot shows VirtErr title & detail.
      const listErr = VirtErr(
        type: VirtErrType.unreachable,
        message: 'permission denied',
      );
      await pumpGroup(
        tester,
        (pane) => buildVirtCreateSystemGroup(
          pane: pane,
          host: VirtHostKind.pve,
          kind: VirtGuestKind.lxc,
          options: const VirtCreateOptions(),
          snap: const AsyncSnapshot.withError(
            ConnectionState.done,
            listErr,
          ),
          loaded: false,
          media: const [],
          images: const [],
          chosenMedia: null,
          image: null,
          fromImage: false,
          unprivileged: true,
          uefi: false,
          secureBoot: false,
          tpm: false,
          issue: null,
          ok: false,
          onSelectMedia: (_) {},
          onUnprivilegedChanged: (_) {},
          onSelectSource: (_) {},
          onSelectImage: (_, _) {},
          onUefiChanged: (_) {},
          onSecureBootChanged: (_) {},
          onTpmChanged: (_) {},
        ),
      );
      expect(find.text([listErr.title, ?listErr.detail].join('\n')), findsOneWidget);
    });

    testWidgets('VM ISO mode renders firmware/TPM controls and Windows callout', (
      tester,
    ) async {
      VirtCreateSource? source;
      bool? uefiVal;
      bool? sbVal;
      bool? tpmVal;
      const winPv = (key: 'local/win', volume: isoWin, pool: pool);

      await pumpGroup(
        tester,
        (pane) => buildVirtCreateSystemGroup(
          pane: pane,
          host: VirtHostKind.libvirt,
          kind: VirtGuestKind.qemu,
          options: const VirtCreateOptions(
            cloudImages: true,
            uefi: true,
            secureBoot: true,
            tpm: true,
          ),
          snap: const AsyncSnapshot.withData(ConnectionState.done, Object()),
          loaded: true,
          media: const [winPv],
          images: const [],
          chosenMedia: winPv,
          image: null,
          fromImage: false,
          unprivileged: true,
          uefi: false,
          secureBoot: false,
          tpm: false,
          issue: null,
          ok: true,
          onSelectMedia: (_) {},
          onUnprivilegedChanged: (_) {},
          onSelectSource: (s) => source = s,
          onSelectImage: (_, _) {},
          onUefiChanged: (v) => uefiVal = v,
          onSecureBootChanged: (v) => sbVal = v,
          onTpmChanged: (v) => tpmVal = v,
        ),
      );

      expect(find.text(app_locale.l10n.virtCreateWindowsTitle), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('hw:seg:create:source')),
          matching: find.text(app_locale.l10n.virtCloudImage),
        ),
      );
      expect(source, VirtCreateSource.image);

      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('hw:seg:create:firmware')),
          matching: find.text('UEFI'),
        ),
      );
      expect(uefiVal, isTrue);

      await tester.tap(find.byKey(const ValueKey('hw:toggle:create:secure-boot')));
      expect(sbVal, isTrue);

      await tester.tap(find.byKey(const ValueKey('hw:toggle:create:tpm')));
      expect(tpmVal, isTrue);
    });

    testWidgets('VM cloud image mode renders image choice and imageSize error', (
      tester,
    ) async {
      String? pickedKey;
      int? pickedCap;
      const imgPv = (key: 'local/deb', volume: cloudImg, pool: pool);

      await pumpGroup(
        tester,
        (pane) => buildVirtCreateSystemGroup(
          pane: pane,
          host: VirtHostKind.libvirt,
          kind: VirtGuestKind.qemu,
          options: const VirtCreateOptions(cloudImages: true),
          snap: const AsyncSnapshot.withData(ConnectionState.done, Object()),
          loaded: true,
          media: const [],
          images: const [imgPv],
          chosenMedia: null,
          image: imgPv,
          fromImage: true,
          unprivileged: true,
          uefi: false,
          secureBoot: false,
          tpm: false,
          issue: VirtCreateIssue.imageSize,
          ok: false,
          onSelectMedia: (_) {},
          onUnprivilegedChanged: (_) {},
          onSelectSource: (_) {},
          onSelectImage: (k, cap) {
            pickedKey = k;
            pickedCap = cap;
          },
          onUefiChanged: (_) {},
          onSecureBootChanged: (_) {},
          onTpmChanged: (_) {},
        ),
      );

      expect(
        find.text(app_locale.l10n.virtCreateImageSize(cloudImg.capacity!.bytes2Str)),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('create:image:local/deb')));
      expect(pickedKey, 'local/deb');
      expect(pickedCap, cloudImg.capacity);
    });
  });

  group('buildVirtCreateCloudInitGroup', () {
    testWidgets('shows missing-tool callout when cloudInit is unavailable', (
      tester,
    ) async {
      final ctrls = List.generate(8, (_) => TextEditingController());
      addTearDown(() {
        for (final c in ctrls) {
          c.dispose();
        }
      });

      await pumpGroup(
        tester,
        (pane) => buildVirtCreateCloudInitGroup(
          pane: pane,
          pve: false,
          options: const VirtCreateOptions(
            cloudInit: false,
            cloudInitMissing: 'cloud-localds',
          ),
          network: net,
          issue: null,
          ok: true,
          userController: ctrls[0],
          passwordController: ctrls[1],
          keysController: ctrls[2],
          hostnameController: ctrls[3],
          addressController: ctrls[4],
          gatewayController: ctrls[5],
          dnsController: ctrls[6],
          searchController: ctrls[7],
          isStatic: false,
          effectiveHostname: 'vm1',
          onChanged: () {},
          onHostnameChanged: () {},
          onStaticChanged: (_) {},
        ),
      );

      expect(find.byKey(const ValueKey('create:ci:no-tool')), findsOneWidget);
      expect(find.text(app_locale.l10n.virtCiNoToolTitle), findsOneWidget);
    });

    testWidgets('renders static IP fields, validation errors, and callbacks', (
      tester,
    ) async {
      final user = TextEditingController(text: 'debian');
      final pwd = TextEditingController();
      final keys = TextEditingController();
      final host = TextEditingController(text: 'vm-1');
      final addr = TextEditingController(text: 'bad-ip');
      final gw = TextEditingController();
      final dns = TextEditingController();
      final search = TextEditingController();
      addTearDown(() {
        for (final c in [user, pwd, keys, host, addr, gw, dns, search]) {
          c.dispose();
        }
      });

      bool? staticChanged;
      var hostnameChanged = 0;

      await pumpGroup(
        tester,
        (pane) => buildVirtCreateCloudInitGroup(
          pane: pane,
          pve: false,
          options: const VirtCreateOptions(cloudInit: true),
          network: net,
          issue: VirtCreateIssue.ciAddress,
          ok: false,
          userController: user,
          passwordController: pwd,
          keysController: keys,
          hostnameController: host,
          addressController: addr,
          gatewayController: gw,
          dnsController: dns,
          searchController: search,
          isStatic: true,
          effectiveHostname: 'vm-1',
          onChanged: () {},
          onHostnameChanged: () => hostnameChanged++,
          onStaticChanged: (v) => staticChanged = v,
        ),
      );

      expect(find.byKey(const ValueKey('create:ci:address')), findsOneWidget);
      expect(find.byKey(const ValueKey('create:ci:gateway')), findsOneWidget);
      expect(find.text(app_locale.l10n.virtCiAddressInvalid), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('create:ci:hostname')),
        'vm-2',
      );
      expect(hostnameChanged, greaterThan(0));

      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('hw:seg:create:ci:ip')),
          matching: find.text('DHCP'),
        ),
      );
      expect(staticChanged, isFalse);
    });
  });
}
