import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:server_box/core/diag.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/utils/sudo_password.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/container/disk_usage.dart';
import 'package:server_box/data/model/container/image.dart';
import 'package:server_box/data/model/container/ps.dart';
import 'package:server_box/data/model/container/type.dart';
import 'package:server_box/data/model/server/server_exec.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/src/rust/api/container.dart' as ffi;

part 'container.freezed.dart';
part 'container.g.dart';

/// What a user typed as `docker run` arguments, split the way a shell would
/// without evaluating anything (`sbm_parser::container::parse_run_args`).
///
/// Throws a [FormatException] for an unterminated quote.
List<String> parseContainerRunArgs(String raw) {
  try {
    return ffi.containerParseRunArgs(raw: raw);
  } on FormatException {
    rethrow;
  } catch (e) {
    throw FormatException('$e', raw);
  }
}

enum ContainerRefreshTarget { containers, images }

@freezed
abstract class ContainerState with _$ContainerState {
  const factory ContainerState({
    @Default(null) List<ContainerPs>? items,
    @Default(null) List<ContainerImg>? images,
    @Default(null) String? version,
    @Default(null) ContainerErr? containersError,
    @Default(null) ContainerErr? imagesError,
    @Default(null) String? runLog,
    @Default(null) ContainerDiskUsage? diskUsage,
    @Default(ContainerType.docker) ContainerType type,
    @Default(false) bool isBusy,
  }) = _ContainerState;
}

@riverpod
class ContainerNotifier extends _$ContainerNotifier {
  final _sudoCompleters = <ContainerRefreshTarget, Completer<bool>>{
    for (final t in ContainerRefreshTarget.values) t: Completer<bool>(),
  };
  var _refreshGeneration = 0;

  /// The concurrency guard, kept off the state.
  ///
  /// `isBusy` used to serve both purposes, which meant an automatic refresh
  /// published two state changes per tick — busy, then not — and rebuilt the
  /// page each time, disabling and re-enabling every button on it, whether or
  /// not anything had actually changed.
  var _refreshing = false;
  ({
    ContainerRefreshTarget target,
    bool isAuto,
    String? password,
    Completer<ContainerErr?> completer,
  })?
  _pendingRefresh;

  @override
  ContainerState build(String serverId) {
    ref.onDispose(_clearPendingRefresh);
    final type = Stores.container.getType(serverId);
    return ContainerState(type: type);
  }

  bool setType(ContainerType type) {
    if (state.runLog != null) return false;
    _resetSudoProbe();
    state = state.copyWith(
      type: type,
      containersError: null,
      imagesError: null,
      runLog: null,
      items: null,
      images: null,
      version: null,
      isBusy: false,
    );
    Stores.container.setType(type, serverId);
    return true;
  }

  void resetSudoProbe() {
    _resetSudoProbe();
    state = state.copyWith(isBusy: false, runLog: null);
  }

  void _clearPendingRefresh() {
    final pending = _pendingRefresh;
    _pendingRefresh = null;
    if (pending != null && !pending.completer.isCompleted) {
      pending.completer.complete(null);
    }
  }

  int _resetSudoProbe() {
    for (final t in ContainerRefreshTarget.values) {
      final previous = _sudoCompleters[t];
      if (previous != null && !previous.isCompleted) previous.complete(false);
      _sudoCompleters[t] = Completer<bool>();
    }
    _clearPendingRefresh();
    // Whatever was running is now stale and will return without finishing, so
    // the guard has to be lifted here or nothing could ever refresh again.
    _refreshing = false;
    return ++_refreshGeneration;
  }

  Future<ContainerErr?> _queueRefresh(
    ContainerRefreshTarget target,
    bool isAuto, {
    String? password,
  }) {
    final pending = _pendingRefresh;
    if (pending != null && pending.target == target) {
      _pendingRefresh = (
        target: target,
        isAuto: isAuto && pending.isAuto,
        password: password ?? pending.password,
        completer: pending.completer,
      );
      return pending.completer.future;
    }
    if (pending != null && !pending.isAuto && isAuto) {
      return Future.value(null);
    }
    _clearPendingRefresh();
    final completer = Completer<ContainerErr?>();
    _pendingRefresh = (
      target: target,
      isAuto: isAuto,
      password: password,
      completer: completer,
    );
    return completer.future;
  }

  bool _isStaleRefresh(int generation) {
    return generation != _refreshGeneration || !ref.mounted;
  }

  Future<ContainerErr?> _restartAfterServerChange(
    ContainerRefreshTarget target,
    bool isAuto,
  ) async {
    _resetSudoProbe();
    if (!ref.mounted) return null;
    state = state.copyWith(isBusy: false);
    return await refresh(
      target,
      isAuto: isAuto,
      generation: _refreshGeneration,
    );
  }

  Future<void> _requiresSudo(
    Completer<bool> completer,
    ContainerType type,
    ContainerRefreshTarget target,
    String? containerHost,
  ) async {
    /// Podman is rootless
    if (type == ContainerType.podman) {
      return completer.complete(false);
    }
    if (!Stores.setting.containerTrySudo.fetch()) {
      return completer.complete(false);
    }

    try {
      final probe = switch (target) {
        ContainerRefreshTarget.containers => 'ps',
        ContainerRefreshTarget.images => 'images',
      };
      final exec = await ref.read(serverProvider(serverId).notifier).ensureExec();
      final res = await exec.run(
        _wrap(
          ffi.containerCommand(runtimeName: type.name, kind: probe),
          type: type,
          containerHost: containerHost,
        ),
      );
      if (completer.isCompleted) return;
      if (res.combined.toLowerCase().contains('permission denied')) {
        return completer.complete(true);
      }
      return completer.complete(false);
    } catch (e, trace) {
      Loggers.app.warning('Container sudo check failed', e, trace);
      if (!completer.isCompleted) {
        completer.complete(false);
      }
    }
  }

  Future<ContainerErr?> refreshContainers({
    bool isAuto = false,
    String? password,
  }) => refresh(
    ContainerRefreshTarget.containers,
    isAuto: isAuto,
    password: password,
  );

  Future<ContainerErr?> refreshImages({
    bool isAuto = false,
    String? password,
  }) => refresh(
    ContainerRefreshTarget.images,
    isAuto: isAuto,
    password: password,
  );

  /// Fetches `system df` on its own connection turn, outside [refresh].
  ///
  /// It feeds two numbers in the overview and nothing else, while on a host
  /// with a large image store the command walks all of it — several hundred
  /// milliseconds that has no business sitting in front of the container
  /// list. So it neither sets [ContainerState.isBusy] nor records a refresh
  /// error: a failure here leaves two slots undrawn and the page working.
  ///
  /// It also never asks for a sudo password. The dialog belongs to an action
  /// the user took, and this runs by itself on first open; where a password is
  /// already cached from a refresh it is reused, and where it is not the fetch
  /// is skipped rather than escalated.
  Future<void> refreshDiskUsage() async {
    final type = state.type;
    final containerHost = Stores.container.fetch(serverId, type);
    final sudo = _sudoCompleters[ContainerRefreshTarget.containers]!;
    final needSudo = sudo.isCompleted && await sudo.future;
    final password = needSudo ? SudoPassword.typed(serverId) : null;
    if (needSudo && password == null) return;

    try {
      final exec = await ref.read(serverProvider(serverId).notifier).ensureExec();
      final result = await exec.runWithSudo(
        _wrap(
          ffi.containerCommand(runtimeName: type.name, kind: 'df'),
          sudo: needSudo,
          type: type,
          containerHost: containerHost,
        ),
        password: password,
      );
      final usage = ffi.containerParseDiskUsage(raw: result.stdout);
      if (usage != null) {
        state = state.copyWith(diskUsage: ContainerDiskUsage.fromFfi(usage));
      }
    } catch (e, trace) {
      Loggers.app.warning('Container disk usage failed', e, trace);
    }
  }

  /// Classifies a failed or incomplete container command execution shared by
  /// [refresh] and [_run]. Returns null when [result] succeeded completely.
  ContainerErr? _classifyExecError(
    ExecResult result, {
    required ContainerType type,
    required bool needSudo,
    required bool isRefresh,
  }) {
    if (result.outputIncomplete) {
      if (isRefresh) {
        Loggers.app.warning(
          'Container refresh output incomplete '
          '(exit ${result.exitCode}, stdout ${result.stdout.length} code units, '
          'stderr ${result.stderr.length} code units)',
          result.streamError,
          result.streamErrorStackTrace,
        );
      }
      return ContainerErr(
        type: ContainerErrType.unknown,
        message: containerExecErrorDetail(result),
      );
    }

    if (needSudo && result.sudoRejected) {
      SudoPassword.forget(serverId);
      return ContainerErr(
        type: ContainerErrType.sudoPasswordIncorrect,
        message: l10n.containerSudoPasswordIncorrect,
      );
    }

    final detail = containerExecErrorDetail(result);
    if ((isRefresh || !result.succeeded) &&
        ffi.containerIsNotInstalled(
          runtimeName: type.name,
          stdout: isRefresh ? result.stdout : '',
          stderr: isRefresh ? result.stderr : detail,
          exitCode: result.exitCode ?? -1,
        )) {
      return ContainerErr(
        type: ContainerErrType.notInstalled,
        message: detail,
      );
    }

    if (!result.succeeded) {
      if (isRefresh) {
        Loggers.app.warning(
          'Container refresh command failed (exit ${result.exitCode}): $detail',
          result.streamError,
          result.streamErrorStackTrace,
        );
      }
      return ContainerErr(type: ContainerErrType.unknown, message: detail);
    }

    return null;
  }

  Future<ContainerErr?> refresh(
    ContainerRefreshTarget target, {
    bool isAuto = false,
    int? generation,
    String? password,
  }) async {
    if (_refreshing || state.runLog != null) {
      final queued = _queueRefresh(target, isAuto, password: password);
      return isAuto ? null : queued;
    }
    _refreshing = true;
    final refreshGeneration = generation ?? _refreshGeneration;
    var shouldFinish = true;
    ContainerErr? refreshErr;
    try {
      final serverNotifier = ref.read(serverProvider(serverId).notifier);
      final spi = ref.read(serverProvider(serverId)).spi;
      bool serverChanged() => ref.read(serverProvider(serverId)).spi != spi;
      final type = state.type;
      final containerHost = Stores.container.fetch(serverId, type);
      // The error is left alone until something replaces it. Clearing it here
      // put the page back to a full-screen spinner for the length of every
      // refresh — and with auto-refresh on, a server with no runtime flashed
      // between spinner and explanation on every tick.
      //
      // An automatic refresh says nothing about being busy either: nobody asked
      // for it, so there is nobody to tell, and saying so is a state change in
      // itself.
      if (!isAuto) state = state.copyWith(isBusy: true);

      final sudo = _sudoCompleters[target]!;
      if (!sudo.isCompleted) {
        unawaited(_requiresSudo(sudo, type, target, containerHost));
      }

      final needSudo = await sudo.future;
      if (_isStaleRefresh(refreshGeneration)) {
        shouldFinish = false;
        return null;
      }
      if (serverChanged()) {
        shouldFinish = false;
        return await _restartAfterServerChange(target, isAuto);
      }

      /// If sudo is required and auto refresh is enabled, skip the refresh
      /// unless a password was typed this session: it would ask again and
      /// again. The typed one is dropped on a refusal, so this does not keep
      /// sending a wrong one.
      if (needSudo &&
          isAuto &&
          password == null &&
          SudoPassword.typed(serverId) == null) {
        return null;
      }

      final sudoPassword = needSudo
          ? (password ?? SudoPassword.known(serverId))
          : null;
      if (needSudo && sudoPassword == null) {
        refreshErr = ContainerErr(
          type: ContainerErrType.sudoPasswordRequired,
          message: l10n.containerSudoPasswordRequired,
        );
        _setRefreshError(target, refreshErr);
        return refreshErr;
      }

      final includeStats = Stores.setting.containerParseStat.fetch();
      final commands = switch (target) {
        ContainerRefreshTarget.containers => [
          if (state.version == null) 'version',
          'ps',
          if (includeStats) 'stats',
        ],
        ContainerRefreshTarget.images => [
          if (state.version == null) 'version',
          'images',
        ],
      };

      // Fresh per refresh, so an answer to the previous one cannot be read as
      // an answer to this one.
      final separator =
          '${ffi.containerSeparatorPrefix()}_'
          '${DateTime.now().microsecondsSinceEpoch}_$refreshGeneration';
      final cmd = _wrap(
        ffi.containerBatchCommand(
          runtimeName: type.name,
          kinds: commands,
          separator: separator,
        ),
        sudo: needSudo,
        type: type,
        containerHost: containerHost,
      );
      final ExecResult result;
      try {
        // Asked for rather than held: a server reached over its monitor agent
        // has no connection sitting there until something needs one, and a
        // failure to open one is reported below like any other.
        final exec = await serverNotifier.ensureExec();
        if (_isStaleRefresh(refreshGeneration)) {
          shouldFinish = false;
          return null;
        }
        if (serverChanged() || !serverNotifier.isExecCurrent(exec, spi)) {
          shouldFinish = false;
          return await _restartAfterServerChange(target, isAuto);
        }
        result = await exec.runWithSudo(cmd, password: sudoPassword);
        if (_isStaleRefresh(refreshGeneration)) {
          shouldFinish = false;
          return null;
        }
        if (serverChanged() || !serverNotifier.isExecCurrent(exec, spi)) {
          shouldFinish = false;
          return await _restartAfterServerChange(target, isAuto);
        }
      } catch (e, trace) {
        if (_isStaleRefresh(refreshGeneration)) {
          shouldFinish = false;
          return null;
        }
        if (serverChanged()) {
          shouldFinish = false;
          return await _restartAfterServerChange(target, isAuto);
        }
        Loggers.app.warning('Container refresh execution failed', e, trace);
        refreshErr = ContainerErr(
          type: ContainerErrType.noClient,
          message: '$e',
        );
        _setRefreshError(
          target,
          // Nothing ran at all — a connection that could not be opened, an agent
          // that refused. Told apart from a command that ran and failed, which
          // is what `unknown` is for.
          refreshErr,
        );
        return refreshErr;
      }

      if (_isStaleRefresh(refreshGeneration)) {
        shouldFinish = false;
        return null;
      }

      if (_classifyExecError(
            result,
            type: type,
            needSudo: needSudo,
            isRefresh: true,
          )
          case final err?) {
        refreshErr = err;
        _setRefreshError(target, err);
        return err;
      }

      final raw = result.stdout;
      final errOut = result.stderr;

      // Before parsing: a `podman` answering as `docker` answers every command
      // successfully, so nothing downstream would notice.
      if (ffi.containerIsPodmanEmulation(stderr: errOut)) {
        refreshErr = ContainerErr(
          type: ContainerErrType.podmanDetected,
          message: l10n.podmanDockerEmulationDetected,
        );
        _setRefreshError(target, refreshErr);
        return refreshErr;
      }

      // Every command must contribute one segment; otherwise results cannot be
      // matched safely to command types.
      final segments = raw.split(separator);
      if (segments.length != commands.length) {
        refreshErr = ContainerErr(
          type: ContainerErrType.segmentsNotMatch,
          message: l10n.containerSegmentsMismatch(segments.length),
        );
        _setRefreshError(target, refreshErr);
        Loggers.app.warning('Container segments: ${segments.length}\n$raw');
        return refreshErr;
      }
      final output = <String, String>{
        for (var index = 0; index < commands.length; index++)
          commands[index]: segments[index],
      };

      // The runtime answered in full, so whatever was wrong last time is over.
      // Cleared here rather than at the start of a refresh, which is what kept a
      // failure on screen through a retry that only reproduced it — and here
      // rather than in the version branch below, which is skipped once the
      // version is cached, so a recovered server kept showing a dead daemon.
      _clearRefreshError(target);

      // Parse version only until it has been cached for the selected runtime.
      final verRaw = output['version'];
      if (verRaw != null) {
        final version = ffi.containerParseVersion(raw: verRaw);
        if (version != null) {
          state = state.copyWith(version: version);
        } else {
          if (_refreshError(target) == null) {
            refreshErr = ContainerErr(
              type: ContainerErrType.invalidVersion,
              message: verRaw.trim().isEmpty ? libL10n.empty : verRaw.trim(),
            );
            _setRefreshError(target, refreshErr, clearData: false);
          }
          Loggers.app.warning('Container version unreadable: $verRaw');
        }
      }

      if (target == ContainerRefreshTarget.containers) {
        // ps, with each container's stats row when they were asked for. Rows
        // either cannot read are skipped rather than emptying the list.
        try {
          final items = await ffi.containerParsePs(
            runtimeName: type.name,
            ps: output['ps']!,
            stats: output['stats'],
            version: state.version,
          );
          if (_isStaleRefresh(refreshGeneration)) {
            shouldFinish = false;
            return null;
          }
          state = state.copyWith(items: items.map(ContainerPs.fromFfi).toList());
        } catch (e, trace) {
          if (_isStaleRefresh(refreshGeneration)) {
            shouldFinish = false;
            return null;
          }
          if (_refreshError(target) == null) {
            refreshErr = ContainerErr(
              type: ContainerErrType.parsePs,
              message: '$e',
            );
            _setRefreshError(target, refreshErr);
          }
          Loggers.app.warning('Container ps failed', e, trace);
        }
      } else {
        // Parse images
        try {
          final images = await ffi.containerParseImages(
            runtimeName: type.name,
            raw: output['images']!,
          );
          if (_isStaleRefresh(refreshGeneration)) {
            shouldFinish = false;
            return null;
          }
          state = state.copyWith(
            images: images.map(ContainerImg.fromFfi).toList(),
          );
        } catch (e, trace) {
          if (_isStaleRefresh(refreshGeneration)) {
            shouldFinish = false;
            return null;
          }
          if (_refreshError(target) == null) {
            refreshErr = ContainerErr(
              type: ContainerErrType.parseImages,
              message: '$e',
            );
            _setRefreshError(target, refreshErr);
          }
          Loggers.app.warning('Container images failed', e, trace);
        }
      }
      return refreshErr;
    } finally {
      if (shouldFinish) await _finishRefresh(refreshGeneration);
    }
  }

  Future<void> _finishRefresh(int generation) async {
    // A superseded refresh leaves the guard alone: [_resetSudoProbe] lifted it
    // when superseding, and it now belongs to the refresh that replaced this.
    if (_isStaleRefresh(generation)) return;
    _refreshing = false;
    state = state.copyWith(isBusy: false);
    await _refreshPendingIfNeeded(generation);
  }

  ContainerErr? _refreshError(ContainerRefreshTarget target) =>
      switch (target) {
        ContainerRefreshTarget.containers => state.containersError,
        ContainerRefreshTarget.images => state.imagesError,
      };

  void _clearRefreshError(ContainerRefreshTarget target) {
    state = switch (target) {
      ContainerRefreshTarget.containers => state.copyWith(
        containersError: null,
      ),
      ContainerRefreshTarget.images => state.copyWith(imagesError: null),
    };
  }

  void _setRefreshError(
    ContainerRefreshTarget target,
    ContainerErr error, {
    bool clearData = true,
  }) {
    state = switch (target) {
      ContainerRefreshTarget.containers => state.copyWith(
        items: clearData ? null : state.items,
        containersError: error,
      ),
      ContainerRefreshTarget.images => state.copyWith(
        images: clearData ? null : state.images,
        imagesError: error,
      ),
    };
  }

  Future<void> _refreshPendingIfNeeded(int generation) async {
    if (_isStaleRefresh(generation)) return;
    final pending = _pendingRefresh;
    if (pending == null || state.isBusy || state.runLog != null) return;
    _pendingRefresh = null;
    ContainerErr? err;
    try {
      err = await refresh(
        pending.target,
        isAuto: pending.isAuto,
        generation: generation,
        password: pending.password,
      );
    } finally {
      if (!pending.completer.isCompleted) {
        pending.completer.complete(err);
      }
    }
  }

  String get _runtime => state.type.name;

  Future<ContainerErr?> _action(
    String action, {
    String? id,
    bool force = false,
    ContainerRefreshTarget? refreshTarget = ContainerRefreshTarget.containers,
    String? password,
  }) => run(
    ffi.containerActionCommand(
      runtimeName: _runtime,
      action: action,
      id: id,
      force: force,
    ),
    refreshTarget: refreshTarget,
    password: password,
  );

  Future<ContainerErr?> stop(String id, {String? password}) =>
      _action('stop', id: id, password: password);

  Future<ContainerErr?> start(String id, {String? password}) =>
      _action('start', id: id, password: password);

  Future<ContainerErr?> delete(String id, bool force, {String? password}) =>
      _action('remove', id: id, force: force, password: password);

  Future<ContainerErr?> restart(String id, {String? password}) =>
      _action('restart', id: id, password: password);

  Future<ContainerErr?> pruneContainers({String? password}) =>
      _action('prune_containers', password: password);

  Future<ContainerErr?> pruneVolumes({String? password}) =>
      _action('prune_volumes', refreshTarget: null, password: password);

  Future<ContainerErr?> removeImage(String id, {String? password}) => run(
    ffi.containerImageRemoveCommand(runtimeName: _runtime, id: id),
    refreshTarget: ContainerRefreshTarget.images,
    password: password,
  );

  Future<ContainerErr?> pullImage(String reference, {String? password}) => run(
    ffi.containerImagePullCommand(runtimeName: _runtime, reference: reference),
    refreshTarget: ContainerRefreshTarget.images,
    password: password,
  );

  /// The command [pruneImages] runs, for the dialog that asks first.
  String imagePruneCommand({bool allUnused = false}) =>
      ffi.containerImagePruneCommand(
        runtimeName: _runtime,
        allUnused: allUnused,
      );

  /// The command [pruneSystem] runs, for the dialog that asks first.
  String systemPruneCommand({
    bool allUnusedImages = false,
    bool includeVolumes = false,
  }) => ffi.containerSystemPruneCommand(
    runtimeName: _runtime,
    allUnusedImages: allUnusedImages,
    includeVolumes: includeVolumes,
  );

  /// `run -itd`, every part quoted; [extraArgs] from [parseContainerRunArgs].
  String runCommand({
    required String image,
    required String name,
    required List<String> extraArgs,
  }) => ffi.containerRunCommand(
    runtimeName: _runtime,
    image: image,
    name: name,
    extraArgs: extraArgs,
  );

  String logsCommand(String id) =>
      ffi.containerLogsCommand(runtimeName: _runtime, id: id);

  String shellCommand(String id) =>
      ffi.containerShellCommand(runtimeName: _runtime, id: id);

  Future<ContainerErr?> pruneImages({
    bool allUnused = false,
    String? password,
  }) => run(
    imagePruneCommand(allUnused: allUnused),
    refreshTarget: ContainerRefreshTarget.images,
    password: password,
  );

  Future<ContainerErr?> pruneSystem({
    bool allUnusedImages = false,
    bool includeVolumes = false,
    String? password,
  }) async {
    final result = await run(
      systemPruneCommand(
        allUnusedImages: allUnusedImages,
        includeVolumes: includeVolumes,
      ),
      refreshTarget: null,
      password: password,
    );
    if (result != null) return result;
    await refreshContainers(password: password);
    await refreshImages(password: password);
    return null;
  }

  /// Runs one container command, and records how it went.
  ///
  /// The pair of crumbs is here rather than inside [_run], which has seven
  /// exits — four kinds of failure, a success, and two that return early
  /// because a newer refresh has replaced this one. Recording at each would be
  /// seven call sites to keep in step; recording here is one, at the cost of
  /// reading a superseded run as a success. That case needs the user to act
  /// twice inside one round trip and is rare enough to be worth the trade,
  /// where getting six of seven right would not be.
  Future<ContainerErr?> run(
    String cmd, {
    ContainerRefreshTarget? refreshTarget = ContainerRefreshTarget.containers,
    String? password,
  }) async {
    // The runtime's name is cut off first, so the verb is what
    // `Redact.command` keeps; it drops the argument, which is a container the
    // user named.
    final engine = state.type.name;
    final verb = Diag.enabled
        ? Redact.command(
            cmd.startsWith('$engine ') ? cmd.substring(engine.length + 1) : cmd,
          )
        : '';
    if (Diag.enabled) {
      Diag.crumb(
        SbDiag.container,
        'run',
        data: {'engine': engine, 'cmd': verb},
      );
    }

    final err = await _run(
      cmd,
      refreshTarget: refreshTarget,
      password: password,
    );

    if (Diag.enabled) {
      Diag.crumb(
        SbDiag.container,
        err == null ? 'run ok' : 'run failed',
        level: err == null ? DiagLevel.info : DiagLevel.warning,
        data: {
          'engine': engine,
          'cmd': verb,
          // The kind, which is what separates "this host has no docker" from
          // "sudo was refused" from a command that simply did not work.
          if (err != null) 'reason': err.type.name,
        },
      );
    }
    return err;
  }

  Future<ContainerErr?> _run(
    String cmd, {
    ContainerRefreshTarget? refreshTarget = ContainerRefreshTarget.containers,
    String? password,
  }) async {
    if (state.isBusy || state.runLog != null) {
      return ContainerErr(
        type: ContainerErrType.unknown,
        message: l10n.containerOperationInProgress,
      );
    }
    state = state.copyWith(runLog: '');

    final generation = _refreshGeneration;
    var shouldFinish = true;
    ContainerRefreshTarget? finishRefreshTarget;
    try {
      final type = state.type;
      final containerHost = Stores.container.fetch(serverId, type);

      final target = refreshTarget ?? ContainerRefreshTarget.containers;
      final sudo = _sudoCompleters[target]!;
      if (!sudo.isCompleted) {
        unawaited(_requiresSudo(sudo, type, target, containerHost));
      }
      final needSudo = await sudo.future;
      if (_isStaleRefresh(generation)) {
        shouldFinish = false;
        return null;
      }
      final sudoPassword = needSudo
          ? (password ?? SudoPassword.known(serverId))
          : null;
      if (needSudo && sudoPassword == null) {
        return ContainerErr(
          type: ContainerErrType.sudoPasswordRequired,
          message: l10n.containerSudoPasswordRequired,
        );
      }

      final ExecResult result;
      void appendOutput(String data) {
        if (!_isStaleRefresh(generation)) {
          state = state.copyWith(runLog: '${state.runLog}$data');
        }
      }

      try {
        final exec = await ref.read(serverProvider(serverId).notifier).ensureExec();
        if (_isStaleRefresh(generation)) {
          shouldFinish = false;
          return null;
        }
        result = await exec.runWithSudo(
          _wrap(cmd, sudo: needSudo, type: type, containerHost: containerHost),
          password: sudoPassword,
          onStdout: appendOutput,
          onStderr: appendOutput,
        );
      } catch (e, trace) {
        if (_isStaleRefresh(generation)) {
          shouldFinish = false;
          return null;
        }
        Loggers.app.warning('Container command execution failed', e, trace);
        return ContainerErr(type: ContainerErrType.unknown, message: '$e');
      }

      if (_isStaleRefresh(generation)) {
        shouldFinish = false;
        return null;
      }

      if (_classifyExecError(
            result,
            type: type,
            needSudo: needSudo,
            isRefresh: false,
          )
          case final err?) {
        return err;
      }

      finishRefreshTarget = refreshTarget;
      return null;
    } finally {
      if (shouldFinish) {
        await _finishRun(
          refreshTarget: finishRefreshTarget,
          password: password,
        );
      }
    }
  }

  Future<void> _finishRun({
    ContainerRefreshTarget? refreshTarget,
    String? password,
  }) async {
    if (!ref.mounted) return;
    state = state.copyWith(runLog: null);
    if (refreshTarget != null) {
      final pending = _pendingRefresh?.target == refreshTarget
          ? _pendingRefresh
          : null;
      if (pending != null) _pendingRefresh = null;
      ContainerErr? err;
      try {
        err = await refresh(
          refreshTarget,
          password: password ?? pending?.password,
        );
      } finally {
        if (pending != null && !pending.completer.isCompleted) {
          pending.completer.complete(err);
        }
      }
    } else {
      await _refreshPendingIfNeeded(_refreshGeneration);
    }
  }

  Future<String?> prepareInteractiveCommand(
    String cmd, {
    ContainerRefreshTarget target = ContainerRefreshTarget.containers,
  }) async {
    final generation = _refreshGeneration;
    final type = state.type;
    final containerHost = Stores.container.fetch(serverId, type);
    final sudo = _sudoCompleters[target]!;
    if (!sudo.isCompleted) {
      unawaited(_requiresSudo(sudo, type, target, containerHost));
    }
    final needSudo = await sudo.future;
    if (_isStaleRefresh(generation)) return null;
    return _wrap(cmd, sudo: needSudo, type: type, containerHost: containerHost);
  }

  /// Wrap commands with the container runtime host environment variable.
  String _wrap(
    String cmd, {
    bool sudo = false,
    required ContainerType type,
    required String? containerHost,
  }) => ffi.containerRuntimeCommand(
    command: cmd,
    runtimeName: type.name,
    containerHost: containerHost,
    sudo: sudo,
  );
}

/// An execution failure ready to show in the container page: what the machine
/// said, stderr first, without the batch's markers.
///
/// Incomplete output or a stream error means stdout may end in the middle of
/// an otherwise valid response, so it must not be presented as the reason for
/// the failure.
String containerExecErrorDetail(ExecResult result) =>
    ffi.containerUserFacingOutput(
      stderr: result.stderr,
      stdout: !result.outputIncomplete && result.streamError == null
          ? result.stdout
          : '',
    ) ??
    '${result.streamError ?? libL10n.fail}';
