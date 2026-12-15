import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:fl_lib/fl_lib.dart' show ContextMenuButton;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/monitor/terminal.dart';
import 'package:server_box/data/model/app/tab.dart';
import 'package:server_box/data/model/server/monitor/monitor_access.dart';
import 'package:server_box/data/model/server/monitor/monitor_capabilities.dart';
import 'package:server_box/data/model/terminal/shell_backend.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/data/terminal/terminal_session.dart';
import 'package:server_box/data/terminal/terminal_source.dart';
import 'package:server_box/data/terminal/tmux/tmux_export.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/ssh/page/page.dart';
import 'package:server_box/view/page/ssh/widget/tmux_window_bar.dart';

import '../helpers/route_fixture.dart';
import '../helpers/test_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    await openTestDb();
    Stores.setting.sshTermHelpShown.put(true);
    Stores.setting.virtualKeyIntroShown.put(true);
  });

  tearDown(() async {
    await closeTestDb();
  });

  /// Mounts a page on a tab-held tmux session, removes it ([handOff] first
  /// when asked) and mounts another on the same session.
  Future<void> remount(WidgetTester tester, {required bool handOff}) async {
      final spi = seedSshServer(id: 'srv-1', name: 'web', host: '10.0.0.1', user: 'u');
      final rawShell = _FakeTmuxControlShell();
      final controlClient = TmuxControlClient(rawShell);
      final tmuxShell = TmuxControlShellSession(controlClient, rawShell);

      final init = controlClient.initialize();
      rawShell.emit('\x1bP1000p%begin 1 100 1\n%end 1 100 1\n');
      await init;

      final session = TerminalSession(source: ServerSource(spi));
      session.tmux.attach(controlClient);
      session.tmux.saveState(sessionName: 'main', windowIndex: 0);
      session.bindForeground(tmuxShell);

      final oldKey = GlobalKey<SSHPageState>();
      final newKey = GlobalKey<SSHPageState>();
      final visible = ValueNotifier(true);
      addTearDown(visible.dispose);

      Widget wrap(Widget child) => ProviderScope(
        child: MaterialApp(
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: child),
        ),
      );

      // 1. Mount the original page holding the tmux session.
      await tester.pumpWidget(
        wrap(
          SSHPage(
            key: oldKey,
            args: SshPageArgs(
              source: ServerSource(spi),
              session: session,
              notFromTab: false,
              visibleListenable: visible,
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(TmuxWindowBar), findsOneWidget);
      expect(find.text('main'), findsOneWidget);

      // 2. Dispose the original page, handing the session off first if asked.
      final handedOff = handOff ? oldKey.currentState!.handOff() : session;
      expect(handedOff, same(session));

      await tester.pumpWidget(wrap(const SizedBox.shrink()));
      await tester.pump(const Duration(milliseconds: 50));

      // The live tmux client must still be attached to the session.
      expect(session.tmux.client, same(controlClient));
      expect(session.tmux.currentSessionName, 'main');

      // 3. Mount the adopting page with the handed-off session.
      await tester.pumpWidget(
        wrap(
          SSHPage(
            key: newKey,
            args: SshPageArgs(
              source: ServerSource(spi),
              session: handedOff,
              notFromTab: false,
              visibleListenable: visible,
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byType(TmuxWindowBar), findsOneWidget);
      expect(find.text('main'), findsOneWidget);

      // 4. Emit new tmux pane output and verify it reaches the adopting page.
      rawShell.emit('%output %0 hello-after-handoff\r\n');
      await tester.pump(const Duration(milliseconds: 50));
      session.drainOutput();

      expect(newKey.currentState!.session.screenText, contains('hello-after-handoff'));

      // Clean up widget tree & session timers.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
      session.close();
      rawShell.close();
  }

  testWidgets(
    'handing off a tmux session keeps the client alive after old page dispose',
    (tester) => remount(tester, handOff: true),
  );

  testWidgets(
    'a page removed from its tab leaves the session running for the next one',
    (tester) => remount(tester, handOff: false),
  );

  test('SshPageArgs.embeddedIn preserves onSession and onReveal', () {
    final spi = seedSshServer(id: 'srv-1', name: 'web', host: '10.0.0.1', user: 'u');
    void onSession(TerminalSession s) {}
    void onReveal() {}
    final visible = ValueNotifier(true);
    addTearDown(visible.dispose);

    final args = SshPageArgs(
      source: ServerSource(spi),
      onSession: onSession,
      onReveal: onReveal,
    );
    final embedded = args.embeddedIn(AppTab.virt, visible: visible);

    expect(embedded.onSession, same(onSession));
    expect(embedded.onReveal, same(onReveal));
    expect(embedded.notFromTab, isFalse);
    expect(embedded.homeTab, AppTab.virt);
  });

  testWidgets(
    'standalone Monitor overflow menu shows tmux when supported and hides trySudo',
    (tester) async {
      final spi = seedMonitorServer(
        id: 'srv-mon-menu',
        name: 'mon',
        url: 'https://10.0.0.9:3770',
      );
      final rawShell = _FakeTmuxControlShell();
      final session = TerminalSession(source: ServerSource(spi))
        ..adopt(
          null,
          granted: MonitorAccess.granted,
          agentCapabilities: const MonitorCapabilities(
            features: {MonitorFeature.tmuxControl},
          ),
          viaHop: false,
        )
        ..bindForeground(rawShell);
      expect(session.backend, isA<MonitorShellBackend>());
      expect(session.backend!.supportsTmux, isTrue);

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: SSHPage(
              args: SshPageArgs(
                source: ServerSource(spi),
                session: session,
                notFromTab: true,
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));

      final moreBtn = find.byType(ContextMenuButton);
      expect(moreBtn, findsOneWidget);
      await tester.tap(moreBtn);
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      expect(find.text('tmux'), findsOneWidget);
      final ctx = tester.element(find.byType(SSHPage));
      expect(find.text(ctx.l10n.trySudo), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
      session.close();
      rawShell.close();
    },
  );
}

final class _FakeTmuxControlShell implements ShellSession {
  final _stdout = StreamController<Uint8List>.broadcast(sync: true);
  final _done = Completer<void>();
  int _cmdId = 0;

  @override
  Stream<Uint8List>? get stdout => _stdout.stream;

  @override
  Stream<Uint8List>? get stderr => null;

  @override
  Future<void> get done => _done.future;

  void emit(String text) {
    if (!_stdout.isClosed) {
      _stdout.add(Uint8List.fromList(utf8.encode(text)));
    }
  }

  @override
  void write(List<int> data) {
    final text = utf8.decode(data);
    for (final line in text.split('\n')) {
      final cmd = line.trim();
      if (cmd.isEmpty) continue;
      _respond(cmd);
    }
  }

  void _respond(String command) {
    _cmdId++;
    if (command.startsWith('display-message')) {
      _result('\$0\tmain\t1000');
    } else if (command.startsWith('list-sessions')) {
      _result('\$0\tmain\t1\t1');
    } else if (command.startsWith('list-windows')) {
      _result('@0\t0\tshell\t1\t0');
    } else if (command.startsWith('list-panes -s')) {
      _result('%0\t@0');
    } else if (command.startsWith('list-panes')) {
      _result('%0\t0\t1\tshell\tzsh\t0\t0\t24');
    } else if (command.startsWith('capture-pane')) {
      _result('initial');
    } else {
      _result('');
    }
  }

  void _result(String output) {
    final lines = output.isEmpty ? '' : '$output\n';
    emit('%begin 2 $_cmdId 1\n$lines%end 2 $_cmdId 1\n');
  }

  @override
  void resizeTerminal(int width, int height) {}

  @override
  void close() {
    if (!_done.isCompleted) _done.complete();
    unawaited(_stdout.close());
  }
}
