import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/extension/context/inset.dart';

void main() {
  group('BottomInsetX.padBottom', () {
    Future<EdgeInsets> measurePadBottom(
      WidgetTester tester, {
      required EdgeInsets mediaPadding,
      required EdgeInsets base,
    }) async {
      late EdgeInsets result;
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(padding: mediaPadding),
          child: Builder(
            builder: (context) {
              result = context.padBottom(base);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      return result;
    }

    testWidgets('adds bottom MediaQuery padding to base.bottom', (tester) async {
      final result = await measurePadBottom(
        tester,
        mediaPadding: const EdgeInsets.only(bottom: 34),
        base: const EdgeInsets.fromLTRB(12, 8, 16, 20),
      );

      expect(result, const EdgeInsets.fromLTRB(12, 8, 16, 54));
    });

    testWidgets('returns base unchanged when MediaQuery bottom padding is zero', (
      tester,
    ) async {
      const base = EdgeInsets.fromLTRB(10, 14, 18, 22);
      final result = await measurePadBottom(
        tester,
        mediaPadding: EdgeInsets.zero,
        base: base,
      );

      expect(result, base);
    });

    testWidgets('ignores top, left, and right MediaQuery padding', (
      tester,
    ) async {
      final result = await measurePadBottom(
        tester,
        mediaPadding: const EdgeInsets.fromLTRB(16, 44, 16, 24),
        base: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      );

      expect(result, const EdgeInsets.fromLTRB(8, 4, 8, 28));
    });

    testWidgets('works when base is EdgeInsets.zero', (tester) async {
      final result = await measurePadBottom(
        tester,
        mediaPadding: const EdgeInsets.only(bottom: 16),
        base: EdgeInsets.zero,
      );

      expect(result, const EdgeInsets.only(bottom: 16));
    });
  });
}
