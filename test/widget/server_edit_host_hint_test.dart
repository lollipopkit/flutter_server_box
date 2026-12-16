import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/cloudflare/errors.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/route/credential.dart' as rc;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/src/rust/api/cloudflare.dart';
import 'package:server_box/view/page/server/edit/edit.dart';

import '../helpers/rust_lib_helper.dart';
import '../helpers/test_db.dart';

void main() {
  const sampleTailcatAddr =
      'tco2FwWCDivNzXCmXJFJTNWGEyzFvTBxEhLpcNwyAppjTOLyI0S2FrWCCBYiRc1wicESP20oKnaespZ2GJ96KMYsycpXMZVEUuRGFpAQ';

  setUpAll(() async {
    await initRustLibForTest();
  });

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await openTestDb();
    ServerEditPage.tailcatAvailableOverride = true;
    ServerEditPage.tailcatQrScannerOverride = null;
    ServerEditPage.cloudflareDiscoverOverride = null;
  });

  tearDown(() async {
    ServerEditPage.tailcatAvailableOverride = null;
    ServerEditPage.tailcatQrScannerOverride = null;
    ServerEditPage.cloudflareDiscoverOverride = null;
    await closeTestDb();
  });

  Future<void> pumpEditor(WidgetTester tester) async {
    tester.view.physicalSize = const Size(900, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          builder: (context, child) =>
              ResponsivePoints.builder(context, ToastHost(child: child!)),
          locale: const Locale('en'),
          localizationsDelegates: const [
            ...app_locale.appLocalizationsDelegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              return Scaffold(
                body: TextButton(
                  key: const ValueKey('open-edit'),
                  onPressed: () => ServerEditPage.route.go(context),
                  child: const Text('Open Edit'),
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('open-edit')));
    await tester.pumpAndSettle();
  }

  Finder textFieldFor(String label) => find.descendant(
    of: find.byWidgetPredicate((w) => w is Input && w.label == label),
    matching: find.byType(TextField),
  );

  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.pumpAndSettle();
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
  }

  Future<void> enterTextVisible(
    WidgetTester tester,
    String label,
    String text,
  ) async {
    final field = textFieldFor(label);
    await tester.ensureVisible(field);
    await tester.pump();
    await tester.enterText(field, text);
  }

  Future<void> saveServer(WidgetTester tester, String name) async {
    await enterTextVisible(tester, libL10n.name, name);
    await tester.pump();
    await tapVisible(tester, find.widgetWithText(FilledButton, libL10n.save));
    await tester.pumpAndSettle();
  }

  group('Simple-mode Tailscale hints', () {
    testWidgets(
      'shows Switch to Advanced when 0 Tailscale accounts exist and switches cleanly',
      (tester) async {
        await pumpEditor(tester);

        await tester.enterText(textFieldFor(libL10n.host), '100.64.1.2');
        await tester.pumpAndSettle();

        expect(find.text(app_locale.l10n.hostHintTailscaleTitle), findsOneWidget);
        expect(find.text(app_locale.l10n.hostHintSwitchAdvanced), findsOneWidget);

        await tapVisible(tester, find.text(app_locale.l10n.hostHintSwitchAdvanced));
        await tester.pumpAndSettle();

        expect(find.text(app_locale.l10n.routeAddRoute), findsOneWidget);
        expect(find.textContaining('100.64.1.2'), findsWidgets);
      },
    );

    testWidgets(
      'auto-attaches Tailscale hop when 1 account exists and preserves Simple fields on save',
      (tester) async {
        Stores.tailscaleAccount.put(
          const TailscaleAccount(id: 'ts-work', name: 'Work Tailnet'),
        );
        await pumpEditor(tester);

        await tester.enterText(textFieldFor(libL10n.host), 'pve.tail8a2c.ts.net');
        await tester.enterText(textFieldFor(libL10n.port), '2222');
        await tester.enterText(textFieldFor(libL10n.user), 'ops');
        await tester.pumpAndSettle();

        final useBtn = app_locale.l10n.hostHintUseHop(
          app_locale.l10n.tailscaleAccounts,
        );
        expect(find.text(useBtn), findsOneWidget);

        await tapVisible(tester, find.text(useBtn));
        await tester.pumpAndSettle();

        expect(find.text(app_locale.l10n.routeAddRoute), findsOneWidget);
        await saveServer(tester, 'TsServer');

        final saved = Stores.server.fetch().where((s) => s.name == 'TsServer').single;
        final ssh = Stores.node.fetchOneRaw(saved.routes.single.nodeId)! as SshNode;
        expect(ssh.host, 'pve.tail8a2c.ts.net');
        expect(ssh.port, 2222);
        final cred = Stores.credential.fetchOneRaw(ssh.credentialId)! as rc.SshCredential;
        expect(cred.user, 'ops');
        final via = Stores.node.fetchOneRaw(ssh.via!)! as TailscaleNode;
        expect(via.accountId, 'ts-work');
      },
    );

    testWidgets(
      'opens account picker when >1 Tailscale accounts exist',
      (tester) async {
        Stores.tailscaleAccount.put(
          const TailscaleAccount(id: 'ts-1', name: 'Personal'),
        );
        Stores.tailscaleAccount.put(
          const TailscaleAccount(id: 'ts-2', name: 'Prod'),
        );
        await pumpEditor(tester);

        await tester.enterText(textFieldFor(libL10n.host), '100.100.1.9');
        await tester.pumpAndSettle();

        final useBtn = app_locale.l10n.hostHintUseHop(
          app_locale.l10n.tailscaleAccounts,
        );
        await tapVisible(tester, find.text(useBtn));
        await tester.pumpAndSettle();

        expect(find.text('Personal'), findsOneWidget);
        expect(find.text('Prod'), findsOneWidget);

        await tester.tap(find.text('Prod'));
        await tester.pumpAndSettle();

        expect(find.text(app_locale.l10n.routeAddRoute), findsOneWidget);
        await saveServer(tester, 'MultiTs');

        final saved = Stores.server.fetch().where((s) => s.name == 'MultiTs').single;
        final ssh = Stores.node.fetchOneRaw(saved.routes.single.nodeId)! as SshNode;
        final via = Stores.node.fetchOneRaw(ssh.via!)! as TailscaleNode;
        expect(via.accountId, 'ts-2');
      },
    );

    testWidgets(
      'strips brackets from bracketed Tailscale IPv6 host on hint conversion',
      (tester) async {
        Stores.tailscaleAccount.put(
          const TailscaleAccount(id: 'ts-v6', name: 'V6Net'),
        );
        await pumpEditor(tester);

        await enterTextVisible(tester, libL10n.host, '[fd7a:115c:a1e0::ab12]');
        await tester.pumpAndSettle();

        final useBtn = app_locale.l10n.hostHintUseHop(
          app_locale.l10n.tailscaleAccounts,
        );
        await tapVisible(tester, find.text(useBtn));
        await tester.pumpAndSettle();

        await saveServer(tester, 'TsV6Server');
        final saved = Stores.server
            .fetch()
            .where((s) => s.name == 'TsV6Server')
            .single;
        final ssh = Stores.node.fetchOneRaw(saved.routes.single.nodeId)! as SshNode;
        expect(ssh.host, 'fd7a:115c:a1e0::ab12');
        final via = Stores.node.fetchOneRaw(ssh.via!)! as TailscaleNode;
        expect(via.accountId, 'ts-v6');
      },
    );

    testWidgets(
      'detects Tailscale Monitor URL without scheme and attaches Tailscale hop to MonitorNode',
      (tester) async {
        Stores.tailscaleAccount.put(
          const TailscaleAccount(id: 'ts-mon', name: 'MonNet'),
        );
        await pumpEditor(tester);

        // Enable Monitor HTTP toggle in Simple mode (tap the SwitchX in its row).
        final monRow = find.ancestor(
          of: find.text(app_locale.l10n.monitorAgent),
          matching: find.byType(Row),
        );
        final monSwitch = find.descendant(
          of: monRow.last,
          matching: find.byType(SwitchX),
        );
        await tapVisible(tester, monSwitch);
        await tester.pumpAndSettle();

        await enterTextVisible(tester, 'URL', 'pve.tail8a2c.ts.net:3770');
        await tester.pump();

        final useBtn = app_locale.l10n.hostHintUseHop(
          app_locale.l10n.tailscaleAccounts,
        );
        await tapVisible(tester, find.text(useBtn));
        await tester.pumpAndSettle();

        expect(find.text(app_locale.l10n.routeAddRoute), findsOneWidget);
        await saveServer(tester, 'TsMonitor');

        final saved = Stores.server.fetch().where((s) => s.name == 'TsMonitor').single;
        final mon = Stores.node.fetchOneRaw(saved.routes.single.nodeId)! as MonitorNode;
        expect(mon.url.toString(), 'https://pve.tail8a2c.ts.net:3770');
        final via = Stores.node.fetchOneRaw(mon.via!)! as TailscaleNode;
        expect(via.accountId, 'ts-mon');
      },
    );
  });

  group('Simple-mode Cloudflare hints and opt-in probing', () {
    testWidgets(
      'detects pasted cloudflared command locally with zero network calls and extracts host',
      (tester) async {
        var discoverCalls = 0;
        ServerEditPage.cloudflareDiscoverOverride = (_) async {
          discoverCalls++;
          return null;
        };
        await pumpEditor(tester);

        await tester.enterText(
          textFieldFor(libL10n.host),
          'cloudflared access ssh --hostname ssh.example.com',
        );
        await tester.pump();

        expect(discoverCalls, 0);
        expect(find.text(app_locale.l10n.cloudflareSignInTitle), findsOneWidget);
        expect(find.textContaining('ssh.example.com'), findsWidgets);

        final useBtn = app_locale.l10n.hostHintUseHop(
          app_locale.l10n.sshRouteCloudflare,
        );
        await tapVisible(tester, find.text(useBtn));
        await tester.pumpAndSettle();

        await saveServer(tester, 'CfCmdServer');
        final saved = Stores.server.fetch().where((s) => s.name == 'CfCmdServer').single;
        final ssh = Stores.node.fetchOneRaw(saved.routes.single.nodeId)! as SshNode;
        expect(ssh.host, 'ssh.example.com');
        final via = Stores.node.fetchOneRaw(ssh.via!);
        expect(via, isA<CloudflareNode>());
      },
    );

    testWidgets(
      'converts placeholder-only cloudflared command (%h) into Advanced mode with attached Cloudflare hop',
      (tester) async {
        await pumpEditor(tester);

        await tester.enterText(
          textFieldFor(libL10n.host),
          'cloudflared access ssh --hostname %h',
        );
        await tester.pump();

        expect(find.text(app_locale.l10n.cloudflareSignInTitle), findsOneWidget);
        expect(find.text(app_locale.l10n.hostHintProbeCloudflare), findsNothing);

        final useBtn = app_locale.l10n.hostHintUseHop(
          app_locale.l10n.sshRouteCloudflare,
        );
        await tapVisible(tester, find.text(useBtn));
        await tester.pumpAndSettle();

        expect(find.text(app_locale.l10n.routeAddRoute), findsOneWidget);
        expect(find.textContaining('cloudflare'), findsWidgets);
      },
    );

    testWidgets(
      'custom domain never probes automatically; click Probe verifies Access app and converts',
      (tester) async {
        final probedHosts = <String>[];
        ServerEditPage.cloudflareDiscoverOverride = (host) async {
          probedHosts.add(host);
          if (host == 'no-cf.example.com') return null;
          return CloudflareAccessApp(
            authDomain: 'corp.cloudflareaccess.com',
            aud: 'aud-123',
            hostname: host,
          );
        };
        await pumpEditor(tester);

        // 1. Custom domain without Access policy.
        await tester.enterText(textFieldFor(libL10n.host), 'no-cf.example.com');
        await tester.pumpAndSettle();
        expect(probedHosts, isEmpty);
        expect(find.text(app_locale.l10n.hostHintProbeCloudflare), findsOneWidget);

        await tapVisible(tester, find.text(app_locale.l10n.hostHintProbeCloudflare));
        await tester.pumpAndSettle();
        expect(probedHosts, ['no-cf.example.com']);
        expect(find.text(app_locale.l10n.cloudflareSignInTitle), findsNothing);

        // 2. Custom domain with Access policy.
        await tester.enterText(textFieldFor(libL10n.host), 'ssh.corp.example.com');
        await tester.pumpAndSettle();
        expect(probedHosts, ['no-cf.example.com']);

        await tapVisible(tester, find.text(app_locale.l10n.hostHintProbeCloudflare));
        await tester.pumpAndSettle();
        expect(probedHosts, ['no-cf.example.com', 'ssh.corp.example.com']);
        expect(find.text(app_locale.l10n.cloudflareSignInTitle), findsOneWidget);
        expect(find.textContaining('corp.cloudflareaccess.com'), findsOneWidget);

        final useBtn = app_locale.l10n.hostHintUseHop(
          app_locale.l10n.sshRouteCloudflare,
        );
        await tapVisible(tester, find.text(useBtn));
        await tester.pumpAndSettle();

        await saveServer(tester, 'CfProbedServer');
        final saved = Stores.server.fetch().where((s) => s.name == 'CfProbedServer').single;
        final ssh = Stores.node.fetchOneRaw(saved.routes.single.nodeId)! as SshNode;
        expect(ssh.host, 'ssh.corp.example.com');
        expect(Stores.node.fetchOneRaw(ssh.via!), isA<CloudflareNode>());
      },
    );

    testWidgets(
      'editing host while probe is in-flight discards stale probe result',
      (tester) async {
        final completer = Completer<CloudflareAccessApp?>();
        ServerEditPage.cloudflareDiscoverOverride = (_) => completer.future;
        await pumpEditor(tester);

        await tester.enterText(textFieldFor(libL10n.host), 'first.example.com');
        await tester.pumpAndSettle();
        await tapVisible(tester, find.text(app_locale.l10n.hostHintProbeCloudflare));
        await tester.pump();

        // User edits host before first probe finishes.
        await tester.enterText(textFieldFor(libL10n.host), 'second.example.com');
        await tester.pump();

        completer.complete(
          const CloudflareAccessApp(
            authDomain: 'stale.cloudflareaccess.com',
            aud: 'aud-stale',
            hostname: 'first.example.com',
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text(app_locale.l10n.cloudflareSignInTitle), findsNothing);
        expect(find.textContaining('stale.cloudflareaccess.com'), findsNothing);
      },
    );

    testWidgets(
      'toggling Probe suffix preserves EditableTextState and focus while typing',
      (tester) async {
        await pumpEditor(tester);

        final hostField = textFieldFor(libL10n.host);
        await tester.tap(hostField);
        await tester.pump();
        await tester.enterText(hostField, 'ssh.example.c');
        await tester.pump();

        expect(find.text(app_locale.l10n.hostHintProbeCloudflare), findsNothing);
        final editableBefore = tester.state<EditableTextState>(
          find.descendant(of: hostField, matching: find.byType(EditableText)),
        );
        expect(editableBefore.widget.focusNode.hasFocus, isTrue);

        // Completing a valid TLD flips `showProbeSuffix` from false -> true.
        await tester.enterText(hostField, 'ssh.example.com');
        await tester.pump();
        expect(find.text(app_locale.l10n.hostHintProbeCloudflare), findsOneWidget);

        final editableAfter = tester.state<EditableTextState>(
          find.descendant(of: hostField, matching: find.byType(EditableText)),
        );
        expect(identical(editableBefore, editableAfter), isTrue);
        expect(editableAfter.widget.focusNode.hasFocus, isTrue);
      },
    );

    testWidgets(
      'placeholder cloudflared command preserves SSH-first method order when Monitor is also enabled',
      (tester) async {
        await pumpEditor(tester);

        // Enable Monitor HTTP (SSH remains #1 by default).
        final monRow = find.ancestor(
          of: find.text(app_locale.l10n.monitorAgent),
          matching: find.byType(Row),
        );
        await tapVisible(
          tester,
          find.descendant(of: monRow.last, matching: find.byType(SwitchX)),
        );
        await tester.pumpAndSettle();
        await enterTextVisible(tester, 'URL', 'https://agent.example.com:3770');
        await enterTextVisible(
          tester,
          libL10n.host,
          'cloudflared access ssh --hostname %h',
        );
        await tester.pump();

        final useBtn = app_locale.l10n.hostHintUseHop(
          app_locale.l10n.sshRouteCloudflare,
        );
        await tapVisible(tester, find.text(useBtn));
        await tester.pumpAndSettle();

        // Fill in a host on the SSH node and save, or verify route row order
        // directly: SSH route must appear above Monitor route in the route list.
        final sshPos = tester.getTopLeft(find.textContaining('root@:22').first);
        final monPos = tester.getTopLeft(
          find.textContaining('agent.example.com').first,
        );
        expect(sshPos.dy, lessThan(monPos.dy));
      },
    );

    testWidgets(
      'SSH hint conversion rejects malformed Monitor URL instead of silently dropping it',
      (tester) async {
        Stores.tailscaleAccount.put(
          const TailscaleAccount(id: 'ts-only', name: 'Work'),
        );
        await pumpEditor(tester);

        final monRow = find.ancestor(
          of: find.text(app_locale.l10n.monitorAgent),
          matching: find.byType(Row),
        );
        await tapVisible(
          tester,
          find.descendant(of: monRow.last, matching: find.byType(SwitchX)),
        );
        await tester.pumpAndSettle();
        await enterTextVisible(tester, 'URL', 'not-a-valid-url');
        await enterTextVisible(tester, libL10n.host, '100.64.5.6');
        await tester.pump();

        final useBtn = app_locale.l10n.hostHintUseHop(
          app_locale.l10n.tailscaleAccounts,
        );
        await tapVisible(tester, find.text(useBtn));
        await tester.pumpAndSettle();

        // Must stay in Simple mode so the Monitor config is not silently lost.
        expect(find.text(app_locale.l10n.routeAddRoute), findsNothing);
      },
    );

    testWidgets(
      'callout Probe button handles CloudflareAccessErr and narrow viewport has no overflow',
      (tester) async {
        ServerEditPage.cloudflareDiscoverOverride = (_) async {
          throw const CloudflareAccessErr(
            type: CloudflareAccessErrType.transport,
            detail: 'network down',
          );
        };
        await pumpEditor(tester);
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        await tester.pumpAndSettle();

        await enterTextVisible(tester, libL10n.host, 'demo.trycloudflare.com');
        await tester.pump();
        expect(find.text(app_locale.l10n.cloudflareSignInTitle), findsOneWidget);
        expect(find.text(app_locale.l10n.hostHintProbeCloudflare), findsOneWidget);

        await tapVisible(tester, find.text(app_locale.l10n.hostHintProbeCloudflare));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'outgoing Probe button and outgoing hint callout ignore pointer input mid-transition',
      (tester) async {
        var discoverCalls = 0;
        ServerEditPage.cloudflareDiscoverOverride = (_) async {
          discoverCalls++;
          return null;
        };
        await pumpEditor(tester);

        // 1. Show Probe suffix for `example.com`, then switch to ineligible `printer`.
        await enterTextVisible(tester, libL10n.host, 'example.com');
        await tester.pumpAndSettle();
        expect(find.text(app_locale.l10n.hostHintProbeCloudflare), findsOneWidget);

        await enterTextVisible(tester, libL10n.host, 'printer');
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        // Outgoing Probe button is still fading out, so tapping it must not fire discover.
        final fadingProbe = find.text(app_locale.l10n.hostHintProbeCloudflare);
        if (fadingProbe.evaluate().isNotEmpty) {
          await tester.tap(fadingProbe, warnIfMissed: false);
          await tester.pump();
        }
        await tester.pumpAndSettle();
        expect(discoverCalls, 0);

        // 2. Replace a Cloudflare callout with a Tailscale callout: outgoing
        // Cloudflare callout must be wrapped in IgnorePointer + ExcludeFocus.
        await enterTextVisible(
          tester,
          libL10n.host,
          'cloudflared access ssh --hostname old.example.com',
        );
        await tester.pumpAndSettle();
        expect(find.text(app_locale.l10n.cloudflareSignInTitle), findsOneWidget);

        await enterTextVisible(tester, libL10n.host, '100.64.9.9');
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        final outgoingCf = find.text(app_locale.l10n.cloudflareSignInTitle);
        expect(outgoingCf, findsOneWidget);
        final ignoreAncestors = tester.widgetList<IgnorePointer>(
          find.ancestor(of: outgoingCf, matching: find.byType(IgnorePointer)),
        );
        expect(ignoreAncestors.any((w) => w.ignoring), isTrue);
        await tester.pumpAndSettle();
      },
    );
  });

  group('Simple-mode Tailcat hint and dismiss behavior', () {
    testWidgets(
      'detects tailcat:// address, attaches TailcatNode, and clears secret from Simple host',
      (tester) async {
        await pumpEditor(tester);

        await tester.enterText(
          textFieldFor(libL10n.host),
          'tailcat://$sampleTailcatAddr',
        );
        await tester.pumpAndSettle();

        expect(find.text(app_locale.l10n.tailcatAddress), findsOneWidget);
        final useBtn = app_locale.l10n.hostHintUseHop(
          app_locale.l10n.sshRouteTailcat,
        );
        await tapVisible(tester, find.text(useBtn));
        await tester.pumpAndSettle();

        expect(find.text(app_locale.l10n.routeAddRoute), findsOneWidget);
        await saveServer(tester, 'TcHintServer');

        final saved = Stores.server.fetch().where((s) => s.name == 'TcHintServer').single;
        final ssh = Stores.node.fetchOneRaw(saved.routes.single.nodeId)! as SshNode;
        expect(ssh.host, TailcatNode.displayHost);
        final via = Stores.node.fetchOneRaw(ssh.via!)! as TailcatNode;
        expect(via.address, sampleTailcatAddr);
      },
    );

    testWidgets(
      'dismissing a hint hides it without blocking save and re-shows after clearing',
      (tester) async {
        await pumpEditor(tester);

        await tester.enterText(textFieldFor(libL10n.host), '100.64.2.3');
        await tester.pump();
        // Mid-open: Reveal unfolds smoothly via SizeTransition.
        await tester.pump(const Duration(milliseconds: 100));
        final openTransition = tester.widget<SizeTransition>(
          find
              .ancestor(
                of: find.text(app_locale.l10n.hostHintTailscaleTitle),
                matching: find.byType(SizeTransition),
              )
              .first,
        );
        expect(openTransition.sizeFactor.value, greaterThan(0.0));
        expect(openTransition.sizeFactor.value, lessThan(1.0));
        await tester.pumpAndSettle();
        expect(find.text(app_locale.l10n.hostHintTailscaleTitle), findsOneWidget);

        await tapVisible(tester, find.byTooltip(libL10n.close));
        await tester.pump();
        // Mid-close: Reveal keeps the callout painted while folding shut.
        await tester.pump(const Duration(milliseconds: 100));
        final closeTransition = tester.widget<SizeTransition>(
          find
              .ancestor(
                of: find.text(app_locale.l10n.hostHintTailscaleTitle),
                matching: find.byType(SizeTransition),
              )
              .first,
        );
        expect(closeTransition.sizeFactor.value, greaterThan(0.0));
        expect(closeTransition.sizeFactor.value, lessThan(1.0));
        await tester.pumpAndSettle();
        expect(find.text(app_locale.l10n.hostHintTailscaleTitle), findsNothing);

        // Clearing and typing again brings the hint back.
        await tester.enterText(textFieldFor(libL10n.host), '');
        await tester.pumpAndSettle();
        await tester.enterText(textFieldFor(libL10n.host), '100.64.2.3');
        await tester.pumpAndSettle();
        expect(find.text(app_locale.l10n.hostHintTailscaleTitle), findsOneWidget);

        // Dismiss and save directly in Simple mode (non-blocking).
        await tapVisible(tester, find.byTooltip(libL10n.close));
        await tester.pumpAndSettle();
        await enterTextVisible(tester, libL10n.pwd, 'secret');
        await tester.pump();
        await saveServer(tester, 'DirectTsIp');
        if (find.text(app_locale.l10n.routeWarnSaveAnyway).evaluate().isNotEmpty) {
          await tester.tap(find.text(app_locale.l10n.routeWarnSaveAnyway));
          await tester.pumpAndSettle();
        }

        final saved = Stores.server.fetch().where((s) => s.name == 'DirectTsIp').single;
        final ssh = Stores.node.fetchOneRaw(saved.routes.single.nodeId)! as SshNode;
        expect(ssh.host, '100.64.2.3');
        expect(ssh.via, isNull);
      },
    );

    testWidgets(
      'bare Tailcat token does not leak in SSH summary, blocks plain save, and converts on manual Advanced switch',
      (tester) async {
        await pumpEditor(tester);

        await enterTextVisible(tester, libL10n.host, sampleTailcatAddr);
        await tester.pump();

        // Summary must display `tailcat`, never the raw secret token.
        expect(find.textContaining('root@tailcat:22'), findsOneWidget);
        expect(find.textContaining('root@$sampleTailcatAddr'), findsNothing);

        // Dismiss hint and try saving directly in Simple mode: must be blocked.
        await tapVisible(tester, find.byTooltip(libL10n.close));
        await tester.pump();
        await enterTextVisible(tester, libL10n.pwd, 'secret');
        await saveServer(tester, 'ShouldNotSavePlainTc');
        expect(
          Stores.server.fetch().where((s) => s.name == 'ShouldNotSavePlainTc'),
          isEmpty,
        );

        // Manually tapping Advanced converts to TailcatNode without leaking secret into SshNode.host.
        await tapVisible(tester, find.text(app_locale.l10n.routeEditorAdvanced));
        await tester.pumpAndSettle();
        await saveServer(tester, 'ManualAdvTc');

        final saved = Stores.server.fetch().where((s) => s.name == 'ManualAdvTc').single;
        final ssh = Stores.node.fetchOneRaw(saved.routes.single.nodeId)! as SshNode;
        expect(ssh.host, TailcatNode.displayHost);
        final via = Stores.node.fetchOneRaw(ssh.via!)! as TailcatNode;
        expect(via.address, sampleTailcatAddr);
      },
    );

    testWidgets(
      'applying Monitor Tailscale hint while SSH holds a Tailcat token converts SSH to TailcatNode without leaking',
      (tester) async {
        Stores.tailscaleAccount.put(
          const TailscaleAccount(id: 'ts-mon2', name: 'MonNet2'),
        );
        await pumpEditor(tester);

        await enterTextVisible(tester, libL10n.host, sampleTailcatAddr);
        final monRow = find.ancestor(
          of: find.text(app_locale.l10n.monitorAgent),
          matching: find.byType(Row),
        );
        await tapVisible(
          tester,
          find.descendant(of: monRow.last, matching: find.byType(SwitchX)),
        );
        await tester.pumpAndSettle();
        await enterTextVisible(tester, 'URL', 'https://100.64.8.8:3770');
        await tester.pumpAndSettle();

        final useTsBtn = app_locale.l10n.hostHintUseHop(
          app_locale.l10n.tailscaleAccounts,
        );
        await tapVisible(tester, find.text(useTsBtn));
        await tester.pumpAndSettle();

        await saveServer(tester, 'DualTcAndTsMon');
        final saved = Stores.server
            .fetch()
            .where((s) => s.name == 'DualTcAndTsMon')
            .single;
        expect(saved.routes, hasLength(2));
        final nodes = [
          for (final r in saved.routes) Stores.node.fetchOneRaw(r.nodeId)!,
        ];
        final ssh = nodes.whereType<SshNode>().single;
        final mon = nodes.whereType<MonitorNode>().single;
        expect(ssh.host, TailcatNode.displayHost);
        expect(Stores.node.fetchOneRaw(ssh.via!), isA<TailcatNode>());
        expect((Stores.node.fetchOneRaw(ssh.via!)! as TailcatNode).address, sampleTailcatAddr);
        expect((Stores.node.fetchOneRaw(mon.via!)! as TailscaleNode).accountId, 'ts-mon2');
      },
    );

    testWidgets(
      'parked disabled SSH with Tailcat token is preserved as a disabled TailcatNode route on save',
      (tester) async {
        await pumpEditor(tester);

        await enterTextVisible(tester, libL10n.host, sampleTailcatAddr);
        // Turn SSH off and Monitor on so SSH is parked disabled.
        final sshRow = find.ancestor(
          of: find.text('SSH').first,
          matching: find.byType(Row),
        );
        await tapVisible(
          tester,
          find.descendant(of: sshRow.last, matching: find.byType(SwitchX)),
        );
        final monRow = find.ancestor(
          of: find.text(app_locale.l10n.monitorAgent),
          matching: find.byType(Row),
        );
        await tapVisible(
          tester,
          find.descendant(of: monRow.last, matching: find.byType(SwitchX)),
        );
        await tester.pumpAndSettle();
        await enterTextVisible(tester, 'URL', 'https://agent.example.com:3770');
        await tester.pumpAndSettle();

        await saveServer(tester, 'ParkedTcServer');
        final saved = Stores.server
            .fetch()
            .where((s) => s.name == 'ParkedTcServer')
            .single;
        expect(saved.routes, hasLength(2));
        final sshRoute = saved.routes.firstWhere(
          (r) => Stores.node.fetchOneRaw(r.nodeId) is SshNode,
        );
        expect(sshRoute.enabled, isFalse);
        final ssh = Stores.node.fetchOneRaw(sshRoute.nodeId)! as SshNode;
        expect(ssh.host, TailcatNode.displayHost);
        final via = Stores.node.fetchOneRaw(ssh.via!)! as TailcatNode;
        expect(via.address, sampleTailcatAddr);
      },
    );
  });
}
