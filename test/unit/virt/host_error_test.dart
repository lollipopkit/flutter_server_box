import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/generated/l10n/l10n_en.dart';
import 'package:server_box/view/page/virt/host_error.dart';

import '../../helpers/test_db.dart';

Widget _wrap(Widget child) => ProviderScope(
  child: MaterialApp(
    home: Scaffold(body: child),
  ),
);

void main() {
  setUp(() async {
    await openTestDb();
    l10n = AppLocalizationsEn();
  });

  tearDown(closeTestDb);

  group('VirtHostErrCard', () {
    testWidgets('shows info icon and OTP action for needTfa', (tester) async {
      const err = VirtErr(type: VirtErrType.needTfa, message: 'Enter TOTP');
      await tester.pumpWidget(
        _wrap(const VirtHostErrCard(serverId: 'srv-1', err: err)),
      );

      expect(find.byIcon(Icons.info_outline), findsOneWidget);
      expect(find.text(l10n.pveOtpLabel), findsOneWidget);
      expect(find.text('Enter TOTP'), findsOneWidget);
    });

    testWidgets('shows certificate action for certUnconfirmed and certChanged', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          const VirtHostErrCard(
            serverId: 'srv-1',
            err: VirtErr(type: VirtErrType.certUnconfirmed),
          ),
        ),
      );
      expect(find.text(l10n.bmcCert), findsOneWidget);

      await tester.pumpWidget(
        _wrap(
          const VirtHostErrCard(
            serverId: 'srv-1',
            err: VirtErr(type: VirtErrType.certChanged),
          ),
        ),
      );
      expect(find.text(l10n.bmcCert), findsOneWidget);
    });

    testWidgets('shows sudo password action for sudoPasswordRequired and sudoPasswordRejected', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          const VirtHostErrCard(
            serverId: 'srv-1',
            err: VirtErr(type: VirtErrType.sudoPasswordRequired),
          ),
        ),
      );
      expect(find.text(libL10n.sudoPassword), findsOneWidget);

      await tester.pumpWidget(
        _wrap(
          const VirtHostErrCard(
            serverId: 'srv-1',
            err: VirtErr(type: VirtErrType.sudoPasswordRejected),
          ),
        ),
      );
      expect(find.text(libL10n.sudoPassword), findsOneWidget);
    });

    testWidgets('shows edit action for notConfigured and no action button for serverRemoved', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          const VirtHostErrCard(
            serverId: 'srv-1',
            err: VirtErr(type: VirtErrType.notConfigured),
          ),
        ),
      );
      expect(find.text(libL10n.edit), findsOneWidget);

      await tester.pumpWidget(
        _wrap(
          const VirtHostErrCard(
            serverId: 'srv-1',
            err: VirtErr(type: VirtErrType.serverRemoved),
          ),
        ),
      );
      expect(find.byIcon(Icons.error_outline), findsOneWidget);
      expect(find.text(libL10n.retry), findsNothing);
      expect(find.text(libL10n.edit), findsNothing);
    });

    testWidgets('shows error icon and retry action for unreachable error', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const VirtHostErrCard(
            serverId: 'srv-1',
            err: VirtErr(type: VirtErrType.unreachable, message: 'Timed out'),
          ),
        ),
      );

      expect(find.byIcon(Icons.error_outline), findsOneWidget);
      expect(find.text(libL10n.retry), findsOneWidget);
      expect(find.text('Timed out'), findsOneWidget);
    });
  });
}
