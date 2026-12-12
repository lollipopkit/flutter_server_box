import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/core/route.dart';
import 'package:server_box/data/model/app/scripts/cmd_types.dart';
import 'package:server_box/data/model/server/server.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/status/conn.dart';
import 'package:server_box/data/model/server/status/cpu.dart';
import 'package:server_box/data/model/server/status/disk.dart';
import 'package:server_box/data/model/server/status/memory.dart';
import 'package:server_box/data/model/server/status/net_speed.dart';
import 'package:server_box/data/model/server/status/temp.dart';
import 'package:server_box/data/model/server/system.dart';
import 'package:server_box/data/provider/server/data_source.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/server/share_status/data.dart';
import 'package:server_box/view/page/server/share_status/page.dart';
import 'package:server_box/view/page/server/share_status/poster.dart';

import '../helpers/rust_lib_helper.dart';

ServerState _sampleServer() {
  final ns = NetSpeed();
  final status = ServerStatus(
    cpu: Cpus(),
    mem: const Memory(total: 8 << 20, free: 2 << 20, avail: 4 << 20),
    disk: [
      Disk(
        path: '/dev/vda1',
        mount: '/',
        usedPercent: 48,
        used: BigInt.from(48 << 20),
        size: BigInt.from(100 << 20),
        avail: BigInt.from(52 << 20),
      ),
    ],
    tcp: const Conn(maxConn: 0, fail: 0),
    netSpeed: ns,
    swap: const Swap(total: 2 << 20, free: 1 << 20, cached: 0),
    temps: Temperatures(),
    system: SystemType.linux,
    diskIO: DiskIO(),
  )
    ..more[StatusCmdType.sys] = 'Ubuntu 24.04'
    ..more[StatusCmdType.host] = 'edge-01.internal'
    ..more[StatusCmdType.uptime] = 'up 12d'
    ..ips = const ['8.8.8.8'];
  for (final (i, bytes) in [0, 1000, 3000].indexed) {
    ns.update([
      NetSpeedPart('eth0', BigInt.from(bytes), BigInt.from(bytes), i + 1),
    ]);
    status.recordSample(timeMs: (i + 1) * 1000);
  }
  return ServerState(
    spi: const Spi(id: 'srv-share', name: 'hk-edge'),
    status: status,
  );
}

final class _FakeServerNotifier extends ServerNotifier {
  _FakeServerNotifier(this._initial);

  final ServerState _initial;

  @override
  ServerState build(String id) => _initial;
}

void main() {
  setUpAll(initRustLibForTest);

  Future<void> pumpSharePage(
    WidgetTester tester, {
    required Size size,
  }) async {
    final srv = _sampleServer();
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          serverProvider(srv.spi.id).overrideWith(
            () => _FakeServerNotifier(srv),
          ),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: app_locale.appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              return ServerStatusSharePage(args: SpiRequiredArgs(srv.spi));
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('desktop layout renders poster with app version, switches style and plain text', (
    tester,
  ) async {
    await pumpSharePage(tester, size: const Size(1100, 820));

    expect(find.byType(StatusPosterCard), findsOneWidget);
    expect(find.text(StatusPoster.appVersion), findsOneWidget);
    expect(find.text('hk-edge'), findsOneWidget);
    expect(find.text('edge-01.internal'), findsOneWidget);
    expect(find.text('8.8.8.8'), findsOneWidget);

    // Switch preview to Plain text mode and confirm host & IP appear before hiding.
    await tester.tap(find.text(app_locale.l10n.sharePlainText));
    await tester.pumpAndSettle();
    expect(find.byType(StatusPosterCard), findsNothing);
    var summaryText = tester.widget<SelectableText>(find.byType(SelectableText)).data!;
    expect(summaryText, contains(StatusPoster.appVersion));
    expect(summaryText, contains('edge-01.internal'));
    expect(summaryText, contains('8.8.8.8'));

    // Switch back to Image mode, switch style to Crisp, and enable hideHostAndIp.
    await tester.tap(find.text(libL10n.image));
    await tester.pumpAndSettle();
    await tester.tap(find.text(app_locale.l10n.layoutStyleCrisp));
    await tester.pumpAndSettle();
    expect(find.textContaining(app_locale.l10n.layoutStyleCrisp), findsWidgets);

    await tester.tap(find.text(app_locale.l10n.hideHostAndIp));
    await tester.pumpAndSettle();
    expect(find.text('edge-01.internal'), findsNothing);
    expect(find.text('8.8.8.8'), findsNothing);

    // Switch to Plain text mode and verify both host & IP are excluded.
    await tester.tap(find.text(app_locale.l10n.sharePlainText));
    await tester.pumpAndSettle();
    summaryText = tester.widget<SelectableText>(find.byType(SelectableText)).data!;
    expect(summaryText, contains(StatusPoster.appVersion));
    expect(summaryText, isNot(contains('edge-01.internal')));
    expect(summaryText, isNot(contains('8.8.8.8')));
  });

  testWidgets('phone layout shows quick dock pills and opens customize sheet', (
    tester,
  ) async {
    await pumpSharePage(tester, size: const Size(390, 844));

    expect(find.byType(StatusPosterCard), findsOneWidget);
    expect(find.text(StatusPoster.appVersion), findsOneWidget);

    // Quick-toggle Bento -> Crisp from bottom dock.
    await tester.tap(find.text(app_locale.l10n.layoutStyleBento));
    await tester.pumpAndSettle();
    expect(find.text(app_locale.l10n.layoutStyleCrisp), findsOneWidget);

    // Open customize sheet via privacy quick pill.
    await tester.tap(find.text(app_locale.l10n.privacy));
    await tester.pumpAndSettle();
    expect(find.text(app_locale.l10n.hideServerName), findsOneWidget);
    expect(find.text(app_locale.l10n.hideHostAndIp), findsOneWidget);
  });
}
