import 'dart:async';

import 'package:server_box/data/provider/app_container.dart';
import 'package:server_box/data/provider/bmc/bmc_credential.dart';
import 'package:server_box/data/provider/bmc/targets.dart';
import 'package:server_box/data/provider/container.dart';
import 'package:server_box/data/provider/private_key.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/connections.dart';
import 'package:server_box/data/provider/server/ssh_proxy.dart';
import 'package:server_box/data/provider/server/tailscale_account.dart';
import 'package:server_box/data/provider/snippet.dart';
import 'package:server_box/data/store/store_reload.dart';

/// The providers reading stores a restore or a sync just rewrote, told to
/// read them again. One place for both, through the app's own container
/// ([AppContainer.container]) rather than a page's: the reload happens whether
/// or not the home page is mounted.
void installStoreReload() => StoreReload.reload = _reload;

void _reload(Set<ReloadedStore> rewritten) {
  final providers = AppContainer.maybeContainer;
  if (providers == null) return;
  for (final store in rewritten) {
    switch (store) {
      // Not awaited: the reload reconnects every server, which a merge has no
      // reason to wait for.
      case ReloadedStore.servers:
        providers.read(serverConnectionsProvider);
        unawaited(providers.read(serversProvider.notifier).reload());
      case ReloadedStore.snippets:
        providers.read(snippetProvider.notifier).reload();
      case ReloadedStore.keys:
        providers.read(privateKeyProvider.notifier).reload();
      case ReloadedStore.sshProxies:
        providers.read(sshProxyProvider.notifier).reload();
      case ReloadedStore.tailscaleAccounts:
        providers.read(tailscaleAccountProvider.notifier).reload();
      case ReloadedStore.bmcCredentials:
        providers.read(bmcCredentialProvider.notifier).reload();
      case ReloadedStore.bmcTargets:
        providers.read(bmcTargetsProvider.notifier).reload();
      case ReloadedStore.containers:
        providers.invalidate(containerProvider);
    }
  }
}
