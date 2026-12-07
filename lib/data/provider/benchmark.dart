import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:server_box/data/model/server/benchmark/benchmark_run.dart';
import 'package:server_box/data/model/server/benchmark/yabs_options.dart';
import 'package:server_box/data/model/server/server_exec.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/store/benchmark.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/src/rust/api/bench.dart' as ffi;

part 'benchmark.freezed.dart';
part 'benchmark.g.dart';

@freezed
abstract class BenchmarkState with _$BenchmarkState {
  const factory BenchmarkState({
    /// The run in flight, picked back up from storage when the page opens.
    BenchmarkRun? active,
    @Default(<BenchmarkRun>[]) List<BenchmarkRun> history,

    /// A start or a cancel is in progress. Not true while a run is going —
    /// that is [active], and the difference is whether a button should spin.
    @Default(false) bool isBusy,

    /// Why this app could not drive the run. Never yabs' own diagnostics.
    String? error,
  }) = _BenchmarkState;
}

/// Drives one server's benchmark: install, start, poll, finish.
///
/// **The run is detached and this only watches it.** yabs takes ten to twenty
/// minutes, which is longer than a phone keeps a connection, longer than the OS
/// leaves a backgrounded app running, and longer than anyone stares at a
/// screen. So the far side is asked to start the work in its own session and
/// this polls a directory — which means closing the page, locking the phone or
/// losing the network costs nothing, and reopening the page finds the run still
/// going. It also means the transport is not special: everything here is one
/// short command, so it works over SSH and over a monitor agent's `/exec`
/// without either knowing about the other.
@riverpod
class BenchmarkNotifier extends _$BenchmarkNotifier {
  late final String _serverId;
  Timer? _timer;

  BenchmarkStore get _store => Stores.benchmark;

  /// Keyed by the server's id, not by the whole [Spi].
  ///
  /// Nothing here reads a field of one: every use resolves the machine through
  /// `serverProvider(_serverId)`, which is where an edit lands anyway. Keying
  /// on the value meant renaming a server — or changing any field of it —
  /// disposed this notifier and built a new one, throwing away `isBusy` and any
  /// error on screen and restarting the poll cycle, in the middle of a run that
  /// takes a quarter of an hour. The run survived that, because it is detached
  /// and `build` picks it back up out of the store; nothing else did.
  @override
  BenchmarkState build(String serverId) {
    _serverId = serverId;
    ref.onDispose(() => _timer?.cancel());

    final active = _store.activeFor(serverId);
    // Polling starts on its own when there is something to poll: the run has
    // been going since before this page existed.
    if (active != null) _schedule(active, immediate: true);
    return BenchmarkState(
      active: active,
      history: _store.forServer(serverId),
    );
  }

  /// How often to ask, by how long the run has been going.
  ///
  /// Close together at the start, when the user is watching to see it take, and
  /// further apart later, when nothing happens for minutes at a time. Each poll
  /// carries the whole log — a few KB — so a fixed short interval would spend
  /// megabytes of someone's mobile data to watch a progress bar.
  static Duration _interval(Duration elapsed) {
    if (elapsed < const Duration(seconds: 30)) return const Duration(seconds: 3);
    if (elapsed < const Duration(minutes: 5)) return const Duration(seconds: 10);
    return const Duration(seconds: 20);
  }

  /// How long the launcher is given to record its pid before the run is
  /// called a failure. Generous: it writes it as its first act, so this only
  /// bounds the case where it never ran.
  static const _launchGrace = Duration(seconds: 30);

  /// Arms the next poll for [active], or disarms when there is nothing to poll.
  ///
  /// The run is a parameter rather than read from `state`. `build` has to start
  /// polling a run that was already going when this page opened, and at that
  /// moment `state` does not exist yet — reading it there threw
  /// `Tried to read the state of an uninitialized provider` and took the page
  /// down with it. Passing the run makes the dependency explicit and removes
  /// the only reason this had to care when it was called.
  void _schedule(BenchmarkRun? active, {bool immediate = false}) {
    _timer?.cancel();
    _timer = null;
    if (active == null) return;
    // `ref.onDispose` cancels the timer, so a timer armed *after* dispose is
    // one nothing will ever cancel — it would fire on a dead notifier and
    // throw `UnmountedRefException` out of a callback nobody awaits. Every
    // caller below is past an `await`, which is where the provider can have
    // gone: closing the tab disposes this while a poll is in flight.
    if (!ref.mounted) return;
    _timer = Timer(
      immediate ? Duration.zero : _interval(active.elapsed),
      _poll,
    );
  }

  /// Starts a run with exactly [options].
  ///
  /// Refuses when one is already going rather than starting a second: they
  /// would share a working directory, and two benchmarks on one machine measure
  /// each other.
  Future<void> start(YabsOptions options) async {
    if (state.active != null) return;
    state = state.copyWith(isBusy: true, error: null);

    try {
      final exec = await ref.read(serverProvider(_serverId).notifier).ensureExec();
      await _ensureScript(exec);

      final run = BenchmarkRun(
        id: 'bench_${DateTime.now().microsecondsSinceEpoch}',
        serverId: _serverId,
        startedAt: DateTime.now(),
        status: BenchmarkStatus.running,
        options: options,
        runDir: ffi.benchRunDir(options: options.rust),
      );

      final res = await exec.run(
        ffi.benchLauncher(options: options.rust),
        entry: ffi.benchStartEntry(options: options.rust, runId: run.id),
      );
      if (!ffi.benchStarted(output: res.combined)) {
        throw BenchmarkException(
          'The server did not confirm the run started: '
          '${res.exitCode} ${res.combined.trim()}',
        );
      }

      // Written only once the far side has confirmed. A row claiming a run that
      // was never started would be picked back up on every later open of this
      // page and polled forever.
      //
      // Written even when this provider is gone, and before the guard for that
      // reason: the run is going on the server either way, and the row is the
      // only thing that lets the next open of this page find it.
      _store.put(run);
      if (!ref.mounted) return;
      state = state.copyWith(
        active: run,
        history: _store.forServer(_serverId),
        isBusy: false,
      );
      _schedule(run, immediate: true);
    } catch (e, s) {
      Loggers.app.warning('Benchmark start failed', e, s);
      if (!ref.mounted) return;
      state = state.copyWith(isBusy: false, error: '$e');
    }
  }

  /// Uploads the script unless this version is already there.
  ///
  /// The probe is a separate round trip on purpose: the script is 50 KB, and
  /// over a monitor agent that is 50 KB of request body every time somebody
  /// runs a benchmark. The filename carries the version, so "present" means
  /// "the right one".
  static String? _scriptCache;

  /// The vendored yabs (`assets/yabs.b64`, shipped rather than fetched — see
  /// `sbm_parser::bench`), decoded once per process.
  static Future<String> _script() async {
    if (_scriptCache case final cached?) return cached;
    final decoded = await ffi.benchDecodeAsset(encoded: await rootBundle.loadString('assets/yabs.b64'));
    if (decoded == null) throw StateError('The bundled benchmark script does not decode');
    return _scriptCache = decoded;
  }

  Future<void> _ensureScript(CommandExec exec) async {
    final probe = await exec.run(ffi.benchProbeCommand());
    if (ffi.benchScriptPresent(output: probe.combined)) return;

    final res = await exec.run(
      await _script(),
      entry: ffi.benchInstallEntry(),
    );
    if (!ffi.benchScriptInstalled(output: res.combined)) {
      throw BenchmarkException(
        'Could not install the benchmark script: '
        '${res.exitCode} ${res.combined.trim()}',
      );
    }
  }

  Future<void> _poll() async {
    // Reached from a timer and from [cancel]'s far side, both of which can
    // outlive the provider. Reading `state` on a disposed one throws.
    if (!ref.mounted) return;
    final active = state.active;
    if (active == null) return;

    final ffi.BenchPoll poll;
    try {
      final exec = await ref.read(serverProvider(_serverId).notifier).ensureExec();
      final res = await exec.run(ffi.benchPollCommand(runDir: active.runDir));
      poll = ffi.benchParsePoll(output: res.combined);
    } catch (e) {
      // Not a failure of the run. The benchmark is in its own session on the
      // far side and does not care that this device briefly could not reach it,
      // so the record is left alone and the next tick tries again.
      Loggers.app.info('Benchmark poll failed, will retry: $e');
      // Recorded on the run rather than swallowed. The retry is right — the
      // benchmark is not this device's connection — but a page that shows a
      // spinner while every poll fails is telling the user the run is fine.
      final noted = active.copyWith(pollError: '$e');
      if (!ref.mounted) return;
      state = state.copyWith(active: noted);
      _schedule(noted);
      return;
    }
    // No blanket guard from here down, on purpose. What follows decides
    // whether the run is *over*, and that answer belongs in the store whether
    // or not this page is still open — a fifteen-minute benchmark whose last
    // poll landed as the user closed the tab would otherwise leave a row that
    // still says `running`, with the result it had already fetched thrown
    // away. Only the `state` writes below are guarded; `_schedule` and
    // `_cleanup` guard themselves, and `_finish` writes its row before its own
    // guard.
    if (!poll.answered) {
      // The command produced nothing this app recognises: a monitor agent hit
      // its own timeout, a shell was killed, a proxy answered instead. None of
      // those says anything about the benchmark, which is in its own session on
      // the far side.
      Loggers.app.info('Benchmark poll produced no state, will retry');
      final noted = active.copyWith(
        pollError: 'The server did not answer the poll',
      );
      if (ref.mounted) state = state.copyWith(active: noted);
      _schedule(noted);
      return;
    }

    if (!poll.launcherStarted) {
      // The start command creates the directory and returns the moment it has
      // backgrounded the launcher, so this poll can beat the launcher to its
      // first line. That is not a dead run, and treating it as one failed
      // benchmarks before they began.
      //
      // Bounded, because a launcher that never runs at all looks the same:
      // past the grace period there is nothing left to wait for.
      if (active.elapsed < _launchGrace) {
        _schedule(active);
        return;
      }
      _finish(
        active.copyWith(
          status: BenchmarkStatus.failed,
          finishedAt: DateTime.now(),
          error: 'The run never started',
        ),
      );
      return;
    }

    if (!poll.dirExists) {
      // The directory is gone: something removed it, or the options were
      // edited so this is now looking somewhere the run never was. Either way
      // there is nothing left to watch.
      _finish(
        active.copyWith(
          status: BenchmarkStatus.failed,
          finishedAt: DateTime.now(),
          error: 'The run directory is gone',
        ),
      );
      return;
    }

    var updated = active.copyWith(
      log: poll.log.isEmpty ? active.log : poll.log,
      resultJson: poll.resultJson,
      processes: poll.processes,
      // This poll answered, so whatever the last one could not do is history.
      pollError: '',
    );

    if (poll.diedWithoutReporting) {
      // No exit file and no process. A Geekbench run on a small VPS gets killed
      // by the OOM killer exactly like this, and it is worth naming because the
      // log stops mid-phase with nothing explaining why.
      _finish(
        updated.copyWith(
          status: BenchmarkStatus.failed,
          finishedAt: DateTime.now(),
          error: 'The run stopped without reporting an exit code',
        ),
      );
      return;
    }

    if (!poll.finished) {
      _store.put(updated);
      if (ref.mounted) state = state.copyWith(active: updated);
      _schedule(updated);
      return;
    }

    final code = poll.exitCode!;
    updated = updated.copyWith(
      exitCode: code,
      finishedAt: DateTime.now(),
      status: switch (code) {
        0 => BenchmarkStatus.completed,
        _ when code == ffi.benchCancelledExitCode() => BenchmarkStatus.cancelled,
        _ => BenchmarkStatus.failed,
      },
    );
    _finish(updated);
  }

  /// Records a terminal state and clears the far side.
  ///
  /// Cleanup is best effort and never blocks the result: the bytes are already
  /// here, and a benchmark the user waited fifteen minutes for must not be
  /// withheld because a `rm` failed.
  void _finish(BenchmarkRun run) {
    _timer?.cancel();
    _timer = null;
    // Before the guard: the result is the thing the user waited for, and it
    // belongs in the store whether or not this page is still open.
    _store.put(run);
    if (!ref.mounted) return;
    state = state.copyWith(
      active: null,
      history: _store.forServer(_serverId),
      isBusy: false,
    );
    unawaited(_cleanup(run));
  }

  Future<void> _cleanup(BenchmarkRun run) async {
    // It needs a `ref` to reach the server, so a provider disposed as the run
    // ended cannot do it. The cost is a run directory left on the machine,
    // which is what this method is best effort about anyway; the alternative
    // is an `UnmountedRefException` out of an unawaited future.
    if (!ref.mounted) return;
    try {
      final exec = await ref.read(serverProvider(_serverId).notifier).ensureExec();
      // None for a directory this could not have made: nothing to remove.
      final command = ffi.benchCleanupCommand(runDir: run.runDir, runId: run.id);
      if (command != null) await exec.run(command);
    } catch (e) {
      // Worth a line: what is left behind is a 2 GB fio file when the run was
      // cancelled mid-disk-test, and the user has no other way to learn it is
      // there.
      Loggers.app.warning('Benchmark cleanup failed for ${run.runDir}: $e');
    }
  }

  /// Stops the run and waits to see it stop.
  ///
  /// When [runId] is supplied, the cancellation is skipped if the active run
  /// has since changed to a different run.
  Future<void> cancel({String? runId}) async {
    final active = state.active;
    if (active == null) return;
    if (runId != null && active.id != runId) return;
    state = state.copyWith(isBusy: true);
    _timer?.cancel();

    try {
      final exec = await ref.read(serverProvider(_serverId).notifier).ensureExec();
      await exec.run(ffi.benchCancelCommand(runDir: active.runDir));
    } catch (e, s) {
      Loggers.app.warning('Benchmark cancel failed', e, s);
      if (!ref.mounted) return;
      state = state.copyWith(isBusy: false, error: '$e');
      _schedule(active);
      return;
    }
    if (!ref.mounted) return;

    // The exit file the cancel command wrote is what turns the record
    // terminal, so the state comes from a poll like any other rather than
    // being assumed here.
    state = state.copyWith(isBusy: false);
    await _poll();
  }

  /// Forgets one stored run.
  void remove(String id) {
    _store.remove(id);
    state = state.copyWith(history: _store.forServer(_serverId));
  }

  void clearError() => state = state.copyWith(error: null);
}

/// Failure while installing or starting a remote benchmark run.
class BenchmarkException implements Exception {
  const BenchmarkException(this.message);

  final String message;

  @override
  String toString() => message;
}
