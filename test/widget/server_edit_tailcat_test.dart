import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/server/monitor/monitor_http_credential.dart';
import 'package:server_box/data/model/server/private_key_info.dart';
import 'package:server_box/data/model/server/pve_config.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/provider/private_key.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/server/edit/edit.dart';
import 'package:server_box/view/page/server/widget/server_share.dart';

import '../helpers/test_db.dart';

const _kSampleTailcatAddr1 =
    'tco2FwWCDivNzXCmXJFJTNWGEyzFvTBxEhLpcNwyAppjTOLyI0S2FrWCCBYiRc1wicESP20oKnaespZ2GJ96KMYsycpXMZVEUuRGFpAQ';
const _kSampleTailcatAddr2 =
    'tco2FwWCADr_3Wjbryo9bizZRiEZQ3l357Y_hCzubHmBeLs47hWWFrWCD5YZB3wRIWQUKKj9dqjEGlRwNbYjz-l86xdp4X77ElB2FpAQ';

void main() {
  setUp(() async {
    await openTestDb();
    await Stores.setting.init();
    FlutterSecureStorage.setMockInitialValues({});
    ServerEditPage.tailcatAvailableOverride = true;
    ServerEditPage.tailcatQrScannerOverride = null;
  });

  tearDown(() async {
    ServerEditPage.tailcatAvailableOverride = null;
    ServerEditPage.tailcatQrScannerOverride = null;
    Toast.dismissAll();
    await getIt.reset();
    await closeTestDb();
  });

  Finder verticalScrollable() => find
      .byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      )
      .first;

  Future<void> openEditor(
    WidgetTester tester, {
    Spi? server,
    List<Spi> extraServers = const [],
    List<PrivateKeyInfo> keys = const [],
  }) async {
    final all = <Spi>[
      ?server,
      ...extraServers,
    ];
    for (final s in all) {
      Stores.server.put(s);
    }
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          serversProvider.overrideWith(() => _StoreServers(all)),
          privateKeyProvider.overrideWithValue(PrivateKeyState(keys: keys)),
        ],
        child: MaterialApp(
          builder: ResponsivePoints.builder,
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
                body: Builder(
                  builder: (context) => TextButton(
                    key: const ValueKey('open'),
                    onPressed: () => ServerEditPage.route.go(
                      context,
                      args: server == null ? null : ServerEditArgs(server),
                    ),
                    child: const Text('Open editor'),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('open')));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'creates and saves a Tailcat SSH server without requiring a host IP',
    (tester) async {
      const addr = _kSampleTailcatAddr1;
      const derp = 'https://derp.example.com/derpmap.json';

      await openEditor(tester);

      // Fill Name, Port, User, and Password (leaving Host empty).
      await tester.enterText(
        find.widgetWithText(Input, libL10n.name),
        'my-tailcat-box',
      );
      await tester.enterText(find.widgetWithText(Input, libL10n.port), '2222');
      await tester.enterText(find.widgetWithText(Input, libL10n.user), 'ops');
      await tester.enterText(
        find.widgetWithText(Input, libL10n.pwd),
        'pass123',
      );

      // Expand SSH Advanced and select the Tailcat route.
      final sshAdv = find.text(app_locale.l10n.sshAdvanced);
      await tester.scrollUntilVisible(
        sshAdv,
        300,
        scrollable: verticalScrollable(),
      );
      await tester.tap(sshAdv);
      await tester.pumpAndSettle();

      final tcSeg = find.text(app_locale.l10n.sshRouteTailcat).first;
      await tester.scrollUntilVisible(
        tcSeg,
        200,
        scrollable: verticalScrollable(),
      );
      await tester.tap(tcSeg);
      await tester.pumpAndSettle();

      // Tailcat address input is obscured by default (secret capability token).
      final addrInput = find.widgetWithText(Input, app_locale.l10n.tailcatAddress);
      expect(addrInput, findsOneWidget);
      expect(tester.widget<Input>(addrInput).obscureText, isTrue);

      await tester.enterText(addrInput, addr);
      await tester.enterText(
        find.widgetWithText(Input, app_locale.l10n.tailcatDerpMapUrl),
        derp,
      );
      await tester.pump(const Duration(milliseconds: 100));

      // Save without ever filling in a Host/IP.
      await tester.tap(find.widgetWithText(FilledButton, libL10n.save));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('open')), findsOneWidget);

      final saved = Stores.server.fetch().single;
      expect(saved.name, 'my-tailcat-box');
      expect(saved.ssh, isNotNull);
      expect(saved.ssh!.ip, '');
      expect(saved.ssh!.port, 2222);
      expect(saved.ssh!.user, 'ops');
      expect(saved.ssh!.tailcatAddress, addr);
      expect(saved.ssh!.tailcatDerpMapUrl, derp);
      expect(saved.ssh!.proxyId, isNull);
      expect(saved.ssh!.proxyCommand, isNull);
      expect(saved.ssh!.resolvedJumpIds, isEmpty);
      expect(saved.displayAddr, 'ops@tailcat:2222');
      expect(saved.displayAddr, isNot(contains(addr)));
    },
  );

  testWidgets('scans a tailcat:// QR code into the Tailcat address field and saves', (
    tester,
  ) async {
    const addr = _kSampleTailcatAddr1;
    ServerEditPage.tailcatQrScannerOverride = (_) async => 'tailcat://$addr/';

    await openEditor(tester);

    await tester.enterText(
      find.widgetWithText(Input, libL10n.name),
      'qr-tailcat-box',
    );
    await tester.enterText(
      find.widgetWithText(Input, libL10n.pwd),
      'pass123',
    );

    final sshAdv = find.text(app_locale.l10n.sshAdvanced);
    await tester.scrollUntilVisible(
      sshAdv,
      300,
      scrollable: verticalScrollable(),
    );
    await tester.tap(sshAdv);
    await tester.pumpAndSettle();

    final tcSeg = find.text(app_locale.l10n.sshRouteTailcat).first;
    await tester.scrollUntilVisible(
      tcSeg,
      200,
      scrollable: verticalScrollable(),
    );
    await tester.tap(tcSeg);
    await tester.pumpAndSettle();

    final scanBtn = find.byKey(const ValueKey('tailcat_scan_qr'));
    expect(scanBtn, findsOneWidget);
    await tester.scrollUntilVisible(
      scanBtn,
      200,
      scrollable: verticalScrollable(),
    );
    await tester.tap(scanBtn);
    await tester.pumpAndSettle();

    final addrInput = find.widgetWithText(Input, app_locale.l10n.tailcatAddress);
    expect(tester.widget<Input>(addrInput).controller?.text, addr);

    await tester.tap(find.widgetWithText(FilledButton, libL10n.save));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('open')), findsOneWidget);

    final saved = Stores.server.fetch().single;
    expect(saved.name, 'qr-tailcat-box');
    expect(saved.ssh?.tailcatAddress, addr);
  });

  testWidgets('QR scan ignores cancelled scans and rejects invalid payloads without overwriting', (
    tester,
  ) async {
    const existingAddr = _kSampleTailcatAddr1;
    const nextScanResult = 'not-a-valid-tailcat-token';
    String? scanReturn() => nextScanResult;
    var returnNull = false;
    ServerEditPage.tailcatQrScannerOverride = (_) async =>
        returnNull ? null : scanReturn();

    await openEditor(tester);

    final sshAdv = find.text(app_locale.l10n.sshAdvanced);
    await tester.scrollUntilVisible(
      sshAdv,
      300,
      scrollable: verticalScrollable(),
    );
    await tester.tap(sshAdv);
    await tester.pumpAndSettle();

    final tcSeg = find.text(app_locale.l10n.sshRouteTailcat).first;
    await tester.scrollUntilVisible(
      tcSeg,
      200,
      scrollable: verticalScrollable(),
    );
    await tester.tap(tcSeg);
    await tester.pumpAndSettle();

    final addrInput = find.widgetWithText(Input, app_locale.l10n.tailcatAddress);
    await tester.enterText(addrInput, existingAddr);
    await tester.pump();

    final scanBtn = find.byKey(const ValueKey('tailcat_scan_qr'));
    await tester.scrollUntilVisible(
      scanBtn,
      200,
      scrollable: verticalScrollable(),
    );

    // Invalid QR payload leaves existing text intact.
    await tester.tap(scanBtn);
    await tester.pumpAndSettle();
    expect(tester.widget<Input>(addrInput).controller?.text, existingAddr);

    // Cancelled scan (null) is a no-op.
    returnNull = true;
    await tester.tap(scanBtn);
    await tester.pumpAndSettle();
    expect(tester.widget<Input>(addrInput).controller?.text, existingAddr);
  });

  testWidgets('switching an existing Direct server to Tailcat clears stale ssh.ip on save', (
    tester,
  ) async {
    const addr = _kSampleTailcatAddr1;
    const existing = Spi(
      id: 'srv-direct-to-tc',
      name: 'migrating-box',
      ssh: SshCredential(ip: '10.0.0.5', user: 'alice', pwd: 'secret'),
    );

    await openEditor(tester, server: existing);

    final sshAdv = find.text(app_locale.l10n.sshAdvanced);
    await tester.scrollUntilVisible(
      sshAdv,
      300,
      scrollable: verticalScrollable(),
    );
    await tester.tap(sshAdv);
    await tester.pumpAndSettle();

    final tcSeg = find.text(app_locale.l10n.sshRouteTailcat).first;
    await tester.scrollUntilVisible(
      tcSeg,
      200,
      scrollable: verticalScrollable(),
    );
    await tester.tap(tcSeg);
    await tester.pumpAndSettle();

    final addrInput = find.widgetWithText(Input, app_locale.l10n.tailcatAddress);
    await tester.enterText(addrInput, addr);
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.widgetWithText(FilledButton, libL10n.save));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('open')), findsOneWidget);

    final saved = Stores.server.fetchOneRaw('srv-direct-to-tc')!;
    expect(saved.ssh?.ip, '');
    expect(saved.ssh?.tailcatAddress, addr);
  });

  testWidgets('creating a second unnamed Tailcat server gets unique fallback name', (
    tester,
  ) async {
    const existingTailcat = Spi(
      id: 'srv-existing-tc',
      name: SshCredential.tailcatDisplayHost,
      ssh: SshCredential(
        ip: '',
        pwd: 'pw1',
        tailcatAddress: _kSampleTailcatAddr1,
      ),
    );
    const secondAddr = _kSampleTailcatAddr2;

    await openEditor(tester, extraServers: [existingTailcat]);

    await tester.enterText(find.widgetWithText(Input, libL10n.pwd), 'pw2');

    final sshAdv = find.text(app_locale.l10n.sshAdvanced);
    await tester.scrollUntilVisible(
      sshAdv,
      300,
      scrollable: verticalScrollable(),
    );
    await tester.tap(sshAdv);
    await tester.pumpAndSettle();

    final tcSeg = find.text(app_locale.l10n.sshRouteTailcat).first;
    await tester.scrollUntilVisible(
      tcSeg,
      200,
      scrollable: verticalScrollable(),
    );
    await tester.tap(tcSeg);
    await tester.pumpAndSettle();

    final addrInput = find.widgetWithText(Input, app_locale.l10n.tailcatAddress);
    await tester.enterText(addrInput, secondAddr);
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.widgetWithText(FilledButton, libL10n.save));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('open')), findsOneWidget);

    final all = Stores.server.fetch();
    expect(all, hasLength(2));
    final created = all.firstWhere((s) => s.id != existingTailcat.id);
    expect(created.name, '${SshCredential.tailcatDisplayHost}-2');
  });

  testWidgets(
    'hides Tailcat route when library is unavailable, except for existing Tailcat servers',
    (tester) async {
      ServerEditPage.tailcatAvailableOverride = false;

      // 1. New server hides the Tailcat segment.
      await openEditor(tester);
      final sshAdv1 = find.text(app_locale.l10n.sshAdvanced);
      await tester.scrollUntilVisible(
        sshAdv1,
        300,
        scrollable: verticalScrollable(),
      );
      await tester.tap(sshAdv1);
      await tester.pumpAndSettle();

      final cmdSeg = find.text(app_locale.l10n.sshRouteCommand).first;
      await tester.scrollUntilVisible(
        cmdSeg,
        200,
        scrollable: verticalScrollable(),
      );
      expect(find.text(app_locale.l10n.sshRouteTailcat), findsNothing);

      // 2. Existing synced Tailcat server still exposes the segment.
      const syncedTailcat = Spi(
        id: 'srv-synced-tc',
        name: 'synced-tc',
        ssh: SshCredential(
          ip: '',
          pwd: 'pw',
          tailcatAddress: _kSampleTailcatAddr1,
        ),
      );
      await openEditor(tester, server: syncedTailcat);
      final sshAdv2 = find.text(app_locale.l10n.sshAdvanced);
      await tester.scrollUntilVisible(
        sshAdv2,
        300,
        scrollable: verticalScrollable(),
      );
      await tester.tap(sshAdv2);
      await tester.pumpAndSettle();

      final tcSeg = find.text(app_locale.l10n.sshRouteTailcat).first;
      await tester.scrollUntilVisible(
        tcSeg,
        200,
        scrollable: verticalScrollable(),
      );
      expect(tcSeg, findsOneWidget);
    },
  );

  testWidgets(
    'top-right Scan QR flow opens ServerEditPage in Tailcat mode for tailcat:// and bare tc... codes',
    (tester) async {
      const addr = _kSampleTailcatAddr1;
      const addr2 = _kSampleTailcatAddr2;

      Future<void> pumpConsumer(String payload) async {
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              serversProvider.overrideWith(() => _StoreServers(const [])),
              privateKeyProvider.overrideWithValue(const PrivateKeyState()),
            ],
            child: MaterialApp(
              builder: ResponsivePoints.builder,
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
                    body: Consumer(
                      builder: (ctx, ref, _) => TextButton(
                        key: const ValueKey('scan'),
                        onPressed: () => ServerShareUi.consume(
                          ctx,
                          ref,
                          payload,
                          digitsOnly: true,
                        ),
                        child: const Text('Scan QR'),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        );
      }

      // 1. tailcat://tc.../ URI opens ServerEditPage with SSH Advanced expanded
      //    and Tailcat address pre-filled, ready to save.
      await pumpConsumer('tailcat://$addr/');
      await tester.tap(find.byKey(const ValueKey('scan')));
      await tester.pumpAndSettle();

      expect(find.byType(ServerEditPage), findsOneWidget);
      expect(find.widgetWithText(Input, libL10n.host), findsNothing);

      final addrInput = find.widgetWithText(Input, app_locale.l10n.tailcatAddress);
      await tester.scrollUntilVisible(
        addrInput,
        200,
        scrollable: verticalScrollable(),
      );
      expect(addrInput, findsOneWidget);
      final inputWidget = tester.widget<Input>(addrInput);
      expect(inputWidget.obscureText, isTrue);
      expect(inputWidget.controller?.text, addr);

      await tester.scrollUntilVisible(
        find.widgetWithText(Input, libL10n.name),
        -300,
        scrollable: verticalScrollable(),
      );
      await tester.enterText(
        find.widgetWithText(Input, libL10n.name),
        'top-right-qr-tc',
      );
      await tester.enterText(
        find.widgetWithText(Input, libL10n.pwd),
        'pass123',
      );
      await tester.tap(find.widgetWithText(FilledButton, libL10n.save));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('scan')), findsOneWidget);
      final saved = Stores.server.fetch().single;
      expect(saved.name, 'top-right-qr-tc');
      expect(saved.ssh?.ip, '');
      expect(saved.ssh?.tailcatAddress, addr);

      // 2. Bare tc... token also opens ServerEditPage pre-filled in Tailcat mode.
      await pumpConsumer(addr2);
      await tester.tap(find.byKey(const ValueKey('scan')));
      await tester.pumpAndSettle();

      expect(find.byType(ServerEditPage), findsOneWidget);
      expect(find.widgetWithText(Input, libL10n.host), findsNothing);
      final addrInput2 = find.widgetWithText(Input, app_locale.l10n.tailcatAddress);
      await tester.scrollUntilVisible(
        addrInput2,
        200,
        scrollable: verticalScrollable(),
      );
      expect(tester.widget<Input>(addrInput2).controller?.text, addr2);
    },
  );

  testWidgets(
    'top-right Scan QR flow rejects invalid tailcat:// QR without opening editor or saving',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            serversProvider.overrideWith(() => _StoreServers(const [])),
            privateKeyProvider.overrideWithValue(const PrivateKeyState()),
          ],
          child: MaterialApp(
            builder: ResponsivePoints.builder,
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
                  body: Consumer(
                    builder: (ctx, ref, _) => TextButton(
                      key: const ValueKey('scan'),
                      onPressed: () => ServerShareUi.consume(
                        ctx,
                        ref,
                        'tailcat://invalid',
                        digitsOnly: true,
                      ),
                      child: const Text('Scan QR'),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const ValueKey('scan')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('scan')), findsOneWidget);
      expect(find.byType(ServerEditPage), findsNothing);
      expect(Stores.server.fetch(), isEmpty);
    },
  );

  testWidgets(
    'preserves parked disabled Tailcat SSH config with custom DERP URL on unrelated save',
    (tester) async {
      const derp = 'https://derp.example.com/derpmap.json';
      const parked = Spi(
        id: 'srv-parked-tc',
        name: 'parked-tc',
        sshEnabled: false,
        monitorEnabled: true,
        preferredTransport: ServerTransport.ssh,
        ssh: SshCredential(
          ip: '',
          port: 2222,
          user: 'ops',
          tailcatDerpMapUrl: derp,
        ),
        monitorHttp: MonitorHttpCredential(addr: 'https://10.0.0.5:3770'),
      );

      await openEditor(tester, server: parked);
      await tester.enterText(
        find.widgetWithText(Input, libL10n.name),
        'parked-tc-renamed',
      );
      await tester.tap(find.widgetWithText(FilledButton, libL10n.save));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('open')), findsOneWidget);

      final saved = Stores.server.fetchOneRaw('srv-parked-tc')!;
      expect(saved.name, 'parked-tc-renamed');
      expect(saved.sshEnabled, isFalse);
      expect(saved.ssh, isNotNull);
      expect(saved.ssh!.ip, '');
      expect(saved.ssh!.port, 2222);
      expect(saved.ssh!.user, 'ops');
      expect(saved.ssh!.tailcatAddress, isNull);
      expect(saved.ssh!.tailcatDerpMapUrl, derp);
    },
  );

  testWidgets(
    'switching a direct server to Tailcat clears the hidden direct host from SSH summary',
    (tester) async {
      const direct = Spi(
        id: 'srv-direct-summary',
        name: 'direct-summary',
        ssh: SshCredential(ip: '10.0.0.9', port: 2222, user: 'ops'),
      );

      await openEditor(tester, server: direct);
      expect(find.text('ops@10.0.0.9:2222'), findsOneWidget);

      final sshAdv = find.text(app_locale.l10n.sshAdvanced);
      await tester.scrollUntilVisible(
        sshAdv,
        300,
        scrollable: verticalScrollable(),
      );
      await tester.tap(sshAdv);
      await tester.pumpAndSettle();

      final tcSeg = find.text(app_locale.l10n.sshRouteTailcat).first;
      await tester.scrollUntilVisible(
        tcSeg,
        200,
        scrollable: verticalScrollable(),
      );
      await tester.tap(tcSeg);
      await tester.pumpAndSettle();

      expect(find.text('ops@10.0.0.9:2222'), findsNothing);
    },
  );

  testWidgets(
    'parked Tailcat server with blank name falls back to monitor addr and keeps Tailcat tab when native unavailable',
    (tester) async {
      ServerEditPage.tailcatAvailableOverride = false;
      const parked = Spi(
        id: 'srv-parked-blank-name',
        name: 'parked-tc',
        sshEnabled: false,
        monitorEnabled: true,
        preferredTransport: ServerTransport.ssh,
        ssh: SshCredential(ip: '', port: 2222, user: 'ops'),
        monitorHttp: MonitorHttpCredential(addr: 'https://10.0.0.5:3770'),
      );

      await openEditor(tester, server: parked);
      // Enable SSH temporarily to inspect route tabs, switch away to Direct
      // and back to Tailcat while the native library is unavailable.
      final sshSwitch = find.descendant(
        of: find.ancestor(
          of: find.text('SSH'),
          matching: find.byType(CardX),
        ).first,
        matching: find.byType(SwitchX),
      );
      await tester.tap(sshSwitch);
      await tester.pumpAndSettle();

      final sshAdv = find.text(app_locale.l10n.sshAdvanced);
      await tester.scrollUntilVisible(
        sshAdv,
        300,
        scrollable: verticalScrollable(),
      );
      await tester.tap(sshAdv);
      await tester.pumpAndSettle();

      final tcSeg = find.text(app_locale.l10n.sshRouteTailcat).first;
      await tester.scrollUntilVisible(
        tcSeg,
        200,
        scrollable: verticalScrollable(),
      );
      expect(tcSeg, findsOneWidget);
      final sshDirectSeg = find.text(app_locale.l10n.sshRouteDirect).last;
      await tester.ensureVisible(sshDirectSeg);
      await tester.tap(sshDirectSeg);
      await tester.pumpAndSettle();
      // Tailcat tab remains visible even while native library is unavailable
      // and another route tab is selected.
      expect(find.text(app_locale.l10n.sshRouteTailcat), findsWidgets);
      await tester.ensureVisible(tcSeg);
      await tester.tap(tcSeg);
      await tester.pumpAndSettle();

      // Scroll back to top, turn SSH back off, and clear name to verify
      // monitor addr fallback.
      await tester.scrollUntilVisible(
        find.widgetWithText(Input, libL10n.name),
        -300,
        scrollable: verticalScrollable(),
      );
      await tester.tap(sshSwitch);
      await tester.pumpAndSettle();

      await tester.enterText(find.widgetWithText(Input, libL10n.name), '');
      await tester.tap(find.widgetWithText(FilledButton, libL10n.save));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('open')), findsOneWidget);

      final saved = Stores.server.fetchOneRaw('srv-parked-blank-name')!;
      expect(saved.name, 'https://10.0.0.5:3770');
      expect(saved.sshEnabled, isFalse);
      expect(saved.ssh?.ip, '');
    },
  );

  testWidgets(
    'switching a direct server to Tailcat without an address and disabling SSH preserves existing ssh config',
    (tester) async {
      const existing = Spi(
        id: 'srv-direct-park-keep',
        name: 'direct-park',
        sshEnabled: true,
        monitorEnabled: true,
        preferredTransport: ServerTransport.ssh,
        ssh: SshCredential(
          ip: '10.0.0.42',
          port: 2200,
          user: 'alice',
          pwd: 'secret-password',
        ),
        monitorHttp: MonitorHttpCredential(addr: 'https://10.0.0.42:3770'),
      );

      await openEditor(tester, server: existing);

      final sshAdv = find.text(app_locale.l10n.sshAdvanced);
      await tester.scrollUntilVisible(
        sshAdv,
        300,
        scrollable: verticalScrollable(),
      );
      await tester.tap(sshAdv);
      await tester.pumpAndSettle();

      final tcSeg = find.text(app_locale.l10n.sshRouteTailcat).first;
      await tester.scrollUntilVisible(
        tcSeg,
        200,
        scrollable: verticalScrollable(),
      );
      await tester.tap(tcSeg);
      await tester.pumpAndSettle();

      // Scroll back to top and disable SSH without entering a Tailcat address.
      await tester.scrollUntilVisible(
        find.widgetWithText(Input, libL10n.name),
        -300,
        scrollable: verticalScrollable(),
      );
      final sshSwitch = find.descendant(
        of: find.ancestor(
          of: find.text('SSH'),
          matching: find.byType(CardX),
        ).first,
        matching: find.byType(SwitchX),
      );
      await tester.tap(sshSwitch);
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilledButton, libL10n.save));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('open')), findsOneWidget);

      final saved = Stores.server.fetchOneRaw('srv-direct-park-keep')!;
      expect(saved.sshEnabled, isFalse);
      expect(saved.ssh, isNotNull);
      expect(saved.ssh!.ip, '10.0.0.42');
      expect(saved.ssh!.port, 2200);
      expect(saved.ssh!.user, 'alice');
      expect(saved.ssh!.pwd, 'secret-password');
    },
  );

  testWidgets(
    'parked Tailcat server with PVE password auth saves without failing _hasPveLoginUser validation',
    (tester) async {
      const parked = Spi(
        id: 'srv-parked-pve-pwd',
        name: 'parked-pve',
        sshEnabled: false,
        monitorEnabled: true,
        preferredTransport: ServerTransport.ssh,
        ssh: SshCredential(ip: '', port: 2222, user: 'ops'),
        monitorHttp: MonitorHttpCredential(addr: 'https://10.0.0.8:3770'),
      );
      Stores.server.put(parked);
      Stores.pve.put(
        parked.id,
        const PveConfig(
          addr: 'https://127.0.0.1:8006',
          auth: PveAuth.password,
          pwd: 'pve-secret',
        ),
      );

      await openEditor(tester, server: parked);
      await tester.enterText(
        find.widgetWithText(Input, libL10n.name),
        'parked-pve-edited',
      );
      await tester.tap(find.widgetWithText(FilledButton, libL10n.save));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('open')), findsOneWidget);

      final saved = Stores.server.fetchOneRaw('srv-parked-pve-pwd')!;
      expect(saved.name, 'parked-pve-edited');
      expect(saved.ssh?.user, 'ops');
      expect(Stores.pve.fetch('srv-parked-pve-pwd')?.auth, PveAuth.password);
    },
  );

  testWidgets(
    'keepExisting SSH key preserves PVE password ownership when switching to Tailcat tab and disabling SSH',
    (tester) async {
      const keyInfo = PrivateKeyInfo(
        id: 'key-keep-1',
        name: 'ops-key',
        key: '-----BEGIN OPENSSH PRIVATE KEY-----\ntest\n-----END OPENSSH PRIVATE KEY-----',
      );
      Stores.key.put(keyInfo);
      const existing = Spi(
        id: 'srv-direct-key-pve',
        name: 'direct-key-pve',
        sshEnabled: true,
        monitorEnabled: true,
        preferredTransport: ServerTransport.ssh,
        ssh: SshCredential(
          ip: '10.0.0.50',
          port: 22,
          user: 'root',
          keyId: 'key-keep-1',
        ),
        monitorHttp: MonitorHttpCredential(addr: 'https://10.0.0.50:3770'),
      );
      Stores.server.put(existing);
      Stores.pve.put(
        existing.id,
        const PveConfig(
          addr: 'https://127.0.0.1:8006',
          auth: PveAuth.password,
          pwd: 'pve-owned-secret',
        ),
      );

      await openEditor(tester, server: existing, keys: const [keyInfo]);

      // Turn off key auth in the form (clearing selectedKeys) then switch to
      // Tailcat tab without an address and turn SSH off: keepExisting retains
      // spi!.ssh (including keyId), so PVE password ownership stays intact.
      final keyAuthSwitch = find.descendant(
        of: find.ancestor(
          of: find.text(app_locale.l10n.keyAuth),
          matching: find.byType(ListTile),
        ).first,
        matching: find.byType(SwitchX),
      );
      await tester.scrollUntilVisible(
        keyAuthSwitch,
        200,
        scrollable: verticalScrollable(),
      );
      await tester.tap(keyAuthSwitch);
      await tester.pumpAndSettle();

      final sshAdv = find.text(app_locale.l10n.sshAdvanced);
      await tester.scrollUntilVisible(
        sshAdv,
        300,
        scrollable: verticalScrollable(),
      );
      await tester.tap(sshAdv);
      await tester.pumpAndSettle();

      final tcSeg = find.text(app_locale.l10n.sshRouteTailcat).first;
      await tester.scrollUntilVisible(
        tcSeg,
        200,
        scrollable: verticalScrollable(),
      );
      await tester.tap(tcSeg);
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.widgetWithText(Input, libL10n.name),
        -300,
        scrollable: verticalScrollable(),
      );
      final sshSwitch = find.descendant(
        of: find.ancestor(
          of: find.text('SSH'),
          matching: find.byType(CardX),
        ).first,
        matching: find.byType(SwitchX),
      );
      await tester.tap(sshSwitch);
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilledButton, libL10n.save));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('open')), findsOneWidget);

      final savedSpi = Stores.server.fetchOneRaw(existing.id)!;
      expect(savedSpi.ssh?.resolvedKeyIds, ['key-keep-1']);
      expect(Stores.pve.fetch(existing.id)?.pwd, 'pve-owned-secret');
    },
  );
}

final class _StoreServers extends ServersNotifier {
  _StoreServers(this.initial);

  final List<Spi> initial;

  @override
  ServersState build() => ServersState(
    servers: {for (final s in initial) s.id: s},
    serverOrder: [for (final s in initial) s.id],
  );

  @override
  Future<void> reload({bool refreshConnections = true}) async {
    Stores.server.dropCache();
    final all = Stores.server.fetch();
    state = ServersState(
      servers: {for (final s in all) s.id: s},
      serverOrder: [for (final s in all) s.id],
    );
  }

  @override
  Future<void> addServer(Spi spi) async {
    Stores.server.put(spi);
    state = state.copyWith(
      servers: {...state.servers, spi.id: spi},
      serverOrder: [...state.serverOrder, spi.id],
    );
  }

  @override
  Future<void> updateServer(Spi old, Spi newSpi) async {
    Stores.server.update(old, newSpi);
    state = state.copyWith(servers: {...state.servers, newSpi.id: newSpi});
  }
}
