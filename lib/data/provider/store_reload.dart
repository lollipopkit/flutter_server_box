import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/core/tailscale/manager.dart';
import 'package:server_box/data/provider/app_container.dart';
import 'package:server_box/data/provider/bmc/bmc_credential.dart';
import 'package:server_box/data/provider/bmc/targets.dart';
import 'package:server_box/data/provider/container.dart';
import 'package:server_box/data/provider/private_key.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/ssh_proxy.dart';
import 'package:server_box/data/provider/server/tailscale_account.dart';
import 'package:server_box/data/store/store_reload.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/data/store/tailscale_account.dart';

/// The providers reading stores a restore or a sync just rewrote, told to
/// read them again. One place for both, through the app's own container
/// ([AppContainer.container]) rather than a page's: the reload happens whether
/// or not the home page is mounted.
void installStoreReload() => StoreReload.reload = _reload;

void _reload(Set<ReloadedStore> rewritten) {
  final providers = AppContainer.maybeContainer;

  // Reconcile userspace Tailscale nodes and on-disk state directories in one
  // serialized pass before servers reconnect, even when
  // `tailscaleAccountProvider` has never been instantiated yet.
  Future<void>? tailscaleReconcile;
  if (rewritten.contains(ReloadedStore.tailscaleAccounts)) {
    providers?.read(tailscaleAccountProvider.notifier).reload();
    if (getIt.isRegistered<TailscaleAccountStore>()) {
      Stores.tailscaleAccount.dropCache();
      tailscaleReconcile = TailscaleManager.shared
          .reconcileAccounts(Stores.tailscaleAccount.fetch())
          .catchError((Object e, StackTrace s) {
            Loggers.app.warning('tailscale reconcile', e, s);
          });
    }
  }

  if (providers == null) return;
  var reloadServers = false;
  for (final store in rewritten) {
    switch (store) {
      case ReloadedStore.servers:
        reloadServers = true;
      case ReloadedStore.keys:
        providers.read(privateKeyProvider.notifier).reload();
      case ReloadedStore.sshProxies:
        providers.read(sshProxyProvider.notifier).reload();
      case ReloadedStore.tailscaleAccounts:
        break;
      case ReloadedStore.bmcCredentials:
        providers.read(bmcCredentialProvider.notifier).reload();
      case ReloadedStore.bmcTargets:
        providers.read(bmcTargetsProvider.notifier).reload();
      case ReloadedStore.containers:
        providers.invalidate(containerProvider);
    }
  }
  if (reloadServers) {
    if (tailscaleReconcile != null) {
      unawaited(
        tailscaleReconcile.whenComplete(
          () => providers.read(serversProvider.notifier).reload(),
        ),
      );
    } else {
      // Not awaited: the reload reconnects every server, which a merge has no
      // reason to wait for.
      unawaited(providers.read(serversProvider.notifier).reload());
    }
  }
}
