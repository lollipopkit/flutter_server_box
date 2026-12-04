import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/app/tab.dart';
import 'package:server_box/data/model/server/server.dart';
import 'package:server_box/data/model/server/status/conn.dart';
import 'package:server_box/data/model/server/status/cpu.dart';
import 'package:server_box/data/model/server/status/disk.dart';
import 'package:server_box/data/model/server/status/memory.dart';
import 'package:server_box/data/model/server/status/net_speed.dart';
import 'package:server_box/data/model/server/status/temp.dart';
import 'package:server_box/data/model/server/system.dart';
import 'package:server_box/data/provider/app/session_requests.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/store/connection_stats.dart';
import 'package:server_box/data/store/private_key.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/setting.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/generated/l10n/l10n_en.dart';
import 'package:server_box/view/page/server/card/card.dart';
import 'package:server_box/view/page/server/card/density.dart';

import '../helpers/spi_fixture.dart';
import '../helpers/test_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('server-box-pwchange-');
    await openTestDb();
    getIt.registerSingleton<SettingStore>(SettingStore('setting_test'));
    getIt.registerSingleton<ServerStore>(ServerStore());
    getIt.registerSingleton<ConnectionStatsStore>(ConnectionStatsStore());
    getIt.registerSingleton<PrivateKeyStore>(PrivateKeyStore());
    Stores.setting.serverStatusUpdateInterval.put(0);
  });

  tearDown(() async {
    await getIt.reset();
    await SqliteDb.close();
    await tempDir.delete(recursive: true);
  });

  ServerState expiredPasswordState() {
    final status = ServerStatus(
      cpu: Cpus(),
      mem: const Memory(total: 0, free: 0, avail: 0),
      disk: const [],
      tcp: const Conn(maxConn: 0, fail: 0),
      netSpeed: NetSpeed(),
      swap: const Swap(total: 0, free: 0, cached: 0),
      temps: Temperatures(),
      system: SystemType.linux,
      diskIO: DiskIO(),
    );
    status.err = const SSHErr(
      type: SSHErrType.passwordChangeRequired,
      message:
          'WARNING: Your password has expired.\n'
          'Password change required but no TTY available.',
    );
    return ServerState(
      spi: spiFixture(id: 'srv-expired', name: 'web', ip: '192.0.2.10', user: 'root'),
      status: status,
      conn: ServerConn.failed,
    );
  }

  testWidgets('card shows password-change guidance and opens terminal only when clicked', (tester) async {
    tester.view.physicalSize = const Size(700, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final container = ProviderContainer();
    addTearDown(container.dispose);

    final srv = expiredPasswordState();
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          localizationsDelegates: const [...appLocalizationsDelegates],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ServerCard(
              srv: srv,
              promoted: null,
              onPromote: (_) {},
              onToggleExpanded: () {},
              onTap: () {},
              density: ServerListDensity.cards,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(
      find.text(AppLocalizationsEn().sshPasswordChangeRequiredTip),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.terminal), findsOneWidget);
    expect(container.read(terminalRequestsProvider), isEmpty);

    await tester.tap(find.byIcon(Icons.terminal));
    await tester.pump();

    final requests = container.read(terminalRequestsProvider);
    expect(requests, hasLength(1));
    expect(requests.single.spi.id, 'srv-expired');
    expect(container.read(homeTabRequestProvider), AppTab.ssh);
  });
}
