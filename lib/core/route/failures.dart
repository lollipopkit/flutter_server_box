import 'dart:async';
import 'dart:io';

import 'package:dartssh2/dartssh2.dart';
import 'package:server_box/core/cloudflare/errors.dart';
import 'package:server_box/core/route/dial_cancel.dart';
import 'package:server_box/core/ssh/key_unlock.dart' show PrivateKeyChangedException;
import 'package:server_box/core/ssh/noninteractive.dart';
import 'package:server_box/core/tailscale/errors.dart';
import 'package:server_box/core/utils/transport_failover.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/route/server_route.dart';
import 'package:server_box/data/store/server.dart' show ServerChangedConcurrently;

/// Protocol-level stage at which a hop ran or failed.
enum DialStage {
  config,
  transport,
  verify,
  auth,
}

/// Failure classification table for route dialing (#2107 Failures).
///
/// Every dial failure is classified strictly by typed exception — never by
/// string matching — and attributed to the failing node (destination or hop).
enum DialFailureClass {
  /// Network, timeout, forwardLocal timeout, relay refused, Tailscale signed
  /// out / peer offline, or retryable/unavailable Tailcat error -> try next.
  unreachable,

  /// `SSHHostkeyMismatch` or `MonitorHttpErrType.certChanged` -> exclude this
  /// node (and all candidates traversing it) without sending credentials.
  verificationMismatch,

  /// Unknown host key or `MonitorHttpErrType.certUnconfirmed` -> deferred
  /// until all recorded-key candidates fail, then confirmed one at a time.
  firstContact,

  /// SSH auth failure after a verified host key, `passwordChangeRequired`, or
  /// Monitor `/login` refused -> exclude every remaining candidate presenting
  /// the same credential to avoid lockouts.
  authentication,

  /// SOCKS5 auth failure or HTTP 407 / 403 from a proxy -> exclude every
  /// remaining candidate traversing that proxy node.
  proxyDenial,

  /// Explicit user refusal or cancellation (`SSHHostkeyRejected`,
  /// `SshAuthCancelled`, `SshInteractionRequired`, `MonitorHttpErrType.cancelled`,
  /// `DialCancelledException`) -> stop the entire dial immediately.
  userDecision,

  /// Missing/pending reference, `ServerChangedConcurrently`, or incompatible
  /// agent protocol -> stop, never fall back.
  configuration,
}

/// Typed exception thrown by `ProxySocket` / `ProxyNodeDialer` when the proxy
/// explicitly denies authentication or forbids tunneling (SOCKS5 auth failure,
/// HTTP 407 / 403).
final class ProxyDenialException implements Exception {
  const ProxyDenialException(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() => 'ProxyDenialException: $message';
}

/// Typed exception thrown when a route has a missing, held, cyclic, or
/// otherwise invalid configuration reference.
final class RouteConfigurationException implements Exception {
  const RouteConfigurationException(
    this.message, {
    this.nodeId,
  });

  final String message;
  final String? nodeId;

  @override
  String toString() => 'RouteConfigurationException: $message';
}

/// Typed failure attributed to a single candidate attempt.
final class RouteAttemptFailure {
  const RouteAttemptFailure({
    required this.route,
    required this.failureClass,
    required this.error,
    required this.stackTrace,
    this.failingNodeId,
  });

  final ServerRoute route;

  /// Node that failed (the destination node or an upstream hop node).
  final String? failingNodeId;
  final DialFailureClass failureClass;
  final Object error;
  final StackTrace stackTrace;

  @override
  String toString() =>
      'RouteAttemptFailure(route=${route.nodeId}, node=$failingNodeId, '
      'class=${failureClass.name}, error=$error)';
}

/// Thrown when every candidate route in a dial attempt fails, carrying the
/// complete per-candidate typed failure list (#2107 Failures).
final class RouteDialException implements Exception {
  RouteDialException(List<RouteAttemptFailure> failures)
    : failures = List.unmodifiable(failures);

  final List<RouteAttemptFailure> failures;

  static const _primaryPriority = <DialFailureClass>[
    DialFailureClass.userDecision,
    DialFailureClass.configuration,
    DialFailureClass.authentication,
    DialFailureClass.verificationMismatch,
    DialFailureClass.proxyDenial,
    DialFailureClass.firstContact,
  ];

  RouteAttemptFailure? get _primaryFailure {
    if (failures.isEmpty) return null;
    for (final cls in _primaryPriority) {
      for (final f in failures) {
        if (f.failureClass == cls) return f;
      }
    }
    final latestByRoute = <String, RouteAttemptFailure>{};
    for (final f in failures) {
      latestByRoute[f.route.nodeId] = f;
    }
    for (final f in latestByRoute.values) {
      if (CloudflareAccessErr.loginRequiredIn(f.error) != null) return f;
    }
    return failures.last;
  }

  /// Representative underlying error for callers that surface a single error
  /// (prioritized strictly by tier: userDecision -> configuration ->
  /// authentication -> verificationMismatch -> proxyDenial -> firstContact ->
  /// final attempt error).
  Object get primaryError =>
      _primaryFailure?.error ?? const DialCancelledException();

  StackTrace get primaryStackTrace =>
      _primaryFailure?.stackTrace ?? StackTrace.current;

  @override
  String toString() =>
      'RouteDialException(${failures.length} attempts failed: '
      '${failures.map((f) => '${f.failingNodeId ?? f.route.nodeId}:${f.failureClass.name}').join(', ')})';
}

/// Internal wrapper attributing a failure to the exact hop or destination node
/// that raised it while traversing a candidate chain.
final class NodeDialFailure implements Exception {
  const NodeDialFailure({
    required this.nodeId,
    required this.failureClass,
    required this.error,
    required this.stackTrace,
    this.credentialId,
    this.excludeNode,
    this.stage,
  });

  final String nodeId;
  final DialFailureClass failureClass;
  final Object error;
  final StackTrace stackTrace;
  final String? credentialId;

  /// Explicit node exclusion override for [RouteDialer]:
  /// - `true`: exclude [nodeId] even when [failureClass] is [DialFailureClass.unreachable].
  /// - `false`: do not exclude [nodeId] even when [failureClass] is [DialFailureClass.proxyDenial].
  /// - `null`: follow the default exclusion rule for [failureClass].
  final bool? excludeNode;

  /// Protocol-level stage where this node failed, when known (for example
  /// `verify` or `auth` inside a cold SSH/Monitor bastion hop).
  final DialStage? stage;

  NodeDialFailure copyWith({
    String? nodeId,
    bool? excludeNode,
    DialStage? stage,
  }) => NodeDialFailure(
    nodeId: nodeId ?? this.nodeId,
    failureClass: failureClass,
    error: error,
    stackTrace: stackTrace,
    credentialId: credentialId,
    excludeNode: excludeNode ?? this.excludeNode,
    stage: stage ?? this.stage,
  );

  @override
  String toString() =>
      'NodeDialFailure(node=$nodeId, class=${failureClass.name}, error=$error)';
}

/// Classifies [error] according to #2107's typed failure table.
///
/// Set [fromProxy] to true when [error] originated from a `ProxyNode`
/// handshake (so `SSHErr(type: auth)` maps to [DialFailureClass.proxyDenial]).
DialFailureClass classifyDialFailure(
  Object error, {
  bool fromProxy = false,
}) {
  switch (error) {
    case NodeDialFailure(:final failureClass):
      return failureClass;
    case ProxyDenialException():
      return DialFailureClass.proxyDenial;
    case RouteConfigurationException() ||
        ServerChangedConcurrently() ||
        PrivateKeyChangedException():
      return DialFailureClass.configuration;
    case DialCancelledException() ||
        SshAuthCancelled() ||
        SshInteractionRequired() ||
        SSHHostkeyRejected():
      return DialFailureClass.userDecision;
    case SSHHostkeyMismatch():
      return DialFailureClass.verificationMismatch;
    case SSHHostkeyError():
      return DialFailureClass.userDecision;
    case SSHAuthAbortError(:final reason):
      if (reason != null) {
        return classifyDialFailure(reason, fromProxy: fromProxy);
      }
      return DialFailureClass.authentication;
    case SSHAuthFailError() || SSHAuthError():
      return DialFailureClass.authentication;
    case SSHSocketError(:final error):
      return classifyDialFailure(error, fromProxy: fromProxy);
    case SSHErr(:final type, :final cause):
      if (cause != null) {
        final inner = classifyDialFailure(cause, fromProxy: fromProxy);
        if (inner != DialFailureClass.unreachable) return inner;
      }
      if (type == SSHErrType.passwordChangeRequired) {
        return DialFailureClass.authentication;
      }
      if (type == SSHErrType.auth) {
        return fromProxy
            ? DialFailureClass.proxyDenial
            : DialFailureClass.authentication;
      }
      if (type == SSHErrType.agent || type == SSHErrType.noPrivateKey) {
        return DialFailureClass.configuration;
      }
      return DialFailureClass.unreachable;
    case MonitorHttpErr(:final type):
      return switch (type) {
        MonitorHttpErrType.certChanged =>
          DialFailureClass.verificationMismatch,
        MonitorHttpErrType.certUnconfirmed => DialFailureClass.firstContact,
        MonitorHttpErrType.cancelled => DialFailureClass.userDecision,
        MonitorHttpErrType.loginFailed ||
        MonitorHttpErrType.auth ||
        MonitorHttpErrType.reauth => DialFailureClass.authentication,
        MonitorHttpErrType.agentTooOld ||
        MonitorHttpErrType.clientTooOld => DialFailureClass.configuration,
        MonitorHttpErrType.net ||
        MonitorHttpErrType.targetUnreachable ||
        MonitorHttpErrType.relayForbidden ||
        MonitorHttpErrType.notGranted ||
        MonitorHttpErrType.forbidden ||
        MonitorHttpErrType.sudoRefused ||
        MonitorHttpErrType.notFound ||
        MonitorHttpErrType.badRequest ||
        MonitorHttpErrType.conflict ||
        MonitorHttpErrType.modified ||
        MonitorHttpErrType.invalidResponse ||
        MonitorHttpErrType.unknown => DialFailureClass.unreachable,
      };
    case TailscaleErr(:final type):
      // Invalid Tailcat/Tailscale arguments are configuration errors and must
      // not silently fall back to an alternate route; signed out / peer
      // offline / timeout / dialFailed / unavailable try the next candidate.
      if (type == TailscaleErrType.invalidArg) {
        return DialFailureClass.configuration;
      }
      return DialFailureClass.unreachable;
    case CloudflareAccessErr(:final type):
      return switch (type) {
        CloudflareAccessErrType.invalidHost ||
        CloudflareAccessErrType.invalidCredential ||
        CloudflareAccessErrType.noAccessApp ||
        CloudflareAccessErrType.metadataInvalid =>
          DialFailureClass.configuration,
        CloudflareAccessErrType.loginCancelled =>
          DialFailureClass.userDecision,
        CloudflareAccessErrType.denied => DialFailureClass.proxyDenial,
        CloudflareAccessErrType.loginRequired ||
        CloudflareAccessErrType.loginTimeout ||
        CloudflareAccessErrType.upgradeFailed ||
        CloudflareAccessErrType.transport ||
        CloudflareAccessErrType.notSaved ||
        CloudflareAccessErrType.closed => DialFailureClass.unreachable,
      };
    case SocketException() || TimeoutException() || HandshakeException() || HttpException():
      return DialFailureClass.unreachable;
    default:
      return DialFailureClass.unreachable;
  }
}
