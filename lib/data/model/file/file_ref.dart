import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:server_box/core/route/route_dial_service.dart';
import 'package:server_box/core/ssh/host_keys.dart';
import 'package:server_box/core/ssh/identities.dart';
import 'package:server_box/core/ssh/jump_chain.dart';
import 'package:server_box/core/ssh/key_unlock.dart';
import 'package:server_box/core/ssh/noninteractive.dart';
import 'package:server_box/core/tailscale/manager.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/route_graph.dart';
import 'package:server_box/data/model/server/host_cert_authority.dart';
import 'package:server_box/data/model/server/monitor/monitor_http_credential.dart';
import 'package:server_box/data/model/server/private_key_info.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/model/server/ssh_proxy.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/store/private_key.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/data/store/tailscale_account.dart';

/// One end of a transfer: somewhere files live, and a path in it.
///
/// Serializable, because a transfer runs in an isolate and a live `SSHClient`
/// does not cross one. What travels is everything needed to *build* the
/// backend on the other side, which is why [SshFileRef] carries a whole
/// credential bundle rather than a connection.
///
/// The counterpart of `FileBackend`: that one is a connection somebody already
/// has, this one is a description of how to get it.
sealed class FileRef {
  const FileRef();

  String get path;

  /// The last component. What a transfer list calls the job.
  String get name {
    final trimmed = this is LocalFileRef
        ? normalizeLocalPath(path)
        : _trimPosixTrailing(path);
    // The root has no last component but is still somewhere; without this it
    // would name itself the empty string.
    if (trimmed == '/') return '/';
    final slash = trimmed.lastIndexOf('/');
    return slash < 0 ? trimmed : trimmed.substring(slash + 1);
  }

  /// A path inside this one, for naming a destination after its source.
  FileRef child(String name);
}

/// This device.
final class LocalFileRef extends FileRef {
  const LocalFileRef(this.path);

  @override
  final String path;

  /// Normalized path for equality and [child]: on Windows, `\` is folded to `/`
  /// so a ref built with `Pfs.seperator` and one built by [child] (`/`) read as
  /// the same place; on POSIX, `\` is a valid filename character and stays
  /// unchanged.
  String get _normalizedPath => normalizeLocalPath(path);

  @override
  LocalFileRef child(String name) {
    final dir = _normalizedPath;
    return LocalFileRef(dir.endsWith('/') ? '$dir$name' : '$dir/$name');
  }

  @override
  bool operator ==(Object other) =>
      other is LocalFileRef && other._normalizedPath == _normalizedPath;

  @override
  int get hashCode => Object.hash(LocalFileRef, _normalizedPath);

  @override
  String toString() => 'LocalFileRef($path)';
}

/// A local path as it compares: on Windows `\` is folded to `/`, while on
/// POSIX platforms `\` is preserved as a literal filename character. Duplicate
/// `/` are collapsed and trailing `/` stripped — except the root `/`.
@visibleForTesting
String normalizeLocalPath(String path, {bool? windows}) {
  var out = (windows ?? isWindows) ? path.replaceAll(r'\', '/') : path;
  while (out.contains('//')) {
    out = out.replaceAll('//', '/');
  }
  if (out.length > 1 && out.endsWith('/')) {
    out = out.substring(0, out.length - 1);
  }
  return out;
}

String _trimPosixTrailing(String dir) {
  var base = dir;
  while (base.length > 1 && base.endsWith('/')) {
    base = base.substring(0, base.length - 1);
  }
  return base;
}

String _joinPosixChild(String dir, String name) {
  final base = _trimPosixTrailing(dir);
  return base.endsWith('/') ? '$base$name' : '$base/$name';
}

/// A server, over its SSH connection.
///
/// Which protocol runs on top of that connection — SFTP or `scp` — is the
/// server's own answer and travels inside [creds], so this is one kind of end
/// and not two. A transfer that had to be told is a transfer that could be told
/// something the server disagrees with.
final class SshFileRef extends FileRef {
  const SshFileRef({required this.creds, required this.path});

  /// Built from a server the app knows about, resolving its keys now, on the
  /// isolate that has the stores.
  factory SshFileRef.forServer(Spi spi, String path) =>
      SshFileRef(creds: SshTransferCreds.forServer(spi), path: path);

  final SshTransferCreds creds;

  @override
  final String path;

  Spi get spi => creds.spi;

  /// What this server said it speaks. SFTP for a server carrying no SSH
  /// credential at all, which cannot happen for a ref that exists — the
  /// fallback is there so callers need no `?`.
  SshFileTransport get transport =>
      spi.ssh?.fileTransport ?? SshFileTransport.sftp;

  /// Always `/`: the far side is a Linux-like system, whatever this device is.
  /// A root (`/`) joining a name is the name inside the root, not a doubled
  /// slash — same answer [BrowsePath.join] gives a browser.
  @override
  SshFileRef child(String name) =>
      SshFileRef(creds: creds, path: _joinPosixChild(path, name));

  // The whole [Spi], not its id. A queued transfer names where it is going, and
  // an id outlives an edit that moved the server somewhere else — so two refs
  // that were equal by id could be to two different hosts. `SshCredential`
  // hashes its jump servers normalised for this to hold.
  @override
  bool operator ==(Object other) =>
      other is SshFileRef && other.path == path && other.spi == spi;

  @override
  int get hashCode => Object.hash(SshFileRef, spi, path);

  @override
  String toString() => 'SshFileRef(${spi.id}:$path)';
}

/// A server, through its `monitor` agent's file API.
///
/// Carries the credential rather than a client, for the same reason
/// [SshFileRef] carries one — except that this one need not cross an isolate
/// at all: the agent is reached over HTTPS, whose crypto is native rather than
/// pure Dart, so a transfer with this at either end does not peg the UI
/// thread the way an SSH one would.
/// Prepared Tailscale credentials and state root carried across isolates for
/// [MonitorFileRef] transfers.
final class MonitorTransferTailscale {
  MonitorTransferTailscale({required this.account, this.stateRoot});

  final TailscaleAccount account;
  String? stateRoot;

  Future<void> prepare() async {
    stateRoot ??= await TailscaleManager.shared.stateRootDir();
  }
}

final class MonitorFileRef extends FileRef {
  const MonitorFileRef({
    required this.spi,
    required this.monitor,
    required this.path,
    this.tailscale,
  });

  /// Reads [Spix.monitor] rather than resolving a connect credential.
  ///
  /// The two came apart once a server could carry both transports:
  /// `fromSpi` answers whichever *leads*, which for such a server is usually
  /// SSH — and a cast to the monitor variant would then throw. Naming the
  /// agent directly is also what this means. Choosing to browse a server's
  /// files over its agent is a decision about the file backend, and has
  /// nothing to do with which transport its status poll uses.
  factory MonitorFileRef.forServer(Spi spi, String path) {
    final monitor = spi.monitor;
    if (monitor == null) {
      throw StateError('${spi.name} has no Monitor to browse');
    }
    final tsId = monitor.tailscaleAccountId?.trim();
    final tsAccount = (tsId != null &&
            tsId.isNotEmpty &&
            getIt.isRegistered<TailscaleAccountStore>())
        ? Stores.tailscaleAccount.fetchOne(tsId)
        : null;
    return MonitorFileRef(
      spi: spi,
      monitor: monitor,
      path: path,
      tailscale: tsAccount == null
          ? null
          : MonitorTransferTailscale(account: tsAccount),
    );
  }

  final Spi spi;
  final MonitorHttpCredential monitor;
  final MonitorTransferTailscale? tailscale;

  @override
  final String path;

  /// Always `/`: the agent describes a POSIX-shaped filesystem whatever it is
  /// running on. A root (`/`) joining a name is the name inside the root, not
  /// a doubled slash — same answer [BrowsePath.join] gives a browser.
  @override
  MonitorFileRef child(String name) => MonitorFileRef(
    spi: spi,
    monitor: monitor,
    path: _joinPosixChild(path, name),
    tailscale: tailscale,
  );

  @override
  bool operator ==(Object other) =>
      other is MonitorFileRef &&
      other.path == path &&
      other.spi == spi &&
      other.monitor == monitor;

  @override
  int get hashCode => Object.hash(MonitorFileRef, spi, monitor, path);

  @override
  String toString() => 'MonitorFileRef(${spi.id}:$path)';
}

/// Everything needed to open an SSH connection somewhere else.
///
/// Read out of the stores when the transfer is queued rather than when it
/// runs, because the isolate that runs it has no stores — this is the whole
/// reason a transfer carries a bundle and not a server id.
class SshTransferCreds {
  SshTransferCreds.forServer(this.spi) {
    privateKeysByKeyId = {};

    // `resolvePrivateKeys`, not `Stores.key` directly: a key may be a file this
    // machine holds rather than one the store does, and reading it has to
    // happen here, where there is a filesystem the user granted and a UI to
    // report a refusal to. The isolate has neither.
    final ssh = spi.ssh;
    if (ssh != null && ssh.keyRefs.isNotEmpty) {
      try {
        privateKeysByKeyId!.addAll(
          resolvePrivateKeys(ssh, originalHost: spi.name),
        );
      } catch (e) {
        if (ssh.pwd?.isNotEmpty != true) rethrow;
        Loggers.app.warning(
          'Transfer key unavailable for ${spi.name}; using password',
          e,
        );
      }
    }

    final allServers = {
      for (final server in Stores.server.fetch()) server.id: server,
    };
    jumpSpisById = collectJumpServers(spi: spi, serversById: allServers);

    final collectedProxies = <String, SshProxy>{};
    void collectProxy(String? proxyId) {
      final id = proxyId?.trim();
      if (id == null || id.isEmpty || collectedProxies.containsKey(id)) return;
      final proxy = Stores.sshProxy.fetchOne(id);
      if (proxy != null) collectedProxies[id] = proxy;
    }

    final collectedTailscales = <String, TailscaleAccount>{};
    void collectTailscale(String? accountId) {
      final id = accountId?.trim();
      if (id == null ||
          id.isEmpty ||
          collectedTailscales.containsKey(id) ||
          !getIt.isRegistered<TailscaleAccountStore>()) {
        return;
      }
      final account = Stores.tailscaleAccount.fetchOne(id);
      if (account != null) collectedTailscales[id] = account;
    }

    collectProxy(ssh?.proxyId);
    collectTailscale(ssh?.tailscaleAccountId);
    for (final jump in jumpSpisById?.values ?? const <Spi>[]) {
      final jumpSsh = jump.ssh;
      collectProxy(jumpSsh?.proxyId);
      collectTailscale(jumpSsh?.tailscaleAccountId);
      final jumpKeyRefs = jumpSsh?.keyRefs ?? const <String>[];
      if (jumpKeyRefs.isEmpty ||
          jumpKeyRefs.every(privateKeysByKeyId!.containsKey)) {
        continue;
      }
      privateKeysByKeyId!.addAll(_tryResolveAll(jump));
    }

    if (jumpSpisById != null && jumpSpisById!.isEmpty) jumpSpisById = null;
    if (collectedProxies.isNotEmpty) proxiesById = collectedProxies;
    if (collectedTailscales.isNotEmpty) {
      tailscaleAccountsById = collectedTailscales;
    }
    if (privateKeysByKeyId != null && privateKeysByKeyId!.isEmpty) {
      privateKeysByKeyId = null;
    }

    // Read here, where the stores are: the isolate has none to read them from.
    knownHostFingerprints = loadKnownHostFingerprints();
    hostCertAuthorities = loadHostCertAuthorities();

    // Build an isolate-safe RouteGraph snapshot for RouteDialService.dialGraph
    // (#2107 Dial layer), capturing the effective global dialMode on the main
    // isolate because worker isolates have no SettingStore.
    dialMode = RouteDialService.resolveDialMode(null, spi.dialMode);
    if (spi.routes.isNotEmpty && getIt.isRegistered<ServerStore>()) {
      final allKeys = getIt.isRegistered<PrivateKeyStore>()
          ? {for (final k in Stores.key.fetch()) k.id: k}
          : const <String, PrivateKeyInfo>{};
      final serverNames = {
        for (final s in Stores.server.fetch()) s.id: s.name,
        spi.id: spi.name,
      };
      routeGraph = Stores.server.routePlanner().snapshot(
        spi,
        privateKeysById: allKeys,
        knownHostFingerprints: knownHostFingerprints ?? const {},
        serverNamesById: serverNames,
      );
      final graph = routeGraph!;
      // Keyed as a dial looks keys up (`route.SshCredential.keyRefsAt`), for
      // every SSH node of the enabled routes, recording which belong to the
      // primary route so `unlockKeys` asks only for those.
      final mergedKeys = <String, String>{...?privateKeysByKeyId};
      final primaryRefs = <String>{};
      String? primaryDestCredId;
      var sawFirstEnabledSsh = false;
      for (final r in graph.routes) {
        if (!r.enabled) continue;
        final dest = graph.nodes[r.nodeId];
        if (dest is! SshNode) continue;
        final isPrimary = !sawFirstEnabledSsh;
        sawFirstEnabledSsh = true;
        if (isPrimary) primaryDestCredId = dest.credentialId;
        final visited = <String>{};
        Node? cur = dest;
        while (cur != null && visited.add(cur.id)) {
          if (cur is SshNode) {
            _preloadNodeKeys(
              cur,
              graph,
              serverNames,
              into: mergedKeys,
              primaryRefs: isPrimary ? primaryRefs : null,
            );
          }
          cur = cur.via == null ? null : graph.nodes[cur.via!];
        }
      }
      final primaryDestCred = primaryDestCredId == null
          ? null
          : graph.credentials[primaryDestCredId];
      if (primaryDestCred is route.SshCredential) {
        _primaryHasFallback =
            primaryDestCred.pwd?.isNotEmpty == true ||
            primaryDestCred.identityAgent != null;
      }
      if (sawFirstEnabledSsh) {
        _primaryKeyRefs = primaryRefs;
      }
      if (mergedKeys.isNotEmpty) {
        privateKeysByKeyId = mergedKeys;
      }
    }
  }

  /// Adds [node]'s keys to [into] under the references a dial on [node]
  /// looks them up by: stored keys from the snapshot, `IdentityFile`s read
  /// here, expanded against [node] (its host, port, user, owner's name).
  static void _preloadNodeKeys(
    SshNode node,
    RouteGraph graph,
    Map<String, String> serverNames, {
    required Map<String, String> into,
    Set<String>? primaryRefs,
  }) {
    final cred = graph.credentials[node.credentialId];
    if (cred is! route.SshCredential) return;
    final refs = cred.keyRefsAt(node.id);
    primaryRefs?.addAll(refs);
    if (cred.keyIds.isNotEmpty) {
      for (final kid in cred.keyIds) {
        final stored = graph.privateKeys[kid];
        if (stored != null) {
          into.putIfAbsent(SshCredential.keyRefForId(kid), () => stored.key);
        }
      }
      return;
    }
    final missing = [
      for (final path in cred.identityFiles)
        if (path.isNotEmpty &&
            !into.containsKey(
              route.SshCredential.identityFileRef(path, node.id),
            ))
          path,
    ];
    if (missing.isEmpty) return;
    final owner = node.ownerServerId;
    try {
      final read = resolvePrivateKeys(
        SshCredential(
          ip: node.host,
          port: node.port,
          user: cred.user,
          identityFiles: missing,
        ),
        originalHost: (owner == null ? null : serverNames[owner]) ??
            node.name ??
            node.host,
      );
      for (final e in read.entries) {
        // `path:<path>` from the resolver, re-keyed for this node.
        into[route.SshCredential.identityFileRef(e.key.substring(5), node.id)] =
            e.value;
      }
    } catch (e) {
      Loggers.app.warning('Transfer route identity file unavailable', e);
    }
  }

  /// [resolvePrivateKeys] for a hop, or null if it could not be had.
  ///
  /// The target server's key is allowed to throw — a transfer to a host whose
  /// key is gone should say so at once. A jump server's is not: it may not need
  /// one, and one unusable candidate must not take the others with it.
  static Map<String, String> _tryResolveAll(Spi spi) {
    try {
      return resolvePrivateKeys(spi.ssh!, originalHost: spi.name);
    } catch (e) {
      Loggers.app.warning('Jump server key unavailable', e);
      return const {};
    }
  }

  final Spi spi;
  Map<String, Spi>? jumpSpisById;
  Map<String, SshProxy>? proxiesById;
  Map<String, TailscaleAccount>? tailscaleAccountsById;
  String? tailscaleStateRoot;
  Map<String, String>? privateKeysByKeyId;

  Map<String, String>? knownHostFingerprints;

  List<HostCertAuthority>? hostCertAuthorities;

  /// Self-contained route snapshot for isolate dialing via `RouteDialService.dialGraph`.
  RouteGraph? routeGraph;

  /// Resolved dial mode captured on the main isolate (where `SettingStore` lives).
  DialMode? dialMode;

  Set<String>? _primaryKeyRefs;
  bool _primaryHasFallback = false;

  /// Opens any key in this bundle that is stored encrypted.
  ///
  /// Not in the constructor, for two reasons that point the same way: asking
  /// for a passphrase is a dialog and the constructor is synchronous, and the
  /// isolate this bundle is *for* has no screen to ask on. A key that is still
  /// locked when it crosses can only fail over there, with nothing to say why.
  ///
  /// Awaited once, where the transfer starts. A key already opened this run
  /// costs nothing here.
  Future<void> unlockKeys() async {
    final hasTailscale =
        (tailscaleAccountsById != null && tailscaleAccountsById!.isNotEmpty) ||
        (routeGraph != null && routeGraph!.tailscaleAccounts.isNotEmpty);
    if (hasTailscale) {
      tailscaleStateRoot ??= await TailscaleManager.shared.stateRootDir();
    }
    final keys = privateKeysByKeyId;
    if (keys == null) return;
    final primaryRefs =
        _primaryKeyRefs ?? spi.ssh?.keyRefs.toSet() ?? const <String>{};
    final hasExplicitPrimaryRefs = _primaryKeyRefs != null;
    final total = hasExplicitPrimaryRefs
        ? keys.keys.where(primaryRefs.contains).length
        : keys.length;
    // Check fallback strictly against the primary route's destination SSH
    // credential (or legacy `spi.ssh`) so an unrelated hop's password never
    // masks a target key unlock failure.
    final hasFallback =
        _primaryHasFallback ||
        spi.ssh?.pwd?.isNotEmpty == true ||
        spi.ssh?.identityAgent != null;
    final removedRefs = <String>{};
    Object? lastUnlockError;
    for (final ref in keys.keys.toList()) {
      final pem = keys[ref]!;
      if (!PrivateKeyUnlock.isLocked(pem)) continue;
      // Without a route graph, every key in `privateKeysByKeyId` (including
      // legacy SSH jump keys) is needed for the transfer and must prompt.
      final isPrimaryKey = hasExplicitPrimaryRefs
          ? primaryRefs.contains(ref)
          : true;
      try {
        keys[ref] = await PrivateKeyUnlock.open(
          pem,
          cacheKey: ref,
          keyName: privateKeyDisplayName(ref),
          // Secondary fallback routes' encrypted keys reuse cached/vault
          // passphrases without interrupting transfer startup with prompts for
          // routes that may never be tried.
          unattended: isPrimaryKey ? null : NonInteractiveSsh(),
        );
      } on SshInteractionRequired {
        // Uncached encrypted key on a secondary route: leave it out so the
        // isolate skips it without failing primary transfer startup.
        keys.remove(ref);
        removedRefs.add(ref);
      } on SSHErr catch (e, s) {
        if (PrivateKeyUnlock.isCancelled(e) ||
            (isPrimaryKey && total == 1 && !hasFallback)) {
          rethrow;
        }
        if (isPrimaryKey) lastUnlockError ??= e;
        keys.remove(ref);
        removedRefs.add(ref);
        Loggers.app.warning(
          'Skipping locked transfer SSH key ${privateKeyDisplayName(ref)}',
          e,
          s,
        );
      }
    }
    if (removedRefs.isNotEmpty && routeGraph != null) {
      final g = routeGraph!;
      routeGraph = RouteGraph(
        serverId: g.serverId,
        serverName: g.serverName,
        routes: g.routes,
        nodes: g.nodes,
        credentials: g.credentials,
        tailscaleAccounts: g.tailscaleAccounts,
        dialMode: g.dialMode,
        sshUsage: g.sshUsage,
        privateKeys: {
          for (final e in g.privateKeys.entries)
            if (!removedRefs.contains(SshCredential.keyRefForId(e.key)))
              e.key: e.value,
        },
        knownHostFingerprints: g.knownHostFingerprints,
        pendingNodeVias: g.pendingNodeVias,
        serverNames: g.serverNames,
      );
    }
    final remainingPrimaryKeys = hasExplicitPrimaryRefs
        ? keys.keys.where(primaryRefs.contains).length
        : keys.length;
    if (remainingPrimaryKeys == 0 && !hasFallback && lastUnlockError != null) {
      throw lastUnlockError;
    }
  }
}
