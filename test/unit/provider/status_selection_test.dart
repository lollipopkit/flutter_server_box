import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/bmc/bmc_target.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/model/status/card_item.dart';
import 'package:server_box/data/model/uptimer/uptimer.dart';
import 'package:server_box/data/provider/bmc/selection.dart';
import 'package:server_box/data/provider/server/selection.dart';
import 'package:server_box/data/provider/status/selection.dart';
import 'package:server_box/data/provider/uptimer/selection.dart';

void main() {
  final serverItem = ServerCardItem(
    Spi(
      id: 'srv-1',
      name: 'Web 1',
      ssh: const SshCredential(ip: '10.0.0.1'),
    ),
  );
  const bmcItem = BmcCardItem(
    BmcTarget(id: 'bmc-1', name: 'BMC 1', addr: 'https://10.0.0.2'),
  );
  const uptimerItem = UptimerCardItem(
    UptimerMonitorCard(
      id: 42,
      name: 'Ping 1',
      type: UptimerMonitorType.http,
      displayUrl: 'https://example.com',
      status: UptimerMonitorStatus.up,
    ),
  );

  testWidgets('watchCardKey and selectItem keep server, bmc, and uptimer mutually exclusive', (
    tester,
  ) async {
    String? watchedKey;
    late WidgetRef capturedRef;

    await tester.pumpWidget(
      ProviderScope(
        child: Consumer(
          builder: (context, ref, _) {
            capturedRef = ref;
            watchedKey = StatusSelection.watchCardKey(ref);
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    expect(watchedKey, isNull);

    StatusSelection.selectItem(capturedRef, serverItem);
    await tester.pump();
    expect(watchedKey, ServerCardItem.keyOf('srv-1'));
    expect(capturedRef.read(serverSelectionProvider), 'srv-1');
    expect(capturedRef.read(bmcSelectionProvider), isNull);
    expect(capturedRef.read(uptimerSelectionProvider), isNull);

    StatusSelection.selectItem(capturedRef, bmcItem);
    await tester.pump();
    expect(watchedKey, BmcCardItem.keyOf('bmc-1'));
    expect(capturedRef.read(serverSelectionProvider), isNull);
    expect(capturedRef.read(bmcSelectionProvider), 'bmc-1');
    expect(capturedRef.read(uptimerSelectionProvider), isNull);

    StatusSelection.selectItem(capturedRef, uptimerItem);
    await tester.pump();
    expect(watchedKey, UptimerCardItem.keyOf(42));
    expect(capturedRef.read(serverSelectionProvider), isNull);
    expect(capturedRef.read(bmcSelectionProvider), isNull);
    expect(capturedRef.read(uptimerSelectionProvider), 42);

    StatusSelection.selectItem(capturedRef, null);
    await tester.pump();
    expect(watchedKey, isNull);
    expect(capturedRef.read(serverSelectionProvider), isNull);
    expect(capturedRef.read(bmcSelectionProvider), isNull);
    expect(capturedRef.read(uptimerSelectionProvider), isNull);
  });
}
