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
import 'package:server_box/view/page/virt/storage_create.dart';

import '../../helpers/rust_lib_helper.dart';
import '../../helpers/test_db.dart';

const _serverId = 'srv-pool-create';

class _FakePoolCreateHost extends VirtHostNotifier {
  _FakePoolCreateHost({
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
    required _FakePoolCreateHost host,
    List<VirtStoragePool> pools = const [],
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
              return VirtPoolCreateView(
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

  testWidgets('libvirt pool create switches types, shows mount/logical fields, and creates netfs pool', (
    tester,
  ) async {
    String? createdId;
    final host = _FakePoolCreateHost(
      hostKind: VirtHostKind.libvirt,
      caps: const VirtCapabilities(poolTypes: ['dir', 'logical', 'netfs']),
    );
    await pumpCreate(
      tester,
      host: host,
      onCreated: (id) => createdId = id,
    );

    expect(find.text(app_locale.l10n.virtPoolNew), findsOneWidget);

    // Switch to logical: shows logical note
    await tester.tap(find.byKey(const ValueKey('pool:new:type:logical')));
    await tester.pump();
    expect(find.text(app_locale.l10n.virtPoolLogicalNote), findsOneWidget);

    // Switch to netfs: shows mount point field
    await tester.tap(find.byKey(const ValueKey('pool:new:type:netfs')));
    await tester.pump();
    expect(find.byKey(const ValueKey('pool:new:mount')), findsOneWidget);

    // Fill name and NFS source; mount defaults to /mnt/<name>
    await tester.enterText(find.byKey(const ValueKey('pool:new:name')), 'nfs-data');
    await tester.enterText(
      find.byKey(const ValueKey('pool:new:source')),
      '10.0.0.5:/export/data',
    );
    await tester.pump();

    await tester.ensureVisible(find.byKey(const ValueKey('pool:new:create')));
    await tester.tap(find.byKey(const ValueKey('pool:new:create')));
    await tester.pump();

    expect(createdId, 'nfs-data');
    expect(host.managed.single, isA<VirtPoolCreate>());
    final created = host.managed.single as VirtPoolCreate;
    expect(created.name, 'nfs-data');
    expect(created.type, 'netfs');
    expect(created.source, '10.0.0.5:/export/data');
    expect(created.target, '/mnt/nfs-data');
  });

  testWidgets('PVE storage create supports node selector and cancel', (
    tester,
  ) async {
    String? createdId;
    var cancelled = false;
    final host = _FakePoolCreateHost(
      hostKind: VirtHostKind.pve,
      caps: const VirtCapabilities(poolTypes: ['dir', 'zfspool']),
      nodes: const [
        VirtNode(name: 'pve1', online: true),
        VirtNode(name: 'pve2', online: true),
      ],
    );
    await pumpCreate(
      tester,
      host: host,
      onCancel: () => cancelled = true,
      onCreated: (id) => createdId = id,
    );

    expect(find.text(app_locale.l10n.virtStorageAdd), findsOneWidget);

    // Pick pve2 and enter dir storage details
    await tester.tap(find.text('pve2'));
    await tester.pump();
    await tester.enterText(find.byKey(const ValueKey('pool:new:name')), 'fast-dir');
    await tester.enterText(find.byKey(const ValueKey('pool:new:source')), '/mnt/fast');
    await tester.pump();

    await tester.ensureVisible(find.byKey(const ValueKey('pool:new:create')));
    await tester.tap(find.byKey(const ValueKey('pool:new:create')));
    await tester.pump();

    expect(createdId, 'pve2/fast-dir');
    final created = host.managed.single as VirtPoolCreate;
    expect(created.node, 'pve2');
    expect(created.type, 'dir');

    // Cancel callback
    await tester.tap(find.text(libL10n.cancel).first);
    await tester.pump();
    expect(cancelled, isTrue);
  });
}
