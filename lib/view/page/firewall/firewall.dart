import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/route.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/data/admin/firewall.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/firewall/firewalld.dart';
import 'package:server_box/data/model/server/firewall/ufw.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/system.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/view/page/firewall/common.dart';
import 'package:server_box/view/page/firewall/firewalld.dart';
import 'package:server_box/view/page/firewall/ufw.dart';
import 'package:server_box/view/widget/pullable_issue.dart';

const _unset = Object();

final class _FirewallProbeState {
  const _FirewallProbeState({
    this.probe,
    this.kind,
    this.unsupported = false,
    this.failure,
  });

  final FirewallProbeResult? probe;
  final FirewallKind? kind;
  final bool unsupported;
  final String? failure;

  _FirewallProbeState copyWith({
    Object? probe = _unset,
    Object? kind = _unset,
    bool? unsupported,
    Object? failure = _unset,
  }) => _FirewallProbeState(
    probe: identical(probe, _unset) ? this.probe : probe as FirewallProbeResult?,
    kind: identical(kind, _unset) ? this.kind : kind as FirewallKind?,
    unsupported: unsupported ?? this.unsupported,
    failure: identical(failure, _unset) ? this.failure : failure as String?,
  );
}

final class _FirewallProbeNotifier extends Notifier<_FirewallProbeState> {
  _FirewallProbeNotifier(this._serverId);

  final String _serverId;

  @override
  _FirewallProbeState build() {
    Future.microtask(runProbe);
    return const _FirewallProbeState();
  }

  void selectKind(FirewallKind kind) => state = state.copyWith(kind: kind);

  Future<void> runProbe() async {
    if (!ref.mounted) return;
    if (ref.read(serverProvider(_serverId)).status.system != SystemType.linux) {
      state = state.copyWith(unsupported: true);
      return;
    }
    state = state.copyWith(unsupported: false, failure: null, probe: null);
    try {
      final exec = await ref
          .read(serverProvider(_serverId).notifier)
          .ensureExec();
      if (!ref.mounted) return;
      final probe = await FirewallProbe.run(exec);
      if (!ref.mounted) return;
      state = state.copyWith(probe: probe, kind: probe.preferred);
    } catch (e, s) {
      Loggers.app.warning('Probe firewall on $_serverId', e, s);
      if (!ref.mounted) return;
      state = state.copyWith(failure: '$e');
    }
  }
}

final _firewallProbeProvider = NotifierProvider.autoDispose
    .family<_FirewallProbeNotifier, _FirewallProbeState, String>(
      _FirewallProbeNotifier.new,
    );

/// A server's firewall: ufw or firewalld, whichever it has.
///
/// This page only finds out which, and how this app reaches the server; the
/// firewall's own page takes it from there. Both check every change against
/// that before making it.
final class FirewallPage extends ConsumerWidget {
  const FirewallPage({super.key, required this.args});

  final SpiRequiredArgs args;

  static const route = AppRouteArg<void, SpiRequiredArgs>(
    page: FirewallPage.new,
    path: '/firewall',
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = _firewallProbeProvider(args.spi.id);
    final state = ref.watch(provider);
    final notifier = ref.read(provider.notifier);

    final probe = state.probe;
    final kind = state.kind;
    if (probe != null && kind != null) {
      final host = FirewallHost(
        spi: args.spi,
        probe: probe,
        accesses: _accessesFor(args.spi, probe),
        onSwitch: notifier.selectKind,
      );
      return switch (kind) {
        FirewallKind.ufw => UfwView(key: const ValueKey('ufw'), host: host),
        FirewallKind.firewalld => FirewalldView(
          key: const ValueKey('firewalld'),
          host: host,
        ),
      };
    }

    final Widget body;
    if (state.unsupported) {
      body = PullableIssueView(
        title: libL10n.unsupported,
        explain: l10n.firewallLinuxOnly,
        icon: Icons.not_interested,
        onRetry: notifier.runProbe,
      );
    } else if (state.failure case final failure?) {
      body = PullableIssueView(
        title: libL10n.fail,
        detail: failure,
        icon: Icons.error_outline,
        onRetry: notifier.runProbe,
      );
    } else if (probe != null) {
      body = PullableIssueView(
        title: libL10n.unsupported,
        explain: l10n.firewallNoneInstalled,
        icon: Icons.shield_outlined,
        onRetry: notifier.runProbe,
      );
    } else {
      body = ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: const [SizedBox(height: 280, child: UIs.centerLoading)],
      );
    }
    return Scaffold(
      appBar: CustomAppBar(
        title: TwoLineText(up: l10n.firewall, down: args.spi.name),
      ),
      body: RefreshIndicator(onRefresh: notifier.runProbe, child: body),
    );
  }
}

/// The ways this app reaches [spi], each a port a firewall change could shut.
///
/// SSH's as the server saw the probe arrive, where it arrived over SSH: the
/// port behind any NAT, the address it came from and the interface it came
/// in on. The agent's from its
/// address; what is in front of it — a reverse proxy, a NAT — is not known.
/// None for this device.
List<FirewallAccess> _accessesFor(Spi spi, FirewallProbeResult probe) {
  final destinations = SpiRouteQuery.enabledDestinationsOf(spi);
  if (destinations.isNotEmpty) {
    final out = <FirewallAccess>[];
    var emittedProbeSsh = false;
    final sshPorts = <int>{};
    final monitorPorts = <int>{};
    for (final node in destinations) {
      switch (node) {
        case SshNode():
          if (probe.ssh != null) {
            if (!emittedProbeSsh) {
              emittedProbeSsh = true;
              out.add(probe.ssh!);
            }
          } else if (sshPorts.add(node.port)) {
            out.add(FirewallAccess(via: FirewallAccessVia.ssh, port: node.port));
          }
        case MonitorNode():
          if (node.url.hasAuthority && monitorPorts.add(node.url.port)) {
            out.add(
              FirewallAccess(via: FirewallAccessVia.monitor, port: node.url.port),
            );
          }
        case LocalNode() ||
            ProxyNode() ||
            TailscaleNode() ||
            TailcatNode() ||
            CommandNode():
          break;
      }
    }
    return out;
  }
  // Fallback for unmigrated in-memory Spi fixtures without routes.
  // TODO(#2107): remove fallback in PR 7.
  return [
    if (spi.sshOn case final ssh?)
      probe.ssh ?? FirewallAccess(via: FirewallAccessVia.ssh, port: ssh.port),
    if (spi.monitorOn case final monitor?)
      for (final port in {
        for (final addr in monitor.addrs)
          if (Uri.tryParse(addr.trim()) case final uri? when uri.hasAuthority)
            uri.port,
      })
        FirewallAccess(via: FirewallAccessVia.monitor, port: port),
  ];
}
