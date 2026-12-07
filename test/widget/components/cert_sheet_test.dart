import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/core/utils/cert_fingerprint.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/src/rust/api/bmc.dart' show CertInfo;
import 'package:server_box/view/widget/cert_sheet.dart';

import '../../helpers/rust_lib_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(initRustLibForTest);

  CertInfo makeCert({
    String fingerprint =
        '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
    String subject = '/CN=pve.local/O=Homelab',
    String issuer = '/CN=pve.local/O=Homelab',
    int? notBeforeSec,
    int? notAfterSec,
  }) {
    final nowSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    return CertInfo(
      fingerprint: fingerprint,
      subject: subject,
      issuer: issuer,
      notBefore: PlatformInt64Util.from(notBeforeSec ?? nowSec - 86400),
      notAfter: PlatformInt64Util.from(notAfterSec ?? nowSec + 86400 * 365),
    );
  }

  Future<List<bool>> openSheet(
    WidgetTester tester, {
    required CertInfo cert,
    String? previous,
    String? source,
    bool reconnects = true,
  }) async {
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
                    answers.add(
                      await showCertTrustSheet(
                        context,
                        cert: cert,
                        previous: previous,
                        source: source,
                        reconnects: reconnects,
                      ),
                    );
                  },
                  child: const Text('open'),
                ),
              ),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    return answers;
  }

  Future<void> settleSheet(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('shows unverified cert details, source, and accepts on tap', (
    tester,
  ) async {
    final cert = makeCert();
    final answers = await openSheet(
      tester,
      cert: cert,
      source: '10.0.0.5:8006',
    );

    expect(find.text(app_locale.l10n.remoteDesktopTrustCertificate), findsOneWidget);
    expect(
      find.text(app_locale.l10n.remoteDesktopCertificateUnverifiedTip),
      findsOneWidget,
    );
    expect(find.text('${libL10n.addr}: 10.0.0.5:8006'), findsOneWidget);
    expect(find.text('SHA-256\n${cert.prettyFingerprint}'), findsOneWidget);
    expect(
      find.text(app_locale.l10n.remoteDesktopCertificateSubject(cert.subject)),
      findsOneWidget,
    );
    expect(
      find.text(app_locale.l10n.remoteDesktopCertificateIssuer(cert.issuer)),
      findsOneWidget,
    );
    expect(find.text(app_locale.l10n.bmcCertExpired), findsNothing);
    expect(
      find.text(app_locale.l10n.remoteDesktopTrustReconnect),
      findsOneWidget,
    );

    await tester.tap(find.text(app_locale.l10n.remoteDesktopTrustReconnect));
    await settleSheet(tester);

    expect(answers, [true]);
  });

  testWidgets('uses certTrust label when reconnects is false', (tester) async {
    final cert = makeCert();
    final answers = await openSheet(tester, cert: cert, reconnects: false);

    expect(find.text(app_locale.l10n.certTrust), findsOneWidget);
    expect(
      find.text(app_locale.l10n.remoteDesktopTrustReconnect),
      findsNothing,
    );

    await tester.tap(find.text(app_locale.l10n.certTrust));
    await settleSheet(tester);
    expect(answers, [true]);
  });

  testWidgets('shows changed cert warning and previous fingerprint', (
    tester,
  ) async {
    const prev =
        'fedcba9876543210fedcba9876543210fedcba9876543210fedcba9876543210';
    final cert = makeCert();
    final answers = await openSheet(tester, cert: cert, previous: prev);

    expect(find.text(app_locale.l10n.virtErrCertChanged), findsOneWidget);
    expect(
      find.text(app_locale.l10n.remoteDesktopCertificateChangedTip),
      findsOneWidget,
    );
    expect(
      find.text(
        app_locale.l10n.remoteDesktopPreviousCertificate(
          prettyCertFingerprint(prev),
        ),
      ),
      findsOneWidget,
    );
    expect(find.text(app_locale.l10n.remoteDesktopReplaceTrust), findsOneWidget);

    await tester.tap(find.text(libL10n.cancel));
    await settleSheet(tester);
    expect(answers, [false]);
  });

  testWidgets('displays expired warning when cert is past validity', (
    tester,
  ) async {
    final expiredCert = makeCert(
      notBeforeSec: 1500000000,
      notAfterSec: 1600000000,
    );
    final answers = await openSheet(tester, cert: expiredCert);

    expect(find.text(app_locale.l10n.bmcCertExpired), findsOneWidget);

    // Non-dismissible: tapping barrier must not dismiss.
    await tester.tapAt(const Offset(5, 5));
    await settleSheet(tester);
    expect(find.text(app_locale.l10n.bmcCertExpired), findsOneWidget);
    expect(answers, isEmpty);

    await tester.tap(find.text(libL10n.cancel));
    await settleSheet(tester);
    expect(answers, [false]);
  });
}
