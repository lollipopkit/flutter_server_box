import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/widget/status/status_detail_shell.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Widget wrap(Widget home) => ProviderScope(
    child: MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: app_locale.appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) {
          app_locale.l10n = AppLocalizations.of(context)!;
          context.setLibL10n();
          return home;
        },
      ),
    ),
  );

  testWidgets('renders Scaffold with CustomAppBar actions when bare is false', (
    tester,
  ) async {
    var refreshed = 0;
    var edited = 0;

    await tester.pumpWidget(
      wrap(
        StatusDetailShell(
          entityKey: 'bmc-1',
          bare: false,
          existsInStore: true,
          builder: (_, _) => (
            title: 'BMC Node',
            subtitle: '10.0.0.2',
            onRefresh: () => refreshed++,
            onEdit: () => edited++,
            body: const Text('Detail body'),
          ),
        ),
      ),
    );

    expect(find.byType(CustomAppBar), findsOneWidget);
    expect(find.text('BMC Node'), findsOneWidget);
    expect(find.text('10.0.0.2'), findsOneWidget);
    expect(find.text('Detail body'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.refresh));
    await tester.tap(find.byIcon(Icons.edit_outlined));
    expect(refreshed, 1);
    expect(edited, 1);
  });

  testWidgets('renders only body when bare is true and placeholder after removal', (
    tester,
  ) async {
    var buildCalls = 0;
    final exists = ValueNotifier<bool>(true);
    addTearDown(exists.dispose);

    await tester.pumpWidget(
      wrap(
        ValueListenableBuilder<bool>(
          valueListenable: exists,
          builder: (_, present, _) => StatusDetailShell(
            entityKey: 'up-1',
            bare: true,
            existsInStore: present,
            builder: (_, _) {
              buildCalls++;
              return (
                title: 'API',
                subtitle: 'https://api.example.com',
                onRefresh: null,
                onEdit: () {},
                body: const Text('Bare body'),
              );
            },
          ),
        ),
      ),
    );

    expect(find.byType(CustomAppBar), findsNothing);
    expect(find.text('Bare body'), findsOneWidget);
    expect(buildCalls, 1);

    exists.value = false;
    await tester.pump();

    expect(find.text('Bare body'), findsNothing);
    expect(buildCalls, 1);
  });

  testWidgets('pops pushed route when entity disappears from store', (
    tester,
  ) async {
    final exists = ValueNotifier<bool>(true);
    addTearDown(exists.dispose);

    await tester.pumpWidget(
      wrap(
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ValueListenableBuilder<bool>(
                      valueListenable: exists,
                      builder: (_, present, _) => StatusDetailShell(
                        entityKey: 'bmc-2',
                        bare: false,
                        existsInStore: present,
                        builder: (_, _) => (
                          title: 'Host 2',
                          subtitle: '10.0.0.3',
                          onRefresh: null,
                          onEdit: () {},
                          body: const Text('Pushed detail'),
                        ),
                      ),
                    ),
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Pushed detail'), findsOneWidget);

    exists.value = false;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Pushed detail'), findsNothing);
    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('changing entityKey resets removal tracking', (tester) async {
    final state = ValueNotifier<(String, bool)>(('a', true));
    addTearDown(state.dispose);

    await tester.pumpWidget(
      wrap(
        ValueListenableBuilder<(String, bool)>(
          valueListenable: state,
          builder: (_, pair, _) => StatusDetailShell(
            entityKey: pair.$1,
            bare: true,
            existsInStore: pair.$2,
            builder: (_, _) => (
              title: pair.$1,
              subtitle: '',
              onRefresh: null,
              onEdit: () {},
              body: Text('entity:${pair.$1}'),
            ),
          ),
        ),
      ),
    );

    expect(find.text('entity:a'), findsOneWidget);

    // Switch to a new key that has never been seen in store yet: should build.
    state.value = ('b', false);
    await tester.pump();
    expect(find.text('entity:b'), findsOneWidget);
  });
}
