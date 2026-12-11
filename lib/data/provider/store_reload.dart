import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/core/tailscale/manager.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/provider/app_container.dart';
import 'package:server_box/data/provider/bmc/bmc_credential.dart';
import 'package:server_box/data/provider/bmc/targets.dart';
import 'package:server_box/data/provider/container.dart';
import 'package:server_box/data/provider/file_transfer.dart';
import 'package:server_box/data/provider/private_key.dart';
import 'package:server_box/data/provider/route/topology.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/provider/server/ssh_proxy.dart';
import 'package:server_box/data/provider/server/tailscale_account.dart';
import 'package:server_box/data/provider/server/try_limiter.dart';
import 'package:server_box/data/store/pending_ref.dart';
import 'package:server_box/data/store/store_reload.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/data/store/tailscale_account.dart';

/// The providers reading stores a restore or a sync just rewrote, told to
/// read them again. One place for both, through the app's own container
/// ([AppContainer.container]) rather than a page's: the reload happens whether
/// or not the home page is mounted.
void installStoreReload() => StoreReload.reload = _reload;

var _tailscaleReloadGen = 0;

void _reload(
  Set<ReloadedStore> rewritten, {
  List<TailscaleAccount>? tailscaleAccountsBefore,
  List<route.Credential>? credentialsBefore,
  List<Node>? nodesBefore,
  Map<String, String>? pendingNodeViasBefore,
  Map<String, String>? pendingNodeCredsBefore,
  bool serverRecordsRewritten = true,
}) {
  final providers = AppContainer.maybeContainer;

  // Reconcile userspace Tailscale nodes and on-disk state directories in one
  // serialized pass before servers reconnect, even when
  // `tailscaleAccountProvider` has never been instantiated yet.
  Future<Set<String>>? tailscaleReconcile;
  if (rewritten.contains(ReloadedStore.tailscaleAccounts)) {
    final reloadGen = ++_tailscaleReloadGen;
    if (getIt.isRegistered<TailscaleAccountStore>()) {
      // Combine the pre-write snapshot (passed by StoreInvalidation before
      // invalidating caches) with any still-cached store entries and active
      // transfer account IDs so removals are detected even when the account
      // had no live handle on the main isolate.
      final previousById = <String, TailscaleAccount>{
        for (final a in tailscaleAccountsBefore ??
            Stores.tailscaleAccount.cached ??
            const <TailscaleAccount>[])
          a.id: a,
      };
      final activeTransferIds = providers == null
          ? const <String>{}
          : providers
                .read(fileTransferProvider.notifier)
                .activeTailscaleAccountIds();

      Stores.tailscaleAccount.dropCache();
      final freshAccounts = Stores.tailscaleAccount.fetch();
      final freshIds = {for (final a in freshAccounts) a.id.trim()};

      // Synchronously cancel non-committing transfers and grant scoped routes
      // to committing transfers before yielding to the async reconcile chain,
      // closing any gap after StoreInvalidation cleared `Stores.tailscaleAccount`.
      final preCancelledWaits = <String, Future<void>>{};
      if (providers != null) {
        final transferNotifier = providers.read(fileTransferProvider.notifier);
        for (final id in <String>{...previousById.keys, ...activeTransferIds}) {
          if (!freshIds.contains(id.trim())) {
            preCancelledWaits[id] = transferNotifier
                .cancelUsingTailscaleAccount(id, account: previousById[id]);
          }
        }
      }

      tailscaleReconcile = TailscaleManager.shared
          .reconcileAccounts(
            freshAccounts,
            knownAccountIds: activeTransferIds,
            previousAccountsById: previousById,
            onAccountRemoved: providers == null
                ? null
                : (id, previous) =>
                      preCancelledWaits.remove(id) ??
                      providers
                          .read(fileTransferProvider.notifier)
                          .cancelUsingTailscaleAccount(
                            id,
                            account: previous ?? previousById[id],
                          ),
          )
          .catchError((Object e, StackTrace s) {
            Loggers.app.warning('tailscale reconcile', e, s);
            return const <String>{};
          });
      if (providers != null) {
        // Reload the Riverpod provider only after the latest reconciliation
        // installs authoritative configs, so superseded passes cannot trigger
        // a premature peer sheet refresh and disposed containers are skipped.
        unawaited(
          tailscaleReconcile.whenComplete(() {
            if (reloadGen != _tailscaleReloadGen ||
                !identical(AppContainer.maybeContainer, providers)) {
              return;
            }
            providers.read(tailscaleAccountProvider.notifier).reload();
          }),
        );
      }
    } else {
      providers?.read(tailscaleAccountProvider.notifier).reload();
    }
  }

  if (providers == null) return;
  var reloadServers = false;
  var reloadRouteTopology = false;
  var topologyDiffUnknown = false;
  final affectedTopologyServers = <String>{};
  for (final store in rewritten) {
    switch (store) {
      case ReloadedStore.servers:
        reloadServers = true;
      case ReloadedStore.credentials:
        providers.read(routeCredentialsProvider.notifier).reload();
        if (credentialsBefore == null) {
          topologyDiffUnknown = true;
        } else {
          final prevCreds = {for (final c in credentialsBefore) c.id: c};
          final nextCreds = {
            for (final c in providers.read(routeCredentialsProvider)) c.id: c,
          };
          for (final id in {...prevCreds.keys, ...nextCreds.keys}) {
            final prev = prevCreds[id]?.withOwnership(
              name: null,
              ownerServerId: null,
            );
            final next = nextCreds[id]?.withOwnership(
              name: null,
              ownerServerId: null,
            );
            if (prev != next) {
              affectedTopologyServers.addAll(Stores.credential.dependantsOf(id));
            }
          }
        }
        reloadRouteTopology = true;
      case ReloadedStore.nodes:
        providers.read(routeNodesProvider.notifier).reload();
        if (nodesBefore == null ||
            pendingNodeViasBefore == null ||
            pendingNodeCredsBefore == null) {
          topologyDiffUnknown = true;
        } else {
          final prevNodes = {for (final n in nodesBefore) n.id: n};
          final nextNodes = {
            for (final n in providers.read(routeNodesProvider)) n.id: n,
          };
          for (final id in {...prevNodes.keys, ...nextNodes.keys}) {
            final prev = prevNodes[id]?.withOwnership(
              name: null,
              ownerServerId: null,
            );
            final next = nextNodes[id]?.withOwnership(
              name: null,
              ownerServerId: null,
            );
            if (prev != next) {
              affectedTopologyServers.addAll(Stores.node.dependantsOf(id));
            }
          }
          final nextPendingVias = PendingRefs.allNodeVias(Stores.node.db);
          for (final id in {
            ...pendingNodeViasBefore.keys,
            ...nextPendingVias.keys,
          }) {
            if (pendingNodeViasBefore[id] != nextPendingVias[id]) {
              affectedTopologyServers.addAll(Stores.node.dependantsOf(id));
            }
          }
          final nextPendingCreds = PendingRefs.allNodeCreds(Stores.node.db);
          for (final id in {
            ...pendingNodeCredsBefore.keys,
            ...nextPendingCreds.keys,
          }) {
            if (pendingNodeCredsBefore[id] != nextPendingCreds[id]) {
              affectedTopologyServers.addAll(Stores.node.dependantsOf(id));
            }
          }
        }
        reloadRouteTopology = true;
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
  if (reloadServers || reloadRouteTopology) {
    Future<void> runReload() async {
      for (final sid in affectedTopologyServers) {
        TryLimiter.reset(sid);
      }
      final notifier = providers.read(serversProvider.notifier);
      final broadRefresh =
          (reloadServers && serverRecordsRewritten) || topologyDiffUnknown;
      if (reloadRouteTopology) {
        await notifier.reloadRoutes(refreshConnections: broadRefresh);
        if (!broadRefresh &&
            affectedTopologyServers.isNotEmpty &&
            identical(AppContainer.maybeContainer, providers)) {
          final serversState = providers.read(serversProvider);
          for (final sid in affectedTopologyServers) {
            if (!serversState.servers.containsKey(sid)) continue;
            if (serversState.manualDisconnectedIds.contains(sid)) continue;
            final srvNotifier = providers.read(serverProvider(sid).notifier);
            srvNotifier.closeConnection();
            unawaited(srvNotifier.refresh());
          }
        }
        return;
      }
      await notifier.reload();
    }

    if (tailscaleReconcile != null) {
      unawaited(
        tailscaleReconcile.then((changedIds) async {
          if (!identical(AppContainer.maybeContainer, providers)) return;
          await runReload();
          if (!identical(AppContainer.maybeContainer, providers)) return;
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
      unawaited(runReload());
    }
  }
}
