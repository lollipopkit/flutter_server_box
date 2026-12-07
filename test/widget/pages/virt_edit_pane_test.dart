import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/virt/virt.dart';
import 'package:server_box/data/model/virt/virt_hardware.dart';
import 'package:server_box/data/model/virt/virt_manage.dart';
import 'package:server_box/data/model/virt/virt_resources.dart';
import 'package:server_box/data/provider/virt/virt.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/virt/edit_pane.dart';

import '../../helpers/rust_lib_helper.dart';
import '../../helpers/test_db.dart';

const _serverId = 'srv-pane';

const _sampleGuest = VirtGuest(
  id: 'qemu/100',
  name: 'vm-1',
  kind: VirtGuestKind.qemu,
  state: VirtGuestState.running,
  vmid: 100,
  node: 'pve',
);

const _sampleHw = VirtHardware(
  kind: VirtGuestKind.qemu,
  running: true,
  cpu: VirtHwCpu(sockets: 1, cores: 2),
  memory: VirtHwMemory(mib: 2048),
  disks: [VirtHwDisk(key: 'scsi0', kind: VirtHwDiskKind.disk)],
  nics: [VirtHwNic(key: 'net0', source: 'vmbr0')],
  pending: [
    VirtPendingField(key: 'cores', current: '2', pending: '4'),
  ],
  revision: 'r1',
);

class _FakePaneHost extends VirtHostNotifier {
  _FakePaneHost({this.hwError});

  final VirtHardware hw = _sampleHw;
  final Object? hwError;
  Object? changeError;
  Object? manageError;
  final VirtHwOutcome outcome = const VirtHwOutcome();

  final changes = <VirtHwChange>[];
  final managed = <VirtResourceChange>[];

  @override
  VirtHostState build(String serverId) => VirtHostState(
    serverId: serverId,
    kind: VirtHostKind.pve,
    data: const VirtSnapshot(
      host: VirtHost(serverId: _serverId, kind: VirtHostKind.pve),
      guests: [],
      capabilities: VirtCapabilities(
        hardware: true,
        hardwareRevert: true,
        networkApply: true,
      ),
    ),
  );

  @override
  Future<VirtHardware> hardware(String guestId) async {
    if (hwError case final e?) throw e;
    return hw;
  }

  @override
  Future<VirtHwOutcome> changeHardware(
    String guestId,
    VirtHardware base,
    VirtHwChange change,
  ) async {
    if (changeError case final e?) throw e;
    changes.add(change);
    return outcome;
  }

  @override
  Future<void> manage(VirtResourceChange change) async {
    if (manageError case final e?) throw e;
    managed.add(change);
  }
}

class _HarnessPane extends ConsumerStatefulWidget {
  const _HarnessPane({
    required this.onReady,
    this.onStepDec,
    this.onStepInc,
    this.onToggle,
    this.onSeg,
    this.onReorderToggle,
  });

  final void Function(_HarnessPaneState state) onReady;
  final VoidCallback? onStepDec;
  final VoidCallback? onStepInc;
  final ValueChanged<bool>? onToggle;
  final ValueChanged<String>? onSeg;
  final VoidCallback? onReorderToggle;

  @override
  ConsumerState<_HarnessPane> createState() => _HarnessPaneState();
}

class _HarnessPaneState extends ConsumerState<_HarnessPane>
    with VirtPaneRows<_HarnessPane>, VirtEditPane<_HarnessPane> {
  @override
  String get editServerId => _serverId;
  @override
  VirtGuest get editGuest => _sampleGuest;
  @override
  VirtCapabilities get editCaps =>
      const VirtCapabilities(hardware: true, hardwareRevert: true);

  @override
  Widget build(BuildContext context) {
    widget.onReady(this);
    return buildEditPane((hw, busy) => [
      VirtPaneGroup(
        key: 'g1',
        title: 'Group One',
        right: 'right-1',
        warn: false,
        indexNote: 'note-1',
        note: 'group note',
        rows: [
          paneField(Icons.memory, 'Field', 'Val', mono: true),
          paneMeter(Icons.storage, 'Disk', '50%', 0.5, note: 'half full'),
          paneStep(
            Icons.speed,
            'Cores',
            '2',
            key: 'cores',
            onDec: widget.onStepDec,
            onInc: widget.onStepInc,
          ),
          paneToggle(
            Icons.power_settings_new,
            'Autostart',
            true,
            key: 'auto',
            note: 'starts on boot',
            onChanged: widget.onToggle,
          ),
          paneSeg(
            Icons.tune,
            'Mode',
            const ['a', 'b'],
            'a',
            key: 'mode',
            onSelected: widget.onSeg,
          ),
          ...buildPendingRows(hw, busy, (_) => true),
        ],
      ),
      VirtPaneGroup(
        key: 'g2',
        title: 'Group Two',
        right: '',
        warn: true,
        indexNote: 'note-2',
        rows: [
          paneChoice([
            VirtPaneChoice(
              key: 'choice:1',
              icon: Icons.check_circle_outline,
              label: 'Choice A',
              sub: 'subtitle',
              selected: true,
              onTap: () {},
            ),
          ]),
          paneCallout('Warn Title', 'Warn Body'),
          paneDisc('dev1', Icons.usb, 'USB 0', 'summary'),
          paneReveal('dev1', [paneText('revealed detail', indent: true)]),
        ],
      ),
      VirtPaneGroup(
        key: 'g3',
        title: 'Group Three',
        right: '',
        warn: false,
        indexNote: 'note-3',
        rows: [
          paneEmpty('Nothing here', 'Add', key: 'empty:add', onTap: () {}),
          paneReorder(
            key: 'boot:0',
            ord: '1',
            first: true,
            device: (Icons.storage, 'scsi0', '8 GB'),
            onToggle: widget.onReorderToggle ?? () {},
            onUp: null,
            onDown: () {},
          ),
          paneActions([
            VirtPaneAction('Cancel', onTap: () {}),
            VirtPaneAction('Save', primary: true, key: 'act:save', onTap: () {}),
          ]),
        ],
      ),
    ]);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(initRustLibForTest);
  setUp(openTestDb);
  tearDown(closeTestDb);

  Future<_HarnessPaneState> pumpHarness(
    WidgetTester tester, {
    required _FakePaneHost host,
    Size size = const Size(1100, 1200),
    VoidCallback? onStepDec,
    VoidCallback? onStepInc,
    ValueChanged<bool>? onToggle,
    ValueChanged<String>? onSeg,
    VoidCallback? onReorderToggle,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    late _HarnessPaneState state;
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
                body: _HarnessPane(
                  onReady: (s) => state = s,
                  onStepDec: onStepDec,
                  onStepInc: onStepInc,
                  onToggle: onToggle,
                  onSeg: onSeg,
                  onReorderToggle: onReorderToggle,
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    return state;
  }

  testWidgets('placeOfPending classifies every pending key family accurately', (
    tester,
  ) async {
    final state = await pumpHarness(tester, host: _FakePaneHost());

    expect(state.placeOfPending(_sampleHw, 'cores'), VirtPendingPlace.cpu);
    expect(state.placeOfPending(_sampleHw, 'memory'), VirtPendingPlace.memory);
    expect(state.placeOfPending(_sampleHw, 'boot'), VirtPendingPlace.boot);
    expect(state.placeOfPending(_sampleHw, 'onboot'), VirtPendingPlace.settings);
    expect(state.placeOfPending(_sampleHw, 'net0'), VirtPendingPlace.nic);
    expect(
      state.placeOfPending(_sampleHw, 'aa:bb:cc:dd:ee:ff'),
      VirtPendingPlace.nic,
    );
    expect(state.placeOfPending(_sampleHw, 'scsi0'), VirtPendingPlace.disk);
    expect(state.placeOfPending(_sampleHw, 'vda'), VirtPendingPlace.disk);
    expect(state.placeOfPending(_sampleHw, 'unknown_opt'), VirtPendingPlace.other);
  });

  testWidgets('renders wide index column >= 860px and omits it on narrow screens', (
    tester,
  ) async {
    await pumpHarness(
      tester,
      host: _FakePaneHost(),
      size: const Size(1100, 1200),
    );
    expect(find.byKey(const ValueKey('hw:index:g1')), findsOneWidget);
    expect(find.byKey(const ValueKey('hw:index:g2')), findsOneWidget);
    expect(find.byKey(const ValueKey('hw:index:g3')), findsOneWidget);

    await pumpHarness(
      tester,
      host: _FakePaneHost(),
      size: const Size(500, 900),
    );
    expect(find.byKey(const ValueKey('hw:index:g1')), findsNothing);
  });

  testWidgets('row helpers handle interactions (step, toggle, seg, disc/reveal, reorder)', (
    tester,
  ) async {
    var decs = 0;
    var incs = 0;
    bool? toggled;
    String? segPicked;
    var reordered = false;

    final state = await pumpHarness(
      tester,
      host: _FakePaneHost(),
      onStepDec: () => decs++,
      onStepInc: () => incs++,
      onToggle: (v) => toggled = v,
      onSeg: (v) => segPicked = v,
      onReorderToggle: () => reordered = true,
    );

    await tester.tap(find.byKey(const ValueKey('hw:step:cores:dec')));
    await tester.tap(find.byKey(const ValueKey('hw:step:cores:inc')));
    await tester.tap(find.byKey(const ValueKey('hw:toggle:auto')));
    await tester.tap(find.text('b'));
    await tester.pump();

    expect(decs, 1);
    expect(incs, 1);
    expect(toggled, isFalse);
    expect(segPicked, 'b');

    // Toggle disclosure row open
    expect(state.paneOpen.contains('dev1'), isFalse);
    await tester.ensureVisible(find.byKey(const ValueKey('hw:disc:dev1')));
    await tester.tap(find.byKey(const ValueKey('hw:disc:dev1')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(state.paneOpen.contains('dev1'), isTrue);
    expect(find.text('revealed detail'), findsOneWidget);

    // Reorder row tap
    await tester.ensureVisible(find.byKey(const ValueKey('hw:boot:0')));
    await tester.tap(find.byKey(const ValueKey('hw:boot:0')));
    await tester.pump();
    expect(reordered, isTrue);
  });

  testWidgets('buildEditPane renders error card when hardware load fails', (
    tester,
  ) async {
    await pumpHarness(
      tester,
      host: _FakePaneHost(
        hwError: const VirtErr(
          type: VirtErrType.unreachable,
          message: 'cannot reach',
        ),
      ),
    );

    expect(find.byIcon(Icons.error_outline), findsOneWidget);
    expect(find.byIcon(Icons.refresh), findsOneWidget);
  });

  testWidgets('applyHwChangeFor and virtManageFor return done, conflict, and failed', (
    tester,
  ) async {
    final host = _FakePaneHost();
    final state = await pumpHarness(tester, host: host);

    // Success
    final ok = await state.applyHwChangeFor(_sampleHw, const VirtHwSetAutostart(false));
    expect(ok, VirtApplied.done);

    // Conflict
    host.changeError = const VirtErr(type: VirtErrType.conflict);
    final conflict = await state.applyHwChangeFor(_sampleHw, const VirtHwSetAutostart(true));
    expect(conflict, VirtApplied.conflict);

    // Generic failure
    host.changeError = StateError('boom');
    final failed = await state.applyHwChangeFor(_sampleHw, const VirtHwSetAutostart(true));
    expect(failed, VirtApplied.failed);

    // virtManageFor
    const netDel = VirtNetworkDelete(
      VirtNetwork(id: 'pve/vmbr1', name: 'vmbr1', node: 'pve', mode: 'bridge'),
    );
    expect(await virtManageFor(state.ref, _serverId, netDel), VirtApplied.done);

    host.manageError = const VirtErr(type: VirtErrType.conflict);
    expect(await virtManageFor(state.ref, _serverId, netDel), VirtApplied.conflict);

    host.manageError = StateError('net err');
    expect(await virtManage(state.ref, _serverId, netDel), isFalse);
  });
}
