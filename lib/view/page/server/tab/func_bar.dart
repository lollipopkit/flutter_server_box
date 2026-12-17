import 'dart:io' show InternetAddress, InternetAddressType;

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/plugin/plugin_metrics.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/service/self_addr.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/capabilities.dart';
import 'package:server_box/data/provider/plugin/plugins.dart';
import 'package:server_box/data/provider/server/metric.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/store/node.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/view/page/server/detail/view.dart';
import 'package:server_box/view/page/server/widget/server_func_btns.dart';

final _kAlwaysVisible = ValueNotifier<bool>(true);

/// The row of things that can be done to the open machine.
///
/// The tab's rather than the page's, so that stepping to another machine
/// leaves it where it is. The page slides — that is what says which way
/// through the list the step went — and a row of the same buttons sliding
/// with it is the one part of that movement that says nothing at all. What
/// does differ between two machines changes in place, a slot at a time; see
/// [ServerFuncBtns].
class ServerOpenFuncBar extends ConsumerWidget {
  const ServerOpenFuncBar({
    super.key,
    required this.id,
    required this.open,
    required this.visible,
    this.topStrip = false,
  });

  /// The machine that is open.
  final String id;

  /// How far the open card has grown into the page: 0 is the grid, 1 the
  /// detail. The row rises and sinks with it.
  final Animation<double> open;

  /// Whether the row is wanted, which is the page under it not being read
  /// past.
  final ValueListenable<bool> visible;

  /// Draws the pinned top quick-action pill strip with trailing masked IP.
  final bool topStrip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // What the row draws, not the whole state: the status poll replaces that
    // every few seconds.
    final (:spi, :access, :hasContent, :targetOs, :displayIp) = ref.watch(
      serverProvider(id).select((s) {
        final content = serverDetailHasContent(s);
        return (
          spi: s.spi,
          access: s.agentAccess,
          hasContent: content,
          targetOs: knownServerOs(
            s.status,
            isLocal: SpiRouteQuery.isLocalServer(s.spi),
          ),
          displayIp: topStrip ? _pickDisplayIp(s) : null,
        );
      }),
    );
    final (entries: btns, any: any) = serverDetailFuncBtnsOf(
      spi,
      access,
      hasContent: hasContent,
    );
    final hasShellAccess = ServerCapabilities.ofSpi(
      spi,
      granted: access,
    ).shell;
    final hasUiPlugins = ref.watch(
      pluginsProvider.select(
        (s) =>
            s.asData?.value.runnableUi
                .forServer(targetOs: targetOs, hasShellAccess: hasShellAccess)
                .isNotEmpty ??
            false,
      ),
    );
    // A machine with nothing to show yet keeps the row, greyed: the
    // entries have not gone away, there is simply no connection to do any
    // of them through, and the positions are worth keeping. A machine that
    // is reachable and can serve none of them has no row — what belongs in
    // its place is the page's own explanation.
    final show = hasUiPlugins || (hasContent ? any : btns.isNotEmpty);
    if (!show) return const SizedBox.shrink();
    // Rises/drops with the card rather than arriving on its own once the
    // movement is over. With less motion asked for it fades where it is.
    final rise = context.reduceMotion
        ? 0.0
        : (topStrip ? -kTopFuncStripHeight * 0.35 : kFuncBarHeight * 0.5);
    return AnimatedBuilder(
      animation: open,
      child: RepaintBoundary(
        child: HideOnScroll.driven(
          visible: topStrip ? _kAlwaysVisible : visible,
          enterDelay: Duration.zero,
          enterDuration: Duration.zero,
          child: ServerFuncBar(
            spi: spi,
            btns: btns,
            topStrip: topStrip,
            targetOs: targetOs,
            hasShellAccess: hasShellAccess,
            trailing: displayIp == null
                ? null
                : _TopPublicIpPill(key: ValueKey(id), id: id, ip: displayIp),
          ),
        ),
      ),
      builder: (_, child) {
        final t = open.value;
        // Keep identical layer structure from t < 1 to t == 1 so `ServerFuncBar`
        // keeps its element identity across the whole open/close transition.
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, (1 - t) * rise),
            child: child,
          ),
        );
      },
    );
  }

  static String? _pickDisplayIp(ServerState si) {
    if (SelfAddr.pick(si.status.ips)?.address case final pub?) return pub;
    for (final raw in si.status.ips) {
      final candidate = raw.split('/').first.split('%').first.trim();
      final parsed = InternetAddress.tryParse(candidate);
      if (parsed == null || parsed.isLoopback || parsed.isLinkLocal || parsed.isMulticast) {
        continue;
      }
      if (parsed.type == InternetAddressType.IPv4) {
        final b = parsed.rawAddress;
        // Skip unspecified (0.0.0.0), netmasks (255.x.x.x), and broadcast (.255).
        if ((b[0] == 0 && b[1] == 0 && b[2] == 0 && b[3] == 0) ||
            b[0] == 255 ||
            b[3] == 255) {
          continue;
        }
      } else if (parsed.rawAddress.every((b) => b == 0)) {
        continue;
      }
      return parsed.address;
    }
    if (si.spi.routes.isNotEmpty && getIt.isRegistered<NodeStore>()) {
      final sshNode = SpiRouteQuery.primarySshNodeOf(si.spi);
      if (sshNode != null) {
        final via = sshNode.via == null ? null : Stores.node.fetchOne(sshNode.via!);
        if (via is! TailcatNode) {
          final host = sshNode.host.trim();
          if (host.isNotEmpty) return host;
        }
      }
      final monHost = SpiRouteQuery.enabledMonitorNodesOf(si.spi)
          .firstOrNull
          ?.url
          .host
          .trim();
      return monHost != null && monHost.isNotEmpty ? monHost : null;
    }
    return null;
  }
}

final _topIpShownProvider = NotifierProvider.autoDispose
    .family<_TopIpShownNotifier, bool, String>(_TopIpShownNotifier.new);

final class _TopIpShownNotifier extends Notifier<bool> {
  _TopIpShownNotifier(this.id);

  final String id;

  @override
  bool build() => false;

  void toggle() => state = !state;
}

class _TopPublicIpPill extends ConsumerWidget {
  const _TopPublicIpPill({super.key, required this.id, required this.ip});

  final String id;
  final String ip;

  static String _maskIp(String ip) =>
      ip.replaceAll(RegExp(r'[0-9a-zA-Z]'), '•');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shown = ref.watch(_topIpShownProvider(id));
    final scheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(8);
    final label = shown ? ip : _maskIp(ip);
    return Material(
      color: scheme.onSurface.withValues(alpha: context.isDark ? 0.05 : 0.045),
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(
          color: scheme.outlineVariant.withValues(alpha: 0.3),
          width: 0.8,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        borderRadius: radius,
        onTap: () => ref.read(_topIpShownProvider(id).notifier).toggle(),
        onLongPress: () {
          Pfs.copy(ip);
          Toast.success(libL10n.success);
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                shown
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                size: 13.5,
                color: scheme.outline,
              ),
              const SizedBox(width: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 165),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: UIs.text11Grey.copyWith(
                    fontWeight: FontWeight.w500,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
