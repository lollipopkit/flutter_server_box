import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/core/tailscale/manager.dart';
import 'package:server_box/data/provider/app_container.dart';
import 'package:server_box/data/provider/bmc/bmc_credential.dart';
import 'package:server_box/data/provider/bmc/targets.dart';
import 'package:server_box/data/provider/container.dart';
import 'package:server_box/data/provider/file_transfer.dart';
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
  Future<Set<String>>? tailscaleReconcile;
  if (rewritten.contains(ReloadedStore.tailscaleAccounts)) {
    providers?.read(tailscaleAccountProvider.notifier).reload();
    if (getIt.isRegistered<TailscaleAccountStore>()) {
      Stores.tailscaleAccount.dropCache();
      tailscaleReconcile = TailscaleManager.shared
          .reconcileAccounts(Stores.tailscaleAccount.fetch())
          .catchError((Object e, StackTrace s) {
            Loggers.app.warning('tailscale reconcile', e, s);
            return const <String>{};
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
        tailscaleReconcile.then((changedIds) async {
          final liveIds = getIt.isRegistered<TailscaleAccountStore>()
              ? Stores.tailscaleAccount.fetch().map((a) => a.id).toSet()
              : const <String>{};
          for (final id in changedIds) {
            if (!liveIds.contains(id)) {
              providers
                  .read(fileTransferProvider.notifier)
                  .cancelUsingTailscaleAccount(id);
            }
          }
          await providers.read(serversProvider.notifier).reload();
          // Servers whose stored fields did not change are skipped by
          // `ServersNotifier.reload()`, so explicitly reset TryLimiter and
          // refresh servers bound to any changed Tailscale account.
          final tsNotifier = providers.read(tailscaleAccountProvider.notifier);
          for (final id in changedIds) {
            tsNotifier.refreshAffectedServers(id);
          }
        }),
      );
    } else {
      // Not awaited: the reload reconnects every server, which a merge has no
      // reason to wait for.
      unawaited(providers.read(serversProvider.notifier).reload());
    }
  }
}
