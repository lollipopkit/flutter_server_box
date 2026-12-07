import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/server/firewall/firewalld.dart';
import 'package:server_box/data/model/server/firewall/ufw.dart';
import 'package:server_box/data/model/server/server.dart';
import 'package:server_box/data/model/server/server_exec.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/res/status.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/firewall/common.dart';
import 'package:server_box/view/widget/pullable_issue.dart';

import '../../helpers/rust_lib_helper.dart';
import '../../helpers/spi_fixture.dart';
import '../../helpers/test_db.dart';

class _FakeExec implements CommandExec {
  ExecResult nextResult = const ExecResult(exitCode: 0, stdout: 'ok', stderr: '');
  Object? nextError;
  final List<String> scripts = [];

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
    scripts.add(script);
    if (nextError case final err?) throw err;
    return nextResult;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeServerNotifier extends ServerNotifier {
  _FakeServerNotifier(this._state, this._exec);

  final ServerState _state;
  final CommandExec _exec;

  @override
  ServerState build(String id) => _state;

  @override
  Future<CommandExec> ensureExec({
    VoidCallback? onSshDial,
    bool unattended = false,
  }) async => _exec;
}

class _HarnessPage extends ConsumerStatefulWidget {
  const _HarnessPage({
    required this.host,
    required this.onReady,
    this.bodyBuilder,
  });

  final FirewallHost host;
  final void Function(_HarnessState state) onReady;
  final Widget Function(_HarnessState state)? bodyBuilder;

  @override
  ConsumerState<_HarnessPage> createState() => _HarnessState();
}

class _HarnessState extends ConsumerState<_HarnessPage>
    with FirewallView<_HarnessPage> {
  int refreshCalls = 0;

  @override
  FirewallHost get host => widget.host;

  @override
  Future<void> refresh() async {
    refreshCalls++;
  }

  @override
  Widget build(BuildContext context) {
    app_locale.l10n = AppLocalizations.of(context)!;
    context.setLibL10n();
    widget.onReady(this);
    return widget.bodyBuilder?.call(this) ?? const Scaffold(body: SizedBox.shrink());
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(initRustLibForTest);
  setUp(openTestDb);
  tearDown(closeTestDb);

  Future<_HarnessState> pumpHarness(
    WidgetTester tester, {
    required FirewallProbeResult probe,
    required _FakeExec exec,
    ValueChanged<FirewallKind>? onSwitch,
    Widget Function(_HarnessState state)? bodyBuilder,
  }) async {
    final spi = spiFixture(id: 'fw-1', name: 'FwHost', ip: '10.0.0.1');
    final notifier = _FakeServerNotifier(
      ServerState(spi: spi, conn: ServerConn.finished, status: InitStatus.status),
      exec,
    );
    final host = FirewallHost(
      spi: spi,
      probe: probe,
      accesses: const [
        FirewallAccess(via: FirewallAccessVia.ssh, port: 22),
      ],
      onSwitch: onSwitch ?? (_) {},
    );

    late _HarnessState state;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          serverProvider(spi.id).overrideWith(() => notifier),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: app_locale.appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: _HarnessPage(
            host: host,
            onReady: (s) => state = s,
            bodyBuilder: bodyBuilder,
          ),
        ),
      ),
    );
    await tester.pump();
    return state;
  }

  test('firewallAccessName formats SSH and Monitor ports', () {
    expect(
      firewallAccessName(const FirewallAccess(via: FirewallAccessVia.ssh, port: 22)),
      'SSH (TCP 22)',
    );
    expect(
      firewallAccessName(
        const FirewallAccess(via: FirewallAccessVia.monitor, port: 3770),
      ),
      'Monitor (TCP 3770)',
    );
  });

  testWidgets('error text mappers and planOf cover all ChangeError, UfwDraftIssue, and FirewalldInputIssue variants', (
    tester,
  ) async {
    final state = await pumpHarness(
      tester,
      probe: const FirewallProbeResult(ufw: true, root: true),
      exec: _FakeExec(),
    );

    expect(state.changeErrorText(const ChangeError.unchanged()), libL10n.empty);
    expect(
      state.changeErrorText(const ChangeError.noSuchRule()),
      libL10n.notExistFmt(app_locale.l10n.firewallRule),
    );
    expect(
      state.changeErrorText(const ChangeError.noSuchZone()),
      libL10n.notExistFmt(app_locale.l10n.firewallZone),
    );
    expect(
      state.changeErrorText(const ChangeError.draft(UfwDraftIssue.invalidPort)),
      app_locale.l10n.firewallInvalidPort,
    );
    expect(
      state.changeErrorText(
        const ChangeError.input(FirewalldInputIssue.invalidSource),
      ),
      app_locale.l10n.firewallInvalidSource,
    );

    for (final issue in UfwDraftIssue.values) {
      expect(state.draftIssueText(issue), isNotEmpty);
    }
    for (final issue in FirewalldInputIssue.values) {
      expect(state.inputIssueText(issue), isNotEmpty);
    }

    const samplePlan = Plan(
      commands: ['ufw reload'],
      effects: [],
      notes: [],
      destructive: false,
      confirm: false,
      keepOpen: [],
      keepOpenDefault: false,
      countdown: false,
    );
    expect(state.planOf(() => samplePlan), samplePlan);
    expect(state.planOf(() => throw const ChangeError.unchanged()), isNull);
    expect(state.planOf(() => throw const ChangeError.noSuchRule()), isNull);
  });

  testWidgets('UI helpers render switchAction, conflictBanner, statusHeader, sectionHeader, row, tags, and issue', (
    tester,
  ) async {
    FirewallKind? switched;
    bool? toggled;
    var added = 0;

    final state = await pumpHarness(
      tester,
      probe: const FirewallProbeResult(ufw: true, firewalld: true, root: true),
      exec: _FakeExec(),
      onSwitch: (k) => switched = k,
      bodyBuilder: (s) => s.firewallScaffold(
        actions: s.switchAction(FirewallKind.ufw),
        body: ListView(
          children: [
            ?s.conflictBanner(FirewallKind.ufw, on: true),
            s.card(
              Column(
                children: [
                  s.statusHeader(
                    active: true,
                    title: 'UFW',
                    subtitle: 'Active',
                    onToggle: (v) => toggled = v,
                  ),
                  s.sectionHeader('Rules', count: 2, onAdd: () => added++),
                  s.row(const Text('Rule 1'), s.greyTag('tcp')),
                  s.row(const Text('Rule 2'), null, last: true),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    expect(find.text(app_locale.l10n.firewallConflict), findsOneWidget);
    expect(find.text('UFW'), findsOneWidget);
    expect(find.text('Rules · 2'), findsOneWidget);
    expect(find.text('tcp'), findsOneWidget);

    // Conflict banner is null when off
    expect(state.conflictBanner(FirewallKind.ufw, on: false), isNull);

    // Toggle switch
    await tester.tap(find.byType(Switch));
    await tester.pump();
    expect(toggled, isFalse);

    // Tap add button in sectionHeader
    await tester.tap(find.byIcon(Icons.add));
    await tester.pump();
    expect(added, 1);

    // Switch backend via ContextMenuButton
    await tester.tap(find.text('ufw'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('firewalld'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(switched, FirewallKind.firewalld);

    // issue() states
    expect(state.issue(), isNull);
    state.rebuild(() => state.needsRoot = true);
    expect(state.issue(), isA<PullableIssueView>());
    state.rebuild(() {
      state.needsRoot = false;
      state.failure = 'boom';
    });
    expect(state.issue(), isA<PullableIssueView>());
  });

  testWidgets('read and run execute privileged scripts and update state', (
    tester,
  ) async {
    final exec = _FakeExec();
    final state = await pumpHarness(
      tester,
      probe: const FirewallProbeResult(ufw: true, root: true),
      exec: exec,
    );

    // Successful read
    exec.nextResult = const ExecResult(exitCode: 0, stdout: 'hello', stderr: '');
    final parsed = await state.read('echo hello', (s) => s.toUpperCase());
    expect(parsed, 'HELLO');
    expect(state.busy, isFalse);
    expect(state.failure, isNull);

    // Failed read sets failure
    exec.nextResult = const ExecResult(exitCode: 1, stdout: '', stderr: 'denied');
    final failed = await state.read('bad', (s) => s);
    expect(failed, isNull);
    expect(state.failure, 'denied');

    // Exception during read sets failure
    exec.nextError = StateError('io boom');
    final errored = await state.read('boom', (s) => s);
    expect(errored, isNull);
    expect(state.failure, contains('io boom'));

    // Successful run invokes refresh and returns true
    exec.nextError = null;
    exec.nextResult = const ExecResult(exitCode: 0, stdout: '', stderr: '');
    final ok = await state.run(['ufw status']);
    expect(ok, isTrue);
    expect(state.refreshCalls, 1);

    // Failed run still invokes refresh and returns false
    exec.nextResult = const ExecResult(exitCode: 1, stdout: '', stderr: 'err');
    final notOk = await state.run(['ufw bad']);
    expect(notOk, isFalse);
    expect(state.refreshCalls, 2);
  });

  testWidgets('apply runs immediately when confirm=false and shows warnings/keepOpen sheet when confirm=true', (
    tester,
  ) async {
    final exec = _FakeExec();
    final state = await pumpHarness(
      tester,
      probe: const FirewallProbeResult(ufw: true, root: true),
      exec: exec,
    );

    // confirm: false executes without sheet
    await state.apply(
      const Plan(
        commands: ['ufw reload'],
        effects: [],
        notes: [],
        destructive: false,
        confirm: false,
        keepOpen: [],
        keepOpenDefault: false,
        countdown: false,
      ),
    );
    expect(exec.scripts.length, 1);
    expect(state.refreshCalls, 1);

    // confirm: true with worse effects, reloadLoses note, and keepOpen checkbox
    const ssh = FirewallAccess(via: FirewallAccessVia.ssh, port: 22);
    final confirmFuture = state.apply(
      const Plan(
        commands: ['ufw enable'],
        effects: [
          Effect(
            access: ssh,
            before: FirewallReach.open,
            after: FirewallReach.blocked,
            later: false,
            worse: true,
          ),
          Effect(
            access: ssh,
            before: FirewallReach.open,
            after: FirewallReach.unknown,
            later: false,
            worse: true,
          ),
        ],
        notes: [PlanNote.reloadLoses],
        destructive: true,
        confirm: true,
        keepOpen: ['ufw allow 22/tcp'],
        keepOpenDefault: true,
        countdown: false,
      ),
      message: 'Enable firewall?',
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Enable firewall?'), findsOneWidget);
    expect(find.text(app_locale.l10n.firewallReloadLoses), findsOneWidget);
    expect(
      find.text(app_locale.l10n.firewallWillRefuseFmt('SSH (TCP 22)')),
      findsOneWidget,
    );
    expect(
      find.text(app_locale.l10n.firewallMayRefuseFmt('SSH (TCP 22)')),
      findsOneWidget,
    );
    expect(find.text(app_locale.l10n.firewallKeepAccess), findsOneWidget);

    // Toggle keepOpen off and confirm
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pump();
    await tester.tap(find.text(libL10n.ok));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await confirmFuture;

    expect(exec.scripts.length, 2);
    expect(state.refreshCalls, 2);
  });

  testWidgets('askText returns trimmed input on OK and null on cancel', (
    tester,
  ) async {
    final state = await pumpHarness(
      tester,
      probe: const FirewallProbeResult(ufw: true, root: true),
      exec: _FakeExec(),
    );

    // Confirm with trimmed text
    final okFuture = state.askText(
      title: 'Add port',
      label: 'Port',
      initial: '  8080/tcp  ',
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Add port'), findsOneWidget);
    await tester.tap(find.text(libL10n.ok));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(await okFuture, '8080/tcp');

    // Cancel returns null
    final cancelFuture = state.askText(
      title: 'Add port',
      label: 'Port',
      initial: '443/tcp',
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text(libL10n.cancel));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(await cancelFuture, isNull);
  });
}
