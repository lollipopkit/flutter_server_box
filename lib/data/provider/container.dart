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
import 'package:server_box/data/model/server/system.dart';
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

final class _RefreshAborted implements Exception {
  const _RefreshAborted({this.restart = false});

  final bool restart;
}

typedef _PendingRefresh = ({
  bool isAuto,
  String? password,
  Completer<ContainerErr?> completer,
});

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

  /// Saved sudo password that sudo has already rejected for this server.
  /// Tracked by value rather than a boolean so editing the saved password in
  /// ServerEditPage takes effect immediately and a manually typed password
  /// succeeding never unblocks a known-bad saved password (#2168).
  String? _rejectedSavedPassword;

  /// The command holding [ContainerState.runLog]. Kept apart from the refresh
  /// generation: a refresh restarted by a server change supersedes the
  /// command's output, but only the command can release the log it holds.
  Object? _runOwner;

  /// A refresh asked for while another ran, one per target: queued requests
  /// for different targets never displace each other.
  final _pending = <ContainerRefreshTarget, _PendingRefresh>{};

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
    Stores.container.setType(serverId, type);
    return true;
  }

  void resetSudoProbe() {
    _resetSudoProbe();
    _runOwner = null;
    state = state.copyWith(isBusy: false, runLog: null);
  }

  void _clearPendingRefresh() {
    final pending = [..._pending.values];
    _pending.clear();
    for (final p in pending) {
      if (!p.completer.isCompleted) p.completer.complete(null);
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
    _rejectedSavedPassword = null;
    return ++_refreshGeneration;
  }

  Future<ContainerErr?> _queueRefresh(
    ContainerRefreshTarget target,
    bool isAuto, {
    String? password,
  }) {
    final pending = _pending[target];
    final completer = pending?.completer ?? Completer<ContainerErr?>();
    _pending[target] = (
      isAuto: isAuto && (pending?.isAuto ?? true),
      password: password ?? pending?.password,
      completer: completer,
    );
    return completer.future;
  }

  bool _isStaleRefresh(int generation) {
    return generation != _refreshGeneration || !ref.mounted;
  }

  /// Retries [target] against the edited server. A request queued behind the
  /// superseded refresh is carried over without its password, which was typed
  /// for the previous configuration.
  Future<ContainerErr?> _restartAfterServerChange(
    ContainerRefreshTarget target,
    bool isAuto,
  ) async {
    final carried = Map.of(_pending);
    _pending.clear();
    _resetSudoProbe();
    if (!ref.mounted) {
      for (final p in carried.values) {
        p.completer.complete(null);
      }
      return null;
    }
    for (final MapEntry(key: t, value: p) in carried.entries) {
      _pending[t] = (isAuto: p.isAuto, password: null, completer: p.completer);
    }
    // The version belongs to the runtime on the previous host.
    state = state.copyWith(isBusy: false, version: null);
    return refresh(target, isAuto: isAuto, generation: _refreshGeneration);
  }

  Future<void> _requiresSudo(
    Completer<bool> completer,
    ContainerType type,
    ContainerRefreshTarget target,
    String? containerHost,
  ) async {
    /// Podman is rootless, and Windows has no POSIX sudo.
    if (type == ContainerType.podman || _isWindows) {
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
          ffi.containerCommand(
            runtimeName: type.name,
            kind: probe,
            isWindows: _isWindows,
          ),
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
  String? _unattendedSudoPassword() {
    if (SudoPassword.typed(serverId) case final typed?) return typed;
    final saved = SudoPassword.saved(serverId);
    if (saved == null || saved == _rejectedSavedPassword) return null;
    return saved;
  }

  void _recordSudoRejection(String? sentPassword) {
    if (sentPassword == null) return;
    if (sentPassword == SudoPassword.saved(serverId)) {
      _rejectedSavedPassword = sentPassword;
    }
    SudoPassword.forget(serverId, onlyIf: sentPassword);
  }

  Future<void> refreshDiskUsage() async {
    final generation = _refreshGeneration;
    final type = state.type;
    final containerHost = Stores.container.fetch(serverId, type);
    final sudo = _sudoCompleters[ContainerRefreshTarget.containers]!;
    final needSudo = sudo.isCompleted && await sudo.future;
    if (_isStaleRefresh(generation)) return;
    final password = needSudo ? _unattendedSudoPassword() : null;
    if (needSudo && password == null) return;

    try {
      final exec = await ref.read(serverProvider(serverId).notifier).ensureExec();
      if (_isStaleRefresh(generation)) return;
      final result = await exec.runWithSudo(
        _wrap(
          ffi.containerCommand(
            runtimeName: type.name,
            kind: 'df',
            isWindows: _isWindows,
          ),
          sudo: needSudo,
          type: type,
          containerHost: containerHost,
        ),
        password: password,
      );
      if (_isStaleRefresh(generation)) return;
      if (needSudo && result.sudoRejected) {
        _recordSudoRejection(password);
        return;
      }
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
    String? sentPassword,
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
      _recordSudoRejection(sentPassword);
      return ContainerErr(
        type: ContainerErrType.sudoPasswordIncorrect,
        message: l10n.containerSudoPasswordIncorrect,
      );
    }
    if (needSudo &&
        result.succeeded &&
        sentPassword != null &&
        sentPassword == _rejectedSavedPassword) {
      _rejectedSavedPassword = null;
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

  void _ensureRefreshCurrent(int generation, {bool Function()? serverChanged}) {
    if (_isStaleRefresh(generation)) throw const _RefreshAborted();
    if (serverChanged?.call() ?? false) {
      throw const _RefreshAborted(restart: true);
    }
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
    // A request queued for this target is answered by this run.
    final joined = _pending.remove(target);
    ContainerErr? err;
    try {
      return err = await _refreshNow(
        target,
        isAuto: isAuto && (joined?.isAuto ?? true),
        generation: generation,
        password: password ?? joined?.password,
      );
    } finally {
      if (joined != null && !joined.completer.isCompleted) joined.completer.complete(err);
    }
  }

  Future<ContainerErr?> _refreshNow(
    ContainerRefreshTarget target, {
    required bool isAuto,
    int? generation,
    String? password,
  }) async {
    _refreshing = true;
    final refreshGeneration = generation ?? _refreshGeneration;
    var shouldFinish = true;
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
      _ensureRefreshCurrent(refreshGeneration, serverChanged: serverChanged);

      /// If sudo is required and auto refresh is enabled, skip the refresh
      /// when no session or unrejected saved password is available: it would
      /// ask again and again or keep sending a password sudo already refused.
      if (needSudo &&
          isAuto &&
          password == null &&
          _unattendedSudoPassword() == null) {
        return null;
      }

      final sudoPassword = needSudo
          ? (password ?? SudoPassword.known(serverId))
          : null;
      if (needSudo && sudoPassword == null) {
        final err = ContainerErr(
          type: ContainerErrType.sudoPasswordRequired,
          message: l10n.containerSudoPasswordRequired,
        );
        _setRefreshError(target, err);
        return err;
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
          isWindows: _isWindows,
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
        _ensureRefreshCurrent(
          refreshGeneration,
          serverChanged: () => serverChanged() || !serverNotifier.isExecCurrent(exec, spi),
        );
        result = await exec.runWithSudo(cmd, password: sudoPassword);
        _ensureRefreshCurrent(
          refreshGeneration,
          serverChanged: () => serverChanged() || !serverNotifier.isExecCurrent(exec, spi),
        );
      } on _RefreshAborted {
        rethrow;
      } catch (e, trace) {
        _ensureRefreshCurrent(refreshGeneration, serverChanged: serverChanged);
        Loggers.app.warning('Container refresh execution failed', e, trace);
        final err = ContainerErr(
          type: ContainerErrType.noClient,
          message: '$e',
        );
        // Nothing ran at all — a connection that could not be opened, an agent
        // that refused. Told apart from a command that ran and failed, which
        // is what `unknown` is for.
        _setRefreshError(target, err);
        return err;
      }

      if (_classifyExecError(
            result,
            type: type,
            needSudo: needSudo,
            isRefresh: true,
            sentPassword: sudoPassword,
          )
          case final err?) {
        _setRefreshError(target, err);
        return err;
      }

      return await _parseRefreshOutput(
        target,
        type: type,
        commands: commands,
        separator: separator,
        raw: result.stdout,
        errOut: result.stderr,
        refreshGeneration: refreshGeneration,
        serverChanged: serverChanged,
      );
    } on _RefreshAborted catch (aborted) {
      shouldFinish = false;
      return aborted.restart
          ? await _restartAfterServerChange(target, isAuto)
          : null;
    } finally {
      if (shouldFinish) await _finishRefresh(refreshGeneration);
    }
  }

  Future<ContainerErr?> _parseRefreshOutput(
    ContainerRefreshTarget target, {
    required ContainerType type,
    required List<String> commands,
    required String separator,
    required String raw,
    required String errOut,
    required int refreshGeneration,
    required bool Function() serverChanged,
  }) async {
    // Before parsing: a `podman` answering as `docker` answers every command
    // successfully, so nothing downstream would notice.
    if (ffi.containerIsPodmanEmulation(stderr: errOut)) {
      final err = ContainerErr(
        type: ContainerErrType.podmanDetected,
        message: l10n.podmanDockerEmulationDetected,
      );
      _setRefreshError(target, err);
      return err;
    }

    // Every command must contribute one segment; otherwise results cannot be
    // matched safely to command types.
    final segments = raw.split(separator);
    if (segments.length != commands.length) {
      final err = ContainerErr(
        type: ContainerErrType.segmentsNotMatch,
        message: l10n.containerSegmentsMismatch(segments.length),
      );
      _setRefreshError(target, err);
      Loggers.app.warning('Container segments: ${segments.length}\n$raw');
      return err;
    }
    final output = <String, String>{
      for (var index = 0; index < commands.length; index++)
        commands[index]: segments[index],
    };

    // Parsed before anything is applied: the parse is the one await here, and
    // a batch superseded during it must leave the state as it found it.
    // Version is parsed only until it has been cached for the runtime.
    final verRaw = output['version'];
    final parsedVersion = verRaw == null
        ? null
        : ffi.containerParseVersion(raw: verRaw);
    final version = parsedVersion ?? state.version;
    List<ContainerPs>? items;
    List<ContainerImg>? images;
    Object? parseError;
    StackTrace? parseTrace;
    try {
      switch (target) {
        // ps, with each container's stats row when they were asked for. Rows
        // either cannot read are skipped rather than emptying the list.
        case ContainerRefreshTarget.containers:
          items = (await ffi.containerParsePs(
            runtimeName: type.name,
            ps: output['ps']!,
            stats: output['stats'],
            version: version,
          )).map(ContainerPs.fromFfi).toList();
        case ContainerRefreshTarget.images:
          images = (await ffi.containerParseImages(
            runtimeName: type.name,
            raw: output['images']!,
          )).map(ContainerImg.fromFfi).toList();
      }
    } catch (e, trace) {
      parseError = e;
      parseTrace = trace;
    }
    _ensureRefreshCurrent(refreshGeneration, serverChanged: serverChanged);

    // The runtime answered in full, so whatever was wrong last time is over.
    // Cleared here rather than at the start of a refresh, which is what kept a
    // failure on screen through a retry that only reproduced it — and here
    // rather than in the version branch below, which is skipped once the
    // version is cached, so a recovered server kept showing a dead daemon.
    _clearRefreshError(target);
    state = state.copyWith(version: version);

    ContainerErr? refreshErr;
    if (verRaw != null && parsedVersion == null) {
      refreshErr = ContainerErr(
        type: ContainerErrType.invalidVersion,
        message: verRaw.trim().isEmpty ? libL10n.empty : verRaw.trim(),
      );
      _setRefreshError(target, refreshErr, clearData: false);
      Loggers.app.warning('Container version unreadable: $verRaw');
    }
    if (parseError != null) {
      Loggers.app.warning('Container ${target.name} failed', parseError, parseTrace);
      if (refreshErr == null) {
        refreshErr = ContainerErr(
          type: switch (target) {
            ContainerRefreshTarget.containers => ContainerErrType.parsePs,
            ContainerRefreshTarget.images => ContainerErrType.parseImages,
          },
          message: '$parseError',
        );
        _setRefreshError(target, refreshErr);
      }
    } else {
      state = switch (target) {
        ContainerRefreshTarget.containers => state.copyWith(items: items),
        ContainerRefreshTarget.images => state.copyWith(images: images),
      };
    }
    return refreshErr;
  }

  Future<void> _finishRefresh(int generation) async {
    // A superseded refresh leaves the guard alone: [_resetSudoProbe] lifted it
    // when superseding, and it now belongs to the refresh that replaced this.
    if (_isStaleRefresh(generation)) return;
    _refreshing = false;
    state = state.copyWith(isBusy: false);
    await _refreshPendingIfNeeded(generation);
  }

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
    if (_pending.isEmpty || state.isBusy || state.runLog != null) return;
    // The refresh takes the queued request for its target and answers it; the
    // rest follow from its own finish.
    await refresh(_pending.keys.first, isAuto: true, generation: generation);
  }

  String get _runtime => state.type.name;

  bool get _isWindows {
    final server = ref.read(serverProvider(serverId));
    return (server.spi.customSystemType ?? server.status.system) ==
        SystemType.windows;
  }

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
      isWindows: _isWindows,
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
    ffi.containerImageRemoveCommand(
      runtimeName: _runtime,
      id: id,
      isWindows: _isWindows,
    ),
    refreshTarget: ContainerRefreshTarget.images,
    password: password,
  );

  Future<ContainerErr?> pullImage(String reference, {String? password}) => run(
    ffi.containerImagePullCommand(
      runtimeName: _runtime,
      reference: reference,
      isWindows: _isWindows,
    ),
    refreshTarget: ContainerRefreshTarget.images,
    password: password,
  );

  /// The command [pruneImages] runs, for the dialog that asks first.
  String imagePruneCommand({bool allUnused = false}) =>
      ffi.containerImagePruneCommand(
        runtimeName: _runtime,
        allUnused: allUnused,
        isWindows: _isWindows,
      );

  /// The command [pruneSystem] runs, for the dialog that asks first.
  String systemPruneCommand({
    bool allUnusedImages = false,
    bool includeVolumes = false,
  }) => ffi.containerSystemPruneCommand(
    runtimeName: _runtime,
    allUnusedImages: allUnusedImages,
    includeVolumes: includeVolumes,
    isWindows: _isWindows,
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
    isWindows: _isWindows,
  );

  String logsCommand(String id) => ffi.containerLogsCommand(
    runtimeName: _runtime,
    id: id,
    isWindows: _isWindows,
  );

  String shellCommand(String id) => ffi.containerShellCommand(
    runtimeName: _runtime,
    id: id,
    isWindows: _isWindows,
  );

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
    final normalizedCmd = cmd.startsWith('& ') ? cmd.substring(2) : cmd;
    final verb = Diag.enabled
        ? Redact.command(
            normalizedCmd.startsWith('$engine ')
                ? normalizedCmd.substring(engine.length + 1)
                : normalizedCmd,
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
    final owner = _runOwner = Object();

    final generation = _refreshGeneration;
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
      if (_isStaleRefresh(generation)) return null;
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
        if (_isStaleRefresh(generation)) return null;
        result = await exec.runWithSudo(
          _wrap(cmd, sudo: needSudo, type: type, containerHost: containerHost),
          password: sudoPassword,
          onStdout: appendOutput,
          onStderr: appendOutput,
        );
      } catch (e, trace) {
        if (_isStaleRefresh(generation)) return null;
        Loggers.app.warning('Container command execution failed', e, trace);
        return ContainerErr(type: ContainerErrType.unknown, message: '$e');
      }

      if (_isStaleRefresh(generation)) return null;

      if (_classifyExecError(
            result,
            type: type,
            needSudo: needSudo,
            isRefresh: false,
            sentPassword: sudoPassword,
          )
          case final err?) {
        return err;
      }

      finishRefreshTarget = refreshTarget;
      return null;
    } finally {
      await _finishRun(
        owner,
        refreshTarget: finishRefreshTarget,
        password: password,
      );
    }
  }

  /// Releases [owner]'s log, even after a server change superseded the
  /// command: a refresh queued behind the log waits for exactly this.
  Future<void> _finishRun(
    Object owner, {
    ContainerRefreshTarget? refreshTarget,
    String? password,
  }) async {
    if (!ref.mounted || !identical(_runOwner, owner)) return;
    _runOwner = null;
    state = state.copyWith(runLog: null);
    if (refreshTarget != null) {
      await refresh(refreshTarget, password: password);
    } else {
      await _refreshPendingIfNeeded(_refreshGeneration);
    }
  }

  Future<({String command, bool needSudo})?> prepareInteractiveCommand(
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
    if (!needSudo || _isWindows) {
      return (
        command: _wrap(cmd, sudo: false, type: type, containerHost: containerHost),
        needSudo: false,
      );
    }
    // Interactive terminal commands run in a PTY where sudo prints its own
    // prompt (do not use `sudo -S -p ''`, which hides the prompt and prevents
    // the terminal sudo key and `_answerSudo` from detecting it) (#2168).
    final envArgs = [
      'LANG=en_US.UTF-8',
      if (containerHost != null && containerHost.isNotEmpty)
        "${type == ContainerType.podman ? 'CONTAINER_HOST' : 'DOCKER_HOST'}='${containerHost.replaceAll("'", "'\\''")}'",
    ];
    return (
      command: 'sudo env ${envArgs.join(' ')} $cmd',
      needSudo: true,
    );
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
    isWindows: _isWindows,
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
