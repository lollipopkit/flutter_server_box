import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/res/build_data.dart';
import 'package:server_box/data/res/github_id.dart';
import 'package:server_box/data/res/url.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/generated/l10n/l10n_en.dart';
import 'package:server_box/view/page/setting/about.dart';
import 'package:server_box/view/widget/group_title.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpAbout(
    WidgetTester tester, {
    Size size = const Size(1120, 900),
    Brightness brightness = Brightness.dark,
    double textScale = 1.0,
    bool disableAnimations = false,
    bool tickerEnabled = true,
    Locale locale = const Locale('en'),
    void Function(String url)? onLaunchUrl,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          locale: locale,
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFF880E4F),
              brightness: brightness,
            ),
            useMaterial3: true,
          ),
          localizationsDelegates: const [...app_locale.appLocalizationsDelegates],
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScale),
              disableAnimations: disableAnimations,
            ),
            child: ResponsivePoints.builder(context, child),
          ),
          home: TickerMode(
            enabled: tickerEnabled,
            child: Scaffold(
              body: Builder(
                builder: (context) {
                  app_locale.l10n = AppLocalizations.of(context)!;
                  context.setLibL10n();
                  return AppAboutPage(onLaunchUrl: onLaunchUrl);
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  ScrollableState rotatorScrollable(WidgetTester tester, String key) {
    final scrollableFinder = find.descendant(
      of: find.byKey(ValueKey(key)),
      matching: find.byType(Scrollable),
    );
    return tester.state<ScrollableState>(scrollableFinder);
  }

  testWidgets(
    'renders layout cleanly across narrow, boundary, desktop, long-locale, and large text scale',
    (tester) async {
      final l = AppLocalizationsEn();
      for (final (size, brightness, textScale, locale) in [
        (const Size(320, 844), Brightness.dark, 2.0, const Locale('en')),
        (const Size(390, 844), Brightness.dark, 1.0, const Locale('en')),
        (const Size(640, 900), Brightness.light, 1.0, const Locale('en')),
        (const Size(780, 900), Brightness.dark, 1.6, const Locale('en')),
        (const Size(1025, 900), Brightness.dark, 1.4, const Locale('uk')),
        (const Size(1120, 900), Brightness.dark, 1.0, const Locale('en')),
      ]) {
        await pumpAbout(
          tester,
          size: size,
          brightness: brightness,
          textScale: textScale,
          locale: locale,
        );
        expect(find.text(BuildData.name), findsOneWidget);
        expect(find.text('v${BuildData.build}'), findsOneWidget);
        expect(find.text(app_locale.l10n.sponsor), findsOneWidget);
        expect(find.text(libL10n.feedback), findsOneWidget);
        expect(find.text(libL10n.license), findsOneWidget);
        expect(find.text('X'), findsOneWidget);
        expect(find.text('Discord'), findsOneWidget);
        expect(find.text('Telegram'), findsOneWidget);

        final xRect = tester.getRect(find.text('X'));
        final discordRect = tester.getRect(find.text('Discord'));
        final telegramRect = tester.getRect(find.text('Telegram'));
        if ((size.width - 34) / textScale < 300) {
          // Stacked vertically on extreme narrow/large-text viewports.
          expect(discordRect.top, greaterThan(xRect.bottom));
          expect(telegramRect.top, greaterThan(discordRect.bottom));
        } else {
          expect(discordRect.left, greaterThan(xRect.right));
          expect(telegramRect.left, greaterThan(discordRect.right));
        }

        if (size.width == 390 && textScale == 1.0) {
          // Compact fl_lib Btn.row actions stay well below chunky M3 height.
          final sponsorBtn = find.ancestor(
            of: find.text(app_locale.l10n.sponsor),
            matching: find.byType(Btn),
          );
          expect(tester.getSize(sponsorBtn).height, lessThanOrEqualTo(36));
        }

        // Other apps show descriptions only, without raw host links.
        expect(find.text('MosaicIt'), findsOneWidget);
        expect(find.text(app_locale.l10n.aboutMosaicItDesc), findsOneWidget);
        expect(find.text('LLMBox'), findsOneWidget);
        expect(find.text(app_locale.l10n.aboutLlmBoxDesc), findsOneWidget);
        expect(find.text('MFuse'), findsOneWidget);
        expect(find.text(app_locale.l10n.aboutMFuseDesc), findsOneWidget);
        expect(find.textContaining('mosaic.lollipopkit.com'), findsNothing);
        expect(
          find.textContaining('github.com/lollipopkit/llmbox'),
          findsNothing,
        );
        expect(find.textContaining('mfuse.lollipopkit.com'), findsNothing);
        expect(find.textContaining('flutter_server_box'), findsNothing);
        expect(find.textContaining('lollipopkit/ServerBox'), findsNothing);

        // Exactly 3 groups: Other apps, Acknowledgements, Map data.
        expect(find.byType(GroupTitle), findsNWidgets(3));
        expect(
          find.text(app_locale.l10n.aboutOtherApps.toUpperCase()),
          findsOneWidget,
        );
        expect(
          find.text(app_locale.l10n.aboutAcknowledgements.toUpperCase()),
          findsOneWidget,
        );
        expect(
          find.text(app_locale.l10n.aboutMapData.toUpperCase()),
          findsOneWidget,
        );
        expect(find.text(app_locale.l10n.aboutContributors), findsOneWidget);
        expect(find.text(app_locale.l10n.aboutParticipants), findsOneWidget);
        expect(tester.takeException(), isNull);
      }

      // On wide desktop (last iteration: 1120x900 en), Feedback and License
      // sit to the right of Sponsor on the same row.
      final sponsorRect = tester.getRect(find.text(l.sponsor));
      final feedbackRect = tester.getRect(find.text(libL10n.feedback));
      final licenseRect = tester.getRect(find.text(libL10n.license));
      expect(feedbackRect.left, greaterThan(sponsorRect.right));
      expect(licenseRect.left, greaterThan(feedbackRect.right));
      expect((feedbackRect.center.dy - sponsorRect.center.dy).abs(), lessThan(4));
      expect((licenseRect.center.dy - sponsorRect.center.dy).abs(), lessThan(4));

      // Both acknowledgement boxes keep a bounded height.
      final contribBox = tester.getSize(
        find.byKey(const ValueKey('about_contributors_rotator')),
      );
      final partBox = tester.getSize(
        find.byKey(const ValueKey('about_participants_rotator')),
      );
      expect(contribBox.height, lessThan(200));
      expect(partBox.height, lessThan(200));
    },
  );

  testWidgets('tapping version pill copies app name and build to clipboard', (
    tester,
  ) async {
    String? copiedText;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copiedText = (call.arguments as Map)['text'] as String?;
      }
      return null;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });

    await pumpAbout(tester);
    await tester.tap(find.text('v${BuildData.build}'));
    await tester.pump();
    expect(copiedText, '${BuildData.name} v${BuildData.build}');
  });

  testWidgets('community bar buttons open X, Discord, and Telegram URLs', (
    tester,
  ) async {
    final launched = <String>[];
    await pumpAbout(
      tester,
      size: const Size(390, 844),
      onLaunchUrl: launched.add,
    );

    for (final label in const ['X', 'Discord', 'Telegram']) {
      final btn = find.ancestor(
        of: find.text(label),
        matching: find.byType(Btn),
      );
      expect(btn, findsOneWidget);
      await tester.tap(btn);
      await tester.pump();
    }

    expect(launched, [Urls.myX, Urls.discord, Urls.telegram]);
  });

  testWidgets('renders cleanly under RTL locale', (tester) async {
    await pumpAbout(
      tester,
      size: const Size(390, 844),
      locale: const Locale('fa'),
    );
    expect(tester.takeException(), isNull);
    final xRect = tester.getRect(find.text('X'));
    final discordRect = tester.getRect(find.text('Discord'));
    final telegramRect = tester.getRect(find.text('Telegram'));
    expect(xRect.left, greaterThan(discordRect.right));
    expect(discordRect.left, greaterThan(telegramRect.right));
  });

  testWidgets(
    'acknowledgement sections auto-rotate, wrap, pause on hover/drag/ticker/reduceMotion, and dispose safely',
    (tester) async {
      await pumpAbout(tester, size: const Size(1120, 900));

      final contribScroll = rotatorScrollable(
        tester,
        'about_contributors_rotator',
      );
      final partScroll = rotatorScrollable(
        tester,
        'about_participants_rotator',
      );
      expect(contribScroll.position.pixels, 0);
      expect(partScroll.position.pixels, 0);
      expect(find.text('@${GithubIds.contributors.first}'), findsOneWidget);
      expect(find.text('@${GithubIds.participants.first}'), findsOneWidget);

      // Contributors starts rotating after 3s; participants after 4.8s.
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(milliseconds: 700));
      expect(contribScroll.position.pixels, greaterThan(0));
      expect(partScroll.position.pixels, 0);

      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(milliseconds: 700));
      expect(partScroll.position.pixels, greaterThan(0));

      // Hovering pauses further rotation of contributors.
      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);
      await gesture.moveTo(
        tester.getCenter(find.byKey(const ValueKey('about_contributors_rotator'))),
      );
      await tester.pump();
      final pausedOffset = contribScroll.position.pixels;
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(milliseconds: 700));
      expect(contribScroll.position.pixels, pausedOffset);

      // Leaving hover resumes auto-rotation and eventually wraps back to 0.
      await gesture.moveTo(Offset.zero);
      await tester.pump(const Duration(milliseconds: 1300));
      await tester.pump(const Duration(milliseconds: 700));
      expect(contribScroll.position.pixels, isNot(pausedOffset));

      // Jump contributors to the end and verify next tick wraps back to 0.
      contribScroll.position.jumpTo(contribScroll.position.maxScrollExtent);
      await tester.pump();
      await tester.pump(const Duration(seconds: 4));
      await tester.pump(const Duration(milliseconds: 600));
      expect(contribScroll.position.pixels, 0);

      // Manual drag pauses auto-rotation while held, then resumes after release.
      final dragStart = tester.getCenter(
        find.byKey(const ValueKey('about_participants_rotator')),
      );
      final drag = await tester.startGesture(dragStart);
      await drag.moveBy(const Offset(0, -40));
      await tester.pump();
      final draggedOffset = partScroll.position.pixels;
      await tester.pump(const Duration(seconds: 5));
      expect(partScroll.position.pixels, draggedOffset);
      await drag.up();
      await tester.pump();

      // Dynamic TickerMode(enabled: false) pauses rotation in-place.
      await pumpAbout(tester, size: const Size(1120, 900), tickerEnabled: false);
      final frozenOffset = contribScroll.position.pixels;
      await tester.pump(const Duration(seconds: 6));
      expect(contribScroll.position.pixels, frozenOffset);

      // Dynamic disableAnimations=true pauses rotation in-place.
      await pumpAbout(
        tester,
        size: const Size(1120, 900),
        disableAnimations: true,
      );
      final reducedOffset = contribScroll.position.pixels;
      await tester.pump(const Duration(seconds: 6));
      expect(contribScroll.position.pixels, reducedOffset);

      // Fresh mount with disableAnimations=true stays at 0.
      await tester.pumpWidget(const SizedBox.shrink());
      await pumpAbout(
        tester,
        size: const Size(1120, 900),
        disableAnimations: true,
      );
      final staticContrib = rotatorScrollable(
        tester,
        'about_contributors_rotator',
      );
      final staticPart = rotatorScrollable(
        tester,
        'about_participants_rotator',
      );
      await tester.pump(const Duration(seconds: 6));
      await tester.pump(const Duration(milliseconds: 700));
      expect(staticContrib.position.pixels, 0);
      expect(staticPart.position.pixels, 0);

      // Mid-animation dispose leaves no pending timers or exceptions.
      await tester.pumpWidget(const SizedBox.shrink());
      await pumpAbout(tester, size: const Size(1120, 900));
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 5));
      expect(tester.takeException(), isNull);
    },
  );
}
