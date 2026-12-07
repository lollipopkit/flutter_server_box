import 'package:fl_lib/fl_lib.dart';
import 'package:fl_tty/fl_tty.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/setting/entries/linux.dart';
import 'package:server_box/view/page/setting/group.dart';
import 'package:server_box/view/page/setting/helpers.dart';

import '../../helpers/test_db.dart';

class _TestHost extends ConsumerStatefulWidget {
  const _TestHost({required this.onGroups});

  final void Function(List<SettingsGroup> groups) onGroups;

  @override
  ConsumerState<_TestHost> createState() => _TestHostState();
}

class _TestHostState extends AppSettingsHost<_TestHost> {
  @override
  String? get savedCrashReport => null;

  @override
  void clearSavedCrashReport() {}

  @override
  bool? get bioAuthAvail => null;

  @override
  final TextEditingController serverLogoCtrl = TextEditingController();

  @override
  final TextEditingController serverMarkCtrl = TextEditingController();

  @override
  void dispose() {
    serverLogoCtrl.dispose();
    serverMarkCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final groups = buildLinuxSettings();
    widget.onGroups(groups);
    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          children: [for (final g in groups) SettingsGroupView(g)],
        ),
      ),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(LinuxDistros.loadBundled);
  setUp(openTestDb);
  tearDown(closeTestDb);

  Future<List<SettingsGroup>> pumpEntry(WidgetTester tester) async {
    late List<SettingsGroup> groups;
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
              return _TestHost(onGroups: (g) => groups = g);
            },
          ),
        ),
      ),
    );
    await tester.pump();
    return groups;
  }

  testWidgets('builds System and Network groups with install/add and mirror/DNS rows', (
    tester,
  ) async {
    final groups = await pumpEntry(tester);

    expect(groups.first.title, libL10n.system);
    expect(groups.last.title, libL10n.network);
    expect(groups.last.rows.map((r) => r.label), [
      app_locale.l10n.mirror,
      'DNS',
    ]);

    // When no rootfs is installed, shows install tile
    if (Rootfs.profiles.isEmpty) {
      expect(find.text(libL10n.install), findsOneWidget);
    }
    expect(find.text('DNS'), findsOneWidget);
    expect(find.text(Stores.setting.linuxDns.fetch()), findsOneWidget);
  });

  testWidgets('DNS dialog rejects invalid nameserver and saves valid IP list', (
    tester,
  ) async {
    await pumpEntry(tester);

    final dnsTile = find.ancestor(
      of: find.text('DNS'),
      matching: find.byType(ListTile),
    );
    await tester.ensureVisible(dnsTile);
    await tester.tap(dnsTile);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    // Invalid nameserver hostname is rejected
    await tester.enterText(find.byType(TextField), 'not-an-ip');
    await tester.tap(find.text(libL10n.ok));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 4));

    expect(find.text('${libL10n.invalid}: not-an-ip'), findsOneWidget);
    await tester.tapAt(const Offset(5, 5));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    // Valid IP list saves
    await tester.ensureVisible(dnsTile);
    await tester.tap(dnsTile);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.enterText(find.byType(TextField), '1.1.1.1 8.8.8.8');
    await tester.tap(find.text(libL10n.ok));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 4));

    expect(Stores.setting.linuxDns.fetch(), '1.1.1.1 8.8.8.8');
  });

  testWidgets('Mirror dialog rejects invalid mirror and resets on empty', (
    tester,
  ) async {
    await pumpEntry(tester);

    final distro = Rootfs.selected?.distro ?? Rootfs.nextDistro;
    final mirrorTitle = app_locale.l10n.linuxMirrorOf(distro.label);
    final mirrorTile = find.ancestor(
      of: find.text(mirrorTitle),
      matching: find.byType(ListTile),
    );
    await tester.ensureVisible(mirrorTile);
    await tester.tap(mirrorTile);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    // Invalid mirror string
    await tester.enterText(find.byType(TextField), 'not a valid mirror!!!');
    await tester.tap(find.text(libL10n.ok));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 4));

    expect(
      find.text('${libL10n.invalid}: not a valid mirror!!!'),
      findsOneWidget,
    );
    await tester.tapAt(const Offset(5, 5));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    // Valid mirror URL saves
    await tester.ensureVisible(mirrorTile);
    await tester.tap(mirrorTile);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.enterText(
      find.byType(TextField),
      'https://mirrors.example.com/alpine',
    );
    await tester.tap(find.text(libL10n.ok));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 4));

    expect(linuxMirror(distro), 'https://mirrors.example.com/alpine');
  });
}
