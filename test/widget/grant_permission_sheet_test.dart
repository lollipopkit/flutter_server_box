import 'dart:async';

import 'package:dartssh2/dartssh2.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/core/ssh/exec.dart';
import 'package:server_box/core/utils/sudo_password.dart';
import 'package:server_box/data/model/server/monitor/monitor_http_credential.dart';
import 'package:server_box/data/model/server/server_exec.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/res/status.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/widget/grant_permission_sheet.dart';

import '../helpers/rust_lib_helper.dart';
import '../helpers/test_db.dart';

final class _FakeClient extends Fake implements SSHClient {
  _FakeClient(this.username);

  @override
  final String username;

  @override
  bool get isClosed => false;
}

final class _FakeSshExec extends SshExec {
  _FakeSshExec(String username) : super(_FakeClient(username));

  final calls = <({String script, String? entry, String? stdin})>[];

  @override
  Future<ExecResult> run(
    String script, {
    String? entry,
    Map<String, String>? env,
    String? stdin,
    OnExecOutput? onStdout,
    OnExecOutput? onStderr,
    Future<void>? cancel,
    bool isWindows = false,
    String? logLabel,
  }) async {
    calls.add((script: script, entry: entry, stdin: stdin));
    return const ExecResult(exitCode: 0, stdout: '', stderr: '');
  }
}

final class _NonSshExec implements CommandExec {
  final scripts = <String>[];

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
    scripts.add(script);
    return const ExecResult(exitCode: 0, stdout: '', stderr: '');
  }
}

final class _StubServerNotifier extends ServerNotifier {
  _StubServerNotifier(this._initial, this._execProvider);

  final ServerState _initial;
  final Future<CommandExec> Function() _execProvider;
  var closed = 0;

  @override
  ServerState build(String id) => _initial;

  @override
  Future<CommandExec> ensureExec({VoidCallback? onSshDial}) => _execProvider();

  @override
  void closeConnection() {
    closed++;
  }

  @override
  Future<void> refresh({bool interactive = false}) async {}
}

void main() {
  setUpAll(initRustLibForTest);

  setUp(() async {
    await openTestDb();
  });

  tearDown(() async {
    Toast.dismissAll();
    SudoPassword.forgetAll();
    await closeTestDb();
  });

  Spi dualSpi({ServerTransport? preferredTransport}) => Spi(
    id: 'dual-1',
    name: 'dual',
    ssh: const SshCredential(ip: '10.0.0.10', port: 22, user: 'alice'),
    monitorHttp: const MonitorHttpCredential(addr: 'https://10.0.0.10:3770'),
    preferredTransport: preferredTransport,
  );

  Future<void> pumpHost(
    WidgetTester tester, {
    required Spi spi,
    required ServerState initialState,
    required _StubServerNotifier Function() createNotifier,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [serverProvider(spi.id).overrideWith(createNotifier)],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: const [
            ...app_locale.appLocalizationsDelegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Consumer(
            builder: (context, ref, _) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              return Scaffold(
                body: ElevatedButton(
                  onPressed: () {
                    unawaited(
                      showGrantPermissionSheet(
                        context: context,
                        ref: ref,
                        spi: spi,
                        title: app_locale.l10n.permGrantGroupTitle('docker'),
                        subtitle: app_locale.l10n.permGrantGroupSub('docker'),
                        canApplyInApp: true,
                        appliedToast: app_locale.l10n.permGrantGroupApplied(
                          'docker',
                        ),
                        options: [
                          GrantPermissionOption(
                            label: 'docker',
                            commandsFor: grantGroupCommandsBuilder('docker'),
                            note: app_locale.l10n.permGrantGroupNote('docker'),
                            reconnectSsh: true,
                          ),
                        ],
                        onCompleted: () async {},
                      ),
                    );
                  },
                  child: const Text('open'),
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'disables in-app setup and avoids SSH username when Monitor is active',
    (tester) async {
      final spi = dualSpi(preferredTransport: ServerTransport.monitorHttp);
      final monitorExec = _NonSshExec();
      final state = ServerState(
        spi: spi,
        status: InitStatus.status,
        activeTransport: ServerTransport.monitorHttp,
      );

      await pumpHost(
        tester,
        spi: spi,
        initialState: state,
        createNotifier: () => _StubServerNotifier(state, () async => monitorExec),
      );

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.text(app_locale.l10n.smartPermApply), findsNothing);
      expect(find.text(app_locale.l10n.smartPermRecheck), findsOneWidget);
      // Display command uses $USER rather than the unrelated SSH user `alice`.
      final cmdText = tester
          .widgetList<SelectableText>(find.byType(SelectableText))
          .map((w) => w.data ?? '')
          .join('\n');
      expect(cmdText, contains(r'$USER'));
      expect(cmdText, isNot(contains('alice')));
    },
  );

  testWidgets(
    'refuses to run SSH-account script when ensureExec falls back to non-SSH',
    (tester) async {
      final spi = dualSpi(preferredTransport: ServerTransport.ssh);
      final monitorExec = _NonSshExec();
      final state = ServerState(
        spi: spi,
        status: InitStatus.status,
        activeTransport: ServerTransport.ssh,
      );

      await pumpHost(
        tester,
        spi: spi,
        initialState: state,
        createNotifier: () => _StubServerNotifier(state, () async => monitorExec),
      );

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.text(app_locale.l10n.smartPermApply), findsOneWidget);
      await tester.tap(find.text(app_locale.l10n.smartPermApply));
      await tester.pumpAndSettle();

      expect(monitorExec.scripts, isEmpty);
      expect(find.text(app_locale.l10n.smartPermFailed), findsOneWidget);
      expect(find.text(app_locale.l10n.smartPermApply), findsNothing);
      expect(find.text(app_locale.l10n.smartPermRecheck), findsOneWidget);
    },
  );

  testWidgets(
    'uses the authenticated SshExec username to generate and run the script',
    (tester) async {
      final spi = dualSpi(preferredTransport: ServerTransport.ssh);
      // Failover SSH credential authenticated as `bob`, differing from spi.ssh.user (`alice`).
      final sshExec = _FakeSshExec('bob');
      SudoPassword.remember(spi.id, 'secret');
      final state = ServerState(
        spi: spi,
        status: InitStatus.status,
        activeTransport: ServerTransport.ssh,
      );
      late _StubServerNotifier stub;

      await pumpHost(
        tester,
        spi: spi,
        initialState: state,
        createNotifier: () =>
            stub = _StubServerNotifier(state, () async => sshExec),
      );

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      await tester.tap(find.text(app_locale.l10n.smartPermApply));
      await tester.pumpAndSettle();

      expect(sshExec.calls, hasLength(1));
      expect(sshExec.calls.single.script, contains('bob'));
      expect(sshExec.calls.single.script, isNot(contains('alice')));
      expect(stub.closed, 1);
    },
  );
}
