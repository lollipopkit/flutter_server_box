part of 'view.dart';

extension _Actions on _SshDiscoveryViewState {
  /// Runs [source] with what it was given: its token, or the picked file.
  Future<void> _run(SshDiscovery source) async {
    if (!mounted) return;
    final st = _ui.stateOf(source.id);
    if (st.phase == _Phase.running) return;
    _notifier.markRunning(source.id);
    try {
      final run = await source.discover(
        input: source.credential == null ? st.file : _tokenCtrl(source.id).text,
      );
      if (!mounted) return;
      final found = {
        for (final h in run.hosts) _SshDiscoveryViewState._keyOf(source, h): h,
      };
      _notifier.markDone(
        source.id,
        hosts: run.hosts,
        scope: run.scope,
        foundHosts: found,
      );
    } on SshDiscoveryException catch (e) {
      if (!mounted) return;
      _notifier.markFailed(source.id, e);
    } catch (e, s) {
      Loggers.app.warning('Discovery ${source.id}', e, s);
      if (!mounted) return;
      _notifier.markFailed(
        source.id,
        SshDiscoveryException(l10n.discoveryFailed, tip: '$e'),
      );
    }
  }

  /// A source asking for a token goes back to its field; one that runs by
  /// itself runs again.
  void _retry(SshDiscovery source) {
    if (source.credential != null) {
      _notifier.markIdle(source.id);
      return;
    }
    _run(source);
  }

  Future<void> _pickFile(SshDiscovery source) async {
    final picked = await FilePicker.pickFile(
      type: FileType.any,
      dialogTitle: source.label,
    );
    if (!mounted) return;
    if (picked?.path case final path?) {
      _notifier.setFile(source.id, path);
      await _run(source);
    }
  }

  /// Forgets the token and what it found.
  void _disconnect(SshDiscovery source) {
    _tokenCtrl(source.id).clear();
    _notifier.disconnectSource(source.id);
  }

  /// Adds every checked host with the servers it jumps through, and this
  /// device when checked.
  ///
  /// First the hosts reached directly are told apart by host key: one whose
  /// key and account are a server's already is not added, and one account
  /// checked at several addresses becomes one server, its other address the
  /// alternate, as the user picks.
  Future<void> _addSelected() async {
    _notifier.setAdding(true);
    final notifier = ref.read(serversProvider.notifier);
    var added = 0;
    try {
      if (_ui.selfSelected) {
        final currentServers = ref.read(serversProvider).servers.values;
        final nodesById = SpiRouteQuery.nodesByIdFor(
          currentServers,
          ref.read(routeNodesProvider),
        );
        final hasLocal = currentServers.any(
          (s) => SpiRouteQuery.isLocalServer(s, nodesById: nodesById),
        );
        var selfWasAdded = false;
        if (!hasLocal && await _addThisDevice(notifier)) {
          selfWasAdded = true;
          added++;
        }
        if (!mounted) return;
        _notifier.clearSelfSelection(added: selfWasAdded);
      }

      final merged = await _mergeByHostKey();
      if (merged == null || !mounted) return;

      // Read now, after the probes and the dialog: a sync may have landed
      // meanwhile.
      final existing = ref.read(serversProvider).servers.values.toList();
      final plan = planDiscoveredServers(merged.hosts.values, existing);
      // A server whose hop could not be added is not added either: its jump
      // would name a server that is not there.
      final failed = <String>{};
      for (final data in plan.add) {
        final ok =
            !data.jumpServerIds.any(failed.contains) &&
            await _add(
              notifier,
              data,
              resolvedJumpNodes: plan.jumpNodeOverrides[data.id],
            );
        if (ok) {
          added++;
        } else {
          failed.add(data.id);
        }
      }
      if (!mounted) return;
      final addedKeys = <String>[];
      for (final MapEntry(:key, value: h) in merged.hosts.entries) {
        if (failed.contains(plan.ids[h.server.id])) continue;
        // Its other addresses went into it, and are done with it.
        addedKeys.add(key);
        addedKeys.addAll(merged.into[key] ?? const []);
      }
      if (addedKeys.isNotEmpty) _notifier.markAdded(addedKeys);
    } finally {
      if (mounted) _notifier.setAdding(false);
      if (added > 0) Toast.success(l10n.discoveryAddedN(added));
    }
  }

  /// Selected hosts with each account on one machine once, keyed as it was, and
  /// what [into] which key went. A host already a server leaves the
  /// selection, marked as one. Null when the user dismissed the choice of
  /// addresses, or the view went away.
  Future<
    ({Map<String, DiscoveredSshHost> hosts, Map<String, List<String>> into})?
  >
  _mergeByHostKey() async {
    final selected = Map.of(_ui.selected);
    final servers = {
      for (final e in ref.read(serversProvider).servers.values) e.id: e,
    };
    // Only what is reached directly: a hop or a ProxyCommand stands between
    // this device and the key.
    final direct = <String, SshHostDraft>{
      for (final MapEntry(:key, value: h) in selected.entries)
        if (h.via.isEmpty && h.server.hop == null && !h.server.indirect)
          key: h.server,
    };
    final known = loadKnownHostFingerprints();
    final keyOwners = <String>{
      ...servers.keys,
      for (final s in servers.values)
        for (final r in s.routes)
          if (r.enabled) r.nodeId,
    };
    final storedTypes = hostKeyTypesOf(known, keyOwners);
    // Nothing to compare one key with.
    if (direct.length < 2 && storedTypes.isEmpty) {
      return (hosts: selected, into: const <String, List<String>>{});
    }

    final probe = widget.probe ?? probeHostKey;
    final keys = await _pool(direct, (SshHostDraft d) async {
      final node = d.node.copyWith(id: d.id);
      final id = await probe(node);
      if (id == null) return null;
      return [
        id,
        // The type a server here was trusted with, when it is not this one.
        for (final type in storedTypes)
          if (type != id.type) await probe(node, prefer: type),
      ].nonNulls.toList();
    });
    if (keys == null || !mounted) return null;

    final grouped = groupByHostKey(
      {
        for (final MapEntry(:key, value: ids) in keys.entries)
          if (ids != null && ids.isNotEmpty)
            key: (
              ids: ids,
              user: selected[key]!.userKnown ? direct[key]!.user : null,
            ),
      },
      known,
      servers,
    );
    if (grouped.known.isNotEmpty) {
      for (final key in grouped.known) {
        selected.remove(key);
      }
      _notifier.markKnown(grouped.known);
    }
    final into = <String, List<String>>{};
    if (grouped.groups.isEmpty) return (hosts: selected, into: into);

    // The first source listed leads by default.
    final sources = _ui.sources;
    int order(String key) =>
        sources.indexWhere((s) => key.startsWith('${s.id}/'));
    for (final group in grouped.groups) {
      group.sort((a, b) => order(a).compareTo(order(b)));
    }
    final choices = await _SameMachineDialog.show(context, [
      for (final group in grouped.groups)
        (
          fingerprint: keys[group.first]!.first.fingerprint,
          hosts: [
            for (final key in group)
              (label: _labelOf(key), host: selected[key]!),
          ],
        ),
    ]);
    if (choices == null || !mounted) return null;

    final currentSelected = _ui.selected;
    for (final (g, group) in grouped.groups.indexed) {
      final (:primary, :alternate) = choices[g];
      final main = selected[group[primary]]!;
      final alt = alternate == null ? null : selected[group[alternate]]!;
      into[group[primary]] = [
        for (final (i, key) in group.indexed)
          if (i != primary) key,
      ];
      for (final key in into[group[primary]]!) {
        selected.remove(key);
      }
      // The account is whichever entry named it; the group shares one.
      final named = group
          .map((k) => selected[k] ?? currentSelected[k]!)
          .firstWhereOrNull((h) => h.userKnown);
      final user = (named ?? main).server.user;
      selected[group[primary]] = main.withServer(
        main.server
            .withUser(user)
            .withAlternate(alt == null ? null : (host: alt.host, port: alt.port)),
      );
    }
    return (hosts: selected, into: into);
  }

  /// [work] for each of [items], 16 at a time; null when the view went away
  /// before it finished.
  Future<Map<String, R>?> _pool<T, R>(
    Map<String, T> items,
    Future<R> Function(T) work,
  ) async {
    final out = <String, R>{};
    final queue = items.entries.toList();
    var next = 0;
    Future<void> worker() async {
      while (mounted && next < queue.length) {
        final e = queue[next++];
        out[e.key] = await work(e.value);
      }
    }

    await Future.wait([for (var i = 0; i < 16; i++) worker()]);
    return mounted ? out : null;
  }

  /// The source a selection key came from, by its label.
  String _labelOf(String key) {
    final id = key.substring(0, key.indexOf('/'));
    return _ui.sources.firstWhereOrNull((s) => s.id == id)?.label ?? id;
  }

  Future<bool> _add(
    ServersNotifier notifier,
    SshHostDraft data, {
    Map<String, List<String>>? resolvedJumpNodes,
  }) async {
    try {
      final server = discoveredServer(
        data,
        resolvedJumpNodes: resolvedJumpNodes,
      );
      await notifier.save(
        null,
        server.spi,
        ownedCredentials: server.credentials,
        ownedNodes: server.nodes,
        pendingTailscaleNodes: {
          for (final n in server.sharedTailscaleNodes) n.id: n,
        },
      );
      return true;
    } catch (e, s) {
      Loggers.app.warning('Add a discovered server', e, s);
      Toast.error(libL10n.fail, body: '$e');
      return false;
    }
  }

  /// Adds the device running the app as a server.
  Future<bool> _addThisDevice(ServersNotifier notifier) async {
    try {
      final id = ShortId.generate();
      final local = LocalNode(id: RouteIds.localNode(id), ownerServerId: id);
      await notifier.save(
        null,
        Spi(
          id: id,
          name: Platform.localHostname,
          routes: [ServerRoute(nodeId: local.id)],
        ),
        ownedNodes: [local],
      );
      return true;
    } catch (e, s) {
      Loggers.app.warning('Add this device', e, s);
      Toast.error(libL10n.fail, body: '$e');
      return false;
    }
  }
}

/// [data] as the server saving it writes, its jumps reached at the nodes
/// [resolvedJumpNodes] pins, else every enabled SSH node of the jump server.
({
  Spi spi,
  List<Node> nodes,
  List<route.Credential> credentials,
  List<TailscaleNode> sharedTailscaleNodes,
})
discoveredServer(
  SshHostDraft data, {
  Map<String, List<String>>? resolvedJumpNodes,
}) => data.toServer(
  jumpNodeIds: (jumpId) =>
      resolvedJumpNodes?[jumpId] ??
      (getIt.isRegistered<ServerStore>()
          ? Stores.server.dialableSshNodeIdsOf(jumpId)
          : const []),
  tailscaleAccountName: (id) => getIt.isRegistered<TailscaleAccountStore>()
      ? Stores.tailscaleAccount.fetchOne(id)?.name
      : null,
);

/// The selection keys whose host key and account are a server's already
/// ([known]), and the rest grouped where they are one account on one machine.
///
/// [keys] holds each host's keys, of every type probed, and its account when
/// the source named one. One host key is one machine; on it, two named
/// accounts are two servers, and an unnamed one joins the first named.
@visibleForTesting
({Set<String> known, List<List<String>> groups}) groupByHostKey(
  Map<String, ({List<HostKeyId> ids, String? user})> keys,
  Map<String, String> knownHosts,
  Map<String, Spi> servers, {
  Map<String, Node>? nodesById,
  Map<String, route.Credential>? credentialsById,
}) {
  final known = <String>{};
  final byMachine = <String, List<String>>{};
  final hasNodeStore = nodesById == null && getIt.isRegistered<NodeStore>();
  final hasCredStore =
      credentialsById == null && getIt.isRegistered<CredentialStore>();

  Node? lookupNode(String id) =>
      nodesById != null ? nodesById[id] : Stores.node.fetchOne(id);

  route.Credential? lookupCred(String id) {
    if (credentialsById != null) return credentialsById[id];
    if (!hasCredStore) return null;
    return Stores.credential.fetchOne(id);
  }

  bool matchesDirectNode(SshNode node, String? user) {
    if (node.via != null) return false;
    if (nodesById == null &&
        hasNodeStore &&
        PendingRefs.nodeViaOf(Stores.node.db, node.id) != null) {
      return false;
    }
    if (user == null) return true;
    final cred = lookupCred(node.credentialId);
    return cred is route.SshCredential && cred.user == user;
  }

  // Index enabled direct SSH nodes by node ID and by server ID so per-node
  // pins verify fingerprint, direct-route eligibility, and username on the
  // exact pinned node (never mixing route A's pin with route B's username).
  final directNodesById = <String, List<SshNode>>{};
  final directNodesByServerId = <String, List<SshNode>>{};
  if (nodesById != null || hasNodeStore) {
    for (final server in servers.values) {
      if (server.routes.isEmpty) continue;
      if (SpiRouteQuery.isLocalServer(server, nodesById: nodesById)) continue;
      for (final r in server.routes) {
        if (!r.enabled) continue;
        final node = lookupNode(r.nodeId);
        if (node is! SshNode) continue;
        (directNodesById[node.id] ??= []).add(node);
        (directNodesByServerId[server.id] ??= []).add(node);
      }
    }
  }
  final validOwnerIds = <String>{
    ...directNodesById.keys,
    ...directNodesByServerId.keys,
  };

  for (final MapEntry(:key, value: (:ids, :user)) in keys.entries) {
    final matchedOwners = {
      for (final id in ids)
        ...serversWithHostKey(id, knownHosts, validOwnerIds),
    };
    final alreadyKnown = matchedOwners.any((ownerId) {
      final byNode = directNodesById[ownerId];
      if (byNode != null) {
        return byNode.any((n) => matchesDirectNode(n, user));
      }
      final byServer = directNodesByServerId[ownerId];
      return byServer != null &&
          byServer.any((n) => matchesDirectNode(n, user));
    });
    if (alreadyKnown) {
      known.add(key);
      continue;
    }
    final first = ids.first;
    (byMachine['${first.type} ${first.fingerprint}'] ??= []).add(key);
  }

  final groups = <List<String>>[];
  for (final machine in byMachine.values) {
    final byUser = <String, List<String>>{};
    final unnamed = <String>[];
    for (final key in machine) {
      final user = keys[key]!.user;
      user == null ? unnamed.add(key) : (byUser[user] ??= []).add(key);
    }
    final accounts = byUser.values.toList();
    if (accounts.isEmpty) {
      accounts.add(unnamed);
    } else {
      accounts.first.addAll(unnamed);
    }
    groups.addAll(accounts.where((g) => g.length > 1));
  }
  return (known: known, groups: groups);
}

/// What adding [hosts] takes: [add], each host after its hops, none twice
/// and none already in [existing], with every jump pointed at the server that
/// will be there and names made unique; and [ids], where each original id
/// ends up.
///
/// "Already there" is an address a server connects to, its alternate
/// included: a hop at the address merged into another server is that server.
({
  List<SshHostDraft> add,
  Map<String, String> ids,
  Map<String, String> matchedNodeIds,
  Map<String, Map<String, List<String>>> jumpNodeOverrides,
})
planDiscoveredServers(
  Iterable<DiscoveredSshHost> hosts,
  List<Spi> existing, {
  Map<String, Node>? nodesById,
  Map<String, route.Credential>? credentialsById,
}) {
  final ids = <String, String>{};
  final matchedNodeIds = <String, String>{};
  final fresh = <SshHostDraft>[];
  final draftsById = {
    for (final h in hosts) ...{
      h.server.id: h.server,
      for (final v in h.via) v.id: v,
    },
  };
  SshHostDraft? draftOf(String id) => draftsById[id];

  /// Whether [server] reaches [target]'s address, its alternate included.
  bool reaches(
    SshHostDraft server,
    SshHostDraft target, {
    required bool user,
  }) {
    if (DiscoveredSshHost.sameDraftHost(
      target,
      server,
      user: user,
      draftOf: draftOf,
    )) {
      return true;
    }
    final alt = server.alternate;
    return alt != null &&
        alt.host == target.host &&
        alt.port == target.port &&
        DiscoveredSshHost.sameDraftWay(server, target, draftOf: draftOf) &&
        (!user || server.user == target.user);
  }

  void take(SshHostDraft data, {required bool user}) {
    if (ids.containsKey(data.id)) return;
    for (final e in existing) {
      final matchedNodeId = DiscoveredSshHost.matchingRouteNodeId(
        data,
        e,
        user: user,
        draftOf: draftOf,
        nodesById: nodesById,
        credentialsById: credentialsById,
      );
      if (matchedNodeId != null) {
        ids[data.id] = e.id;
        matchedNodeIds[data.id] = matchedNodeId;
        return;
      }
    }
    final freshMatch = fresh.firstWhereOrNull(
      (e) => reaches(e, data, user: user),
    );
    if (freshMatch != null) {
      ids[data.id] = freshMatch.id;
      return;
    }
    ids[data.id] = data.id;
    fresh.add(data);
  }

  // The hosts before their hops, so a hop at a merged-away address finds the
  // server it was merged into.
  for (final h in hosts) {
    take(h.server, user: h.userKnown);
  }
  for (final h in hosts) {
    // Hops come from a file that names their accounts.
    for (final hop in h.via) {
      take(hop, user: true);
    }
  }
  // Each server after the hops it jumps through: a jump must name a server
  // that exists by the time it is added.
  final byId = {for (final data in fresh) data.id: data};
  final ordered = <SshHostDraft>[];
  final placed = <String>{};
  void place(SshHostDraft data, Set<String> visiting) {
    if (placed.contains(data.id) || !visiting.add(data.id)) return;
    for (final id in data.jumpServerIds) {
      if (byId[ids[id] ?? id] case final hop?) place(hop, visiting);
    }
    placed.add(data.id);
    ordered.add(data);
  }

  for (final data in fresh) {
    place(data, {});
  }
  final jumpNodeOverrides = <String, Map<String, List<String>>>{};
  final pointed = <SshHostDraft>[];
  for (final data in ordered) {
    if (data.jumpServerIds.isNotEmpty) {
      final overrides = <String, List<String>>{};
      final mappedJumpIds = <String>[];
      for (final origId in data.jumpServerIds) {
        final resolvedId = ids[origId] ?? origId;
        mappedJumpIds.add(resolvedId);
        if (matchedNodeIds[origId] case final matchedNodeId?) {
          final list = overrides[resolvedId] ??= [];
          if (!list.contains(matchedNodeId)) list.add(matchedNodeId);
        }
      }
      if (overrides.isNotEmpty) {
        jumpNodeOverrides[data.id] = overrides;
      }
      pointed.add(data.withJumps(mappedJumpIds));
    } else {
      pointed.add(data);
    }
  }
  final resolvedBases = ServerDeduplication.resolveNameConflicts(
    [for (final data in pointed) data.spi],
    existingServers: existing,
  );
  return (
    add: [
      for (var i = 0; i < pointed.length; i++)
        pointed[i].withSpi(resolvedBases[i]),
    ],
    ids: ids,
    matchedNodeIds: matchedNodeIds,
    jumpNodeOverrides: jumpNodeOverrides,
  );
}
