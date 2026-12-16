import 'dart:async';

import 'package:dartssh2/dartssh2.dart';
import 'package:server_box/core/route/dial_cancel.dart';
import 'package:server_box/core/route/node_dialers.dart';
import 'package:server_box/core/route/route_transport.dart';
import 'package:server_box/core/ssh/algorithms.dart';
import 'package:server_box/core/ssh/host_keys.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/store/credential.dart';
import 'package:server_box/data/store/node.dart';
import 'package:server_box/data/store/pending_ref.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/data/store/tailscale_account.dart';

/// The host key [node]'s server presents, read in the handshake and refused
/// before anything is sent to sign in. Null when it does not answer within
/// [timeout], connecting included, or a hop of [node]'s `via` chain is
/// missing: a probe never goes around a hop.
///
/// [node] and its hops are dialed as the route layer dials them, the hops
/// read from [nodesById] (the stores when null). Proposes what a connection
/// to [node] would, with [prefer] first when given: a server whose key was
/// remembered under that type negotiates it again.
Future<HostKeyId?> probeHostKey(
  SshNode node, {
  String? prefer,
  Map<String, Node>? nodesById,
  Map<String, route.Credential>? credentialsById,
  Map<String, TailscaleAccount>? tailscaleAccountsById,
  Duration? timeout,
}) async {
  if (node.host.trim().isEmpty) return null;
  final nodes = <String, Node>{
    ...?nodesById ??
        (getIt.isRegistered<NodeStore>()
            ? {for (final n in Stores.node.fetch()) n.id: n}
            : null),
    node.id: node,
  };
  final userspace = _chainOf(node, nodes).any(
    (n) => n is TailscaleNode || n is TailcatNode,
  );
  final effectiveTimeout =
      timeout ?? Duration(seconds: userspace ? 15 : 4);
  final credentials =
      credentialsById ??
      (getIt.isRegistered<CredentialStore>()
          ? {for (final c in Stores.credential.fetch()) c.id: c}
          : const <String, route.Credential>{});
  final accounts =
      tailscaleAccountsById ??
      (getIt.isRegistered<TailscaleAccountStore>()
          ? {for (final a in Stores.tailscaleAccount.fetch()) a.id: a}
          : const <String, TailscaleAccount>{});
  // A hop whose `via` or credential is still pending in `sync_state` would
  // be dialed around: refused, as a missing hop is.
  if (nodesById == null && getIt.isRegistered<NodeStore>()) {
    final pendingVias = PendingRefs.allNodeVias(Stores.node.db);
    final pendingCreds = PendingRefs.allNodeCreds(Stores.node.db);
    if (_chainOf(node, nodes).any(
      (n) => pendingVias.containsKey(n.id) || pendingCreds.containsKey(n.id),
    )) {
      return null;
    }
  }
  final cred = credentials[node.credentialId];
  // Fallback for `%n` on nodes without an explicit `SshNode.alias`: their
  // owning server's name.
  final serverNames = getIt.isRegistered<ServerStore>()
      ? {for (final s in Stores.server.fetch()) s.id: s.name}
      : const <String, String>{};
  final owner = node.ownerServerId;
  final context = RouteDialContext(
    spi: Spi(
      id: owner ?? node.id,
      name: (owner == null ? null : serverNames[owner]) ?? node.name ?? node.host,
    ),
    serverNamesById: serverNames,
    nodesById: nodes,
    credentialsById: credentials,
    tailscaleAccountsById: accounts,
    // A bastion on the way is trusted as it is for a dial, and never asked
    // about: a probe has nobody to ask.
    knownHostFingerprints: loadKnownHostFingerprints(),
    hostCertAuthorities: loadHostCertAuthorities(),
    onHostKeyPrompt: (_) async => false,
    allowBrowserAuth: false,
    timeout: effectiveTimeout,
  );
  final cancel = DialCancel();
  RouteTransport? transport;
  SSHClient? client;
  final found = Completer<HostKeyId?>();
  Future<void> run() async {
    final opened = await openTransportChainForNode(
      node,
      context: context,
      cancel: cancel,
    );
    // Too late: the caller has given up, and `finally` has run.
    if (found.isCompleted) {
      opened.destroy();
      return;
    }
    transport = opened;
    client = SSHClient(
      RouteTransportSshSocket(opened, label: 'Probe(${node.id})'),
      username: cred is route.SshCredential ? cred.user : 'root',
      algorithms: SshAlgorithms.of(node, pinnedKeyTypes: {?prefer}),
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
          // Refused, unreachable, a hop missing or not SSH: nothing to tell
          // them apart by.
          if (!found.isCompleted) found.complete(null);
        },
      ),
    );
    return await found.future;
  } finally {
    timer.cancel();
    cancel.cancel();
    client?.close();
    transport?.destroy();
  }
}

/// [node] and the hops its `via` names in [nodes], nearest first.
Iterable<Node> _chainOf(Node node, Map<String, Node> nodes) sync* {
  final seen = <String>{};
  Node? cur = node;
  while (cur != null && seen.add(cur.id)) {
    yield cur;
    cur = cur.via == null ? null : nodes[cur.via!];
  }
}
