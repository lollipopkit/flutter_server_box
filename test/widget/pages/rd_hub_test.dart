import 'dart:ui' show Tristate;

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/server/remote_desktop.dart';
import 'package:server_box/data/provider/remote_desktop.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/src/rust/api/remote_desktop.dart' as ffi;
import 'package:server_box/view/page/remote_desktop/hub.dart';
import 'package:server_box/view/page/remote_desktop/profile_edit.dart';

import '../../helpers/route_fixture.dart';
import '../../helpers/test_db.dart';

class _FakeRemoteDesktopSessions extends RemoteDesktopSessions {
  _FakeRemoteDesktopSessions(this._initial);

  final RemoteDesktopSessionsState _initial;
  final List<String> selected = [];
  final List<String> closed = [];
  final List<RemoteDesktopProfile> opened = [];

  @override
  RemoteDesktopSessionsState build() => _initial;

  @override
  void select(String id) {
    selected.add(id);
    state = state.select(id);
  }

  @override
  Future<void> close(String id) async {
    closed.add(id);
    state = state.remove(id);
  }

  @override
  String open(
    RemoteDesktopProfile profile, {
    String? sessionPassword,
    int width = 1280,
    int height = 720,
    int scaleFactor = 100,
  }) {
    opened.add(profile);
    state = state
        .put(RemoteDesktopSessionView(profile: profile, visible: true))
        .select(profile.id);
    return profile.id;
  }
}

void main() {
  setUp(openTestDb);
  tearDown(closeTestDb);

  testWidgets('RemoteDesktopHub filters by server and dispatches connect, edit, select, and add', (
    tester,
  ) async {
    final s1 = seedSshServer(id: 's1', name: 'pve-home', host: '10.0.0.2');
    final s2 = seedSshServer(id: 's2', name: 'gpu01', host: '10.0.0.8');
    const p1 = RemoteDesktopProfile(
      id: 'p1',
      serverId: 's1',
      name: 'Win11 Dev',
      protocol: RemoteDesktopProtocol.rdp,
      port: 3389,
    );
    const p2 = RemoteDesktopProfile(
      id: 'p2',
      serverId: 's2',
      name: 'Ubuntu KDE',
      protocol: RemoteDesktopProtocol.vnc,
      port: 5901,
    );
    const pDirect = RemoteDesktopProfile(
      id: 'p3',
      name: 'Office PC',
      protocol: RemoteDesktopProtocol.rdp,
      host: '192.168.1.50',
      port: 3389,
    );
    final runningSession = RemoteDesktopSessionView(
      profile: p1,
      connectionState: ffi.RemoteDesktopConnectionState.connected,
    );

    RemoteDesktopProfile? connected;
    RemoteDesktopProfile? edited;
    String? selectedSession;
    var addCount = 0;

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: app_locale.appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              return RemoteDesktopHub(
                profiles: const [p1, p2, pDirect],
                sessions: RemoteDesktopSessionsState(
                  sessions: {runningSession.id: runningSession},
                  activeId: runningSession.id,
                ),
                servers: {'s1': s1, 's2': s2},
                onConnectProfile: (p) => connected = p,
                onEditProfile: (p) => edited = p,
                onSelectSession: (id) => selectedSession = id,
                onAddProfile: () => addCount++,
              );
            },
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byKey(const ValueKey('rd:hub:session:p1')), findsOneWidget);
    expect(find.byKey(const ValueKey('rd:hub:profile:p2')), findsOneWidget);
    expect(find.byKey(const ValueKey('rd:hub:profile:p3')), findsOneWidget);
    expect(find.text('SSH · pve-home'), findsOneWidget);
    expect(find.text('SSH · gpu01'), findsOneWidget);
    expect(find.byKey(const ValueKey('rd:hub:filter:direct')), findsOneWidget);

    // Filter to direct shows only direct profile.
    await tester.tap(find.byKey(const ValueKey('rd:hub:filter:direct')));
    await tester.pump();
    expect(find.byKey(const ValueKey('rd:hub:profile:p3')), findsOneWidget);
    expect(find.byKey(const ValueKey('rd:hub:session:p1')), findsNothing);
    expect(find.byKey(const ValueKey('rd:hub:profile:p2')), findsNothing);

    // Filter to s2 hides p1 session and direct profile.
    await tester.tap(find.byKey(const ValueKey('rd:hub:filter:s2')));
    await tester.pump();
    expect(find.byKey(const ValueKey('rd:hub:session:p1')), findsNothing);
    expect(find.byKey(const ValueKey('rd:hub:profile:p2')), findsOneWidget);

    // Tap p2 edit and connect.
    await tester.tap(find.byKey(const ValueKey('rd:hub:edit:p2')));
    await tester.pump();
    expect(edited, p2);

    await tester.tap(find.byKey(const ValueKey('rd:hub:profile:p2')));
    await tester.pump();
    expect(connected, p2);

    // Reset filter and tap running session.
    await tester.tap(find.byKey(const ValueKey('rd:hub:filter:all')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('rd:hub:session:p1')));
    await tester.pump();
    expect(selectedSession, 'p1');

    await tester.tap(find.byIcon(Icons.add));
    await tester.pump();
    expect(addCount, 1);
  });

  testWidgets('RemoteDesktopHub exposes filter selected semantics and keeps edited profile visible under its new route', (
    tester,
  ) async {
    final s1 = seedSshServer(id: 's1', name: 'pve-home', host: '10.0.0.2');
    const runningOnServer = RemoteDesktopProfile(
      id: 'p1',
      serverId: 's1',
      name: 'Win11 Dev',
      protocol: RemoteDesktopProtocol.rdp,
      port: 3389,
    );
    // Saved profile was edited to Direct while the session still runs via s1.
    const editedToDirect = RemoteDesktopProfile(
      id: 'p1',
      name: 'Win11 Dev',
      protocol: RemoteDesktopProtocol.rdp,
      host: '192.168.1.50',
      port: 3389,
    );
    final runningSession = RemoteDesktopSessionView(
      profile: runningOnServer,
      connectionState: ffi.RemoteDesktopConnectionState.connected,
    );

    final semantics = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: app_locale.appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Builder(
              builder: (context) {
                app_locale.l10n = AppLocalizations.of(context)!;
                context.setLibL10n();
                return RemoteDesktopHub(
                  profiles: const [editedToDirect],
                  sessions: RemoteDesktopSessionsState(
                    sessions: {runningSession.id: runningSession},
                    activeId: runningSession.id,
                  ),
                  servers: {'s1': s1},
                  onConnectProfile: (_) {},
                  onEditProfile: (_) {},
                  onSelectSession: (_) {},
                  onAddProfile: () {},
                );
              },
            ),
          ),
        ),
      );
      await tester.pump();

      // Filter chip exposes selected semantics.
      final allChip = tester.getSemantics(
        find.byKey(const ValueKey('rd:hub:filter:all')),
      );
      expect(allChip.flagsCollection.isSelected, Tristate.isTrue);
      final directChipBefore = tester.getSemantics(
        find.byKey(const ValueKey('rd:hub:filter:direct')),
      );
      expect(directChipBefore.flagsCollection.isSelected, Tristate.isFalse);

      // Under Direct filter, the running s1 session is hidden, so the saved
      // Direct profile remains visible.
      await tester.tap(find.byKey(const ValueKey('rd:hub:filter:direct')));
      await tester.pump();
      expect(
        tester
            .getSemantics(find.byKey(const ValueKey('rd:hub:filter:direct')))
            .flagsCollection
            .isSelected,
        Tristate.isTrue,
      );
      expect(find.byKey(const ValueKey('rd:hub:session:p1')), findsNothing);
      expect(find.byKey(const ValueKey('rd:hub:profile:p1')), findsOneWidget);
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('openRemoteDesktop prompts to replace or resume when live session endpoint differs', (
    tester,
  ) async {
    const liveProfile = RemoteDesktopProfile(
      id: 'p1',
      serverId: 's1',
      name: 'Win11 Dev',
      protocol: RemoteDesktopProtocol.rdp,
      host: '127.0.0.1',
      port: 3389,
      password: 'pw',
    );
    const editedProfile = RemoteDesktopProfile(
      id: 'p1',
      name: 'Win11 Dev',
      protocol: RemoteDesktopProtocol.rdp,
      host: '192.168.1.50',
      port: 3389,
      password: 'pw',
    );
    final fake = _FakeRemoteDesktopSessions(
      RemoteDesktopSessionsState(
        sessions: {
          'p1': RemoteDesktopSessionView(
            profile: liveProfile,
            connectionState: ffi.RemoteDesktopConnectionState.connected,
          ),
        },
        activeId: 'p1',
      ),
    );

    late WidgetRef capturedRef;
    late BuildContext capturedContext;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          remoteDesktopSessionsProvider.overrideWith(() => fake),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: app_locale.appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Consumer(
            builder: (context, ref, _) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              capturedRef = ref;
              capturedContext = context;
              return const Scaffold(body: SizedBox.shrink());
            },
          ),
        ),
      ),
    );
    await tester.pump();

    // 1. Choosing resume focuses existing session without closing/reopening.
    final resumeFuture = openRemoteDesktop(
      capturedContext,
      capturedRef,
      editedProfile,
      switchToTab: false,
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('rd:connect:replace')), findsOneWidget);
    expect(find.byKey(const ValueKey('rd:connect:resume')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('rd:connect:resume')));
    await tester.pumpAndSettle();
    expect(await resumeFuture, isTrue);
    expect(fake.selected, ['p1']);
    expect(fake.closed, isEmpty);
    expect(fake.opened, isEmpty);

    // 2. Choosing replace closes the old session and opens the edited endpoint.
    final replaceFuture = openRemoteDesktop(
      capturedContext,
      capturedRef,
      editedProfile,
      switchToTab: false,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('rd:connect:replace')));
    await tester.pumpAndSettle();
    expect(await replaceFuture, isTrue);
    expect(fake.closed, ['p1']);
    expect(fake.opened, [editedProfile]);
  });
}
