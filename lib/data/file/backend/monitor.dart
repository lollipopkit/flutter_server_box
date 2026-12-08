import 'dart:async';

import 'package:dio/dio.dart' show CancelToken;

import 'package:server_box/core/monitor/http.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/file/file_backend.dart';
import 'package:server_box/data/model/server/monitor/monitor_capabilities.dart';
import 'package:server_box/data/model/server/monitor/monitor_http_credential.dart';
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
  /// Leases the shared session for [monitor] ([MonitorClientLease]).
  MonitorFileBackend(
    MonitorHttpCredential monitor, {
    this._permissions = false,
    TailscaleAccount? tailscaleAccount,
    String? tailscaleStateRoot,
  }) : _lease = MonitorClientLease(
         monitor,
         tailscaleAccount: tailscaleAccount,
         tailscaleStateRoot: tailscaleStateRoot,
       );

  final MonitorClientLease _lease;
  final bool _permissions;
  bool _closed = false;

  /// Ends this backend's transfers at [close]: the session is shared, so
  /// closing the lease alone leaves another holder's client carrying them.
  final _cancel = CancelToken();

  MonitorHttpClient get _client => _lease.client;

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
  Future<List<String>> reachableRoots() {
    return _roots ??= _client.fsRoots().onError((Object e, StackTrace s) {
      _roots = null;
      Error.throwWithStackTrace(e, s);
    });
  }

  Future<List<String>>? _roots;

  @override
  Future<List<FileEntry>> list(String path) async {
    final entries = await _client.fsList(path);
    return [for (final e in entries) e.entry];
  }

  /// Note: the agent's `/api/v1/fs/stat` always canonicalizes paths through
  /// `FsRoots` to enforce root confinement, so symlinks are always resolved.
  @override
  Future<FileEntry?> stat(String path, {bool followLinks = false}) async {
    final entry = await _client.fsStat(path);
    return entry?.entry;
  }

  @override
  Future<String> resolvePath(String path) async => path;

  @override
  FileBackend withoutEscalation() => this;

  @override
  Future<void> mkdir(String path) => _client.fsMkdir(path);

  @override
  Future<void> remove(String path, {bool recursive = false}) =>
      _client.fsRemove(path, recursive: recursive);

  @override
  Future<void> rename(String from, String to, {bool replace = true}) =>
      replace
      ? _client.fsRename(from, to)
      : isCaseOnlyRename(from, to)
      ? renameCaseOnly(this, from, to)
      : _withoutReplacing(
          to,
          (noReplace) => _client.fsRename(from, to, noReplace: noReplace),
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
    Future<void> Function(bool noReplace) commit,
  ) async {
    final caps = await _client.capabilities();
    if (!caps.features.contains(MonitorFeature.fsNoReplace)) {
      // TODO: remove once every supported agent lists `fs_no_replace`.
      // A name the agent keeps out of its listings (its own staging names)
      // cannot be checked, so it is refused outright.
      if (splitFilePath(path).$2.contains(_agentStagingMark)) {
        throw DestinationExistsException(path);
      }
      // `stat` resolves links and answers in the filesystem's own case
      // rules; the parent's listing is what still names a dangling link.
      if (await stat(path) != null ||
          await entryWithoutFollowing(this, path) != null) {
        throw DestinationExistsException(path);
      }
      return commit(false);
    }
    try {
      await commit(true);
    } on MonitorHttpErr catch (e) {
      if (e.type == MonitorHttpErrType.conflict) {
        throw DestinationExistsException(path);
      }
      rethrow;
    }
  }

  /// What the agent names a write in progress (`STAGING_MARK` in
  /// `monitor/src/api/fs.rs`), which its listings leave out.
  static const _agentStagingMark = '.sbm-part-';

  @override
  Future<void> chmod(String path, int mode) {
    if (!_permissions) {
      throw UnsupportedError('This Monitor does not expose file permissions');
    }
    return _client.fsChmod(path, mode);
  }

  @override
  Stream<List<int>> read(String path, {int offset = 0}) async* {
    yield* await _client.fsRead(path, offset: offset, cancel: _cancel);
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
    Future<void> commit(bool noReplace) => _client.fsWrite(
      path,
      open,
      size: size,
      noReplace: noReplace,
      cancel: _cancel,
    );
    return replace ? commit(false) : _withoutReplacing(path, commit);
  }

  /// The agent's `version` of [path], which [writeIfUnchanged] compares
  /// against. Null where it reports none: a link, or an agent older than it.
  Future<String?> versionOf(String path) async =>
      (await _client.fsStat(path))?.version;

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
    final left = await _client.fsWrite(
      path,
      () => Stream.value(bytes),
      size: bytes.length,
      ifVersion: version,
      cancel: _cancel,
    );
    return left ?? await versionOf(path);
  }

  /// Closes the HTTP session, and with it the connection pool behind it.
  ///
  /// Not a no-op, which is what this was when the client came from outside:
  /// a `Dio` left open holds sockets, and one per file browser and one per
  /// transfer adds up on a device that keeps the app running.
  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _cancel.cancel();
    _lease.release();
  }
}
