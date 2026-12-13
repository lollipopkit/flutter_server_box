import 'package:dartssh2/dartssh2.dart' show SSHChannelOpenError;
import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/server/transport.dart';
import 'package:server_box/src/rust/api/bmc.dart' show CertInfo;

// Which kind a new failure is:
//
// - An `Err<Type>` here when the user is told what to do about it: a
//   connection, a transport or a server's own refusal, whose `solution` is the
//   advice. One enum per subsystem, matched by type, never by message.
// - Otherwise a typed `Exception` beside the service that throws it — a sealed
//   family where there are several reasons (`SharesFailure`, `StorageFailure`),
//   its `toString` already the user's words. A refusal from `sbm_parser` is its
//   own FRB enum (`ShareError`, `StorageError`), matched by case, never a string
//   code. Sudo refusing the password is `SudoRejected`.
// - `StateError` and `ArgumentError` only for a programming error: never shown
//   as a message, never caught to decide anything. A bare `Exception('...')`
//   or a thrown `String` is neither, and is not used.

/// Remote sync needs a backup password, and none is set.
///
/// Only an install that turned sync on before the password became required
/// gets here: every way of turning it on now asks for one first.
class RemoteBackupPasswordMissing implements Exception {
  const RemoteBackupPasswordMissing();

  @override
  String toString() => l10n.remoteBackupPasswordRequired;
}

final _authFailurePattern = RegExp(
  r'permission denied'
  r'|access denied'
  r'|too many authentication failures'
  r'|no more authentication methods'
  r'|\b(?:proxy\s+)?authenticat(?:ion|ed)\s+(?:failed|failure|error|required|rejected|refused|denied)'
  r'|\bauthoriz(?:ation|ed)\s+(?:failed|failure|error|required|rejected|refused|denied)'
  r'|\bauth\s+(?:failed|failure|error|required|rejected|refused|denied)'
  r'|\b(?:failed|unable)\s+to\s+(?:authenticate|authorize)\b'
  r'|\b(?:unauthenticated|unauthorized|not authenticated|not authorized)\b'
  r'|\b(?:invalid|bad)\s+credentials\b'
  r'|\blogin\s+failed\b',
);

/// Whether unstructured external CLI stderr (such as `ProxyCommand` output
/// without a structured status code) reports an authentication failure.
///
/// Matches specific failure phrases rather than isolated words like `auth` so
/// hostnames such as `auth.bastion.example` remain transport failures.
bool isAuthFailureMessage(String text) =>
    _authFailurePattern.hasMatch(text.toLowerCase());

/// Hardcoded refusal written to stderr by OpenSSH `session.c` when an
/// authenticated account has `force_pwchange = 1` and a non-PTY channel runs.
const _openSshPasswordChangeRequired =
    'Password change required but no TTY available.';

/// Whether unstructured SSH exec output contains OpenSSH's exact
/// `force_pwchange` non-PTY refusal.
bool isPasswordChangeRequiredMessage(String text) =>
    text.contains(_openSshPasswordChangeRequired);

enum SSHErrType {
  unknown,
  connect,
  auth,
  interactiveAuth,

  /// The account's password has expired and the SSH server requires an
  /// interactive TTY password change before non-PTY commands can run.
  passwordChangeRequired,
  noPrivateKey,

  /// The ssh-agent a server's keys come from could not be asked.
  agent,
  segments,
  writeScript,
  getStatus,
}

class SSHErr extends Err<SSHErrType> {
  const SSHErr({
    required super.type,
    super.message,
    this.cause,
    this.retryable = false,
  });

  /// What was thrown, where there was something: kept for the log and the
  /// crash report, which a message alone does not let anyone trace.
  final Object? cause;

  /// Whether retrying the connection or failing over to another jump candidate
  /// may succeed. Defaults to `false` so permanent configuration, validation,
  /// and rate-limit errors are never retried accidentally.
  final bool retryable;

  @override
  String? get solution => switch (type) {
    SSHErrType.auth => l10n.authFailTip,
    SSHErrType.interactiveAuth =>
        '${libL10n.authRequired}. ${libL10n.tapToAuth}.',
    SSHErrType.passwordChangeRequired => l10n.sshPasswordChangeRequiredTip,
    SSHErrType.writeScript => l10n.writeScriptFailTip,
    SSHErrType.noPrivateKey => l10n.noPrivateKeyTip,
    _ => null,
  };
}

enum LocalServerErrType {
  /// This build cannot run processes on this device — see
  /// `LocalServer.isSupported`. What a synced or restored local server reads
  /// as on a phone.
  unsupported,
  writeScript,
  getStatus,
}

/// Reading this device as a server failed. Its own type rather than an
/// [SSHErr], because the advice SSH errors carry — keys, passwords, sshd — is
/// about a connection this server does not make.
class LocalServerErr extends Err<LocalServerErrType> {
  const LocalServerErr({required super.type, super.message});

  @override
  String? get solution => switch (type) {
    LocalServerErrType.unsupported => l10n.localServerUnsupported,
    LocalServerErrType.writeScript => l10n.writeScriptFailTip,
    LocalServerErrType.getStatus => null,
  };
}

enum ScriptErrType { writeScript }

/// The status script could not be written, whichever transport carried it.
class ScriptErr extends Err<ScriptErrType> {
  const ScriptErr({required super.type, super.message});

  @override
  String? get solution => switch (type) {
    ScriptErrType.writeScript => l10n.writeScriptFailTip,
  };
}

enum ContainerErrType {
  unknown,
  noClient,
  notInstalled,
  invalidVersion,
  segmentsNotMatch,
  parsePs,
  parseImages,
  parseStats,
  podmanDetected,
  sudoPasswordRequired,
  sudoPasswordIncorrect,
}

class ContainerErr extends Err<ContainerErrType> {
  const ContainerErr({required super.type, super.message});

  /// What to say instead of the type's name.
  ///
  /// The page shows this where a list would have been, so it has to read as a
  /// sentence about the machine rather than as an error class: "no container
  /// runtime here" is something the user can act on, `ContainerErr<unknown>`
  /// is not.
  String get title => switch (type) {
    ContainerErrType.notInstalled => l10n.containerNoRuntime,
    ContainerErrType.noClient => l10n.serverUnreachable,
    ContainerErrType.sudoPasswordRequired => l10n.containerSudoPasswordRequired,
    ContainerErrType.sudoPasswordIncorrect =>
      l10n.containerSudoPasswordIncorrect,
    ContainerErrType.invalidVersion ||
    ContainerErrType.segmentsNotMatch ||
    ContainerErrType.parsePs ||
    ContainerErrType.parseImages ||
    ContainerErrType.parseStats => l10n.containerUnreadable,
    ContainerErrType.podmanDetected => l10n.switchTo('Podman'),
    ContainerErrType.unknown => libL10n.error,
  };

  @override
  String? get solution => switch (type) {
    ContainerErrType.notInstalled => l10n.containerNoRuntimeTip,
    _ => null,
  };
}

enum MonitorHttpErrType {
  unknown,
  net,

  /// This side gave up on the request (a closed file backend), not the agent
  /// or the network.
  cancelled,
  loginFailed,
  auth,
  invalidResponse,

  /// The agent answered, and refuses what was asked for over this connection
  /// (plaintext HTTP): a command, a terminal, or a relayed connection. A 403
  /// from `/exec` or `/ws-ticket` — never retried, since only the link or its
  /// config changes the answer.
  notGranted,

  /// A request was refused.
  forbidden,

  /// The current password, which some changes ask for again, was missing or
  /// wrong.
  reauth,

  /// The change conflicts with the agent's state.
  conflict,

  /// A file write that named the version it was based on found the file
  /// changed since: the agent's `409 {"error":"modified"}`.
  modified,

  /// No such thing on the agent.
  notFound,

  /// The agent rejected the request's contents — a password too short, say.
  badRequest,

  /// The agent has to be updated before this app can reach it: older than
  /// this app reads (`sbm_parser::protocol`), or from before it had one
  /// account and wanting a user name to sign in.
  agentTooOld,

  /// The agent no longer answers this app: `426`, or what `/health` said.
  clientTooOld,

  /// Starting the agent's update needs root, and sudo refused the password
  /// given (or none was).
  sudoRefused,

  /// The Monitor could not connect to the address a relay names: the stream's
  /// `connect_failed`.
  targetUnreachable,

  /// The Monitor would not relay: the stream's `forbidden`, sent when its
  /// password changed or the link may not act (plain HTTP).
  relayForbidden,

  /// The agent's certificate is not one the system trusts, and none has been
  /// accepted for it: [MonitorHttpErr.cert] is what it presented.
  certUnconfirmed,

  /// The agent's certificate is not the one accepted before:
  /// [MonitorHttpErr.previousFingerprint] was pinned, [MonitorHttpErr.cert]
  /// is presented.
  certChanged,
}

class MonitorHttpErr extends Err<MonitorHttpErrType> {
  const MonitorHttpErr({
    required super.type,
    super.message,
    this.cert,
    this.previousFingerprint,
    this.nodeId,
  });

  /// The certificate the agent presented, for [MonitorHttpErrType.certUnconfirmed]
  /// and [MonitorHttpErrType.certChanged].
  final CertInfo? cert;

  /// The fingerprint that was pinned, for [MonitorHttpErrType.certChanged].
  final String? previousFingerprint;

  /// Route `MonitorNode.id` whose connection produced this error, when known.
  final String? nodeId;

  @override
  String? get solution => switch (type) {
    MonitorHttpErrType.auth => l10n.authFailTip,
    MonitorHttpErrType.notGranted => l10n.monitorNoRemoteAccess,
    MonitorHttpErrType.agentTooOld => l10n.monitorAgentTooOldTip,
    MonitorHttpErrType.clientTooOld => l10n.monitorClientTooOld,
    MonitorHttpErrType.targetUnreachable => l10n.tcpTargetUnreachable,
    MonitorHttpErrType.relayForbidden => l10n.monitorRelayForbidden,
    MonitorHttpErrType.certUnconfirmed => l10n.virtErrCertUnconfirmed,
    MonitorHttpErrType.certChanged => l10n.virtErrCertChanged,
    _ => null,
  };
}

enum ServerTcpErrType {
  /// The agent will not relay a connection over this link (plaintext HTTP
  /// without its `allow_insecure`). Decided before anything is dialled when
  /// the agent's answer is known.
  relayNotGranted,

  /// The caller does not use this transport for what it is connecting — a
  /// remote desktop to this device, say.
  notOffered,

  /// This device is the server, but this build cannot stand for it — see
  /// `LocalServer.isSupported`. A local server synced onto a phone names
  /// another machine, and dialling `localhost` there would reach the phone.
  localUnsupported,

  /// The transport was tried and could not open the connection.
  dial,
}

/// A TCP connection to an address as seen from a server could not be opened.
///
/// Names the [transport] that failed, and, when the server has two, what
/// happened on the [other] one: a server given both sets of credentials was
/// tried both ways, and the second failure alone would hide why the first did
/// not answer.
class ServerTcpErr extends Err<ServerTcpErrType> {
  const ServerTcpErr({
    required super.type,
    required this.transport,
    super.message,
    this.cause,
    this.other,
  });

  final ServerTransport transport;

  /// What the transport threw, for a [ServerTcpErrType.dial].
  final Object? cause;

  /// The other transport's failure, when there was a second one to try.
  final ServerTcpErr? other;

  @override
  String? get solution => switch (type) {
    // Refused by the Monitor itself, which may have said why.
    ServerTcpErrType.relayNotGranted =>
      (cause is Err ? (cause as Err).solution : null) ??
          l10n.monitorNoRemoteAccess,
    ServerTcpErrType.localUnsupported => l10n.localServerUnsupported,
    _ => switch (cause) {
      final Err err => err.solution,
      // RFC 4254 §5.1's reason codes.
      SSHChannelOpenError(code: 1) => l10n.sshTcpForwardingProhibited,
      SSHChannelOpenError(code: 2) => l10n.tcpTargetUnreachable,
      _ => null,
    },
  };

  /// Whether trying again soon may succeed: not when a server's settings
  /// refused the connection. A target not listening yet may be starting.
  bool get retryable => switch (type) {
    ServerTcpErrType.relayNotGranted ||
    ServerTcpErrType.notOffered ||
    ServerTcpErrType.localUnsupported => false,
    ServerTcpErrType.dial => switch (cause) {
      SSHChannelOpenError(code: 1) => false,
      _ => true,
    },
  };

  @override
  String toString() {
    final head = '$runtimeType<${type.name}> over ${transport.name}: $message';
    final other = this.other;
    return other == null ? head : '$head; also $other';
  }
}

enum VirtErrType {
  /// The host could not be reached: the transport failed (see
  /// [VirtErr.cause], often a [ServerTcpErr]), or the API did not answer.
  unreachable,

  /// The server has no usable configuration for this host — no PVE address,
  /// no password or token to log in with.
  notConfigured,

  /// The server this host was is gone — deleted, here or by a sync. Nothing
  /// is retried and there is nothing to edit.
  serverRemoved,

  /// PVE refused the login, the session or the token (HTTP 401), or its
  /// permission check refused this account something the host view needs
  /// (HTTP 403 outside a guest action — which keeps the session).
  authFailed,

  /// PVE wants a TOTP code: `VirtHostNotifier.submitTfa`.
  needTfa,

  /// The PVE certificate is not signed by a trusted CA and none has been
  /// confirmed: [VirtErr.cert] is what the server presented, for
  /// `VirtHostNotifier.confirmCert`.
  certUnconfirmed,

  /// The PVE certificate is not the one confirmed before:
  /// [VirtErr.previousFingerprint] was pinned, [VirtErr.cert] is presented.
  certChanged,

  /// The monitor agent does not relay TCP connections, and nothing else
  /// reaches the PVE API.
  relayNotGranted,

  /// The monitor agent refuses commands over this link, and nothing else
  /// reaches `virsh`.
  execNotGranted,

  /// `virsh` is not installed.
  notInstalled,

  /// libvirt refused this account, and sudo did not help (or there is none).
  permissionDenied,

  /// libvirt refused this account; sudo needs a password:
  /// `VirtHostNotifier.provideSudoPassword`.
  sudoPasswordRequired,

  /// The sudo password given was rejected.
  sudoPasswordRejected,

  /// The host answered with something this app cannot read.
  invalidResponse,

  /// A power action was refused or its task ended in an error; [message] is
  /// the host's own text.
  actionFailed,

  /// Not offered for this guest or host.
  unsupported,

  /// A new guest's name (or PVE VMID, or disk volume) is taken on the host.
  exists,

  /// The guest's configuration changed since it was read (PVE's digest,
  /// libvirt's persistent definition): the edit was not made, so as not to
  /// undo someone else's.
  conflict,
  unknown,
}

/// A Virtualization tab failure, for either backend.
///
/// What the UI branches on is [type]; the ones that need the user's input
/// ([VirtErrType.needTfa], [VirtErrType.certUnconfirmed],
/// [VirtErrType.certChanged], [VirtErrType.sudoPasswordRequired],
/// [VirtErrType.sudoPasswordRejected]) are [needsInput], and automatic
/// refreshes stop on them rather than repeating the same refusal.
class VirtErr extends Err<VirtErrType> {
  const VirtErr({
    required super.type,
    super.message,
    this.cause,
    this.cert,
    this.previousFingerprint,
  });

  /// What the transport or the parser threw.
  final Object? cause;

  /// The certificate PVE presented, for [VirtErrType.certUnconfirmed] and
  /// [VirtErrType.certChanged].
  final CertInfo? cert;

  /// The fingerprint that was pinned, for [VirtErrType.certChanged].
  final String? previousFingerprint;

  bool get needsInput => switch (type) {
    VirtErrType.needTfa ||
    VirtErrType.certUnconfirmed ||
    VirtErrType.certChanged ||
    VirtErrType.sudoPasswordRequired ||
    VirtErrType.sudoPasswordRejected ||
    VirtErrType.authFailed ||
    VirtErrType.notConfigured => true,
    _ => false,
  };

  @override
  String? get solution => switch (type) {
    VirtErrType.relayNotGranted =>
      (cause is Err ? (cause as Err).solution : null) ??
          l10n.monitorNoRemoteAccess,
    VirtErrType.execNotGranted => l10n.monitorNoRemoteAccess,
    VirtErrType.unreachable => cause is Err ? (cause as Err).solution : null,
    _ => null,
  };
}
