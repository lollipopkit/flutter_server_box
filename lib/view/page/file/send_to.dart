import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dartssh2/dartssh2.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/route/hop_pool.dart';
import 'package:server_box/core/route/route_dial_service.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/utils/transport_failover.dart';
import 'package:server_box/data/file/backend/local.dart';
import 'package:server_box/data/file/backend/monitor.dart';
import 'package:server_box/data/file/backend/sftp_timeout.dart';
import 'package:server_box/data/file/backend/ssh.dart';
import 'package:server_box/data/file/transfer.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/file/browse_path.dart';
import 'package:server_box/data/model/file/file_backend.dart';
import 'package:server_box/data/model/file/file_ref.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/route_graph.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/provider/file_transfer.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/view/page/file/args.dart';
import 'package:server_box/view/page/file/file_workspace_scope.dart';
import 'package:server_box/view/page/file/server_file.dart';
import 'package:server_box/view/page/file/transfer_announce.dart';
import 'package:server_box/view/page/routes.dart';
import 'package:server_box/view/widget/server_picker.dart';

/// Ask where [source] should go, and queue the transfer.
///
/// [isDir] because a directory is a whole tree, and the two fast single-file
/// paths cannot carry one — the browser knows which it is, having listed it.
///
/// One flow for every pair. It used to be two half-flows that between them
/// could only express a server and this device: the local page's "upload"
/// picked a server, and the SFTP page's "download" picked nothing at all
/// because there was only one place a download could land. Neither could name
/// two servers, and neither could name this device twice.
Future<void> sendTo(
  BuildContext context,
  WidgetRef ref, {
  required FileRef source,
  required bool isDir,
  bool reuseDestination = false,
}) async {
  final chosen = await _askDestination(context, ref, reuse: reuseDestination);
  if (chosen == null || !context.mounted) return;
  final destination = _destinationOf(ref, chosen, source);
  if (destination == null) {
    _last = null;
    Toast.error(libL10n.fail);
    return;
  }
  if (!_canSend(source, destination, isDir: isDir)) return;

  final queue = ref.read(fileTransferProvider.notifier);
  final settledResult = await _settleTakenAt(
    context,
    ref,
    destination,
    [(name: source.name, isDir: isDir, path: destination.path)],
    // When the user explicitly picked this directory in a specific transport's
    // file browser, do not silently substitute the other transport's filesystem
    // (which may have a different chroot or root layout); clear `_last` on
    // failure so the user can re-pick on an available transport.
    allowTransportFallback: chosen.transport == null,
    validateResolved: (resolvedDest) =>
        _canSend(source, resolvedDest, isDir: isDir),
  );
  if (settledResult == null ||
      settledResult.settled.go.isEmpty ||
      !context.mounted) {
    return;
  }
  final resolvedDestination = settledResult.resolvedRef;
  final settled = settledResult.settled;

  final id = queue.add(
    FileTransfer(
      from: source,
      to: resolvedDestination,
      isDir: isDir,
      replace: settled.replacing.containsKey(resolvedDestination.path),
      approved: settled.replacing[resolvedDestination.path],
    ),
  );
  await announceQueued(context, ref, [id]);
}

/// [_last] when [reuse] and there is one; otherwise asked, and remembered.
///
/// A directory is picked on the server as it was when the picker opened; one
/// edited to reach elsewhere meanwhile is asked about again, since that path
/// was chosen on the other endpoint.
Future<_Destination?> _askDestination(
  BuildContext context,
  WidgetRef ref, {
  bool reuse = false,
}) async {
  if (reuse && _last != null) {
    final remembered = _last!;
    var routeValid = true;
    if (remembered.transport == ServerTransport.monitorHttp) {
      final spi = _serverOf(ref, remembered.place);
      final nodeId = remembered.monitorNodeId;
      final expectedSig = remembered.monitorRouteSignature;
      if (spi == null ||
          !SpiRouteQuery.hasEnabledKind(spi, NodeKind.monitor) ||
          nodeId == null ||
          expectedSig == null) {
        routeValid = false;
      } else {
        final liveSig = RouteDialService.routeChainSignatureFor(
          RouteDialService.snapshotGraph(spi),
          nodeId,
        );
        if (liveSig != expectedSig) routeValid = false;
      }
    }
    if (routeValid) return remembered;
    _last = null;
  }
  final place = await _pickPlace(context);
  if (place == null || !context.mounted) return null;
  while (true) {
    final before = _serverOf(ref, place);
    final beforeDigest = before == null
        ? null
        : fileEndpointRouteDigest(before);
    final picked = await _pickDir(context, ref, place);
    if (picked == null || !context.mounted) return null;
    final after = _serverOf(ref, place);
    if (before == null || after == null) {
      if (place is _Device) return _last = _Destination(place, picked.dir);
      Toast.error(libL10n.fail);
      return null;
    }
    if (sameFileEndpoint(before, after) &&
        beforeDigest == fileEndpointRouteDigest(after)) {
      return _last = _Destination(
        place,
        picked.dir,
        transport: picked.transport,
        monitorNodeId: picked.monitorNodeId,
        monitorRouteSignature: picked.monitorRouteSignature,
      );
    }
  }
}

/// The server [place] names, as it is now; null for this device or a server
/// gone since.
Spi? _serverOf(WidgetRef ref, _Place place) => switch (place) {
  _Device() => null,
  _Server(:final spiId) => ref.read(serversProvider).servers[spiId],
};

/// Whether [a] and [b] reach the same files the same way: the same server,
/// route topology, dial mode, and file transport.
bool sameFileEndpoint(Spi a, Spi b) =>
    a.id == b.id &&
    listEquals(a.routes, b.routes) &&
    a.dialMode == b.dialMode &&
    (a.sshUsage?.fileTransport ?? SshFileTransport.sftp) ==
        (b.sshUsage?.fileTransport ?? SshFileTransport.sftp);

/// Captures the full enabled route graph (destinations, upstream hops,
/// credentials, dial mode, and file transport) so in-place store edits that
/// leave `Spi.routes` IDs unchanged still invalidate browsers and stale
/// destination checks.
String fileEndpointRouteDigest(Spi spi) {
  final fileTransport = spi.sshUsage?.fileTransport.name ?? '';
  final monDigest = SpiRouteQuery.hasEnabledKind(spi, NodeKind.monitor)
      ? RouteDialService.monitorConfigDigest(spi)
      : '';
  final graph = RouteDialService.snapshotGraph(spi);
  final buf = StringBuffer()
    ..write(fileTransport)
    ..write('#')
    ..write(spi.dialMode?.name ?? '')
    ..write('#')
    ..write(monDigest);
  for (final r in graph.routes) {
    if (!r.enabled) continue;
    final dest = graph.nodes[r.nodeId];
    if (dest == null) {
      buf.write('|r:${r.nodeId}:missing');
      continue;
    }
    buf
      ..write('|r:${r.nodeId}:')
      ..write(
        jsonEncode(
          routeChainPayload(
            dest,
            nodesById: graph.nodes,
            credentialsById: graph.credentials,
            tailscaleAccountsById: graph.tailscaleAccounts,
            pendingNodeVias: graph.pendingNodeVias,
            pendingNodeCreds: graph.pendingNodeCreds,
          ),
        ),
      );
  }
  return buf.toString();
}

/// Null when the chosen server is gone since.
FileRef? _destinationOf(WidgetRef ref, _Destination chosen, FileRef source) {
  switch (chosen.place) {
    case _Device():
      return LocalFileRef(chosen.dir).child(source.name);
    case _Server(:final spiId):
      // As the server is now, not as it was when picked: a remembered
      // destination outlives an edit of its host.
      final spi = ref.read(serversProvider).servers[spiId];
      if (spi == null) return null;
      // Preserve the exact transport the user browsed in the directory picker
      // so a concurrent background transport switch cannot resolve the picked
      // path onto a different filesystem (e.g. a chrooted SFTP root).
      if (chosen.transport case final picked?) {
        final refForPicked = switch (picked) {
          ServerTransport.local =>
            SpiRouteQuery.isLocalServer(spi) ? LocalFileRef(chosen.dir) : null,
          ServerTransport.monitorHttp =>
            SpiRouteQuery.hasEnabledKind(spi, NodeKind.monitor)
                ? MonitorFileRef.forServer(
                    spi,
                    chosen.dir,
                    pinnedNodeId: chosen.monitorNodeId,
                  )
                : null,
          ServerTransport.ssh =>
            SpiRouteQuery.hasEnabledKind(spi, NodeKind.ssh)
                ? SshFileRef.forServer(spi, chosen.dir)
                : null,
        };
        return refForPicked?.child(source.name);
      }
      // The same order `ServerFilePage` browses in, so what a file is sent
      // over is what the browser showed it over.
      return serverFileRef(ref, spi, chosen.dir).child(source.name);
  }
}

/// Pure validation of whether [source] can be copied or moved to [destination]
/// without clobbering itself or nesting a directory inside its own descendant.
bool canTransferEntry(
  FileRef source,
  FileRef destination, {
  required bool isDir,
}) {
  // Where the paths are on disk: a local path through a symlinked directory
  // names the same place as the one it points at.
  final from = _physical(source);
  final to = _physical(destination);
  if (to == from) return false;
  if (isDir && _isInside(to, from)) return false;
  // Replacing a directory that holds the source would remove the source.
  if (_isInside(from, to)) return false;
  return true;
}

/// [ref] with its parent directory resolved, for a path on this device; the
/// last component stays, since the entry itself may be a link being moved.
FileRef _physical(FileRef ref) {
  if (ref is! LocalFileRef) return ref;
  final (parent, name) = splitFilePath(ref.path.replaceAll(r'\', '/'));
  try {
    final dir = Directory(
      LocalFileBackend.nativePath(parent),
    ).resolveSymbolicLinksSync().replaceAll(r'\', '/');
    if (name.isEmpty) return LocalFileRef(dir);
    return LocalFileRef(dir.endsWith('/') ? '$dir$name' : '$dir/$name');
  } on FileSystemException {
    return ref;
  }
}

/// Refuses, with a toast, what would destroy or nest [source].
bool _canSend(FileRef source, FileRef destination, {required bool isDir}) {
  // Copying a file onto itself truncates it to nothing: the write opens the
  // destination before the read has finished with it.
  //
  // And a directory into its own descendant copies the tree inside itself.
  // `planCopy` walks before it copies, so this does not run away — it just
  // leaves a nested duplicate of everything under a folder the user was
  // putting something *into*, which nobody means to ask for.
  //
  // Nor onto a directory the source is inside: replacing it takes the source.
  if (!canTransferEntry(source, destination, isDir: isDir)) {
    Toast.error(libL10n.fail);
    return false;
  }
  return true;
}

/// Whether [a] and [b] live on the same underlying filesystem (local device or
/// the same endpoint and credential snapshot over the same transport).
bool sameFileSystem(FileRef a, FileRef b) => switch ((a, b)) {
  (LocalFileRef(), LocalFileRef()) => true,
  (SshFileRef(spi: final x), SshFileRef(spi: final y)) => x == y,
  (
    MonitorFileRef(spi: final x, monitor: final mx, pinnedNodeId: final px),
    MonitorFileRef(spi: final y, monitor: final my, pinnedNodeId: final py),
  ) =>
    x == y && mx == my && px == py,
  _ => false,
};

/// Whether [error] is a cross-device rename error (POSIX EXDEV = 18,
/// Windows ERROR_NOT_SAME_DEVICE = 17), where copy-then-delete is the right
/// fallback. All other rename errors (existing target, permission denied,
/// cancelled sudo, network failure) must surface rather than silently
/// downloading, overwriting, and deleting.
bool _isCrossDeviceError(Object error) {
  if (error is! FileSystemException) return false;
  final code = error.osError?.errorCode;
  return code == 18 || code == 17;
}

/// Copies or moves [entries] from [sourceBackend]/[sourceRefOf] into
/// [targetDir] on [targetBackend]/[targetRefOf].
///
/// A name already taken in [targetDir] goes through [settleTakenNames]. For
/// same-filesystem moves, attempts an atomic [FileBackend.rename] first (one
/// that refuses a name taken since) and falls back to a native [FileTransfer]
/// move on cross-device link errors or a confirmed replacement. Cross-host
/// moves run natively inside [FileTransfer] so source deletion does not depend
/// on the originating pane staying mounted.
Future<void> transferEntriesToDirectory(
  BuildContext context,
  WidgetRef ref, {
  required List<FileDragEntry> entries,
  required FileRef Function(String path) sourceRefOf,
  required FileBackend sourceBackend,
  required VoidCallback refreshSource,
  required FileBackend targetBackend,
  required FileRef Function(String path) targetRefOf,
  required String targetDir,
  required VoidCallback refreshTarget,
  required bool move,
  bool samePane = false,
}) async {
  if (entries.isEmpty) return;
  // Before any await: the pane that asked may be gone once the stats or the
  // sheet return.
  final queue = ref.read(fileTransferProvider.notifier);

  final planned = [
    for (final entry in entries)
      (
        entry: entry,
        from: sourceRefOf(entry.fullPath),
        to: targetRefOf(BrowsePath.join(targetDir, entry.name)),
      ),
  ].where((p) => _canSend(p.from, p.to, isDir: p.entry.isDir)).toList();
  if (planned.isEmpty) return;

  // For route-backed Monitor targets, preflight strictly on the route captured
  // by the target pane rather than the live browser backend so a failover
  // cannot check filenames or queue writes on a different agent.
  MonitorFileBackend? pinnedPreflightBackend;
  FileBackend preflightTarget = targetBackend;
  if (targetBackend is MonitorFileBackend &&
      targetBackend.serverSpi != null &&
      planned.first.to is MonitorFileRef) {
    final targetRef = planned.first.to as MonitorFileRef;
    if (targetRef.pinnedNodeId == null) {
      Toast.error(libL10n.fail);
      return;
    }
    pinnedPreflightBackend = MonitorFileBackend.forRef(targetRef);
    preflightTarget = pinnedPreflightBackend;
  }

  final ({SettledNames? settled, String? pinnedNodeId, RouteGraph? pinnedGraph})
  preflight;
  try {
    preflight = await settleTakenNamesPinned(
      context,
      preflightTarget,
      [
        for (final p in planned)
          (name: p.entry.name, isDir: p.entry.isDir, path: p.to.path),
      ],
    );
  } finally {
    if (pinnedPreflightBackend != null) {
      unawaited(pinnedPreflightBackend.close().catchError((_) {}));
    }
  }
  final (:settled, :pinnedNodeId, :pinnedGraph) = preflight;
  if (settled == null) return;

  final queuedIds = <int>[];
  var renamedAny = false;
  MonitorFileBackend? pinnedRenameBackend;

  bool sameVerifiedMonitorRoute(MonitorFileRef a, MonitorFileRef b) {
    if (a.spi.id != b.spi.id || a.pinnedNodeId == null) return false;
    if (a.pinnedNodeId != b.pinnedNodeId) return false;
    final graphA = a.effectiveRouteGraph;
    final graphB = b.effectiveRouteGraph;
    if (graphA == null || graphB == null) return false;
    final sigA = RouteDialService.routeChainSignatureFor(
      graphA,
      a.pinnedNodeId!,
    );
    final sigB = RouteDialService.routeChainSignatureFor(
      graphB,
      b.pinnedNodeId!,
    );
    return sigA != null && sigA == sigB;
  }

  try {
    for (final (:entry, :from, :to) in planned) {
      if (!settled.go.contains(to.path)) continue;
      final approved = settled.replacing[to.path];
      final replace = approved != null;
      final effectiveTo =
          to is MonitorFileRef &&
              pinnedNodeId != null &&
              (to.pinnedNodeId == null || to.pinnedNodeId == pinnedNodeId)
          ? to.withPinnedNode(pinnedNodeId, routeGraph: pinnedGraph)
          : to;
      // A replacement goes through the transfer, which keeps what is there
      // until the copy can take its place. For Monitor moves, only take the
      // direct rename fast path when source and preflight destination match
      // the exact same pinned Monitor route, and execute rename through a
      // backend restricted to that route.
      final canDirectMove =
          move &&
          !replace &&
          sameFileSystem(from, effectiveTo) &&
          (from is! MonitorFileRef ||
              effectiveTo is! MonitorFileRef ||
              sameVerifiedMonitorRoute(from, effectiveTo));
      if (canDirectMove) {
        try {
          final renameBackend =
              effectiveTo is MonitorFileRef
              ? (pinnedRenameBackend ??= MonitorFileBackend.forRef(effectiveTo))
              : sourceBackend;
          await renameBackend.rename(
            entry.fullPath,
            effectiveTo.path,
            replace: false,
          );
          renamedAny = true;
          continue;
        } on DestinationExistsException {
          Toast.error(l10n.nameAlreadyExistsFmt(entry.name));
          continue;
        } catch (e) {
          if (!_isCrossDeviceError(e)) {
            Toast.error(libL10n.fail, body: '$e');
            continue;
          }
        }
      }

      queuedIds.add(
        queue.add(
          FileTransfer(
            from: from,
            to: effectiveTo,
            isDir: entry.isDir,
            move: move,
            replace: replace,
            approved: approved,
          ),
        ),
      );
    }
  } finally {
    await pinnedRenameBackend?.close();
  }

  if (renamedAny) {
    refreshSource();
    if (!samePane) refreshTarget();
    if (queuedIds.isEmpty) Toast.success(libL10n.success);
  }
  if (queuedIds.isNotEmpty && context.mounted) {
    await announceQueued(context, ref, queuedIds);
  }
}

/// One entry about to be sent: its name, its kind, and where it would land.
typedef OutgoingEntry = ({String name, bool isDir, String path});

/// What [settleTakenNames] answers.
typedef SettledNames = ({Set<String> go, Map<String, FileEntry> replacing});

/// Which of [items] may go to their `path` on [target] (`go`), and which of
/// those replace what is there (`replacing`, with the entry seen there, which
/// a tree's transfer replaces only while it is unchanged). Null when the page
/// asking is gone.
///
/// A name already taken there is replaced only after one question for the
/// batch, and only by the same kind: a file cannot be written over a
/// directory, nor the reverse. Nothing is removed here; the transfer replaces
/// it once its copy is complete, and every other name is committed without
/// replacing, so one taken while this asked is not overwritten.
/// Whether [error] from `target.stat()` represents a transport/connection
/// failure that should fall back to an alternate server transport rather than
/// being swallowed as a per-entry toast.
bool _isStatTransportFailure(Object error) {
  if (isTransportFailoverBlocked(error)) return false;
  if (isSftpTransportFailure(error)) return true;
  return switch (error) {
    SocketException() ||
    TimeoutException() ||
    SSHError() ||
    SSHErr() ||
    ProcessException() => true,
    MonitorHttpErr(:final type) => switch (type) {
      MonitorHttpErrType.net ||
      MonitorHttpErrType.loginFailed ||
      MonitorHttpErrType.auth ||
      MonitorHttpErrType.invalidResponse ||
      MonitorHttpErrType.notGranted ||
      MonitorHttpErrType.agentTooOld ||
      MonitorHttpErrType.clientTooOld ||
      MonitorHttpErrType.unknown => true,
      _ => false,
    },
    _ => false,
  };
}

Future<SettledNames?> settleTakenNames(
  BuildContext context,
  FileBackend target,
  List<OutgoingEntry> items, {
  bool rethrowTransportErrors = false,
}) async => (await settleTakenNamesPinned(
  context,
  target,
  items,
  rethrowTransportErrors: rethrowTransportErrors,
)).settled;

/// [settleTakenNames] that also pins all Monitor `stat` checks onto a single
/// agent connection, verifies the answering route configuration did not change
/// while the replacement sheet was open, and returns the exact answering
/// `pinnedNodeId` and frozen `pinnedGraph` snapshot for queueing.
Future<({SettledNames? settled, String? pinnedNodeId, RouteGraph? pinnedGraph})>
settleTakenNamesPinned(
  BuildContext context,
  FileBackend target,
  List<OutgoingEntry> items, {
  bool rethrowTransportErrors = false,
}) async {
  final go = <String>{};
  final taken = <(OutgoingEntry, FileEntry)>[];
  String? pinnedNodeId;
  RouteGraph? pinnedGraph;
  String? pinnedRouteSignature;
  final targetSpi = target is MonitorFileBackend ? target.serverSpi : null;

  Future<void> statAll(FileBackend backend) async {
    if (backend is MonitorFileBackend) {
      pinnedNodeId = backend.activeNodeId;
      pinnedGraph = backend.activeRouteGraph;
      pinnedRouteSignature = backend.activeRouteSignature;
    }
    for (final item in items) {
      try {
        final existing = await backend.stat(item.path);
        if (existing == null) {
          go.add(item.path);
        } else if (existing.isDir != item.isDir) {
          Toast.error(l10n.nameAlreadyExistsFmt(item.name));
        } else {
          taken.add((item, existing));
        }
      } catch (e) {
        if (rethrowTransportErrors && _isStatTransportFailure(e)) rethrow;
        Toast.error(libL10n.fail, body: '$e');
      }
    }
  }

  if (target is MonitorFileBackend && items.isNotEmpty) {
    try {
      await target.runPinned(statAll);
    } catch (e) {
      if (rethrowTransportErrors && _isStatTransportFailure(e)) rethrow;
      Toast.error(libL10n.fail, body: '$e');
    }
  } else {
    await statAll(target);
  }

  if (taken.isEmpty) {
    return (
      settled: (go: go, replacing: const <String, FileEntry>{}),
      pinnedNodeId: pinnedNodeId,
      pinnedGraph: pinnedGraph,
    );
  }
  if (!context.mounted) {
    return (settled: null, pinnedNodeId: pinnedNodeId, pinnedGraph: pinnedGraph);
  }
  final replace = await context.showSheet<bool>(
    title: libL10n.replace,
    child: Text(
      taken.map((e) => l10n.nameAlreadyExistsFmt(e.$1.name)).join('\n'),
    ),
    actions: Btnx.cancelRedOk,
  );
  if (replace != true) {
    return (
      settled: (go: go, replacing: const <String, FileEntry>{}),
      pinnedNodeId: pinnedNodeId,
      pinnedGraph: pinnedGraph,
    );
  }
  // Reject replacement approval if the answering Monitor node's URL, hop, or
  // credential changed in place while the confirmation sheet was open.
  if (targetSpi != null &&
      pinnedNodeId != null &&
      pinnedRouteSignature != null) {
    final liveSpi = getIt.isRegistered<ServerStore>()
        ? Stores.server.fetchOneRaw(targetSpi.id)
        : targetSpi;
    final liveSig = liveSpi == null
        ? null
        : RouteDialService.routeChainSignatureFor(
            RouteDialService.snapshotGraph(liveSpi),
            pinnedNodeId!,
          );
    if (liveSig != pinnedRouteSignature) {
      Toast.error(libL10n.fail, body: '${_StaleDestination(targetSpi.name)}');
      return (settled: null, pinnedNodeId: null, pinnedGraph: null);
    }
  }
  final replacing = {for (final (item, seen) in taken) item.path: seen};
  return (
    settled: (go: {...go, ...replacing.keys}, replacing: replacing),
    pinnedNodeId: pinnedNodeId,
    pinnedGraph: pinnedGraph,
  );
}

/// [settleTakenNames] at [destination]'s end, over a backend opened for it.
///
/// Also returns the resolved [FileRef] matching the transport that actually
/// opened and checked the destination, so the queued transfer uses the same
/// transport that checked taken names (even after open-time or stat-time
/// failover). [filterItems] / [validateResolved] re-check transfer safety once
/// the resolved transport is known (e.g. Monitor failing over to SSH on the
/// source server), before prompting to replace or queueing.
Future<({SettledNames settled, FileRef resolvedRef})?> _settleTakenAt(
  BuildContext context,
  WidgetRef ref,
  FileRef destination,
  List<OutgoingEntry> items, {
  bool allowTransportFallback = true,
  bool Function(FileRef resolvedRef)? validateResolved,
  List<OutgoingEntry> Function(FileRef resolvedRef)? filterItems,
}) async {
  Future<({SettledNames settled, FileRef resolvedRef})?> runOn(
    ({FileBackend backend, FileRef resolvedRef}) opened, {
    required bool raiseTransportErrors,
  }) async {
    try {
      if (!context.mounted) return null;
      if (validateResolved != null && !validateResolved(opened.resolvedRef)) {
        return null;
      }
      final effectiveItems = filterItems != null
          ? filterItems(opened.resolvedRef)
          : items;
      if (effectiveItems.isEmpty) {
        return (
          settled: (go: <String>{}, replacing: const <String, FileEntry>{}),
          resolvedRef: opened.resolvedRef,
        );
      }
      final (:settled, :pinnedNodeId, :pinnedGraph) =
          await settleTakenNamesPinned(
            context,
            opened.backend,
            effectiveItems,
            rethrowTransportErrors: raiseTransportErrors,
          );
      if (settled == null) return null;
      final resolvedRef =
          opened.resolvedRef is MonitorFileRef && pinnedNodeId != null
          ? (opened.resolvedRef as MonitorFileRef).withPinnedNode(
              pinnedNodeId,
              routeGraph: pinnedGraph,
            )
          : opened.resolvedRef;
      return (settled: settled, resolvedRef: resolvedRef);
    } finally {
      unawaited(opened.backend.close().catchError((_) {}));
    }
  }

  final destinationEndpointKey = switch (destination) {
    LocalFileRef() => null,
    MonitorFileRef() => destination.effectiveRouteGraph?.endpointKey,
    SshFileRef(:final creds) => creds.routeGraph?.endpointKey,
  };
  final ({FileBackend backend, FileRef resolvedRef}) opened;
  try {
    opened = await _openBackend(
      ref,
      destination,
      allowFallback: allowTransportFallback,
    );
  } catch (e) {
    if (e is _StaleDestination || !allowTransportFallback) _last = null;
    Toast.error(libL10n.fail, body: '$e');
    return null;
  }

  final fallbackDigest = allowTransportFallback
      ? _alternateEndpointDigest(
          ref,
          opened.resolvedRef,
          expectedEndpointKey: destinationEndpointKey,
        )
      : null;
  final hasFallback = fallbackDigest != null;
  try {
    // A pinned destination's transport failure is the whole destination's,
    // not one entry's: raised so the catch below forgets it.
    return await runOn(
      opened,
      raiseTransportErrors: hasFallback || !allowTransportFallback,
    );
  } catch (e, s) {
    if (!hasFallback || !_isStatTransportFailure(e) || !context.mounted) {
      if (!allowTransportFallback) _last = null;
      Toast.error(libL10n.fail, body: '$e');
      return null;
    }
    final FileRef? fallbackRef;
    try {
      fallbackRef = _alternateTransportRef(
        ref,
        opened.resolvedRef,
        expectedDigest: fallbackDigest,
        expectedEndpointKey: destinationEndpointKey,
      );
    } catch (fallbackErr) {
      if (fallbackErr is _StaleDestination) _last = null;
      Toast.error(libL10n.fail, body: '$e');
      return null;
    }
    if (fallbackRef == null) {
      Toast.error(libL10n.fail, body: '$e');
      return null;
    }
    Loggers.app.info(
      'Destination stat over ${opened.resolvedRef.runtimeType} failed, '
      'retrying over ${fallbackRef.runtimeType}',
      e,
      s,
    );
    final ({FileBackend backend, FileRef resolvedRef}) fallbackOpened;
    try {
      fallbackOpened = await _openBackend(
        ref,
        fallbackRef,
        allowFallback: false,
        isFallbackRetry: true,
      );
    } catch (fallbackErr) {
      if (fallbackErr is _StaleDestination) _last = null;
      Toast.error(libL10n.fail, body: '$e');
      return null;
    }
    return runOn(fallbackOpened, raiseTransportErrors: false);
  }
}

/// Reads the live [Spi] for [id], or null if the server has been deleted.
///
/// Checks [ServerNotifier.isDeleted] so a provider kept alive by watchers after
/// deletion does not masquerade as an existing server, while also catching
/// [StateError] when the provider was already disposed after deletion.
Spi? _currentServerSpi(WidgetRef ref, String id) {
  try {
    final notifier = ref.read(serverProvider(id).notifier);
    if (notifier.isDeleted) return null;
    return ref.read(serverProvider(id)).spi;
  } on StateError {
    return null;
  }
}

/// Returns the server's current endpoint digest when [currentRef] still has
/// another enabled transport available for stat-time failover without eagerly
/// constructing its transfer credentials, or null otherwise.
String? _alternateEndpointDigest(
  WidgetRef ref,
  FileRef currentRef, {
  String? expectedEndpointKey,
}) {
  final (spi, alternateKind) = switch (currentRef) {
    LocalFileRef() => (null, null),
    MonitorFileRef(:final spi) => (spi, NodeKind.ssh),
    SshFileRef(:final spi) => (spi, NodeKind.monitor),
  };
  if (spi == null || alternateKind == null) return null;
  final current = _currentServerSpi(ref, spi.id);
  if (current == null ||
      !sameFileEndpoint(current, spi) ||
      !SpiRouteQuery.hasEnabledKind(current, alternateKind)) {
    return null;
  }
  if (expectedEndpointKey != null &&
      RouteDialService.snapshotGraph(current).endpointKey !=
          expectedEndpointKey) {
    return null;
  }
  return fileEndpointRouteDigest(current);
}

/// Alternate server [FileRef] for stat-time failover, or null when the server
/// has no other enabled transport. Throws [_StaleDestination] if the server
/// endpoint changed since the destination was opened or the stat began.
FileRef? _alternateTransportRef(
  WidgetRef ref,
  FileRef currentRef, {
  required String expectedDigest,
  String? expectedEndpointKey,
}) {
  switch (currentRef) {
    case LocalFileRef():
      return null;
    case MonitorFileRef(:final spi, :final path):
      final current = _currentServerSpi(ref, spi.id);
      if (current == null ||
          !sameFileEndpoint(current, spi) ||
          fileEndpointRouteDigest(current) != expectedDigest ||
          (expectedEndpointKey != null &&
              RouteDialService.snapshotGraph(current).endpointKey !=
                  expectedEndpointKey)) {
        throw _StaleDestination(spi.name);
      }
      if (!SpiRouteQuery.hasEnabledKind(current, NodeKind.ssh)) return null;
      return SshFileRef.forServer(current, path);
    case SshFileRef(:final spi, :final path):
      final current = _currentServerSpi(ref, spi.id);
      if (current == null ||
          !sameFileEndpoint(current, spi) ||
          fileEndpointRouteDigest(current) != expectedDigest ||
          (expectedEndpointKey != null &&
              RouteDialService.snapshotGraph(current).endpointKey !=
                  expectedEndpointKey)) {
        throw _StaleDestination(spi.name);
      }
      if (!SpiRouteQuery.hasEnabledKind(current, NodeKind.monitor)) {
        return null;
      }
      return MonitorFileRef.forServer(current, path);
  }
}

/// Rewrites [destination] to use the transport represented by [template] while
/// keeping [destination.path].
FileRef _applyResolvedTransport(FileRef destination, FileRef template) =>
    switch (template) {
      LocalFileRef() => destination,
      MonitorFileRef(
        :final spi,
        :final monitor,
        :final routeGraph,
        :final dialMode,
        :final tailscale,
        :final hostCertAuthorities,
        :final pinnedNodeId,
      ) =>
        routeGraph != null
            ? MonitorFileRef(
                spi: spi,
                monitor: monitor,
                path: destination.path,
                routeGraph: routeGraph,
                dialMode: dialMode,
                tailscale: tailscale,
                hostCertAuthorities: hostCertAuthorities,
                pinnedNodeId: pinnedNodeId,
              )
            : MonitorFileRef.forServer(
                spi,
                destination.path,
                pinnedNodeId: pinnedNodeId,
              ),
      SshFileRef(:final spi) => SshFileRef.forServer(spi, destination.path),
    };

/// The server a destination names was edited to point somewhere else after
/// the ref was built: what is checked here and what the transfer would reach
/// are no longer the same machine.
final class _StaleDestination implements Exception {
  const _StaleDestination(this.name);

  final String name;

  @override
  String toString() => 'Destination changed: $name';
}

/// A backend for [file]'s end, the way its browser opens one, over the same
/// endpoint the ref names: the server's connection is the current one, and a
/// ref built before an edit would be checked on a host its transfer never
/// reaches.
Future<({FileBackend backend, FileRef resolvedRef})> _openBackend(
  WidgetRef ref,
  FileRef file, {
  bool allowFallback = true,
  bool isFallbackRetry = false,
}) async {
  switch (file) {
    case LocalFileRef():
      return (backend: const LocalFileBackend(), resolvedRef: file);
    case MonitorFileRef(:final spi, :final pinnedNodeId):
      final current = _currentServerSpi(ref, spi.id);
      if (current == null ||
          !SpiRouteQuery.hasEnabledKind(current, NodeKind.monitor) ||
          !sameFileEndpoint(current, spi)) {
        throw _StaleDestination(spi.name);
      }
      // Verify the destination ref's captured Monitor route snapshot still
      // matches the live route graph before probing, so an in-place node edit
      // made between picking and opening never silently probes a different agent.
      if (file.effectiveRouteGraph case final capturedGraph?) {
        final liveGraph = RouteDialService.snapshotGraph(current);
        if (pinnedNodeId != null) {
          final capturedSig = RouteDialService.routeChainSignatureFor(
            capturedGraph,
            pinnedNodeId,
          );
          final liveSig = RouteDialService.routeChainSignatureFor(
            liveGraph,
            pinnedNodeId,
          );
          if (capturedSig == null || capturedSig != liveSig) {
            throw _StaleDestination(spi.name);
          }
        } else {
          final capturedRoutes = [
            for (final r in capturedGraph.routes)
              if (r.enabled && capturedGraph.nodes[r.nodeId] is MonitorNode)
                '${r.nodeId}:${RouteDialService.routeChainSignatureFor(capturedGraph, r.nodeId)}',
          ];
          final liveRoutes = [
            for (final r in liveGraph.routes)
              if (r.enabled && liveGraph.nodes[r.nodeId] is MonitorNode)
                '${r.nodeId}:${RouteDialService.routeChainSignatureFor(liveGraph, r.nodeId)}',
          ];
          if (capturedRoutes.length != liveRoutes.length ||
              !Iterable.generate(
                capturedRoutes.length,
                (i) => capturedRoutes[i] == liveRoutes[i],
              ).every((ok) => ok)) {
            throw _StaleDestination(spi.name);
          }
        }
      }
      final beforeDigest = fileEndpointRouteDigest(current);
      final notifier = ref.read(serverProvider(spi.id).notifier);
      final activeNodeId = ref.read(serverProvider(spi.id)).activeRouteNodeId;
      try {
        final (:caps, :nodeId, :graph) =
            await RouteDialService.probeMonitorCapabilitiesWithNode(
              current,
              preferNodeId: pinnedNodeId ?? activeNodeId,
              onlyNodeId: pinnedNodeId,
            );
        final afterProbe = _currentServerSpi(ref, spi.id);
        if (afterProbe == null ||
            !SpiRouteQuery.hasEnabledKind(afterProbe, NodeKind.monitor) ||
            !sameFileEndpoint(afterProbe, spi) ||
            fileEndpointRouteDigest(afterProbe) != beforeDigest) {
          throw _StaleDestination(spi.name);
        }
        notifier.recordAgentCapabilities(afterProbe, caps);
        if (caps.access.ok) {
          if (isFallbackRetry) {
            notifier.recordActiveTransport(
              afterProbe,
              ServerTransport.monitorHttp,
              primaryFailed: true,
            );
          }
          final snapshotRef = graph != null
              ? MonitorFileRef.fromGraph(
                  afterProbe,
                  file.path,
                  routeGraph: graph,
                  pinnedNodeId: nodeId,
                )
              : MonitorFileRef.forServer(
                  afterProbe,
                  file.path,
                  pinnedNodeId: nodeId,
                );
          return (
            backend: MonitorFileBackend.forRef(snapshotRef),
            resolvedRef: snapshotRef,
          );
        }
        throw const MonitorHttpErr(
          type: MonitorHttpErrType.notGranted,
          message: 'Monitor agent refused file access',
        );
      } catch (e, s) {
        if (!allowFallback || isTransportFailoverBlocked(e)) rethrow;
        // Re-read after the probe await: if the server was edited to another
        // host or deleted while the probe ran, reject instead of dialling the
        // new host with a ref built for the old one.
        final latest = _currentServerSpi(ref, spi.id);
        if (latest == null ||
            !sameFileEndpoint(latest, spi) ||
            fileEndpointRouteDigest(latest) != beforeDigest) {
          throw _StaleDestination(spi.name);
        }
        if (!SpiRouteQuery.hasEnabledKind(latest, NodeKind.ssh)) rethrow;
        Loggers.app.info(
          'Destination check over monitorHttp for ${latest.name} failed, '
          'falling back to ssh',
          e,
          s,
        );
        final backend = await openSshFileBackend(
          await notifier.ensureShellClient(),
          transport: latest.sshUsage?.fileTransport ?? SshFileTransport.sftp,
          timeout: sftpOperationTimeout(Stores.setting.timeout.fetch()),
        );
        final afterDial = _currentServerSpi(ref, spi.id);
        if (afterDial == null ||
            !sameFileEndpoint(afterDial, spi) ||
            fileEndpointRouteDigest(afterDial) != beforeDigest) {
          unawaited(backend.close().catchError((_) {}));
          throw _StaleDestination(spi.name);
        }
        notifier.recordActiveTransport(
          afterDial,
          ServerTransport.ssh,
          primaryFailed: true,
        );
        return (
          backend: backend,
          resolvedRef: SshFileRef.forServer(afterDial, file.path),
        );
      }
    case SshFileRef(:final spi, :final transport, :final creds):
      final current = _currentServerSpi(ref, spi.id);
      if (current == null || !sameFileEndpoint(current, spi)) {
        throw _StaleDestination(spi.name);
      }
      final capturedKey = creds.routeGraph?.endpointKey;
      if (capturedKey != null &&
          RouteDialService.snapshotGraph(current).endpointKey != capturedKey) {
        throw _StaleDestination(spi.name);
      }
      final beforeDigest = fileEndpointRouteDigest(current);
      final notifier = ref.read(serverProvider(spi.id).notifier);
      try {
        final backend = await openSshFileBackend(
          await notifier.ensureShellClient(),
          transport: transport,
          timeout: sftpOperationTimeout(Stores.setting.timeout.fetch()),
        );
        final afterDial = _currentServerSpi(ref, spi.id);
        if (afterDial == null ||
            !sameFileEndpoint(afterDial, spi) ||
            fileEndpointRouteDigest(afterDial) != beforeDigest) {
          unawaited(backend.close().catchError((_) {}));
          throw _StaleDestination(spi.name);
        }
        if (isFallbackRetry) {
          notifier.recordActiveTransport(
            afterDial,
            ServerTransport.ssh,
            primaryFailed: true,
          );
        }
        return (backend: backend, resolvedRef: file);
      } catch (e, s) {
        if (!allowFallback || isTransportFailoverBlocked(e)) rethrow;
        final latest = _currentServerSpi(ref, spi.id);
        if (latest == null ||
            !sameFileEndpoint(latest, spi) ||
            fileEndpointRouteDigest(latest) != beforeDigest) {
          throw _StaleDestination(spi.name);
        }
        if (!SpiRouteQuery.hasEnabledKind(latest, NodeKind.monitor)) rethrow;
        Loggers.app.info(
          'Destination check over ssh for ${latest.name} failed, '
          'falling back to monitorHttp',
          e,
          s,
        );
        final activeNodeId = ref.read(serverProvider(spi.id)).activeRouteNodeId;
        final beforeFallbackDigest = fileEndpointRouteDigest(latest);
        try {
          final (:caps, :nodeId, :graph) =
              await RouteDialService.probeMonitorCapabilitiesWithNode(
                latest,
                preferNodeId: activeNodeId,
              );
          final afterProbe = _currentServerSpi(ref, spi.id);
          if (afterProbe == null ||
              !SpiRouteQuery.hasEnabledKind(afterProbe, NodeKind.monitor) ||
              !sameFileEndpoint(afterProbe, spi) ||
              fileEndpointRouteDigest(afterProbe) != beforeFallbackDigest) {
            throw _StaleDestination(spi.name);
          }
          notifier.recordAgentCapabilities(afterProbe, caps);
          if (caps.access.ok) {
            notifier.recordActiveTransport(
              afterProbe,
              ServerTransport.monitorHttp,
              primaryFailed: true,
            );
            final snapshotRef = graph != null
                ? MonitorFileRef.fromGraph(
                    afterProbe,
                    file.path,
                    routeGraph: graph,
                    pinnedNodeId: nodeId,
                  )
                : MonitorFileRef.forServer(
                    afterProbe,
                    file.path,
                    pinnedNodeId: nodeId,
                  );
            return (
              backend: MonitorFileBackend.forRef(snapshotRef),
              resolvedRef: snapshotRef,
            );
          }
        } on _StaleDestination {
          rethrow;
        } catch (_) {
          // Preserve the primary SSH error when fallback also fails.
        }
        rethrow;
      }
  }
}

/// Whether [inner] names somewhere at or under [outer], on the same filesystem.
///
/// Two refs on different ends are never inside one another however their paths
/// compare: `/etc` on this device and `/etc` on a server are two directories
/// that happen to be spelled the same.
bool _isInside(FileRef inner, FileRef outer) {
  if (!sameFileSystem(inner, outer)) return false;

  String normalize(String path) {
    final slashed = path.replaceAll(r'\', '/');
    return slashed.endsWith('/') && slashed.length > 1
        ? slashed.substring(0, slashed.length - 1)
        : slashed;
  }

  final parent = normalize(outer.path);
  final child = normalize(inner.path);
  if (child == parent) return true;
  // The separator matters: `/data2` is not inside `/data`.
  return child.startsWith(parent == '/' ? '/' : '$parent/');
}

/// Ask once where every one of [sources] (files, not directories) should go,
/// and queue them all.
///
/// Answers each transfer's end — whether it finished — or null when nothing
/// was queued because the user backed out of a question.
Future<List<Future<bool>>?> sendFilesTo(
  BuildContext context,
  WidgetRef ref, {
  required List<FileRef> sources,
}) async {
  if (sources.isEmpty) return const [];
  final chosen = await _askDestination(context, ref);
  if (chosen == null || !context.mounted) return null;

  final queue = ref.read(fileTransferProvider.notifier);
  final pairs = <({FileRef source, FileRef destination})>[];
  for (final source in sources) {
    final destination = _destinationOf(ref, chosen, source);
    if (destination == null) {
      _last = null;
      Toast.error(libL10n.fail);
      return null;
    }
    if (_canSend(source, destination, isDir: false)) {
      pairs.add((source: source, destination: destination));
    }
  }
  if (pairs.isEmpty) return const [];
  final validPairs = <({FileRef source, FileRef destination})>[];
  final settledResult = await _settleTakenAt(
    context,
    ref,
    pairs.first.destination,
    [
      for (final p in pairs)
        (name: p.source.name, isDir: false, path: p.destination.path),
    ],
    allowTransportFallback: chosen.transport == null,
    filterItems: (resolvedTemplate) {
      validPairs.clear();
      final seenPaths = <String>{};
      final filtered = <OutgoingEntry>[];
      for (final (:source, :destination) in pairs) {
        final resolvedDest = _applyResolvedTransport(
          destination,
          resolvedTemplate,
        );
        if (!_canSend(source, resolvedDest, isDir: false)) continue;
        // Two incoming files sharing the same basename cannot both land at the
        // same destination path without clobbering each other; report the
        // collision explicitly instead of silently overwriting a map entry.
        if (!seenPaths.add(resolvedDest.path)) {
          Toast.error(l10n.nameAlreadyExistsFmt(source.name));
          continue;
        }
        validPairs.add((source: source, destination: resolvedDest));
        filtered.add(
          (name: source.name, isDir: false, path: resolvedDest.path),
        );
      }
      return filtered;
    },
  );
  if (settledResult == null || !context.mounted) return null;
  final settled = settledResult.settled;

  final ids = <int>[];
  final ends = <Future<bool>>[];
  for (final (:source, destination: resolvedDestination) in validPairs) {
    if (!settled.go.contains(resolvedDestination.path)) continue;
    final pinnedDest = _applyResolvedTransport(
      resolvedDestination,
      settledResult.resolvedRef,
    );
    final end = Completer<bool>();
    ids.add(
      queue.add(
        FileTransfer(
          from: source,
          to: pinnedDest,
          replace: settled.replacing.containsKey(pinnedDest.path),
          approved: settled.replacing[pinnedDest.path],
        ),
        completer: end,
      ),
    );
    ends.add(end.future);
  }
  if (context.mounted) await announceQueued(context, ref, ids);
  return ends;
}

/// Where the last send went, so a batch asks once rather than once per file.
///
/// Deliberately not remembered across a batch's end: "the same place as last
/// time" is a guess, and a guess about where a file lands is the wrong thing
/// to be confident about.
_Destination? _last;

class _Destination {
  const _Destination(
    this.place,
    this.dir, {
    this.transport,
    this.monitorNodeId,
    this.monitorRouteSignature,
  });
  final _Place place;
  final String dir;

  /// The transport the user actually browsed when picking [dir], or null for
  /// local device destinations.
  final ServerTransport? transport;

  /// The exact Monitor route node ID that answered while picking [dir], if
  /// browsed over Monitor.
  final String? monitorNodeId;

  /// Canonical route-chain signature of [monitorNodeId] when picked, so
  /// in-place URL/hop edits invalidate remembered-destination reuse.
  final String? monitorRouteSignature;
}

/// Somewhere files can be put.
sealed class _Place {
  const _Place();
}

final class _Device extends _Place {
  const _Device();
}

final class _Server extends _Place {
  const _Server(this.spiId);
  final String spiId;
}

/// This device, or one of the servers that can carry files.
///
/// A picker rather than the file tab's own list, because this is a question
/// about one file and answering it should not disturb what is open.
Future<_Place?> _pickPlace(BuildContext context) async {
  final pick = await pickServerOr<_Place>(
    context,
    title: libL10n.select,
    where: canTransferTo,
    extras: [
      ServerPickerExtra(
        icon: Icons.smartphone,
        title: libL10n.device,
        value: const _Device(),
      ),
    ],
  );
  return switch (pick) {
    null => null,
    PickedServer(:final spi) => _Server(spi.id),
    PickedExtra(:final value) => value,
  };
}

/// Which directory there, in that place's own browser, paired with the
/// transport, answering Monitor node, and route-chain signature that served it.
Future<
  ({
    String dir,
    ServerTransport? transport,
    String? monitorNodeId,
    String? monitorRouteSignature,
  })?
>
_pickDir(
  BuildContext context,
  WidgetRef ref,
  _Place place,
) async {
  switch (place) {
    case _Device():
      final dir = await AppRoutes.openLocalFiles(
        context,
        const LocalFilePageArgs(isPickDir: true),
      );
      return dir == null
          ? null
          : (
              dir: dir,
              transport: null,
              monitorNodeId: null,
              monitorRouteSignature: null,
            );
    // The resolving page, not the SFTP one: a destination reached through its
    // agent's file API is still a place a file can be sent to.
    case _Server(:final spiId):
      final spi = ref.read(serversProvider).servers[spiId];
      if (spi == null) return null;
      ServerTransport? pickedTransport;
      String? pickedMonitorPath;
      String? pickedMonitorNodeId;
      String? pickedMonitorSig;
      final dir = await AppRoutes.openServerFiles(
        context,
        ServerFilePage.observeMonitorNode(
          ServerFilePageArgs(
            spi: spi,
            isSelect: true,
            onTransportChanged: (t) => pickedTransport = t,
          ),
          (path, nodeId, sig) {
            pickedMonitorPath = path;
            pickedMonitorNodeId = nodeId;
            pickedMonitorSig = sig;
          },
        ),
      );
      if (dir == null) return null;
      if (pickedTransport == ServerTransport.monitorHttp) {
        final hasConfirmedListing =
            pickedMonitorPath == dir &&
            pickedMonitorNodeId != null &&
            pickedMonitorSig != null;
        if (!hasConfirmedListing) {
          Toast.error(libL10n.fail);
          return null;
        }
        return (
          dir: dir,
          transport: pickedTransport,
          monitorNodeId: pickedMonitorNodeId,
          monitorRouteSignature: pickedMonitorSig,
        );
      }
      return (
        dir: dir,
        transport: pickedTransport,
        monitorNodeId: null,
        monitorRouteSignature: null,
      );
  }
}

/// How to name a path on [spi], by whichever way its files are reached.
///
/// One place, so the browser and the transfer engine cannot disagree about
/// what a server's files are — a file browsed over SFTP and then sent over the
/// agent's API would be two different filesystems on hosts where the roots do
/// not line up.
FileRef serverFileRef(WidgetRef ref, Spi spi, String path) {
  if (SpiRouteQuery.isLocalServer(spi)) return LocalFileRef(path);
  final server = ref.read(serverProvider(spi.id));
  if (serverFilesUseAgent(
    spi,
    server.agentAccess,
    activeTransport: server.activeTransport,
  )) {
    return MonitorFileRef.forServer(spi, path);
  }
  return server.capabilities.byteStream
      ? SshFileRef.forServer(spi, path)
      : MonitorFileRef.forServer(spi, path);
}

/// Whether a server's files can be reached at all.
///
/// The same question the file tab asks before listing a server, asked here so
/// a destination that could never be written to is not offered.
///
/// Takes a [ref] because the answer is partly the agent's: a monitor server's
/// file API is a grant it reports on `/capabilities`, and building the
/// capabilities without it defaults every agent to "grants nothing" — which
/// silently hid every monitor-backed server from the picker, the rail and this
/// list, and made the file API unreachable from the app entirely.
bool canTransferTo(WidgetRef ref, Spi spi) => ref.watch(
  serverProvider(spi.id).select((state) => state.capabilities.files),
);
