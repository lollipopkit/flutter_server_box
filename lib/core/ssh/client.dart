import 'dart:async';
import 'dart:io';

import 'package:dartssh2/dartssh2.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/core/diag.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/ssh/agent.dart';
import 'package:server_box/core/ssh/algorithms.dart';
import 'package:server_box/core/ssh/auth.dart';
import 'package:server_box/core/ssh/control_master.dart';
import 'package:server_box/core/ssh/dial_hooks.dart';
import 'package:server_box/core/ssh/direct_socket.dart';
import 'package:server_box/core/ssh/host_keys.dart';
import 'package:server_box/core/ssh/identities.dart';
import 'package:server_box/core/ssh/key_unlock.dart';
import 'package:server_box/core/ssh/noninteractive.dart';
import 'package:server_box/core/ssh/owning_socket.dart';
import 'package:server_box/core/ssh/proxy_command_socket.dart';
import 'package:server_box/core/ssh/proxy_socket.dart';
import 'package:server_box/core/tailscale/errors.dart';
import 'package:server_box/core/tailscale/manager.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/server/host_cert_authority.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/model/server/ssh_proxy.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/store/ssh_proxy.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/data/store/tailscale_account.dart';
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
}) => _genClient(
  spi,
  onStatus: onStatus,
  privateKeysByKeyId: privateKeysByKeyId,
  jumpSpisById: jumpSpisById,
  proxiesById: proxiesById,
  tailscaleAccountsById: tailscaleAccountsById,
  tailscaleStateRoot: tailscaleStateRoot,
  timeout: timeout,
  onKeyboardInteractive: onKeyboardInteractive,
  knownHostFingerprints: knownHostFingerprints,
  hostCertAuthorities: hostCertAuthorities,
  onHostKeyAccepted: onHostKeyAccepted,
  onHostKeyPrompt: onHostKeyPrompt,
  unattended: unattended,
);

/// Validates [spi] has an SSH credential and adds its server id and address
/// to a copy of [visitedServerIds], throwing [SSHErr] on a jump-chain cycle.
({SshCredential ssh, Set<String> visited}) _enterJumpChain(
  Spi spi,
  Set<String>? visitedServerIds,
) {
  // Bound once, up front: everything below needs SSH, and a server reached
  // only over monitor's HTTP API has no credential to connect with
  final ssh = spi.ssh;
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

  final visited = visitedServerIds == null ? <String>{} : {...visitedServerIds};
  final currentServerId = hostKeyServerId(spi);
  if (!visited.add(currentServerId)) {
    throw SSHErr(
      type: SSHErrType.connect,
      message:
          'Invalid jump chain: cycle detected at ${spi.name} ($currentServerId)',
    );
  }
  // Also detect address-level cycles for cloned servers.
  final addrKey = ssh.hasTailcat
      ? 'tailcat:${ssh.tailcatAddress!.trim()}:${ssh.port}'
      : 'addr:${ssh.ip}:${ssh.port}';
  if (!visited.add(addrKey)) {
    throw SSHErr(
      type: SSHErrType.connect,
      message: ssh.hasTailcat
          ? 'Invalid jump chain: Tailcat cycle at ${spi.name}:${ssh.port}'
          : 'Invalid jump chain: address cycle at ${ssh.ip}:${ssh.port}',
    );
  }
  return (ssh: ssh, visited: visited);
}

Future<SSHClient> _genClient(
  Spi spi, {
  void Function(GenSSHClientStatus)? onStatus,
  Map<String, String>? privateKeysByKeyId,
  Map<String, Spi>? jumpSpisById,
  Map<String, SshProxy>? proxiesById,
  Map<String, TailscaleAccount>? tailscaleAccountsById,
  String? tailscaleStateRoot,
  Duration timeout = const Duration(seconds: 5),
  SSHKeyboardInteractiveHandler? onKeyboardInteractive,
  Map<String, String>? knownHostFingerprints,
  List<HostCertAuthority>? hostCertAuthorities,
  HostKeyPersistCallback? onHostKeyAccepted,
  Future<bool> Function(HostKeyPromptInfo info)? onHostKeyPrompt,
  NonInteractiveSsh? unattended,
  Set<String>? visitedServerIds,
}) async {
  final (:ssh, visited: chainVisitedServerIds) = _enterJumpChain(
    spi,
    visitedServerIds,
  );

  // Where the byte stream comes from is the axis that decides which half of
  // this function runs, and a failure looks the same from the outside whichever
  // it was. Recorded before the socket is opened, since a connection that never
  // returns leaves no later crumb.
  //
  // Guarded, because the two `Redact` calls are two hash passes and a regex,
  // and this runs per connection and again per jump hop. On the transfer
  // isolate — which installs no sink, statics being per isolate — that would
  // all be computed for a crumb nothing receives.
  final via = switch (ssh) {
    _ when spi.resolvedJumpIds.isNotEmpty => 'jump',
    _ when ssh.proxyId != null && ssh.proxyId!.trim().isNotEmpty => 'ssh_proxy',
    _ when ssh.tailscaleAccountId != null &&
        ssh.tailscaleAccountId!.trim().isNotEmpty =>
      'tailscale',
    _ when ssh.proxyCommand != null => 'proxy',
    _ when ssh.hasTailcat => 'tailcat',
    _ => 'direct',
  };
  if (Diag.enabled) {
    Diag.crumb(
      SbDiag.server,
      'ssh connect',
      data: {
        'server': Redact.id(spi.id),
        'host': ssh.hasTailcat
            ? SshCredential.tailcatDisplayHost
            : Redact.host(ssh.ip),
        'via': via,
      },
    );
  }

  /// The other end of the crumb above, which on its own says only that a
  /// connection was attempted.
  ///
  /// [at] is which half failed, and the halves fail for unrelated reasons: a
  /// socket that never opens is the network, the jump chain or the
  /// `ProxyCommand`, while everything after it is a key, a password or a host
  /// key that no longer matches. Together with `via` this says which of the
  /// three routes is unreliable and where — a question nothing else here can
  /// answer, since a caller is handed one error and cannot tell the phases
  /// apart either.
  void connectFailed(String at, Object e) {
    if (!Diag.enabled) return;
    Diag.crumb(
      SbDiag.server,
      'ssh connect failed',
      level: DiagLevel.warning,
      data: {'via': via, 'at': at, 'error': Redact.error(e)},
    );
  }

  onStatus?.call(GenSSHClientStatus.socket);

  final hostKeyCache = Map<String, String>.from(
    knownHostFingerprints ?? loadKnownHostFingerprints(),
  );
  final hostKeyPersist = onHostKeyAccepted ?? persistHostKeyFingerprint;
  final hostKeyPrompt = unattended == null
      ? onHostKeyPrompt ?? showHostKeyPrompt
      : (HostKeyPromptInfo _) async {
          unattended.decline();
          return false;
        };
  final authorities = hostCertAuthorities ?? loadHostCertAuthorities();

  String? alterUser;
  // Where the socket goes: the configured host, or `alterUrl`'s when the
  // first did not answer. The authorities are scoped to the host dialled.
  var dialHost = ssh.hasTailcat
      ? SshCredential.tailcatDisplayHost
      : ssh.ip;
  var dialPort = ssh.port;
  var usedAlterDirect = false;

  (String, String, int)? tryParseAlterUrl() {
    final raw = ssh.alterUrl?.trim();
    if (raw == null || raw.isEmpty) return null;
    try {
      return ssh.parseAlterUrl();
    } catch (e) {
      Loggers.app.warning('Invalid alterUrl for ${spi.name}', e);
      return null;
    }
  }

  final socket =
      await () async {
        // Proxy
        final jumpSpis = _resolveJumpCandidates(
          spi: spi,
          jumpSpisById: jumpSpisById,
        );
        final jumpIds = spi.resolvedJumpIds;
        if (jumpIds.isNotEmpty && jumpSpis.isEmpty) {
          final message = l10n.jumpServersNotFoundFmt(
            spi.name,
            jumpIds.join(', '),
          );
          Loggers.app.warning(message);
          throw SSHErr(type: SSHErrType.connect, message: message);
        }
        if (jumpSpis.isNotEmpty) {
          final parsedAlter = tryParseAlterUrl();
          Object? lastNetworkError;
          StackTrace? lastNetworkStack;

          Future<SSHSocket> forwardOrAlter(
            SSHClient jumpClient,
            String primaryHost,
            int primaryPort,
          ) async {
            try {
              final forwarded = await jumpClient
                  .forwardLocal(primaryHost, primaryPort)
                  .timeout(
                    timeout,
                    onTimeout: () => throw TimeoutException(
                      'forwardLocal timed out after ${timeout.inSeconds}s',
                    ),
                  );
              return OwningSocket(forwarded, jumpClient.close);
            } catch (e) {
              if (!isJumpFailoverError(e) || parsedAlter == null) rethrow;
              Loggers.app.warning(
                'forwardLocal to $primaryHost:$primaryPort failed, '
                'retrying alterUrl ${parsedAlter.$1}:${parsedAlter.$3}',
                e,
              );
              final forwarded = await jumpClient
                  .forwardLocal(parsedAlter.$1, parsedAlter.$3)
                  .timeout(
                    timeout,
                    onTimeout: () => throw TimeoutException(
                      'forwardLocal timed out after ${timeout.inSeconds}s',
                    ),
                  );
              alterUser = parsedAlter.$2;
              dialHost = parsedAlter.$1;
              dialPort = parsedAlter.$3;
              return OwningSocket(forwarded, jumpClient.close);
            }
          }

          for (final jumpSpi_ in jumpSpis) {
            SSHClient? jumpClient;
            try {
              // A master already connected to the jump opens the stream, as
              // `ssh -W` through it would: no session of this app's own there.
              try {
                final viaMaster = await openThroughMaster(
                  jumpSpi_,
                  host: ssh.ip,
                  port: ssh.port,
                  timeout: timeout,
                );
                if (viaMaster != null) return viaMaster;
              } catch (e) {
                if (!isJumpFailoverError(e) || parsedAlter == null) rethrow;
                final viaMasterAlt = await openThroughMaster(
                  jumpSpi_,
                  host: parsedAlter.$1,
                  port: parsedAlter.$3,
                  timeout: timeout,
                );
                if (viaMasterAlt != null) {
                  alterUser = parsedAlter.$2;
                  dialHost = parsedAlter.$1;
                  dialPort = parsedAlter.$3;
                  return viaMasterAlt;
                }
              }

              jumpClient = await _genClient(
                jumpSpi_,
                privateKeysByKeyId: privateKeysByKeyId,
                jumpSpisById: jumpSpisById,
                proxiesById: proxiesById,
                tailscaleAccountsById: tailscaleAccountsById,
                tailscaleStateRoot: tailscaleStateRoot,
                timeout: timeout,
                onKeyboardInteractive: onKeyboardInteractive,
                knownHostFingerprints: hostKeyCache,
                hostCertAuthorities: authorities,
                onHostKeyAccepted: hostKeyPersist,
                onHostKeyPrompt: hostKeyPrompt,
                unattended: unattended,
                visitedServerIds: chainVisitedServerIds,
              );

              await jumpClient.authenticated;
              unattended?.settle();
              return await forwardOrAlter(jumpClient, ssh.ip, ssh.port);
            } catch (e, stack) {
              try {
                jumpClient?.close();
              } catch (_) {}
              if (!isJumpFailoverError(e)) {
                rethrow;
              }
              // What this candidate declined is not why the next one fails.
              unattended?.settle();
              lastNetworkError = e;
              lastNetworkStack = stack;
              Loggers.app.warning(
                'Jump server ${jumpSpi_.name} failed, trying next candidate',
                e,
                stack,
              );
            }
          }

          Error.throwWithStackTrace(
            lastNetworkError ??
                SSHErr(
                  type: SSHErrType.connect,
                  message: l10n.noJumpServerAvailable,
                ),
            lastNetworkStack ?? StackTrace.current,
          );
        }

        final proxyId = ssh.proxyId?.trim();
        if (proxyId != null && proxyId.isNotEmpty) {
          final proxy = proxiesById != null
              ? proxiesById[proxyId]
              : (getIt.isRegistered<SshProxyStore>()
                    ? Stores.sshProxy.fetchOne(proxyId)
                    : null);
          if (proxy == null) {
            final message = 'SSH proxy not found for ${spi.name}: $proxyId';
            Loggers.app.warning(message);
            throw SSHErr(
              type: SSHErrType.connect,
              message: message,
              retryable: true,
            );
          }
          try {
            return await _open(
              SshDialAttempt(via: SshDialVia.proxy, server: spi, host: ssh.ip, port: ssh.port, through: proxy.id),
              () => ProxySocket.connect(
                proxy: proxy,
                host: ssh.ip,
                port: ssh.port,
                timeout: timeout,
              ),
            );
          } catch (e) {
            Loggers.app.warning('genClient proxy', e);
            if (isProxyDenialError(e)) rethrow;
            final res = tryParseAlterUrl();
            if (res == null) rethrow;
            try {
              alterUser = res.$2;
              dialHost = res.$1;
              dialPort = res.$3;
              return await _open(
                SshDialAttempt(via: SshDialVia.proxy, server: spi, host: res.$1, port: res.$3, through: proxy.id),
                () => ProxySocket.connect(
                  proxy: proxy,
                  host: res.$1,
                  port: res.$3,
                  timeout: timeout,
                ),
              );
            } catch (e) {
              Loggers.app.warning('genClient proxy alterUrl', e);
              rethrow;
            }
          }
        }

        final tailscaleAccountId = ssh.tailscaleAccountId?.trim();
        if (tailscaleAccountId != null && tailscaleAccountId.isNotEmpty) {
          final account = tailscaleAccountsById != null
              ? tailscaleAccountsById[tailscaleAccountId]
              : (getIt.isRegistered<TailscaleAccountStore>()
                    ? Stores.tailscaleAccount.fetchOne(tailscaleAccountId)
                    : null);
          if (account == null) {
            final message =
                'Tailscale account not found for ${spi.name}: $tailscaleAccountId';
            Loggers.app.warning(message);
            throw SSHErr(
              type: SSHErrType.connect,
              message: message,
              retryable: true,
            );
          }
          Future<SSHSocket> dialViaTailscale(String host, int port) async {
            try {
              return await _open(
                SshDialAttempt(via: SshDialVia.tailscale, server: spi, host: host, port: port, through: account.id),
                () => TailscaleManager.shared.connectSsh(
                  account,
                  host,
                  port,
                  timeout: timeout,
                  stateRoot: tailscaleStateRoot,
                ),
              );
            } on TailscaleErr catch (e, s) {
              Error.throwWithStackTrace(
                SSHErr(
                  type: e.isAuthDenial ? SSHErrType.auth : SSHErrType.connect,
                  message: e.message,
                  cause: e,
                  retryable: e.isRetryable,
                ),
                s,
              );
            }
          }

          try {
            return await dialViaTailscale(ssh.ip, ssh.port);
          } catch (e) {
            Loggers.app.warning('genClient tailscale', e);
            if (isProxyDenialError(e)) rethrow;
            if (e is SSHErr && !e.retryable) rethrow;
            final res = tryParseAlterUrl();
            if (res == null) rethrow;
            try {
              alterUser = res.$2;
              dialHost = res.$1;
              dialPort = res.$3;
              return await dialViaTailscale(res.$1, res.$3);
            } catch (e) {
              Loggers.app.warning('genClient tailscale alterUrl', e);
              rethrow;
            }
          }
        }

        final proxyCommand = ssh.proxyCommand;
        if (proxyCommand != null && proxyCommand.trim().isNotEmpty) {
          return await _open(
            SshDialAttempt(via: SshDialVia.command, server: spi, host: ssh.ip, port: ssh.port, through: proxyCommand),
            () => ProxyCommandSocket.connect(
              command: proxyCommand,
              host: ssh.ip,
              port: ssh.port,
              user: ssh.user,
              originalHost: spi.name,
              jump: ssh.resolvedJumpIds.join(','),
              timeout: timeout,
            ),
          );
        }

        if (ssh.hasTailcat) {
          try {
            return await _open(
              SshDialAttempt(
                via: SshDialVia.tailcat,
                server: spi,
                host: ssh.tailcatAddress!.trim(),
                port: ssh.port,
                through: ssh.tailcatDerpMapUrl?.trim(),
              ),
              () => TailscaleManager.shared.connectTailcatSsh(
                ssh.tailcatAddress!.trim(),
                ssh.port,
                derpMapUrl: ssh.tailcatDerpMapUrl?.trim(),
                timeout: timeout,
              ),
            );
          } on TailscaleErr catch (e, s) {
            if (e.isRetryable || e.type == TailscaleErrType.unavailable) {
              Loggers.app.warning('genClient tailcat', e);
              final res = tryParseAlterUrl();
              if (res != null) {
                try {
                  alterUser = res.$2;
                  dialHost = res.$1;
                  dialPort = res.$3;
                  usedAlterDirect = true;
                  return await _open(
                    SshDialAttempt(via: SshDialVia.direct, server: spi, host: res.$1, port: res.$3),
                    () => DirectSshSocket.connect(res.$1, res.$3, timeout: timeout),
                  );
                } catch (alterErr) {
                  Loggers.app.warning('genClient tailcat alterUrl', alterErr);
                  rethrow;
                }
              }
            }
            Error.throwWithStackTrace(
              SSHErr(
                type: SSHErrType.connect,
                message: e.message,
                cause: e,
                retryable: e.isRetryable,
              ),
              s,
            );
          }
        }

        // Direct
        try {
          return await _open(
            SshDialAttempt(via: SshDialVia.direct, server: spi, host: ssh.ip, port: ssh.port),
            () => DirectSshSocket.connect(ssh.ip, ssh.port, timeout: timeout),
          );
        } catch (e) {
          Loggers.app.warning('genClient', e);
          final res = tryParseAlterUrl();
          if (res == null) rethrow;
          try {
            alterUser = res.$2;
            dialHost = res.$1;
            dialPort = res.$3;
            return await _open(
              SshDialAttempt(via: SshDialVia.direct, server: spi, host: res.$1, port: res.$3),
              () => DirectSshSocket.connect(res.$1, res.$3, timeout: timeout),
            );
          } catch (e) {
            Loggers.app.warning('genClient alterUrl', e);
            rethrow;
          }
        }
      }().onError((Object e, s) {
        // Attached rather than wrapping the closure in a `try`, so the body above
        // keeps its indentation and stays reviewable against its own history.
        connectFailed('socket', e);
        Error.throwWithStackTrace(e, s);
      });

  // Everything past here can throw with the socket already open, and the
  // caller is given a key error and no handle — so nobody can close it. A
  // status poll retries, so one unreadable key used to mean one leaked socket
  // per attempt, or on the ProxyCommand path one leaked `/bin/sh` per attempt.
  //
  // `destroy`, not `close`: there is nothing buffered worth flushing, and on
  // the ProxyCommand path this is what kills the process.
  try {
    // Tailcat's own peer is not one a certificate is issued for.
    final certified = !ssh.hasTailcat || usedAlterDirect;
    final alsoKnownAs = ssh.ip.trim().isEmpty ? const <String>[] : [ssh.ip];
    final hooks = SshDialHooks.current;
    final client = hooks != null
        ? await hooks.client(
            SshClientAttempt(
              server: spi,
              socket: socket,
              user: alterUser ?? ssh.user,
              hostKeys: {
                for (final e in hostKeyCache.entries)
                  if (e.key.startsWith(hostKeyStorageKey(spi, '')))
                    e.key: e.value,
              },
              certifiedAs: certified
                  ? HostCertAuthority.principalsFor(
                      host: dialHost,
                      alsoKnownAs: alsoKnownAs,
                    )
                  : null,
            ),
          )
        : await _authenticatedClient(
            socket: socket,
            spi: spi,
            ssh: ssh,
            timeout: timeout,
            alterUser: alterUser,
            privateKeysByKeyId: privateKeysByKeyId,
            onStatus: onStatus,
            onKeyboardInteractive: onKeyboardInteractive,
            unattended: unattended,
            hostKeyVerifier: HostKeyVerifier(
              spi: spi,
              cache: hostKeyCache,
              persistCallback: hostKeyPersist,
              prompt: hostKeyPrompt,
            ),
            hostCertificateTrust: certified
                ? HostCertAuthority.trustFor(
                    authorities,
                    host: dialHost,
                    port: dialPort,
                    alsoKnownAs: alsoKnownAs,
                  )
                : null,
          );
    if (Diag.enabled) {
      Diag.crumb(SbDiag.server, 'ssh connect ok', data: {'via': via});
    }
    return client;
  } catch (e) {
    connectFailed('auth', e);
    socket.destroy();
    rethrow;
  }
}

/// [real], or what the test standing in for the network answers
/// ([SshDialHooks]).
Future<SSHSocket> _open(SshDialAttempt attempt, Future<SSHSocket> Function() real) =>
    SshDialHooks.current?.open(attempt) ?? real();

/// The client itself, once there is a socket to build it on.
///
/// Split out so that [genClient] has one place to undo the socket from: every
/// throw in here happens after it is open.
Future<SSHClient> _authenticatedClient({
  required SSHSocket socket,
  required Spi spi,
  required SshCredential ssh,
  required Duration timeout,
  required String? alterUser,
  required Map<String, String>? privateKeysByKeyId,
  required void Function(GenSSHClientStatus)? onStatus,
  required SSHKeyboardInteractiveHandler? onKeyboardInteractive,
  required NonInteractiveSsh? unattended,
  required HostKeyVerifier hostKeyVerifier,
  required SSHHostCertificateTrust? hostCertificateTrust,
}) async {
  final agent = await openSshAgent(
    ssh,
    // Keyboard-interactive counts: an imported host offers `SSH_AUTH_SOCK`'s
    // agent as OpenSSH does, and where there is none, the server's own prompt
    // is still the way in.
    hasOtherAuth:
        ssh.pwd?.isNotEmpty == true ||
        ssh.keyRefs.isNotEmpty ||
        onKeyboardInteractive != null,
    originalHost: spi.name,
  );
  try {
    final client = await _clientWith(
      socket: socket,
      spi: spi,
      ssh: ssh,
      timeout: timeout,
      alterUser: alterUser,
      privateKeysByKeyId: privateKeysByKeyId,
      onStatus: onStatus,
      onKeyboardInteractive: onKeyboardInteractive,
      unattended: unattended,
      hostKeyVerifier: hostKeyVerifier,
      hostCertificateTrust: hostCertificateTrust,
      agent: agent,
      forwardAgent: ssh.forwardAgent
          ? sshAgentConnector(ssh, originalHost: spi.name)
          : null,
    );
    if (agent != null) {
      // Needed only to sign; once authentication is over either way, nothing
      // asks it again.
      unawaited(
        client.authenticated
            .catchError((Object _) {})
            .whenComplete(agent.close),
      );
    }
    return client;
  } catch (_) {
    await agent?.close();
    rethrow;
  }
}

Future<SSHClient> _clientWith({
  required SSHSocket socket,
  required Spi spi,
  required SshCredential ssh,
  required Duration timeout,
  required String? alterUser,
  required Map<String, String>? privateKeysByKeyId,
  required void Function(GenSSHClientStatus)? onStatus,
  required SSHKeyboardInteractiveHandler? onKeyboardInteractive,
  required NonInteractiveSsh? unattended,
  required HostKeyVerifier hostKeyVerifier,
  required SSHHostCertificateTrust? hostCertificateTrust,
  required SSHAgentClient? agent,
  required Future<SSHAgentClient> Function()? forwardAgent,
}) async {
  SSHClient passwordClient() {
    onStatus?.call(
      agent == null ? GenSSHClientStatus.pwd : GenSSHClientStatus.key,
    );
    return SSHClient(
      socket,
      username: alterUser ?? ssh.user,
      identityAgent: agent,
      forwardAgent: forwardAgent,
      onPasswordRequest: () => ssh.pwd,
      onUserInfoRequest: onKeyboardInteractive == null
          ? null
          : (request) => onKeyboardInteractive(spi, request),
      onVerifyHostKey: hostKeyVerifier.call,
      hostCertificateTrust: hostCertificateTrust,
      algorithms: SshAlgorithms.of(
        ssh,
        preferCertificates: hostCertificateTrust != null,
        pinnedKeyTypes: hostKeyVerifier.pinnedKeyTypes,
      ),
      handshakeTimeout: timeout,
      authTimeout: timeout,
    );
  }

  final keyRefs = ssh.keyRefs;
  if (keyRefs.isEmpty) {
    return passwordClient();
  }
  final keyMaterial = <String, String>{};
  if (privateKeysByKeyId != null) {
    for (final ref in keyRefs) {
      final pem = privateKeysByKeyId[ref];
      if (pem != null) keyMaterial[ref] = pem;
    }
  } else {
    try {
      for (final entry in (await resolvePrivateKeysAsync(
        ssh,
        originalHost: spi.name,
      )).entries) {
        keyMaterial.putIfAbsent(entry.key, () => entry.value);
      }
    } catch (e, s) {
      if (ssh.pwd?.isNotEmpty != true && agent == null) rethrow;
      Loggers.app.warning(
        'SSH key unavailable for ${spi.name}; going on with '
        '${agent == null ? 'the password' : 'the agent\'s keys'}',
        e,
        s,
      );
      return passwordClient();
    }
  }
  if (keyMaterial.isEmpty) {
    if (ssh.pwd?.isNotEmpty == true || agent != null) {
      return passwordClient();
    }
    throw SSHErr(
      type: SSHErrType.noPrivateKey,
      message: l10n.privateKeyNotFoundFmt(
        ssh.firstKeyId ?? ssh.resolvedIdentityFiles.firstOrNull ?? keyRefs.first,
      ),
    );
  }

  onStatus?.call(GenSSHClientStatus.key);
  // A key stored encrypted is opened here, once per key per run. Nothing
  // happens for a key that is not — including one already opened before it was
  // handed to another isolate, which is why the transfer path can reach this
  // line with no screen to ask on.
  final openedKeys = <String>[];
  var deferredIdentity = false;
  Object? lastUnlockError;
  for (final entry in keyMaterial.entries) {
    try {
      openedKeys.add(await PrivateKeyUnlock.open(
        entry.value,
        unattended: unattended,
        cacheKey: entry.key,
        keyName: privateKeyDisplayName(entry.key),
      ));
    } on SshInteractionRequired {
      deferredIdentity = true;
    } on SSHErr catch (e, s) {
      // Dismissed just now: the person said no to this connection, which no
      // other key or method answers. A remembered refusal still falls through.
      if (PrivateKeyUnlock.isCancelled(e)) rethrow;
      lastUnlockError = e;
      if (keyMaterial.length == 1 &&
          ssh.pwd?.isNotEmpty != true &&
          agent == null) {
        rethrow;
      }
      Loggers.app.warning(
        'Skipping locked SSH key ${privateKeyDisplayName(entry.key)} for ${spi.name}',
        e,
        s,
      );
    }
  }
  if (openedKeys.isEmpty) {
    if (!deferredIdentity) {
      if (ssh.pwd?.isNotEmpty == true || agent != null) {
        return passwordClient();
      }
      if (lastUnlockError != null) throw lastUnlockError;
    }
  }

  Future<SSHClient> finish(SSHClient client) async {
    if (!deferredIdentity) return client;
    try {
      await client.authenticated;
      unattended?.settle();
      return client;
    } on SSHAuthError {
      client.close();
      throw SshInteractionRequired();
    } catch (_) {
      client.close();
      rethrow;
    }
  }
  final List<SSHKeyPair> identities;
  try {
    // Must use [compute] here, instead of [Computer.shared.start].
    // Which [identitiesOf] does, for whatever it has not parsed yet.
    identities = await identitiesOf(openedKeys);
  } catch (e, s) {
    // As a key that cannot be read, above: another way in goes on.
    if (ssh.pwd?.isNotEmpty == true || agent != null || deferredIdentity) {
      Loggers.app.warning(
        'SSH key for ${spi.name} does not parse; going on with '
        '${agent == null ? 'the password' : 'the agent\'s keys'}',
        e,
        s,
      );
      return finish(passwordClient());
    }
    // A PEM that will not parse is a key problem and the caller has a category
    // for those. Left raw it arrived as whatever the parser threw — naming
    // neither the key nor the server, and matching none of the handling every
    // other key failure gets.
    throw SSHErr(
      type: SSHErrType.noPrivateKey,
      message: l10n.privateKeyFileUnreadable(
        privateKeyDisplayName(keyRefs.first),
        '$e',
      ),
      cause: e,
    );
  }
  return finish(SSHClient(
    socket,
    // The same fallback user the password branch above uses. Key auth read
    // `ssh.user` regardless, so a server reached through its `alterUrl` — which
    // is where `alterUser` comes from — authenticated as the primary host's
    // user and failed with a permission error naming neither.
    username: alterUser ?? ssh.user,
    identities: identities,
    identityAgent: agent,
    forwardAgent: forwardAgent,
    onPasswordRequest: ssh.pwd?.isNotEmpty == true ? () => ssh.pwd : null,
    onUserInfoRequest: onKeyboardInteractive == null
        ? null
        : (request) => onKeyboardInteractive(spi, request),
    onVerifyHostKey: hostKeyVerifier.call,
    hostCertificateTrust: hostCertificateTrust,
    algorithms: SshAlgorithms.of(
      ssh,
      preferCertificates: hostCertificateTrust != null,
      pinnedKeyTypes: hostKeyVerifier.pinnedKeyTypes,
    ),
    handshakeTimeout: timeout,
    authTimeout: timeout,
  ));
}

List<Spi> _resolveJumpCandidates({
  required Spi spi,
  required Map<String, Spi>? jumpSpisById,
}) {
  final candidates = <Spi>[];
  for (final jumpId in spi.resolvedJumpIds) {
    final candidate = jumpSpisById?[jumpId] ?? Stores.server.fetchOneRaw(jumpId);
    if (candidate == null || candidates.any((e) => e.id == candidate.id)) {
      continue;
    }
    candidates.add(candidate);
  }
  return candidates;
}

/// Whether [error] is a proxy authentication/authorization denial (such as
/// SOCKS5 auth or ruleset denial, or HTTP 401/403/407) that must not trigger
/// `alterUrl` retries or jump-candidate failover.
bool isProxyDenialError(Object error) {
  return error is SSHErr && error.type == SSHErrType.auth;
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
}) => _ensureKnownHostKey(
  spi,
  timeout: timeout,
  onKeyboardInteractive: onKeyboardInteractive,
  jumpSpisById: jumpSpisById,
  proxiesById: proxiesById,
  tailscaleAccountsById: tailscaleAccountsById,
  tailscaleStateRoot: tailscaleStateRoot,
);

Future<void> _ensureKnownHostKey(
  Spi spi, {
  Duration timeout = const Duration(seconds: 5),
  SSHKeyboardInteractiveHandler? onKeyboardInteractive,
  Map<String, Spi>? jumpSpisById,
  Map<String, SshProxy>? proxiesById,
  Map<String, TailscaleAccount>? tailscaleAccountsById,
  String? tailscaleStateRoot,
  Set<String>? visitedServerIds,
}) async {
  final (ssh: _, visited: chainVisitedServerIds) = _enterJumpChain(
    spi,
    visitedServerIds,
  );

  final cache = loadKnownHostFingerprints();

  for (final jumpSpi in _resolveJumpCandidates(
    spi: spi,
    jumpSpisById: jumpSpisById,
  )) {
    if (!hasKnownHostFingerprint(jumpSpi, cache)) {
      await _ensureKnownHostKey(
        jumpSpi,
        timeout: timeout,
        onKeyboardInteractive: onKeyboardInteractive,
        jumpSpisById: jumpSpisById,
        proxiesById: proxiesById,
        tailscaleAccountsById: tailscaleAccountsById,
        tailscaleStateRoot: tailscaleStateRoot,
        visitedServerIds: chainVisitedServerIds,
      );
      cache.addAll(loadKnownHostFingerprints());
    }
  }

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
