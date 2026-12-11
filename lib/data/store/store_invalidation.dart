import 'package:server_box/core/ssh/identities.dart';
import 'package:server_box/core/ssh/key_passphrase.dart';
import 'package:server_box/core/ssh/key_unlock.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/store/connection_stats.dart';
import 'package:server_box/data/store/store_reload.dart';
import 'package:server_box/data/store/stores.dart';

/// Post-commit store cache invalidation, SSH key cache clearing, and provider
/// reload shared by backup restore and incoming log sync.
abstract final class StoreInvalidation {
  static void after({
    bool servers = false,
    bool credentials = false,
    bool nodes = false,
    bool keys = false,
    bool proxies = false,
    bool tailscale = false,
    bool creds = false,
    bool bmcTargets = false,
    bool snippets = false,
    bool forwards = false,
    bool remoteDesktops = false,
    bool containers = false,
    Iterable<String>? keysBefore,
    List<TailscaleAccount>? tailscaleAccountsBefore,
    List<route.Credential>? credentialsBefore,
    List<Node>? nodesBefore,
    Map<String, String>? pendingNodeViasBefore,
    Map<String, String>? pendingNodeCredsBefore,
    bool fromSync = false,
  }) {
    if (keys) {
      Stores.key.invalidate(fromSync: fromSync);
      PrivateKeyUnlock.forgetAll();
      forgetParsedIdentities();
      if (keysBefore != null) {
        KeyPassphrases.forgetGone(
          keysBefore,
          Stores.key.fetch().map((e) => e.key),
        );
      }
    }
    if (credentials) Stores.credential.invalidate(fromSync: fromSync);
    if (nodes) Stores.node.invalidate(fromSync: fromSync);
    if (proxies || nodes || credentials) {
      Stores.sshProxy.invalidate(fromSync: fromSync);
    }
    if (tailscale) Stores.tailscaleAccount.invalidate(fromSync: fromSync);
    if (creds) Stores.bmcCredential.invalidate(fromSync: fromSync);
    if (servers) {
      Stores.server.invalidate(fromSync: fromSync);
      if (!credentials) Stores.credential.invalidate(fromSync: fromSync);
      if (!nodes) Stores.node.invalidate(fromSync: fromSync);
      // A server delete cascades or unlinks these rows even when their own
      // pass had no separate write.
      Stores.portForward.invalidate(fromSync: fromSync);
      Stores.remoteDesktop.invalidate(fromSync: fromSync);
      Stores.snippet.invalidate(fromSync: fromSync);
      Stores.pve.invalidate();
      Stores.bmcTarget.invalidate(fromSync: fromSync);
      ConnectionStatsStore.invalidateCache();
    } else if (keys || proxies || tailscale || credentials || nodes) {
      Stores.server.invalidate(fromSync: fromSync);
    }
    if ((bmcTargets || creds) && !servers) {
      Stores.bmcTarget.invalidate(fromSync: fromSync);
    }
    if (snippets && !servers) Stores.snippet.invalidate(fromSync: fromSync);
    if (forwards && !servers) Stores.portForward.invalidate(fromSync: fromSync);
    if (remoteDesktops && !servers) {
      Stores.remoteDesktop.invalidate(fromSync: fromSync);
    }

    StoreReload.after(
      {
        if (servers || keys || proxies || tailscale || credentials || nodes)
          ReloadedStore.servers,
        if (credentials || servers) ReloadedStore.credentials,
        if (nodes || servers || tailscale) ReloadedStore.nodes,
        if (keys) ReloadedStore.keys,
        if (proxies || nodes || credentials) ReloadedStore.sshProxies,
        if (tailscale) ReloadedStore.tailscaleAccounts,
        if (creds) ReloadedStore.bmcCredentials,
        if (bmcTargets || servers || creds) ReloadedStore.bmcTargets,
        if (containers) ReloadedStore.containers,
      },
      tailscaleAccountsBefore: tailscaleAccountsBefore,
      credentialsBefore: credentialsBefore,
      nodesBefore: nodesBefore,
      pendingNodeViasBefore: pendingNodeViasBefore,
      pendingNodeCredsBefore: pendingNodeCredsBefore,
      serverRecordsRewritten: servers || keys || tailscale,
    );
  }
}
