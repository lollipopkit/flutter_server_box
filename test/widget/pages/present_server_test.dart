import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/view/page/ssh/present_server.dart';

import '../../helpers/route_fixture.dart';
import '../../helpers/test_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(openTestDb);
  tearDown(closeTestDb);

  testWidgets('returns null when server id is absent without throwing', (
    tester,
  ) async {
    ServerState? result;
    var called = false;

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Consumer(
            builder: (context, ref, _) {
              called = true;
              result = ref.readPresentServer('missing-server-id');
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );

    expect(called, isTrue);
    expect(result, isNull);
  });

  testWidgets('returns ServerState when server exists and null after removal', (
    tester,
  ) async {
    final fx = sshServerFixture(
      id: 'srv-present-1',
      name: 'Alpha',
      host: '10.0.0.1',
      autoConnect: false,
    );
    final spi = fx.spi;
    late WidgetRef capturedRef;

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Consumer(
            builder: (context, ref, _) {
              capturedRef = ref;
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );

    expect(capturedRef.readPresentServer(spi.id), isNull);

    await capturedRef
        .read(serversProvider.notifier)
        .save(
          null,
          spi,
          ownedCredentials: fx.credentials,
          ownedNodes: fx.nodes,
        );
    await tester.pump();

    final found = capturedRef.readPresentServer(spi.id);
    expect(found, isNotNull);
    expect(found!.spi.id, spi.id);
    expect(found.spi.name, 'Alpha');

    await capturedRef.read(serversProvider.notifier).delServer(spi.id);
    await tester.pump();

    expect(capturedRef.readPresentServer(spi.id), isNull);
  });
}
