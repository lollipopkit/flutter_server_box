import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/view/page/server/text_scale.dart';

import '../../helpers/test_db.dart';

class _NonLinearScaler extends TextScaler {
  const _NonLinearScaler();

  @override
  double scale(double fontSize) => fontSize < 14 ? fontSize * 1.5 : fontSize;

  @override
  // ignore: deprecated_member_use
  double get textScaleFactor => 1.25;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(openTestDb);
  tearDown(closeTestDb);

  testWidgets('multiplies ambient TextScaler by textFactor and reacts to updates', (
    tester,
  ) async {
    Stores.setting.textFactor.put(1.2);
    late TextScaler innerScaler;
    late TextScaler fromOf;

    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(0.8)),
          child: Builder(
            builder: (outerCtx) {
              fromOf = ServerTextScale.of(outerCtx);
              return ServerTextScale(
                child: Builder(
                  builder: (innerCtx) {
                    innerScaler = MediaQuery.textScalerOf(innerCtx);
                    return const Text('scaled');
                  },
                ),
              );
            },
          ),
        ),
      ),
    );

    expect(innerScaler.scale(10), closeTo(9.6, 1e-6));
    expect(fromOf, equals(innerScaler));
    expect(fromOf.hashCode, equals(innerScaler.hashCode));
    // ignore: deprecated_member_use
    expect(innerScaler.textScaleFactor, closeTo(0.96, 1e-6));

    Stores.setting.textFactor.put(1.5);
    await tester.pump();

    expect(innerScaler.scale(10), closeTo(12.0, 1e-6));
  });

  testWidgets('preserves non-linear system scaler behavior', (tester) async {
    Stores.setting.textFactor.put(2.0);
    late TextScaler innerScaler;

    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: _NonLinearScaler()),
          child: ServerTextScale(
            child: Builder(
              builder: (ctx) {
                innerScaler = MediaQuery.textScalerOf(ctx);
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      ),
    );

    // 10 < 14 -> system scales to 15 -> * 2.0 = 30
    expect(innerScaler.scale(10), closeTo(30.0, 1e-6));
    // 20 >= 14 -> system scales to 20 -> * 2.0 = 40
    expect(innerScaler.scale(20), closeTo(40.0, 1e-6));
  });
}
