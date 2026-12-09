import 'dart:async';
import 'dart:io';

import 'package:dartssh2/dartssh2.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/core/diag.dart';
import 'package:server_box/core/route/connection.dart';
import 'package:server_box/core/route/failures.dart';
import 'package:server_box/core/route/hop_pool.dart';
import 'package:server_box/core/route/route_dial_service.dart';
import 'package:server_box/core/ssh/auth.dart';
import 'package:server_box/core/ssh/dial_hooks.dart';
import 'package:server_box/core/ssh/host_keys.dart';
import 'package:server_box/core/ssh/noninteractive.dart';
import 'package:server_box/core/tailscale/errors.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/route/legacy_spi.dart' show RouteIds;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/host_cert_authority.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/model/server/ssh_proxy.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/store/node.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/src/rust/api/control_master.dart' show MuxError;

enum GenSSHClientStatus { socket, key, pwd }

Future<SSHClient> genClient(
  Spi spi, {
  void Function(GenSSHClientStatus)? onStatus,

  /// Preloaded private keys keyed by `SshCredential.keyRefs` for isolate mode;
  /// otherwise credentials come from [Stores.key].
  Map<String, String>? privateKeysByKeyId,

  /// Preloaded jump servers keyed by server id for isolate mode; otherwise
  /// servers come from [Stores.server].
  Map<String, Spi>? jumpSpisById,

  /// Preloaded SSH proxies keyed by proxy id for isolate mode; otherwise
  /// proxies come from [Stores.sshProxy].
  Map<String, SshProxy>? proxiesById,

  /// Preloaded userspace Tailscale accounts keyed by account id for isolate
  /// mode; otherwise accounts come from [Stores.tailscaleAccount].
  Map<String, TailscaleAccount>? tailscaleAccountsById,

  /// Pre-resolved device-local Tailscale state root for isolate mode (where
  /// `path_provider` platform channels are unavailable).
  String? tailscaleStateRoot,
  Duration timeout = const Duration(seconds: 5),

  /// Handles keyboard-interactive authentication prompts.
  SSHKeyboardInteractiveHandler? onKeyboardInteractive,
  Map<String, String>? knownHostFingerprints,

  /// Preferred in isolate mode; otherwise from [Stores.setting].
  List<HostCertAuthority>? hostCertAuthorities,
  HostKeyPersistCallback? onHostKeyAccepted,

  /// Ignored when [unattended] is non-null: unattended connections always
  /// decline host-key prompts.
  Future<bool> Function(HostKeyPromptInfo info)? onHostKeyPrompt,
  NonInteractiveSsh? unattended,
}) async {
  // TODO(#2107): remove legacy Spi validation and `via` derivation once PR 7
  // removes legacy Spi connection fields.
  final ssh = spi.ssh;
  if (spi.routes.isEmpty) {
    if (ssh == null) {
      throw SSHErr(
        type: SSHErrType.connect,
        message: 'No SSH credential configured for ${spi.name}',
      );
    }
    if (!ssh.hasTailcat && ssh.ip.trim().isEmpty) {
      throw SSHErr(
        type: SSHErrType.connect,
        message: 'No SSH host or Tailcat address configured for ${spi.name}',
      );
    }
  }

  final via = _diagViaForSpi(spi);

  if (Diag.enabled) {
    Diag.crumb(
      SbDiag.server,
      'ssh connect',
      data: {
        'server': Redact.id(spi.id),
        'host': ssh?.hasTailcat == true
            ? SshCredential.tailcatDisplayHost
            : Redact.host(ssh?.ip ?? spi.name),
        'via': via,
      },
    );
  }

  onStatus?.call(GenSSHClientStatus.socket);

  // When test dial hooks are active, isolate the hop pool per call so mock
  // jump clients never bleed across independent test scenarios.
  final isolatedPool = SshDialHooks.current != null
      ? HopPool<SSHClient>(idleTimeout: const Duration(seconds: 30))
      : null;

  final effectiveMode = RouteDialService.resolveDialMode(null, spi.dialMode);
  try {
    final result = await RouteDialService.dialSpi(
      spi,
      allowed: const {NodeKind.ssh},
      mode: effectiveMode,
      timeout: timeout,
      onStatus: onStatus,
      privateKeysByKeyId: privateKeysByKeyId,
      jumpSpisById: jumpSpisById,
      proxiesById: proxiesById,
      tailscaleAccountsById: tailscaleAccountsById,
      tailscaleStateRoot: tailscaleStateRoot,
      onKeyboardInteractive: onKeyboardInteractive,
      knownHostFingerprints: knownHostFingerprints,
      hostCertAuthorities: hostCertAuthorities,
      onHostKeyAccepted: onHostKeyAccepted,
      onHostKeyPrompt: onHostKeyPrompt,
      unattended: unattended,
      sshHopPool: isolatedPool ?? RouteDialService.sharedSshHopPool,
      awaitSshHandshake: effectiveMode == DialMode.race,
    );
    final conn = result.connection as SshConnection;
    unawaited(
      conn.client.done.catchError((_) {}).whenComplete(() {
        conn.release();
        isolatedPool?.dispose();
      }),
    );
    return conn.client;
  } on RouteDialException catch (e) {
    isolatedPool?.dispose();
    final primary = e.primaryError;
    if (Diag.enabled) {
      Diag.crumb(
        SbDiag.server,
        'ssh connect failed',
        level: DiagLevel.warning,
        data: {'via': via, 'at': 'route', 'error': Redact.error(primary)},
      );
    }
    if (primary is RouteConfigurationException) {
      final proxyId = spi.ssh?.proxyId?.trim();
      final isMissingProxy =
          proxyId != null &&
          proxyId.isNotEmpty &&
          (primary.nodeId == proxyId ||
              primary.nodeId == RouteIds.proxyNode(proxyId) ||
              primary.message.contains(proxyId));
      final msg = isMissingProxy
          ? 'SSH proxy not found ($proxyId): ${primary.message}'
          : primary.message;
      throw SSHErr(
        type: SSHErrType.connect,
        message: msg,
        cause: primary,
        retryable: false,
      );
    }
    if (primary is ProxyDenialException) {
      throw SSHErr(
        type: SSHErrType.auth,
        message: primary.message,
        cause: primary.cause,
        retryable: false,
      );
    }
    Error.throwWithStackTrace(primary, e.primaryStackTrace);
  } catch (e) {
    isolatedPool?.dispose();
    if (Diag.enabled) {
      Diag.crumb(
        SbDiag.server,
        'ssh connect failed',
        level: DiagLevel.warning,
        data: {'via': via, 'at': 'route', 'error': Redact.error(e)},
      );
    }
    rethrow;
  }
}

String _diagViaForSpi(Spi spi) {
  if (spi.routes.isNotEmpty && getIt.isRegistered<NodeStore>()) {
    for (final r in spi.routes) {
      if (!r.enabled) continue;
      final dest = Stores.node.fetchOne(r.nodeId);
      if (dest is! SshNode) continue;
      final viaId = dest.via;
      if (viaId == null) return 'direct';
      final hop = Stores.node.fetchOne(viaId);
      return switch (hop) {
        SshNode() || MonitorNode() => 'jump',
        ProxyNode() => 'ssh_proxy',
        TailscaleNode() => 'tailscale',
        CommandNode() => 'proxy',
        TailcatNode() => 'tailcat',
        _ => 'direct',
      };
    }
  }
  // TODO(#2107): remove legacy Spi `via` inference once PR 7 drops old fields.
  final ssh = spi.ssh;
  return switch (ssh) {
    _ when spi.resolvedJumpIds.isNotEmpty => 'jump',
    _ when ssh?.proxyId != null && ssh!.proxyId!.trim().isNotEmpty =>
      'ssh_proxy',
    _ when ssh?.tailscaleAccountId != null &&
        ssh!.tailscaleAccountId!.trim().isNotEmpty =>
      'tailscale',
    _ when ssh?.proxyCommand != null => 'proxy',
    _ when ssh?.hasTailcat == true => 'tailcat',
    _ => 'direct',
  };
}

/// Whether [error] is a proxy authentication/authorization denial (such as
/// SOCKS5 auth or ruleset denial, or HTTP 401/403/407) that must not trigger
/// retries or failover through that proxy.
bool isProxyDenialError(Object error) {
  return error is ProxyDenialException ||
      (error is SSHErr && error.type == SSHErrType.auth);
}

bool isJumpFailoverError(Object error) {
  if (error is SSHAuthAbortError) {
    final reason = error.reason;
    if (reason == null) return false;
    return isJumpFailoverError(reason);
  }
  if (isProxyDenialError(error)) {
    return false;
  }
  if (error is SSHAuthFailError ||
      error is SSHAuthError ||
      error is SSHHostkeyError) {
    return false;
  }
  if (error is SSHErr) {
    if (error.cause case final cause?) {
      return (error.retryable || error.type == SSHErrType.connect) &&
          isJumpFailoverError(cause);
    }
    return error.retryable;
  }
  if (error is SSHSocketError) {
    final inner = error.error;
    if (inner is SSHErr || inner is SSHAuthError || inner is SSHHostkeyError) {
      return isJumpFailoverError(inner);
    }
    return true;
  }
  if (error is TailscaleErr) {
    return error.isRetryable || error.type == TailscaleErrType.unavailable;
  }
  return error is TimeoutException ||
      error is SocketException ||
      error is SSHHandshakeError ||
      error is SSHChannelOpenError ||
      error is SSHKeepAliveError ||
      error is SSHStateError ||
      error is MuxError ||
      error is ProcessException;
}

Future<void> ensureKnownHostKey(
  Spi spi, {
  Duration timeout = const Duration(seconds: 5),
  SSHKeyboardInteractiveHandler? onKeyboardInteractive,
  Map<String, Spi>? jumpSpisById,
  Map<String, SshProxy>? proxiesById,
  Map<String, TailscaleAccount>? tailscaleAccountsById,
  String? tailscaleStateRoot,
}) async {
  final cache = loadKnownHostFingerprints();
  if (hasKnownHostFingerprint(spi, cache)) {
    return;
  }

  final client = await genClient(
    spi,
    timeout: timeout,
    onKeyboardInteractive: onKeyboardInteractive,
    jumpSpisById: jumpSpisById,
    proxiesById: proxiesById,
    tailscaleAccountsById: tailscaleAccountsById,
    tailscaleStateRoot: tailscaleStateRoot,
    knownHostFingerprints: cache,
  );

  try {
    await client.authenticated;
  } finally {
    client.close();
  }
}
