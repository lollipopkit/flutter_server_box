import 'dart:async';
import 'dart:io'
    show HandshakeException, HttpException, SocketException, TlsException;

import 'package:dartssh2/dartssh2.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/core/cloudflare/errors.dart';
import 'package:server_box/core/cloudflare/manager.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/monitor/http.dart';
import 'package:server_box/core/monitor/tunnel.dart';
import 'package:server_box/core/route/dial_cancel.dart';
import 'package:server_box/core/route/dial_trace.dart';
import 'package:server_box/core/route/failures.dart';
import 'package:server_box/core/route/hop_pool.dart';
import 'package:server_box/core/route/route_transport.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/ssh/agent.dart';
import 'package:server_box/core/ssh/algorithms.dart';
import 'package:server_box/core/ssh/auth.dart';
import 'package:server_box/core/ssh/client.dart' show GenSSHClientStatus;
import 'package:server_box/core/ssh/control_master.dart';
import 'package:server_box/core/ssh/dial_hooks.dart';
import 'package:server_box/core/ssh/direct_socket.dart';
import 'package:server_box/core/ssh/host_keys.dart';
import 'package:server_box/core/ssh/identities.dart';
import 'package:server_box/core/ssh/key_unlock.dart';
import 'package:server_box/core/ssh/noninteractive.dart';
import 'package:server_box/core/ssh/proxy_command_socket.dart';
import 'package:server_box/core/ssh/proxy_socket.dart';
import 'package:server_box/core/tailscale/errors.dart';
import 'package:server_box/core/tailscale/manager.dart';
import 'package:server_box/core/utils/late_value.dart';
import 'package:server_box/core/utils/transport_failover.dart'
    show isSshAuthCancelled;
import 'package:server_box/data/file/prompt_queue.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/host_cert_authority.dart';
import 'package:server_box/data/model/server/monitor/monitor_capabilities.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_proxy.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/store/private_key.dart';
import 'package:server_box/data/store/stores.dart';

/// Address and identity metadata of the next node a hop dialer must carry.
final class DialTarget {
  const DialTarget({
    required this.host,
    required this.port,
    this.nodeId,
    this.user,
    this.originalHost,
    this.hookServer,
  });

  final String host;
  final int port;
  final String? nodeId;
  final String? user;
  final String? originalHost;
  final Spi? hookServer;

  factory DialTarget.forNode(
    Node node, {
    required RouteDialContext context,
  }) {
    switch (node) {
      case SshNode():
        final cred = context.sshCredentialOf(node);
        final serverName = node.ownerServerId != null
            ? (context.serverNamesById[node.ownerServerId!] ??
                  (node.ownerServerId == context.spi.id
                      ? context.spi.name
                      : node.name ?? node.host))
            : (node.name ?? node.host);
        return DialTarget(
          host: node.host,
          port: node.port,
          nodeId: node.id,
          user: cred?.user,
          originalHost: node.tokenOriginalHost(serverName),
          hookServer: node.ownerServerId != null
              ? context.hookServersById[node.ownerServerId!]
              : null,
        );
      case MonitorNode():
        final useTls =
            node.url.isScheme('https') || node.url.isScheme('wss');
        final port = node.url.hasPort ? node.url.port : (useTls ? 443 : 80);
        return DialTarget(
          host: node.url.host,
          port: port,
          nodeId: node.id,
          originalHost: node.name ?? node.url.host,
        );
      case ProxyNode():
        return DialTarget(
          host: node.host,
          port: node.port,
          nodeId: node.id,
          originalHost: node.name ?? node.host,
        );
      case TailscaleNode() ||
          TailcatNode() ||
          CommandNode() ||
          CloudflareNode() ||
          LocalNode():
        throw RouteConfigurationException(
          'Node ${node.id} (${node.kind.name}) has no network host:port target',
          nodeId: node.id,
        );
    }
  }
}

/// Self-contained context for dialing a server's routes — works identically in
/// the main isolate (backed by `Stores`) and in worker isolates (backed by a
/// `RouteGraph` snapshot) (#2107).
final class RouteDialContext {
  RouteDialContext({
    required this.spi,
    required this.nodesById,
    required this.credentialsById,
    this.tailscaleAccountsById = const {},
    this.privateKeysByKeyId,
    this.storedPrivateKeysByKeyId,
    Map<String, String>? knownHostFingerprints,
    this.hostCertAuthorities = const [],
    this.serverNamesById = const {},
    this.hookServersById = const {},
    this.tailscaleStateRoot,
    this.timeout = const Duration(seconds: 5),
    this.onStatus,
    this.onKeyboardInteractive,
    this.onHostKeyAccepted,
    this.onHostKeyPrompt,
    this.unattended,
    this.allowBrowserAuth,
    this.browserSignInDeferred = false,
    this.cloudflareTokens = const {},
    PromptQueue? promptQueue,
    HopPool<SSHClient>? sshHopPool,
    HopPool<MonitorHttpClient>? monitorHopPool,
    this.dialers,
    this.returnHostKeyMismatchDirectly = true,
  }) : knownHostFingerprints =
           knownHostFingerprints ?? <String, String>{},
       promptQueue = promptQueue ?? PromptQueue.shared,
       sshHopPool = sshHopPool ?? sharedSshHopPool,
       monitorHopPool = monitorHopPool ?? sharedMonitorHopPool;

  static final sharedSshHopPool = HopPool<SSHClient>(timerZone: Zone.root);
  static final sharedMonitorHopPool = HopPool<MonitorHttpClient>(
    timerZone: Zone.root,
  );

  final Spi spi;
  final Map<String, Node> nodesById;
  final Map<String, route.Credential> credentialsById;
  final Map<String, TailscaleAccount> tailscaleAccountsById;
  /// Preloaded key material (both stored `id:` keys and `IdentityFile` paths)
  /// used in worker isolates where disk/store access is disabled.
  final Map<String, String>? privateKeysByKeyId;

  /// Snapshot-captured stored (`id:`) key material for frozen `RouteGraph`
  /// acquisitions on the main isolate. Unlike [privateKeysByKeyId], this only
  /// overrides stored `id:` keys and still allows `IdentityFile` hops to read
  /// key files asynchronously from disk.
  final Map<String, String>? storedPrivateKeysByKeyId;
  final Map<String, String> knownHostFingerprints;
  final List<HostCertAuthority> hostCertAuthorities;
  final Map<String, String> serverNamesById;
  final Map<String, Spi> hookServersById;
  final String? tailscaleStateRoot;
  final Duration timeout;
  final void Function(GenSSHClientStatus)? onStatus;
  final SSHKeyboardInteractiveHandler? onKeyboardInteractive;
  final HostKeyPersistCallback? onHostKeyAccepted;
  final Future<bool> Function(HostKeyPromptInfo info)? onHostKeyPrompt;
  final NonInteractiveSsh? unattended;

  /// Whether interactive browser authentication (e.g. Cloudflare Access login)
  /// is allowed during this dial. Defaults to `unattended == null`.
  final bool? allowBrowserAuth;

  /// Snapshotted device-local Cloudflare Access tokens (`normalizedHost -> appToken`)
  /// used in worker isolates where `CloudflareTokenStore` is unavailable.
  final Map<String, String> cloudflareTokens;

  /// A raced dial: a browser sign-in waits for the sequential pass, so a
  /// route that loses the race never opens one ([deferringBrowserSignIn]).
  final bool browserSignInDeferred;

  bool get allowsInteractiveBrowserAuth =>
      !browserSignInDeferred && (allowBrowserAuth ?? (unattended == null));

  /// This context for a race (see [browserSignInDeferred]).
  RouteDialContext deferringBrowserSignIn() =>
      _copy(browserSignInDeferred: true);

  /// Whether [failure] is a Cloudflare sign-in this raced dial left for
  /// later: no hop above it may exclude the node it names.
  bool awaitsSignIn(NodeDialFailure failure) =>
      browserSignInDeferred &&
      CloudflareAccessErr.loginRequiredIn(failure.error) != null;

  /// Normalizes a [NodeDialFailure] caught from a shared hop pool before
  /// propagating it out of `SshHopDialer` / `MonitorHopDialer`:
  /// - Never inherit `excludeNode: true` from another dial's Cloudflare
  ///   `loginRequired` when this dial deferred browser sign-in.
  /// - When a hostless shared [CloudflareNode] fails under a bastion [hopId],
  ///   attribute exclusion to [hopId] (whose target host is fixed) rather than
  ///   excluding the shared [CloudflareNode] for unrelated hostnames.
  NodeDialFailure normalizeHopFailure(
    NodeDialFailure e, {
    required String hopId,
  }) {
    if (awaitsSignIn(e)) {
      return e.excludeNode == false ? e : e.copyWith(excludeNode: false);
    }
    if (e.excludeNode == true) return e;
    final cfNode = nodesById[e.nodeId];
    final isHostlessCf =
        cfNode is CloudflareNode &&
        (cfNode.hostname?.trim().isEmpty ?? true);
    return e.copyWith(
      nodeId: isHostlessCf ? hopId : e.nodeId,
      excludeNode: true,
    );
  }

  /// Whether this dial may prompt yet not open a browser for a browser
  /// sign-in [CloudflareNode] on [hop]'s `via` chain.
  bool declinesBrowserSignInFor(Node hop) {
    if (unattended != null || allowsInteractiveBrowserAuth) return false;
    final visited = <String>{};
    Node? cur = hop;
    while (cur != null && visited.add(cur.id)) {
      if (cur is CloudflareNode && cur.credentialId == null) return true;
      cur = cur.via == null ? null : nodesById[cur.via!];
    }
    return false;
  }

  final PromptQueue promptQueue;
  final HopPool<SSHClient> sshHopPool;
  final HopPool<MonitorHttpClient> monitorHopPool;
  final NodeDialerRegistry? dialers;

  /// When true, a host key mismatch returns `SSHHostkeyVerdict.mismatch`
  /// directly so multi-route failover/race excludes the mismatched candidate
  /// without sending credentials. When false (single-route interactive prompt),
  /// prompts the user to confirm key replacement.
  final bool returnHostKeyMismatchDirectly;

  RouteDialContext _copy({
    Duration? timeout,
    bool? returnHostKeyMismatchDirectly,
    bool? browserSignInDeferred,
  }) => RouteDialContext(
    spi: spi,
    nodesById: nodesById,
    credentialsById: credentialsById,
    tailscaleAccountsById: tailscaleAccountsById,
    privateKeysByKeyId: privateKeysByKeyId,
    storedPrivateKeysByKeyId: storedPrivateKeysByKeyId,
    knownHostFingerprints: knownHostFingerprints,
    hostCertAuthorities: hostCertAuthorities,
    serverNamesById: serverNamesById,
    hookServersById: hookServersById,
    tailscaleStateRoot: tailscaleStateRoot,
    timeout: timeout ?? this.timeout,
    onStatus: onStatus,
    onKeyboardInteractive: onKeyboardInteractive,
    onHostKeyAccepted: onHostKeyAccepted,
    onHostKeyPrompt: onHostKeyPrompt,
    unattended: unattended,
    allowBrowserAuth: allowBrowserAuth,
    browserSignInDeferred: browserSignInDeferred ?? this.browserSignInDeferred,
    cloudflareTokens: cloudflareTokens,
    promptQueue: promptQueue,
    sshHopPool: sshHopPool,
    monitorHopPool: monitorHopPool,
    dialers: dialers,
    returnHostKeyMismatchDirectly:
        returnHostKeyMismatchDirectly ?? this.returnHostKeyMismatchDirectly,
  );

  /// Returns a copy of this context with [returnHostKeyMismatchDirectly] set
  /// to false so both destination SSH nodes and upstream SSH bastion hops
  /// prompt interactively to confirm a changed host key.
  RouteDialContext withMismatchPrompt() => returnHostKeyMismatchDirectly
      ? _copy(returnHostKeyMismatchDirectly: false)
      : this;

  /// Returns a copy of this context whose hops get [timeout].
  RouteDialContext withTimeout(Duration timeout) =>
      timeout == this.timeout ? this : _copy(timeout: timeout);

  /// The key material [ref] (`route.SshCredential.keyRefsAt`) names: from the
  /// preloaded map when there is one (worker isolates), else snapshot-captured
  /// stored keys (frozen main-isolate graphs), else the live key store.
  String? keyMaterial(String ref) {
    if (privateKeysByKeyId case final preloaded?) return preloaded[ref];
    if (!ref.startsWith('id:')) return null;
    if (storedPrivateKeysByKeyId case final captured?) return captured[ref];
    if (!getIt.isRegistered<PrivateKeyStore>()) return null;
    return Stores.key.fetchOne(ref.substring(3))?.key;
  }

  /// [keyMaterial] of a stored key, for pool keys.
  String? storedKeyMaterial(String keyId) => keyMaterial('id:$keyId');

  route.SshCredential? sshCredentialOf(SshNode node) {
    final c = credentialsById[node.credentialId];
    return c is route.SshCredential ? c : null;
  }

  route.MonitorCredential? monitorCredentialOf(MonitorNode node) {
    final c = credentialsById[node.credentialId];
    return c is route.MonitorCredential ? c : null;
  }

  route.CloudflareCredential? cloudflareCredentialOf(CloudflareNode node) {
    final cid = node.credentialId;
    if (cid == null) return null;
    final c = credentialsById[cid];
    return c is route.CloudflareCredential ? c : null;
  }

  route.ProxyCredential? proxyCredentialOf(ProxyNode node) {
    final cid = node.credentialId;
    if (cid == null) return null;
    final c = credentialsById[cid];
    return c is route.ProxyCredential ? c : null;
  }

  Spi spiForNode(Node node) {
    if (node.ownerServerId case final oid?) {
      if (oid == spi.id) return spi;
      if (hookServersById[oid] case final s?) return s;
      return Spi(id: oid, name: serverNamesById[oid] ?? node.name ?? oid);
    }
    return Spi(id: node.id, name: node.name ?? node.id);
  }

  /// Additional host principals accepted for SSH host certificates on [node]
  /// (i.e. the server's primary non-Tailcat SSH host when dialing a secondary
  /// route such as an alternate address).
  List<String> hostCertAlsoKnownAs(SshNode node) {
    final nodeSpi = spiForNode(node);
    final primaryNode = SpiRouteQuery.primarySshNodeOf(
      nodeSpi,
      nodesById: nodesById,
    );
    final String? primaryHost;
    if (primaryNode != null) {
      final primaryVia = primaryNode.via == null
          ? null
          : nodesById[primaryNode.via!];
      primaryHost = primaryVia is TailcatNode ? null : primaryNode.host.trim();
    } else {
      primaryHost = null;
    }
    if (primaryHost == null ||
        primaryHost.isEmpty ||
        primaryHost == node.host.trim()) {
      return const <String>[];
    }
    return [primaryHost];
  }

  bool hasRecordedHostKeyOrCertTrust(SshNode node) {
    for (final k in knownHostFingerprints.keys) {
      if (splitHostKeyStorageKey(k).$1 == node.id) return true;
    }
    final lastHop = node.via == null ? null : nodesById[node.via!];
    if (lastHop is! TailcatNode && hostCertAuthorities.isNotEmpty) {
      if (HostCertAuthority.trustFor(
            hostCertAuthorities,
            host: node.host,
            port: node.port,
            alsoKnownAs: hostCertAlsoKnownAs(node),
          ) !=
          null) {
        return true;
      }
    }
    return false;
  }

  /// Whether authenticating or verifying [node] as an SSH hop may require
  /// user interaction (no recorded host-key pin / cert CA, a key that needs a
  /// passphrase, or no noninteractive auth material) — such hops are never
  /// launched in parallel during a race (#2107 Dial layer).
  bool sshHopRequiresInteraction(SshNode node) {
    // An unpinned bastion hop could raise a first-contact host-key prompt
    // while a direct route is still verifying, so keep it out of parallel races.
    if (unattended == null && !hasRecordedHostKeyOrCertTrust(node)) {
      return true;
    }
    final cred = sshCredentialOf(node);
    if (cred == null) return true;
    var usableKey = false;
    final keyRefs = cred.keyRefsAt(node.id);
    if (privateKeysByKeyId == null &&
        cred.keyIds.isEmpty &&
        cred.identityFiles.isNotEmpty) {
      // Never block the main isolate reading IdentityFile off disk during
      // race classification. If every file key is already unlocked in memory
      // it is usable without prompting; otherwise in interactive mode defer
      // the hop to sequential fallback where async resolution runs.
      var anyUnopened = false;
      for (final ref in keyRefs) {
        if (PrivateKeyUnlock.isOpen(ref)) {
          usableKey = true;
        } else {
          anyUnopened = true;
        }
      }
      if (anyUnopened) {
        if (unattended == null) return true;
        usableKey = true;
      }
    } else {
      for (final ref in keyRefs) {
        final raw = keyMaterial(ref);
        if (raw == null) continue;
        if (PrivateKeyUnlock.isLocked(raw) &&
            !PrivateKeyUnlock.isOpen(ref, pem: raw)) {
          // The hop unlocks its keys before authenticating, whatever else it
          // holds: a prompt mid-race.
          if (unattended == null) return true;
        } else {
          usableKey = true;
        }
      }
    }
    if (usableKey) return false;
    if (cred.pwd?.isNotEmpty == true) return false;
    return cred.identityAgent?.isNotEmpty != true;
  }

  /// Resolves `IdentityFile` material for every [SshNode] along [root]'s
  /// `via` chain asynchronously (or from [privateKeysByKeyId] when preloaded)
  /// so hop pool keys reflect on-disk key rotations without blocking the main
  /// isolate.
  Future<Map<String, String>> resolveChainIdentityFiles(
    Node root, {
    required DialCancel cancel,
  }) async {
    final resolved = <String, String>{};
    final visited = <String>{};
    Node? cur = root;
    while (cur != null && visited.add(cur.id)) {
      cancel.throwIfCancelled();
      if (cur is SshNode) {
        final cred = sshCredentialOf(cur);
        if (cred != null &&
            cred.keyIds.isEmpty &&
            cred.identityFiles.isNotEmpty) {
          if (privateKeysByKeyId case final preloaded?) {
            for (final path in cred.identityFiles) {
              final ref = route.SshCredential.identityFileRef(path, cur.id);
              final pem = preloaded[ref];
              if (pem != null) resolved[ref] = pem;
            }
          } else {
            try {
              final read = await _raceCancel(
                resolvePrivateKeysAsync(
                  cur,
                  cred,
                  via: cur.via == null ? null : nodesById[cur.via!],
                  originalHost: cur.tokenOriginalHost(spiForNode(cur).name),
                ),
                cancel,
                onLateComplete: (_) {},
              );
              resolved.addAll(read);
            } on DialCancelledException {
              rethrow;
            } catch (_) {
              // Unreadable/missing files stay absent from the digest; the
              // actual auth path surfaces the localized error.
            }
          }
        }
      }
      cur = cur.via == null ? null : nodesById[cur.via!];
    }
    return resolved;
  }
}

/// Opens a [RouteTransport] carrying [next] through [node] (optionally riding
/// on top of an already-opened [via] transport) (#2107).
abstract interface class NodeDialer {
  Future<RouteTransport> open(
    Node node, {
    required DialTarget next,
    required RouteDialContext context,
    RouteTransport? via,
    required DialCancel cancel,
  });
}

/// Registry mapping each hop [NodeKind] (plus direct TCP) to its [NodeDialer].
///
/// Inject a custom instance in tests to exercise race, pooling, cancellation,
/// and failure pruning without opening real sockets.
class NodeDialerRegistry {
  NodeDialerRegistry({
    NodeDialer? directTcp,
    NodeDialer? sshHop,
    NodeDialer? monitorHop,
    NodeDialer? proxy,
    NodeDialer? tailscale,
    NodeDialer? tailcat,
    NodeDialer? command,
    NodeDialer? cloudflare,
    bool Function(TailscaleAccount account)? isTailscaleRunning,
    bool Function(String host)? hasCloudflareToken,
  }) : directTcp = directTcp ?? const DirectTcpDialer(),
       sshHop = sshHop ?? const SshHopDialer(),
       monitorHop = monitorHop ?? const MonitorHopDialer(),
       proxy = proxy ?? const ProxyNodeDialer(),
       tailscale = tailscale ?? const TailscaleNodeDialer(),
       tailcat = tailcat ?? const TailcatNodeDialer(),
       command = command ?? const CommandNodeDialer(),
       cloudflare = cloudflare ?? const CloudflareNodeDialer(),
       isTailscaleRunning =
           isTailscaleRunning ?? _defaultIsTailscaleRunning,
       hasCloudflareToken =
           hasCloudflareToken ?? _defaultHasCloudflareToken;

  static final shared = NodeDialerRegistry();

  final NodeDialer directTcp;
  final NodeDialer sshHop;
  final NodeDialer monitorHop;
  final NodeDialer proxy;
  final NodeDialer tailscale;
  final NodeDialer tailcat;
  final NodeDialer command;
  final NodeDialer cloudflare;
  final bool Function(TailscaleAccount account) isTailscaleRunning;
  final bool Function(String host) hasCloudflareToken;

  static bool _defaultIsTailscaleRunning(TailscaleAccount account) {
    try {
      return TailscaleManager.shared.stateOf(account.id).isRunning;
    } catch (_) {
      return false;
    }
  }

  static bool _defaultHasCloudflareToken(String host) {
    try {
      return CloudflareAccessManager.shared.hasValidTokenForHost(host);
    } catch (_) {
      return false;
    }
  }

  NodeDialer dialerForHop(Node hop) => switch (hop) {
    SshNode() => sshHop,
    MonitorNode() => monitorHop,
    ProxyNode() => proxy,
    TailscaleNode() => tailscale,
    TailcatNode() => tailcat,
    CommandNode() => command,
    CloudflareNode() => cloudflare,
    LocalNode() => throw RouteConfigurationException(
      'LocalNode ${hop.id} cannot be used as a hop',
      nodeId: hop.id,
    ),
  };
}

/// Direct TCP base dialer (when a node has `via == null`).
final class DirectTcpDialer implements NodeDialer {
  const DirectTcpDialer();

  @override
  Future<RouteTransport> open(
    Node node, {
    required DialTarget next,
    required RouteDialContext context,
    RouteTransport? via,
    required DialCancel cancel,
  }) async {
    cancel.throwIfCancelled();
    final host = SshProxy.stripBrackets(next.host);
    if (host.isEmpty || next.port < 1 || next.port > 65535) {
      throw RouteConfigurationException(
        'Invalid direct target ${next.host}:${next.port}',
        nodeId: node.id,
      );
    }

    if (SshDialHooks.current case final hooks? when node is SshNode) {
      final server = next.hookServer ?? context.spiForNode(node);
      final sock = await hooks.open(
        SshDialAttempt(
          via: SshDialVia.direct,
          server: server,
          host: host,
          port: next.port,
        ),
      );
      if (cancel.isCancelled) {
        sock.destroy();
        throw const DialCancelledException();
      }
      return SshSocketRouteTransport(sock);
    }

    final future = DirectSshSocket.connect(
      host,
      next.port,
      timeout: context.timeout,
    );
    final result = await _raceCancel(
      future,
      cancel,
      onLateComplete: (sock) => sock.destroy(),
    );
    return SshSocketRouteTransport(result, remoteIp: result.remoteIp);
  }
}

/// Opens a `ProxyNode` (SOCKS5 / HTTP CONNECT) hop directly over TCP or over an
/// upstream [via] transport.
final class ProxyNodeDialer implements NodeDialer {
  const ProxyNodeDialer();

  @override
  Future<RouteTransport> open(
    Node node, {
    required DialTarget next,
    required RouteDialContext context,
    RouteTransport? via,
    required DialCancel cancel,
  }) async {
    if (node is! ProxyNode) {
      throw RouteConfigurationException(
        'Expected ProxyNode, got ${node.kind.name}',
        nodeId: node.id,
      );
    }
    cancel.throwIfCancelled();
    final cred = context.proxyCredentialOf(node);

    if (via == null) {
      if (SshDialHooks.current case final hooks?) {
        final server = next.hookServer ?? context.spi;
        final sock = await hooks.open(
          SshDialAttempt(
            via: SshDialVia.proxy,
            server: server,
            host: next.host,
            port: next.port,
            through: node.id,
          ),
        );
        if (cancel.isCancelled) {
          sock.destroy();
          throw const DialCancelledException();
        }
        return SshSocketRouteTransport(sock);
      }
    }

    final underlying =
        via ??
        await (context.dialers ?? NodeDialerRegistry.shared).directTcp.open(
          node,
          next: DialTarget(host: node.host, port: node.port),
          context: context,
          cancel: cancel,
        );
    try {
      return await ProxySocket.connectOverTransport(
        underlying,
        type: node.type,
        user: cred?.user,
        pwd: cred?.pwd,
        host: next.host,
        port: next.port,
        timeout: context.timeout,
        cancel: cancel,
      );
    } catch (e, s) {
      underlying.destroy();
      final cls = classifyDialFailure(e, fromProxy: true);
      throw NodeDialFailure(
        nodeId: node.id,
        failureClass: cls,
        error: e,
        stackTrace: s,
        credentialId: node.credentialId,
      );
    }
  }
}

/// Opens a `TailscaleNode` hop on this device via userspace tsnet (#2053).
final class TailscaleNodeDialer implements NodeDialer {
  const TailscaleNodeDialer();

  @override
  Future<RouteTransport> open(
    Node node, {
    required DialTarget next,
    required RouteDialContext context,
    RouteTransport? via,
    required DialCancel cancel,
  }) async {
    if (node is! TailscaleNode) {
      throw RouteConfigurationException(
        'Expected TailscaleNode, got ${node.kind.name}',
        nodeId: node.id,
      );
    }
    cancel.throwIfCancelled();
    final account = context.tailscaleAccountsById[node.accountId];
    if (account == null) {
      throw RouteConfigurationException(
        'Tailscale account not found: ${node.accountId}',
        nodeId: node.id,
      );
    }

    final host = SshProxy.stripBrackets(next.host);
    if (SshDialHooks.current case final hooks?) {
      final server = next.hookServer ?? context.spi;
      try {
        final sock = await hooks.open(
          SshDialAttempt(
            via: SshDialVia.tailscale,
            server: server,
            host: host,
            port: next.port,
            through: account.id,
          ),
        );
        if (cancel.isCancelled) {
          sock.destroy();
          throw const DialCancelledException();
        }
        return SshSocketRouteTransport(sock);
      } on TailscaleErr catch (e, s) {
        final isLocalHopError =
            e.isAuthDenial || e.type == TailscaleErrType.unavailable;
        throw NodeDialFailure(
          nodeId: isLocalHopError ? node.id : (next.nodeId ?? node.id),
          failureClass: classifyDialFailure(e),
          error: SSHErr(
            type: e.isAuthDenial ? SSHErrType.auth : SSHErrType.connect,
            message: e.message,
            cause: e,
            retryable: e.isRetryable,
          ),
          stackTrace: s,
          excludeNode: e.isAuthDenial,
        );
      }
    }

    final dialTimeout = context.timeout < const Duration(seconds: 15)
        ? const Duration(seconds: 15)
        : context.timeout;
    try {
      final sockFuture = TailscaleManager.shared.connectSsh(
        account,
        host,
        next.port,
        timeout: dialTimeout,
        stateRoot: context.tailscaleStateRoot,
      );
      final sock = await _raceCancel(
        sockFuture,
        cancel,
        onLateComplete: (s) => s.destroy(),
      );
      return SshSocketRouteTransport(sock);
    } on TailscaleErr catch (e, s) {
      final isLocalHopError =
          e.isAuthDenial || e.type == TailscaleErrType.unavailable;
      throw NodeDialFailure(
        nodeId: isLocalHopError ? node.id : (next.nodeId ?? node.id),
        failureClass: classifyDialFailure(e),
        error: SSHErr(
          type: e.isAuthDenial ? SSHErrType.auth : SSHErrType.connect,
          message: e.message,
          cause: e,
          retryable: e.isRetryable,
        ),
        stackTrace: s,
        excludeNode: e.isAuthDenial,
      );
    }
  }
}

/// Opens a `TailcatNode` hop on this device via libtailcat (#2052).
final class TailcatNodeDialer implements NodeDialer {
  const TailcatNodeDialer();

  @override
  Future<RouteTransport> open(
    Node node, {
    required DialTarget next,
    required RouteDialContext context,
    RouteTransport? via,
    required DialCancel cancel,
  }) async {
    if (node is! TailcatNode) {
      throw RouteConfigurationException(
        'Expected TailcatNode, got ${node.kind.name}',
        nodeId: node.id,
      );
    }
    cancel.throwIfCancelled();

    if (SshDialHooks.current case final hooks?) {
      final server = next.hookServer ?? context.spi;
      try {
        final sock = await hooks.open(
          SshDialAttempt(
            via: SshDialVia.tailcat,
            server: server,
            host: node.address,
            port: next.port,
            through: node.derpMapUrl,
          ),
        );
        if (cancel.isCancelled) {
          sock.destroy();
          throw const DialCancelledException();
        }
        return SshSocketRouteTransport(sock);
      } on TailscaleErr catch (e, s) {
        throw NodeDialFailure(
          nodeId: node.id,
          failureClass: classifyDialFailure(e),
          error: SSHErr(
            type: e.isAuthDenial ? SSHErrType.auth : SSHErrType.connect,
            message: e.message,
            cause: e,
            retryable: e.isRetryable || e.type == TailscaleErrType.unavailable,
          ),
          stackTrace: s,
        );
      }
    }

    final dialTimeout = context.timeout < const Duration(seconds: 15)
        ? const Duration(seconds: 15)
        : context.timeout;
    try {
      final sockFuture = TailscaleManager.shared.connectTailcatSsh(
        node.address,
        next.port,
        derpMapUrl: node.derpMapUrl,
        timeout: dialTimeout,
      );
      final sock = await _raceCancel(
        sockFuture,
        cancel,
        onLateComplete: (s) => s.destroy(),
      );
      return SshSocketRouteTransport(sock);
    } on TailscaleErr catch (e, s) {
      throw NodeDialFailure(
        nodeId: node.id,
        failureClass: classifyDialFailure(e),
        error: SSHErr(
          type: e.isAuthDenial ? SSHErrType.auth : SSHErrType.connect,
          message: e.message,
          cause: e,
          retryable: e.isRetryable || e.type == TailscaleErrType.unavailable,
        ),
        stackTrace: s,
      );
    }
  }
}

/// Opens a `CommandNode` (ProxyCommand) hop on this device (#2107 Other).
final class CommandNodeDialer implements NodeDialer {
  const CommandNodeDialer();

  /// Expands ProxyCommand tokens per #2107 Other:
  /// `%h`, `%p`, `%r`, `%n`, `%j` (always empty), `%%`.
  static String expandCommand(
    CommandNode node, {
    required DialTarget next,
    required RouteDialContext context,
  }) => ProxyCommandSocket.resolveCommand(
    command: node.command,
    host: next.host,
    port: next.port,
    user: next.user ?? 'root',
    originalHost: next.originalHost ?? context.spi.name,
    jump: '',
  );

  @override
  Future<RouteTransport> open(
    Node node, {
    required DialTarget next,
    required RouteDialContext context,
    RouteTransport? via,
    required DialCancel cancel,
  }) async {
    if (node is! CommandNode) {
      throw RouteConfigurationException(
        'Expected CommandNode, got ${node.kind.name}',
        nodeId: node.id,
      );
    }
    cancel.throwIfCancelled();

    if (SshDialHooks.current case final hooks?) {
      final server = next.hookServer ?? context.spi;
      final sock = await hooks.open(
        SshDialAttempt(
          via: SshDialVia.command,
          server: server,
          host: next.host,
          port: next.port,
          through: node.command,
        ),
      );
      if (cancel.isCancelled) {
        sock.destroy();
        throw const DialCancelledException();
      }
      return SshSocketRouteTransport(sock);
    }

    final sockFuture = ProxyCommandSocket.connect(
      command: node.command,
      host: next.host,
      port: next.port,
      user: next.user ?? 'root',
      originalHost: next.originalHost ?? context.spi.name,
      jump: '',
      timeout: context.timeout,
    );
    final sock = await _raceCancel(
      sockFuture,
      cancel,
      onLateComplete: (s) => s.destroy(),
    );
    return SshSocketRouteTransport(sock);
  }
}

/// Opens a `CloudflareNode` hop on this device via native `sbm_cloudflare` (#2130).
///
/// Interactive dials (`context.unattended == null`) prompt via browser sign-in
/// when Access requires authentication and cache the resulting token locally on
/// this device; unattended/background dials never open a browser.
final class CloudflareNodeDialer implements NodeDialer {
  const CloudflareNodeDialer();

  @override
  Future<RouteTransport> open(
    Node node, {
    required DialTarget next,
    required RouteDialContext context,
    RouteTransport? via,
    required DialCancel cancel,
  }) async {
    if (node is! CloudflareNode) {
      throw RouteConfigurationException(
        'Expected CloudflareNode, got ${node.kind.name}',
        nodeId: node.id,
      );
    }
    cancel.throwIfCancelled();
    final targetHost = node.effectiveHostname(next.host);
    if (targetHost.isEmpty) {
      throw RouteConfigurationException(
        'Empty Cloudflare Tunnel hostname',
        nodeId: node.id,
      );
    }
    final cred = context.cloudflareCredentialOf(node);
    if (node.credentialId != null &&
        (cred == null ||
            cred.clientId.trim().isEmpty ||
            cred.clientSecret.trim().isEmpty)) {
      throw RouteConfigurationException(
        'Missing or empty Cloudflare credential ${node.credentialId} for hop ${node.id}',
        nodeId: node.id,
      );
    }

    try {
      if (SshDialHooks.current case final hooks?) {
        final server = next.hookServer ?? context.spi;
        final sock = await hooks.open(
          SshDialAttempt(
            via: SshDialVia.cloudflare,
            server: server,
            host: targetHost,
            port: next.port,
            through: cred?.clientId,
          ),
        );
        if (cancel.isCancelled) {
          sock.destroy();
          throw const DialCancelledException();
        }
        return SshSocketRouteTransport(sock);
      }

      final dialTimeout = context.timeout < const Duration(seconds: 15)
          ? const Duration(seconds: 15)
          : context.timeout;
      return await CloudflareAccessManager.shared.connect(
        host: targetHost,
        serviceTokenId: cred?.clientId,
        serviceTokenSecret: cred?.clientSecret,
        timeout: dialTimeout,
        cancel: cancel,
        interactive: context.allowsInteractiveBrowserAuth,
        snapshotTokens: context.cloudflareTokens,
        promptQueue: context.promptQueue,
      );
    } on CloudflareAccessErr catch (e, s) {
      if (node.credentialId == null &&
          e.type == CloudflareAccessErrType.loginRequired &&
          !context.allowsInteractiveBrowserAuth) {
        context.unattended?.decline();
      }
      throw _wrapFailure(
        node,
        e,
        s,
        signInDeferred: context.browserSignInDeferred,
      );
    }
  }

  static NodeDialFailure _wrapFailure(
    CloudflareNode node,
    CloudflareAccessErr e,
    StackTrace s, {
    bool signInDeferred = false,
  }) {
    // Keep service-token redirect classification identical across both
    // production `CloudflareAccessManager` and `SshDialHooks` test paths.
    final effectiveErr =
        node.credentialId != null &&
            e.type == CloudflareAccessErrType.loginRequired
        ? CloudflareAccessErr(
            type: CloudflareAccessErrType.denied,
            detail: e.detail.isNotEmpty
                ? e.detail
                : 'Access redirected service-token request to login',
            host: e.host,
            cause: e,
          )
        : e;
    final hasFixedHostname = node.hostname?.trim().isNotEmpty ?? false;
    return NodeDialFailure(
      nodeId: node.id,
      failureClass: classifyDialFailure(effectiveErr),
      error: SSHErr(
        type: effectiveErr.isAuthDenial ? SSHErrType.auth : SSHErrType.connect,
        message: effectiveErr.messageWithDetail,
        cause: effectiveErr,
        retryable: effectiveErr.isRetryable,
      ),
      stackTrace: s,
      // Only exclude the CloudflareNode itself when it fixes the Access
      // hostname; hostless shared nodes dial a different hostname per route,
      // and bastion hops above them re-attribute exclusion to the hop itself.
      excludeNode:
          hasFixedHostname &&
          (effectiveErr.isAuthDenial ||
              (effectiveErr.type == CloudflareAccessErrType.loginRequired &&
                  !signInDeferred)),
    );
  }
}

/// Opens a `direct-tcpip` channel through an `SshNode` hop (using an external
/// ControlMaster when `node.via == null && node.controlPath != null`, or a
/// pooled authenticated `SSHClient` lease from [RouteDialContext.sshHopPool]).
final class SshHopDialer implements NodeDialer {
  const SshHopDialer();

  @override
  Future<RouteTransport> open(
    Node node, {
    required DialTarget next,
    required RouteDialContext context,
    RouteTransport? via,
    required DialCancel cancel,
  }) async {
    if (node is! SshNode) {
      throw RouteConfigurationException(
        'Expected SshNode, got ${node.kind.name}',
        nodeId: node.id,
      );
    }
    cancel.throwIfCancelled();
    final cred = context.sshCredentialOf(node);
    if (cred == null) {
      throw RouteConfigurationException(
        'Missing SSH credential ${node.credentialId} for hop ${node.id}',
        nodeId: node.id,
      );
    }

    final baseDigest = routeConfigDigest(
      routeChainPayload(
        node,
        nodesById: context.nodesById,
        credentialsById: context.credentialsById,
        tailscaleAccountsById: context.tailscaleAccountsById,
        privateKeyOf: context.storedKeyMaterial,
      ),
    );
    final revision = context.sshHopPool.captureRevision(node.id, baseDigest);
    final identityFiles = await context.resolveChainIdentityFiles(
      node,
      cancel: cancel,
    );
    final key = HopPoolKey.forNode(
      node,
      nodesById: context.nodesById,
      credentialsById: context.credentialsById,
      tailscaleAccountsById: context.tailscaleAccountsById,
      privateKeyOf: context.storedKeyMaterial,
      identityFileOf: (sshNode, path) =>
          identityFiles[route.SshCredential.identityFileRef(path, sshNode.id)],
      unattended: context.unattended != null,
      noBrowser: context.declinesBrowserSignInFor(node),
    );

    bool clientAlive(SSHClient c) => !c.isClosed;

    // ControlMaster is permitted only on an SshNode with no `via` hop (#2107).
    // Skip probing ControlMaster when we already hold a live pooled SSH
    // connection to this hop.
    if (node.via == null &&
        node.controlPath != null &&
        controlMasterSupported &&
        !context.sshHopPool.hasLive(key, isAlive: clientAlive)) {
      try {
        final masterSock = await _raceCancel(
          openThroughMasterNode(
            node,
            user: cred.user,
            originalHost: node.tokenOriginalHost(context.spiForNode(node).name),
            host: next.host,
            port: next.port,
            timeout: context.timeout,
            hookServer: context.spiForNode(node),
          ),
          cancel,
          onLateComplete: (s) => s?.destroy(),
        );
        if (masterSock != null) {
          // ControlMaster bypassed the upstream `via` (which was null anyway).
          return SshSocketRouteTransport(masterSock);
        }
      } catch (e, s) {
        if (e is NodeDialFailure) rethrow;
        // Master is alive but could not forward to `next`: attribute to `next`
        // so other targets through this master can still be tried.
        throw NodeDialFailure(
          nodeId: next.nodeId ?? node.id,
          failureClass: classifyDialFailure(e),
          error: e,
          stackTrace: s,
        );
      }
    }

    final HopLease<SSHClient> lease;
    var dialTookVia = false;
    try {
      lease = await context.sshHopPool.acquire(
        key,
        dial: (flightCancel) {
          dialTookVia = true;
          return dialAuthenticatedSshNode(
            node,
            context: context,
            via: via,
            cancel: flightCancel,
            preResolvedIdentityFiles: identityFiles,
          );
        },
        isAlive: clientAlive,
        close: (c) => c.close(),
        cancel: cancel,
        revision: revision,
      );
    } catch (e, s) {
      if (!dialTookVia) via?.destroy();
      if (e is NodeDialFailure) {
        throw context.normalizeHopFailure(e, hopId: node.id);
      }
      throw NodeDialFailure(
        nodeId: node.id,
        failureClass: classifyDialFailure(e),
        error: e,
        stackTrace: s,
        credentialId: node.credentialId,
        excludeNode: true,
      );
    }

    // If a cached hop was reused, any freshly opened `via` passed in is unused.
    if (!dialTookVia) via?.destroy();
    try {
      final forwardFuture = lease.value
          .forwardLocal(next.host, next.port)
          .timeoutDisposing(
            context.timeout,
            dispose: (stale) => stale.destroy(),
            onTimeout: () => throw TimeoutException(
              'Opening a channel through ${node.id}',
              context.timeout,
            ),
          );
      final channel = await _raceCancel(
        forwardFuture,
        cancel,
        onLateComplete: (ch) => ch.destroy(),
      );
      return SshSocketRouteTransport(
        channel,
        onDestroy: lease.release,
      );
    } catch (e, s) {
      lease.release();
      if (e is NodeDialFailure) rethrow;
      // The jump hop itself is alive; forwarding to `next` failed. Attribute to
      // `next.nodeId` without excluding the jump hop.
      throw NodeDialFailure(
        nodeId: next.nodeId ?? node.id,
        failureClass: classifyDialFailure(e),
        error: e,
        stackTrace: s,
      );
    }
  }
}

/// Opens a `/api/v1/stream/ws` TCP relay channel through a `MonitorNode` hop
/// using a pooled `MonitorHttpClient` lease and negotiating `stream_half_close`
/// when advertised by `/capabilities` (#2117 / #2107).
final class MonitorHopDialer implements NodeDialer {
  const MonitorHopDialer();

  @override
  Future<RouteTransport> open(
    Node node, {
    required DialTarget next,
    required RouteDialContext context,
    RouteTransport? via,
    required DialCancel cancel,
  }) async {
    if (node is! MonitorNode) {
      throw RouteConfigurationException(
        'Expected MonitorNode, got ${node.kind.name}',
        nodeId: node.id,
      );
    }
    cancel.throwIfCancelled();

    final baseDigest = routeConfigDigest(
      routeChainPayload(
        node,
        nodesById: context.nodesById,
        credentialsById: context.credentialsById,
        tailscaleAccountsById: context.tailscaleAccountsById,
        privateKeyOf: context.storedKeyMaterial,
      ),
    );
    final revision = context.monitorHopPool.captureRevision(
      node.id,
      baseDigest,
    );
    final identityFiles = await context.resolveChainIdentityFiles(
      node,
      cancel: cancel,
    );
    final key = HopPoolKey.forNode(
      node,
      nodesById: context.nodesById,
      credentialsById: context.credentialsById,
      tailscaleAccountsById: context.tailscaleAccountsById,
      privateKeyOf: context.storedKeyMaterial,
      identityFileOf: (sshNode, path) =>
          identityFiles[route.SshCredential.identityFileRef(path, sshNode.id)],
      unattended: context.unattended != null,
      noBrowser: context.declinesBrowserSignInFor(node),
    );

    final HopLease<MonitorHttpClient> lease;
    try {
      lease = await context.monitorHopPool.acquire(
        key,
        dial: (flightCancel) => dialAuthenticatedMonitorNode(
          node,
          context: context,
          cancel: flightCancel,
        ),
        isAlive: (c) => c.isAlive,
        close: (c) => c.dispose(),
        cancel: cancel,
        revision: revision,
      );
    } catch (e, s) {
      via?.destroy();
      if (e is NodeDialFailure) {
        throw context.normalizeHopFailure(e, hopId: node.id);
      }
      throw NodeDialFailure(
        nodeId: node.id,
        failureClass: classifyDialFailure(e),
        error: e,
        stackTrace: s,
        credentialId: node.credentialId,
        excludeNode: true,
      );
    }

    // MonitorHttpClient opens its own transports per connection via its
    // `transportOpener`; destroy any unused `via` if one was passed.
    via?.destroy();

    try {
      // Asked once per pooled client, not once per connection through it.
      var supportsHalfClose = lease.value.knownStreamHalfClose ?? false;
      if (lease.value.knownStreamHalfClose == null) {
        try {
          final caps = await _raceCancel(
            lease.value.capabilities(),
            cancel,
            onLateComplete: (_) {},
          );
          supportsHalfClose =
              caps.features.contains(MonitorFeature.streamHalfClose);
        } on DialCancelledException {
          rethrow;
        } catch (_) {
          // Older agent or capability read error: fall back to non-half-close.
        }
      }
      cancel.throwIfCancelled();
      final channel = await _raceCancel(
        MonitorTunnelChannel.dial(
          client: lease.value,
          remoteHost: next.host,
          remotePort: next.port,
          halfClose: supportsHalfClose,
          timeout: context.timeout,
        ),
        cancel,
        onLateComplete: (ch) => unawaited(ch.close()),
      );
      return MonitorTunnelRouteTransport(
        channel,
        onDestroy: lease.release,
      );
    } catch (e, s) {
      lease.release();
      if (e is NodeDialFailure) rethrow;
      throw NodeDialFailure(
        nodeId: next.nodeId ?? node.id,
        failureClass: classifyDialFailure(e),
        error: e,
        stackTrace: s,
      );
    }
  }
}

/// Opens an authenticated [SSHClient] to [node] (recursively traversing any
/// `node.via` chain when [via] is not already supplied).
Future<SSHClient> dialAuthenticatedSshNode(
  SshNode node, {
  required RouteDialContext context,
  RouteTransport? via,
  required DialCancel cancel,
  Map<String, String>? preResolvedIdentityFiles,
}) async {
  final transport =
      via ??
      await openTransportChainForNode(
        node,
        context: context,
        cancel: cancel,
      );
  final VerifiedSshHandle verified;
  try {
    verified = await verifySshOverTransport(
      node,
      transport: transport,
      context: context,
      siblingNodeIds: const {},
      cancel: cancel,
      preResolvedIdentityFiles: preResolvedIdentityFiles,
    );
  } on DialCancelledException {
    rethrow;
  } catch (e, s) {
    if (cancel.isCancelled ||
        (e is NodeDialFailure && e.error is DialCancelledException)) {
      throw const DialCancelledException();
    }
    if (e is NodeDialFailure) {
      throw e.stage != null ? e : e.copyWith(stage: DialStage.verify);
    }
    throw NodeDialFailure(
      nodeId: node.id,
      failureClass: classifyDialFailure(e),
      error: e,
      stackTrace: s,
      credentialId: node.credentialId,
      excludeNode: true,
      stage: DialStage.verify,
    );
  }
  try {
    if (!verified.alreadyAuthenticated) {
      verified.client.authenticate();
    }
    await _raceCancel(
      verified.client.authenticated,
      cancel,
      onLateComplete: (_) => verified.client.close(),
    );
    context.unattended?.settle();
    return verified.client;
  } on DialCancelledException {
    verified.client.close();
    rethrow;
  } catch (e, s) {
    verified.client.close();
    if (verified.deferredIdentity && e is SSHAuthError) {
      throw NodeDialFailure(
        nodeId: node.id,
        failureClass: DialFailureClass.userDecision,
        error: SshInteractionRequired(),
        stackTrace: s,
        credentialId: node.credentialId,
        excludeNode: true,
        stage: DialStage.auth,
      );
    }
    if (e is NodeDialFailure) {
      throw e.stage != null ? e : e.copyWith(stage: DialStage.auth);
    }
    throw NodeDialFailure(
      nodeId: node.id,
      failureClass: classifyDialFailure(e),
      error: e,
      stackTrace: s,
      credentialId: node.credentialId,
      excludeNode: true,
      stage: DialStage.auth,
    );
  }
}

/// Opens a [RouteTransport] to [destination] by traversing its `via` chain from
/// this device outward toward [destination].
Future<RouteTransport> openTransportChainForNode(
  Node destination, {
  required RouteDialContext context,
  required DialCancel cancel,
  Set<String> visited = const {},
  HopTraceCallback? onHopTrace,
}) async {
  cancel.throwIfCancelled();
  if (visited.contains(destination.id)) {
    throw RouteConfigurationException(
      'Cycle detected at node ${destination.id}',
      nodeId: destination.id,
    );
  }
  // The whole `via` chain, before any hop is dialed: an SSH or Monitor hop
  // opens its own upstream through a pool, which [visited] does not reach,
  // and a cycle there waits on its own in-flight entry for good. A route the
  // planner checked has none; a draft being edited (a certificate probe) may.
  final chain = <String>{destination.id};
  for (var id = destination.via; id != null; id = context.nodesById[id]?.via) {
    if (!chain.add(id)) {
      throw RouteConfigurationException('Cycle detected at node $id', nodeId: id);
    }
  }
  final nextVisited = {...visited, destination.id};
  final registry = context.dialers ?? NodeDialerRegistry.shared;
  final target = DialTarget.forNode(destination, context: context);

  final viaId = destination.via;
  if (viaId == null) {
    final sw = Stopwatch()..start();
    try {
      final transport = await registry.directTcp.open(
        destination,
        next: target,
        context: context,
        cancel: cancel,
      );
      sw.stop();
      onHopTrace?.call(
        nodeId: destination.id,
        kind: destination.kind,
        stage: DialStage.transport,
        durationMs: sw.elapsedMilliseconds,
        succeeded: true,
      );
      return transport;
    } catch (e, s) {
      sw.stop();
      final failureClass = e is NodeDialFailure
          ? e.failureClass
          : classifyDialFailure(e);
      final stage = e is NodeDialFailure
          ? (e.stage ?? DialStage.transport)
          : DialStage.transport;
      onHopTrace?.call(
        nodeId: e is NodeDialFailure ? e.nodeId : destination.id,
        kind: destination.kind,
        stage: stage,
        durationMs: sw.elapsedMilliseconds,
        succeeded: false,
        failureClass: failureClass,
        error: e is NodeDialFailure ? e.error : e,
      );
      if (e is NodeDialFailure) rethrow;
      throw NodeDialFailure(
        nodeId: destination.id,
        failureClass: failureClass,
        error: e,
        stackTrace: s,
        credentialId: destination.credentialId,
        stage: stage,
      );
    }
  }

  final hop = context.nodesById[viaId];
  if (hop == null) {
    throw RouteConfigurationException(
      'Missing hop node $viaId referenced by ${destination.id}',
      nodeId: viaId,
    );
  }

  // Device-local hops (Tailscale, Tailcat, Command) and Monitor hops (which
  // open connections through their own `MonitorHttpClient.transportOpener`)
  // and ControlMaster-backed direct SSH hops do not need a pre-opened upstream
  // transport here.
  RouteTransport? upstream;
  if (hop is ProxyNode && hop.via != null) {
    upstream = await openTransportChainForNode(
      hop,
      context: context,
      cancel: cancel,
      visited: nextVisited,
      onHopTrace: onHopTrace,
    );
  }

  final sw = Stopwatch()..start();
  try {
    final transport = await registry.dialerForHop(hop).open(
      hop,
      next: target,
      context: context,
      via: upstream,
      cancel: cancel,
    );
    sw.stop();
    onHopTrace?.call(
      nodeId: hop.id,
      kind: hop.kind,
      stage: DialStage.transport,
      durationMs: sw.elapsedMilliseconds,
      succeeded: true,
    );
    return transport;
  } catch (e, s) {
    sw.stop();
    upstream?.destroy();
    final failureClass = e is NodeDialFailure
        ? e.failureClass
        : classifyDialFailure(e, fromProxy: hop is ProxyNode);
    final failingNodeId = e is NodeDialFailure ? e.nodeId : hop.id;
    final failingKind = context.nodesById[failingNodeId]?.kind ?? hop.kind;
    final stage = e is NodeDialFailure
        ? (e.stage ?? DialStage.transport)
        : DialStage.transport;
    onHopTrace?.call(
      nodeId: failingNodeId,
      kind: failingKind,
      stage: stage,
      durationMs: sw.elapsedMilliseconds,
      succeeded: false,
      failureClass: failureClass,
      error: e is NodeDialFailure ? e.error : e,
    );
    if (e is NodeDialFailure) rethrow;
    throw NodeDialFailure(
      nodeId: hop.id,
      failureClass: failureClass,
      error: e,
      stackTrace: s,
      credentialId: hop.credentialId,
      stage: stage,
    );
  }
}

/// Verified (KEX + host key checked) SSH client awaiting [SSHClient.authenticate].
final class VerifiedSshHandle {
  const VerifiedSshHandle({
    required this.client,
    required this.transport,
    required this.deferredIdentity,
    this.alreadyAuthenticated = false,
    this.needsUnlock = false,
  });

  final SSHClient client;
  final RouteTransport transport;
  final bool deferredIdentity;
  final bool alreadyAuthenticated;

  /// Verified without a key that needs a passphrase (a race asks nothing
  /// before it has a winner): [client] holds no such key, so authenticating
  /// it is not what the user configured. The winner is unlocked and dialled
  /// again instead.
  final bool needsUnlock;
}

/// Whether host certificates are trusted on [node], and the other names a
/// certificate may vouch for it under: never when the last hop is a
/// [TailcatNode] (#2107 Other).
({bool allowHostCert, List<String> alsoKnownAs}) _hostCertScope(
  SshNode node,
  RouteDialContext context,
) {
  final lastHop = node.via == null ? null : context.nodesById[node.via!];
  final allowHostCert = lastHop is! TailcatNode;
  return (
    allowHostCert: allowHostCert,
    alsoKnownAs: allowHostCert
        ? context.hostCertAlsoKnownAs(node)
        : const <String>[],
  );
}

/// Performs TCP/transport KEX + host-key / host-certificate verification on
/// [node] over [transport], stopping before authentication (#2107 Strategy /
/// Race).
Future<VerifiedSshHandle> verifySshOverTransport(
  SshNode node, {
  required RouteTransport transport,
  required RouteDialContext context,
  required Set<String> siblingNodeIds,
  required DialCancel cancel,
  Future<void> Function()? beforeFirstContactPrompt,
  bool interactiveUnlock = true,
  Map<String, String>? preResolvedIdentityFiles,
}) async {
  final cred = context.sshCredentialOf(node);
  if (cred == null) {
    transport.destroy();
    throw RouteConfigurationException(
      'Missing SSH credential ${node.credentialId} for ${node.id}',
      nodeId: node.id,
    );
  }

  final nodeSpi = context.spiForNode(node);
  final (:allowHostCert, :alsoKnownAs) = _hostCertScope(node, context);

  // When debug dial hooks are active, delegate client creation directly to the
  // hook so baseline dial tests record the exact user, host keys, and
  // certificate principals without requiring a live sshd.
  if (SshDialHooks.current case final hooks?) {
    final sshSocket = RouteTransportSshSocket(
      transport,
      label: 'Route(${node.id})',
    );
    final nodeKeys = <String, String>{
      for (final e in context.knownHostFingerprints.entries)
        if (splitHostKeyStorageKey(e.key).$1 == node.id ||
            siblingNodeIds.contains(splitHostKeyStorageKey(e.key).$1))
          e.key: e.value,
    };
    final hookClient = await hooks.client(
      SshClientAttempt(
        server: nodeSpi,
        socket: sshSocket,
        user: cred.user,
        hostKeys: nodeKeys,
        certifiedAs: allowHostCert
            ? HostCertAuthority.principalsFor(
                host: node.host,
                alsoKnownAs: alsoKnownAs,
              )
            : null,
      ),
    );
    return VerifiedSshHandle(
      client: hookClient,
      transport: transport,
      deferredIdentity: false,
      alreadyAuthenticated: true,
    );
  }

  final built = await buildSshClientForNode(
    node,
    transport: transport,
    context: context,
    siblingNodeIds: siblingNodeIds,
    beforeFirstContactPrompt: beforeFirstContactPrompt,
    cancel: cancel,
    interactiveUnlock: interactiveUnlock,
    preResolvedIdentityFiles: preResolvedIdentityFiles,
  );
  final client = built.client;
  final deferredIdentity = built.deferredIdentity;
  final needsUnlock = built.needsUnlock;

  final disposeCancel = cancel.listen(() {
    client.close();
    transport.destroy();
  });

  try {
    await _raceCancel(
      client.hostVerified,
      cancel,
      onLateComplete: (_) {
        client.close();
        transport.destroy();
      },
    );
    return VerifiedSshHandle(
      client: client,
      transport: transport,
      deferredIdentity: deferredIdentity,
      needsUnlock: needsUnlock,
    );
  } catch (e, s) {
    client.close();
    transport.destroy();
    if (e is NodeDialFailure) rethrow;
    throw NodeDialFailure(
      nodeId: node.id,
      failureClass: classifyDialFailure(e),
      error: e,
      stackTrace: s,
      credentialId: node.credentialId,
    );
  } finally {
    disposeCancel();
  }
}

/// Builds the [SSHClient] the route layer gives [node] over [transport]:
/// identities, agent, password and keyboard-interactive callbacks, algorithms
/// and host certificate trust, with authentication deferred. The handshake has
/// not run yet: [verifySshOverTransport] awaits it.
Future<({SSHClient client, bool deferredIdentity, bool needsUnlock})>
buildSshClientForNode(
  SshNode node, {
  required RouteTransport transport,
  required RouteDialContext context,
  required DialCancel cancel,
  Set<String> siblingNodeIds = const {},
  Future<void> Function()? beforeFirstContactPrompt,
  bool interactiveUnlock = true,
  Map<String, String>? preResolvedIdentityFiles,
}) async {
  final cred = context.sshCredentialOf(node);
  if (cred == null) {
    transport.destroy();
    throw RouteConfigurationException(
      'Missing SSH credential ${node.credentialId} for ${node.id}',
      nodeId: node.id,
    );
  }
  final nodeSpi = context.spiForNode(node);
  final hop = node.via == null ? null : context.nodesById[node.via!];
  final (:allowHostCert, :alsoKnownAs) = _hostCertScope(node, context);
  final verifier = NodeHostKeyVerifier(
    node: node,
    spi: nodeSpi,
    cache: context.knownHostFingerprints,
    siblingNodeIds: siblingNodeIds,
    persistCallback: context.onHostKeyAccepted ?? persistHostKeyFingerprint,
    returnMismatchDirectly: context.returnHostKeyMismatchDirectly,
    beforeFirstContactPrompt: beforeFirstContactPrompt,
    cancel: cancel,
    promptQueue: context.promptQueue,
    prompt: (info) {
      // Unattended dials never ask, a custom prompt included.
      if (context.unattended case final gate?) {
        gate.decline();
        return Future.value(false);
      }
      return (context.onHostKeyPrompt ?? showHostKeyPrompt)(info);
    },
  );

  final hostCertificateTrust = allowHostCert && context.hostCertAuthorities.isNotEmpty
      ? HostCertAuthority.trustFor(
          context.hostCertAuthorities,
          host: node.host,
          port: node.port,
          alsoKnownAs: alsoKnownAs,
        )
      : null;

  if (cancel.isCancelled) {
    transport.destroy();
    throw const DialCancelledException();
  }

  final onKb = context.onKeyboardInteractive;
  final keyRefs = cred.keyRefsAt(node.id);
  final SSHAgentClient? agent;
  try {
    agent = await openSshAgent(
      node,
      cred,
      via: hop,
      hasOtherAuth:
          (cred.pwd?.isNotEmpty == true) ||
          keyRefs.isNotEmpty ||
          onKb != null,
      originalHost: node.tokenOriginalHost(nodeSpi.name),
    );
  } catch (_) {
    transport.destroy();
    rethrow;
  }
  if (cancel.isCancelled) {
    try {
      await agent?.close();
    } catch (_) {
    } finally {
      transport.destroy();
    }
    throw const DialCancelledException();
  }

  // Prepare auth material (keys) ahead of client construction (user cancelling passphrase unlock stops immediately;
  // unattended locked key sets `deferredIdentity` so agent/pwd may still work;
  // interactive passphrase prompts go through `context.promptQueue`).
  final openedKeys = <String>[];
  var deferredIdentity = false;
  var needsUnlock = false;
  // Not unlocking interactively: a key that needs a passphrase is skipped
  // without asking, and the handle says so.
  final unlockGate =
      context.unattended ?? (interactiveUnlock ? null : NonInteractiveSsh());
  Object? lastKeyErr;
  Future<void> openKey(String cacheKey, String raw) async {
    cancel.throwIfCancelled();
    final label = privateKeyDisplayName(cacheKey);
    final needsPrompt =
        PrivateKeyUnlock.isLocked(raw) &&
        !PrivateKeyUnlock.isOpen(cacheKey, pem: raw);
    Future<String> unlock() => PrivateKeyUnlock.open(
      raw,
      cacheKey: cacheKey,
      keyName: label,
      unattended: unlockGate,
      cancel: cancel,
    );
    try {
      final pem = needsPrompt && unlockGate == null
          ? await context.promptQueue.add(unlock, cancel: cancel)
          : await unlock();
      openedKeys.add(pem);
    } on SshInteractionRequired {
      if (context.unattended != null) {
        deferredIdentity = true;
      } else {
        needsUnlock = true;
      }
    } on DialCancelledException {
      rethrow;
    } on PrivateKeyChangedException {
      rethrow;
    } catch (e, s) {
      if (isSshAuthCancelled(e)) rethrow;
      lastKeyErr ??= e;
      Loggers.app.warning(
        'SSH key $label unavailable for ${nodeSpi.name}; trying remaining auth',
        e,
        s,
      );
    }
  }

  try {
    if (keyRefs.isNotEmpty) {
      context.onStatus?.call(GenSSHClientStatus.key);
      if (context.privateKeysByKeyId case final preloaded?) {
        for (final ref in keyRefs) {
          cancel.throwIfCancelled();
          final pem = preloaded[ref];
          if (pem != null && pem.isNotEmpty) {
            await openKey(ref, pem);
          }
        }
      } else if (context.storedPrivateKeysByKeyId case final captured?
          when cred.keyIds.isNotEmpty) {
        for (final ref in keyRefs) {
          cancel.throwIfCancelled();
          final pem = captured[ref];
          if (pem != null && pem.isNotEmpty) {
            await openKey(ref, pem);
          }
        }
      } else if (preResolvedIdentityFiles != null &&
          cred.keyIds.isEmpty &&
          keyRefs.any((ref) => preResolvedIdentityFiles[ref]?.isNotEmpty == true)) {
        for (final ref in keyRefs) {
          cancel.throwIfCancelled();
          final pem = preResolvedIdentityFiles[ref];
          if (pem != null && pem.isNotEmpty) {
            await openKey(ref, pem);
          }
        }
      } else {
        try {
          final resolved = await resolvePrivateKeysAsync(
            node,
            cred,
            via: hop,
            originalHost: node.tokenOriginalHost(nodeSpi.name),
          );
          cancel.throwIfCancelled();
          for (final MapEntry(key: ref, :value) in resolved.entries) {
            if (value.isNotEmpty) await openKey(ref, value);
          }
        } catch (e, s) {
          if (e is DialCancelledException ||
              e is PrivateKeyChangedException ||
              isSshAuthCancelled(e)) {
            rethrow;
          }
          lastKeyErr ??= e;
          if (cred.pwd?.isNotEmpty != true && agent == null) {
            rethrow;
          }
          Loggers.app.warning(
            'SSH key unavailable for ${nodeSpi.name}; falling back to other auth',
            e,
            s,
          );
        }
      }
      if (openedKeys.isEmpty &&
          !deferredIdentity &&
          !needsUnlock &&
          cred.pwd?.isNotEmpty != true &&
          agent == null) {
        if (lastKeyErr case final err?) {
          throw err;
        }
        throw SSHErr(
          type: SSHErrType.noPrivateKey,
          message: l10n.privateKeyNotFoundFmt(
            privateKeyDisplayName(keyRefs.first),
          ),
        );
      }
    } else if (cred.pwd?.isNotEmpty == true) {
      context.onStatus?.call(GenSSHClientStatus.pwd);
    }
    cancel.throwIfCancelled();
  } catch (_) {
    await agent?.close();
    transport.destroy();
    rethrow;
  }

  List<SSHKeyPair> identities = const <SSHKeyPair>[];
  if (openedKeys.isNotEmpty) {
    try {
      identities = await identitiesOf(openedKeys);
      cancel.throwIfCancelled();
    } catch (e, s) {
      if (e is DialCancelledException) {
        await agent?.close();
        transport.destroy();
        rethrow;
      }
      if (cred.pwd?.isNotEmpty == true || agent != null || deferredIdentity) {
        Loggers.app.warning(
          'SSH key for ${nodeSpi.name} does not parse; continuing with other auth',
          e,
          s,
        );
      } else {
        await agent?.close();
        transport.destroy();
        throw SSHErr(
          type: SSHErrType.noPrivateKey,
          message: l10n.privateKeyFileUnreadable(
            privateKeyDisplayName(keyRefs.first),
            '$e',
          ),
          cause: e,
        );
      }
    }
  }

  final forwardAgent = cred.forwardAgent
      ? sshAgentConnector(
          node,
          cred,
          via: hop,
          originalHost: node.tokenOriginalHost(nodeSpi.name),
        )
      : null;

  final algorithms = SshAlgorithms.of(
    node,
    preferCertificates: hostCertificateTrust != null,
    pinnedKeyTypes: verifier.pinnedKeyTypes,
  );

  final sshSocket = RouteTransportSshSocket(
    transport,
    label: 'Route(${node.id})',
  );

  final client = SSHClient(
    sshSocket,
    username: cred.user,
    identities: identities.isEmpty ? null : identities,
    identityAgent: agent,
    forwardAgent: forwardAgent,
    algorithms: algorithms,
    hostCertificateTrust: hostCertificateTrust,
    onCheckHostKey: verifier.check,
    onPasswordRequest:
        (cred.pwd == null || cred.pwd!.isEmpty) ? null : () => cred.pwd!,
    onUserInfoRequest: onKb == null
        ? null
        : (request) async {
            try {
              return await context.promptQueue.add(
                // Bind keyboard-interactive password pre-fill strictly to this
                // node's credential rather than the server's primary route.
                () async => await KeyboardInteractiveAuth.withPasswordOverride(
                  cred.pwd,
                  () => onKb(
                    nodeSpi.copyWith(routes: [ServerRoute(nodeId: node.id)]),
                    request,
                    cancel,
                  ),
                ),
                cancel: cancel,
              );
            } on DialCancelledException {
              return null;
            }
          },
    deferAuthentication: true,
    handshakeTimeout: context.timeout,
    authTimeout: context.timeout,
  );
  if (agent != null) {
    unawaited(client.authenticated.catchError((_) {}).whenComplete(agent.close));
  }

  return (
    client: client,
    deferredIdentity: deferredIdentity,
    needsUnlock: needsUnlock,
  );
}

/// Builds a [MonitorHttpClient] for [node], connecting through its `via`
/// chain when it has one, without authenticating yet.
MonitorHttpClient buildMonitorClientForNode(
  MonitorNode node, {
  required RouteDialContext context,
  HopTraceCallback? onHopTrace,
}) => MonitorHttpClient(
  node,
  pwd: context.monitorCredentialOf(node)?.pwd,
  connectTimeout: context.timeout,
  transportOpener: node.via == null
      ? null
      : (uri, timeout, cancel) async {
          // The chain reaches [node]'s own address, as [node]'s scheme says,
          // whatever [uri] names: a request for anywhere else would arrive
          // there instead.
          final target = DialTarget.forNode(node, context: context);
          bool secure(Uri u) => u.isScheme('https') || u.isScheme('wss');
          final port = uri.hasPort ? uri.port : (secure(uri) ? 443 : 80);
          if (uri.host != target.host ||
              port != target.port ||
              secure(uri) != secure(node.url)) {
            throw RouteConfigurationException(
              'Monitor ${node.id} is reached at ${node.url}, not $uri',
              nodeId: node.id,
            );
          }
          return openTransportChainForNode(
            node,
            context: context.withTimeout(timeout),
            cancel: cancel ?? DialCancel(),
            onHopTrace: onHopTrace,
          );
        },
);

/// [run] on a one-shot client of the first of [endpoints] whose agent
/// answers `/health`: the next is tried only when one cannot be reached,
/// before anything is sent to sign in. For the surfaces that speak to an agent
/// straight from outside the app (watch, widgets), which use direct endpoints
/// only.
Future<T> withDirectMonitor<T>(
  List<DirectMonitorEndpoint> endpoints,
  Future<T> Function(MonitorHttpClient client) run,
) async {
  if (endpoints.isEmpty) {
    throw ArgumentError.value(endpoints, 'endpoints', 'no endpoint to reach');
  }
  for (var i = 0; ; i++) {
    final ep = endpoints[i];
    final client = MonitorHttpClient(
      ep.node,
      pwd: ep.pwd,
      deviceGeneration: ep.deviceGeneration,
    );
    try {
      try {
        await client.probeHealth();
      } on MonitorHttpErr catch (e) {
        if (e.type != MonitorHttpErrType.net || i == endpoints.length - 1) {
          rethrow;
        }
        Loggers.app.info('Monitor unreachable at ${ep.endpoint}, trying the next');
        continue;
      }
      return await run(client);
    } finally {
      client.dispose();
    }
  }
}

/// Whether [error] indicates a transport-layer failure before receiving an HTTP
/// response from a direct Monitor bastion (`node.via == null`).
bool _isDirectMonitorTransportError(Object error) => switch (error) {
  MonitorHttpErr(:final type) => type == MonitorHttpErrType.net,
  SocketException() ||
      TimeoutException() ||
      HandshakeException() ||
      TlsException() ||
      HttpException() => true,
  _ => false,
};

/// Opens and authenticates a [MonitorHttpClient] for [node].
Future<MonitorHttpClient> dialAuthenticatedMonitorNode(
  MonitorNode node, {
  required RouteDialContext context,
  required DialCancel cancel,
}) async {
  final client = buildMonitorClientForNode(node, context: context);
  final disposeCancel = cancel.listen(client.dispose);
  try {
    try {
      await client.probeHealth(cancel: cancel);
    } on DialCancelledException {
      rethrow;
    } catch (e, s) {
      if (cancel.isCancelled) throw const DialCancelledException();
      if (e is NodeDialFailure) rethrow;
      final failureClass = classifyDialFailure(e);
      final stage = node.via == null && _isDirectMonitorTransportError(e)
          ? DialStage.transport
          : DialStage.verify;
      throw NodeDialFailure(
        nodeId: node.id,
        failureClass: failureClass,
        error: e,
        stackTrace: s,
        credentialId: node.credentialId,
        excludeNode: true,
        stage: stage,
      );
    }
    cancel.throwIfCancelled();
    try {
      await client.authenticate();
    } on DialCancelledException {
      rethrow;
    } catch (e, s) {
      if (cancel.isCancelled) throw const DialCancelledException();
      if (e is NodeDialFailure) rethrow;
      final failureClass = classifyDialFailure(e);
      final stage = node.via == null && _isDirectMonitorTransportError(e)
          ? DialStage.transport
          : DialStage.auth;
      throw NodeDialFailure(
        nodeId: node.id,
        failureClass: failureClass,
        error: e,
        stackTrace: s,
        credentialId: node.credentialId,
        excludeNode: true,
        stage: stage,
      );
    }
    cancel.throwIfCancelled();
    return client;
  } catch (_) {
    client.dispose();
    rethrow;
  } finally {
    disposeCancel();
  }
}

/// Races [future] against [cancel], running [onLateComplete] if [future]
/// resolves after cancellation so no socket/transport is ever leaked (#2107).
Future<T> _raceCancel<T>(
  Future<T> future,
  DialCancel cancel, {
  required void Function(T value) onLateComplete,
}) {
  if (cancel.isCancelled) {
    unawaited(future.then<void>(onLateComplete, onError: (Object _) {}));
    return Future<T>.error(const DialCancelledException());
  }
  final completer = Completer<T>();
  final dispose = cancel.listen(() {
    if (!completer.isCompleted) {
      completer.completeError(const DialCancelledException());
    }
  });
  unawaited(
    future.then<void>(
      (value) {
        dispose();
        if (cancel.isCancelled || completer.isCompleted) {
          onLateComplete(value);
          return;
        }
        completer.complete(value);
      },
      onError: (Object e, StackTrace s) {
        dispose();
        if (!completer.isCompleted) {
          completer.completeError(e, s);
        }
      },
    ),
  );
  return completer.future;
}
