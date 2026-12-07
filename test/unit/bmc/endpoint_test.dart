import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/bmc/bmc_credential.dart';
import 'package:server_box/data/model/bmc/bmc_target.dart';
import 'package:server_box/data/provider/bmc/bmc_credential.dart';
import 'package:server_box/data/provider/bmc/endpoint.dart';
import 'package:server_box/data/provider/bmc/targets.dart';
import 'package:server_box/src/rust/api/bmc.dart';

import '../../helpers/test_db.dart';

void main() {
  late ProviderContainer container;

  setUp(() async {
    await openTestDb();
    container = ProviderContainer();
  });

  tearDown(() async {
    container.dispose();
    await closeTestDb();
  });

  Provider<BmcEndpointResolution> resolutionFor(String targetId) =>
      Provider((ref) => watchBmcEndpoint(ref, targetId));

  group('watchBmcEndpoint', () {
    test('returns BmcEndpointMissing when target id does not exist', () {
      final res = container.read(resolutionFor('missing-id'));
      expect(res, isA<BmcEndpointMissing>());
    });

    test('returns BmcEndpointFailed(invalidUrl) for invalid target addr', () {
      container.read(bmcTargetsProvider.notifier).add(
        const BmcTarget(
          id: 't1',
          name: 'Bad URL',
          addr: 'not a url',
          credId: 'c1',
        ),
      );

      final res = container.read(resolutionFor('t1'));
      expect(res, isA<BmcEndpointFailed>());
      expect((res as BmcEndpointFailed).failure, RedfishFailure.invalidUrl);
    });

    test('returns BmcEndpointFailed(noCredential) when credId is unset', () {
      container.read(bmcTargetsProvider.notifier).add(
        const BmcTarget(
          id: 't2',
          name: 'No Cred',
          addr: 'https://10.0.0.10',
        ),
      );

      final res = container.read(resolutionFor('t2'));
      expect(res, isA<BmcEndpointFailed>());
      expect((res as BmcEndpointFailed).failure, RedfishFailure.noCredential);
    });

    test('returns BmcEndpointFailed(noCredential) when referenced credential is missing or incomplete', () {
      container.read(bmcTargetsProvider.notifier).add(
        const BmcTarget(
          id: 't3',
          name: 'Missing Cred',
          addr: 'https://10.0.0.11',
          credId: 'c-missing',
        ),
      );

      expect(
        container.read(resolutionFor('t3')),
        isA<BmcEndpointFailed>().having(
          (f) => f.failure,
          'failure',
          RedfishFailure.noCredential,
        ),
      );

      container.read(bmcCredentialProvider.notifier).add(
        const BmcCredential(id: 'c-missing', name: 'Blank User', user: '   '),
      );
      final storedT3 = container.read(bmcTargetsProvider).targets['t3']!;
      container.read(bmcTargetsProvider.notifier).update(
        storedT3,
        storedT3.copyWith(credId: 'c-missing'),
      );
      expect(
        container.read(bmcTargetsProvider).targets['t3']?.credId,
        'c-missing',
      );

      expect(
        container.read(resolutionFor('t3')),
        isA<BmcEndpointFailed>().having(
          (f) => f.failure,
          'failure',
          RedfishFailure.noCredential,
        ),
      );
    });

    test('returns BmcEndpointReady when target and credential are complete', () {
      container.read(bmcCredentialProvider.notifier).add(
        const BmcCredential(
          id: 'c1',
          name: 'Rack Admin',
          user: 'admin',
          pwd: 'secret',
        ),
      );
      container.read(bmcTargetsProvider.notifier).add(
        const BmcTarget(
          id: 't4',
          name: 'Node 4',
          addr: 'https://10.0.0.12',
          credId: 'c1',
          certSha256: 'deadbeef',
        ),
      );

      final res = container.read(resolutionFor('t4'));
      expect(res, isA<BmcEndpointReady>());
      final ready = res as BmcEndpointReady;
      expect(ready.addr, 'https://10.0.0.12');
      expect(ready.user, 'admin');
      expect(ready.password, 'secret');
      expect(ready.certSha256, 'deadbeef');
    });

    test('does not rebuild when non-connection fields (name, tags, serverId) change', () async {
      container.read(bmcCredentialProvider.notifier).add(
        const BmcCredential(id: 'c1', name: 'Admin', user: 'root', pwd: 'pw'),
      );
      const original = BmcTarget(
        id: 't5',
        name: 'Before',
        addr: 'https://10.0.0.15',
        credId: 'c1',
      );
      container.read(bmcTargetsProvider.notifier).add(original);

      var builds = 0;
      final provider = Provider<BmcEndpointResolution>((ref) {
        builds++;
        return watchBmcEndpoint(ref, 't5');
      });
      final sub = container.listen(provider, (_, _) {});
      addTearDown(sub.close);
      expect(builds, 1);

      // Rename + tag + link should NOT invalidate the endpoint resolution.
      final renamed = original.copyWith(
        name: 'After',
        tags: ['rack-a'],
        serverId: 'srv-1',
      );
      container.read(bmcTargetsProvider.notifier).update(original, renamed);
      await container.pump();
      expect(builds, 1);

      // Changing certSha256 SHOULD rebuild.
      container.read(bmcTargetsProvider.notifier).update(
        renamed,
        renamed.copyWith(certSha256: 'abcd1234'),
      );
      await container.pump();
      expect((container.read(provider) as BmcEndpointReady).certSha256, 'abcd1234');
      expect(builds, 2);
    });
  });
}
