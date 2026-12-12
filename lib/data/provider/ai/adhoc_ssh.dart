import 'package:dartssh2/dartssh2.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:meta/meta.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/ssh/adhoc_prompt.dart';
import 'package:server_box/core/ssh/host_keys.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/legacy_spi.dart' show RouteIds;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/route_graph.dart';
import 'package:server_box/data/model/server/private_key_info.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/store/private_key.dart';
import 'package:server_box/data/store/stores.dart';

part 'adhoc_ssh.g.dart';

/// A host the Agent connected to for this conversation, which is not — or not
/// yet — a server in the app.
///
/// Held open across tool calls on purpose. The reason this exists at all is a
/// sequence: test the connection, install something, then configure the
/// server. Reconnecting per call would re-authenticate, re-ask for the host
/// key and re-ask for the password every time.
@immutable
class AdHocSshSession {
  const AdHocSshSession({
    required this.id,
    required this.spi,
    required this.client,
    this.sshNode,
    this.sshCredential,
    this.nodeId,
    this.fingerprint,
  });

  /// What tool calls name this connection by. Opaque, and meaningless after a
  /// restart — see [AdHocSshSessions].
  final String id;

  /// Carries the route-backed server header. Never persisted while the session
  /// is ad-hoc, and never put in a tool result: tool arguments and results are
  /// written into the conversation verbatim.
  ///
  /// Its [Spi.id] is generated up front rather than when the host is saved, so
  /// that the host key accepted now is filed under the same key the saved
  /// server will use and the user is not asked about it twice.
  final Spi spi;

  final SSHClient client;

  /// Unsaved owned SSH destination node for this ad-hoc session.
  final SshNode? sshNode;

  /// Unsaved owned SSH credential for this ad-hoc session.
  final route.SshCredential? sshCredential;

  /// The dialed [SshNode.id] under which the accepted host key was persisted,
  /// if different from [spi.id].
  final String? nodeId;

  /// The host key the user accepted, when they were asked. Null for a host
  /// already known, which is not asked about again.
  final String? fingerprint;

  String get label {
    final node = sshNode ?? SpiRouteQuery.primarySshNodeOf(spi);
    final cred = sshCredential ?? SpiRouteQuery.primarySshCredentialOf(spi);
    if (node != null) {
      return '${cred?.user}@${node.host}:${node.port}';
    }
    return spi.name;
  }

  /// Builds the unsaved route-backed server, owned node/credential, and
  /// self-contained [RouteGraph] this session dials on.
  static ({
    Spi spi,
    SshNode node,
    route.SshCredential credential,
    RouteGraph graph,
  })
  draftFor({
    required String host,
    required int port,
    required String user,
    required AdHocSshCredential credential,
  }) {
    final serverId = ShortId.generate();
    final credId = RouteIds.sshCredential(serverId);
    final nodeId = RouteIds.sshNode(serverId);
    final sshCred = route.SshCredential(
      id: credId,
      ownerServerId: serverId,
      user: user,
      pwd: credential.password,
      keyIds: [
        if (credential.keyId case final kid? when kid.isNotEmpty) kid,
      ],
    );
    final sshNode = SshNode(
      id: nodeId,
      ownerServerId: serverId,
      host: host,
      port: port,
      credentialId: credId,
    );
    final spi = Spi(
      name: '$user@$host',
      id: serverId,
      routes: [ServerRoute(nodeId: nodeId)],
    );
    final privateKeys = <String, PrivateKeyInfo>{};
    final keyId = credential.keyId;
    if (keyId != null &&
        keyId.isNotEmpty &&
        getIt.isRegistered<PrivateKeyStore>()) {
      final pki = Stores.key.fetchOne(keyId);
      if (pki != null) {
        privateKeys[keyId] = pki;
      }
    }
    final graph = RouteGraph(
      serverId: serverId,
      serverName: spi.name,
      routes: spi.routes,
      nodes: {nodeId: sshNode},
      credentials: {credId: sshCred},
      tailscaleAccounts: const {},
      privateKeys: privateKeys,
      knownHostFingerprints: loadKnownHostFingerprints(),
    );
    return (spi: spi, node: sshNode, credential: sshCred, graph: graph);
  }
}

/// Every host the Agent has open that is not a configured server.
///
/// In memory only. Nothing here is written to storage, so a restart ends every
/// one of them — which is also why a `session_id` from a restored conversation
/// resolves to nothing rather than to somebody else's connection.
@Riverpod(keepAlive: true)
class AdHocSshSessions extends _$AdHocSshSessions {
  /// The same map as [state], kept separately so that tearing the provider
  /// down can still close what is open: [state] cannot be read once disposal
  /// has begun, and that is exactly when the clients need closing.
  final _open = <String, AdHocSshSession>{};

  @override
  Map<String, AdHocSshSession> build() {
    _open.clear();
    // Sockets only, no storage: this runs while the app is being torn down,
    // and the boxes a fingerprint would be written to may already be closed.
    // The entries left behind are cleaned up by [close] on the paths that
    // happen while the app is alive.
    ref.onDispose(_closeEveryClient);
    return const {};
  }

  void add(AdHocSshSession session) {
    _open[session.id] = session;
    _publish();
  }

  /// Ends one and forgets it. Safe to call for an id that is already gone.
  ///
  /// [keepHostKey] is for the one caller that is not throwing the host away:
  /// `add_server` saves the session's `Spi` under the same id, so the key the
  /// user accepted has to stay where the saved server will look for it.
  void close(String id, {bool keepHostKey = false}) {
    final session = _open.remove(id);
    if (session == null) return;
    _publish();
    _close(session);
    if (keepHostKey) return;
    if (_held[id] case final hold?) {
      hold.closed = session;
      return;
    }
    _forgetHostKeys(session);
  }

  /// Sessions an `add_server` is saving: a host key closed meanwhile waits
  /// for the last save's outcome.
  final _held = <String, _HostKeyHold>{};

  /// Keeps [id]'s host key through a [close]; each hold ends with one
  /// [releaseHeld], after a [commitHeld] or not.
  void hold(String id) => (_held[id] ??= _HostKeyHold()).count++;

  /// A save went through: the key now belongs to the saved server.
  void commitHeld(String id) {
    _held[id]?.committed = true;
    close(id, keepHostKey: true);
  }

  /// Ends one hold. With the last one gone, a session closed meanwhile loses
  /// its key unless a save took it; one still open keeps it.
  void releaseHeld(String id) {
    final hold = _held[id];
    if (hold == null || --hold.count > 0) return;
    _held.remove(id);
    if (hold.closed case final closed? when !hold.committed) {
      _forgetHostKeys(closed);
    }
  }

  void _forgetHostKeys(AdHocSshSession session) {
    forgetHostKeyFingerprints(session.spi.id);
    final nodeId = session.nodeId;
    if (nodeId != null && nodeId != session.spi.id) {
      forgetHostKeyFingerprints(nodeId);
    }
  }

  void _publish() => state = Map.unmodifiable(_open);

  void _closeEveryClient() {
    final sessions = _open.values.toList(growable: false);
    _open.clear();
    sessions.forEach(_close);
  }

  void _close(AdHocSshSession session) {
    try {
      session.client.close();
    } catch (e) {
      // Already gone. Nothing above this can act on it either way, and the
      // session is out of the map regardless.
      Loggers.app.warning('Closing ad-hoc SSH session ${session.label}', e);
    }
  }
}

final class _HostKeyHold {
  int count = 0;
  AdHocSshSession? closed;
  bool committed = false;
}
