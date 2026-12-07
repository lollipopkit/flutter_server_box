import 'package:fl_lib/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/view/page/remote_desktop/pane_slide.dart';

void main() {
  testWidgets('renders child and overrides pageTransitionsTheme with paneSlide', (
    tester,
  ) async {
    late ThemeData outerTheme;
    late ThemeData innerTheme;

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.light().copyWith(
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
        ),
        home: Builder(
          builder: (outerContext) {
            outerTheme = Theme.of(outerContext);
            return RemoteDesktopPaneSlide(
              child: Builder(
                builder: (innerContext) {
                  innerTheme = Theme.of(innerContext);
                  return const Text('remote-pane-body');
                },
              ),
            );
          },
        ),
      ),
    );

    expect(find.text('remote-pane-body'), findsOneWidget);
    final expected = AppPageTransitions.paneSlide(
      outerTheme.pageTransitionsTheme,
    );
    expect(innerTheme.pageTransitionsTheme, expected);
    expect(innerTheme.colorScheme, outerTheme.colorScheme);
    expect(innerTheme.brightness, Brightness.light);
  });

  testWidgets('preserves dark theme properties', (tester) async {
    late ThemeData innerTheme;

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: RemoteDesktopPaneSlide(
          child: Builder(
            builder: (context) {
              innerTheme = Theme.of(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );

    expect(innerTheme.brightness, Brightness.dark);
    expect(
      innerTheme.pageTransitionsTheme,
      AppPageTransitions.paneSlide(ThemeData.dark().pageTransitionsTheme),
    );
  });
}
