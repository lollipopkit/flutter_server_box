import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/route/dial_cancel.dart';
import 'package:server_box/core/route/route_dial_service.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/ssh/host_keys.dart';
import 'package:server_box/core/ssh/identities.dart';
import 'package:server_box/core/ssh/key_unlock.dart';
import 'package:server_box/core/ssh/noninteractive.dart';
import 'package:server_box/core/tailscale/manager.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/route_graph.dart';
import 'package:server_box/data/model/server/host_cert_authority.dart';
import 'package:server_box/data/model/server/monitor/monitor_http_credential.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/model/server/ssh_proxy.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/stores.dart';

/// One end of a transfer: somewhere files live, and a path in it.
///
/// Serializable, because a transfer runs in an isolate and a live `SSHClient`
/// does not cross one. What travels is everything needed to *build* the
/// backend on the other side, which is why [SshFileRef] carries a whole
/// credential bundle rather than a connection.
///
/// The counterpart of `FileBackend`: that one is a connection somebody already
/// has, this one is a description of how to get it.
sealed class FileRef {
  const FileRef();

  String get path;

  /// The last component. What a transfer list calls the job.
  String get name {
    final trimmed = this is LocalFileRef
        ? normalizeLocalPath(path)
        : _trimPosixTrailing(path);
    // The root has no last component but is still somewhere; without this it
    // would name itself the empty string.
    if (trimmed == '/') return '/';
    final slash = trimmed.lastIndexOf('/');
    return slash < 0 ? trimmed : trimmed.substring(slash + 1);
  }

  /// A path inside this one, for naming a destination after its source.
  FileRef child(String name);
}

/// This device.
final class LocalFileRef extends FileRef {
  const LocalFileRef(this.path);

  @override
  final String path;

  /// Normalized path for equality and [child]: on Windows, `\` is folded to `/`
  /// so a ref built with `Pfs.seperator` and one built by [child] (`/`) read as
  /// the same place; on POSIX, `\` is a valid filename character and stays
  /// unchanged.
  String get _normalizedPath => normalizeLocalPath(path);

  @override
  LocalFileRef child(String name) {
    final dir = _normalizedPath;
    return LocalFileRef(dir.endsWith('/') ? '$dir$name' : '$dir/$name');
  }

  @override
  bool operator ==(Object other) =>
      other is LocalFileRef && other._normalizedPath == _normalizedPath;

  @override
  int get hashCode => Object.hash(LocalFileRef, _normalizedPath);

  @override
  String toString() => 'LocalFileRef($path)';
}

/// A local path as it compares: on Windows `\` is folded to `/`, while on
/// POSIX platforms `\` is preserved as a literal filename character. Duplicate
/// `/` are collapsed and trailing `/` stripped — except the root `/`.
@visibleForTesting
String normalizeLocalPath(String path, {bool? windows}) {
  var out = (windows ?? isWindows) ? path.replaceAll(r'\', '/') : path;
  while (out.contains('//')) {
    out = out.replaceAll('//', '/');
  }
  if (out.length > 1 && out.endsWith('/')) {
    out = out.substring(0, out.length - 1);
  }
  return out;
}

String _trimPosixTrailing(String dir) {
  var base = dir;
  while (base.length > 1 && base.endsWith('/')) {
    base = base.substring(0, base.length - 1);
  }
  return base;
}

String _joinPosixChild(String dir, String name) {
  final base = _trimPosixTrailing(dir);
  return base.endsWith('/') ? '$base$name' : '$base/$name';
}

/// A server, over its SSH connection.
///
/// Which protocol runs on top of that connection — SFTP or `scp` — is the
/// server's own answer and travels inside [creds], so this is one kind of end
/// and not two. A transfer that had to be told is a transfer that could be told
/// something the server disagrees with.
final class SshFileRef extends FileRef {
  const SshFileRef({required this.creds, required this.path});

  /// Built from a server the app knows about, resolving its keys now, on the
  /// isolate that has the stores.
  factory SshFileRef.forServer(Spi spi, String path) =>
      SshFileRef(creds: SshTransferCreds.forServer(spi), path: path);

  final SshTransferCreds creds;

  @override
  final String path;

  Spi get spi => creds.spi;

  /// What this server said it speaks. SFTP for a server carrying no SSH
  /// credential at all, which cannot happen for a ref that exists — the
  /// fallback is there so callers need no `?`.
  SshFileTransport get transport =>
      spi.sshUsage?.fileTransport ?? SshFileTransport.sftp;

  /// Always `/`: the far side is a Linux-like system, whatever this device is.
  /// A root (`/`) joining a name is the name inside the root, not a doubled
  /// slash — same answer [BrowsePath.join] gives a browser.
  @override
  SshFileRef child(String name) =>
      SshFileRef(creds: creds, path: _joinPosixChild(path, name));

  // Compare the full [Spi] plus the captured route endpoint key, not just the
  // server id: a queued transfer names where it is going, and an id outlives
  // an edit that moved a route's host, hop, or credential somewhere else.
  @override
  bool operator ==(Object other) =>
      other is SshFileRef &&
      other.path == path &&
      other.spi == spi &&
      other.creds.routeGraph?.endpointKey == creds.routeGraph?.endpointKey;

  @override
  int get hashCode =>
      Object.hash(SshFileRef, spi, path, creds.routeGraph?.endpointKey);

  @override
  String toString() => 'SshFileRef(${spi.id}:$path)';
}

/// A server, through its `monitor` agent's file API.
///
/// Carries the credential rather than a client, for the same reason
/// [SshFileRef] carries one — except that this one need not cross an isolate
/// at all: the agent is reached over HTTPS, whose crypto is native rather than
/// pure Dart, so a transfer with this at either end does not peg the UI
/// thread the way an SSH one would.
/// Prepared Tailscale credentials and state root carried across isolates for
/// [MonitorFileRef] transfers.
final class MonitorTransferTailscale {
  MonitorTransferTailscale({required this.account, this.stateRoot});

  final TailscaleAccount account;
  String? stateRoot;

  Future<void> prepare() async {
    stateRoot ??= await TailscaleManager.shared.stateRootDir();
  }
}

/// Mutable isolate-preparation holder for [MonitorFileRef] (e.g. Tailscale
/// state root and unlocked SSH jump keys resolved on the main isolate before
/// crossing to a worker).
final class MonitorTransferState {
  MonitorTransferState({
    this.tailscaleStateRoot,
    this.privateKeysByKeyId,
    this.preparedRouteGraph,
  });

  String? tailscaleStateRoot;
  Map<String, String>? privateKeysByKeyId;
  RouteGraph? preparedRouteGraph;
}

/// Tailscale account IDs referenced by enabled routes in [graph] whose
/// destination matches [kind] (optionally restricted to [onlyNodeId]).
Set<String> tailscaleAccountIdsForRouteKind(
  RouteGraph graph,
  NodeKind kind, {
  String? onlyNodeId,
}) {
  final ids = <String>{};
  for (final r in graph.routes) {
    if (!r.enabled) continue;
    if (onlyNodeId != null && r.nodeId != onlyNodeId) continue;
    final dest = graph.nodes[r.nodeId];
    if (dest == null || dest.kind != kind) continue;
    final visited = <String>{};
    Node? cur = dest;
    while (cur != null && visited.add(cur.id)) {
      if (cur is TailscaleNode) {
        final trimmed = cur.accountId.trim();
        if (trimmed.isNotEmpty) ids.add(trimmed);
      }
      cur = cur.via == null ? null : graph.nodes[cur.via!];
    }
  }
  return ids;
}

final class MonitorFileRef extends FileRef {
  MonitorFileRef({
    required this.spi,
    this.monitor,
    required this.path,
    this.routeGraph,
    this.dialMode,
    this.tailscale,
    this.hostCertAuthorities = const [],
    this.pinnedNodeId,
    MonitorTransferState? transferState,
  }) : _transferState = transferState ?? MonitorTransferState();

  /// Captures [spi]'s Monitor routes into an isolate-safe [RouteGraph]
  /// snapshot (#2107 PR 4).
  factory MonitorFileRef.forServer(
    Spi spi,
    String path, {
    String? pinnedNodeId,
  }) {
    if (!SpiRouteQuery.hasEnabledKind(spi, NodeKind.monitor)) {
      throw StateError('${spi.name} has no Monitor to browse');
    }
    final graph = RouteDialService.snapshotGraph(spi);
    return MonitorFileRef.fromGraph(
      spi,
      path,
      routeGraph: graph,
      pinnedNodeId: pinnedNodeId,
    );
  }

  /// Builds a [MonitorFileRef] directly from an already-captured [RouteGraph]
  /// snapshot without requiring live Monitor routes to still be enabled on
  /// [spi] (e.g. downloading a large file from an already-open viewer).
  factory MonitorFileRef.fromGraph(
    Spi spi,
    String path, {
    required RouteGraph routeGraph,
    String? pinnedNodeId,
  }) {
    final mode = RouteDialService.resolveDialMode(null, routeGraph.dialMode);
    final monitorTsIds = tailscaleAccountIdsForRouteKind(
      routeGraph,
      NodeKind.monitor,
      onlyNodeId: pinnedNodeId,
    );
    final tsAccount = monitorTsIds.isEmpty
        ? null
        : routeGraph.tailscaleAccounts[monitorTsIds.first];
    final hostCAs = loadHostCertAuthorities();
    return MonitorFileRef(
      spi: spi,
      path: path,
      routeGraph: routeGraph,
      dialMode: mode,
      tailscale: tsAccount == null
          ? null
          : MonitorTransferTailscale(account: tsAccount),
      hostCertAuthorities: hostCAs,
      pinnedNodeId: pinnedNodeId,
    );
  }

  final Spi spi;

  /// Legacy Monitor credential snapshot (kept for equality / legacy tests).
  // TODO(#2107): remove once legacy MonitorFileRef tests migrate to routes.
  final MonitorHttpCredential? monitor;

  /// Self-contained route snapshot for worker-isolate dialing via
  /// `RouteDialService.dialGraph`.
  final RouteGraph? routeGraph;

  /// Resolved dial mode captured on the main isolate.
  final DialMode? dialMode;

  final MonitorTransferTailscale? tailscale;
  final List<HostCertAuthority> hostCertAuthorities;

  /// When non-null, binds this transfer endpoint to a specific Monitor route
  /// node (e.g. the node approved during replacement preflight).
  final String? pinnedNodeId;

  final MonitorTransferState _transferState;

  String? get tailscaleStateRoot =>
      _transferState.tailscaleStateRoot ?? tailscale?.stateRoot;

  Map<String, String>? get privateKeysByKeyId =>
      _transferState.privateKeysByKeyId;

  RouteGraph? get effectiveRouteGraph =>
      _transferState.preparedRouteGraph ?? routeGraph;

  /// All Tailscale account IDs referenced by this ref's Monitor routes.
  Set<String> get tailscaleAccountIds {
    if (routeGraph case final g?) {
      return tailscaleAccountIdsForRouteKind(
        g,
        NodeKind.monitor,
        onlyNodeId: pinnedNodeId,
      );
    }
    final ids = <String>{};
    final mId = monitor?.tailscaleAccountId?.trim();
    if (mId != null && mId.isNotEmpty) ids.add(mId);
    final tId = tailscale?.account.id.trim();
    if (tId != null && tId.isNotEmpty) ids.add(tId);
    return ids;
  }

  /// Resolves the Tailscale state root and unlocks any encrypted SSH jump keys
  /// along Monitor routes on the main isolate before sending this ref across to
  /// a background transfer worker.
  Future<void> prepareForIsolate({DialCancel? cancel}) async {
    if (cancel?.isCancelled == true) return;
    final hasTs =
        tailscaleAccountIds.isNotEmpty || tailscale != null;
    if (hasTs) {
      _transferState.tailscaleStateRoot ??=
          await TailscaleManager.shared.stateRootDir();
      if (cancel?.isCancelled == true) return;
      await tailscale?.prepare();
      if (cancel?.isCancelled == true) return;
    }
    final graph = routeGraph;
    if (graph == null) return;
    final enabledMonitorDests = <MonitorNode>[
      for (final r in graph.routes)
        if (r.enabled && (pinnedNodeId == null || r.nodeId == pinnedNodeId))
          if (graph.nodes[r.nodeId] case final MonitorNode dest) dest,
    ];
    final singleEnabledMonitorRoute = enabledMonitorDests.length == 1;
    final mergedKeys = <String, String>{};
    final primaryRefs = <String>{};
    var sawFirstMonitor = false;
    var primaryHopHasFallback = false;
    for (final dest in enabledMonitorDests) {
      final isPrimary = !sawFirstMonitor;
      sawFirstMonitor = true;
      final visited = <String>{dest.id};
      Node? cur = dest.via == null ? null : graph.nodes[dest.via!];
      while (cur != null && visited.add(cur.id)) {
        if (cur is SshNode) {
          SshTransferCreds._preloadNodeKeys(
            cur,
            graph,
            graph.serverNames,
            into: mergedKeys,
            primaryRefs: isPrimary ? primaryRefs : null,
          );
          if (isPrimary) {
            final cred = graph.credentials[cur.credentialId];
            if (cred is route.SshCredential &&
                (cred.pwd?.isNotEmpty == true || cred.identityAgent != null)) {
              primaryHopHasFallback = true;
            }
          }
        }
        cur = cur.via == null ? null : graph.nodes[cur.via!];
      }
    }
    if (mergedKeys.isEmpty) return;
    final removedRefs = <String>{};
    final totalPrimary = mergedKeys.keys.where(primaryRefs.contains).length;
    Object? lastUnlockError;
    for (final ref in mergedKeys.keys.toList()) {
      if (cancel?.isCancelled == true) return;
      final pem = mergedKeys[ref]!;
      if (!PrivateKeyUnlock.isLocked(pem)) continue;
      final isPrimaryKey = primaryRefs.contains(ref);
      try {
        mergedKeys[ref] = await PrivateKeyUnlock.open(
          pem,
          cacheKey: ref,
          keyName: privateKeyDisplayName(ref),
          unattended: isPrimaryKey ? null : NonInteractiveSsh(),
          cancel: cancel,
        );
      } on SshInteractionRequired {
        mergedKeys.remove(ref);
        removedRefs.add(ref);
      } on SSHErr catch (e, s) {
        if (PrivateKeyUnlock.isCancelled(e) ||
            (singleEnabledMonitorRoute &&
                isPrimaryKey &&
                totalPrimary == 1 &&
                !primaryHopHasFallback)) {
          rethrow;
        }
        if (isPrimaryKey) lastUnlockError ??= e;
        mergedKeys.remove(ref);
        removedRefs.add(ref);
        Loggers.app.warning(
          'Skipping locked Monitor route SSH hop key ${privateKeyDisplayName(ref)}',
          e,
          s,
        );
      }
    }
    if (cancel?.isCancelled == true) return;
    _transferState.privateKeysByKeyId = mergedKeys;
    if (removedRefs.isNotEmpty) {
      _transferState.preparedRouteGraph = graph.copyWith(
        privateKeys: {
          for (final e in graph.privateKeys.entries)
            if (!removedRefs.contains(SshCredential.keyRefForId(e.key)))
              e.key: e.value,
        },
      );
    }
    final remainingPrimary = mergedKeys.keys.where(primaryRefs.contains).length;
    if (singleEnabledMonitorRoute &&
        remainingPrimary == 0 &&
        !primaryHopHasFallback &&
        lastUnlockError != null) {
      throw lastUnlockError;
    }
  }

  @override
  final String path;

  /// Returns a copy of this ref bound to [nodeId] while preserving the
  /// captured [routeGraph] snapshot (or replacing it with [routeGraph] if
  /// supplied), so approval/transfer pinning never silently reloads live
  /// store edits made after the answering node was inspected.
  MonitorFileRef withPinnedNode(String nodeId, {RouteGraph? routeGraph}) {
    final effectiveGraph = routeGraph ?? this.routeGraph;
    final graphChanged =
        routeGraph != null && !identical(routeGraph, this.routeGraph);
    MonitorTransferTailscale? pinnedTs = tailscale;
    if (effectiveGraph != null) {
      final tsIds = tailscaleAccountIdsForRouteKind(
        effectiveGraph,
        NodeKind.monitor,
        onlyNodeId: nodeId,
      );
      final tsAccount = tsIds.isEmpty
          ? null
          : effectiveGraph.tailscaleAccounts[tsIds.first];
      pinnedTs = tsAccount == null
          ? null
          : MonitorTransferTailscale(
              account: tsAccount,
              stateRoot: tailscaleStateRoot,
            );
    }
    final nextState = graphChanged
        ? MonitorTransferState(tailscaleStateRoot: tailscaleStateRoot)
        : _transferState;
    return MonitorFileRef(
      spi: spi,
      monitor: monitor,
      path: path,
      routeGraph: effectiveGraph,
      dialMode: dialMode,
      tailscale: pinnedTs,
      hostCertAuthorities: hostCertAuthorities,
      pinnedNodeId: nodeId,
      transferState: nextState,
    );
  }

  /// Always `/`: the agent describes a POSIX-shaped filesystem whatever it is
  /// running on. A root (`/`) joining a name is the name inside the root, not
  /// a doubled slash — same answer [BrowsePath.join] gives a browser.
  @override
  MonitorFileRef child(String name) => MonitorFileRef(
    spi: spi,
    monitor: monitor,
    path: _joinPosixChild(path, name),
    routeGraph: routeGraph,
    dialMode: dialMode,
    tailscale: tailscale,
    hostCertAuthorities: hostCertAuthorities,
    pinnedNodeId: pinnedNodeId,
    transferState: _transferState,
  );

  @override
  bool operator ==(Object other) =>
      other is MonitorFileRef &&
      other.path == path &&
      other.spi == spi &&
      other.monitor == monitor &&
      other.pinnedNodeId == pinnedNodeId &&
      other.routeGraph?.endpointKey == routeGraph?.endpointKey;

  @override
  int get hashCode => Object.hash(
    MonitorFileRef,
    spi,
    monitor,
    path,
    pinnedNodeId,
    routeGraph?.endpointKey,
  );

  @override
  String toString() => 'MonitorFileRef(${spi.id}:$path)';
}

/// Everything needed to open an SSH connection somewhere else.
///
/// Read out of the stores when the transfer is queued rather than when it
/// runs, because the isolate that runs it has no stores — this is the whole
/// reason a transfer carries a bundle and not a server id.
class SshTransferCreds {
  SshTransferCreds.forServer(this.spi) {
    // Read here, where the stores are: the isolate has none to read them from.
    knownHostFingerprints = loadKnownHostFingerprints();
    hostCertAuthorities = loadHostCertAuthorities();

    // Build an isolate-safe RouteGraph snapshot for RouteDialService.dialGraph
    // (#2107 Dial layer), capturing the effective global dialMode on the main
    // isolate because worker isolates have no SettingStore.
    dialMode = RouteDialService.resolveDialMode(null, spi.dialMode);
    final serverNames = getIt.isRegistered<ServerStore>()
        ? {
            for (final s in Stores.server.fetch()) s.id: s.name,
            spi.id: spi.name,
          }
        : <String, String>{spi.id: spi.name};
    routeGraph = RouteDialService.snapshotGraph(
      spi,
      knownHostFingerprints: knownHostFingerprints ?? const {},
    );
    final graph = routeGraph!;
    // Keyed as a dial looks keys up (`route.SshCredential.keyRefsAt`), for
    // every SSH node of the enabled routes, recording which belong to the
    // primary route so `unlockKeys` asks only for those.
    final enabledSshDests = <SshNode>[
      for (final r in graph.routes)
        if (r.enabled)
          if (graph.nodes[r.nodeId] case final SshNode dest) dest,
    ];
    final singleEnabledSshRoute = enabledSshDests.length == 1;
    _singleEnabledSshRoute = singleEnabledSshRoute;
    final mergedKeys = <String, String>{};
    final primaryRefs = <String>{};
    String? primaryDestCredId;
    var sawFirstEnabledSsh = false;
    for (final dest in enabledSshDests) {
      final isPrimary = !sawFirstEnabledSsh;
      sawFirstEnabledSsh = true;
      if (isPrimary) primaryDestCredId = dest.credentialId;
      final destCred = graph.credentials[dest.credentialId];
      final destHasFallback =
          destCred is route.SshCredential &&
          (destCred.pwd?.isNotEmpty == true || destCred.identityAgent != null);
      final visited = <String>{};
      Node? cur = dest;
      while (cur != null && visited.add(cur.id)) {
        if (cur is SshNode) {
          _preloadNodeKeys(
            cur,
            graph,
            serverNames,
            into: mergedKeys,
            primaryRefs: isPrimary ? primaryRefs : null,
            throwOnMissingKey:
                singleEnabledSshRoute &&
                isPrimary &&
                identical(cur, dest) &&
                !destHasFallback,
          );
        }
        cur = cur.via == null ? null : graph.nodes[cur.via!];
      }
    }
    final primaryDestCred = primaryDestCredId == null
        ? null
        : graph.credentials[primaryDestCredId];
    if (primaryDestCred is route.SshCredential) {
      _primaryHasFallback =
          primaryDestCred.pwd?.isNotEmpty == true ||
          primaryDestCred.identityAgent != null;
    }
    if (sawFirstEnabledSsh) {
      _primaryKeyRefs = primaryRefs;
    }
    if (mergedKeys.isNotEmpty) {
      privateKeysByKeyId = mergedKeys;
    }
  }

  /// Adds [node]'s keys to [into] under the references a dial on [node]
  /// looks them up by: stored keys from the snapshot, `IdentityFile`s read
  /// here, expanded against [node] (its host, port, user, owner's name).
  static void _preloadNodeKeys(
    SshNode node,
    RouteGraph graph,
    Map<String, String> serverNames, {
    required Map<String, String> into,
    Set<String>? primaryRefs,
    bool throwOnMissingKey = false,
  }) {
    final cred = graph.credentials[node.credentialId];
    if (cred is! route.SshCredential) return;
    final refs = cred.keyRefsAt(node.id);
    primaryRefs?.addAll(refs);
    if (cred.keyIds.isNotEmpty) {
      var foundAny = false;
      for (final kid in cred.keyIds) {
        final stored = graph.privateKeys[kid];
        if (stored != null) {
          foundAny = true;
          into.putIfAbsent(SshCredential.keyRefForId(kid), () => stored.key);
        }
      }
      if (!foundAny && throwOnMissingKey) {
        throw SSHErr(
          type: SSHErrType.noPrivateKey,
          message: l10n.privateKeyNotFoundFmt(cred.keyIds.first),
        );
      }
      return;
    }
    final missing = [
      for (final path in cred.identityFiles)
        if (path.isNotEmpty &&
            !into.containsKey(
              route.SshCredential.identityFileRef(path, node.id),
            ))
          path,
    ];
    if (missing.isEmpty) return;
    final owner = node.ownerServerId;
    try {
      final read = resolvePrivateKeys(
        SshCredential(
          ip: node.host,
          port: node.port,
          user: cred.user,
          identityFiles: missing,
        ),
        originalHost: (owner == null ? null : serverNames[owner]) ??
            node.name ??
            node.host,
      );
      for (final e in read.entries) {
        // `path:<path>` from the resolver, re-keyed for this node.
        into[route.SshCredential.identityFileRef(e.key.substring(5), node.id)] =
            e.value;
      }
    } catch (e) {
      if (throwOnMissingKey) rethrow;
      Loggers.app.warning('Transfer route identity file unavailable', e);
    }
  }

  final Spi spi;
  Map<String, Spi>? jumpSpisById;
  Map<String, SshProxy>? proxiesById;
  Map<String, TailscaleAccount>? tailscaleAccountsById;
  String? tailscaleStateRoot;
  Map<String, String>? privateKeysByKeyId;

  Map<String, String>? knownHostFingerprints;

  List<HostCertAuthority>? hostCertAuthorities;

  /// Self-contained route snapshot for isolate dialing via `RouteDialService.dialGraph`.
  RouteGraph? routeGraph;

  /// Resolved dial mode captured on the main isolate (where `SettingStore` lives).
  DialMode? dialMode;

  Set<String>? _primaryKeyRefs;
  bool _primaryHasFallback = false;
  bool _singleEnabledSshRoute = true;

  /// All Tailscale account IDs referenced by this SSH transfer's enabled SSH
  /// routes.
  Set<String> get tailscaleAccountIds {
    if (routeGraph case final g?) {
      return tailscaleAccountIdsForRouteKind(g, NodeKind.ssh);
    }
    final ids = <String>{};
    for (final id in tailscaleAccountsById?.keys ?? const <String>[]) {
      final trimmed = id.trim();
      if (trimmed.isNotEmpty) ids.add(trimmed);
    }
    return ids;
  }

  /// Opens any key in this bundle that is stored encrypted.
  ///
  /// Not in the constructor, for two reasons that point the same way: asking
  /// for a passphrase is a dialog and the constructor is synchronous, and the
  /// isolate this bundle is *for* has no screen to ask on. A key that is still
  /// locked when it crosses can only fail over there, with nothing to say why.
  ///
  /// Awaited once, where the transfer starts. A key already opened this run
  /// costs nothing here.
  Future<void> unlockKeys({DialCancel? cancel}) async {
    if (cancel?.isCancelled == true) return;
    if (tailscaleAccountIds.isNotEmpty) {
      tailscaleStateRoot ??= await TailscaleManager.shared.stateRootDir();
      if (cancel?.isCancelled == true) return;
    }
    final keys = privateKeysByKeyId;
    if (keys == null) return;
    final primaryRefs = _primaryKeyRefs ?? const <String>{};
    final hasExplicitPrimaryRefs = _primaryKeyRefs != null;
    final total = hasExplicitPrimaryRefs
        ? keys.keys.where(primaryRefs.contains).length
        : keys.length;
    final hasFallback = _primaryHasFallback;
    final removedRefs = <String>{};
    Object? lastUnlockError;
    for (final ref in keys.keys.toList()) {
      if (cancel?.isCancelled == true) return;
      final pem = keys[ref]!;
      if (!PrivateKeyUnlock.isLocked(pem)) continue;
      // Without a route graph, every key in `privateKeysByKeyId` (including
      // legacy SSH jump keys) is needed for the transfer and must prompt.
      final isPrimaryKey = hasExplicitPrimaryRefs
          ? primaryRefs.contains(ref)
          : true;
      try {
        keys[ref] = await PrivateKeyUnlock.open(
          pem,
          cacheKey: ref,
          keyName: privateKeyDisplayName(ref),
          // Secondary fallback routes' encrypted keys reuse cached/vault
          // passphrases without interrupting transfer startup with prompts for
          // routes that may never be tried.
          unattended: isPrimaryKey ? null : NonInteractiveSsh(),
          cancel: cancel,
        );
      } on SshInteractionRequired {
        // Uncached encrypted key on a secondary route: leave it out so the
        // isolate skips it without failing primary transfer startup.
        keys.remove(ref);
        removedRefs.add(ref);
      } on SSHErr catch (e, s) {
        if (PrivateKeyUnlock.isCancelled(e) ||
            (_singleEnabledSshRoute &&
                isPrimaryKey &&
                total == 1 &&
                !hasFallback)) {
          rethrow;
        }
        if (isPrimaryKey) lastUnlockError ??= e;
        keys.remove(ref);
        removedRefs.add(ref);
        Loggers.app.warning(
          'Skipping locked transfer SSH key ${privateKeyDisplayName(ref)}',
          e,
          s,
        );
      }
    }
    if (cancel?.isCancelled == true) return;
    if (removedRefs.isNotEmpty && routeGraph != null) {
      final g = routeGraph!;
      routeGraph = g.copyWith(
        privateKeys: {
          for (final e in g.privateKeys.entries)
            if (!removedRefs.contains(SshCredential.keyRefForId(e.key)))
              e.key: e.value,
        },
      );
    }
    final remainingPrimaryKeys = hasExplicitPrimaryRefs
        ? keys.keys.where(primaryRefs.contains).length
        : keys.length;
    if (_singleEnabledSshRoute &&
        remainingPrimaryKeys == 0 &&
        !hasFallback &&
        lastUnlockError != null) {
      throw lastUnlockError;
    }
  }
}
