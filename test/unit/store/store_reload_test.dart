import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/bmc/bmc_credential.dart';
import 'package:server_box/data/model/bmc/bmc_target.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/private_key_info.dart';
import 'package:server_box/data/provider/app_container.dart';
import 'package:server_box/data/provider/bmc/bmc_credential.dart';
import 'package:server_box/data/provider/bmc/targets.dart';
import 'package:server_box/data/provider/private_key.dart';
import 'package:server_box/data/provider/route/topology.dart';
import 'package:server_box/data/provider/store_reload.dart';
import 'package:server_box/data/store/store_invalidation.dart';
import 'package:server_box/data/store/store_reload.dart';
import 'package:server_box/data/store/stores.dart';

import '../../helpers/test_db.dart';

void main() {
  late ProviderContainer container;
  late void Function() unbind;

  setUp(() async {
    await openTestDb();
    AppContainer.reset();
    StoreReload.reload = null;
    container = ProviderContainer();
    unbind = AppContainer.bind(container);
    installStoreReload();
  });

  tearDown(() async {
    unbind();
    StoreReload.reload = null;
    container.dispose();
    await closeTestDb();
  });

  test('installStoreReload wires StoreReload.reload and ignores calls when container is unbound', () {
    expect(StoreReload.reload, isNotNull);
    unbind();
    // Should be a safe no-op when AppContainer.maybeContainer is null.
    expect(() => StoreReload.after({ReloadedStore.keys}), returnsNormally);
  });

  test('reloads keys, nodes, credentials, bmcCredentials, and bmcTargets providers from stores', () {
    // Prime providers so they hold initial empty state.
    expect(container.read(privateKeyProvider).keys, isEmpty);
    expect(container.read(routeNodesProvider), isEmpty);
    expect(container.read(routeCredentialsProvider), isEmpty);
    expect(container.read(bmcCredentialProvider).creds, isEmpty);
    expect(container.read(bmcTargetsProvider).targets, isEmpty);

    // Write directly to stores as a restore/sync would.
    Stores.key.put(
      const PrivateKeyInfo(id: 'k1', name: 'Key 1', key: '-----BEGIN KEY-----'),
    );
    Stores.credential.put(
      const route.ProxyCredential(id: 'pc1', name: 'Proxy Auth', user: 'u'),
    );
    Stores.node.put(
      const ProxyNode(
        id: 'p1',
        name: 'Bastion',
        type: ProxyType.socks5,
        host: '127.0.0.1',
        port: 1080,
        credentialId: 'pc1',
      ),
    );
    Stores.bmcCredential.put(
      const BmcCredential(id: 'c1', name: 'Admin', user: 'root'),
    );
    Stores.bmcTarget.put(
      const BmcTarget(id: 't1', name: 'Rack 1', addr: 'https://10.0.0.9', credId: 'c1'),
    );

    StoreReload.after({
      ReloadedStore.keys,
      ReloadedStore.nodes,
      ReloadedStore.credentials,
      ReloadedStore.bmcCredentials,
      ReloadedStore.bmcTargets,
      ReloadedStore.containers,
    });

    expect(container.read(privateKeyProvider).keys.map((e) => e.id), ['k1']);
    expect(container.read(routeNodesProvider).map((e) => e.id), ['p1']);
    expect(container.read(routeCredentialsProvider).map((e) => e.id), ['pc1']);
    expect(container.read(bmcCredentialProvider).creds.map((e) => e.id), ['c1']);
    expect(container.read(bmcTargetsProvider).targets.keys, ['t1']);
  });

  test('StoreInvalidation.after(keys: true) also invalidates credentials for key-deletion cascades', () {
    // Seed a key and an SSH credential referencing it.
    Stores.key.put(
      const PrivateKeyInfo(id: 'k-del', name: 'Del Key', key: '-----BEGIN KEY-----'),
    );
    Stores.credential.put(
      const route.SshCredential(
        id: 'sc-1',
        name: 'SSH Key Cred',
        user: 'root',
        keyIds: ['k-del'],
      ),
    );
    expect(container.read(routeCredentialsProvider).single.id, 'sc-1');

    // Simulate a sync-applied private_key delete that cascades credential_key
    // without touching the credential table directly.
    Stores.key.db.execute("DELETE FROM private_key WHERE id = 'k-del';");
    StoreInvalidation.after(keys: true, fromSync: true);

    final refreshed = container
        .read(routeCredentialsProvider)
        .single as route.SshCredential;
    expect(refreshed.keyIds, isEmpty);
  });
}
