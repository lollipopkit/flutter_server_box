import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/virt/virt.dart';
import 'package:server_box/data/model/virt/virt_resources.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/virt/storage_sheets.dart';

import '../../helpers/test_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(openTestDb);
  tearDown(closeTestDb);

  Future<BuildContext> pumpHost(WidgetTester tester) async {
    late BuildContext ctx;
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
              ctx = context;
              return const Scaffold(body: SizedBox.shrink());
            },
          ),
        ),
      ),
    );
    await tester.pump();
    return ctx;
  }

  testWidgets('showVirtVolumeDeleteSheet returns true on confirm and false on cancel', (
    tester,
  ) async {
    final ctx = await pumpHost(tester);
    const pool = VirtStoragePool(id: 'default', name: 'default', type: 'dir');
    const vol = VirtVolume(id: 'v1', name: 'disk.qcow2');

    final okFuture = showVirtVolumeDeleteSheet(ctx, pool, vol);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(
      find.text(app_locale.l10n.virtVolDeleteAsk('disk.qcow2', 'default')),
      findsOneWidget,
    );
    await tester.tap(find.text(libL10n.ok));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(await okFuture, isTrue);

    final cancelFuture = showVirtVolumeDeleteSheet(ctx, pool, vol);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.tap(find.text(libL10n.cancel));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(await cancelFuture, isFalse);
  });

  testWidgets('showVirtPoolStopSheet adapts wording for libvirt vs PVE', (
    tester,
  ) async {
    final ctx = await pumpHost(tester);
    const pool = VirtStoragePool(id: 'pve/local', name: 'local', type: 'dir', node: 'pve');

    // PVE shows cluster-wide warning
    final pveFuture = showVirtPoolStopSheet(ctx, pool, pve: true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text(app_locale.l10n.virtStorageDisableAsk('local')), findsOneWidget);
    expect(find.text(app_locale.l10n.virtStorageClusterWide), findsOneWidget);
    await tester.tap(find.text(libL10n.ok));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(await pveFuture, isTrue);

    // libvirt omits cluster-wide warning
    final libvirtFuture = showVirtPoolStopSheet(ctx, pool, pve: false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text(app_locale.l10n.virtPoolStopAsk('local')), findsOneWidget);
    expect(find.text(app_locale.l10n.virtStorageClusterWide), findsNothing);
    await tester.tap(find.text(libL10n.cancel));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(await libvirtFuture, isFalse);
  });

  testWidgets('showVirtPoolDeleteSheet toggles deleteStorage when empty dir pool and hides when non-empty', (
    tester,
  ) async {
    final ctx = await pumpHost(tester);
    const dirPool = VirtStoragePool(
      id: 'images',
      name: 'images',
      type: 'dir',
      path: '/var/lib/libvirt/images',
    );

    // Empty dir pool with poolDeleteStorage: checkbox is shown and toggleable
    final emptyFuture = showVirtPoolDeleteSheet(
      ctx,
      dirPool,
      const [],
      const VirtCapabilities(poolDeleteStorage: true),
      pve: false,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byKey(const ValueKey('pool:delete:storage')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('pool:delete:storage')));
    await tester.pump();
    await tester.tap(find.text(libL10n.ok));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(await emptyFuture, (confirmed: true, deleteStorage: true));

    // Non-empty pool: hides deleteStorage checkbox and shows volume count warning
    final nonEmptyFuture = showVirtPoolDeleteSheet(
      ctx,
      dirPool,
      const [VirtVolume(id: 'v1', name: 'a.qcow2')],
      const VirtCapabilities(poolDeleteStorage: true),
      pve: true,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byKey(const ValueKey('pool:delete:storage')), findsNothing);
    expect(find.text(app_locale.l10n.virtPoolDeleteKeepsVolumes(1)), findsOneWidget);
    expect(find.text(app_locale.l10n.virtStorageClusterWide), findsOneWidget);
    await tester.tap(find.text(libL10n.cancel));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(await nonEmptyFuture, (confirmed: false, deleteStorage: false));
  });

  testWidgets('showVirtPoolPickSheet returns tapped pool id', (tester) async {
    final ctx = await pumpHost(tester);
    const pools = [
      VirtStoragePool(id: 'pve/local', name: 'local', type: 'dir', node: 'pve'),
      VirtStoragePool(id: 'pve/fast', name: 'fast', type: 'zfspool', node: 'pve'),
    ];

    final pickFuture = showVirtPoolPickSheet(ctx, pools, 'pve/local');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.tap(find.text('fast'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(await pickFuture, 'pve/fast');
  });
}
