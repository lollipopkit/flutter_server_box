/// The benchmark log, rendered by a terminal rather than as text.
///
/// yabs animates its progress with carriage returns and `\e[0K`, so the same
/// bytes read as either three tidy lines or one run-on line full of mojibake,
/// depending entirely on what interprets them. Both failures below are silent:
/// nothing throws, the widget builds, and the output is simply wrong.
library;

import 'package:fl_lib/fl_lib.dart' show Pfs;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/data/model/terminal/theme_mode.dart';
import 'package:server_box/data/res/terminal_palettes.dart';
import 'package:server_box/data/store/setting.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/view/page/benchmark/log_view.dart';
import 'package:xterm/xterm.dart';

import '../helpers/test_db.dart';

void main() {
  // The view takes its font and colours from the terminal settings, which are
  // read through the store like everywhere else in the app.
  setUp(() async {
    await openTestDb();
    getIt.registerSingleton<SettingStore>(SettingStore('setting_test'));
  });

  tearDown(() async {
    await getIt.reset();
    await closeTestDb();
  });

  /// The terminal the view is driving.
  Terminal terminalOf(WidgetTester tester) =>
      tester.widget<TerminalView>(find.byType(TerminalView)).terminal;

  /// One rendered row, as text.
  String row(WidgetTester tester, int i) =>
      terminalOf(tester).buffer.lines[i].getText();

  Future<void> pump(WidgetTester tester, Widget child) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));
    await tester.pump();
  }

  testWidgets('keeps custom fonts and adds current UI fallbacks', (tester) async {
    Stores.setting.fontPath.put('fonts${Pfs.seperator}Chosen.ttf');
    Stores.setting.termFontSize.put(18);
    const log = BenchmarkLogView(log: '中文 output');

    Future<void> pumpFonts(List<String> fallback) async {
      await tester.pumpWidget(MaterialApp(
        theme: ThemeData(fontFamilyFallback: fallback),
        home: const Scaffold(body: log),
      ));
      await tester.pumpAndSettle();
      final style = tester.widget<TerminalView>(find.byType(TerminalView)).textStyle;
      expect(style.fontFamily, 'Chosen.ttf');
      expect(style.fontSize, 18);
      expect(style.fontFamilyFallback, [
        ...const TerminalStyle().fontFamilyFallback,
        ...fallback,
      ]);
    }

    await pumpFonts(['Test CJK']);
    await pumpFonts(['Other CJK']);

    // A UI family the terminal already carries is not added twice. The UI list
    // is appended on every theme change, so a duplicate here is one that
    // accumulates rather than one that is merely drawn once.
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(fontFamilyFallback: const ['sans-serif']),
      home: const Scaffold(body: log),
    ));
    await tester.pumpAndSettle();
    final fallback = tester
        .widget<TerminalView>(find.byType(TerminalView))
        .textStyle
        .fontFamilyFallback;
    expect(fallback.where((f) => f == 'sans-serif'), hasLength(1));
    expect(fallback, const TerminalStyle().fontFamilyFallback);
 
    // The line height setting, held to the range the settings page offers.
    Stores.setting.termLineHeight.put(1.5);
    await tester.pumpWidget(MaterialApp(home: const Scaffold(body: log)));
    await tester.pumpAndSettle();
    expect(tester.widget<TerminalView>(find.byType(TerminalView)).textStyle.height, 1.5);
    Stores.setting.termLineHeight.put(9);
    await tester.pumpWidget(MaterialApp(home: Scaffold(key: UniqueKey(), body: log)));
    await tester.pumpAndSettle();
    expect(tester.widget<TerminalView>(find.byType(TerminalView)).textStyle.height, 2.0);
  });

  testWidgets('a progress line is overwritten, not run together', (
    tester,
  ) async {
    // Exactly what the disk phase emits, and what the page used to show as
    // `Preparing… ␛[0KGenerating… ␛[0KRunning…` on one line.
    await pump(
      tester,
      const BenchmarkLogView(
        log: 'Preparing system for disk tests...\r\x1b[0K'
            'Generating fio test file...\r\x1b[0K'
            'Running fio random mixed R+W disk test with 4k block size...',
      ),
    );

    final first = row(tester, 0);
    expect(first, contains('Running fio random mixed'));
    expect(
      first,
      isNot(contains('Preparing system')),
      reason: 'the erase sequence did not erase anything',
    );
    expect(first, isNot(contains('[0K')));
  });

  testWidgets('a file\'s bare newlines do not staircase the output', (
    tester,
  ) async {
    // The log is a file, not a pty, so its lines end in `\n` alone. A terminal
    // reads that as "down one row" and not "back to column one", which walks
    // every line further right than the last.
    await pump(
      tester,
      const BenchmarkLogView(log: 'Uptime : 1 day\nProcessor : Xeon\n'),
    );

    expect(row(tester, 0), 'Uptime : 1 day');
    expect(
      row(tester, 1),
      'Processor : Xeon',
      reason: 'the second line was indented under the first',
    );
  });

  testWidgets('an update writes only what is new', (tester) async {
    // Every poll brings the whole log, not a delta. Writing all of it each time
    // would repeat the run once per poll — and replay its cursor movements
    // against lines they were not drawn for.
    await pump(tester, const BenchmarkLogView(log: 'one\n'));
    await pump(tester, const BenchmarkLogView(log: 'one\ntwo\n'));

    expect(row(tester, 0), 'one');
    expect(row(tester, 1), 'two');
    expect(row(tester, 2), isEmpty, reason: 'the log was written twice');
  });

  testWidgets('a log that is not an extension starts over', (tester) async {
    // A different run, or one whose directory was recreated. Appending would
    // interleave two transcripts.
    await pump(tester, const BenchmarkLogView(log: 'first run\n'));
    await pump(tester, const BenchmarkLogView(log: 'second run\n'));

    expect(row(tester, 0), 'second run');
    expect(row(tester, 1), isEmpty);
  });

  group('under a screen reader', () {
    Future<void> pumpRead(WidgetTester tester, String log) async {
      await tester.pumpWidget(MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(accessibleNavigation: true),
          child: Scaffold(body: BenchmarkLogView(log: log)),
        ),
      ));
      await tester.pump();
    }

    testWidgets('the log is text the terminal has interpreted', (
      tester,
    ) async {
      // A canvas is one empty box to a screen reader; the lines are what it
      // can read. The terminal still interprets them, so a progress step is
      // the last one printed and no escape code is left in the text.
      await pumpRead(
        tester,
        'Uptime : 1 day\n'
        'Preparing system for disk tests...\r\x1b[0K'
        'Running fio test...\n',
      );

      expect(find.byType(TerminalView), findsNothing);
      expect(find.byType(SelectionArea), findsOneWidget);
      final lines = tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => t.data)
          .toList();
      expect(lines, ['Uptime : 1 day', 'Running fio test...']);
    });

    testWidgets('a line longer than the terminal stays one line', (
      tester,
    ) async {
      // The terminal is never laid out here, so it keeps its default width
      // and wraps; the text joins what it wrapped.
      final long = 'x' * 200;
      await pumpRead(tester, '$long\nend\n');

      final lines = tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => t.data)
          .toList();
      expect(lines, [long, 'end']);
    });

    testWidgets('an update shows what is new', (tester) async {
      await pumpRead(tester, 'one\n');
      await pumpRead(tester, 'one\ntwo\n');

      expect(find.text('one'), findsOneWidget);
      expect(find.text('two'), findsOneWidget);
    });
  });

  testWidgets('an empty log is not an error', (tester) async {
    await pump(tester, const BenchmarkLogView(log: ''));
    expect(tester.takeException(), isNull);
    expect(find.byType(TerminalView), findsOneWidget);
  });

  testWidgets(
    'reacts live to palette/theme/background settings without app rebuild',
    (tester) async {
      const darkSurface = Color(0xFF1A1C20);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: Colors.blue,
              brightness: Brightness.dark,
            ).copyWith(surface: darkSurface),
            scaffoldBackgroundColor: Colors.transparent,
          ),
          home: const Scaffold(body: BenchmarkLogView(log: 'hello\n')),
        ),
      );
      await tester.pump();

      Color bgOf() => tester
          .widget<ColoredBox>(
            find
                .ancestor(
                  of: find.byType(TerminalView),
                  matching: find.byType(ColoredBox),
                )
                .first,
          )
          .color;

      expect(bgOf(), TerminalPalettes.serverBox.dark.background);

      // Change palette without pumping a new MaterialApp.
      Stores.setting.termPaletteDarkId.put(TerminalPalettes.catppuccinId);
      await tester.pump();
      expect(bgOf(), TerminalPalettes.catppuccin.dark.background);

      // Pin to light mode + solarized light.
      Stores.setting.termTheme.put(TerminalThemeMode.light);
      Stores.setting.termPaletteLightId.put(TerminalPalettes.solarizedId);
      await tester.pump();
      expect(bgOf(), TerminalPalettes.solarized.light.background);

      // Follow app background when scaffoldBackgroundColor is transparent:
      // must fall back to opaque colorScheme.surface.
      Stores.setting.termTheme.put(TerminalThemeMode.followApp);
      Stores.setting.termFollowAppBg.put(true);
      await tester.pump();
      expect(bgOf(), darkSurface);
    },
  );
}
