import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/route_graph.dart';
import 'package:server_box/data/model/server/private_key_info.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/store/entity_store.dart';
import 'package:server_box/data/store/node.dart' show NodePromotePreviewItem;
import 'package:server_box/data/store/stores.dart';

/// Prompts for confirmation before deleting one or more servers.
///
/// Queries transitive `node.via` dependants via [Stores.server.dependantsOfMany]
/// and lists every other server whose routes traverse the deleted server(s),
/// highlighting those that will be left without an enabled route (#2107).
Future<bool> confirmDeleteServers(
  BuildContext context,
  List<Spi> targets, {
  int extraNonServerCount = 0,
  ({
    Set<String> affectedServerIds,
    Set<String> serversLeftWithoutEnabledRoute,
  })?
  impact,
}) async {
  if (targets.isEmpty && extraNonServerCount == 0) return false;

  final effectiveImpact =
      impact ?? Stores.server.dependantsOfMany(targets.map((e) => e.id));
  final allServers = {
    for (final s in Stores.server.fetch()) s.id: s,
  };
  final affectedNames = [
    for (final sid in effectiveImpact.affectedServerIds)
      allServers[sid]?.name ?? sid,
  ]..sort();
  final leftEmptyNames = [
    for (final sid in effectiveImpact.serversLeftWithoutEnabledRoute)
      allServers[sid]?.name ?? sid,
  ]..sort();

  final scheme = Theme.of(context).colorScheme;
  final totalCount = targets.length + extraNonServerCount;

  final Widget lead;
  if (targets.length == 1 && extraNonServerCount == 0) {
    lead = Text(
      libL10n.askContinue(
        '${libL10n.delete} ${libL10n.server}(${targets.single.name})',
      ),
    );
  } else if (extraNonServerCount > 0) {
    lead = Text(libL10n.askContinue('${libL10n.delete} ($totalCount)'));
  } else {
    lead = SimpleMarkdown(
      data: targets.map((e) => '- ${e.name}').join('\n'),
    );
  }

  final confirmed = await context.showSheet<bool>(
    title: libL10n.attention,
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          lead,
          if (affectedNames.isNotEmpty) ...[
            UIs.height13,
            Text(
              l10n.routeDeleteServerAffected(affectedNames.length),
              style: UIs.text13Bold.copyWith(color: scheme.error),
            ),
            UIs.height7,
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final name in affectedNames)
                  Chip(
                    label: Text(name, style: UIs.text12),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
          ],
          if (leftEmptyNames.isNotEmpty) ...[
            UIs.height13,
            Text(
              l10n.routeDeleteServerLeftEmpty(leftEmptyNames.length),
              style: UIs.text13Bold.copyWith(color: scheme.error),
            ),
            UIs.height7,
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final name in leftEmptyNames)
                  Chip(
                    avatar: Icon(
                      Icons.warning_amber_rounded,
                      size: 15,
                      color: scheme.error,
                    ),
                    label: Text(
                      name,
                      style: UIs.text12.copyWith(color: scheme.error),
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
          ],
        ],
      ),
    ),
    actions: Btnx.cancelRedOk,
  );
  return confirmed == true;
}

/// Confirms and deletes [targets] while guarding against concurrent topology
/// changes between the confirmation sheet and the store delete transaction.
///
/// If another device/sync adds a route depending on a target while the prompt
/// is open, `ServerStore` rejects the delete with [DeleteImpactChangedException]
/// and this helper re-prompts with the updated live impact for any remaining
/// targets (#2107).
///
/// Returns `true` when all [targets] (or the non-server confirmation when
/// [targets] is empty) succeeded, and `false` on cancel or error.
Future<bool> confirmAndDeleteServers(
  BuildContext context,
  WidgetRef ref,
  List<Spi> targets, {
  int extraNonServerCount = 0,
  void Function(String deletedId)? onServerDeleted,
}) async {
  if (targets.isEmpty && extraNonServerCount == 0) return false;
  if (targets.isEmpty) {
    return confirmDeleteServers(
      context,
      const [],
      extraNonServerCount: extraNonServerCount,
    );
  }
  final remaining = List<Spi>.of(targets);
  final notifier = ref.read(serversProvider.notifier);
  while (remaining.isNotEmpty) {
    final impact = Stores.server.dependantsOfMany(remaining.map((e) => e.id));
    final confirmed = await confirmDeleteServers(
      context,
      remaining,
      extraNonServerCount: extraNonServerCount,
      impact: impact,
    );
    if (!confirmed || !context.mounted) return false;
    final confirmedIds = <String>{
      ...impact.affectedServerIds,
      for (final s in remaining) s.id,
    };
    final confirmedLeftEmptyIds = <String>{
      ...impact.serversLeftWithoutEnabledRoute,
      for (final s in remaining) s.id,
    };
    var impactChanged = false;
    while (remaining.isNotEmpty) {
      final next = remaining.first;
      try {
        await notifier.delServer(
          next.id,
          confirmedAffectedServerIds: confirmedIds,
          confirmedServersLeftWithoutEnabledRoute: confirmedLeftEmptyIds,
        );
        remaining.removeAt(0);
        onServerDeleted?.call(next.id);
      } on DeleteImpactChangedException {
        impactChanged = true;
        break;
      } catch (e, s) {
        if (context.mounted) context.showErrSheet(e, s);
        return false;
      }
      if (remaining.isNotEmpty && !context.mounted) return false;
    }
    if (!impactChanged) return true;
    if (!context.mounted) return false;
  }
  return true;
}

/// Confirms deleting a shared object (credential, node, or Tailscale account).
///
/// Per #2107 Storage, a shared object still referenced by active servers or
/// nodes cannot be deleted: this sheet lists the referencing servers (with
/// optional click-through via [onOpenServer]) and returns `false`.
Future<bool> confirmDeleteSharedObject(
  BuildContext context, {
  required String label,
  required Set<String> affectedServerIds,
  Set<String> referencingNodeIds = const {},
  void Function(Spi server)? onOpenServer,
}) async {
  if (affectedServerIds.isNotEmpty || referencingNodeIds.isNotEmpty) {
    final allServers = {
      for (final s in Stores.server.fetch()) s.id: s,
    };
    final affectedServers = [
      for (final sid in affectedServerIds) ?allServers[sid],
    ]..sort((a, b) => a.name.compareTo(b.name));

    final allNodes = {
      for (final n in Stores.node.fetch()) n.id: n,
    };
    final sharedNodeNames = [
      for (final nid in referencingNodeIds)
        if (allNodes[nid] case final n? when n.isShared) n.name!,
    ]..sort();

    await context.showSheet<void>(
      title: l10n.routeDeleteSharedInUseTitle,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (affectedServerIds.isNotEmpty) ...[
              Text(l10n.routeDeleteSharedInUseBody(affectedServerIds.length)),
              if (affectedServers.isNotEmpty) ...[
                UIs.height7,
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final spi in affectedServers)
                      ActionChip(
                        label: Text(spi.name, style: UIs.text12),
                        visualDensity: VisualDensity.compact,
                        onPressed: onOpenServer == null
                            ? null
                            : () {
                                context.popSheet();
                                onOpenServer(spi);
                              },
                      ),
                  ],
                ),
              ],
            ],
            if (referencingNodeIds.isNotEmpty && affectedServerIds.isEmpty) ...[
              Text(
                l10n.routeDeleteSharedNodesInUse(referencingNodeIds.length),
              ),
              if (sharedNodeNames.isNotEmpty) ...[
                UIs.height7,
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final name in sharedNodeNames)
                      Chip(
                        label: Text(name, style: UIs.text12),
                        visualDensity: VisualDensity.compact,
                      ),
                  ],
                ),
              ],
            ],
          ],
        ),
      ),
      actions: Btnx.oks,
    );
    return false;
  }

  final confirmed = await context.showSheet<bool>(
    title: libL10n.attention,
    child: Text(libL10n.askContinue('${libL10n.delete} $label')),
    actions: Btnx.cancelRedOk,
  );
  return confirmed == true;
}

/// Confirms deleting a private key, listing every referencing shared credential
/// and server that will have this key removed from its key list.
Future<bool> confirmDeletePrivateKey(
  BuildContext context,
  PrivateKeyInfo pki,
) async {
  final impact = Stores.key.dependantsOf(pki.id);
  final allServers = {
    for (final s in Stores.server.fetch()) s.id: s,
  };
  final allCreds = {
    for (final c in Stores.credential.fetch()) c.id: c,
  };
  final serverNames = [
    for (final sid in impact.affectedServerIds)
      allServers[sid]?.name ?? sid,
  ]..sort();
  final sharedCredNames = [
    for (final cid in impact.sharedCredentialIds) ?allCreds[cid]?.name,
  ]..sort();
  final totalCreds = impact.credentialIds.length;
  final scheme = Theme.of(context).colorScheme;

  final confirmed = await context.showSheet<bool>(
    title: libL10n.attention,
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            libL10n.askContinue(
              '${libL10n.delete} ${l10n.privateKey}(${pki.name})',
            ),
          ),
          if (totalCreds > 0) ...[
            UIs.height13,
            Text(
              l10n.routeDeleteKeyInUse(totalCreds),
              style: UIs.text13Bold.copyWith(color: scheme.error),
            ),
            if (sharedCredNames.isNotEmpty || serverNames.isNotEmpty) ...[
              UIs.height7,
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final name in sharedCredNames)
                    Chip(
                      avatar: const Icon(Icons.key_outlined, size: 15),
                      label: Text(name, style: UIs.text12),
                      visualDensity: VisualDensity.compact,
                    ),
                  for (final name in serverNames)
                    Chip(
                      avatar: const Icon(Icons.dns_outlined, size: 15),
                      label: Text(name, style: UIs.text12),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
            ],
          ],
        ],
      ),
    ),
    actions: Btnx.cancelRedOk,
  );
  return confirmed == true;
}

/// Maps a [RouteValidationError] to a localized message.
String routeValidationErrorMessage(RouteValidationError error) =>
    switch (error.kind) {
      RouteValidationErrorKind.emptyRoutes => l10n.routeErrEmpty,
      RouteValidationErrorKind.noEnabledDestination => l10n.routeErrNoEnabled,
      RouteValidationErrorKind.nonDestinationRoute =>
        l10n.routeErrNonDestination,
      RouteValidationErrorKind.localMustBeSoleEnabled =>
        l10n.routeErrLocalNotSole,
      RouteValidationErrorKind.localAsVia => l10n.routeErrLocalAsVia,
      RouteValidationErrorKind.deviceLocalNodeHasVia =>
        l10n.routeErrDeviceLocalHasVia,
      RouteValidationErrorKind.tailcatOnlyForSsh => l10n.routeErrTailcatOnlySsh,
      RouteValidationErrorKind.commandOnlyForSsh => l10n.routeErrCommandOnlySsh,
      RouteValidationErrorKind.cloudflareOnlyForSsh =>
        l10n.routeErrCloudflareOnlySsh,
      RouteValidationErrorKind.viaCycle => l10n.routeErrViaCycle,
      RouteValidationErrorKind.missingNode => l10n.routeErrMissingNode,
      RouteValidationErrorKind.missingCredential =>
        l10n.routeErrMissingCredential,
      RouteValidationErrorKind.missingTailscaleAccount =>
        l10n.routeErrMissingTailscale,
      RouteValidationErrorKind.pendingReference => l10n.routeErrPendingRef,
      RouteValidationErrorKind.credentialKindMismatch =>
        l10n.routeErrCredKindMismatch,
      RouteValidationErrorKind.invalidOwnership =>
        l10n.routeErrInvalidOwnership,
    };

/// Formats one [RouteValidationWarning] for display in the save-time warning
/// sheet.
String routeValidationWarningMessage(
  RouteValidationWarning warning, {
  required Map<String, Node> nodesById,
  required Map<String, TailscaleAccount> tailscaleAccountsById,
}) {
  final node = nodesById[warning.nodeId];
  final host = switch (node) {
    SshNode(:final host) => host,
    MonitorNode(:final url) => url.host,
    ProxyNode(:final host) => host,
    _ => warning.nodeId,
  };
  return switch (warning.kind) {
    RouteValidationWarningKind.excessiveViaDepth =>
      l10n.routeWarnExcessiveDepth(warning.depth ?? 9),
    RouteValidationWarningKind.tailnetWithoutTailscaleOrHop =>
      l10n.routeWarnTailnetNoHop(host),
    RouteValidationWarningKind.tailscaleTargetNotInPeers =>
      l10n.routeWarnTailscaleNotInPeers(
        host,
        tailscaleAccountsById[warning.relatedId]?.name ??
            warning.relatedId ??
            'Tailscale',
      ),
  };
}

/// User choice returned by [confirmRouteSaveWarnings].
sealed class RouteSaveWarningAction {
  const RouteSaveWarningAction();
}

final class RouteSaveWarningCancel extends RouteSaveWarningAction {
  const RouteSaveWarningCancel();
}

final class RouteSaveWarningProceed extends RouteSaveWarningAction {
  const RouteSaveWarningProceed();
}

final class RouteSaveWarningSwitchThroughServer extends RouteSaveWarningAction {
  const RouteSaveWarningSwitchThroughServer(this.nodeId);

  final String nodeId;
}

/// Shows save-time route warnings (#2107 Validation).
///
/// Returns [RouteSaveWarningProceed] to save anyway, [RouteSaveWarningCancel]
/// to stay on the editor, or [RouteSaveWarningSwitchThroughServer] when the
/// user chooses to replace a mismatched Tailscale hop with "Through a server".
Future<RouteSaveWarningAction> confirmRouteSaveWarnings(
  BuildContext context,
  List<RouteValidationWarning> warnings, {
  required Map<String, Node> nodesById,
  required Map<String, TailscaleAccount> tailscaleAccountsById,
  bool Function(String nodeId)? canSwitchThroughServer,
}) async {
  if (warnings.isEmpty) return const RouteSaveWarningProceed();

  final scheme = Theme.of(context).colorScheme;
  final tailscaleMismatch = warnings
      .where(
        (w) =>
            w.kind == RouteValidationWarningKind.tailscaleTargetNotInPeers &&
            (canSwitchThroughServer?.call(w.nodeId) ?? false),
      )
      .firstOrNull;

  final action = await context.showSheet<RouteSaveWarningAction>(
    title: l10n.routeWarnTitle,
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < warnings.length; i++) ...[
            if (i > 0) UIs.height7,
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(
                    Icons.warning_amber_rounded,
                    size: 18,
                    color: scheme.tertiary,
                  ),
                ),
                UIs.width7,
                Expanded(
                  child: Text(
                    routeValidationWarningMessage(
                      warnings[i],
                      nodesById: nodesById,
                      tailscaleAccountsById: tailscaleAccountsById,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    ),
    actions: [
      Btn.cancel(),
      if (tailscaleMismatch != null)
        Btn.text(
          text: l10n.routeHopThroughServer,
          onTap: () => context.popSheet(
            RouteSaveWarningSwitchThroughServer(tailscaleMismatch.nodeId),
          ),
        ),
      Btn.text(
        text: l10n.routeWarnSaveAnyway,
        onTap: () => context.popSheet(const RouteSaveWarningProceed()),
      ),
    ],
  );
  return action ?? const RouteSaveWarningCancel();
}

/// Sheet for naming and confirming promotion of an owned node's closure
/// (credentials + upstream `via` chain) to shared objects (#2107 Semantics).
///
/// Returns the map of `objectId -> chosenName`, or `null` if cancelled.
Future<Map<String, String>?> showPromoteToSharedSheet(
  BuildContext context, {
  required String nodeId,
}) async {
  final preview = Stores.node.promotePreview(nodeId);
  if (preview.isEmpty) return null;

  final blockedItems = [
    for (final item in preview)
      if (item.isMissingOrHeld) item,
  ];
  if (blockedItems.isNotEmpty) {
    final scheme = Theme.of(context).colorScheme;
    await context.showSheet<void>(
      title: l10n.routePromoteToShared,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.routeErrMissingNode,
              style: UIs.text13Bold.copyWith(color: scheme.error),
            ),
            UIs.height7,
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final item in blockedItems)
                  Chip(
                    avatar: Icon(
                      Icons.warning_amber_rounded,
                      size: 15,
                      color: scheme.error,
                    ),
                    label: Text('?${item.id}', style: UIs.text12),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: [Btn.cancel()],
    );
    return null;
  }

  final controllers = <String, TextEditingController>{
    for (final item in preview)
      item.id: TextEditingController(text: item.defaultName),
  };

  return context.showSheet<Map<String, String>>(
    title: l10n.routePromoteToShared,
    child: DisposeWith(
      notifiers: controllers.values.toList(),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < preview.length; i++) ...[
              if (i > 0) UIs.height7,
              Input(
                controller: controllers[preview[i].id],
                label: _promoteItemLabel(preview[i]),
                icon: preview[i].isCredential
                    ? Icons.key_outlined
                    : Icons.hub_outlined,
              ),
            ],
          ],
        ),
      ),
    ),
    actions: [
      Btn.cancel(),
      Btn.ok(
        onTap: () {
          final result = <String, String>{};
          for (final item in preview) {
            final text = controllers[item.id]!.text.trim();
            result[item.id] = text.isEmpty ? item.defaultName : text;
          }
          context.popSheet(result);
        },
      ),
    ],
  );
}

String _promoteItemLabel(NodePromotePreviewItem item) {
  if (item.isCredential) {
    return switch (item.credentialKind) {
      route.CredentialKind.ssh => '${l10n.settingsCredentials} · SSH',
      route.CredentialKind.monitor =>
        '${l10n.settingsCredentials} · ${l10n.monitorAgent}',
      route.CredentialKind.proxy =>
        '${l10n.settingsCredentials} · ${l10n.sshProxy}',
      route.CredentialKind.cloudflare =>
        '${l10n.settingsCredentials} · ${l10n.cloudflareAuthServiceToken}',
      null => l10n.settingsCredentials,
    };
  }
  return switch (item.nodeKind) {
    NodeKind.ssh => 'SSH',
    NodeKind.monitor => l10n.monitorAgent,
    NodeKind.proxy => l10n.sshProxy,
    NodeKind.tailscale => l10n.tailscaleAccounts,
    NodeKind.tailcat => l10n.sshRouteTailcat,
    NodeKind.command => l10n.sshRouteCommand,
    NodeKind.cloudflare => l10n.sshRouteCloudflare,
    NodeKind.local => l10n.thisDevice,
    null => l10n.sharedNodes,
  };
}

/// Reusable card showing how many servers/nodes depend on a shared object,
/// with clickable chips to jump directly to each affected server.
Widget buildAffectedServersCard(
  BuildContext context, {
  required Set<String> affectedServerIds,
  Set<String> referencingNodeIds = const {},
  void Function(Spi server)? onOpenServer,
}) {
  final allServers = {
    for (final s in Stores.server.fetch()) s.id: s,
  };
  final servers = [
    for (final sid in affectedServerIds) ?allServers[sid],
  ]..sort((a, b) => a.name.compareTo(b.name));

  return CardX(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.dns_outlined, size: 18),
              UIs.width7,
              Expanded(
                child: Text(
                  l10n.routeAffectedServers(affectedServerIds.length),
                  style: UIs.text13Bold,
                ),
              ),
              if (referencingNodeIds.isNotEmpty)
                Text(
                  l10n.routeAffectedNodes(referencingNodeIds.length),
                  style: UIs.text12Grey,
                ),
            ],
          ),
          if (servers.isNotEmpty) ...[
            UIs.height7,
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final spi in servers)
                  ActionChip(
                    label: Text(spi.name, style: UIs.text12),
                    visualDensity: VisualDensity.compact,
                    onPressed: onOpenServer == null
                        ? null
                        : () => onOpenServer(spi),
                  ),
              ],
            ),
          ],
        ],
      ),
    ),
  );
}
