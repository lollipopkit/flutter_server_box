import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/tailscale/engine.dart';
import 'package:server_box/core/tailscale/manager.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/tailscale_account.dart';
import 'package:server_box/view/page/tailscale/edit.dart';

/// Lists reusable userspace Tailscale / Headscale accounts under Credentials.
class TailscaleAccountsListPage extends ConsumerWidget {
  const TailscaleAccountsListPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accounts = ref.watch(tailscaleAccountProvider).accounts;
    // Rebuild usage counts when servers change Tailscale assignments.
    ref.watch(serversProvider);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: accounts.isEmpty
            ? Center(child: Text(libL10n.empty))
            : StreamBuilder<(String, TailscaleNodeState)>(
                stream: TailscaleManager.shared.stateChanges,
                builder: (context, _) => PageColumns(
                  bottomInset: MediaQuery.paddingOf(context).bottom + 72,
                  children: [
                    for (final account in accounts)
                      _buildItem(context, ref, account),
                  ],
                ),
              ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => TailscaleAccountEditPage.route.go(context),
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildItem(
    BuildContext context,
    WidgetRef ref,
    TailscaleAccount account,
  ) {
    final shared = ref
        .read(tailscaleAccountProvider.notifier)
        .serversUsing(account.id);
    final runtime = TailscaleManager.shared.stateOf(account.id);
    final statusText = switch (runtime.state) {
      TailscaleBackendState.running =>
        runtime.primaryIp ?? l10n.tailscaleStateConnected,
      TailscaleBackendState.needsLogin => l10n.tailscaleStateNeedsLogin,
      TailscaleBackendState.needsMachineAuth => l10n.tailscaleStateNeedsApproval,
      TailscaleBackendState.starting => l10n.tailscaleStateConnecting,
      _ => null,
    };
    final parts = <String>[
      account.label,
      ?statusText,
      if (shared > 0) l10n.bmcAccountShared(shared),
    ];
    return ListTile(
      leading: Icon(
        Icons.hub_outlined,
        color: runtime.isRunning
            ? Theme.of(context).colorScheme.primary
            : null,
      ),
      title: Text(account.name),
      subtitle: Text(parts.join(' · '), style: UIs.textGrey),
      trailing: const Icon(Icons.edit),
      onTap: () => TailscaleAccountEditPage.route.go(
        context,
        args: TailscaleAccountEditPageArgs(account: account),
      ),
    ).cardx;
  }
}
