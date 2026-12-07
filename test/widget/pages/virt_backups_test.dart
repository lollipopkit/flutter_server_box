import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/virt/virt.dart';
import 'package:server_box/data/model/virt/virt_backup.dart';
import 'package:server_box/data/model/virt/virt_resources.dart';
import 'package:server_box/data/provider/virt/virt.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/virt/backups.dart';

import '../../helpers/rust_lib_helper.dart';
import '../../helpers/test_db.dart';

const _serverId = 'srv-bak';

VirtGuest _guest({
  String id = 'qemu/100',
  String name = 'web-01',
  VirtGuestState state = VirtGuestState.stopped,
}) => VirtGuest(
  id: id,
  name: name,
  kind: VirtGuestKind.qemu,
  state: state,
  vmid: 100,
  node: 'pve',
);

final _sampleBackup = VirtBackup(
  id: 'local:backup/vzdump-qemu-100-2026_09_24-02_00_00.vma.zst',
  storage: 'local',
  node: 'pve',
  vmid: 100,
  createdAt: DateTime(2026, 9, 24, 2).millisecondsSinceEpoch ~/ 1000,
  size: BigInt.from(2 << 30),
  format: 'vma.zst',
  notes: 'nightly snap',
  verification: 'ok',
  kind: VirtGuestKind.qemu.ffi,
);

const _ownJob = VirtBackupJob(
  id: 'job-own',
  schedule: '02:00',
  storage: 'local',
  mode: VirtBackupMode.snapshot,
  compress: 'zstd',
  vmids: [100],
);

const _sharedJob = VirtBackupJob(
  id: 'job-all',
  schedule: '04:00',
  storage: 'local',
  mode: VirtBackupMode.snapshot,
  all: true,
);

const _backupPool = VirtStoragePool(
  id: 'pve/local',
  name: 'local',
  node: 'pve',
  type: 'dir',
  content: ['backup', 'images'],
);

class _FakeBackupHost extends VirtHostNotifier {
  _FakeBackupHost({
    this.backupList = const [],
    this.jobList = const [],
    this.loadError,
    required this.calls,
  });

  final List<VirtBackup> backupList;
  final List<VirtBackupJob> jobList;
  final List<VirtStoragePool> storageList = const [_backupPool];
  final Object? loadError;
  final List<String> calls;

  @override
  VirtHostState build(String serverId) => VirtHostState(
    serverId: serverId,
    kind: VirtHostKind.pve,
  );

  @override
  Future<void> refresh({bool auto = false}) async {
    calls.add('refresh');
  }

  @override
  Future<List<VirtBackup>> backups(String guestId) async {
    if (loadError case final e?) throw e;
    return backupList;
  }

  @override
  Future<List<VirtBackupJob>> backupJobs(String guestId) async => jobList;

  @override
  Future<List<VirtStoragePool>> backupStorages(String guestId) async =>
      storageList;

  @override
  Future<List<VirtStoragePool>> storagePools() async => storageList;

  @override
  Future<void> backup(String guestId, VirtBackupRequest request) async {
    calls.add(
      'backup:${request.storage}:${request.mode.name}:${request.compress}:protect=${request.protected}',
    );
  }

  @override
  Future<void> editBackup(VirtBackup backup, VirtBackupEdit edit) async {
    calls.add('edit:${backup.id}:notes=${edit.notes}:protect=${edit.protected}');
  }

  @override
  Future<void> deleteBackup(String guestId, VirtBackup backup) async {
    calls.add('delete:${backup.id}');
  }

  @override
  Future<void> restoreBackup(
    String guestId,
    VirtBackup backup, {
    int? vmid,
    String? storage,
  }) async {
    calls.add('restore:${backup.id}:vmid=$vmid:storage=$storage');
  }

  @override
  Future<int?> nextVmid() async => 105;

  @override
  Future<void> runBackupJob(VirtBackupJob job) async {
    calls.add('runJob:${job.id}');
  }

  @override
  Future<void> deleteBackupJob(VirtBackupJob job) async {
    calls.add('deleteJob:${job.id}');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(initRustLibForTest);
  setUp(openTestDb);
  tearDown(closeTestDb);

  Future<void> pumpBackups(
    WidgetTester tester, {
    required _FakeBackupHost Function() createHost,
    VirtGuest? guest,
    ValueChanged<String>? onOpenGuest,
    ValueChanged<String>? onOpenJob,
  }) async {
    tester.view.physicalSize = const Size(900, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          virtHostProvider(_serverId).overrideWith(createHost),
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
                body: VirtBackupView(
                  serverId: _serverId,
                  guest: guest ?? _guest(),
                  caps: const VirtCapabilities(
                    backup: true,
                    backupJobs: true,
                  ),
                  onOpenGuest: onOpenGuest ?? (_) {},
                  onOpenJob: onOpenJob ?? (_) {},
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

  testWidgets('renders error view when loading backups fails', (tester) async {
    final calls = <String>[];
    await pumpBackups(
      tester,
      createHost: () => _FakeBackupHost(
        calls: calls,
        loadError: const VirtErr(
          type: VirtErrType.unreachable,
          message: 'offline',
        ),
      ),
    );

    expect(find.byIcon(Icons.error_outline), findsOneWidget);
    expect(find.byIcon(Icons.refresh), findsOneWidget);
  });

  testWidgets('backup now sends request with default storage and options', (
    tester,
  ) async {
    final calls = <String>[];
    await pumpBackups(
      tester,
      createHost: () => _FakeBackupHost(calls: calls, backupList: const []),
    );

    expect(find.text(app_locale.l10n.virtBackupNoPlan), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('backup:now')));
    await tester.pump();

    expect(
      calls,
      ['backup:local:snapshot:zstd:protect=false'],
    );
  });

  testWidgets('expanding a backup supports notes edit, protect toggle, two-step delete, and restore', (
    tester,
  ) async {
    final calls = <String>[];
    final openedGuests = <String>[];
    await pumpBackups(
      tester,
      createHost: () => _FakeBackupHost(calls: calls, backupList: [_sampleBackup]),
      onOpenGuest: openedGuests.add,
    );

    final key = 'backup:${_sampleBackup.id}';
    await tester.tap(find.byKey(ValueKey('hw:disc:$key')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('nightly snap'), findsOneWidget);
    expect(find.text(app_locale.l10n.virtBackupVerified('ok')), findsOneWidget);

    // Protect toggle
    await tester.tap(find.byKey(ValueKey('$key:protect')));
    await tester.pump();
    expect(
      calls,
      contains('edit:${_sampleBackup.id}:notes=nightly snap:protect=true'),
    );

    // Two-step delete: first press only arms confirmation, second deletes.
    await tester.tap(find.byKey(ValueKey('$key:delete')));
    await tester.pump();
    expect(find.byKey(ValueKey('$key:confirm')), findsOneWidget);
    expect(calls.where((c) => c.startsWith('delete:')), isEmpty);

    await tester.tap(find.byKey(ValueKey('$key:delete')));
    await tester.pump();
    expect(
      calls.where((c) => c.startsWith('delete:')),
      ['delete:${_sampleBackup.id}'],
    );

    // Two-step restore in place: first press arms, second restores once.
    await tester.tap(find.byKey(ValueKey('$key:restore')));
    await tester.pump();
    expect(calls.where((c) => c.startsWith('restore:')), isEmpty);

    await tester.tap(find.byKey(ValueKey('$key:restore')));
    await tester.pump();
    expect(
      calls.where((c) => c.startsWith('restore:')),
      ['restore:${_sampleBackup.id}:vmid=null:storage=null'],
    );

    // Restore as new guest
    await tester.tap(find.byKey(ValueKey('$key:restore-new')));
    await tester.pump();
    expect(
      calls,
      contains('restore:${_sampleBackup.id}:vmid=105:storage=null'),
    );
    expect(openedGuests, ['qemu/105']);
  });

  testWidgets('plan rows distinguish own job actions and shared job navigation', (
    tester,
  ) async {
    final calls = <String>[];
    final openedJobs = <String>[];
    await pumpBackups(
      tester,
      createHost: () => _FakeBackupHost(
        calls: calls,
        jobList: const [_ownJob, _sharedJob],
      ),
      onOpenJob: openedJobs.add,
    );

    // Expand shared job and tap selection row -> calls onOpenJob
    await tester.tap(find.byKey(const ValueKey('hw:disc:plan:job-all')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    await tester.tap(find.byKey(const ValueKey('plan:job-all:open')));
    await tester.pump();
    expect(openedJobs, ['job-all']);

    // Expand own job -> has Edit, Delete, Run buttons
    await tester.tap(find.byKey(const ValueKey('hw:disc:plan:job-own')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.byKey(const ValueKey('plan:job-own:edit')), findsOneWidget);
    expect(find.byKey(const ValueKey('plan:job-own:delete')), findsOneWidget);

    // Run job now opens confirmation sheet
    await tester.tap(find.byKey(const ValueKey('plan:job-own:run')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text(libL10n.ok));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(calls, contains('runJob:job-own'));
  });
}
