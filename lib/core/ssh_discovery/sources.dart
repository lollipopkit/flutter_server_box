import 'package:server_box/core/ssh_discovery/cloudflare.dart';
import 'package:server_box/core/ssh_discovery/lan.dart';
import 'package:server_box/core/ssh_discovery/ssh_config.dart';
import 'package:server_box/core/ssh_discovery/ssh_discovery.dart';
import 'package:server_box/core/ssh_discovery/tailscale.dart';
import 'package:server_box/core/tailscale/manager.dart';
import 'package:server_box/data/store/stores.dart';

/// The [SshDiscovery] sources this build and device can run, in the order
/// shown.
Future<List<SshDiscovery>> availableSshDiscoveries() async {
  final (ssh, tailscale) = await (
    SshConfigDiscovery.isAvailable(),
    TailscaleDiscovery.find(),
  ).wait;
  final userspaceTailscale = TailscaleManager.shared.isAvailable
      ? [
          for (final account in Stores.tailscaleAccount.fetch())
            UserspaceTailscaleDiscovery(account),
        ]
      : const <SshDiscovery>[];
  return [
    if (ssh) const SshConfigDiscovery(),
    if (LanSshDiscovery.isSupported) const LanSshDiscovery(),
    ?tailscale,
    ...userspaceTailscale,
    if (CloudflareDiscovery.isSupported) const CloudflareDiscovery(),
  ];
}
