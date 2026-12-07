import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/server/benchmark/yabs_options.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/src/rust/api/bench.dart' as ffi;
import 'package:server_box/view/page/benchmark/config.dart';
import 'package:server_box/view/page/benchmark/estimate.dart';

import '../../helpers/rust_lib_helper.dart';

void main() {
  setUpAll(initRustLibForTest);

  Future<void> pumpConfig(
    WidgetTester tester, {
    required ValueChanged<YabsOptions> onStart,
    YabsOptions? initial,
    bool busy = false,
  }) async {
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
              return Scaffold(
                body: BenchmarkConfig(
                  initial: initial,
                  busy: busy,
                  onStart: onStart,
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('renders default options, estimates, upstream version, and starts with defaults', (tester) async {
    YabsOptions? started;
    await pumpConfig(tester, onStart: (o) => started = o);

    const defaults = YabsOptions();
    const est = BenchmarkEstimate(defaults);

    expect(find.text(libL10n.disk), findsOneWidget);
    expect(find.text(libL10n.network), findsOneWidget);
    expect(find.text(app_locale.l10n.benchmarkReducedNetwork), findsOneWidget);
    expect(find.text('CPU'), findsOneWidget);
    expect(find.text(app_locale.l10n.benchmarkPublicBadge), findsNothing);
    expect(
      find.text(app_locale.l10n.benchmarkUpstream(ffi.benchUpstreamVersion())),
      findsOneWidget,
    );
    expect(
      find.text(app_locale.l10n.benchmarkEstimatedTime(est.minutes)),
      findsOneWidget,
    );
    expect(
      find.text(app_locale.l10n.benchmarkEstimatedTraffic(est.trafficBytes.bytes2Str)),
      findsOneWidget,
    );
    expect(
      find.text('${libL10n.disk} ${est.requiredFreeBytes!.bytes2Str}'),
      findsOneWidget,
    );

    await tester.tap(find.text(libL10n.start));
    await tester.pump();
    expect(started, defaults);
  });

  testWidgets('toggling network off hides reducedNetwork; toggling CPU on shows badge and version picker', (tester) async {
    YabsOptions? started;
    await pumpConfig(tester, onStart: (o) => started = o);

    // Turn network off
    await tester.tap(find.text(libL10n.network));
    await tester.pump();
    expect(find.text(app_locale.l10n.benchmarkReducedNetwork), findsNothing);

    // Turn CPU on
    await tester.tap(find.text('CPU'));
    await tester.pump();
    expect(find.text(app_locale.l10n.benchmarkPublicBadge), findsOneWidget);
    expect(find.text(GeekbenchVersion.v6.label), findsOneWidget);

    // Pick Geekbench v5
    await tester.tap(find.text('v5'));
    await tester.pump();
    expect(find.text(GeekbenchVersion.v5.label), findsOneWidget);

    await tester.tap(find.text(libL10n.start));
    await tester.pump();
    expect(started?.network, isFalse);
    expect(started?.cpu, isTrue);
    expect(started?.geekbenchVersion, GeekbenchVersion.v5);
  });

  testWidgets('shows benchmarkNothingSelected when all phases are disabled', (tester) async {
    await pumpConfig(
      tester,
      initial: const YabsOptions(disk: false, network: false, cpu: false),
      onStart: (_) {},
    );

    expect(find.text(app_locale.l10n.benchmarkNothingSelected), findsOneWidget);
  });

  testWidgets('advanced group auto-expands with custom options and trims workDir on start', (tester) async {
    YabsOptions? started;
    await pumpConfig(
      tester,
      initial: const YabsOptions(ipInfo: true, workDir: '/mnt/data'),
      onStart: (o) => started = o,
    );

    // Auto-expanded because ipInfo + workDir are set
    expect(find.text(app_locale.l10n.benchmarkPlainHttpBadge), findsOneWidget);
    expect(find.byKey(const ValueKey('benchmark-work-dir-input')), findsOneWidget);

    // Edit workDir with leading/trailing whitespace
    final field = find.descendant(
      of: find.byKey(const ValueKey('benchmark-work-dir-input')),
      matching: find.byType(EditableText),
    );
    await tester.enterText(field, '  /srv/bench  ');
    await tester.pump();

    await tester.tap(find.text(libL10n.start));
    await tester.pump();
    expect(started?.ipInfo, isTrue);
    expect(started?.workDir, '/srv/bench');
  });

  testWidgets('didUpdateWidget resets options when initial changes', (tester) async {
    YabsOptions? started;
    await pumpConfig(
      tester,
      initial: const YabsOptions(disk: true, network: false),
      onStart: (o) => started = o,
    );
    expect(find.text(app_locale.l10n.benchmarkReducedNetwork), findsNothing);

    await pumpConfig(
      tester,
      initial: const YabsOptions(disk: false, network: true, cpu: true),
      onStart: (o) => started = o,
    );
    expect(find.text(app_locale.l10n.benchmarkReducedNetwork), findsOneWidget);
    expect(find.text(app_locale.l10n.benchmarkPublicBadge), findsOneWidget);

    await tester.tap(find.text(libL10n.start));
    await tester.pump();
    expect(started, const YabsOptions(disk: false, network: true, cpu: true));
  });

  testWidgets('busy disables Start button and shows loading indicator', (tester) async {
    var calls = 0;
    await pumpConfig(
      tester,
      busy: true,
      onStart: (_) => calls++,
    );

    expect(find.byType(SizedLoading), findsOneWidget);
    expect(find.byIcon(Icons.play_arrow), findsNothing);

    await tester.tap(find.text(libL10n.start));
    await tester.pump();
    expect(calls, 0);
  });
}
