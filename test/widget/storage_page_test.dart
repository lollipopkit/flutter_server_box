import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/core/route.dart';
import 'package:server_box/core/utils/sudo_password.dart';
import 'package:server_box/data/model/server/server_exec.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/res/status.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/src/rust/api/storage.dart' as ffi;
import 'package:server_box/view/page/storage/page.dart';

import '../helpers/route_fixture.dart';
import '../helpers/rust_lib_helper.dart';
import '../helpers/test_db.dart';

const _sid = 'storage-page';

final class _FakeExec implements CommandExec {
  @override
  Future<ExecResult> run(
    String script, {
    String? entry,
    Map<String, String>? env,
    String? stdin,
    OnExecOutput? onStdout,
    OnExecOutput? onStderr,
    Future<void>? cancel,
  }) async {
    if (script == ffi.storageViewScript()) {
      return const ExecResult(exitCode: 0, stdout: _view, stderr: '');
    }
    if (script == ffi.storageHealthScript()) {
      return const ExecResult(
        exitCode: 0,
        stdout: '### /dev/sda\n{"smartctl":{"exit_status":0},"device":{"type":"nvme"},"nvme_smart_health_information_log":{"temperature":32,"power_on_hours":12,"media_errors":0}}\n',
        stderr: '',
      );
    }
    return const ExecResult(exitCode: 0, stdout: '', stderr: '');
  }
}

const _view = '''
### lsblk
{"blockdevices":[
 {"name":"sda","path":"/dev/sda","type":"disk","size":500000000000,"model":"Test SSD","serial":"S1","rota":false,"tran":"nvme","rm":false,"ro":false,"fstype":null,"label":null,"uuid":null,"mountpoints":[null],"fsavail":null,"fsused":null,"children":[
  {"name":"sda1","path":"/dev/sda1","type":"part","size":500000000000,"fstype":"ext4","label":"root","uuid":"u1","mountpoints":["/"],"fsavail":"400000000000","fsused":"100000000000","rota":false,"rm":false,"ro":false}
 ]}
]}
### mdstat
Personalities : [raid1]
md0 : active (auto-read-only) raid1 sdb1[1] sda1[0]
      1048576 blocks super 1.2 [2/2] [UU]
### zpool
### zstatus
### tools
sfdisk
mkfs.ext4
smartctl
''';

final class _FakeServerNotifier extends ServerNotifier {
  @override
  ServerState build(String id) =>
      ServerState(spi: Spi(id: id, name: 'nas'), status: InitStatus.status);

  @override
  Future<CommandExec> ensureExec({VoidCallback? onSshDial}) async => _FakeExec();
}

void main() {
  setUpAll(initRustLibForTest);

  testWidgets('shows the first disk view on a phone', (tester) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [serverProvider(_sid).overrideWith(_FakeServerNotifier.new)],
        child: MaterialApp(
          localizationsDelegates: const [
            ...app_locale.appLocalizationsDelegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              return StoragePage(
                args: const SpiRequiredArgs(Spi(id: _sid, name: 'nas')),
              );
            },
          ),
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    expect(find.text(app_locale.l10n.storageDisks).first, findsOneWidget);
    expect(find.textContaining('Test SSD'), findsOneWidget);
    expect(find.text('/dev/sda1'), findsOneWidget);

    await tester.tap(find.text(app_locale.l10n.storageRaid).first);
    await tester.pumpAndSettle();
    expect(find.textContaining('/dev/md0'), findsOneWidget);
    expect(find.text(app_locale.l10n.storageHealthy), findsOneWidget);

    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'quiet initial health read retries with saved sudo password on non-root server (#2168)',
    (tester) async {
      await openTestDb();
      addTearDown(() async {
        SudoPassword.forgetAll();
        await closeTestDb();
      });

      final spi = seedSshServer(
        id: 'storage-sudo',
        name: 'nas-sudo',
        host: '10.0.0.10',
        user: 'ops',
      );
      SudoPassword.save(spi.id, 'saved-sudo-pw');

      final exec = _SudoHealthExec(acceptedPassword: 'saved-sudo-pw');
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            serverProvider(spi.id).overrideWith(
              () => _CustomExecServerNotifier(spi, exec),
            ),
          ],
          child: MaterialApp(
            localizationsDelegates: const [
              ...app_locale.appLocalizationsDelegates,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: Builder(
              builder: (context) {
                app_locale.l10n = AppLocalizations.of(context)!;
                context.setLibL10n();
                return StoragePage(args: SpiRequiredArgs(spi));
              },
            ),
          ),
        ),
      );
      for (var i = 0; i < 50 && !exec.passwordAttempted.isCompleted; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();

      expect(exec.passwordHealthCalls, 1, reason: 'calls=${exec.calls}');
      expect(find.text(app_locale.l10n.storageHealthy), findsOneWidget);
      expect(find.byIcon(Icons.lock_outline), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'quiet initial health read locks after a rejected saved sudo password (#2168)',
    (tester) async {
      await openTestDb();
      addTearDown(() async {
        SudoPassword.forgetAll();
        await closeTestDb();
      });

      final spi = seedSshServer(
        id: 'storage-sudo-bad',
        name: 'nas-bad-pw',
        host: '10.0.0.11',
        user: 'ops',
      );
      SudoPassword.save(spi.id, 'wrong-pw');

      final exec = _SudoHealthExec(acceptedPassword: 'real-pw');
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            serverProvider(spi.id).overrideWith(
              () => _CustomExecServerNotifier(spi, exec),
            ),
          ],
          child: MaterialApp(
            localizationsDelegates: const [
              ...app_locale.appLocalizationsDelegates,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: Builder(
              builder: (context) {
                app_locale.l10n = AppLocalizations.of(context)!;
                context.setLibL10n();
                return StoragePage(args: SpiRequiredArgs(spi));
              },
            ),
          ),
        ),
      );
      for (var i = 0; i < 50 && !exec.passwordAttempted.isCompleted; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();

      expect(exec.passwordHealthCalls, 1);
      expect(find.byIcon(Icons.lock_outline), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}

final class _SudoHealthExec implements CommandExec {
  _SudoHealthExec({required this.acceptedPassword});

  final String acceptedPassword;
  var passwordHealthCalls = 0;
  final calls = <String>[];
  final passwordAttempted = Completer<void>();

  @override
  Future<ExecResult> run(
    String script, {
    String? entry,
    Map<String, String>? env,
    String? stdin,
    OnExecOutput? onStdout,
    OnExecOutput? onStderr,
    Future<void>? cancel,
  }) async {
    calls.add('entry=$entry stdin=${stdin != null} script=${script.split('\n').first}');
    if (script == ffi.storageViewScript()) {
      return const ExecResult(exitCode: 0, stdout: _view, stderr: '');
    }
    if (script == ffi.storageHealthScript() && entry == 'sh') {
      return const ExecResult(
        exitCode: 0,
        stdout: '### /dev/sda\n',
        stderr: 'sudo: a password is required\n',
      );
    }
    if (entry?.contains('sudo -n') == true) {
      return const ExecResult(
        exitCode: 1,
        stdout: '',
        stderr: 'sudo: a password is required\n',
      );
    }
    if (script == ffi.storageHealthScript() &&
        entry?.contains('sudo -S') == true) {
      passwordHealthCalls++;
      if (!passwordAttempted.isCompleted) passwordAttempted.complete();
      if (stdin == '$acceptedPassword\n') {
        return const ExecResult(
          exitCode: 0,
          stdout:
              '### /dev/sda\n{"smartctl":{"exit_status":0},"device":{"type":"nvme"},"nvme_smart_health_information_log":{"temperature":32,"power_on_hours":12,"media_errors":0}}\n',
          stderr: '',
        );
      }
      return const ExecResult(
        exitCode: 1,
        stdout: '',
        stderr: 'Sorry, try again.\n',
      );
    }
    return const ExecResult(exitCode: 0, stdout: '', stderr: '');
  }
}

final class _CustomExecServerNotifier extends ServerNotifier {
  _CustomExecServerNotifier(this._spi, this._exec);

  final Spi _spi;
  final CommandExec _exec;

  @override
  ServerState build(String id) =>
      ServerState(spi: _spi, status: InitStatus.status);

  @override
  Future<CommandExec> ensureExec({VoidCallback? onSshDial}) async => _exec;
}
