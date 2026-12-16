import 'dart:async';
import 'dart:io';

import 'package:dartssh2/dartssh2.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/foundation.dart'
    show listEquals, mapEquals, visibleForTesting;
import 'package:server_box/core/route/dial_cancel.dart';
import 'package:server_box/core/route/route_dial_service.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/service/in_flight_work.dart';
import 'package:server_box/core/tailscale/manager.dart';
import 'package:server_box/core/utils/transport_failover.dart';
import 'package:server_box/data/file/backend/local.dart';
import 'package:server_box/data/file/backend/monitor.dart';
import 'package:server_box/data/file/copy_tree.dart';
import 'package:server_box/data/file/transfer.dart';
import 'package:server_box/data/file/transfer_worker.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/file/file_backend.dart';
import 'package:server_box/data/model/file/file_ref.dart';
import 'package:server_box/data/model/route/node.dart' show MonitorNode, NodeKind;
import 'package:server_box/data/model/route/route_graph.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';

/// One transfer, and everything a list has to say about it.
class FileTransferStatus {
  FileTransferStatus({
    required this.job,
    required this.notifyListeners,
    this.completer,
    @visibleForTesting
    Future<bool> Function(Spi spi)? probeMonitorAccess,
    @visibleForTesting this.backendFactory,
    @visibleForTesting this.startWorker = true,
    this.autoStart = true,
  }) : id = _nextId++,
       _activeJob = job,
       _probeMonitorAccess = probeMonitorAccess != null
           ? ((spi, {cancel}) async => (
               ok: await probeMonitorAccess(spi),
               nodeId: null,
               graph: null,
             ))
           : _defaultProbeMonitorAccess {
    if (autoStart) start();
  }

  final bool autoStart;
  bool _started = false;
  final _prepareCancel = DialCancel();

  /// Starts executing this transfer if it was created with `autoStart: false`.
  void start() {
    if (_started || _disposed) return;
    _started = true;
    if (job.needsIsolate) {
      worker = FileTransferWorker(
        onNotify: onNotify,
        job: job,
        onAside: _onAside,
      );
      if (startWorker) unawaited(_initWorker());
    } else {
      unawaited(_runHere());
    }
  }

  /// A counter, not a timestamp.
  ///
  /// `DateTime.now()` advances in millisecond steps on Windows, so two
  /// transfers queued in one tap got the same id — and `get(id)` then threw
  /// out of `singleWhere`, was swallowed, and reported a failed transfer as
  /// having succeeded.
  final int id;

  static int _nextId = 0;

  /// When this was queued. Was read back out of [id] while that was a
  /// timestamp; kept as its own field now that it is not.
  final DateTime startedAt = DateTime.now();

  final FileTransfer job;
  FileTransfer _activeJob;
  final Future<({bool ok, String? nodeId, RouteGraph? graph})> Function(
    Spi spi, {
    DialCancel? cancel,
  })
  _probeMonitorAccess;
  @visibleForTesting
  final FileBackend Function(FileRef ref)? backendFactory;
  @visibleForTesting
  final bool startWorker;
  bool _fellBackToMonitor = false;
  final void Function() notifyListeners;

  /// The transfer currently being executed (its source switches from SSH to
  /// Monitor when a prepare-phase SSH failure falls back on the main isolate).
  FileTransfer get activeJob => _activeJob;

  /// Answered with whether the transfer *finished*, for a caller that has
  /// something to do next with what it moved.
  ///
  /// It used to be answered `true` no matter how the transfer ended, and a
  /// cancelled one is removed from the list — so the caller's other check,
  /// "does this row carry an error", found no row and read the cancellation as
  /// a success. `_uploadViaSudo` then renamed a staging file that was never
  /// fully written over the destination, and the editor opened a download that
  /// had not arrived.
  final Completer<bool>? completer;

  /// Null for a transfer that runs on this isolate, which is the pairs with no
  /// crypto in them.
  FileTransferWorker? worker;

  /// Where the bytes are landing until they are renamed into place, as the
  /// transfer reported it. Null before it opens one and after it renames.
  String? stagingPath;

  /// A replaced tree moved aside while its replacement is renamed in, as
  /// `commitStagedTree` reported it. Null outside that window, and after it
  /// only when the tree could not be put back (`ReplacedAsideException`).
  TransferAside? aside;

  /// From a replaced tree being moved aside to the copy's end. A cancellation
  /// then waits for the copy to finish or fail on its own, rather than
  /// killing it halfway (the tree may be on a server this side cannot reach),
  /// and the transfer is reported as it actually ended.
  bool _committing = false;
  bool _cancelRequested = false;

  String get fileName => job.name;

  double? progress;
  double? speedBytesPerSecond;
  int? transferredBytes;
  DateTime? _speedSampleTime;
  int _speedSampleBytes = 0;
  FileTransferStage? status;
  int? size;
  Exception? error;
  Duration? spentTime;
  bool _disposed = false;

  /// From queued to [dispose], which every way a transfer ends goes through.
  final _releaseInFlight = InFlightWork.hold();
  final _settled = Completer<void>();
  final _committingRouteRef = TailscaleScopedRouteRef();

  /// Completes once this transfer has ended (finished, failed, or cancelled)
  /// and released its resources.
  Future<void> get settled => _settled.future;

  /// Grants this committing transfer a scoped route for [account] so new
  /// connections during tree commit or rollback still resolve [account] after
  /// it is deleted from storage, until [dispose] releases all tokens.
  void retainTailscaleRoute(TailscaleAccount account) {
    if (_disposed) return;
    final key = account.id.trim();
    if (key.isEmpty) return;
    final prev = _committingRouteRef.tokens[key];
    if (prev != null) {
      TailscaleManager.shared.releaseScopedRoute(prev);
    }
    _committingRouteRef.tokens[key] = TailscaleManager.shared.grantScopedRoute(
      account,
    );
  }

  void _releaseTailscaleRoute() {
    if (_committingRouteRef.tokens.isEmpty) return;
    final tokens = _committingRouteRef.tokens.values.toList();
    _committingRouteRef.tokens.clear();
    for (final token in tokens) {
      TailscaleManager.shared.releaseScopedRoute(token);
    }
  }

  @override
  bool operator ==(Object other) =>
      other is FileTransferStatus && id == other.id;

  @override
  int get hashCode => id.hashCode;

  /// Stops this transfer: at once, unless a replaced tree is being swapped
  /// in ([_committing]), which then runs to its end and is reported as it
  /// ended. Answers whether it stopped now.
  bool cancel() {
    if (_disposed) return true;
    _prepareCancel.cancel();
    if (_committing) {
      _cancelRequested = true;
      notifyListeners();
      return false;
    }
    dispose();
    return true;
  }

  /// A cancellation waiting for a commit to end.
  bool get cancelling => _cancelRequested && !_disposed;

  void dispose() {
    if (_disposed) return;
    _prepareCancel.cancel();
    if (_committing) {
      _cancelRequested = true;
      return;
    }
    _disposed = true;
    _trailingProgressTimer?.cancel();
    _trailingProgressTimer = null;
    _releaseTailscaleRoute();
    _releaseInFlight();
    if (!_settled.isCompleted) _settled.complete();
    // Read before the worker is killed: a transfer that finished has already
    // renamed its staged copy into place and has nothing to clean up.
    final unfinished = status != FileTransferStage.finished;
    worker?.dispose();
    if (unfinished) _discardStaging();
    if (completer?.isCompleted == false) {
      completer?.complete(!unfinished);
    }
  }

  /// Whether the inline copy should stop.
  ///
  /// The isolate is stopped by killing it; a copy running here has to be
  /// asked. Without this, cancelling a local copy removed the row and left the
  /// copy running.
  bool get _cancelled => _disposed || (_cancelRequested && !_committing);

  /// Answers [TransferAside]: a tree is moved aside only while this transfer
  /// is still wanted, and once it is, cancelling waits for it to settle.
  @visibleForTesting
  bool onAside(TransferAside val) => _onAside(val);

  bool _onAside(TransferAside val) {
    if (val.aside.isEmpty) {
      aside = null;
      return true;
    }
    if (_cancelled) return false;
    aside = val;
    _committing = true;
    notifyListeners();
    return true;
  }

  /// Removes the staged copy this transfer did not get to rename.
  ///
  /// Only where this device is the destination. Killing an isolate skips the
  /// cleanup its own `catch` would have done, and a `.sb-part-…` nobody
  /// deletes is worse than the partial file this staging replaced.
  ///
  /// The one path the transfer reported, not every name in the directory that
  /// looks like one. Sweeping by pattern deleted a *sibling* transfer's file
  /// whenever two of them targeted the same basename — and for a download it
  /// swept nothing at all, because what arrives here is already the staging
  /// path and no file is a staged copy of that. Every backend that stages
  /// somewhere this side can reach now reports where, before it writes a byte.
  ///
  /// A cancelled *upload* leaves one on the server, which this side cannot
  /// reach without opening the connection again. It is at least in the
  /// server's browser, hidden beside the file it was going to become. A
  /// replaced tree is not left aside by a cancellation, which waits for the
  /// copy; one still recorded here is one the copy failed to put back, named
  /// in its error.
  void _discardStaging() {
    if (_activeJob.to is! LocalFileRef) return;
    final staging = stagingPath;
    final aside = this.aside;
    stagingPath = null;
    this.aside = null;
    unawaited(() async {
      // First: a replaced tree whose target is missing goes back before its
      // would-be replacement is removed.
      if (aside != null) await _restoreAside(aside);
      if (staging != null) await _remove(staging);
    }());
  }

  static Future<void> _restoreAside(TransferAside aside) async {
    try {
      final target = LocalFileBackend.nativePath(aside.target);
      final from = LocalFileBackend.nativePath(aside.aside);
      if (await FileSystemEntity.type(target, followLinks: false) !=
          FileSystemEntityType.notFound) {
        // The replacement landed; the old tree stays where it is, by a name
        // that says what it is, rather than be deleted on a guess.
        Loggers.app.warning('Replaced ${aside.target}; the old one is kept at ${aside.aside}');
        return;
      }
      if (await Directory(from).exists()) await Directory(from).rename(target);
    } catch (e, s) {
      Loggers.app.warning('Failed to put ${aside.target} back', e, s);
    }
  }

  static Future<void> _remove(String staging) async {
    try {
      final native = LocalFileBackend.nativePath(staging);
      // A tree's staging directory, or one file's staged copy.
      switch (await FileSystemEntity.type(native, followLinks: false)) {
        case FileSystemEntityType.directory:
          await Directory(native).delete(recursive: true);
        case FileSystemEntityType.notFound:
          break;
        default:
          await File(native).delete();
      }
    } catch (e, s) {
      Loggers.app.warning(
        'Failed to clean up after a cancelled transfer',
        e,
        s,
      );
    }
  }

  Future<void> _initWorker() async {
    try {
      // Before the bundle crosses: the isolate has no screen to ask a
      // passphrase on, so a key stored encrypted has to be opened on this side
      // or it fails over there with nothing to say why.
      for (final ref in [_activeJob.from, _activeJob.to]) {
        if (_disposed || _cancelled) return;
        if (ref is SshFileRef) {
          await ref.creds.unlockKeys(cancel: _prepareCancel);
          ref.creds.refreshCloudflareTokens();
        }
        if (_disposed || _cancelled) return;
        if (ref is MonitorFileRef) {
          await ref.prepareForIsolate(cancel: _prepareCancel);
          ref.refreshCloudflareTokens();
        }
      }
      // Unlocking asks for a passphrase, so this await lasts as long as
      // somebody takes to answer it — plenty of time to cancel. `dispose` has
      // already killed a worker that was never started; going on would spawn a
      // fresh isolate for a transfer that is no longer in the list, and it
      // would run to completion with nothing watching it.
      if (_disposed || _cancelled) return;
      await worker!.init();
    } catch (e, s) {
      if (_disposed || _cancelled) return;
      Loggers.app.warning('Failed to initialize the transfer worker', e, s);
      onNotify(e);
    }
  }

  /// A copy that needs no isolate: this device, a monitor agent, or both.
  ///
  /// The same events an isolate would send, so nothing downstream can tell the
  /// difference — including the list, which shows one row either way.
  Future<void> _runHere() => runZoned(
    _runHereBody,
    zoneValues: {tailscaleScopedRouteZoneKey: _committingRouteRef},
  );

  Future<void> _runHereBody() async {
    final active = _activeJob;
    for (final ref in [active.from, active.to]) {
      if (ref is MonitorFileRef) ref.refreshCloudflareTokens();
    }
    final source = _backendFor(active.from);
    // One session where both ends are the same place: copying within one
    // agent would otherwise log in twice to move a file it never sends over
    // the network at all.
    final dest = _sameEnd(active.from, active.to)
        ? source
        : _backendFor(active.to);
    Duration? spentTime;
    Object? error;
    try {
      onNotify(FileTransferStage.preparing);
      final watch = Stopwatch()..start();
      Future<void> executeCopy(
        FileBackend copySource,
        FileBackend copyDest,
      ) async {
        final moveSnapshot = active.move
            ? await snapshotSourceTree(copySource, active.from.path)
            : null;
        final plan = await planCopy(
          copySource,
          active.from.path,
          active.to.path,
          isDir: active.isDir,
        );
        onNotify(plan.totalBytes);
        onNotify(FileTransferStage.loading);

        final total = plan.totalBytes;
        await runCopy(
          plan,
          copySource,
          copyDest,
          replace: active.replace,
          // As the isolate path reports it, and for the same reason: `write`
          // cleans up after its own failures, and a cancellation is not one of
          // them. Without this a local copy stopped part-way left its
          // `.sb-part-…` beside the destination, which is the thing staging was
          // introduced to avoid.
          onStaging: (path) => onNotify(TransferStaging(path)),
          onAside: (aside, target) async =>
              _onAside(TransferAside(aside, target)),
          approved: active.approved,
          cancelled: () => _cancelled,
          onProgress: (transferred) => onNotify(
            FileTransferProgress(
              percent: total == 0
                  ? 0
                  : (transferred / total * 100).clamp(0, 100).toDouble(),
              transferredBytes: transferred,
            ),
          ),
        );
        if (moveSnapshot != null) {
          await removeMovedSource(
            copySource,
            active.from.path,
            snapshot: moveSnapshot,
            // Cancelling during the copy's last await must not start deleting.
            cancelled: () => _cancelled,
          );
        }
      }

      // Pin a Monitor source before snapshotting/planning so move verification,
      // planning, reading, and post-move removal stay on the exact same agent.
      if (source is MonitorFileBackend) {
        final sameBackend = identical(source, dest);
        await source.runPinned(
          (pinnedSource) => executeCopy(
            pinnedSource,
            sameBackend ? pinnedSource : dest,
          ),
        );
      } else {
        await executeCopy(source, dest);
      }

      spentTime = watch.elapsed;
    } on CopyCancelled {
      // The row is already gone and `write` has removed what it staged. There
      // is nobody left to report this to.
    } catch (e, s) {
      Loggers.app.warning(
        'Local copy failed: ${active.from} -> ${active.to}',
        e,
        s,
      );
      error = e;
    } finally {
      // Each on its own: a close that throws must neither keep the other end
      // open nor skip the events below, the last of which is what disposes
      // this transfer and lets go of its hold.
      await _close(source);
      if (!identical(dest, source)) await _close(dest);
    }

    if (error != null) {
      onNotify(error);
    }
    if (spentTime != null) {
      onNotify(spentTime);
      onNotify(FileTransferStage.finished);
    }
  }

  static Future<void> _close(FileBackend backend) async {
    try {
      await backend.close();
    } catch (e, s) {
      Loggers.app.warning('Failed to close a transfer backend', e, s);
    }
  }

  /// Whether two ends are the same place, and so can share one session.
  static bool _sameEnd(FileRef a, FileRef b) => switch ((a, b)) {
    (LocalFileRef(), LocalFileRef()) => true,
    (final MonitorFileRef aRef, final MonitorFileRef bRef) =>
      _sameMonitorEnd(aRef, bRef),
    _ => false,
  };

  static bool _sameMonitorEnd(MonitorFileRef a, MonitorFileRef b) {
    if (a.spi != b.spi || a.pinnedNodeId != b.pinnedNodeId) return false;
    if (!mapEquals(a.privateKeysByKeyId, b.privateKeysByKeyId)) return false;
    final graphA = a.effectiveRouteGraph;
    final graphB = b.effectiveRouteGraph;
    if (identical(graphA, graphB)) return true;
    if (a.pinnedNodeId case final nodeId?) {
      final sigA = RouteDialService.routeChainSignatureFor(graphA, nodeId);
      final sigB = RouteDialService.routeChainSignatureFor(graphB, nodeId);
      return sigA != null && sigA == sigB;
    }
    final routesA = [
      for (final r in graphA.routes)
        if (r.enabled && graphA.nodes[r.nodeId] is MonitorNode)
          '${r.nodeId}:${RouteDialService.routeChainSignatureFor(graphA, r.nodeId)}',
    ];
    final routesB = [
      for (final r in graphB.routes)
        if (r.enabled && graphB.nodes[r.nodeId] is MonitorNode)
          '${r.nodeId}:${RouteDialService.routeChainSignatureFor(graphB, r.nodeId)}',
    ];
    return listEquals(routesA, routesB);
  }

  /// An `SshFileRef` never reaches here — [FileTransfer.needsIsolate] is
  /// exactly the question "is either end SSH".
  FileBackend _backendFor(FileRef ref) {
    if (backendFactory case final factory?) return factory(ref);
    return switch (ref) {
      LocalFileRef() => const LocalFileBackend(),
      MonitorFileRef() => MonitorFileBackend.forRef(ref),
      SshFileRef() => throw StateError('SFTP transfers run in an isolate'),
    };
  }

  static Future<({bool ok, String? nodeId, RouteGraph? graph})>
  _defaultProbeMonitorAccess(Spi spi, {DialCancel? cancel}) async {
    final (:caps, :nodeId, :graph) =
        await RouteDialService.probeMonitorCapabilitiesWithNode(
          spi,
          cancel: cancel,
        );
    return (ok: caps.access.ok, nodeId: nodeId, graph: graph);
  }

  bool _canFallbackToMonitor(dynamic event) {
    if (worker == null || _fellBackToMonitor || _cancelled || event is! Object) {
      return false;
    }
    if (isTransportFailoverBlocked(event)) return false;
    if (event is FileSystemException) return false;
    if (event is SftpError && !isSftpTransportFailure(event)) return false;
    if (status == null || status == FileTransferStage.preparing) return true;
    // Once `connected` has been emitted, local I/O checks and remote open/stat
    // calls also run before `loading`. Restrict fallback here to genuine
    // transport/connection errors so path-level SFTP rejections or local file
    // errors do not silently switch transports.
    if (status == FileTransferStage.connected) {
      return event is SocketException ||
          event is TimeoutException ||
          event is SSHError ||
          event is SSHErr ||
          event is MonitorHttpErr ||
          isSftpTransportFailure(event);
    }
    return false;
  }

  /// Only the source may move to its agent. The destination stays the one
  /// the user picked (and approved a replacement on): an unreachable one
  /// fails the transfer, to be sent again somewhere chosen.
  bool _hasMonitorFallbackCandidate() {
    final from = _activeJob.from;
    return from is SshFileRef &&
        SpiRouteQuery.hasEnabledKind(from.spi, NodeKind.monitor);
  }

  Future<void> _fallbackToMonitor(dynamic originalError) async {
    worker?.dispose();
    worker = null;

    final from = _activeJob.from as SshFileRef;
    ({bool ok, String? nodeId, RouteGraph? graph}) probed = (
      ok: false,
      nodeId: null,
      graph: null,
    );
    try {
      probed = await _probeMonitorAccess(from.spi, cancel: _prepareCancel);
    } catch (e, s) {
      Loggers.app.warning('Fallback transfer probe over monitorHttp failed', e, s);
    }
    if (_disposed || _cancelled) return;
    if (!probed.ok) {
      _failTransfer(originalError);
      return;
    }

    Loggers.app.info(
      'Transfer source over ssh failed before streaming, falling back to monitorHttp',
      originalError,
    );
    final MonitorFileRef monitorSource;
    try {
      monitorSource = (probed.nodeId != null && probed.graph != null)
          ? MonitorFileRef.fromGraph(
              from.spi,
              from.path,
              routeGraph: probed.graph!,
              pinnedNodeId: probed.nodeId,
            )
          : MonitorFileRef.forServer(
              from.spi,
              from.path,
              pinnedNodeId: probed.nodeId,
            );
    } catch (e, s) {
      Loggers.app.warning(
        'Fallback MonitorFileRef construction failed for ${from.spi.name}',
        e,
        s,
      );
      _failTransfer(originalError);
      return;
    }
    _activeJob = _activeJob.withSource(monitorSource);
    if (!_activeJob.needsIsolate) {
      await _runHere();
      return;
    }
    // Mixed Monitor + SSH transfer: restart a worker isolate, whose `_copy`
    // supports both MonitorFileRef and SshFileRef endpoints.
    status = FileTransferStage.preparing;
    notifyListeners();
    worker = FileTransferWorker(
      onNotify: onNotify,
      job: _activeJob,
      onAside: _onAside,
    );
    if (startWorker) {
      await _initWorker();
    }
  }

  void _failTransfer(dynamic event) {
    if (_disposed) return;
    _committing = false;
    error = event is Exception ? event : Exception('transfer event: $event');
    Loggers.app.warning(error);
    notifyListeners();
    dispose();
  }

  final Stopwatch _progressClock = Stopwatch();
  Timer? _trailingProgressTimer;
  static const _progressNotifyInterval = Duration(milliseconds: 100);

  void onNotify(dynamic event) {
    // Nothing after the end. Killing a worker does not recall the messages it
    // already sent, so a cancelled transfer could still be handed a progress
    // update or a stage — and would publish it, moving a row that is no longer
    // in the list and completing a completer that has already been answered.
    if (_disposed) return;

    var shouldDispose = false;
    var shouldNotify = true;
    switch (event) {
      case final FileTransferStage val:
        status = val;
        if (status == FileTransferStage.finished) {
          _committing = false;
          dispose();
        }
      case final FileTransferProgress val:
        progress = val.percent;
        transferredBytes = val.transferredBytes;
        _initSpeedSampleIfNeeded(val.transferredBytes);
        if (!_progressClock.isRunning ||
            val.percent >= 100 ||
            _progressClock.elapsed >= _progressNotifyInterval) {
          _trailingProgressTimer?.cancel();
          _trailingProgressTimer = null;
          _progressClock
            ..reset()
            ..start();
        } else {
          shouldNotify = false;
          _trailingProgressTimer ??= Timer(
            _progressNotifyInterval - _progressClock.elapsed,
            () {
              _trailingProgressTimer = null;
              if (_disposed) return;
              _progressClock
                ..reset()
                ..start();
              notifyListeners();
            },
          );
        }
      case final int val:
        size = val;
      case final Duration d:
        spentTime = d;
      case final TransferStaging val:
        // An empty path means "renamed into place, nothing left to clean up".
        stagingPath = val.path.isEmpty ? null : val.path;
      case final TransferDestinationFailure val:
        _failTransfer(val.error);
        return;
      default:
        if (_canFallbackToMonitor(event) && _hasMonitorFallbackCandidate()) {
          _fellBackToMonitor = true;
          unawaited(_fallbackToMonitor(event));
          return;
        }
        // Whatever it was, the copy is over: nothing is left to wait for.
        _committing = false;
        error = event is Exception ? event : Exception('transfer event: $event');
        Loggers.app.warning(error);
        shouldDispose = true;
    }
    if (shouldNotify) notifyListeners();
    if (shouldDispose) dispose();
  }

  void _initSpeedSampleIfNeeded(int transferredBytes) {
    if (_speedSampleTime != null) return;
    _speedSampleTime = DateTime.now();
    _speedSampleBytes = transferredBytes;
  }

  bool refreshSpeed([DateTime? now]) {
    if (status != FileTransferStage.loading) return false;

    final sampleTime = now ?? DateTime.now();
    final sampleBytes = transferredBytes ?? 0;
    final lastSampleTime = _speedSampleTime;
    if (lastSampleTime == null) {
      _speedSampleTime = sampleTime;
      _speedSampleBytes = sampleBytes;
      return false;
    }

    final elapsedMs = sampleTime.difference(lastSampleTime).inMilliseconds;
    if (elapsedMs <= 0) return false;

    final speed = (sampleBytes - _speedSampleBytes) * 1000 / elapsedMs;
    _speedSampleTime = sampleTime;
    _speedSampleBytes = sampleBytes;

    if (speedBytesPerSecond == speed) return false;
    speedBytesPerSecond = speed;
    return true;
  }
}
