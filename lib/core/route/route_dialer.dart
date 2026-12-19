import 'dart:async';
import 'dart:io';

import 'package:dartssh2/dartssh2.dart' show SSHAuthError;
import 'package:server_box/core/cloudflare/errors.dart';
import 'package:server_box/core/monitor/http.dart';
import 'package:server_box/core/route/connection.dart';
import 'package:server_box/core/route/dial_cancel.dart';
import 'package:server_box/core/route/dial_trace.dart';
import 'package:server_box/core/route/dial_trace_exporter.dart';
import 'package:server_box/core/route/failures.dart';
import 'package:server_box/core/route/node_dialers.dart';
import 'package:server_box/core/ssh/noninteractive.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/route_graph.dart';
import 'package:server_box/data/model/route/server_route.dart';
import 'package:server_box/data/res/build_data.dart';

/// Custom destination verification/authentication hooks for unit testing race
/// semantics cleanly without requiring live SSH/HTTP daemons.
typedef SshCandidateVerifier =
    Future<VerifiedSshHandle> Function(
      RouteCandidate candidate, {
      required RouteDialContext context,
      required Set<String> siblingNodeIds,
      required DialCancel cancel,
      Future<void> Function()? beforeFirstContactPrompt,
    });

typedef SshCandidateAuthenticator =
    Future<SshConnection> Function(
      RouteCandidate candidate,
      VerifiedSshHandle verified, {
      required DialCancel cancel,
    });

typedef MonitorCandidateVerifier =
    Future<MonitorHttpClient> Function(
      RouteCandidate candidate, {
      required DialCancel cancel,
    });

typedef MonitorCandidateAuthenticator =
    Future<MonitorConnection> Function(
      RouteCandidate candidate,
      MonitorHttpClient client, {
      required DialCancel cancel,
    });

/// Executes [RouteCandidate] lists sequentially or via Happy Eyeballs racing
/// (#2107 Strategy & Failures).
///
/// Key invariants:
/// - Consecutive same-protocol runs (`SshNode`, `MonitorNode`, `LocalNode`) run
///   in order; racing occurs only within a same-protocol run so a less capable
///   protocol never wins on a faster handshake.
/// - Races verify up to host-key check (SSH) or TLS + `/health` (Monitor)
///   without sending credentials; authentication runs once on the winner.
/// - First-contact candidates wait while any recorded-key candidate is in
///   flight, then prompt one at a time in route order.
/// - `CommandNode` and hops requiring user interaction never race; they run
///   sequentially only after all raceable candidates fail.
/// - Slow-start device hops (`TailcatNode` or cold `TailscaleNode`) launch
///   after fast candidates in a race.
/// - Failures prune remaining candidates by typed class: host key mismatch /
///   proxy denial exclude by node; auth failure excludes by credential; user
///   decision / configuration stop immediately.
final class RouteDialer {
  /// Every SSH destination among [candidates]: a host key one of them pins is
  /// accepted on the others, since the KEX signature proves the same private
  /// key (#2107 Strategy).
  static Set<String> sshSiblingIdsOf(Iterable<RouteCandidate> candidates) => {
    for (final c in candidates)
      if (c.destinationOrNull case final SshNode n) n.id,
  };

  const RouteDialer({
    this.raceStagger = const Duration(milliseconds: 250),
    this.verifySsh,
    this.authenticateSsh,
    this.verifyMonitor,
    this.authenticateMonitor,
  });

  /// RFC 8305 Happy Eyeballs stagger interval between consecutive race launches.
  final Duration raceStagger;

  final SshCandidateVerifier? verifySsh;
  final SshCandidateAuthenticator? authenticateSsh;
  final MonitorCandidateVerifier? verifyMonitor;
  final MonitorCandidateAuthenticator? authenticateMonitor;

  /// Dials [candidates] according to [mode] and returns the winning
  /// [RouteDialResult], or throws [RouteDialException] with every typed failure.
  Future<RouteDialResult> dial(
    List<RouteCandidate> candidates, {
    required RouteDialContext context,
    DialMode mode = DialMode.sequential,
    DialCancel? cancel,
    DialTraceBuffer? traceBuffer,
  }) async {
    final rootCancel = cancel ?? DialCancel();
    // Do not pollute the ring buffer when the caller cancelled before dialing.
    rootCancel.throwIfCancelled();

    final targetBuffer = traceBuffer ?? DialTraceBuffer.shared;
    final startServerGen = targetBuffer.generationOf(context.spi.id);
    final startGlobalGen = targetBuffer.globalGeneration;
    final dialStarted = DateTime.now().toUtc();
    final dialStopwatch = Stopwatch()..start();
    final probeEpoch = DialNetworkProbe.epoch;
    List<DialNetworkKind>? resolvedNetworks;
    unawaited(
      DialNetworkProbe.detect().then(
        (v) {
          if (DialNetworkProbe.epoch == probeEpoch) {
            resolvedNetworks = v;
          }
        },
        onError: (Object _) {},
      ),
    );
    final attemptTraces = <DialAttemptTrace>[];
    final routeIndexOf = <RouteCandidate, int>{
      for (var i = 0; i < candidates.length; i++) candidates[i]: i,
    };

    Future<void> emitTrace({required bool succeeded}) async {
      dialStopwatch.stop();
      if (resolvedNetworks == null && DialNetworkProbe.epoch == probeEpoch) {
        await Future<void>.microtask(() {});
      }
      final networks = DialNetworkProbe.epoch != probeEpoch
          ? DialNetworkProbe.cachedOrUnknown
          : (resolvedNetworks ?? DialNetworkProbe.cachedOrUnknown);
      final rawTrace = DialTrace(
        serverId: context.spi.id,
        timestamp: dialStarted,
        mode: mode,
        totalDurationMs: dialStopwatch.elapsedMilliseconds,
        succeeded: succeeded,
        networks: networks,
        appVersion: '1.0.${BuildData.build}',
        platform: Platform.operatingSystem,
        osVersion: Platform.operatingSystemVersion,
        attempts: List.unmodifiable(attemptTraces),
      );
      final redacted = DialTraceExporter.redactTraceForContext(
        rawTrace,
        spi: context.spi,
        nodes: context.nodesById.values,
        credentials: context.credentialsById.values,
        tailscaleAccounts: context.tailscaleAccountsById.values,
        privateKeyPems: context.privateKeysByKeyId?.values ?? const [],
        cloudflareTokensByHost: context.cloudflareTokens,
      );
      targetBuffer.record(
        redacted,
        expectedGeneration: startServerGen,
        expectedGlobalGeneration: startGlobalGen,
      );
    }

    var succeeded = false;
    try {
      if (candidates.isEmpty) {
        final err = RouteConfigurationException(
          'No enabled routes for server ${context.spi.name}',
        );
        attemptTraces.add(
          DialAttemptTrace(
            routeIndex: 0,
            hops: const [],
            durationMs: 0,
            succeeded: false,
            failureClass: DialFailureClass.configuration,
            failingStage: DialStage.config,
            error: err.toString(),
          ),
        );
        throw RouteDialException(const []);
      }

      final failures = <RouteAttemptFailure>[];
      final excludedNodes = <String>{};
      final excludedCredentials = <String>{};

      final sshSiblingIds = sshSiblingIdsOf(candidates);

      // Partition into consecutive same-protocol runs (#2107 Strategy).
      final runs = _partitionProtocolRuns(candidates);
      // The pending candidate dialing stopped at, reported after any recovery.
      RouteCandidate? stoppedAt;

      for (var runIdx = 0; runIdx < runs.length; runIdx++) {
        final run = runs[runIdx];
        final isLastRun = runIdx == runs.length - 1;
        rootCancel.throwIfCancelled();

        // A pending/invalid candidate fails closed when dialing reaches it
        // (#2107 Failures): the routes before it are tried, none after it.
        final pendingIdx = run.indexWhere((c) => c.isPending);
        final reachable = pendingIdx < 0 ? run : run.sublist(0, pendingIdx);

        final eligible = _filterEligible(
          reachable,
          excludedNodes: excludedNodes,
          excludedCredentials: excludedCredentials,
        );
        if (eligible.isEmpty) {
          if (pendingIdx >= 0) {
            stoppedAt = run[pendingIdx];
            break;
          }
          continue;
        }

        final Connection? winner;
        if (mode == DialMode.race &&
            eligible.length > 1 &&
            eligible.first.destination is! LocalNode) {
          winner = await _dialRunRace(
            eligible,
            context: context,
            sshSiblingIds: sshSiblingIds,
            excludedNodes: excludedNodes,
            excludedCredentials: excludedCredentials,
            failures: failures,
            parentCancel: rootCancel,
            routeIndexOf: routeIndexOf,
            attemptTraces: attemptTraces,
            dialStopwatch: dialStopwatch,
            allowImmediateMismatchPrompt: isLastRun,
          );
        } else {
          winner = await _dialRunSequential(
            eligible,
            context: context,
            sshSiblingIds: sshSiblingIds,
            excludedNodes: excludedNodes,
            excludedCredentials: excludedCredentials,
            failures: failures,
            parentCancel: rootCancel,
            routeIndexOf: routeIndexOf,
            attemptTraces: attemptTraces,
            dialStopwatch: dialStopwatch,
            allowImmediateMismatchPrompt: isLastRun,
          );
        }

        if (winner != null) {
          succeeded = true;
          return RouteDialResult(
            connection: winner,
            priorFailures: List.unmodifiable(failures),
          );
        }
        if (pendingIdx >= 0) {
          stoppedAt = run[pendingIdx];
          break;
        }
      }

      rootCancel.throwIfCancelled();

      // Interactive recovery when every route failed and at least one SSH node
      // (destination or upstream bastion hop) hit a host-key mismatch (e.g.
      // reinstalled server/bastion): prompt once to confirm key replacement
      // instead of stranding the user, while skipping any candidate whose chain
      // references a credential already excluded after an auth failure.
      if (context.unattended == null && context.returnHostKeyMismatchDirectly) {
        RouteCandidate? retryCandidate;
        for (final failure in failures) {
          if (failure.failureClass != DialFailureClass.verificationMismatch) {
            continue;
          }
          final failingNodeId = failure.failingNodeId;
          final match = candidates.where((c) {
            if (c.isPending || c.route.nodeId != failure.route.nodeId) {
              return false;
            }
            final hasMismatchedSshNode = c.chain.any(
              (n) =>
                  n is SshNode &&
                  (failingNodeId == null || n.id == failingNodeId),
            );
            if (!hasMismatchedSshNode) return false;
            // Only the mismatched node's own exclusion is lifted.
            return !c.chain.any(
              (n) =>
                  (n.id != failingNodeId && excludedNodes.contains(n.id)) ||
                  (n.credentialId != null &&
                      excludedCredentials.contains(n.credentialId!)),
            );
          }).firstOrNull;
          if (match != null) {
            retryCandidate = match;
            break;
          }
        }
        if (retryCandidate != null) {
          final attemptCancel = DialCancel.child(rootCancel);
          var tracker = CandidateTraceTracker(
            routeIndex: routeIndexOf[retryCandidate] ?? 0,
            candidate: retryCandidate,
            startOffsetMs: dialStopwatch.elapsedMilliseconds,
          );
          try {
            final conn = await _dialSingleCandidate(
              retryCandidate,
              context: context.withMismatchPrompt(),
              sshSiblingIds: sshSiblingIds,
              cancel: attemptCancel,
              trace: tracker,
              attemptTraces: attemptTraces,
              dialStopwatch: dialStopwatch,
              onTrackerReplaced: (next) => tracker = next,
            );
            attemptTraces.add(tracker.finishSuccess());
            succeeded = true;
            return RouteDialResult(
              connection: conn,
              priorFailures: List.unmodifiable(failures),
            );
          } catch (e, s) {
            attemptCancel.cancel();
            _recordAndApplyFailure(
              retryCandidate,
              e,
              s,
              excludedNodes: excludedNodes,
              excludedCredentials: excludedCredentials,
              failures: failures,
              tracker: tracker,
              attemptTraces: attemptTraces,
            );
          } finally {
            attemptCancel.detach();
          }
        }
      }

      if (stoppedAt != null) {
        _recordPending(
          stoppedAt,
          failures,
          routeIndex: routeIndexOf[stoppedAt] ?? 0,
          attemptTraces: attemptTraces,
          startOffsetMs: dialStopwatch.elapsedMilliseconds,
        );
      }
      throw RouteDialException(failures);
    } finally {
      await emitTrace(succeeded: succeeded);
    }
  }

  static void _recordPending(
    RouteCandidate c,
    List<RouteAttemptFailure> failures, {
    required int routeIndex,
    required List<DialAttemptTrace> attemptTraces,
    int startOffsetMs = 0,
  }) {
    final err = RouteConfigurationException(
      'Route ${c.route.nodeId} has unresolved reference ${c.pendingRefNodeId}',
      nodeId: c.pendingRefNodeId,
    );
    failures.add(
      RouteAttemptFailure(
        route: c.route,
        failingNodeId: c.pendingRefNodeId,
        failureClass: DialFailureClass.configuration,
        error: err,
        stackTrace: StackTrace.current,
      ),
    );
    attemptTraces.add(
      CandidateTraceTracker(
        routeIndex: routeIndex,
        candidate: c,
        startOffsetMs: startOffsetMs,
      ).finishFailure(
        failingNodeId: c.pendingRefNodeId,
        failureClass: DialFailureClass.configuration,
        error: err,
        stage: DialStage.config,
      ),
    );
  }

  /// Splits [candidates] into consecutive runs of the same destination kind.
  static List<List<RouteCandidate>> _partitionProtocolRuns(
    List<RouteCandidate> candidates,
  ) {
    final runs = <List<RouteCandidate>>[];
    NodeKind? currentKind;
    for (final c in candidates) {
      final kind = c.destinationOrNull?.kind;
      if (runs.isEmpty || kind != currentKind || kind == null) {
        runs.add([c]);
        currentKind = kind;
      } else {
        runs.last.add(c);
      }
    }
    return runs;
  }

  List<RouteCandidate> _filterEligible(
    List<RouteCandidate> run, {
    required Set<String> excludedNodes,
    required Set<String> excludedCredentials,
  }) => [
    for (final c in run)
      if (!_isExcluded(
        c,
        excludedNodes: excludedNodes,
        excludedCredentials: excludedCredentials,
      ))
        c,
  ];

  bool _isExcluded(
    RouteCandidate c, {
    required Set<String> excludedNodes,
    required Set<String> excludedCredentials,
  }) {
    for (final n in c.chain) {
      if (excludedNodes.contains(n.id)) return true;
      final credId = n.credentialId;
      if (credId != null && excludedCredentials.contains(credId)) return true;
    }
    return false;
  }

  /// Whether [candidate] must NEVER run in parallel during a race (traverses a
  /// `CommandNode`, an SSH hop requiring user interaction, or an interactive
  /// `CloudflareNode` with no service token and no cached device token).
  bool _isNeverRace(RouteCandidate candidate, RouteDialContext context) {
    final registry = context.dialers ?? NodeDialerRegistry.shared;
    for (var i = 0; i < candidate.hops.length; i++) {
      final hop = candidate.hops[i];
      if (hop is CommandNode) return true;
      if (hop is SshNode && context.sshHopRequiresInteraction(hop)) return true;
      if (hop is CloudflareNode &&
          context.allowsInteractiveBrowserAuth &&
          hop.credentialId == null) {
        final carried = candidate.chain[i];
        final carriedHost = carried is SshNode ? carried.host : '';
        final targetHost = hop.effectiveHostname(carriedHost);
        if (!registry.hasCloudflareToken(targetHost)) return true;
      }
    }
    return false;
  }

  /// Whether [candidate] has a cold-start / relay device hop that should start
  /// in the second slot behind fast direct routes in a race.
  bool _isSlowStart(RouteCandidate candidate, RouteDialContext context) {
    final registry = context.dialers ?? NodeDialerRegistry.shared;
    for (final hop in candidate.hops) {
      if (hop is TailcatNode || hop is CloudflareNode) return true;
      if (hop is TailscaleNode) {
        final acc = context.tailscaleAccountsById[hop.accountId];
        if (acc == null || !registry.isTailscaleRunning(acc)) return true;
      }
    }
    return false;
  }

  /// Whether [candidate] already has a recorded verification key/pin.
  bool _hasRecordedVerificationKey(
    RouteCandidate candidate,
    RouteDialContext context,
    Set<String> sshSiblingIds,
  ) {
    final dest = candidate.destination;
    switch (dest) {
      case SshNode():
        // Check whether THIS node itself has a recorded host-key pin or
        // matching Host CA trust (not sibling nodes: a sibling presenting the
        // same key is accepted silently in NodeHostKeyVerifier before reaching
        // the first-contact gate, whereas an unrecorded node presenting a new
        // key must wait for recorded-key candidates and confirm in route order).
        return context.hasRecordedHostKeyOrCertTrust(dest);
      case MonitorNode():
        if (dest.url.isScheme('http')) return true;
        return dest.certSha256 != null && dest.certSha256!.isNotEmpty;
      case LocalNode():
        return true;
      default:
        return false;
    }
  }

  Future<Connection?> _dialRunSequential(
    List<RouteCandidate> candidates, {
    required RouteDialContext context,
    required Set<String> sshSiblingIds,
    required Set<String> excludedNodes,
    required Set<String> excludedCredentials,
    required List<RouteAttemptFailure> failures,
    required DialCancel parentCancel,
    required Map<RouteCandidate, int> routeIndexOf,
    required List<DialAttemptTrace> attemptTraces,
    Stopwatch? dialStopwatch,
    bool allowImmediateMismatchPrompt = false,
  }) async {
    final totalEligible = _filterEligible(
      candidates,
      excludedNodes: excludedNodes,
      excludedCredentials: excludedCredentials,
    ).length;
    for (final candidate in candidates) {
      parentCancel.throwIfCancelled();
      if (_isExcluded(
        candidate,
        excludedNodes: excludedNodes,
        excludedCredentials: excludedCredentials,
      )) {
        continue;
      }
      final attemptCancel = DialCancel.child(parentCancel);
      var tracker = CandidateTraceTracker(
        routeIndex: routeIndexOf[candidate] ?? 0,
        candidate: candidate,
        startOffsetMs: dialStopwatch?.elapsedMilliseconds ?? 0,
      );
      // Single-candidate interactive dial with no remaining runs/candidates
      // can prompt immediately on host key mismatch (on the destination or any
      // SSH bastion hop) since there is no other candidate to fail over to.
      final attemptContext =
          allowImmediateMismatchPrompt &&
              totalEligible == 1 &&
              context.unattended == null &&
              context.returnHostKeyMismatchDirectly
          ? context.withMismatchPrompt()
          : context;
      try {
        final conn = await _dialSingleCandidate(
          candidate,
          context: attemptContext,
          sshSiblingIds: sshSiblingIds,
          cancel: attemptCancel,
          trace: tracker,
          attemptTraces: attemptTraces,
          dialStopwatch: dialStopwatch,
          onTrackerReplaced: (next) => tracker = next,
        );
        attemptTraces.add(tracker.finishSuccess());
        return conn;
      } catch (e, s) {
        attemptCancel.cancel();
        final shouldStop = _recordAndApplyFailure(
          candidate,
          e,
          s,
          excludedNodes: excludedNodes,
          excludedCredentials: excludedCredentials,
          failures: failures,
          tracker: tracker,
          attemptTraces: attemptTraces,
        );
        if (shouldStop) {
          throw RouteDialException(failures);
        }
      } finally {
        attemptCancel.detach();
      }
    }
    return null;
  }

  Future<Connection?> _dialRunRace(
    List<RouteCandidate> candidates, {
    required RouteDialContext context,
    required Set<String> sshSiblingIds,
    required Set<String> excludedNodes,
    required Set<String> excludedCredentials,
    required List<RouteAttemptFailure> failures,
    required DialCancel parentCancel,
    required Map<RouteCandidate, int> routeIndexOf,
    required List<DialAttemptTrace> attemptTraces,
    Stopwatch? dialStopwatch,
    bool allowImmediateMismatchPrompt = false,
  }) async {
    final raceableRaw = <RouteCandidate>[];
    final deferredSeq = <RouteCandidate>[];
    for (final c in candidates) {
      if (_isNeverRace(c, context)) {
        deferredSeq.add(c);
      } else {
        raceableRaw.add(c);
      }
    }

    // Reorder slow-start candidates behind fast candidates while preserving
    // relative route order within each tier (#2107 Strategy).
    final fast = <RouteCandidate>[];
    final slow = <RouteCandidate>[];
    for (final c in raceableRaw) {
      if (_isSlowStart(c, context)) {
        slow.add(c);
      } else {
        fast.add(c);
      }
    }
    final launchOrder = <RouteCandidate>[...fast, ...slow];

    // Map route index for deterministic first-contact confirmation order.
    final routeOrderOf = <RouteCandidate, int>{
      for (var i = 0; i < raceableRaw.length; i++) raceableRaw[i]: i,
    };

    // A cached Access token may be revoked: a raced route finds out without
    // opening a browser, and signs in below only if no route won.
    final raceContext = context.allowsInteractiveBrowserAuth
        ? context.deferringBrowserSignIn()
        : context;

    final raceFailureStart = failures.length;
    if (launchOrder.isNotEmpty) {
      final winner = await _executeHappyEyeballs(
        launchOrder,
        routeOrderOf: routeOrderOf,
        context: raceContext,
        sshSiblingIds: sshSiblingIds,
        excludedNodes: excludedNodes,
        excludedCredentials: excludedCredentials,
        failures: failures,
        parentCancel: parentCancel,
        routeIndexOf: routeIndexOf,
        attemptTraces: attemptTraces,
        dialStopwatch: dialStopwatch,
        allowImmediateMismatchPrompt:
            allowImmediateMismatchPrompt && deferredSeq.isEmpty,
      );
      if (winner != null) return winner;
    }

    if (!identical(raceContext, context)) {
      final signInRoutes = <String>{};
      final signInFixedCfNodes = <String>{};
      for (var i = raceFailureStart; i < failures.length; i++) {
        final f = failures[i];
        if (CloudflareAccessErr.loginRequiredIn(f.error) == null) continue;
        signInRoutes.add(f.route.nodeId);
        if (f.failingNodeId case final nodeId?) {
          final node = context.nodesById[nodeId];
          if (node is CloudflareNode &&
              node.credentialId == null &&
              (node.hostname?.trim().isNotEmpty ?? false)) {
            signInFixedCfNodes.add(nodeId);
          }
        }
      }
      final signIn = [
        for (final c in raceableRaw)
          if (c.hops.any(
            (h) =>
                h is CloudflareNode &&
                h.credentialId == null &&
                (signInRoutes.contains(c.route.nodeId) ||
                    signInFixedCfNodes.contains(h.id)),
          ))
            c,
      ];
      if (signIn.isNotEmpty) {
        final order = {for (var i = 0; i < candidates.length; i++) candidates[i]: i};
        deferredSeq
          ..addAll(signIn)
          ..sort((a, b) => order[a]!.compareTo(order[b]!));
      }
    }

    if (deferredSeq.isNotEmpty) {
      return _dialRunSequential(
        deferredSeq,
        context: context,
        sshSiblingIds: sshSiblingIds,
        excludedNodes: excludedNodes,
        excludedCredentials: excludedCredentials,
        failures: failures,
        parentCancel: parentCancel,
        routeIndexOf: routeIndexOf,
        attemptTraces: attemptTraces,
        dialStopwatch: dialStopwatch,
        allowImmediateMismatchPrompt: allowImmediateMismatchPrompt,
      );
    }
    return null;
  }

  Future<Connection?> _executeHappyEyeballs(
    List<RouteCandidate> launchOrder, {
    required Map<RouteCandidate, int> routeOrderOf,
    required RouteDialContext context,
    required Set<String> sshSiblingIds,
    required Set<String> excludedNodes,
    required Set<String> excludedCredentials,
    required List<RouteAttemptFailure> failures,
    required DialCancel parentCancel,
    required Map<RouteCandidate, int> routeIndexOf,
    required List<DialAttemptTrace> attemptTraces,
    Stopwatch? dialStopwatch,
    bool allowImmediateMismatchPrompt = false,
  }) async {
    // Remaining pool we may still attempt if the first verified winner fails
    // authentication with a different credential available.
    var remaining = List<RouteCandidate>.of(launchOrder);

    while (remaining.isNotEmpty) {
      remaining = _filterEligible(
        remaining,
        excludedNodes: excludedNodes,
        excludedCredentials: excludedCredentials,
      );
      if (remaining.isEmpty) return null;
      if (remaining.length == 1) {
        return _dialRunSequential(
          remaining,
          context: context,
          sshSiblingIds: sshSiblingIds,
          excludedNodes: excludedNodes,
          excludedCredentials: excludedCredentials,
          failures: failures,
          parentCancel: parentCancel,
          routeIndexOf: routeIndexOf,
          attemptTraces: attemptTraces,
          dialStopwatch: dialStopwatch,
          allowImmediateMismatchPrompt: allowImmediateMismatchPrompt,
        );
      }

      final waveResult = await _raceWave(
        remaining,
        routeOrderOf: routeOrderOf,
        context: context,
        sshSiblingIds: sshSiblingIds,
        excludedNodes: excludedNodes,
        excludedCredentials: excludedCredentials,
        failures: failures,
        parentCancel: parentCancel,
        routeIndexOf: routeIndexOf,
        attemptTraces: attemptTraces,
        dialStopwatch: dialStopwatch,
      );
      if (waveResult.stopError) {
        throw RouteDialException(failures);
      }
      if (waveResult.winner == null) {
        return null;
      }

      // Authenticate ONCE on the verified winner (#2107 Strategy).
      final winner = waveResult.winner!;
      final authCancel = DialCancel.child(parentCancel);
      try {
        final conn = await _authenticateVerified(
          winner,
          context: context,
          sshSiblingIds: sshSiblingIds,
          cancel: authCancel,
          attemptTraces: attemptTraces,
          dialStopwatch: dialStopwatch,
        );
        if (winner.trace case final tracker?) {
          attemptTraces.add(tracker.finishSuccess());
        }
        return conn;
      } catch (e, s) {
        authCancel.cancel();
        winner.destroy();
        final shouldStop = _recordAndApplyFailure(
          winner.candidate,
          e,
          s,
          excludedNodes: excludedNodes,
          excludedCredentials: excludedCredentials,
          failures: failures,
          tracker: winner.trace,
          attemptTraces: attemptTraces,
        );
        if (shouldStop) {
          throw RouteDialException(failures);
        }
        // Remove the failed winner (and any candidates already failed in the
        // wave) and retry remaining eligible candidates if any exist.
        remaining = [
          for (final c in remaining)
            if (c != winner.candidate &&
                !waveResult.failedCandidates.contains(c))
              c,
        ];
      } finally {
        authCancel.detach();
      }
    }
    return null;
  }

  Future<
    ({
      _VerifiedCandidate? winner,
      Set<RouteCandidate> failedCandidates,
      bool stopError,
    })
  >
  _raceWave(
    List<RouteCandidate> wave, {
    required Map<RouteCandidate, int> routeOrderOf,
    required RouteDialContext context,
    required Set<String> sshSiblingIds,
    required Set<String> excludedNodes,
    required Set<String> excludedCredentials,
    required List<RouteAttemptFailure> failures,
    required DialCancel parentCancel,
    required Map<RouteCandidate, int> routeIndexOf,
    required List<DialAttemptTrace> attemptTraces,
    Stopwatch? dialStopwatch,
  }) async {
    final raceCancel = DialCancel.child(parentCancel);
    final childCancels = <RouteCandidate, DialCancel>{};
    final activeTrackers = <RouteCandidate, CandidateTraceTracker>{};
    final failedCandidates = <RouteCandidate>{};
    final doneCompleter =
        Completer<
          ({
            _VerifiedCandidate? winner,
            Set<RouteCandidate> failedCandidates,
            bool stopError,
          })
        >();

    // First-contact gate: unrecorded candidates wait while any recorded-key
    // candidate is still pending/in-flight.
    var recordedRemaining = 0;
    for (final c in wave) {
      if (_hasRecordedVerificationKey(c, context, sshSiblingIds)) {
        recordedRemaining++;
      }
    }
    final recordedAllFailed = Completer<void>();

    // Sequential route-order gate for unrecorded candidates (and any recorded
    // candidate that unexpectedly hits first contact, e.g. server offers a new
    // key algorithm) once all remaining recorded candidates have failed.
    final unrecordedInOrder = [
      for (final c in wave)
        if (!_hasRecordedVerificationKey(c, context, sshSiblingIds)) c,
    ]..sort((a, b) => (routeOrderOf[a] ?? 0).compareTo(routeOrderOf[b] ?? 0));
    final unrecordedTurn = <RouteCandidate, Completer<void>>{
      for (final c in unrecordedInOrder) c: Completer<void>(),
    };
    final demotedToFirstContact = <RouteCandidate>{};

    void releaseNextUnrecorded() {
      // Only open first-contact turns once no recorded-key candidate remains
      // active; otherwise a higher-priority recorded candidate that later
      // demotes to first contact would be overtaken by a lower-priority route.
      if (!recordedAllFailed.isCompleted) return;
      // Always scan from index 0 so out-of-order failures (e.g. u2 failing
      // before u1) never release u3 ahead of an earlier pending candidate u1.
      for (final next in unrecordedInOrder) {
        if (!failedCandidates.contains(next)) {
          final gate = unrecordedTurn[next]!;
          if (!gate.isCompleted) gate.complete();
          break;
        }
      }
    }

    void completeRecordedIfDone() {
      if (recordedRemaining <= 0 && !recordedAllFailed.isCompleted) {
        recordedAllFailed.complete();
        releaseNextUnrecorded();
      }
    }

    completeRecordedIfDone();

    void demoteRecordedToFirstContact(RouteCandidate candidate) {
      if (!demotedToFirstContact.add(candidate)) return;
      // Insert in route order BEFORE completing `recordedAllFailed` so this
      // candidate claims its ordered turn ahead of lower-priority unrecorded
      // candidates.
      final order = routeOrderOf[candidate] ?? 0;
      var insertAt = unrecordedInOrder.length;
      for (var i = 0; i < unrecordedInOrder.length; i++) {
        if ((routeOrderOf[unrecordedInOrder[i]] ?? 0) > order) {
          insertAt = i;
          break;
        }
      }
      unrecordedInOrder.insert(insertAt, candidate);
      unrecordedTurn[candidate] = Completer<void>();
      recordedRemaining--;
      completeRecordedIfDone();
      releaseNextUnrecorded();
    }

    Timer? staggerTimer;
    var nextLaunchIdx = 0;
    var activeCount = 0;
    var settled = false;

    void cancelAllOthers(RouteCandidate? winner) {
      staggerTimer?.cancel();
      staggerTimer = null;
      for (final entry in childCancels.entries) {
        if (entry.key != winner) {
          entry.value.cancel();
        }
      }
    }

    void finish({
      _VerifiedCandidate? winner,
      bool stopError = false,
    }) {
      if (settled) return;
      settled = true;
      for (final entry in activeTrackers.entries) {
        if (entry.key != winner?.candidate) {
          attemptTraces.add(entry.value.finishCancelled());
        }
      }
      activeTrackers.clear();
      cancelAllOthers(winner?.candidate);
      raceCancel.detach();
      if (!doneCompleter.isCompleted) {
        doneCompleter.complete((
          winner: winner,
          failedCandidates: failedCandidates,
          stopError: stopError,
        ));
      }
    }

    late void Function() scheduleNextLaunch;

    void launchCandidate(RouteCandidate candidate) {
      if (settled) return;
      if (_isExcluded(
        candidate,
        excludedNodes: excludedNodes,
        excludedCredentials: excludedCredentials,
      )) {
        failedCandidates.add(candidate);
        if (_hasRecordedVerificationKey(candidate, context, sshSiblingIds)) {
          recordedRemaining--;
          completeRecordedIfDone();
        } else {
          releaseNextUnrecorded();
        }
        if (nextLaunchIdx >= wave.length && activeCount == 0) {
          finish();
        } else if (activeCount == 0 && nextLaunchIdx < wave.length) {
          // Don't burn a full stagger interval when nothing is in flight.
          final next = wave[nextLaunchIdx++];
          launchCandidate(next);
        } else {
          scheduleNextLaunch();
        }
        return;
      }

      activeCount++;
      final childCancel = DialCancel.child(raceCancel);
      childCancels[candidate] = childCancel;
      final isRecorded = _hasRecordedVerificationKey(
        candidate,
        context,
        sshSiblingIds,
      );

      Future<void> firstContactGate() async {
        if (isRecorded) {
          demoteRecordedToFirstContact(candidate);
        }
        if (!recordedAllFailed.isCompleted) {
          await Future.any([recordedAllFailed.future, childCancel.onCancel]);
        }
        childCancel.throwIfCancelled();
        final myTurn = unrecordedTurn[candidate];
        if (myTurn != null && !myTurn.isCompleted) {
          await Future.any([myTurn.future, childCancel.onCancel]);
        }
        childCancel.throwIfCancelled();
      }

      final tracker = CandidateTraceTracker(
        routeIndex: routeIndexOf[candidate] ?? 0,
        candidate: candidate,
        startOffsetMs: dialStopwatch?.elapsedMilliseconds ?? 0,
      );
      activeTrackers[candidate] = tracker;

      unawaited(() async {
        try {
          final verified = await _verifyCandidate(
            candidate,
            context: context,
            sshSiblingIds: sshSiblingIds,
            cancel: childCancel,
            beforeFirstContactPrompt: firstContactGate,
            trace: tracker,
          );
          if (settled || childCancel.isCancelled) {
            verified.destroy();
            return;
          }
          // What verification set up (a keyboard-interactive question for
          // authentication) listens to this, which the race lets go of.
          verified.verifyCancel = childCancel;
          // Recheck exclusions before accepting the winner: a sibling attempt
          // sharing the same proxy/hop may have excluded it while verifying.
          if (_isExcluded(
            candidate,
            excludedNodes: excludedNodes,
            excludedCredentials: excludedCredentials,
          )) {
            activeTrackers.remove(candidate);
            attemptTraces.add(tracker.finishCancelled());
            verified.destroy();
            childCancel.cancel();
            activeCount--;
            failedCandidates.add(candidate);
            if (isRecorded && !demotedToFirstContact.contains(candidate)) {
              recordedRemaining--;
              completeRecordedIfDone();
            } else {
              releaseNextUnrecorded();
            }
            if (nextLaunchIdx >= wave.length && activeCount == 0) {
              finish();
            } else if (activeCount == 0 && nextLaunchIdx < wave.length) {
              final next = wave[nextLaunchIdx++];
              launchCandidate(next);
            }
            return;
          }
          activeTrackers.remove(candidate);
          // Cancel every other branch immediately so their hops/sockets release.
          finish(winner: verified);
        } catch (e, s) {
          childCancel.cancel();
          if (settled) return;
          activeTrackers.remove(candidate);
          activeCount--;
          failedCandidates.add(candidate);
          if (isRecorded && !demotedToFirstContact.contains(candidate)) {
            recordedRemaining--;
            completeRecordedIfDone();
          } else {
            releaseNextUnrecorded();
          }

          final shouldStop = _recordAndApplyFailure(
            candidate,
            e,
            s,
            excludedNodes: excludedNodes,
            excludedCredentials: excludedCredentials,
            failures: failures,
            tracker: tracker,
            attemptTraces: attemptTraces,
          );
          if (shouldStop) {
            finish(stopError: true);
            return;
          }

          // On failure, start the next candidate immediately without waiting
          // for the 250 ms stagger timer (RFC 8305).
          if (nextLaunchIdx < wave.length) {
            staggerTimer?.cancel();
            staggerTimer = null;
            final next = wave[nextLaunchIdx++];
            launchCandidate(next);
            scheduleNextLaunch();
          } else if (activeCount == 0) {
            finish();
          }
        }
      }());
    }

    scheduleNextLaunch = () {
      if (settled || nextLaunchIdx >= wave.length) return;
      staggerTimer?.cancel();
      staggerTimer = Timer(raceStagger, () {
        if (settled || nextLaunchIdx >= wave.length) return;
        final next = wave[nextLaunchIdx++];
        launchCandidate(next);
        scheduleNextLaunch();
      });
    };

    final disposeParentCancel = parentCancel.listen(() {
      finish(stopError: false);
    });

    // Launch candidate 0 immediately, then stagger every `raceStagger`.
    final first = wave[nextLaunchIdx++];
    launchCandidate(first);
    scheduleNextLaunch();

    try {
      return await doneCompleter.future;
    } finally {
      disposeParentCancel();
      staggerTimer?.cancel();
      raceCancel.detach();
    }
  }

  Future<Connection> _dialSingleCandidate(
    RouteCandidate candidate, {
    required RouteDialContext context,
    required Set<String> sshSiblingIds,
    required DialCancel cancel,
    required CandidateTraceTracker trace,
    List<DialAttemptTrace>? attemptTraces,
    void Function(CandidateTraceTracker)? onTrackerReplaced,
    Stopwatch? dialStopwatch,
  }) async {
    final verified = await _verifyCandidate(
      candidate,
      context: context,
      sshSiblingIds: sshSiblingIds,
      cancel: cancel,
      trace: trace,
    );
    try {
      return await _authenticateVerified(
        verified,
        context: context,
        sshSiblingIds: sshSiblingIds,
        cancel: cancel,
        attemptTraces: attemptTraces,
        onTrackerReplaced: onTrackerReplaced,
        dialStopwatch: dialStopwatch,
      );
    } catch (_) {
      verified.destroy();
      rethrow;
    }
  }

  Future<_VerifiedCandidate> _verifyCandidate(
    RouteCandidate candidate, {
    required RouteDialContext context,
    required Set<String> sshSiblingIds,
    required DialCancel cancel,
    Future<void> Function()? beforeFirstContactPrompt,
    CandidateTraceTracker? trace,
  }) async {
    cancel.throwIfCancelled();
    final dest = candidate.destination;
    switch (dest) {
      case LocalNode():
        trace?.recordStage(
          nodeId: dest.id,
          kind: dest.kind,
          stage: DialStage.verify,
          durationMs: 0,
          succeeded: true,
        );
        return _VerifiedLocal(candidate, dest, trace: trace);
      case SshNode():
        if (verifySsh case final customVerify?) {
          final sw = Stopwatch()..start();
          try {
            final handle = await customVerify(
              candidate,
              context: context,
              siblingNodeIds: sshSiblingIds,
              cancel: cancel,
              beforeFirstContactPrompt: beforeFirstContactPrompt,
            );
            sw.stop();
            trace?.recordStage(
              nodeId: dest.id,
              kind: dest.kind,
              stage: DialStage.verify,
              durationMs: sw.elapsedMilliseconds,
              succeeded: true,
            );
            return _VerifiedSsh(candidate, dest, handle, trace: trace);
          } catch (e) {
            sw.stop();
            trace?.recordStage(
              nodeId: e is NodeDialFailure ? e.nodeId : dest.id,
              kind: dest.kind,
              stage: e is NodeDialFailure
                  ? (e.stage ?? DialStage.verify)
                  : DialStage.verify,
              durationMs: sw.elapsedMilliseconds,
              succeeded: false,
              failureClass: e is NodeDialFailure
                  ? e.failureClass
                  : classifyDialFailure(e),
              error: e is NodeDialFailure ? e.error : e,
            );
            rethrow;
          }
        }
        final transport = await openTransportChainForNode(
          dest,
          context: context,
          cancel: cancel,
          onHopTrace: trace?.recordStage,
        );
        final sw = Stopwatch()..start();
        try {
          final handle = await verifySshOverTransport(
            dest,
            transport: transport,
            context: context,
            siblingNodeIds: sshSiblingIds,
            cancel: cancel,
            beforeFirstContactPrompt: beforeFirstContactPrompt,
            // A race asks for no passphrase before it has a winner.
            interactiveUnlock: beforeFirstContactPrompt == null,
          );
          sw.stop();
          trace?.recordStage(
            nodeId: dest.id,
            kind: dest.kind,
            stage: DialStage.verify,
            durationMs: sw.elapsedMilliseconds,
            succeeded: true,
          );
          return _VerifiedSsh(candidate, dest, handle, trace: trace);
        } catch (e) {
          sw.stop();
          trace?.recordStage(
            nodeId: e is NodeDialFailure ? e.nodeId : dest.id,
            kind: dest.kind,
            stage: e is NodeDialFailure
                ? (e.stage ?? DialStage.verify)
                : DialStage.verify,
            durationMs: sw.elapsedMilliseconds,
            succeeded: false,
            failureClass: e is NodeDialFailure
                ? e.failureClass
                : classifyDialFailure(e),
            error: e is NodeDialFailure ? e.error : e,
          );
          rethrow;
        }
      case MonitorNode():
        if (verifyMonitor case final customVerify?) {
          final sw = Stopwatch()..start();
          try {
            final client = await customVerify(candidate, cancel: cancel);
            sw.stop();
            trace?.recordStage(
              nodeId: dest.id,
              kind: dest.kind,
              stage: DialStage.verify,
              durationMs: sw.elapsedMilliseconds,
              succeeded: true,
            );
            return _VerifiedMonitor(candidate, dest, client, trace: trace);
          } catch (e) {
            sw.stop();
            trace?.recordStage(
              nodeId: e is NodeDialFailure ? e.nodeId : dest.id,
              kind: dest.kind,
              stage: e is NodeDialFailure
                  ? (e.stage ?? DialStage.verify)
                  : DialStage.verify,
              durationMs: sw.elapsedMilliseconds,
              succeeded: false,
              failureClass: e is NodeDialFailure
                  ? e.failureClass
                  : classifyDialFailure(e),
              error: e is NodeDialFailure ? e.error : e,
            );
            rethrow;
          }
        }
        HopTraceCallback? activeHopTrace = trace?.recordStage;
        final client = buildMonitorClientForNode(
          dest,
          context: context,
          onHopTrace:
              ({
                required nodeId,
                required kind,
                required stage,
                required durationMs,
                required succeeded,
                failureClass,
                error,
              }) => activeHopTrace?.call(
                nodeId: nodeId,
                kind: kind,
                stage: stage,
                durationMs: durationMs,
                succeeded: succeeded,
                failureClass: failureClass,
                error: error,
              ),
        );
        final sw = Stopwatch()..start();
        try {
          await client.probeHealth(cancel: cancel);
          sw.stop();
          trace?.recordStage(
            nodeId: dest.id,
            kind: dest.kind,
            stage: DialStage.verify,
            durationMs: sw.elapsedMilliseconds,
            succeeded: true,
          );
          return _VerifiedMonitor(
            candidate,
            dest,
            client,
            trace: trace,
            detachHopTrace: () => activeHopTrace = null,
          );
        } catch (e, s) {
          sw.stop();
          activeHopTrace = null;
          client.dispose();
          final failureClass = e is NodeDialFailure
              ? e.failureClass
              : classifyDialFailure(e);
          final failingNodeId = e is NodeDialFailure ? e.nodeId : dest.id;
          // Upstream or destination transport failures were already recorded by
          // `openTransportChainForNode`; avoid overwriting them with `verify`.
          if (failingNodeId == dest.id && !(trace?.hasFailed(dest.id) ?? false)) {
            trace?.recordStage(
              nodeId: dest.id,
              kind: dest.kind,
              stage: e is NodeDialFailure
                  ? (e.stage ?? DialStage.verify)
                  : DialStage.verify,
              durationMs: sw.elapsedMilliseconds,
              succeeded: false,
              failureClass: failureClass,
              error: e is NodeDialFailure ? e.error : e,
            );
          }
          if (e is NodeDialFailure) rethrow;
          throw NodeDialFailure(
            nodeId: dest.id,
            failureClass: failureClass,
            error: e,
            stackTrace: s,
            credentialId: dest.credentialId,
          );
        }
      default:
        throw RouteConfigurationException(
          'Route destination ${dest.id} (${dest.kind.name}) is not dialable',
          nodeId: dest.id,
        );
    }
  }

  Future<Connection> _authenticateVerified(
    _VerifiedCandidate verified, {
    required RouteDialContext context,
    required Set<String> sshSiblingIds,
    required DialCancel cancel,
    List<DialAttemptTrace>? attemptTraces,
    void Function(CandidateTraceTracker)? onTrackerReplaced,
    Stopwatch? dialStopwatch,
  }) async {
    cancel.throwIfCancelled();
    final disposeLink = switch (verified.verifyCancel) {
      final verifyCancel? => cancel.listen(verifyCancel.cancel),
      null => null,
    };
    try {
      return await _authenticate(
        verified,
        context: context,
        sshSiblingIds: sshSiblingIds,
        cancel: cancel,
        attemptTraces: attemptTraces,
        onTrackerReplaced: onTrackerReplaced,
        dialStopwatch: dialStopwatch,
      );
    } finally {
      disposeLink?.call();
    }
  }

  Future<Connection> _authenticate(
    _VerifiedCandidate verified, {
    required RouteDialContext context,
    required Set<String> sshSiblingIds,
    required DialCancel cancel,
    List<DialAttemptTrace>? attemptTraces,
    void Function(CandidateTraceTracker)? onTrackerReplaced,
    Stopwatch? dialStopwatch,
  }) async {
    switch (verified) {
      case _VerifiedLocal(:final candidate, :final node):
        return LocalConnection(route: candidate.route, destination: node);
      case _VerifiedSsh(:final candidate, :final node, :final handle):
        if (handle.needsUnlock) {
          // Won without its locked keys: save the verification-only first pass
          // and dial again with a fresh tracker after unlocking.
          verified.destroy();
          if (verified.trace case final firstTracker?) {
            attemptTraces?.add(firstTracker.finishVerifiedOnly());
          }
          final retryTracker = CandidateTraceTracker(
            routeIndex: verified.trace?.routeIndex ?? 0,
            candidate: candidate,
            startOffsetMs:
                dialStopwatch?.elapsedMilliseconds ??
                verified.trace?.startOffsetMs ??
                0,
          );
          verified.trace = retryTracker;
          onTrackerReplaced?.call(retryTracker);
          return _dialSingleCandidate(
            candidate,
            context: context,
            sshSiblingIds: sshSiblingIds,
            cancel: cancel,
            trace: retryTracker,
            attemptTraces: attemptTraces,
            dialStopwatch: dialStopwatch,
            onTrackerReplaced: (next) {
              verified.trace = next;
              onTrackerReplaced?.call(next);
            },
          );
        }
        if (authenticateSsh case final customAuth?) {
          final sw = Stopwatch()..start();
          try {
            final conn = await customAuth(candidate, handle, cancel: cancel);
            sw.stop();
            verified.trace?.recordStage(
              nodeId: node.id,
              kind: node.kind,
              stage: DialStage.auth,
              durationMs: sw.elapsedMilliseconds,
              succeeded: true,
            );
            return conn;
          } catch (e) {
            sw.stop();
            verified.trace?.recordStage(
              nodeId: e is NodeDialFailure ? e.nodeId : node.id,
              kind: node.kind,
              stage: e is NodeDialFailure
                  ? (e.stage ?? DialStage.auth)
                  : DialStage.auth,
              durationMs: sw.elapsedMilliseconds,
              succeeded: false,
              failureClass: e is NodeDialFailure
                  ? e.failureClass
                  : classifyDialFailure(e),
              error: e is NodeDialFailure ? e.error : e,
            );
            rethrow;
          }
        }
        final disposeCancel = cancel.listen(() {
          handle.client.close();
          handle.transport.destroy();
        });
        final sw = Stopwatch()..start();
        try {
          if (!handle.alreadyAuthenticated) {
            handle.client.authenticate();
            await Future.any<void>([
              handle.client.authenticated,
              cancel.onCancel.then<void>((_) {
                throw const DialCancelledException();
              }),
            ]);
            cancel.throwIfCancelled();
            context.unattended?.settle();
          }
          sw.stop();
          verified.trace?.recordStage(
            nodeId: node.id,
            kind: node.kind,
            stage: DialStage.auth,
            durationMs: sw.elapsedMilliseconds,
            succeeded: true,
          );
          return SshConnection(
            route: candidate.route,
            destination: node,
            client: handle.client,
            remoteIp: handle.transport.remoteIp,
            onRelease: handle.transport.destroy,
          );
        } catch (e, s) {
          sw.stop();
          handle.client.close();
          handle.transport.destroy();
          if (cancel.isCancelled) {
            throw const DialCancelledException();
          }
          if (handle.deferredIdentity && e is SSHAuthError) {
            final interactionErr = SshInteractionRequired();
            verified.trace?.recordStage(
              nodeId: node.id,
              kind: node.kind,
              stage: DialStage.auth,
              durationMs: sw.elapsedMilliseconds,
              succeeded: false,
              failureClass: DialFailureClass.userDecision,
              error: interactionErr,
            );
            throw NodeDialFailure(
              nodeId: node.id,
              failureClass: DialFailureClass.userDecision,
              error: interactionErr,
              stackTrace: s,
              credentialId: node.credentialId,
            );
          }
          final failureClass = e is NodeDialFailure
              ? e.failureClass
              : classifyDialFailure(e);
          verified.trace?.recordStage(
            nodeId: e is NodeDialFailure ? e.nodeId : node.id,
            kind: node.kind,
            stage: e is NodeDialFailure
                ? (e.stage ?? DialStage.auth)
                : DialStage.auth,
            durationMs: sw.elapsedMilliseconds,
            succeeded: false,
            failureClass: failureClass,
            error: e is NodeDialFailure ? e.error : e,
          );
          if (e is NodeDialFailure) rethrow;
          throw NodeDialFailure(
            nodeId: node.id,
            failureClass: failureClass,
            error: e,
            stackTrace: s,
            credentialId: node.credentialId,
          );
        } finally {
          disposeCancel();
        }
      case _VerifiedMonitor(
        :final candidate,
        :final node,
        :final client,
        :final detachHopTrace,
      ):
        if (authenticateMonitor case final customAuth?) {
          final sw = Stopwatch()..start();
          try {
            final conn = await customAuth(candidate, client, cancel: cancel);
            sw.stop();
            verified.trace?.recordStage(
              nodeId: node.id,
              kind: node.kind,
              stage: DialStage.auth,
              durationMs: sw.elapsedMilliseconds,
              succeeded: true,
            );
            return conn;
          } catch (e) {
            sw.stop();
            final failingNodeId = e is NodeDialFailure ? e.nodeId : node.id;
            if (failingNodeId == node.id &&
                !(verified.trace?.hasFailed(node.id) ?? false)) {
              verified.trace?.recordStage(
                nodeId: node.id,
                kind: node.kind,
                stage: e is NodeDialFailure
                    ? (e.stage ?? DialStage.auth)
                    : DialStage.auth,
                durationMs: sw.elapsedMilliseconds,
                succeeded: false,
                failureClass: e is NodeDialFailure
                    ? e.failureClass
                    : classifyDialFailure(e),
                error: e is NodeDialFailure ? e.error : e,
              );
            }
            rethrow;
          } finally {
            detachHopTrace?.call();
          }
        }
        final disposeCancel = cancel.listen(client.dispose);
        final sw = Stopwatch()..start();
        try {
          await Future.any<void>([
            client.authenticate(),
            cancel.onCancel.then<void>((_) {
              throw const DialCancelledException();
            }),
          ]);
          cancel.throwIfCancelled();
          sw.stop();
          verified.trace?.recordStage(
            nodeId: node.id,
            kind: node.kind,
            stage: DialStage.auth,
            durationMs: sw.elapsedMilliseconds,
            succeeded: true,
          );
          return MonitorConnection(
            route: candidate.route,
            destination: node,
            client: client,
            onRelease: client.dispose,
          );
        } catch (e, s) {
          sw.stop();
          client.dispose();
          if (cancel.isCancelled) {
            throw const DialCancelledException();
          }
          final failureClass = e is NodeDialFailure
              ? e.failureClass
              : classifyDialFailure(e);
          final failingNodeId = e is NodeDialFailure ? e.nodeId : node.id;
          // Preserve transport/upstream hop failures recorded while `/login`
          // opened a fresh connection rather than overwriting them with `auth`.
          if (failingNodeId == node.id &&
              !(verified.trace?.hasFailed(node.id) ?? false)) {
            verified.trace?.recordStage(
              nodeId: node.id,
              kind: node.kind,
              stage: e is NodeDialFailure
                  ? (e.stage ?? DialStage.auth)
                  : DialStage.auth,
              durationMs: sw.elapsedMilliseconds,
              succeeded: false,
              failureClass: failureClass,
              error: e is NodeDialFailure ? e.error : e,
            );
          }
          if (e is NodeDialFailure) rethrow;
          throw NodeDialFailure(
            nodeId: node.id,
            failureClass: failureClass,
            error: e,
            stackTrace: s,
            credentialId: node.credentialId,
          );
        } finally {
          // Detach before the client enters the shared Monitor pool (or after
          // auth failure) so `transportOpener` never retains this tracker.
          detachHopTrace?.call();
          disposeCancel();
        }
    }
  }

  /// Records a classified [RouteAttemptFailure], applies exclusion rules to
  /// [excludedNodes] / [excludedCredentials], and returns true if dialing must
  /// stop immediately.
  bool _recordAndApplyFailure(
    RouteCandidate candidate,
    Object error,
    StackTrace stack, {
    required Set<String> excludedNodes,
    required Set<String> excludedCredentials,
    required List<RouteAttemptFailure> failures,
    CandidateTraceTracker? tracker,
    List<DialAttemptTrace>? attemptTraces,
  }) {
    final String? failingNodeId;
    final DialFailureClass failureClass;
    final Object innerError;
    final StackTrace innerStack;
    final String? failingCredId;

    final bool? excludeFailingNode;

    if (error is NodeDialFailure) {
      failingNodeId = error.nodeId;
      failureClass = error.failureClass;
      innerError = error.error;
      innerStack = error.stackTrace;
      failingCredId = error.credentialId;
      excludeFailingNode = error.excludeNode;
    } else {
      failingNodeId = candidate.destinationOrNull?.id ?? candidate.route.nodeId;
      failureClass = classifyDialFailure(error);
      innerError = error;
      innerStack = stack;
      failingCredId = candidate.destinationOrNull?.credentialId;
      excludeFailingNode = null;
    }

    failures.add(
      RouteAttemptFailure(
        route: candidate.route,
        failingNodeId: failingNodeId,
        failureClass: failureClass,
        error: innerError,
        stackTrace: innerStack,
      ),
    );
    if (tracker != null && attemptTraces != null) {
      attemptTraces.add(
        tracker.finishFailure(
          failingNodeId: failingNodeId,
          failureClass: failureClass,
          error: innerError,
          stage: error is NodeDialFailure ? error.stage : null,
        ),
      );
    }

    if (excludeFailingNode == true) {
      excludedNodes.add(failingNodeId);
    }

    switch (failureClass) {
      case DialFailureClass.userDecision || DialFailureClass.configuration:
        return true;
      case DialFailureClass.verificationMismatch:
        excludedNodes.add(failingNodeId);
        return false;
      case DialFailureClass.proxyDenial:
        if (excludeFailingNode != false) {
          excludedNodes.add(failingNodeId);
        }
        return false;
      case DialFailureClass.authentication:
        if (failingCredId != null) {
          excludedCredentials.add(failingCredId);
        } else {
          excludedNodes.add(failingNodeId);
        }
        return false;
      case DialFailureClass.firstContact || DialFailureClass.unreachable:
        return false;
    }
  }
}

sealed class _VerifiedCandidate {
  _VerifiedCandidate(this.candidate, {this.trace});

  final RouteCandidate candidate;
  CandidateTraceTracker? trace;

  /// The cancel it was verified under, when that is not the one it is
  /// authenticated under (a race's branch): cancelled with the latter.
  DialCancel? verifyCancel;

  void destroy();
}

final class _VerifiedLocal extends _VerifiedCandidate {
  _VerifiedLocal(super.candidate, this.node, {super.trace});

  final LocalNode node;

  @override
  void destroy() {}
}

final class _VerifiedSsh extends _VerifiedCandidate {
  _VerifiedSsh(super.candidate, this.node, this.handle, {super.trace});

  final SshNode node;
  final VerifiedSshHandle handle;

  @override
  void destroy() {
    handle.client.close();
    handle.transport.destroy();
  }
}

final class _VerifiedMonitor extends _VerifiedCandidate {
  _VerifiedMonitor(
    super.candidate,
    this.node,
    this.client, {
    super.trace,
    this.detachHopTrace,
  });

  final MonitorNode node;
  final MonitorHttpClient client;
  final void Function()? detachHopTrace;

  @override
  void destroy() {
    detachHopTrace?.call();
    client.dispose();
  }
}
