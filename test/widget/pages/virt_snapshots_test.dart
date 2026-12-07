import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/virt/virt.dart';
import 'package:server_box/data/model/virt/virt_resources.dart';
import 'package:server_box/data/provider/virt/virt.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/virt/snapshots.dart';

import '../../helpers/rust_lib_helper.dart';
import '../../helpers/test_db.dart';

const _serverId = 'srv-snap';

VirtGuest _guest({
  String id = 'qemu/100',
  String name = 'web-01',
  VirtGuestState state = VirtGuestState.running,
}) => VirtGuest(
  id: id,
  name: name,
  kind: VirtGuestKind.qemu,
  state: state,
  vmid: 100,
  node: 'pve',
);

class _FakeSnapHost extends VirtHostNotifier {
  _FakeSnapHost({
    this.kind = VirtHostKind.pve,
    this.snaps = const [],
    this.snapsError,
    this.chain = const VirtSnapChain(),
    this.refusal,
    this.diffs = const {},
  });

  final VirtHostKind kind;
  final List<VirtGuestSnapshot> snaps;
  final Object? snapsError;
  final VirtSnapChain chain;
  final String? refusal;
  final Map<String, List<VirtSnapDiff>> diffs;

  final calls = <String>[];

  @override
  VirtHostState build(String serverId) => VirtHostState(
    serverId: serverId,
    kind: kind,
  );

  @override
  Future<List<VirtGuestSnapshot>> snapshots(String guestId) async {
    if (snapsError case final e?) throw e;
    return snaps;
  }

  @override
  Future<VirtSnapChain> snapshotChain(String guestId) async => chain;

  @override
  Future<String?> snapshotRefusal(String guestId) async => refusal;

  @override
  Future<List<VirtSnapDiff>> snapshotDiff(String guestId, String name) async =>
      diffs[name] ?? const [];

  @override
  Future<void> createSnapshot(
    String guestId, {
    required String name,
    String? description,
    bool memory = false,
    VirtSnapshotForm form = VirtSnapshotForm.internal,
    String? overlayPool,
  }) async {
    calls.add('create:$name:mem=$memory:form=${form.name}:pool=$overlayPool');
  }

  @override
  Future<void> revertSnapshot(
    String guestId,
    String name, {
    bool start = false,
  }) async {
    calls.add('revert:$name:start=$start');
  }

  @override
  Future<void> deleteSnapshot(String guestId, String name) async {
    calls.add('delete:$name');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(initRustLibForTest);
  setUp(openTestDb);
  tearDown(closeTestDb);

  Future<_FakeSnapHost> pumpSnapshots(
    WidgetTester tester, {
    required _FakeSnapHost host,
    VirtGuest? guest,
    VirtGuestState state = VirtGuestState.running,
    VirtCapabilities caps = const VirtCapabilities(
      snapshots: true,
    ),
  }) async {
    final g = guest ?? _guest(state: state);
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
                body: VirtSnapshotsView(
                  serverId: _serverId,
                  guest: g,
                  state: state,
                  caps: caps,
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    return host;
  }

  testWidgets('renders error state with retry when snapshots fail to load', (
    tester,
  ) async {
    await pumpSnapshots(
      tester,
      host: _FakeSnapHost(
        snapsError: const VirtErr(
          type: VirtErrType.unreachable,
          message: 'timeout',
        ),
      ),
    );

    expect(find.byIcon(Icons.error_outline), findsOneWidget);
    expect(find.byIcon(Icons.refresh), findsOneWidget);
  });

  testWidgets('empty state opens create form with default name and submits', (
    tester,
  ) async {
    final host = _FakeSnapHost(snaps: const []);
    await pumpSnapshots(tester, host: host);

    expect(find.text(app_locale.l10n.virtSnapshotNone), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('snapshot:new')));
    await tester.pump();

    expect(find.byKey(const ValueKey('snapshot:name')), findsOneWidget);
    expect(find.text('snap-1'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('snapshot:name')),
      'before-upgrade',
    );
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey('snapshot:create')));
    await tester.pump();

    expect(
      host.calls,
      ['create:before-upgrade:mem=true:form=internal:pool=null'],
    );
  });

  testWidgets('renders snapshot tree, diff, delete, and revert with stop warning', (
    tester,
  ) async {
    final snaps = [
      const VirtGuestSnapshot(
        name: 'base',
        description: 'clean install',
        withMemory: false,
        current: true,
      ),
    ];
    final host = _FakeSnapHost(
      snaps: snaps,
      diffs: const {
        'base': [
          VirtSnapDiff(
            group: VirtSnapDiffGroup.cpu,
            key: 'cores',
            before: '2',
            after: '4',
          ),
          VirtSnapDiff(
            group: VirtSnapDiffGroup.disks,
            key: 'scsi1',
            after: 'local-lvm:vm-100-disk-1',
          ),
        ],
      },
    );
    await pumpSnapshots(tester, host: host, state: VirtGuestState.running);

    expect(find.text('base'), findsOneWidget);
    expect(find.text(libL10n.current), findsOneWidget);

    // Expand snapshot row
    await tester.tap(find.byKey(const ValueKey('hw:disc:snapshot:base')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('clean install'), findsOneWidget);

    // Show diff inline
    await tester.tap(find.byKey(const ValueKey('snapshot:diff:base')));
    await tester.pump();
    expect(find.text(app_locale.l10n.virtSnapshotDiff), findsOneWidget);
    expect(find.text('cores'), findsOneWidget);

    // Revert opens confirmation sheet with startAfter checkbox (disk-only on running guest)
    await tester.tap(find.byKey(const ValueKey('snapshot:revert:base')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.byKey(const ValueKey('snapshot:startAfter')), findsOneWidget);
    await tester.tap(find.text(libL10n.ok));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(host.calls, contains('revert:base:start=true'));

    // Delete opens confirmation sheet and calls deleteSnapshot
    await tester.tap(find.byKey(const ValueKey('snapshot:delete:base')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    await tester.tap(find.text(libL10n.ok));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(host.calls, contains('delete:base'));
  });

  testWidgets('libvirt external chain renders disks and refuses revert on non-leaf', (
    tester,
  ) async {
    final snaps = [
      const VirtGuestSnapshot(
        name: 'ext-1',
        external: true,
      ),
      const VirtGuestSnapshot(
        name: 'ext-2',
        parent: 'ext-1',
        external: true,
        current: true,
      ),
    ];
    const chain = VirtSnapChain(
      disks: [
        VirtSnapChainDisk(
          target: 'vda',
          pool: 'default',
          files: [
            VirtSnapChainFile(
              path: '/var/lib/libvirt/images/web.ext-2',
              active: true,
              allocation: 1024 * 1024,
            ),
            VirtSnapChainFile(
              path: '/var/lib/libvirt/images/web.qcow2',
              active: false,
            ),
          ],
        ),
      ],
      pools: ['default', 'fast'],
    );
    await pumpSnapshots(
      tester,
      host: _FakeSnapHost(
        kind: VirtHostKind.libvirt,
        snaps: snaps,
        chain: chain,
      ),
      caps: const VirtCapabilities(
        snapshots: true,
        snapshotExternal: true,
      ),
    );

    expect(find.byKey(const ValueKey('chain:disk:vda')), findsOneWidget);
    expect(find.text('web.ext-2'), findsOneWidget);
    expect(find.text('web.qcow2'), findsOneWidget);
    expect(find.text(app_locale.l10n.virtSnapshotChainActive), findsOneWidget);
    expect(find.text(app_locale.l10n.virtSnapshotChainBase), findsOneWidget);

    // Expand parent external snapshot ext-1 -> revert refused message shown
    await tester.tap(find.byKey(const ValueKey('hw:disc:snapshot:ext-1')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(
      find.text(app_locale.l10n.virtSnapshotRevertHasChildren),
      findsOneWidget,
    );
  });

  testWidgets('shows unsupported callout when snapshotRefusal is returned', (
    tester,
  ) async {
    await pumpSnapshots(
      tester,
      host: _FakeSnapHost(refusal: 'Storage does not support snapshots'),
    );

    expect(find.text(app_locale.l10n.virtSnapshotNoSupport), findsOneWidget);
    expect(find.text('Storage does not support snapshots'), findsOneWidget);
    expect(find.byKey(const ValueKey('snapshot:new')), findsNothing);
  });
}
