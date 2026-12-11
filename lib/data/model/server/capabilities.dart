import 'package:server_box/core/local/server.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/connect_credential.dart';
import 'package:server_box/data/model/server/monitor/monitor_access.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/store/node.dart';
import 'package:server_box/data/store/stores.dart';

/// What a way of reaching a server can do.
///
/// The questions are the ones the UI has to answer before it offers something:
/// each server function button asks exactly one of them (see
/// `ServerFuncBtn.availableWith`), and the server detail page asks two more.
/// Asking here instead of testing which transport is in use is what keeps
/// every feature that happens to need a shell from knowing that "SSH" is the
/// thing that provides one.
///
/// An interface with one implementation per transport, rather than a bag of
/// booleans somebody fills in: the answers differ per transport for reasons
/// that belong to that transport, and a third one should be a new class here
/// rather than another branch inside a factory. [of] is the only place a
/// credential picks between them.
abstract interface class ServerCapabilities {
  /// A command can be run and its output read: the process and service pages,
  /// containers, power control.
  bool get shell;

  /// An interactive terminal can be opened — the terminal page, and the
  /// snippet and iperf buttons, which both end in one.
  ///
  /// Separate from [shell] because they are different questions: one is "can a
  /// shell be had", the other "can anything be run". A transport may grow one
  /// without the other.
  bool get terminal;

  /// Bidirectional byte streams can be opened: SFTP moves file contents, port
  /// forwarding moves a TCP connection.
  ///
  /// Separate from [shell] because a transport can carry a command and its
  /// output without being able to carry a stream — which is exactly a monitor
  /// agent's HTTP API. Offering SFTP on one would open a page that can only
  /// ever fail.
  bool get byteStream;

  /// A TCP connection to an address this app names can be carried — what
  /// remote desktop needs, and what port forwarding will need.
  ///
  /// Its own question rather than [byteStream] read twice, because the two come
  /// apart in both directions. An SSH direct-tcpip channel carries one; a
  /// monitor agent carries none until it is told to relay one, which it answers
  /// with `RemoteAccess.stream`. And [byteStream] also means SFTP, which runs
  /// through an SSH channel this app cannot put anywhere else — so an agent
  /// that can relay a socket still cannot answer for a file transfer.
  bool get tcpRelay;

  /// A port on the server can be listened on and what connects to it carried
  /// here: a remote port forward.
  ///
  /// sshd does it with `tcpip-forward`; an agent does it when it answers
  /// `RemoteAccess.listen`. Its own question rather than [tcpRelay], which is
  /// the other direction: an agent too old for the listen endpoint relays
  /// connections out and still cannot take one in.
  bool get remoteListen;

  /// Files can be browsed and moved: the file tab, the file button, and either
  /// end of a transfer.
  ///
  /// Its own question rather than [byteStream] read twice, because the two
  /// come apart the moment a `monitor` agent grows a file API — a server with
  /// no reachable sshd would answer false to one and true to the other. Until
  /// then SFTP is the only way files move, so this *is* [byteStream].
  bool get files;

  /// The transport keeps its own trend history that can prefill the local
  /// buffer (see `StatusHistory.seed`). False means the buffer only ever holds
  /// what this app sampled while the page was open.
  bool get storedHistory;

  /// Whether a connected-but-not-yet-fetched state is observable. A long-lived
  /// connection makes "connected" a real state; a transport that only ever
  /// makes requests has nothing but "has it answered yet".
  bool get persistentSession;

  /// The implementation for how this server is reached.
  ///
  /// [granted] is what the server's agent said it allows, for a monitor
  /// server; ignored for an SSH one, which answers for itself.
  static ServerCapabilities of(
    ServerConnectCredential credential, {
    MonitorAccess? granted,
  }) {
    return switch (credential) {
      ServerConnectCredentialSsh() => const SshCapabilities(),
      ServerConnectCredentialMonitorHttp() => MonitorHttpCapabilities(
        granted ?? MonitorAccess.none,
      ),
      ServerConnectCredentialLocal() => LocalCapabilities(
        supported: LocalServer.isSupported,
      ),
    };
  }

  /// What port forwarding can do on [spi]: the union across all enabled
  /// transports, matching shell, terminal, files, and remote desktop.
  static ServerCapabilities forwardsOf(
    Spi spi, {
    MonitorAccess? granted,
  }) => ofSpi(spi, granted: granted);

  /// Whether [spi]'s forwards are served exclusively by its agent (no SSH
  /// enabled to fall back to).
  static bool forwardsViaAgent(
    Spi spi, {
    Map<String, Node>? nodesById,
  }) {
    if (spi.routes.isNotEmpty) {
      final hasNodeStore =
          nodesById == null && getIt.isRegistered<NodeStore>();
      if (nodesById != null || hasNodeStore) {
        var hasSsh = false;
        var hasMonitor = false;
        for (final route in spi.routes) {
          if (!route.enabled) continue;
          final node = nodesById != null
              ? nodesById[route.nodeId]
              : Stores.node.fetchOne(route.nodeId);
          if (node == null) continue;
          if (node.kind == NodeKind.ssh) hasSsh = true;
          if (node.kind == NodeKind.monitor) hasMonitor = true;
        }
        return !hasSsh && hasMonitor;
      }
    }
    return spi.sshOn == null && spi.monitorOn != null;
  }

  /// Whether [spi]'s files would be the agent's, should it serve them: it has
  /// no SSH, or the agent leads.
  static bool filesViaAgent(
    Spi spi, {
    Map<String, Node>? nodesById,
  }) {
    if (spi.routes.isNotEmpty) {
      final hasNodeStore =
          nodesById == null && getIt.isRegistered<NodeStore>();
      if (nodesById != null || hasNodeStore) {
        var hasSsh = false;
        NodeKind? leadingKind;
        for (final route in spi.routes) {
          if (!route.enabled) continue;
          final node = nodesById != null
              ? nodesById[route.nodeId]
              : Stores.node.fetchOne(route.nodeId);
          if (node == null) continue;
          leadingKind ??= node.kind;
          if (node.kind == NodeKind.ssh) hasSsh = true;
        }
        return !hasSsh || leadingKind == NodeKind.monitor;
      }
    }
    return spi.sshOn == null || spi.transport == ServerTransport.monitorHttp;
  }

  /// Capabilities for a single route destination [NodeKind] (#2107).
  static ServerCapabilities? ofNodeKind(
    NodeKind kind, {
    MonitorAccess? granted,
  }) => switch (kind) {
    NodeKind.ssh => const SshCapabilities(),
    NodeKind.monitor => MonitorHttpCapabilities(granted ?? MonitorAccess.none),
    NodeKind.local => LocalCapabilities(supported: LocalServer.isSupported),
    NodeKind.proxy ||
    NodeKind.tailscale ||
    NodeKind.tailcat ||
    NodeKind.command => null,
  };

  /// What a server can do across every way it is reachable.
  ///
  /// The union, not the preferred transport's answer. A server carrying both
  /// SSH and an agent really can do both sets of things — the agent has
  /// history the app never sampled, sshd has a byte stream the agent has no
  /// endpoint for — and asking "which transport leads" would hide half of
  /// that behind a preference that is about *ordering*, not about ability.
  ///
  /// Which transport a given feature ends up using is decided where it is
  /// used, by whichever can carry it. That is the whole reason these are
  /// questions about a server rather than about a connection.
  ///
  /// When [spi.routes] is populated and destination nodes are available (from
  /// [nodesById] or [Stores.node]), computes the union directly over the
  /// enabled routes' destination kinds (#2107).
  static ServerCapabilities ofSpi(
    Spi spi, {
    MonitorAccess? granted,
    Map<String, Node>? nodesById,
  }) {
    if (spi.routes.isNotEmpty) {
      final hasNodeStore =
          nodesById == null && getIt.isRegistered<NodeStore>();
      final seenKinds = <NodeKind>{};
      ServerCapabilities? acc;
      for (final route in spi.routes) {
        if (!route.enabled) continue;
        final node = nodesById != null
            ? nodesById[route.nodeId]
            : (hasNodeStore ? Stores.node.fetchOne(route.nodeId) : null);
        if (node == null || !seenKinds.add(node.kind)) continue;
        final caps = ofNodeKind(node.kind, granted: granted);
        if (caps == null) continue;
        acc = acc == null ? caps : UnionCapabilities(acc, caps);
      }
      if (acc != null) return acc;
    }

    final primary = of(
      ServerConnectCredential.fromSpi(spi),
      granted: granted,
    );
    final fallback = ServerConnectCredential.fallbackOf(spi);
    if (fallback == null) return primary;
    return UnionCapabilities(primary, of(fallback, granted: granted));
  }
}

/// Two transports' answers, taken together.
///
/// Deliberately not a class that knows about SSH or about agents: it is the
/// same "either of these can do it" no matter which two it is given, and a
/// third transport would compose the same way.
class UnionCapabilities implements ServerCapabilities {
  const UnionCapabilities(this.a, this.b);

  final ServerCapabilities a;
  final ServerCapabilities b;

  @override
  bool get shell => a.shell || b.shell;

  @override
  bool get terminal => a.terminal || b.terminal;

  @override
  bool get byteStream => a.byteStream || b.byteStream;

  @override
  bool get tcpRelay => a.tcpRelay || b.tcpRelay;

  @override
  bool get remoteListen => a.remoteListen || b.remoteListen;

  @override
  bool get files => a.files || b.files;

  @override
  bool get storedHistory => a.storedHistory || b.storedHistory;

  /// True when *either* keeps a connection, because the question this answers
  /// is "might a caller be made to wait for one" — and one long-lived
  /// connection is enough to make that so.
  @override
  bool get persistentSession => a.persistentSession || b.persistentSession;

  /// Order does not matter: a union of the same two answers the same either
  /// way round, and which one leads is a preference about ordering rather than
  /// about ability. Without this a server whose preference flipped would
  /// publish a change to every watcher of its capabilities and none of the
  /// answers would differ.
  @override
  bool operator ==(Object other) =>
      other is UnionCapabilities &&
      ((other.a == a && other.b == b) || (other.a == b && other.b == a));

  @override
  int get hashCode => Object.hash(UnionCapabilities, a.hashCode ^ b.hashCode);
}

/// An SSH connection, which can do all of it.
///
/// Not because SSH is special, but because every one of these questions was
/// originally asked about SSH: a shell, a PTY and a channel are three things
/// one connection already carries. What it does not have is history — the app
/// samples the machine itself, so a page opened now starts with an empty
/// buffer.
class SshCapabilities implements ServerCapabilities {
  const SshCapabilities();

  /// Every instance describes the same thing, so they are all the same
  /// instance as far as anything watching is concerned. Without this, an
  /// implementation that is `const` compares identical while one built from a
  /// grant never does — and a caller that selects on capabilities would see
  /// one transport never update and the other update constantly.
  @override
  bool operator ==(Object other) => other is SshCapabilities;

  @override
  int get hashCode => (SshCapabilities).hashCode;

  @override
  bool get shell => true;

  @override
  bool get terminal => true;

  @override
  bool get byteStream => true;

  /// A direct-tcpip channel is exactly this: a TCP connection to an address the
  /// app names, carrying something that is not a shell.
  @override
  bool get tcpRelay => true;

  /// `tcpip-forward`, which is what `ssh -R` asks for.
  @override
  bool get remoteListen => true;

  @override
  bool get files => true;

  @override
  bool get storedHistory => false;

  @override
  bool get persistentSession => true;
}

/// A `monitor` agent's HTTP API, which can do whatever the agent says it will.
///
/// A monitor server is reached through its agent and nowhere else, so what it
/// can do is the agent's answer alone. It used to be able to carry SSH
/// credentials tunneled to the machine's own sshd; that was a second way to
/// the same place, configured separately, and it meant "what can this server
/// do" had two sources.
class MonitorHttpCapabilities implements ServerCapabilities {
  const MonitorHttpCapabilities(this.granted);

  /// What the agent reported on `GET /api/v1/capabilities`. Defaults to
  /// refusing, which is also the answer before the first poll.
  final MonitorAccess granted;

  /// The agent's one account may do what the system account it runs as may;
  /// what it refuses is only a plaintext link — see [MonitorAccess].
  @override
  bool get shell => granted.ok;

  @override
  bool get terminal => granted.ok;

  /// Always false, and this is the one place the two stream questions come
  /// apart: a relay exists now (`tcpRelay`), but SFTP runs through an SSH
  /// channel this app cannot point at an agent's socket, so the file browser
  /// keeps asking for the agent's own file API instead.
  @override
  bool get byteStream => false;

  /// Whether the agent will dial an address this app names.
  ///
  /// Not [byteStream]: SFTP moves a file through an SSH channel this app has no
  /// way to point at an agent's socket, so an agent that relays TCP is still
  /// not somewhere a file transfer can go.
  @override
  bool get tcpRelay => granted.ok;

  /// Whether the agent will listen on a port of the server's and hand over
  /// what connects.
  @override
  bool get remoteListen => granted.ok;

  /// The agent's own file API.
  ///
  /// Not [byteStream]: the file API is an endpoint of the agent's and needs no
  /// stream this app can point anywhere. A server with no reachable sshd can
  /// browse files and still not carry SFTP — which is the case the endpoint
  /// exists for.
  @override
  bool get files => granted.ok;

  /// The agent has been sampling since before the app asked, which is the
  /// point of running one.
  @override
  bool get storedHistory => true;

  @override
  bool get persistentSession => false;

  /// Two agents granting the same things answer the same, so a poll that finds
  /// no change publishes no change. See [SshCapabilities.==].
  @override
  bool operator ==(Object other) =>
      other is MonitorHttpCapabilities && other.granted == granted;

  @override
  int get hashCode => Object.hash(MonitorHttpCapabilities, granted);
}

/// This device, which the app reaches without a connection.
///
/// A process, a pty and `dart:io` stand in for the shell, the terminal and the
/// file browser. What it cannot do is carry a stream to an address: SFTP and
/// port forwarding are SSH channels, and there is no SSH here — a forward from
/// this device to itself is a connection the user can already make.
class LocalCapabilities implements ServerCapabilities {
  const LocalCapabilities({required this.supported});

  /// Whether this build can start processes here at all — see
  /// `LocalServer.isSupported`. False is a local server synced to a phone,
  /// which then offers nothing rather than a row of buttons that fail.
  final bool supported;

  /// See [SshCapabilities.==].
  @override
  bool operator ==(Object other) =>
      other is LocalCapabilities && other.supported == supported;

  @override
  int get hashCode => Object.hash(LocalCapabilities, supported);

  @override
  bool get shell => supported;

  @override
  bool get terminal => supported;

  @override
  bool get byteStream => false;

  @override
  bool get tcpRelay => false;

  @override
  bool get remoteListen => false;

  @override
  bool get files => supported;

  /// The app samples this device the way it samples a server over SSH, so the
  /// buffer holds only what was watched.
  @override
  bool get storedHistory => false;

  /// Nothing to connect, so nothing to wait for before a command runs.
  @override
  bool get persistentSession => false;
}
