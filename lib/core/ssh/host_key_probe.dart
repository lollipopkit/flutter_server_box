import 'dart:async';

import 'package:dartssh2/dartssh2.dart';
import 'package:server_box/core/ssh/algorithms.dart';
import 'package:server_box/core/ssh/host_keys.dart';
import 'package:server_box/core/ssh/proxy_socket.dart';
import 'package:server_box/core/tailscale/manager.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/model/server/ssh_proxy.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/store/credential.dart';
import 'package:server_box/data/store/node.dart';
import 'package:server_box/data/store/stores.dart';

/// The host key [ssh]'s server presents, read in the handshake and refused
/// before anything is sent to sign in. Null when it does not answer within
/// [timeout], connecting included.
///
/// Proposes what a connection to [ssh] would, with [prefer] first when given:
/// a server whose key was remembered under that type negotiates it again.
Future<HostKeyId?> probeHostKey(
  SshCredential ssh, {
  String? prefer,
  SshProxy? proxy,
  TailscaleAccount? tailscaleAccount,
  Duration? timeout,
}) async {
  if (!ssh.hasTailcat && ssh.ip.trim().isEmpty) return null;
  final usesUserspaceNet =
      tailscaleAccount != null ||
      (ssh.tailscaleAccountId?.trim().isNotEmpty ?? false) ||
      ssh.hasTailcat;
  final effectiveTimeout =
      timeout ??
      (usesUserspaceNet
          ? const Duration(seconds: 15)
          : const Duration(seconds: 4));
  SSHSocket? socket;
  SSHClient? client;
  final found = Completer<HostKeyId?>();
  Future<void> run() async {
    final proxyId = ssh.proxyId?.trim();
    final SshProxy? resolvedProxy;
    if (proxy != null) {
      resolvedProxy = proxy;
    } else if (proxyId != null && proxyId.isNotEmpty) {
      final node = getIt.isRegistered<NodeStore>()
          ? Stores.node.fetchOne(proxyId)
          : null;
      if (node is! ProxyNode) return;
      final cred =
          node.credentialId != null && getIt.isRegistered<CredentialStore>()
          ? Stores.credential.fetchOne(node.credentialId!)
          : null;
      final proxyCred = cred is route.ProxyCredential ? cred : null;
      resolvedProxy = SshProxy(
        id: node.id,
        name: node.name ?? node.id,
        type: node.type.toLegacy(),
        host: node.host,
        port: node.port,
        user: proxyCred?.user,
        pwd: proxyCred?.pwd,
      );
    } else {
      resolvedProxy = null;
    }

    final tsId = ssh.tailscaleAccountId?.trim();
    final TailscaleAccount? resolvedTailscale;
    if (tailscaleAccount != null) {
      resolvedTailscale = tailscaleAccount;
    } else if (tsId != null && tsId.isNotEmpty) {
      resolvedTailscale = Stores.tailscaleAccount.fetchOne(tsId);
      // Do not bypass a configured Tailscale account by dialing directly.
      if (resolvedTailscale == null) return;
    } else {
      resolvedTailscale = null;
    }

    final connected = resolvedProxy != null
        ? await ProxySocket.connect(
            proxy: resolvedProxy,
            host: ssh.ip,
            port: ssh.port,
            timeout: effectiveTimeout,
          )
        : resolvedTailscale != null
        ? await TailscaleManager.shared.connectSsh(
            resolvedTailscale,
            ssh.ip,
            ssh.port,
            timeout: effectiveTimeout,
          )
        : ssh.hasTailcat
        ? await TailscaleManager.shared.connectTailcatSsh(
            ssh.tailcatAddress!.trim(),
            ssh.port,
            derpMapUrl: ssh.tailcatDerpMapUrl?.trim(),
            timeout: effectiveTimeout,
          )
        : await SSHSocket.connect(
            ssh.ip,
            ssh.port,
            timeout: effectiveTimeout,
          );
    // Too late: the caller has given up, and `finally` has run.
    if (found.isCompleted) {
      connected.destroy();
      return;
    }
    socket = connected;
    client = SSHClient(
      socket!,
      username: ssh.user,
      algorithms: SshAlgorithms.of(
        ssh,
        pinnedKeyTypes: {?prefer},
      ),
      onVerifyHostKey: (type, fingerprint) {
        if (!found.isCompleted) {
          found.complete((
            type: type,
            fingerprint: fingerprintToOpenSsh(fingerprint),
          ));
        }
        return false;
      },
    );
    await client!.done;
  }

  final timer = Timer(effectiveTimeout, () {
    if (!found.isCompleted) found.complete(null);
  });
  try {
    unawaited(
      run().then(
        (_) {
          if (!found.isCompleted) found.complete(null);
        },
        onError: (Object _) {
          // Refused, unreachable or not SSH: nothing to tell it apart by.
          if (!found.isCompleted) found.complete(null);
        },
      ),
    );
    return await found.future;
  } finally {
    timer.cancel();
    client?.close();
    socket?.destroy();
  }
}
