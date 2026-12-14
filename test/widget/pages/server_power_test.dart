import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/core/utils/sudo_password.dart';
import 'package:server_box/data/model/app/scripts/shell_func.dart';
import 'package:server_box/data/model/server/server.dart';
import 'package:server_box/data/model/server/server_exec.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/res/status.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/server/widget/server_power.dart';

import '../../helpers/route_fixture.dart';
import '../../helpers/rust_lib_helper.dart';
import '../../helpers/test_db.dart';

class _FakeExec implements CommandExec {
  _FakeExec({this.onRun});

  final ExecResult Function(String script, String? stdin)? onRun;
  final List<String> commands = [];
  final List<String?> stdins = [];

  @override
  Future<ExecResult> run(
    String script, {
    String? entry,
    String? stdin,
    Map<String, String>? env,
    OnExecOutput? onStdout,
    OnExecOutput? onStderr,
    Future<void>? cancel,
  }) async {
    commands.add(script);
    stdins.add(stdin);
    return onRun?.call(script, stdin) ??
        const ExecResult(exitCode: 0, stdout: '', stderr: '');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeServerNotifier extends ServerNotifier {
  _FakeServerNotifier(this._state, this._exec);

  final ServerState _state;
  final CommandExec _exec;
  int ensureCalls = 0;

  @override
  ServerState build(String id) => _state;

  @override
  Future<CommandExec> ensureScriptExec({
    VoidCallback? onSshDial,
    bool unattended = false,
  }) async {
    ensureCalls++;
    return _exec;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(initRustLibForTest);
  setUp(openTestDb);
  tearDown(closeTestDb);

  Future<(BuildContext, WidgetRef)> pumpHost(
    WidgetTester tester, {
    required _FakeServerNotifier notifier,
    required String serverId,
  }) async {
    late BuildContext ctx;
    late WidgetRef ref;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          serverProvider(serverId).overrideWith(() => notifier),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: app_locale.appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Consumer(
            builder: (context, r, _) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              ctx = context;
              ref = r;
              return const Scaffold(body: SizedBox.shrink());
            },
          ),
        ),
      ),
    );
    await tester.pump();
    return (ctx, ref);
  }

  testWidgets('label and icon map suspend, reboot, shutdown, and fallback', (
    tester,
  ) async {
    final spi = seedSshServer(id: 'p-1', name: 'Box1', host: '10.0.0.1');
    final notifier = _FakeServerNotifier(
      ServerState(spi: spi, conn: ServerConn.finished, status: InitStatus.status),
      _FakeExec(),
    );
    await pumpHost(tester, notifier: notifier, serverId: spi.id);

    expect(ServerPower.funcs, [
      ShellFunc.suspend,
      ShellFunc.reboot,
      ShellFunc.shutdown,
    ]);
    expect(ServerPower.label(ShellFunc.suspend), libL10n.suspend);
    expect(ServerPower.label(ShellFunc.reboot), libL10n.reboot);
    expect(ServerPower.label(ShellFunc.shutdown), libL10n.shutdown);
    expect(ServerPower.label(ShellFunc.status), ShellFunc.status.name);

    expect(ServerPower.icon(ShellFunc.suspend), Icons.stop);
    expect(ServerPower.icon(ShellFunc.reboot), Icons.restart_alt);
    expect(ServerPower.icon(ShellFunc.shutdown), Icons.power_off);
    expect(ServerPower.icon(ShellFunc.status), Icons.power_settings_new);
  });

  testWidgets('confirmAndRun executes command after confirmation and skips on cancel', (
    tester,
  ) async {
    final spi = seedSshServer(id: 'p-2', name: 'Prod', host: '10.0.0.2');
    final exec = _FakeExec();
    final notifier = _FakeServerNotifier(
      ServerState(spi: spi, conn: ServerConn.finished, status: InitStatus.status),
      exec,
    );
    final (ctx, ref) = await pumpHost(
      tester,
      notifier: notifier,
      serverId: spi.id,
    );

    // Cancel path does not execute
    final cancelFuture = ServerPower.confirmAndRun(
      ctx,
      ref,
      spi,
      ShellFunc.reboot,
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(
      find.text(
        libL10n.askContinue('${libL10n.reboot} ${libL10n.server}(Prod)'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.text(libL10n.cancel));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await cancelFuture;
    expect(notifier.ensureCalls, 0);

    // Confirm path executes
    final okFuture = ServerPower.confirmAndRun(
      ctx,
      ref,
      spi,
      ShellFunc.reboot,
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text(libL10n.ok));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await okFuture;
    expect(notifier.ensureCalls, 1);
    expect(exec.commands.length, 1);
  });

  testWidgets('suspend shows suspendTip once and persists showSuspendTip=false', (
    tester,
  ) async {
    Stores.setting.showSuspendTip.put(true);
    final spi = seedSshServer(id: 'p-3', name: 'Sleepy', host: '10.0.0.3');
    final exec = _FakeExec();
    final notifier = _FakeServerNotifier(
      ServerState(spi: spi, conn: ServerConn.finished, status: InitStatus.status),
      exec,
    );
    final (ctx, ref) = await pumpHost(
      tester,
      notifier: notifier,
      serverId: spi.id,
    );

    final future = ServerPower.confirmAndRun(
      ctx,
      ref,
      spi,
      ShellFunc.suspend,
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    // First sheet is suspendTip (no actions; dismiss via barrier tap)
    expect(find.text(app_locale.l10n.suspendTip), findsOneWidget);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();

    expect(Stores.setting.showSuspendTip.fetch(), isFalse);

    // Second sheet is confirmation; cancel it
    expect(
      find.text(
        libL10n.askContinue('${libL10n.suspend} ${libL10n.server}(Sleepy)'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.text(libL10n.cancel));
    await tester.pumpAndSettle();
    await future;
    expect(notifier.ensureCalls, 0);
  });

  testWidgets('pick presents all three power actions and runs chosen one', (
    tester,
  ) async {
    final spi = seedSshServer(id: 'p-4', name: 'PickerHost', host: '10.0.0.4');
    final exec = _FakeExec();
    final notifier = _FakeServerNotifier(
      ServerState(spi: spi, conn: ServerConn.finished, status: InitStatus.status),
      exec,
    );
    final (ctx, ref) = await pumpHost(
      tester,
      notifier: notifier,
      serverId: spi.id,
    );

    final future = ServerPower.pick(ctx, ref, spi);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text(app_locale.l10n.power), findsOneWidget);
    expect(find.text(libL10n.suspend), findsOneWidget);
    expect(find.text(libL10n.reboot), findsOneWidget);
    expect(find.text(libL10n.shutdown), findsOneWidget);

    await tester.tap(find.text(libL10n.shutdown));
    await tester.pumpAndSettle();
    if (find.text(libL10n.ok).evaluate().isNotEmpty &&
        find.text(app_locale.l10n.power).evaluate().isNotEmpty) {
      await tester.tap(find.text(libL10n.ok));
      await tester.pumpAndSettle();
    }

    // Confirmation sheet opens for shutdown
    expect(
      find.text(
        libL10n.askContinue('${libL10n.shutdown} ${libL10n.server}(PickerHost)'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.text(libL10n.ok));
    await tester.pumpAndSettle();
    await future;
    expect(notifier.ensureCalls, 1);
  });

  testWidgets(
    'confirmAndRun retries reboot with saved sudo password after EOF rejection (#2168)',
    (tester) async {
      final spi = seedSshServer(
        id: 'p-sudo',
        name: 'SudoHost',
        host: '10.0.0.5',
        user: 'ops',
      );
      SudoPassword.save(spi.id, 'saved-pw');
      addTearDown(SudoPassword.forgetAll);

      final exec = _FakeExec(
        onRun: (script, stdin) {
          if (stdin == null) {
            return const ExecResult(
              exitCode: 1,
              stdout: '',
              stderr: 'sudo: no password was provided\n',
            );
          }
          if (stdin == 'saved-pw\n') {
            return const ExecResult(exitCode: 0, stdout: '', stderr: '');
          }
          return const ExecResult(
            exitCode: 1,
            stdout: '',
            stderr: 'Sorry, try again.\n',
          );
        },
      );
      final notifier = _FakeServerNotifier(
        ServerState(
          spi: spi,
          conn: ServerConn.finished,
          status: InitStatus.status,
        ),
        exec,
      );
      final (ctx, ref) = await pumpHost(
        tester,
        notifier: notifier,
        serverId: spi.id,
      );

      final future = ServerPower.confirmAndRun(
        ctx,
        ref,
        spi,
        ShellFunc.reboot,
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text(libL10n.ok));
      await tester.pumpAndSettle();
      await future;

      expect(exec.commands, hasLength(2));
      expect(exec.stdins, [null, 'saved-pw\n']);
    },
  );
}
