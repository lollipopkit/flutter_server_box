import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/server/ssh_proxy.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/ssh_proxy.dart';
import 'package:server_box/view/page/ssh/proxy/edit.dart';

/// Lists reusable SSH proxies (SOCKS5 / HTTP CONNECT).
class SshProxiesListPage extends ConsumerWidget {
  const SshProxiesListPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final proxies = ref.watch(sshProxyProvider).proxies;
    // Rebuild usage counts when servers change proxy assignments.
    ref.watch(serversProvider);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: proxies.isEmpty
            ? Center(child: Text(libL10n.empty))
            : PageColumns(
                bottomInset: MediaQuery.paddingOf(context).bottom + 72,
                children: [
                  for (final proxy in proxies) _buildItem(context, ref, proxy),
                ],
              ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => SshProxyEditPage.route.go(context),
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildItem(BuildContext context, WidgetRef ref, SshProxy proxy) {
    final shared = ref.read(sshProxyProvider.notifier).serversUsing(proxy.id);
    return ListTile(
      title: Text(proxy.name),
      subtitle: Text(
        shared > 0
            ? '${proxy.label} - ${l10n.bmcAccountShared(shared)}'
            : proxy.label,
        style: UIs.textGrey,
      ),
      trailing: const Icon(Icons.edit),
      onTap: () => SshProxyEditPage.route.go(
        context,
        args: SshProxyEditPageArgs(proxy: proxy),
      ),
    ).cardx;
  }
}
