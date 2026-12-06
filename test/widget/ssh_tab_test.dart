import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/provider/app/session_requests.dart';
import 'package:server_box/data/provider/tag_registry.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/setting/app_page.dart';
import 'package:server_box/view/page/ssh/page/page.dart';
import 'package:server_box/view/page/ssh/tab.dart';

import '../helpers/spi_fixture.dart';
import '../helpers/test_db.dart';

/// The terminal tab: what a cold start opens, and what its bar offers.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('server-box-sshtab-');
    await openTestDb();
    // In memory: this tree writes as it builds, and a test has no
    // business leaving a database behind.
    // The rail draws each server's distribution mark, which reads this.
  });

  tearDown(() async {
    await closeTestDb();
    await tempDir.delete(recursive: true);
  });

  Future<void> pump(
    WidgetTester tester, {
    Size size = const Size(1200, 900),
    double textScale = 1.0,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          // In a Scaffold, as the home page hosts it: the tab strip's buttons
          // are `InkWell`s and want a Material above them.
          home: const Scaffold(body: SSHTabPage()),
        ),
      ),
    );
    // Counted out: a page holding terminals always has something scheduled.
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('a cold start opens no terminal', (tester) async {
    // A terminal left open in the last run is not reopened.
    Stores.server.put(spiFixture(id: 'srv-1', name: 'web', ip: 'h', user: 'u'));

    await pump(tester);

    expect(find.byType(SSHPage), findsNothing);
  });

  testWidgets('terminal settings are editable from the terminal page', (
    tester,
  ) async {
    await pump(tester);

    expect(
      find.byKey(const ValueKey('terminal-settings')),
      findsOneWidget,
      reason: 'a split terminal page should not show the action twice',
    );
    await tester.tap(
      find.byKey(const ValueKey('terminal-settings')).hitTestable().first,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(SettingsSectionPage), findsOneWidget);
    expect(find.text(l10n.wakeLock), findsOneWidget);

    final wakeLock = find.ancestor(
      of: find.text(l10n.wakeLock),
      matching: find.byType(ListTile),
    );
    await tester.tap(
      find.descendant(of: wakeLock, matching: find.byType(Switch)),
    );
    await tester.pump();

    expect(Stores.setting.sshWakeLock.fetch(), isFalse);
  });

  group('the text view', () {
    /// A phone's terminal leaves timers running; they end with the tree.
    Future<void> closeAll(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(minutes: 1));
    }

    Future<void> openOnPhone(WidgetTester tester) async {
      // A phone opens the terminal's help once; not what this is about.
      Stores.setting.sshTermHelpShown.put(true);
      final spi = spiFixture(id: 'srv-1', name: 'web', ip: 'h', user: 'u');
      Stores.server.put(spi);
      await pump(tester, size: const Size(400, 800));
      ProviderScope.containerOf(
        tester.element(find.byType(SSHTabPage)),
      ).read(terminalRequestsProvider.notifier).add(spi);
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(find.byType(SSHPage), findsOneWidget);
    }

    testWidgets('is behind the menu, taking no button from the bar', (
      tester,
    ) async {
      await openOnPhone(tester);
      expect(find.byTooltip(l10n.termTextView), findsNothing);

      await tester.tap(find.byType(ContextMenuButton));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text(l10n.termTextView), findsOneWidget);
      await closeAll(tester);
    });

    testWidgets('is a button of its own for a screen reader', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(accessibleNavigation: true);
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await openOnPhone(tester);
      expect(find.byTooltip(l10n.termTextView), findsOneWidget);
      await closeAll(tester);
    });
  });

  group('redesigned terminal tab', () {
    Future<void> closeAll(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(minutes: 1));
    }

    Future<void> settleFrames(WidgetTester tester, [int count = 20]) async {
      for (var i = 0; i < count; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    testWidgets(
      'wide launchpad opens session, shows protocol header & overflow, and live pill jumps without duplicating',
      (tester) async {
        Stores.setting.sshTermHelpShown.put(true);
        final web = spiFixture(
          id: 'srv-web',
          name: 'prod-web',
          ip: '10.0.0.10',
          user: 'ops',
        );
        final db = spiFixture(
          id: 'srv-db',
          name: 'prod-db',
          ip: '10.0.0.20',
          user: 'dba',
        );
        Stores.server.put(web);
        Stores.server.put(db);

        await pump(tester, size: const Size(1200, 900));

        // Cold start shows the launchpad quick-launch cards without a duplicate rail.
        expect(find.byType(SSHPage), findsNothing);
        expect(find.byKey(ValueKey(web.id)), findsOneWidget);
        expect(find.byKey(ValueKey('srv-${web.id}')), findsNothing);

        // Tapping the launchpad card opens a terminal and reveals the side rail.
        await tester.tap(find.byKey(ValueKey(web.id)));
        await settleFrames(tester);

        expect(find.byType(SSHPage), findsOneWidget);
        expect(find.byKey(ValueKey('srv-${web.id}')), findsOneWidget);
        expect(find.text('SSH'), findsAtLeastNWidgets(1));
        expect(find.text(l10n.termLiveSessions(1)), findsOneWidget);

        // Wide header overflow menu exposes "New shell here".
        await tester.tap(find.byType(ContextMenuButton));
        await settleFrames(tester, 8);
        expect(find.text(l10n.termNewShellHere), findsOneWidget);

        await tester.tap(find.text(l10n.termNewShellHere));
        await settleFrames(tester);

        // Same server now has 2 live sessions.
        expect(find.text(l10n.termLiveSessions(2)), findsOneWidget);

        // Open db from the rail so active session switches away from web.
        await tester.tap(find.byKey(ValueKey('srv-${db.id}')));
        await settleFrames(tester);
        expect(find.text(l10n.termLiveSessions(1)), findsOneWidget);

        // Verify db is currently active in the wide session header before tap,
        // with its private remote address hidden at rest.
        final appBar = find.byType(CustomAppBar);
        expect(
          find.descendant(of: appBar, matching: find.text('prod-db')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: appBar, matching: find.text(db.displayAddr)),
          findsNothing,
        );

        // Tapping web's live-count pill jumps back to web without opening a 3rd shell.
        final webRailRow = find.byKey(ValueKey('srv-${web.id}'));
        await tester.tap(
          find.descendant(
            of: webRailRow,
            matching: find.text(l10n.termLiveSessions(2)),
          ),
        );
        await settleFrames(tester, 10);
        expect(
          find.descendant(of: appBar, matching: find.text('prod-web')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: appBar, matching: find.text(web.displayAddr)),
          findsNothing,
        );
        expect(find.text(l10n.termLiveSessions(2)), findsOneWidget);
        expect(find.text(l10n.termLiveSessions(3)), findsNothing);

        await closeAll(tester);
      },
    );

    testWidgets('tag filter narrows servers in rail and launchpad', (
      tester,
    ) async {
      final web = spiFixture(
        id: 'srv-prod',
        name: 'prod-api',
        ip: '10.0.1.1',
        user: 'root',
        tags: ['prod'],
      );
      final dev = spiFixture(
        id: 'srv-dev',
        name: 'dev-box',
        ip: '10.0.1.2',
        user: 'root',
        tags: ['dev'],
      );
      Stores.server.put(web);
      Stores.server.put(dev);

      await pump(tester, size: const Size(1200, 900));

      expect(find.byKey(ValueKey(web.id)), findsOneWidget);
      expect(find.byKey(ValueKey(dev.id)), findsOneWidget);

      await tester.tap(find.text('prod').first);
      await settleFrames(tester, 8);

      expect(find.byKey(ValueKey(web.id)), findsOneWidget);
      expect(find.byKey(ValueKey(dev.id)), findsNothing);

      await tester.tap(find.text(libL10n.all).first);
      await settleFrames(tester, 8);

      expect(find.byKey(ValueKey(dev.id)), findsOneWidget);
    });

    testWidgets(
      'phone shows 1-tap session strip and returns to launchpad with running card',
      (tester) async {
        Stores.setting.sshTermHelpShown.put(true);
        final web = spiFixture(
          id: 'srv-p1',
          name: 'edge-1',
          ip: '10.1.0.1',
          user: 'ops',
        );
        final db = spiFixture(
          id: 'srv-p2',
          name: 'edge-2',
          ip: '10.1.0.2',
          user: 'ops',
        );
        Stores.server.put(web);
        Stores.server.put(db);

        await pump(tester, size: const Size(400, 800));

        // Open two sessions via terminal requests.
        final container = ProviderScope.containerOf(
          tester.element(find.byType(SSHTabPage)),
        );
        container.read(terminalRequestsProvider.notifier).add(web);
        await settleFrames(tester);
        container.read(terminalRequestsProvider.notifier).add(db);
        await settleFrames(tester);

        // Quick session strip exposes both sessions and the pinned launchpad "+".
        final tabBar = find.byType(SessionTabBar);
        expect(find.byTooltip(libL10n.select), findsOneWidget);
        expect(
          find.descendant(of: tabBar, matching: find.text('edge-2')),
          findsOneWidget,
        );

        // 1-tap switch to edge-1 via strip and confirm active tab updates.
        final edge1StripPill = find.byWidgetPredicate(
          (w) =>
              w is Material &&
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith('strip-'),
        );
        expect(edge1StripPill, findsNWidgets(2));
        await tester.tap(
          find.descendant(of: edge1StripPill.first, matching: find.text('edge-1')),
        );
        await settleFrames(tester, 10);
        expect(
          find.descendant(of: tabBar, matching: find.text('edge-1')),
          findsOneWidget,
        );

        // Open launchpad via the pinned "+" button.
        await tester.tap(find.byTooltip(libL10n.select));
        await settleFrames(tester, 10);

        // Launchpad displays Running section and live-count pills for both servers,
        // while keeping remote server IPs hidden at rest until revealed via menu.
        expect(find.text(libL10n.running.toUpperCase()), findsOneWidget);
        expect(find.text(l10n.termLiveSessions(1)), findsNWidgets(2));
        expect(find.text(web.displayAddr), findsNothing);
        expect(find.text(db.displayAddr), findsNothing);

        final webTile = find.byKey(ValueKey(web.id));
        await tester.tap(
          find.descendant(
            of: webTile,
            matching: find.byType(ContextMenuButton),
          ),
        );
        await settleFrames(tester, 8);
        await tester.tap(find.text(libL10n.host));
        await settleFrames(tester, 8);
        expect(find.text(web.displayAddr), findsOneWidget);
        expect(find.text(db.displayAddr), findsNothing);

        // Tapping edge-2's live-count pill jumps straight back to edge-2 without
        // creating a duplicate third session.
        final dbTile = find.byKey(ValueKey(db.id));
        await tester.tap(
          find.descendant(
            of: dbTile,
            matching: find.text(l10n.termLiveSessions(1)),
          ),
        );
        await settleFrames(tester, 10);
        expect(
          find.descendant(of: tabBar, matching: find.text('edge-2')),
          findsOneWidget,
        );
        expect(edge1StripPill, findsNWidgets(2));

        await closeAll(tester);
      },
    );

    testWidgets(
      'resizing across split and narrow breakpoints preserves live SSHPage state',
      (tester) async {
        Stores.setting.sshTermHelpShown.put(true);
        final web = spiFixture(
          id: 'srv-resize-1',
          name: 'node-a',
          ip: '10.2.0.1',
          user: 'ops',
        );
        final db = spiFixture(
          id: 'srv-resize-2',
          name: 'node-b',
          ip: '10.2.0.2',
          user: 'ops',
        );
        Stores.server.put(web);
        Stores.server.put(db);

        await pump(tester, size: const Size(1200, 900));

        await tester.tap(find.byKey(ValueKey(web.id)));
        await settleFrames(tester);
        await tester.tap(find.byKey(ValueKey('srv-${db.id}')));
        await settleFrames(tester);

        final statesBefore = tester
            .stateList<SSHPageState>(find.byType(SSHPage, skipOffstage: false))
            .toList();
        expect(statesBefore, hasLength(2));

        // Shrink across breakpoint to narrow layout and expand back.
        tester.view.physicalSize = const Size(400, 800);
        await settleFrames(tester, 10);
        final statesNarrow = tester
            .stateList<SSHPageState>(find.byType(SSHPage, skipOffstage: false))
            .toList();
        expect(statesNarrow, hasLength(2));
        for (var i = 0; i < statesBefore.length; i++) {
          expect(identical(statesBefore[i], statesNarrow[i]), isTrue);
        }

        tester.view.physicalSize = const Size(1200, 900);
        await settleFrames(tester, 10);
        final statesAfter = tester
            .stateList<SSHPageState>(find.byType(SSHPage, skipOffstage: false))
            .toList();
        expect(statesAfter, hasLength(2));
        for (var i = 0; i < statesBefore.length; i++) {
          expect(identical(statesBefore[i], statesAfter[i]), isTrue);
        }

        await closeAll(tester);
      },
    );

    testWidgets(
      'high text scale renders wide and narrow terminal layouts without overflow',
      (tester) async {
        Stores.setting.sshTermHelpShown.put(true);
        final srv = spiFixture(
          id: 'srv-scale',
          name: 'very-long-production-cluster-node-01',
          ip: '10.3.0.1',
          user: 'administrator',
          tags: ['production'],
        );
        Stores.server.put(srv);

        await pump(tester, size: const Size(1200, 900), textScale: 1.6);
        await tester.tap(find.byKey(ValueKey(srv.id)));
        await settleFrames(tester);
        expect(tester.takeException(), isNull);

        tester.view.physicalSize = const Size(390, 800);
        await settleFrames(tester, 10);
        expect(tester.takeException(), isNull);

        await tester.tap(find.byTooltip(libL10n.select));
        await settleFrames(tester, 10);
        expect(tester.takeException(), isNull);

        await closeAll(tester);
      },
    );

    testWidgets(
      'tag rename while viewing a narrow terminal updates the active filter',
      (tester) async {
        Stores.setting.sshTermHelpShown.put(true);
        final web = spiFixture(
          id: 'srv-tr-1',
          name: 'prod-api',
          ip: '10.4.0.1',
          user: 'root',
          tags: ['prod'],
        );
        final dev = spiFixture(
          id: 'srv-tr-2',
          name: 'dev-box',
          ip: '10.4.0.2',
          user: 'root',
          tags: ['dev'],
        );
        Stores.server.put(web);
        Stores.server.put(dev);

        await pump(tester, size: const Size(400, 800));

        // Select 'prod' filter on narrow launchpad.
        await tester.tap(find.text('prod'));
        await settleFrames(tester, 8);
        expect(find.byKey(ValueKey(web.id)), findsOneWidget);
        expect(find.byKey(ValueKey(dev.id)), findsNothing);

        // Open terminal so narrow launchpad is offscreen.
        await tester.tap(find.byKey(ValueKey(web.id)));
        await settleFrames(tester);
        expect(find.byType(SSHPage), findsOneWidget);

        // Rename 'prod' -> 'production' while in terminal view.
        final container = ProviderScope.containerOf(
          tester.element(find.byType(SSHTabPage)),
        );
        await tester.runAsync(
          () => container
              .read(tagRegistryProvider(TagScope.server).notifier)
              .renameTag('prod', 'production'),
        );
        await settleFrames(tester, 8);

        // Return to launchpad: filter follows renamed tag instead of resetting.
        await tester.tap(find.byTooltip(libL10n.select));
        await settleFrames(tester, 10);
        expect(find.text('production'), findsOneWidget);
        expect(find.byKey(ValueKey(web.id)), findsOneWidget);
        expect(find.byKey(ValueKey(dev.id)), findsNothing);

        await closeAll(tester);
      },
    );

    testWidgets(
      'remote server addresses stay hidden at rest and reveal on hover',
      (tester) async {
        Stores.setting.sshTermHelpShown.put(true);
        final srv = spiFixture(
          id: 'srv-priv',
          name: 'secret-box',
          ip: '10.9.9.9',
          user: 'ops',
        );
        final localSrv = Spi(
          id: 'srv-local',
          name: 'local-host',
          local: true,
        );
        Stores.server.put(srv);
        Stores.server.put(localSrv);

        await pump(tester, size: const Size(1200, 900));

        // Wide launchpad hides remote IP at rest and reveals it on hover,
        // while non-private local entries stay two-line at rest.
        expect(find.text(srv.displayAddr), findsNothing);
        expect(find.text(localSrv.displayAddr), findsOneWidget);
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        addTearDown(mouse.removePointer);

        await mouse.moveTo(tester.getCenter(find.byKey(ValueKey(srv.id))));
        await settleFrames(tester, 8);
        expect(find.text(srv.displayAddr), findsOneWidget);

        await mouse.moveTo(Offset.zero);
        await settleFrames(tester, 8);
        expect(find.text(srv.displayAddr), findsNothing);

        // Open the server session: header and rail both hide the IP at rest.
        await tester.tap(find.byKey(ValueKey(srv.id)));
        await settleFrames(tester);
        expect(find.text(srv.displayAddr), findsNothing);

        // Hovering the wide session header reveals the address.
        final headerTitle = find.descendant(
          of: find.byType(CustomAppBar),
          matching: find.text('secret-box'),
        );
        await mouse.moveTo(tester.getCenter(headerTitle));
        await settleFrames(tester, 8);
        expect(find.text(srv.displayAddr), findsOneWidget);

        // Moving to the rail server row reveals only that row's address.
        await mouse.moveTo(
          tester.getCenter(find.byKey(ValueKey('srv-${srv.id}'))),
        );
        await settleFrames(tester, 8);
        expect(
          find.descendant(
            of: find.byKey(ValueKey('srv-${srv.id}')),
            matching: find.text(srv.displayAddr),
          ),
          findsOneWidget,
        );

        await closeAll(tester);
      },
    );
  });
}
