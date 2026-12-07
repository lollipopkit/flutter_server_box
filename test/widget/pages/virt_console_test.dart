import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/app/tab.dart';
import 'package:server_box/data/model/virt/virt.dart';
import 'package:server_box/data/model/virt/virt_detail.dart';
import 'package:server_box/data/provider/app/session_requests.dart';
import 'package:server_box/data/provider/virt/virt.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/virt/console.dart';

import '../../helpers/test_db.dart';

const _serverId = 'srv-1';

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

class _FakeVirtHost extends VirtHostNotifier {
  _FakeVirtHost(this._kind);

  final VirtHostKind _kind;

  @override
  VirtHostState build(String serverId) => VirtHostState(
    serverId: serverId,
    kind: _kind,
  );
}

class _FakeHomeTab extends CurrentHomeTab {
  @override
  AppTab build() => AppTab.virt;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(openTestDb);
  tearDown(closeTestDb);

  Future<void> pumpConsole(
    WidgetTester tester, {
    required VirtGuest guest,
    required VirtGuestState state,
    Future<VirtGuestDetail>? detail,
    VirtConsoleKind? kind,
    VirtHostKind hostKind = VirtHostKind.pve,
    VoidCallback? onStart,
    VoidCallback? onRetryDetail,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          virtHostProvider(_serverId).overrideWith(() => _FakeVirtHost(hostKind)),
          currentHomeTabProvider.overrideWith(_FakeHomeTab.new),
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
                body: VirtConsoleView(
                  serverId: _serverId,
                  guest: guest,
                  state: state,
                  detail: detail,
                  kind: kind,
                  onStart: onStart,
                  onRetryDetail: onRetryDetail,
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pump();
  }

  test('defaultKind prefers vnc when available and falls back to text', () {
    expect(
      VirtConsoleView.defaultKind([VirtConsoleKind.text, VirtConsoleKind.vnc]),
      VirtConsoleKind.vnc,
    );
    expect(
      VirtConsoleView.defaultKind([VirtConsoleKind.text]),
      VirtConsoleKind.text,
    );
    expect(VirtConsoleView.defaultKind(const []), VirtConsoleKind.text);
  });

  testWidgets('VirtConsoleKindX exposes localized labels and icons', (
    tester,
  ) async {
    await pumpConsole(
      tester,
      guest: _guest(state: VirtGuestState.stopped),
      state: VirtGuestState.stopped,
    );

    expect(VirtConsoleKind.text.label, libL10n.terminal);
    expect(VirtConsoleKind.vnc.label, app_locale.l10n.virtConsoleGraphical);
    expect(VirtConsoleKind.text.icon, Icons.terminal);
    expect(VirtConsoleKind.vnc.icon, Icons.desktop_windows_outlined);
  });

  testWidgets('stopped guest shows inactive empty pane and invokes onStart', (
    tester,
  ) async {
    var started = false;
    await pumpConsole(
      tester,
      guest: _guest(state: VirtGuestState.stopped),
      state: VirtGuestState.stopped,
      onStart: () => started = true,
    );

    expect(find.byIcon(Icons.desktop_access_disabled_outlined), findsOneWidget);
    expect(find.text(libL10n.start), findsOneWidget);

    await tester.tap(find.text(libL10n.start));
    await tester.pump();
    expect(started, isTrue);
  });

  testWidgets('running guest shows loading spinner while detail future is pending', (
    tester,
  ) async {
    final completer = Completer<VirtGuestDetail>();
    await pumpConsole(
      tester,
      guest: _guest(),
      state: VirtGuestState.running,
      detail: completer.future,
    );

    expect(find.byType(SizedLoading), findsOneWidget);
  });

  testWidgets('shows error pane with retry action when detail future fails', (
    tester,
  ) async {
    var retried = false;
    final completer = Completer<VirtGuestDetail>();
    await pumpConsole(
      tester,
      guest: _guest(),
      state: VirtGuestState.running,
      detail: completer.future,
      onRetryDetail: () => retried = true,
    );
    completer.completeError(
      const VirtErr(type: VirtErrType.unreachable, message: 'host offline'),
    );
    await tester.pump();

    expect(find.byIcon(Icons.error_outline), findsOneWidget);
    expect(find.text(libL10n.retry), findsOneWidget);

    await tester.tap(find.text(libL10n.retry));
    await tester.pump();
    expect(retried, isTrue);
  });

  testWidgets('shows empty console pane when guest has no consoles', (
    tester,
  ) async {
    await pumpConsole(
      tester,
      guest: _guest(),
      state: VirtGuestState.running,
      detail: Future.value(const VirtGuestDetail(consoles: [])),
    );
    await tester.pump();

    expect(find.text(app_locale.l10n.virtConsoleNone), findsOneWidget);
  });

  testWidgets('renders VNC launcher by default when both consoles are present', (
    tester,
  ) async {
    await pumpConsole(
      tester,
      guest: _guest(),
      state: VirtGuestState.running,
      detail: Future.value(
        const VirtGuestDetail(
          consoles: [VirtConsoleKind.text, VirtConsoleKind.vnc],
        ),
      ),
    );
    await tester.pump();

    expect(find.text('web-01'), findsOneWidget);
    expect(find.text(app_locale.l10n.connect), findsOneWidget);
    expect(find.byIcon(Icons.desktop_windows_outlined), findsAtLeastNWidgets(1));
  });

  testWidgets('renders text launcher with serial tip on libvirt host', (
    tester,
  ) async {
    await pumpConsole(
      tester,
      guest: _guest(),
      state: VirtGuestState.running,
      kind: VirtConsoleKind.text,
      hostKind: VirtHostKind.libvirt,
      detail: Future.value(
        const VirtGuestDetail(consoles: [VirtConsoleKind.text]),
      ),
    );
    await tester.pump();

    expect(find.text('web-01'), findsOneWidget);
    expect(find.text(app_locale.l10n.connect), findsOneWidget);
    expect(find.text(app_locale.l10n.virtConsoleSerialTip), findsOneWidget);
  });
}
