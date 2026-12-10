import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/connections.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/provider/server/try_limiter.dart';
import 'package:server_box/data/store/node.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/view/widget/cert_sheet.dart';

/// Shows the certificate the agent presented and pins it if the user accepts.
Future<void> trustMonitorCert(
  BuildContext context,
  WidgetRef ref,
  ServerState srv,
  MonitorHttpErr err,
) async {
  final cert = err.cert;
  if (cert == null) return;
  final hasNodeStore = getIt.isRegistered<NodeStore>();
  final exactNode = err.nodeId != null && hasNodeStore
      ? switch (Stores.node.fetchOne(err.nodeId!)) {
          final MonitorNode node => node,
          _ => null,
        }
      : null;
  final routeNodes =
      err.nodeId == null && srv.spi.routes.isNotEmpty && hasNodeStore
      ? SpiRouteQuery.enabledMonitorNodesOf(srv.spi)
      : const <MonitorNode>[];
  // TODO(#2107): remove legacy `monitorHttp` fallback in PR 7.
  final legacyMonitor =
      exactNode == null && routeNodes.isEmpty && srv.spi.routes.isEmpty
      ? srv.spi.monitorHttp
      : null;
  if (exactNode == null && routeNodes.isEmpty && legacyMonitor == null) return;

  final accepted = await showCertTrustSheet(
    context,
    cert: cert,
    previous: err.previousFingerprint,
  );
  if (!accepted || !context.mounted) return;
  try {
    if (exactNode != null || routeNodes.isNotEmpty) {
      final List<MonitorNode> toPin;
      if (exactNode != null) {
        toPin = [exactNode];
      } else {
        final httpsNodes = [
          for (final n in routeNodes)
            if (n.url.isScheme('https')) n,
        ];
        toPin = httpsNodes.isNotEmpty ? httpsNodes : [routeNodes.first];
      }
      var wroteAny = false;
      for (final node in toPin) {
        // Re-read synchronously right before writing so an edit or deletion
        // that arrived while the sheet was open is never reverted or recreated,
        // and reject pinning if the node's endpoint or previous pin changed.
        final latest = Stores.node.fetchOne(node.id);
        if (latest is! MonitorNode) continue;
        if (latest.url != node.url || latest.certSha256 != node.certSha256) {
          continue;
        }
        Stores.node.put(latest.copyWith(certSha256: () => cert.fingerprint));
        wroteAny = true;
      }
      if (!wroteAny) return;
      TryLimiter.reset(srv.spi.id);
      await ref.read(serversProvider.notifier).reloadRoutes();
      if (!context.mounted) return;
      final fresh = ref.read(serversProvider).servers[srv.spi.id] ?? srv.spi;
      unawaited(ref.read(serverConnectionsProvider).refresh(spi: fresh));
      return;
    }
    await ref.read(serversProvider.notifier).updateServer(
      srv.spi,
      srv.spi.copyWith(monitorHttp: legacyMonitor!.withCertSha256(cert.fingerprint)),
    );
  } catch (e, s) {
    if (context.mounted) context.showErrSheet(e, s);
  }
}
