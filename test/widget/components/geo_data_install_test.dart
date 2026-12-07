import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/core/service/geo_data.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/widget/geo_data_install.dart';

import '../../helpers/geo_fixture.dart';
import '../../helpers/local_http.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUpAll(() {
    tempDir = Directory.systemTemp.createTempSync('geo_data_install_test_');
    Paths.doc = tempDir.path;
  });

  tearDownAll(() async {
    await GeoData.shared.remove();
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  Future<BuildContext> pumpHost(WidgetTester tester) async {
    late BuildContext captured;
    await tester.pumpWidget(
      MaterialApp(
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
    );
    return captured;
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> pumpUntilFound(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 50; i++) {
      if (finder.evaluate().isNotEmpty) {
        await settle(tester);
        return;
      }
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('shows failure sheet when manifest is unreachable and guards re-entry', (
    tester,
  ) async {
    final ctx = await pumpHost(tester);
    final progressCalls = <(int, int)>[];

    // Default TestWidgetsFlutterBinding HttpOverrides answers 400.
    final future = GeoDataInstall.run(
      ctx,
      onProgress: (got, total) => progressCalls.add((got, total)),
    );

    // Concurrent call returns false immediately while first run is in flight.
    expect(await GeoDataInstall.run(ctx), isFalse);

    await settle(tester);

    expect(progressCalls, [(0, 0)]);
    expect(find.text(libL10n.fail), findsOneWidget);
    expect(find.text(app_locale.l10n.geoDataUnreachable), findsOneWidget);

    await tester.tap(find.text(libL10n.ok));
    await settle(tester);

    expect(await future, isFalse);
  });

  testWidgets('consent sheet shows attribution and current-version check notifies user', (
    tester,
  ) async {
    final bodies = <String, List<int>>{};
    final assets = <Map<String, Object?>>[];
    for (final (name, family) in [('ip4', 4), ('ip6', 6)]) {
      final raw = File('test/fixtures/geo/bundle_${name}_v1.bin').readAsBytesSync();
      final packed = gzip.encode(raw);
      final filename = '${name}_city_v1.bin.gz';
      bodies[filename] = packed;
      assets.add({
        'name': filename,
        'family': family,
        'bytes': packed.length,
        'unpackedBytes': raw.length,
        'sha256': sha256.convert(packed).toString(),
      });
    }
    const attribution = 'Test Geo Attribution CC BY 4.0';
    final document = {
      'version': 1,
      'generated': '2026-09',
      'attribution': attribution,
      'assets': assets,
    };
    bodies['manifest.json'] = utf8.encode(jsonEncode(document));

    final server = await tester.runAsync(() async {
      final srv = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      srv.listen((request) async {
        final bytes = bodies[request.uri.pathSegments.last];
        if (bytes == null) {
          request.response.statusCode = 404;
        } else {
          request.response.add(bytes);
        }
        await request.response.close();
      });
      return srv;
    });
    final localHttp = LocalHttp(server!);
    addTearDown(() async {
      await tester.runAsync(() => server.close(force: true));
      await tester.runAsync(() => GeoData.shared.remove());
    });

    final ctx = await pumpHost(tester);

    Future<bool> runWithLocalHttp() => HttpOverrides.runWithHttpOverrides(
      () => GeoDataInstall.run(ctx),
      localHttp,
    );

    // 1. Decline flow: consent sheet shows attribution + CountDownBtn; cancel returns false.
    final declineFuture = runWithLocalHttp();
    await pumpUntilFound(tester, find.text(app_locale.l10n.geoData));

    expect(find.text(app_locale.l10n.geoData), findsOneWidget);
    expect(find.textContaining(attribution), findsWidgets);
    expect(find.byType(CountDownBtn), findsOneWidget);

    await tester.tap(find.text(libL10n.cancel));
    await settle(tester);
    expect(await declineFuture, isFalse);

    // 2. Already current: after installing matching vectors, notifies and returns false.
    await tester.runAsync(installGeoVectors);
    expect(GeoData.shared.installed()?.generated, '2026-09');

    final currentFuture = runWithLocalHttp();
    await pumpUntilFound(tester, find.text(app_locale.l10n.geoDataCurrent('2026-09')));

    expect(find.text(app_locale.l10n.geoDataCurrent('2026-09')), findsOneWidget);
    await tester.tap(find.text(libL10n.ok));
    await settle(tester);
    expect(await currentFuture, isFalse);
  });
}
