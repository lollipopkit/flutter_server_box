import 'dart:convert';
import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/data/provider/app/session_requests.dart';
import 'package:server_box/data/provider/app/terminal_shell.dart';
import 'package:server_box/data/provider/tag_registry.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/data/terminal/terminal_source.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/setting/app_page.dart';
import 'package:server_box/view/page/ssh/page/page.dart';
import 'package:server_box/view/page/ssh/tab.dart';
import 'package:server_box/view/page/ssh/widget/session_dock_scope.dart';
import 'package:server_box/view/page/ssh/widget/terminal_header.dart';
import 'package:xterm_plus/core.dart';

import '../helpers/route_fixture.dart';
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
    ValueNotifier<double>? textScaleNotifier,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) {
            Widget wrap(double scale) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            );
            if (textScaleNotifier == null) return wrap(textScale);
            return ValueListenableBuilder<double>(
              valueListenable: textScaleNotifier,
              builder: (_, scale, _) => wrap(scale),
            );
          },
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
    seedSshServer(id: 'srv-1', name: 'web', host: 'h', user: 'u');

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
      final spi = seedSshServer(id: 'srv-1', name: 'web', host: 'h', user: 'u');
      await pump(tester, size: const Size(400, 800));
      ProviderScope.containerOf(tester.element(find.byType(SSHTabPage)))
          .read(terminalRequestsProvider.notifier)
          .add(spi);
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
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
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
        final web = seedSshServer(
          id: 'srv-web',
          name: 'prod-web',
          host: '10.0.0.10',
          user: 'ops',
        );
        final db = seedSshServer(
          id: 'srv-db',
          name: 'prod-db',
          host: '10.0.0.20',
          user: 'dba',
        );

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
          find.descendant(
            of: appBar,
            matching: find.text(SpiRouteQuery.displayAddrOf(db)),
          ),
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
          find.descendant(
            of: appBar,
            matching: find.text(SpiRouteQuery.displayAddrOf(web)),
          ),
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
      final web = seedSshServer(
        id: 'srv-prod',
        name: 'prod-api',
        host: '10.0.1.1',
        user: 'root',
        tags: ['prod'],
      );
      final dev = seedSshServer(
        id: 'srv-dev',
        name: 'dev-box',
        host: '10.0.1.2',
        user: 'root',
        tags: ['dev'],
      );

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
      'phone anchors session dock inside SSHPage for 1+ sessions, shows close only on selected chip, and returns to launchpad',
      (tester) async {
        Stores.setting.sshTermHelpShown.put(true);
        final web = seedSshServer(
          id: 'srv-p1',
          name: 'edge-1',
          host: '10.1.0.1',
          user: 'ops',
        );
        final db = seedSshServer(
          id: 'srv-p2',
          name: 'edge-2',
          host: '10.1.0.2',
          user: 'ops',
        );

        await pump(tester, size: const Size(400, 800));

        final dockFinder = find.byKey(const ValueKey('bottom-session-dock'));
        final stripPills = find.byWidgetPredicate(
          (w) =>
              w is Material &&
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith('strip-'),
        );
        final stripCloseButtons = find.byWidgetPredicate(
          (w) =>
              w is InkWell &&
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith('strip-close-'),
        );

        // Open first session: dock appears inside SSHPage (above virtual keys)
        // with a single selected chip + inline close button and pinned '+'.
        final container = ProviderScope.containerOf(
          tester.element(find.byType(SSHTabPage)),
        );
        container.read(terminalRequestsProvider.notifier).add(web);
        await settleFrames(tester);

        expect(dockFinder, findsOneWidget);
        expect(
          find.descendant(of: find.byType(SSHPage), matching: dockFinder),
          findsOneWidget,
        );
        expect(stripPills, findsOneWidget);
        expect(stripCloseButtons, findsOneWidget);
        expect(
          find.descendant(of: stripPills.first, matching: stripCloseButtons),
          findsOneWidget,
        );
        expect(find.byType(TerminalHeaderTitle), findsOneWidget);
        // Single '+' lives in the dock, not duplicated in the AppBar.
        expect(find.byTooltip(libL10n.select), findsOneWidget);
        expect(
          find.descendant(
            of: dockFinder,
            matching: find.byTooltip(libL10n.select),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(TerminalHeaderTitle),
            matching: find.text('edge-1'),
          ),
          findsOneWidget,
        );

        // Opening the software keyboard hides the dock even with 1 session.
        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        await settleFrames(tester, 6);
        expect(dockFinder, findsNothing);
        tester.view.viewInsets = FakeViewPadding.zero;
        await settleFrames(tester, 6);
        expect(dockFinder, findsOneWidget);

        // Open second session: bottom dock shows both pills + pinned '+', with
        // close button only on the currently selected chip (edge-2).
        container.read(terminalRequestsProvider.notifier).add(db);
        await settleFrames(tester);

        expect(dockFinder, findsOneWidget);
        expect(stripPills, findsNWidgets(2));
        expect(stripCloseButtons, findsOneWidget);
        expect(
          find.descendant(of: stripPills.first, matching: stripCloseButtons),
          findsNothing,
        );
        expect(
          find.descendant(of: stripPills.last, matching: stripCloseButtons),
          findsOneWidget,
        );
        // Opening the software keyboard hides the dock; closing restores it.
        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        await settleFrames(tester, 6);
        expect(dockFinder, findsNothing);
        tester.view.viewInsets = FakeViewPadding.zero;
        await settleFrames(tester, 6);
        expect(dockFinder, findsOneWidget);
        expect(find.byTooltip(libL10n.select), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(TerminalHeaderTitle),
            matching: find.text('edge-2'),
          ),
          findsOneWidget,
        );

        // 1-tap switch to edge-1 via bottom dock: header updates and the inline
        // close button moves from edge-2 to edge-1.
        await tester.tap(
          find.descendant(of: stripPills.first, matching: find.text('edge-1')),
        );
        await settleFrames(tester, 10);
        expect(
          find.descendant(
            of: find.byType(TerminalHeaderTitle),
            matching: find.text('edge-1'),
          ),
          findsOneWidget,
        );
        expect(stripCloseButtons, findsOneWidget);
        expect(
          find.descendant(of: stripPills.first, matching: stripCloseButtons),
          findsOneWidget,
        );
        expect(
          find.descendant(of: stripPills.last, matching: stripCloseButtons),
          findsNothing,
        );

        // Open launchpad via the pinned "+" button on the bottom dock.
        await tester.tap(find.byTooltip(libL10n.select));
        await settleFrames(tester, 10);
        expect(
          tester.widget<SessionTabBar>(find.byType(SessionTabBar)).index,
          0,
        );
        expect(dockFinder, findsNothing);

        // Launchpad displays Running section and live-count pills for both servers,
        // while keeping remote server IPs hidden at rest until revealed via menu.
        expect(find.text(libL10n.running.toUpperCase()), findsOneWidget);
        expect(find.text(l10n.termLiveSessions(1)), findsNWidgets(2));
        final webAddr = SpiRouteQuery.displayAddrOf(web);
        final dbAddr = SpiRouteQuery.displayAddrOf(db);
        expect(find.text(webAddr), findsNothing);
        expect(find.text(dbAddr), findsNothing);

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
        expect(find.text(webAddr), findsOneWidget);
        expect(find.text(dbAddr), findsNothing);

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
          find.descendant(
            of: find.byType(TerminalHeaderTitle),
            matching: find.text('edge-2'),
          ),
          findsOneWidget,
        );
        expect(stripPills, findsNWidgets(2));

        // Tapping the selected chip's label does not open a close confirmation.
        await tester.tap(
          find.descendant(of: stripPills.last, matching: find.text('edge-2')),
        );
        await settleFrames(tester, 6);
        expect(find.text(libL10n.attention), findsNothing);

        // Tapping the inline close button and cancelling keeps the session open.
        final states = tester
            .stateList<SSHPageState>(find.byType(SSHPage, skipOffstage: false))
            .toList();
        final edge1Session = states
            .firstWhere((s) => s.widget.args.spi?.id == web.id)
            .session;
        final edge2Session = states
            .firstWhere((s) => s.widget.args.spi?.id == db.id)
            .session;

        await tester.tap(stripCloseButtons);
        await settleFrames(tester, 8);
        expect(find.text(libL10n.attention), findsOneWidget);
        // Dismiss the confirmation sheet via its scrim without confirming.
        await tester.tapAt(const Offset(10, 10));
        await settleFrames(tester, 8);
        expect(find.text(libL10n.attention), findsNothing);
        expect(edge2Session.isClosed, isFalse);
        expect(stripPills, findsNWidgets(2));

        // Switch to non-last session (edge-1) and close it via its selected
        // chip's inline close button: edge-1 closes while edge-2 remains live
        // and becomes active with its own inline close button.
        await tester.tap(
          find.descendant(of: stripPills.first, matching: find.text('edge-1')),
        );
        await settleFrames(tester, 10);
        await tester.tap(stripCloseButtons);
        await settleFrames(tester, 8);
        await tester.tap(find.text(libL10n.ok));
        await settleFrames(tester, 12);
        expect(edge1Session.isClosed, isTrue);
        expect(edge2Session.isClosed, isFalse);
        expect(stripPills, findsOneWidget);
        expect(stripCloseButtons, findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(TerminalHeaderTitle),
            matching: find.text('edge-2'),
          ),
          findsOneWidget,
        );

        // Close the final session via its chip's inline close button and return
        // to launchpad with no dock.
        await tester.tap(stripCloseButtons);
        await settleFrames(tester, 8);
        await tester.tap(find.text(libL10n.ok));
        await settleFrames(tester, 12);
        expect(edge2Session.isClosed, isTrue);
        expect(find.byType(SSHPage), findsNothing);
        expect(dockFinder, findsNothing);

        await closeAll(tester);
      },
    );

    testWidgets(
      'resizing across split and narrow breakpoints preserves live SSHPage state',
      (tester) async {
        Stores.setting.sshTermHelpShown.put(true);
        final web = seedSshServer(
          id: 'srv-resize-1',
          name: 'node-a',
          host: '10.2.0.1',
          user: 'ops',
        );
        final db = seedSshServer(
          id: 'srv-resize-2',
          name: 'node-b',
          host: '10.2.0.2',
          user: 'ops',
        );

        await pump(tester, size: const Size(1200, 900));

        await tester.tap(find.byKey(ValueKey(web.id)));
        await settleFrames(tester);
        await tester.tap(find.byKey(ValueKey('srv-${db.id}')));
        await settleFrames(tester);

        final statesBefore = tester
            .stateList<SSHPageState>(find.byType(SSHPage, skipOffstage: false))
            .toList();
        expect(statesBefore, hasLength(2));

        final dockFinder = find.byKey(const ValueKey('bottom-session-dock'));
        expect(dockFinder, findsNothing);

        // Shrink across breakpoint to narrow layout and expand back.
        tester.view.physicalSize = const Size(400, 800);
        await settleFrames(tester, 10);
        expect(dockFinder, findsOneWidget);
        final statesNarrow = tester
            .stateList<SSHPageState>(find.byType(SSHPage, skipOffstage: false))
            .toList();
        expect(statesNarrow, hasLength(2));
        for (var i = 0; i < statesBefore.length; i++) {
          expect(identical(statesBefore[i], statesNarrow[i]), isTrue);
        }

        tester.view.physicalSize = const Size(1200, 900);
        await settleFrames(tester, 10);
        expect(dockFinder, findsNothing);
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
        final srv = seedSshServer(
          id: 'srv-scale',
          name: 'very-long-production-cluster-node-01',
          host: '10.3.0.1',
          user: 'administrator',
          tags: ['production'],
        );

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
      'extreme text scale (3.0x) renders narrow multi-session dock without overflow',
      (tester) async {
        Stores.setting.sshTermHelpShown.put(true);
        final s1 = seedSshServer(
          id: 'srv-xs-1',
          name: 'cluster-alpha-01',
          host: '10.3.1.1',
          user: 'ops',
        );
        final s2 = seedSshServer(
          id: 'srv-xs-2',
          name: 'cluster-beta-02',
          host: '10.3.1.2',
          user: 'ops',
        );

        final scale = ValueNotifier<double>(1.0);
        addTearDown(scale.dispose);

        await pump(
          tester,
          size: const Size(390, 800),
          textScaleNotifier: scale,
        );
        final container = ProviderScope.containerOf(
          tester.element(find.byType(SSHTabPage)),
        );
        container.read(terminalRequestsProvider.notifier).add(s1);
        await settleFrames(tester);
        container.read(terminalRequestsProvider.notifier).add(s2);
        await settleFrames(tester);

        scale.value = 3.0;
        await settleFrames(tester, 8);

        final dockFinder = find.byKey(const ValueKey('bottom-session-dock'));
        expect(dockFinder, findsOneWidget);
        expect(tester.getSize(dockFinder).height, lessThanOrEqualTo(58));
        expect(tester.takeException(), isNull);

        await closeAll(tester);
      },
    );

    testWidgets(
      'narrow session dock animates open and closed via Reveal on keyboard toggle',
      (tester) async {
        Stores.setting.sshTermHelpShown.put(true);
        final srv = seedSshServer(
          id: 'srv-dock-anim',
          name: 'anim-node',
          host: '10.3.3.1',
          user: 'ops',
        );

        await pump(tester, size: const Size(400, 800));
        final container = ProviderScope.containerOf(
          tester.element(find.byType(SSHTabPage)),
        );
        container.read(terminalRequestsProvider.notifier).add(srv);
        await settleFrames(tester);

        final dockFinder = find.byKey(const ValueKey('bottom-session-dock'));
        final revealFinder = find.ancestor(
          of: dockFinder,
          matching: find.byType(Reveal),
        );
        expect(dockFinder, findsOneWidget);
        expect(revealFinder, findsOneWidget);
        final fullHeight = tester.getSize(revealFinder).height;
        expect(fullHeight, greaterThan(0));

        // Opening the software keyboard folds the dock smoothly rather than
        // dropping it on the first frame.
        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 80));
        expect(dockFinder, findsOneWidget);
        final midHideHeight = tester.getSize(revealFinder).height;
        expect(midHideHeight, greaterThan(0));
        expect(midHideHeight, lessThan(fullHeight));

        await settleFrames(tester, 6);
        expect(dockFinder, findsNothing);

        // Dismissing the keyboard unfolds the dock smoothly back to full height.
        tester.view.viewInsets = FakeViewPadding.zero;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 80));
        expect(dockFinder, findsOneWidget);
        final midShowHeight = tester.getSize(revealFinder).height;
        expect(midShowHeight, greaterThan(0));
        expect(midShowHeight, lessThan(fullHeight));

        await settleFrames(tester, 6);
        expect(tester.getSize(revealFinder).height, closeTo(fullHeight, 0.5));

        await closeAll(tester);
      },
    );

    testWidgets(
      'floated narrow session keeps bottom dock visible and hides it on keyboard open',
      (tester) async {
        Stores.setting.sshTermHelpShown.put(true);
        final srv = seedSshServer(
          id: 'srv-float-dock',
          name: 'float-node',
          host: '10.3.2.1',
          user: 'ops',
        );

        await pump(tester, size: const Size(400, 800));
        final container = ProviderScope.containerOf(
          tester.element(find.byType(SSHTabPage)),
        );
        container.read(terminalRequestsProvider.notifier).add(srv);
        await settleFrames(tester);

        final sshState = tester.state<SSHPageState>(find.byType(SSHPage));
        container
            .read(terminalShellProvider.notifier)
            .float(sshState.session, title: srv.name);
        await settleFrames(tester, 8);

        final dockFinder = find.byKey(const ValueKey('bottom-session-dock'));
        expect(find.text(l10n.termInFloatWindow), findsOneWidget);
        expect(dockFinder, findsOneWidget);

        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        await settleFrames(tester, 6);
        expect(dockFinder, findsNothing);

        tester.view.viewInsets = FakeViewPadding.zero;
        await settleFrames(tester, 6);
        expect(dockFinder, findsOneWidget);

        container.read(terminalShellProvider.notifier).hide();
        await settleFrames(tester, 6);
        await closeAll(tester);
      },
    );

    testWidgets(
      'session dock reveals selected offscreen pill and preserves scroll offset across hide/show',
      (tester) async {
        Stores.setting.sshTermHelpShown.put(true);
        final servers = [
          for (var i = 1; i <= 6; i++)
            seedSshServer(
              id: 'srv-scroll-$i',
              name: 'production-node-0$i',
              host: '10.8.0.$i',
              user: 'ops',
            ),
        ];

        await pump(tester, size: const Size(390, 800));
        final container = ProviderScope.containerOf(
          tester.element(find.byType(SSHTabPage)),
        );
        for (final srv in servers) {
          container.read(terminalRequestsProvider.notifier).add(srv);
          await settleFrames(tester, 8);
        }

        final dockFinder = find.byKey(const ValueKey('bottom-session-dock'));
        final scrollFinder = find.descendant(
          of: dockFinder,
          matching: find.byType(SingleChildScrollView),
        );
        final closeFinder = find.byWidgetPredicate(
          (w) =>
              w is InkWell &&
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith('strip-close-'),
        );

        expect(dockFinder, findsOneWidget);
        expect(scrollFinder, findsOneWidget);
        expect(closeFinder, findsOneWidget);

        // 6th session's selected pill and close button must be revealed inside
        // the dock's horizontal scroll viewport without manual scrolling.
        final viewportRect = tester.getRect(scrollFinder);
        final closeRect = tester.getRect(closeFinder);
        expect(closeRect.left, greaterThanOrEqualTo(viewportRect.left));
        expect(closeRect.right, lessThanOrEqualTo(viewportRect.right));

        final scrolledBeforeKeyboard = tester
            .widget<SingleChildScrollView>(scrollFinder)
            .controller!
            .offset;
        expect(scrolledBeforeKeyboard, greaterThan(0));

        // Hiding and restoring the dock via software keyboard preserves the
        // horizontal scroll offset while keeping the selected pill visible.
        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        await settleFrames(tester, 6);
        expect(dockFinder, findsNothing);
        tester.view.viewInsets = FakeViewPadding.zero;
        await settleFrames(tester, 6);
        expect(dockFinder, findsOneWidget);
        final restoredOffset = tester
            .widget<SingleChildScrollView>(scrollFinder)
            .controller!
            .offset;
        expect(restoredOffset, closeTo(scrolledBeforeKeyboard, 1.0));

        // Switching to the first session via the narrow title switcher scrolls
        // the dock back to reveal the first pill and its close button.
        await tester.tap(
          find.byKey(const ValueKey('terminal-header-title-tap')),
        );
        await settleFrames(tester, 8);
        await tester.tap(
          find.descendant(
            of: find.byType(SheetChoiceTile).first,
            matching: find.text('production-node-01'),
          ),
        );
        await settleFrames(tester, 12);

        final firstCloseRect = tester.getRect(closeFinder);
        expect(firstCloseRect.left, greaterThanOrEqualTo(viewportRect.left));
        expect(firstCloseRect.right, lessThanOrEqualTo(viewportRect.right));
        expect(
          tester.widget<SingleChildScrollView>(scrollFinder).controller!.offset,
          closeTo(0.0, 1.0),
        );

        await closeAll(tester);
      },
    );

    testWidgets(
      'session dock reveals selected pill on viewport shrink and preserves offset when it still fits',
      (tester) async {
        Stores.setting.sshTermHelpShown.put(true);
        final servers = [
          for (var i = 1; i <= 5; i++)
            seedSshServer(
              id: 'srv-vresize-$i',
              name: 'cluster-node-0$i',
              host: '10.9.0.$i',
              user: 'ops',
            ),
        ];

        // Start in narrow mode wide enough that tabs 1..3 fit at offset 0.
        await pump(tester, size: const Size(600, 800));
        final container = ProviderScope.containerOf(
          tester.element(find.byType(SSHTabPage)),
        );
        for (final srv in servers) {
          container.read(terminalRequestsProvider.notifier).add(srv);
          await settleFrames(tester, 8);
        }

        final dockFinder = find.byKey(const ValueKey('bottom-session-dock'));
        final scrollFinder = find.descendant(
          of: dockFinder,
          matching: find.byType(SingleChildScrollView),
        );
        final closeFinder = find.byWidgetPredicate(
          (w) =>
              w is InkWell &&
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith('strip-close-'),
        );

        // Switch to the 2nd session so it fits comfortably within 600px and
        // 500px at offset 40, then gets clipped when shrunk to 280px.
        await tester.tap(
          find.byKey(const ValueKey('terminal-header-title-tap')),
        );
        await settleFrames(tester, 8);
        await tester.tap(
          find.descendant(
            of: find.byType(SheetChoiceTile).at(1),
            matching: find.text('cluster-node-02'),
          ),
        );
        await settleFrames(tester, 12);

        final ctrl = tester
            .widget<SingleChildScrollView>(scrollFinder)
            .controller!;
        // Set a modest offset where tab #2 still fits in the viewport.
        ctrl.jumpTo(40);
        await settleFrames(tester, 4);
        expect(ctrl.offset, closeTo(40.0, 0.5));

        // Resizing while tab #2 still fits in the viewport must preserve the
        // current scroll offset untouched.
        tester.view.physicalSize = const Size(500, 800);
        await settleFrames(tester, 8);
        final midViewport = tester.getRect(scrollFinder);
        final midCloseRect = tester.getRect(closeFinder);
        expect(midCloseRect.left, greaterThanOrEqualTo(midViewport.left));
        expect(midCloseRect.right, lessThanOrEqualTo(midViewport.right));
        expect(ctrl.offset, closeTo(40.0, 0.5));

        // Shrinking to 280px pushes tab #2 past the right edge at offset 40,
        // so the dock must scroll to reveal tab #2 and its close button.
        tester.view.physicalSize = const Size(280, 800);
        await settleFrames(tester, 8);
        final shrunkViewport = tester.getRect(scrollFinder);
        final closeRect = tester.getRect(closeFinder);
        expect(closeRect.left, greaterThanOrEqualTo(shrunkViewport.left));
        expect(closeRect.right, lessThanOrEqualTo(shrunkViewport.right));
        expect(ctrl.offset, greaterThan(40.0));

        await closeAll(tester);
      },
    );

    testWidgets(
      'tag rename while viewing a narrow terminal updates the active filter',
      (tester) async {
        Stores.setting.sshTermHelpShown.put(true);
        final web = seedSshServer(
          id: 'srv-tr-1',
          name: 'prod-api',
          host: '10.4.0.1',
          user: 'root',
          tags: ['prod'],
        );
        final dev = seedSshServer(
          id: 'srv-tr-2',
          name: 'dev-box',
          host: '10.4.0.2',
          user: 'root',
          tags: ['dev'],
        );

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
        final srv = seedSshServer(
          id: 'srv-priv',
          name: 'secret-box',
          host: '10.9.9.9',
          user: 'ops',
        );
        final localSrv = seedLocalServer(id: 'srv-local', name: 'local-host');
        final srvAddr = SpiRouteQuery.displayAddrOf(srv);
        final localAddr = SpiRouteQuery.displayAddrOf(localSrv);

        await pump(tester, size: const Size(1200, 900), textScale: 1.6);

        // Wide launchpad hides remote IP at rest and reveals it on hover,
        // while non-private local entries stay two-line at rest; hovering must
        // keep card height invariant even above the 60px minHeight floor.
        expect(find.text(srvAddr), findsNothing);
        expect(find.text(localAddr), findsOneWidget);
        final restSize = tester.getSize(find.byKey(ValueKey(srv.id)));
        final localSize = tester.getSize(find.byKey(ValueKey(localSrv.id)));
        expect(restSize.height, greaterThan(60));
        expect(restSize.height, equals(localSize.height));

        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        addTearDown(mouse.removePointer);

        await mouse.moveTo(tester.getCenter(find.byKey(ValueKey(srv.id))));
        await settleFrames(tester, 8);
        expect(find.text(srvAddr), findsOneWidget);
        expect(
          tester.getSize(find.byKey(ValueKey(srv.id))).height,
          equals(restSize.height),
        );

        await mouse.moveTo(Offset.zero);
        await settleFrames(tester, 8);
        expect(find.text(srvAddr), findsNothing);
        expect(
          tester.getSize(find.byKey(ValueKey(srv.id))).height,
          equals(restSize.height),
        );

        // Open the server session: header and rail both hide the IP at rest.
        await tester.tap(find.byKey(ValueKey(srv.id)));
        await settleFrames(tester);
        expect(find.text(srvAddr), findsNothing);

        // Moving to the rail server row reveals only that row's address.
        await mouse.moveTo(
          tester.getCenter(find.byKey(ValueKey('srv-${srv.id}'))),
        );
        await settleFrames(tester, 8);
        expect(
          find.descendant(
            of: find.byKey(ValueKey('srv-${srv.id}')),
            matching: find.text(srvAddr),
          ),
          findsOneWidget,
        );

        await closeAll(tester);
      },
    );

    testWidgets(
      'unified AppBar renders customizable title, OSC 7501 line 2, progress hairline, and inline dismiss',
      (tester) async {
        String b64(String v) => base64.encode(utf8.encode(v));
        Stores.setting.sshTermHelpShown.put(true);
        final srv = seedSshServer(
          id: 'srv-osc',
          name: 'pve',
          host: '10.8.0.1',
          user: 'ops',
        );

        await pump(tester, size: const Size(400, 800), textScale: 1.6);
        final container = ProviderScope.containerOf(
          tester.element(find.byType(SSHTabPage)),
        );
        container.read(terminalRequestsProvider.notifier).add(srv);
        await settleFrames(tester);

        final sshState = tester.state<SSHPageState>(find.byType(SSHPage));
        final session = sshState.session;

        // Before OSC signals, falls back to server name and hides Line 2.
        expect(
          find.descendant(
            of: find.byType(TerminalHeaderTitle),
            matching: find.text('pve'),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('terminal-status-line')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('terminal-status-progress')),
          findsNothing,
        );

        // Emit OSC 7 cwd and OSC 2 title: default template `{dir} · {bin}`.
        session.terminal.write('\x1b]7;file://pve/home/ops/proj/sbm\x07');
        session.terminal.write('\x1b]2;cargo build --release\x07');
        await settleFrames(tester, 6);
        expect(
          find.descendant(
            of: find.byType(TerminalHeaderTitle),
            matching: find.text('~/proj/sbm · cargo'),
          ),
          findsOneWidget,
        );

        // Emit complete OSC 7501 working sequence through the terminal parser:
        // Line 2 + 2px progress hairline appear without overflowing even at
        // 1.6x textScale on narrow width.
        session.terminal.write(
          '\x1b]7501;state=working:id=build:app=cargo:progress=78:'
          'title=${b64('Build release')}:msg=${b64('Compiling sbm')}\x07',
        );
        await settleFrames(tester, 6);
        expect(tester.takeException(), isNull);
        expect(
          find.byKey(const ValueKey('terminal-status-line')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('terminal-status-progress')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('terminal-status-dismiss')),
          findsNothing,
        );

        // Tapping Line 2 opens the terminal status sheet.
        await tester.tap(find.byKey(const ValueKey('terminal-status-line')));
        await settleFrames(tester, 8);
        expect(find.text('Build release'), findsOneWidget);
        Navigator.of(tester.element(find.byType(SSHTabPage))).pop();
        await settleFrames(tester, 8);

        // Switching to persistent `done` via OSC 7501 shows inline dismiss and
        // hides the progress bar.
        session.terminal.write(
          '\x1b]7501;state=done:id=build:app=cargo:title=${b64('Build release')}\x07',
        );
        await settleFrames(tester, 6);
        expect(
          find.byKey(const ValueKey('terminal-status-progress')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('terminal-status-dismiss')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const ValueKey('terminal-status-dismiss')));
        await settleFrames(tester, 6);
        expect(
          find.byKey(const ValueKey('terminal-status-line')),
          findsNothing,
        );

        // Updating format setting updates the header immediately.
        Stores.setting.termTitleFormat.put('{server} — {bin}');
        await settleFrames(tester, 6);
        expect(
          find.descendant(
            of: find.byType(TerminalHeaderTitle),
            matching: find.text('pve — cargo'),
          ),
          findsOneWidget,
        );

        // Overflow menu opens the title format customizer sheet.
        await tester.tap(find.byType(ContextMenuButton));
        await settleFrames(tester, 8);
        expect(find.text(l10n.termTitleFormat), findsOneWidget);
        await tester.tap(find.text(l10n.termTitleFormat));
        await settleFrames(tester, 8);
        expect(find.text(l10n.termTitleFormatPresets), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Switching to Template, typing a custom template, and previewing
        // Blocks without editing must preserve the custom template in storage.
        await tester.tap(find.text(l10n.termTitleModeTemplate));
        await settleFrames(tester, 6);
        await tester.enterText(find.byType(TextField), '[{server}] {dir}');
        await settleFrames(tester, 6);
        expect(Stores.setting.termTitleFormat.fetch(), '[{server}] {dir}');

        await tester.tap(find.text(l10n.termTitleModeBlocks));
        await settleFrames(tester, 6);
        expect(Stores.setting.termTitleFormat.fetch(), '[{server}] {dir}');

        // Selecting a preset updates the setting cleanly.
        final presetFinder = find.text('{bin} — {dir}');
        await tester.ensureVisible(presetFinder);
        await settleFrames(tester, 4);
        await tester.tap(presetFinder);
        await settleFrames(tester, 6);
        expect(Stores.setting.termTitleFormat.fetch(), '{bin} — {dir}');
        expect(tester.takeException(), isNull);

        await closeAll(tester);
      },
    );

    testWidgets(
      'closing a single tab disposes session safely and narrow title tap opens switcher',
      (tester) async {
        Stores.setting.sshTermHelpShown.put(true);
        final s1 = seedSshServer(
          id: 'srv-close-1',
          name: 'alpha',
          host: '10.6.0.1',
          user: 'ops',
        );
        final s2 = seedSshServer(
          id: 'srv-close-2',
          name: 'beta',
          host: '10.6.0.2',
          user: 'ops',
        );

        await pump(tester, size: const Size(400, 800));
        final container = ProviderScope.containerOf(
          tester.element(find.byType(SSHTabPage)),
        );
        container.read(terminalRequestsProvider.notifier).add(s1);
        await settleFrames(tester);
        container.read(terminalRequestsProvider.notifier).add(s2);
        await settleFrames(tester);

        // Tap narrow Line 1 title to open session switcher and switch to alpha.
        await tester.tap(
          find.byKey(const ValueKey('terminal-header-title-tap')),
        );
        await settleFrames(tester, 8);
        expect(find.byType(SheetChoiceTile), findsNWidgets(3));
        await tester.tap(
          find.descendant(
            of: find.byType(SheetChoiceTile).first,
            matching: find.text('alpha'),
          ),
        );
        await settleFrames(tester, 8);
        expect(
          find.descendant(
            of: find.byType(TerminalHeaderTitle),
            matching: find.text('alpha'),
          ),
          findsOneWidget,
        );

        // Capture both sessions before closing alpha so we can assert disposal.
        final sshStates = tester
            .stateList<SSHPageState>(find.byType(SSHPage, skipOffstage: false))
            .toList();
        expect(sshStates, hasLength(2));
        final alphaSession = sshStates
            .firstWhere((s) => s.widget.args.spi?.id == s1.id)
            .session;
        final betaSession = sshStates
            .firstWhere((s) => s.widget.args.spi?.id == s2.id)
            .session;

        // Close alpha via overflow menu: must close alpha without throwing
        // use-after-dispose while keeping beta open and active.
        await tester.tap(find.byType(ContextMenuButton));
        await settleFrames(tester, 8);
        await tester.tap(find.text(libL10n.close));
        await settleFrames(tester, 8);
        await tester.tap(find.text(libL10n.ok));
        await settleFrames(tester, 12);
        expect(tester.takeException(), isNull);
        expect(alphaSession.isClosed, isTrue);
        expect(betaSession.isClosed, isFalse);
        expect(find.byType(SSHPage), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(TerminalHeaderTitle),
            matching: find.text('beta'),
          ),
          findsOneWidget,
        );

        await closeAll(tester);
      },
    );

    testWidgets(
      'standalone SSHPage renders unified header without overflow on narrow screens',
      (tester) async {
        String b64(String v) => base64.encode(utf8.encode(v));
        Stores.setting.sshTermHelpShown.put(true);
        final srv = seedSshServer(
          id: 'srv-standalone',
          name: 'standalone-node-01',
          host: '10.7.0.1',
          user: 'ops',
        );

        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              localizationsDelegates: appLocalizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: const TextScaler.linear(1.4)),
                child: child!,
              ),
              home: TerminalSessionDockScope(
                dockBuilder: (_, {required safeBottom, required active}) =>
                    const SizedBox(key: ValueKey('injected-standalone-dock')),
                visible: true,
                child: SSHPage(
                  args: SshPageArgs(
                    source: ServerSource(srv),
                    notFromTab: true,
                  ),
                ),
              ),
            ),
          ),
        );
        await settleFrames(tester);

        final sshState = tester.state<SSHPageState>(find.byType(SSHPage));
        sshState.session.status.shell
          ..apply(
            ProgramStatusReport.parse([
              'state=done:id=a:app=cargo:title=${b64('Build release')}:msg=${b64('Finished in 42s')}',
            ])!,
          )
          ..apply(
            ProgramStatusReport.parse([
              'state=working:id=b:app=rustc:progress=55:title=${b64('Compile')}',
            ])!,
          );
        await settleFrames(tester, 6);

        expect(find.byType(TerminalHeaderTitle), findsOneWidget);
        expect(
          find.byKey(const ValueKey('injected-standalone-dock')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('terminal-status-line')),
          findsOneWidget,
        );
        // `done` outranks `working`, showing inline dismiss + `+1` without overflow.
        expect(
          find.byKey(const ValueKey('terminal-status-dismiss')),
          findsOneWidget,
        );
        expect(find.byType(ContextMenuButton), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Dismissing `done` reveals the `working` 55% progress hairline cleanly.
        await tester.tap(find.byKey(const ValueKey('terminal-status-dismiss')));
        await settleFrames(tester, 6);
        expect(
          find.byKey(const ValueKey('terminal-status-progress')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        await closeAll(tester);
      },
    );
  });
}
