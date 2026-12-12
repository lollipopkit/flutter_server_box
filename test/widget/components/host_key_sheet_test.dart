import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/ssh/host_keys.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/widget/host_key_sheet.dart';

import '../../helpers/route_fixture.dart';
import '../../helpers/test_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Future<bool> Function(HostKeyPromptInfo, BuildContext?) previousShow;

  setUp(() async {
    await openTestDb();
    previousShow = HostKeySheet.show;
    installHostKeySheet();
  });

  tearDown(() async {
    HostKeySheet.show = previousShow;
    await closeTestDb();
  });

  Future<List<bool>> openPrompt(
    WidgetTester tester,
    HostKeyPromptInfo info,
  ) async {
    final answers = <bool>[];
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: app_locale.appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) {
            app_locale.l10n = AppLocalizations.of(context)!;
            context.setLibL10n();
            return Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () async {
                    answers.add(await HostKeySheet.show(info, context));
                  },
                  child: const Text('ask'),
                ),
              ),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('ask'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    return answers;
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('returns false when no context is available', (tester) async {
    final info = HostKeyPromptInfo(
      spi: seedSshServer(name: 'prod-1', host: '192.168.1.10'),
      keyType: 'ssh-ed25519',
      fingerprint: 'SHA256:abcdef1234567890',
      isMismatch: false,
    );

    expect(await HostKeySheet.show(info, null), isFalse);
  });

  testWidgets('shows new host key details and returns true on OK', (
    tester,
  ) async {
    final spi = seedSshServer(name: 'web-01', host: '10.0.0.10', port: 2222);
    final info = HostKeyPromptInfo(
      spi: spi,
      keyType: 'ssh-ed25519',
      fingerprint: 'SHA256:newKeyFingerprint',
      isMismatch: false,
    );

    final answers = await openPrompt(tester, info);

    expect(find.text(libL10n.attention), findsOneWidget);
    expect(find.text(app_locale.l10n.sshHostKeyNewDesc('web-01')), findsOneWidget);
    expect(find.text('${libL10n.server}: web-01'), findsOneWidget);
    expect(
      find.text('${libL10n.addr}: ${SpiRouteQuery.displayAddrOf(spi)}'),
      findsOneWidget,
    );
    expect(
      find.text('${app_locale.l10n.sshHostKeyType}: ssh-ed25519'),
      findsOneWidget,
    );
    expect(find.text('SHA256:newKeyFingerprint'), findsOneWidget);

    await tester.tap(find.text(libL10n.ok));
    await settle(tester);

    expect(answers, [true]);
  });

  testWidgets('shows mismatch details with previous fingerprint and refuses barrier dismiss', (
    tester,
  ) async {
    final spi = seedSshServer(name: 'db-01', host: '10.0.0.20');
    final info = HostKeyPromptInfo(
      spi: spi,
      keyType: 'ssh-rsa',
      fingerprint: 'SHA256:replacementKey',
      isMismatch: true,
      previousFingerprint: 'SHA256:originalKey',
    );

    final answers = await openPrompt(tester, info);

    expect(
      find.text(app_locale.l10n.sshHostKeyChangedDesc('db-01')),
      findsOneWidget,
    );
    expect(
      find.text(app_locale.l10n.sshHostKeyStoredFingerprint('SHA256:originalKey')),
      findsOneWidget,
    );

    // Non-dismissible: tapping barrier must keep sheet visible.
    await tester.tapAt(const Offset(5, 5));
    await settle(tester);
    expect(find.text(libL10n.attention), findsOneWidget);
    expect(answers, isEmpty);

    await tester.tap(find.text(libL10n.cancel));
    await settle(tester);

    expect(answers, [false]);
  });
}
