import 'dart:async';

import 'package:dio/dio.dart' show CancelToken;

import 'package:server_box/core/monitor/http.dart';
import 'package:server_box/core/route/connection.dart';
import 'package:server_box/core/route/route_dial_service.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/file/file_backend.dart';
import 'package:server_box/data/model/file/file_ref.dart';
import 'package:server_box/data/model/route/route_graph.dart';
import 'package:server_box/data/model/server/monitor/monitor_capabilities.dart';
import 'package:server_box/data/model/server/monitor/monitor_http_credential.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';

/// [FileBackend] over a `monitor` agent's `/api/v1/fs/*`.
///
/// The third implementation, and the one that exists for the narrowest case: a
/// server running the agent whose sshd this app cannot reach at all. Anywhere
/// sshd *is* reachable — directly, or relayed through the agent's own tunnel —
/// SFTP already works end to end and is the better answer, because the agent
/// in the middle cannot read it.
///
/// Confinement lives on the agent, not here. It resolves every path against
/// the roots its operator named and refuses anything outside them. This class
/// does not sanitise paths and must not start: two ends with their own opinion
/// about what a path means is how they stop agreeing, and the one that matters
/// is the end holding the filesystem.
class MonitorFileBackend implements FileBackend {
  /// Route-backed file backend sharing the server's pooled [RouteMonitorLease]
  /// via [RouteMonitorHolder] (supports multi-URL and `via`-hop Monitor routes
  /// and automatic failover after transport errors) (#2107 PR 4).
  ///
  /// When [graph] is supplied, dialing uses that frozen [RouteGraph] snapshot
  /// rather than live `Stores` so inline transfers stay bound to the exact
  /// approved route and Tailscale account captured at queue time.
  MonitorFileBackend.forServer(
    Spi spi, {
    RouteGraph? graph,
    Map<String, String>? privateKeysByKeyId,
    String? Function()? preferNodeId,
    String? onlyNodeId,
    this._permissions = false,
  }) : _spi = spi,
       _graph = graph,
       _holder = RouteMonitorHolder(
         (cancel) => RouteDialService.acquireMonitor(
           spi,
           graph: graph,
           privateKeysByKeyId: privateKeysByKeyId,
           preferNodeId: preferNodeId?.call(),
           onlyNodeId: onlyNodeId,
           cancel: cancel,
         ),
       ),
       _connection = null,
       _pinnedClient = null,
       _pinnedNodeId = null,
       _pinnedGraph = null,
       _onTransportError = null,
       _legacyLease = null;

  /// Route-backed file backend dialing from [ref]'s captured [RouteGraph]
  /// snapshot (and optional [MonitorFileRef.pinnedNodeId]), keeping inline
  /// transfer execution consistent with account-deletion checks and approval.
  factory MonitorFileBackend.forRef(
    MonitorFileRef ref, {
    bool permissions = false,
  }) => MonitorFileBackend.forServer(
    ref.spi,
    graph: ref.effectiveRouteGraph,
    privateKeysByKeyId: ref.privateKeysByKeyId,
    onlyNodeId: ref.pinnedNodeId,
    permissions: permissions,
  );

  /// File backend backed by a pre-dialed route [MonitorConnection] (used in
  /// worker isolates dialed via `RouteDialService.dialGraph`) (#2107 PR 4).
  MonitorFileBackend.fromConnection(
    MonitorConnection connection, {
    this._permissions = false,
  }) : _spi = null,
       _graph = null,
       _holder = null,
       _connection = connection,
       _pinnedClient = null,
       _pinnedNodeId = null,
       _pinnedGraph = null,
       _onTransportError = null,
       _legacyLease = null;

  MonitorFileBackend._pinned(
    this._pinnedClient,
    this._spi,
    this._onTransportError, {
    required String? nodeId,
    required RouteGraph? graph,
    required this._permissions,
  }) : _graph = graph,
       _holder = null,
       _connection = null,
       _pinnedNodeId = nodeId,
       _pinnedGraph = graph,
       _legacyLease = null;

  /// Legacy credential-backed constructor kept for unit tests exercising
  /// direct `MonitorHttpCredential` fixtures.
  // TODO(#2107): remove once monitor_file_backend_test migrates to route nodes.
  MonitorFileBackend(
    MonitorHttpCredential monitor, {
    this._permissions = false,
    TailscaleAccount? tailscaleAccount,
    String? tailscaleStateRoot,
  }) : _spi = null,
       _graph = null,
       _holder = null,
       _connection = null,
       _pinnedClient = null,
       _pinnedNodeId = null,
       _pinnedGraph = null,
       _onTransportError = null,
       _legacyLease = MonitorClientLease(
         monitor,
         tailscaleAccount: tailscaleAccount,
         tailscaleStateRoot: tailscaleStateRoot,
       );

  final Spi? _spi;
  final RouteGraph? _graph;
  final RouteMonitorHolder? _holder;
  final MonitorConnection? _connection;
  final MonitorHttpClient? _pinnedClient;
  final String? _pinnedNodeId;
  final RouteGraph? _pinnedGraph;
  final void Function()? _onTransportError;
  final MonitorClientLease? _legacyLease;
  final bool _permissions;
  bool _closed = false;

  /// The server associated with this route-backed backend, if any.
  Spi? get serverSpi => _spi;

  /// The Monitor route node currently held by this backend, if any.
  String? get activeNodeId =>
      _pinnedNodeId ??
      _holder?.currentLease?.route.nodeId ??
      _connection?.route.nodeId;

  /// The frozen [RouteGraph] snapshot captured when this backend's current
  /// Monitor lease was dialed (or passed explicitly), if available.
  RouteGraph? get activeRouteGraph =>
      _pinnedGraph ??
      _graph ??
      _holder?.currentLease?.connection.dialedGraph ??
      _connection?.dialedGraph;

  /// Canonical signature of [activeNodeId]'s full route chain inside
  /// [activeRouteGraph], used to detect in-place node edits during approval.
  String? get activeRouteSignature {
    final nodeId = activeNodeId;
    final graph = activeRouteGraph;
    if (nodeId == null || graph == null) return null;
    return RouteDialService.routeChainSignatureFor(graph, nodeId);
  }

  /// Ends this backend's transfers at [close]: the session is shared, so
  /// closing the lease alone leaves another holder's client carrying them.
  final _cancel = CancelToken();

  /// Active child cancel tokens created by [runPinned], removed on completion
  /// so repeated `runPinned` calls never retain closed closures on `_cancel`.
  final _pinnedCancels = <CancelToken>{};

  Future<T> _run<T>(Future<T> Function(MonitorHttpClient client) action) async {
    if (_holder case final holder?) return holder.run(action);
    if (_connection case final conn?) return action(conn.client);
    if (_pinnedClient case final client?) {
      try {
        return await action(client);
      } catch (e) {
        if (RouteDialService.isMonitorTransportError(e)) {
          _onTransportError?.call();
        }
        rethrow;
      }
    }
    return action(_legacyLease!.client);
  }

  /// Runs [action] against a single pinned [MonitorFileBackend] bound to the
  /// currently acquired Monitor client so multi-step operations (such as
  /// directory replacement and rollback) never split across different agents.
  Future<T> runPinned<T>(
    Future<T> Function(MonitorFileBackend pinned) action,
  ) async {
    final holder = _holder;
    if (holder == null) return action(this);
    // Retain an independent lease on the exact acquired pool entry so a
    // concurrent network change or failover on this holder cannot dispose
    // the client before `action` and its cleanup finish.
    final retained = await holder.retainCurrent();
    final snapshot =
        _graph ??
        retained.connection.dialedGraph ??
        (_spi == null ? null : RouteDialService.snapshotGraph(_spi));
    final pinned = MonitorFileBackend._pinned(
      retained.client,
      _spi,
      retained.invalidate,
      nodeId: retained.route.nodeId,
      graph: snapshot,
      permissions: _permissions,
    );
    if (_cancel.isCancelled) {
      pinned._cancel.cancel();
    } else {
      _pinnedCancels.add(pinned._cancel);
    }
    try {
      return await action(pinned);
    } catch (e) {
      if (RouteDialService.isMonitorTransportError(e)) retained.invalidate();
      rethrow;
    } finally {
      _pinnedCancels.remove(pinned._cancel);
      if (!pinned._cancel.isCancelled) pinned._cancel.cancel();
      retained.release();
    }
  }

  @override
  FileBackendTraits get traits => FileBackendTraits(
    permissions: _permissions,
    symlinks: true,
    // The agent canonicalises every path it is asked to `stat`.
    statFollowsLinks: true,
    // Nowhere to escalate to. The agent runs as one account and offers no way
    // to ask for another; what it will not do, it will not do.
    sudoFallback: false,
  );

  /// The agent's own answer, cached for the life of this backend.
  ///
  /// Cached because it is read where a listing has just failed, which is where
  /// a second round trip is least welcome, and because it cannot change under a
  /// running agent — the roots are resolved once at its startup.
  ///
  /// A failure is *not* cached. This is read from an error view whose other
  /// button is "retry", and a remembered failure would make that button unable
  /// to fix anything for the life of the tab.
  @override
  Future<List<String>> reachableRoots() => _run((c) {
    if (identical(_rootsClient, c) && _roots != null) {
      return _roots!;
    }
    _rootsClient = c;
    late final Future<List<String>> future;
    future = c.fsRoots().onError((Object e, StackTrace s) {
      if (identical(_roots, future)) {
        _roots = null;
        _rootsClient = null;
      }
      Error.throwWithStackTrace(e, s);
    });
    return _roots = future;
  });

  MonitorHttpClient? _rootsClient;
  Future<List<String>>? _roots;

  @override
  Future<List<FileEntry>> list(String path) async {
    final entries = await _run((c) => c.fsList(path));
    return [for (final e in entries) e.entry];
  }

  /// Note: the agent's `/api/v1/fs/stat` always canonicalizes paths through
  /// `FsRoots` to enforce root confinement, so symlinks are always resolved.
  @override
  Future<FileEntry?> stat(String path, {bool followLinks = false}) async {
    final entry = await _run((c) => c.fsStat(path));
    return entry?.entry;
  }

  @override
  Future<String> resolvePath(String path) async => path;

  @override
  FileBackend withoutEscalation() => this;

  @override
  Future<void> mkdir(String path) => _run((c) => c.fsMkdir(path));

  @override
  Future<void> remove(String path, {bool recursive = false}) =>
      _run((c) => c.fsRemove(path, recursive: recursive));

  @override
  Future<void> rename(String from, String to, {bool replace = true}) =>
      replace
      ? _run((c) => c.fsRename(from, to))
      : isCaseOnlyRename(from, to)
      ? renameCaseOnly(this, from, to)
      : _withoutReplacing(
          to,
          (client, noReplace) => client.fsRename(from, to, noReplace: noReplace),
        );

  /// [commit] refusing an occupied [path]: by the agent in the same step when
  /// it lists `fs_no_replace`. An older one ignores the field, so [path] is
  /// checked first: a partial guard, since a name taken between the check and
  /// the commit is still replaced.
  ///
  /// Asked of the agent before every commit rather than remembered: the agent
  /// behind this session may be replaced by an older one, which would take
  /// the field it does not know as a plain replacing commit.
  Future<void> _withoutReplacing(
    String path,
    Future<void> Function(MonitorHttpClient client, bool noReplace) commit,
  ) => _run((client) async {
    final caps = await client.capabilities();
    if (!caps.features.contains(MonitorFeature.fsNoReplace)) {
      // TODO: remove once every supported agent lists `fs_no_replace`.
      // A name the agent keeps out of its listings (its own staging names)
      // cannot be checked, so it is refused outright.
      final (parent, name) = splitFilePath(path);
      if (name.contains(_agentStagingMark)) {
        throw DestinationExistsException(path);
      }
      // `stat` resolves links and answers in the filesystem's own case
      // rules; the parent's listing is what still names a dangling link.
      // Check both against the same pinned `client` that will run `commit`.
      if (await client.fsStat(path) != null) {
        throw DestinationExistsException(path);
      }
      for (final entry in await client.fsList(parent)) {
        if (entry.entry.name == name) {
          throw DestinationExistsException(path);
        }
      }
      await commit(client, false);
      return;
    }
    try {
      await commit(client, true);
    } on MonitorHttpErr catch (e) {
      if (e.type == MonitorHttpErrType.conflict) {
        throw DestinationExistsException(path);
      }
      rethrow;
    }
  });

  /// What the agent names a write in progress (`STAGING_MARK` in
  /// `monitor/src/api/fs.rs`), which its listings leave out.
  static const _agentStagingMark = '.sbm-part-';

  @override
  Future<void> chmod(String path, int mode) {
    if (!_permissions) {
      throw UnsupportedError('This Monitor does not expose file permissions');
    }
    return _run((c) => c.fsChmod(path, mode));
  }

  @override
  Stream<List<int>> read(String path, {int offset = 0}) async* {
    try {
      final stream = await _run(
        (c) => c.fsRead(path, offset: offset, cancel: _cancel),
      );
      await for (final chunk in stream) {
        yield chunk;
      }
    } catch (e) {
      if (RouteDialService.isMonitorTransportError(e)) {
        _onTransportError?.call();
      }
      rethrow;
    }
  }

  @override
  Future<void> write(
    String path,
    Stream<List<int>> Function() open, {
    int? size,
    // Never called: the staging happens inside the agent, under a name this
    // side is not told and could not delete anyway.
    void Function(String staging)? onStaging,
    // Never called either: the agent answers a version, not the staged file's
    // metadata; [writeIfUnchanged] is how an edit keeps its baseline here.
    void Function(FileEntry entry)? onWrittenEntry,
    bool replace = true,
  }) {
    // Atomic on the agent's side: it stages beside the destination and
    // renames, which is the same contract the other two backends keep and the
    // reason this one does not have to stage anything itself.
    Future<void> commit(MonitorHttpClient client, bool noReplace) =>
        client.fsWrite(
          path,
          open,
          size: size,
          noReplace: noReplace,
          cancel: _cancel,
        );
    return replace
        ? _run((c) => commit(c, false))
        : _withoutReplacing(path, commit);
  }

  /// The agent's `version` of [path], which [writeIfUnchanged] compares
  /// against. Null where it reports none: a link, or an agent older than it.
  Future<String?> versionOf(String path) async =>
      (await _run((c) => c.fsStat(path)))?.version;

  /// [bytes] to [path], unless the file has changed from [version]: then it
  /// throws [MonitorHttpErrType.modified]. A null [version] always writes.
  ///
  /// Answers the version the write left, for the next one to name. From the
  /// write itself where the agent says, which is the only answer no other
  /// writer can slip in front of; asked afterwards from one that does not.
  Future<String?> writeIfUnchanged(
    String path,
    List<int> bytes,
    String? version,
  ) async {
    final left = await _run(
      (c) => c.fsWrite(
        path,
        () => Stream.value(bytes),
        size: bytes.length,
        ifVersion: version,
        cancel: _cancel,
      ),
    );
    return left ?? await versionOf(path);
  }

  /// Closes the HTTP session / releases the route lease.
  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _cancel.cancel();
    for (final child in _pinnedCancels.toList()) {
      if (!child.isCancelled) child.cancel();
    }
    _pinnedCancels.clear();
    _holder?.release();
    _connection?.release();
    _legacyLease?.release();
  }
}
