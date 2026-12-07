import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icons_plus/icons_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/server/monitor/monitor_http_credential.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/server/detail/bar_actions.dart';

import '../../helpers/spi_fixture.dart';
import '../../helpers/test_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(openTestDb);
  tearDown(closeTestDb);

  Future<BuildContext> pumpHost(WidgetTester tester) async {
    late BuildContext captured;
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
              captured = context;
              return const Scaffold(body: SizedBox.shrink());
            },
          ),
        ),
      ),
    );
    await tester.pump();
    return captured;
  }

  testWidgets('returns 3 actions for SSH-only server without monitor settings', (
    tester,
  ) async {
    final context = await pumpHost(tester);
    final sshOnly = spiFixture(id: 'ssh-1', name: 'SshBox', ip: '10.0.0.1');

    final actions = ServerPageAction.of(context, sshOnly);
    expect(actions.map((a) => a.label).toList(), [
      libL10n.share,
      app_locale.l10n.shareStatus,
      libL10n.edit,
    ]);
    expect(actions.map((a) => a.icon).toList(), [
      Icons.share,
      Icons.image_outlined,
      Icons.edit,
    ]);
  });

  testWidgets('includes monitorSettings before edit when monitorOn is non-null', (
    tester,
  ) async {
    final context = await pumpHost(tester);
    const withMonitor = Spi(
      id: 'mon-1',
      name: 'MonBox',
      monitorHttp: MonitorHttpCredential(
        addr: 'https://10.0.0.2:3770',
        pwd: 'pw',
      ),
    );

    final actions = ServerPageAction.of(context, withMonitor);
    expect(actions.map((a) => a.label).toList(), [
      libL10n.share,
      app_locale.l10n.shareStatus,
      app_locale.l10n.monitorSettings,
      libL10n.edit,
    ]);
    expect(actions[2].icon, MingCute.settings_2_line);
  });

  testWidgets('omits monitorSettings when monitor is disabled or server is local', (
    tester,
  ) async {
    final context = await pumpHost(tester);
    const disabledMonitor = Spi(
      id: 'mon-off',
      name: 'MonOff',
      monitorHttp: MonitorHttpCredential(
        addr: 'https://10.0.0.3:3770',
        pwd: 'pw',
      ),
      monitorEnabled: false,
    );
    expect(ServerPageAction.of(context, disabledMonitor).length, 3);

    const localWithMonitor = Spi(
      id: 'local-1',
      name: 'Local',
      local: true,
      monitorHttp: MonitorHttpCredential(
        addr: 'https://127.0.0.1:3770',
        pwd: 'pw',
      ),
    );
    expect(ServerPageAction.of(context, localWithMonitor).length, 3);
  });
}
