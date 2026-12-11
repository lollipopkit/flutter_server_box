import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:icons_plus/icons_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/route.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/store/credential.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/view/page/monitor/settings/page.dart';
import 'package:server_box/view/page/server/edit/edit.dart';
import 'package:server_box/view/page/server/share_status/page.dart';
import 'package:server_box/view/page/server/widget/server_share.dart';

/// What a server's own page offers in its bar: share, share its status, the
/// agent's settings, edit.
///
/// One list for both places that page is: pushed on its own, where it draws
/// its bar, and grown in place in the server tab, where the tab's bar is the
/// one on screen. Each draws the buttons in its own bar's style.
final class ServerPageAction {
  const ServerPageAction._(this.icon, this.label, this.onTap);

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  /// [onDeleted] runs when the edit page deleted the server, for a caller that
  /// has to close something itself.
  static List<ServerPageAction> of(
    BuildContext context,
    Spi spi, {
    VoidCallback? onDeleted,
  }) {
    final hasMonitor = SpiRouteQuery.hasEnabledKind(spi, NodeKind.monitor);
    return [
      ServerPageAction._(
        Icons.share,
        libL10n.share,
        () => ServerShareUi.send(context, spi),
      ),
      ServerPageAction._(
        Icons.image_outlined,
        context.l10n.shareStatus,
        () => ServerStatusSharePage.route.go(context, SpiRequiredArgs(spi)),
      ),
      // Beside Edit: the two are the same kind of thing at different ends of
      // the wire — Edit is this app's record of the server, this is the
      // agent's own configuration — and Edit stays the rightmost.
      if (hasMonitor)
        ServerPageAction._(
          MingCute.settings_2_line,
          context.l10n.monitorSettings,
          () => MonitorSettingsPage.route.go(
            context,
            MonitorSettingsArgs(
              spi: spi,
              subtitle: spi.name,
              onOwnPasswordChanged: (pwd, credId) => _saveMonitorPassword(
                ProviderScope.containerOf(context, listen: false),
                spi.id,
                pwd,
                credentialId: credId,
              ),
            ),
          ),
        ),
      ServerPageAction._(Icons.edit, libL10n.edit, () async {
        final delete = await ServerEditPage.route.go(
          context,
          args: ServerEditArgs(spi),
        );
        if (delete == true && context.mounted) onDeleted?.call();
      }),
    ];
  }
}

/// Keeps [pwd] as the password this app logs in to [id]'s agent with — the
/// account's own, just changed on the agent.
Future<void> _saveMonitorPassword(
  ProviderContainer container,
  String id,
  String pwd, {
  String? credentialId,
}) async {
  if (credentialId != null && getIt.isRegistered<CredentialStore>()) {
    final cred = Stores.credential.fetchOne(credentialId);
    if (cred is route.MonitorCredential) {
      Stores.credential.put(cred.copyWith(pwd: () => pwd));
      await container
          .read(serversProvider.notifier)
          .reloadRoutes();
      return;
    }
  }
  final current = container.read(serversProvider).servers[id];
  final monitor = current?.monitor;
  if (current == null || monitor == null) return;
  await container
      .read(serversProvider.notifier)
      .updateServer(current, current.copyWith(monitorHttp: monitor.withPwd(pwd)));
}
