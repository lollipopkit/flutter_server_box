part of 'edit.dart';

/// Only permit ipv4 / ipv6 / domain chars (including IPv6 zone identifier like %en0)
final _hostReg = RegExp(r'^[a-zA-Z0-9\.\-_:%;]+$');

/// The BMC account picker's "create a new one" entry.
const _kNewEntity = '\u0000new';

extension _Tags on _ServerEditPageState {
  Future<void> _onEditTags(BuildContext context) {
    return showManagedTagPicker(
      context,
      scope: TagScope.server,
      tags: _tags,
    );
  }

  void _onTagRegistryChanged(TagRegistryState? prev, TagRegistryState next) {
    syncTagSelectionOnRegistryChange(_tags, prev, next);
    final baseline = spi;
    if (baseline == null) return;
    final expectedTags = applyTagRegistryChangeToList(
      baseline.tags,
      prev,
      next,
    );
    if (listEquals(expectedTags, baseline.tags)) return;
    final sortedExpectedTags = expectedTags == null
        ? null
        : (List<String>.of(expectedTags)..sort());
    final current = Stores.server.fetch().firstWhereOrNull(
      (s) => s.id == baseline.id,
    );
    if (current == baseline.copyWith(tags: sortedExpectedTags)) {
      spi = current;
    }
  }
}

extension _Discovery on _ServerEditPageState {
  /// Fills this form in from a discovered host: only what the source knew,
  /// and the name only while it is still empty.
  Future<void> _onTapDiscover() async {
    final found = await pickDiscoveredHost(context);
    if (!mounted || found == null) return;
    final ssh = found.server;
    final cred = ssh.credential;
    final controlPath = ssh.node.controlPath?.trim().selfNotEmptyOrNull;

    final hasJump = found.via.isNotEmpty;
    final proxyCommand = ssh.proxyCommand;
    final tailscaleAccountId = ssh.tailscaleAccountId;

    if (!hasJump &&
        proxyCommand == null &&
        !ssh.isCloudflare &&
        tailscaleAccountId == null &&
        controlPath == null) {
      if (_advancedMode.value) {
        final cur = _routeDraft.value;
        final credId = RouteDraftState.newId();
        final nodeId = RouteDraftState.newId();
        final ownedCreds = Map<String, rc.Credential>.from(
          cur.ownedCredentials,
        )..[credId] = rc.SshCredential(
          id: credId,
          ownerServerId: _serverId,
          user: found.userKnown ? ssh.user : 'root',
          identityFiles: cred.identityFiles,
          identityAgent: cred.identityAgent,
          forwardAgent: cred.forwardAgent,
        );
        final ownedNodes = Map<String, Node>.from(cur.ownedNodes)
          ..[nodeId] = SshNode(
            id: nodeId,
            ownerServerId: _serverId,
            host: ssh.host,
            port: ssh.port,
            credentialId: credId,
            alias: ssh.node.alias,
          );
        _routeDraft.value = cur.copyWith(
          routes: [...cur.routes, ServerRoute(nodeId: nodeId)],
          ownedNodes: ownedNodes,
          ownedCredentials: ownedCreds,
        );
      } else {
        _simpleSshAlias = ssh.node.alias;
        _ipController.text = ssh.host;
        _portController.text = '${ssh.port}';
        if (found.userKnown) _usernameController.text = ssh.user;
        final files = cred.identityFiles;
        if (files.isNotEmpty) {
          _simpleIdentityFiles = List<String>.from(files);
          _keyPath.value = files.first;
          _useKeyAuth.value = true;
        }
        if (cred.identityAgent case final agent?) {
          _simpleHiddenIdentityAgent = agent;
          _useAgent.value = true;
          _identityAgentCtrl.text = agent == rc.SshCredential.authSock ? '' : agent;
        }
        if (cred.forwardAgent) _forwardAgent.value = true;
      }
      if (_nameController.text.isEmpty) {
        _nameController.text = found.server.name;
      }
      return;
    }

    final baseDraft = _advancedMode.value
        ? _routeDraft.value
        : _materializeSimpleDraftLenient();
    String? viaNodeId;
    final ownedNodes = Map<String, Node>.from(baseDraft.ownedNodes);
    final ownedCreds = Map<String, rc.Credential>.from(
      baseDraft.ownedCredentials,
    );
    final pendingTs = Map<String, TailscaleNode>.from(
      baseDraft.pendingTailscaleNodes,
    );

    if (hasJump) {
      final notifier = ref.read(serversProvider.notifier);
      final plan = planDiscoveredServers([
        found,
      ], ref.read(serversProvider).servers.values.toList());
      final resolvedJumpPairs = [
        for (final origId in ssh.jumpServerIds)
          (
            origId: origId,
            serverId: plan.ids[origId] ?? origId,
            matchedNodeId: plan.matchedNodeIds[origId],
          ),
      ];
      final plannedAddById = {
        for (final hop in plan.add)
          if (hop.id != found.server.id) hop.id: hop,
      };
      // Verify every referenced jump hop can produce an enabled SSH node
      // before persisting any newly planned jump servers.
      for (final jump in resolvedJumpPairs) {
        final planned = plannedAddById[jump.serverId];
        if (planned != null) {
          if (planned.host.trim().isEmpty) {
            if (mounted) {
              Toast.error(libL10n.fail, body: l10n.routeErrMissingNode);
            }
            return;
          }
          continue;
        }
        final existingJump = Stores.server.fetchOne(jump.serverId);
        final hasEnabledSsh = jump.matchedNodeId != null
            ? (existingJump?.routes.any(
                    (r) =>
                        r.enabled &&
                        r.nodeId == jump.matchedNodeId &&
                        Stores.node.fetchOneRaw(r.nodeId) is SshNode,
                  ) ??
                  false)
            : (existingJump?.routes.any(
                    (r) =>
                        r.enabled &&
                        Stores.node.fetchOneRaw(r.nodeId) is SshNode,
                  ) ??
                  false);
        if (!hasEnabledSsh) {
          if (mounted) {
            Toast.error(libL10n.fail, body: l10n.routeErrMissingNode);
          }
          return;
        }
      }
      try {
        for (final hop in plan.add) {
          if (hop.id == found.server.id) continue;
          final ({
            Spi spi,
            List<Node> nodes,
            List<rc.Credential> credentials,
            List<TailscaleNode> sharedTailscaleNodes,
          }) server;
          try {
            server = discoveredServer(
              hop,
              resolvedJumpNodes: plan.jumpNodeOverrides[hop.id],
            );
          } on StateError {
            if (mounted) {
              Toast.error(libL10n.fail, body: l10n.routeErrMissingNode);
            }
            return;
          }
          await notifier.save(
            null,
            server.spi,
            ownedCredentials: server.credentials,
            ownedNodes: server.nodes,
            pendingTailscaleNodes: {
              for (final n in server.sharedTailscaleNodes) n.id: n,
            },
          );
        }
      } catch (e, s) {
        if (mounted) context.showErrSheet(e, s);
        return;
      }
      String? prevVia;
      for (final jump in resolvedJumpPairs) {
        final jumpServer = Stores.server.fetchOne(jump.serverId);
        final jumpNodeId =
            jump.matchedNodeId ??
            jumpServer?.routes
                .where((r) => r.enabled)
                .map((r) => r.nodeId)
                .firstWhereOrNull(
                  (nid) => Stores.node.fetchOneRaw(nid) is SshNode,
                );
        final jumpNode = jumpNodeId == null
            ? null
            : Stores.node.fetchOneRaw(jumpNodeId);
        if (jumpNode is! SshNode) {
          if (mounted) {
            Toast.error(libL10n.fail, body: l10n.routeErrMissingNode);
          }
          return;
        }
        if (prevVia == null || jumpNode.via == prevVia) {
          prevVia = jumpNode.id;
        } else {
          // Chain multi-hop ProxyJump (e.g. `ProxyJump hop1,hop2`): clone hop2
          // as an owned intermediate hop routed via hop1, cloning its owned
          // credential too so ownership rules remain valid.
          var hopCredId = jumpNode.credentialId;
          final hopCred = Stores.credential.fetchOneRaw(hopCredId);
          if (hopCred != null && hopCred.isOwned) {
            final clonedCredId = RouteDraftState.newId();
            ownedCreds[clonedCredId] = hopCred
                .withId(clonedCredId)
                .withOwnership(name: null, ownerServerId: _serverId);
            hopCredId = clonedCredId;
          }
          final clonedNodeId = RouteDraftState.newId();
          ownedNodes[clonedNodeId] = SshNode(
            id: clonedNodeId,
            ownerServerId: _serverId,
            host: jumpNode.host,
            port: jumpNode.port,
            credentialId: hopCredId,
            via: prevVia,
            legacyAlgorithms: jumpNode.legacyAlgorithms,
            alias:
                jumpNode.normalizedAlias ??
                SshNode.normalizeAlias(jumpServer?.name) ??
                SshNode.normalizeAlias(jumpNode.name),
          );
          prevVia = clonedNodeId;
        }
      }
      viaNodeId = prevVia;
    } else if (tailscaleAccountId case final tsId?) {
      final tsAcc = Stores.tailscaleAccount.fetchOne(tsId);
      if (tsAcc != null) {
        viaNodeId = _stageTailscaleHop(
          tsAcc.id,
          accountName: tsAcc.name,
          pendingTs: pendingTs,
        );
      } else {
        // Keep the missing hop visible in Advanced mode instead of silently
        // falling back to direct SSH.
        viaNodeId = RouteIds.tailscaleNode(tsId);
        Toast.warn(l10n.routeErrMissingTailscale);
      }
    } else if (proxyCommand != null) {
      final cmdId = RouteDraftState.newId();
      ownedNodes[cmdId] = CommandNode(
        id: cmdId,
        ownerServerId: _serverId,
        command: proxyCommand,
      );
      viaNodeId = cmdId;
    } else if (ssh.isCloudflare) {
      final cfId = RouteDraftState.newId();
      ownedNodes[cfId] = CloudflareNode(id: cfId, ownerServerId: _serverId);
      viaNodeId = cfId;
    }

    final credId = RouteDraftState.newId();
    final nodeId = RouteDraftState.newId();
    ownedCreds[credId] = rc.SshCredential(
      id: credId,
      ownerServerId: _serverId,
      user: found.userKnown ? ssh.user : 'root',
      identityFiles: cred.identityFiles,
      identityAgent: cred.identityAgent,
      forwardAgent: cred.forwardAgent,
    );
    ownedNodes[nodeId] = SshNode(
      id: nodeId,
      ownerServerId: _serverId,
      host: ssh.host,
      port: ssh.port,
      credentialId: credId,
      via: viaNodeId,
      controlPath: viaNodeId == null ? controlPath : null,
      alias: ssh.node.alias,
    );
    _commitAdvancedDraft(
      baseDraft.copyWith(
        routes: [...baseDraft.routes, ServerRoute(nodeId: nodeId)],
        ownedNodes: ownedNodes,
        ownedCredentials: ownedCreds,
        pendingTailscaleNodes: pendingTs,
      ),
    );
    if (_nameController.text.isEmpty) {
      _nameController.text = found.server.name;
    }
  }

  /// Resolves an existing shared [TailscaleNode] for [accountId], or stages a
  /// pending one in [pendingTs] so nothing is written to SQLite until Save.
  String _stageTailscaleHop(
    String accountId, {
    required String accountName,
    required Map<String, TailscaleNode> pendingTs,
  }) {
    final derivedId = RouteIds.tailscaleNode(accountId);
    final existingById = Stores.node.fetchOneRaw(derivedId);
    if (existingById is TailscaleNode &&
        existingById.isShared &&
        existingById.accountId == accountId) {
      return existingById.id;
    }
    final existingByAccount = Stores.node
        .fetchShared(kind: NodeKind.tailscale)
        .firstWhereOrNull(
          (n) => n is TailscaleNode && n.accountId == accountId,
        );
    if (existingByAccount != null) {
      return existingByAccount.id;
    }
    final occupied = <String, Node>{
      for (final n in Stores.node.fetch()) n.id: n,
      ...pendingTs,
    };
    final stagedId = RouteDraftState.uniquePendingTailscaleAlias(
      accountId,
      occupied,
    );
    pendingTs[stagedId] = TailscaleNode(
      id: stagedId,
      name: accountName,
      accountId: accountId,
    );
    return stagedId;
  }

  void _initWithDraft(ServerDraft draft, {String? tailscaleAccountId}) {
    _nameController.text = draft.name ?? draft.host ?? '';
    final tsId = tailscaleAccountId?.trim();
    if (tsId != null && tsId.isNotEmpty) {
      final tsAcc = Stores.tailscaleAccount.fetchOne(tsId);
      final pendingTs = <String, TailscaleNode>{};
      final String viaId;
      if (tsAcc != null) {
        viaId = _stageTailscaleHop(
          tsAcc.id,
          accountName: tsAcc.name,
          pendingTs: pendingTs,
        );
      } else {
        // Never silently downgrade a requested Tailscale draft to direct SSH:
        // keep the missing hop visible in Advanced mode so the user picks a
        // replacement or explicitly switches to Direct.
        viaId = RouteIds.tailscaleNode(tsId);
        Toast.warn(l10n.routeErrMissingTailscale);
      }
      final credId = RouteDraftState.newId();
      final nodeId = RouteDraftState.newId();
      _routeDraft.value = RouteDraftState(
        routes: [ServerRoute(nodeId: nodeId)],
        ownedCredentials: {
          credId: rc.SshCredential(
            id: credId,
            ownerServerId: _serverId,
            user: draft.user?.selfNotEmptyOrNull ?? 'root',
          ),
        },
        ownedNodes: {
          nodeId: SshNode(
            id: nodeId,
            ownerServerId: _serverId,
            host: draft.host?.trim() ?? '',
            port: draft.port ?? 22,
            credentialId: credId,
            via: viaId,
          ),
        },
        pendingTailscaleNodes: pendingTs,
      );
      _advancedMode.value = true;
      return;
    }
    if (draft.host case final host?) _ipController.text = host;
    if (draft.port case final port?) _portController.text = '$port';
    if (draft.user case final user?) _usernameController.text = user;
  }
}

extension _Actions on _ServerEditPageState {
  String? get _identityAgent {
    if (!sshAgentSupported) return _simpleHiddenIdentityAgent;
    if (!_useAgent.value) return null;
    return _identityAgentCtrl.text.trim().selfNotEmptyOrNull ??
        rc.SshCredential.authSock;
  }

  Iterable<ShellCmdType> get _diskInfoCmdTypes => const [
    StatusCmdType.disk,
    BSDStatusCmdType.disk,
    WindowsStatusCmdType.disk,
  ];

  Iterable<ShellCmdType> get _diskHealthCmdTypes => const [
    StatusCmdType.diskSmart,
    BSDStatusCmdType.diskSmart,
    WindowsStatusCmdType.diskSmart,
  ];

  void _refreshStoredSudoPasswordState() {
    if (!mounted) return;
    _pendingSudoPassword ??= SudoPassword.saved(_serverId);
    _hasStoredSudoPassword.value =
        _pendingSudoPassword != null && _pendingSudoPassword!.isNotEmpty;
  }

  Future<bool> Function() _revealStored(TextEditingController ctrl) =>
      () async {
        if (!_storedSecrets.contains(ctrl)) return true;
        return AppAuth.confirm();
      };

  void _setPendingSudoPassword(String? value) {
    _pendingSudoPassword = value;
    _sudoPasswordDirty = true;
    _hasStoredSudoPassword.value = value != null && value.isNotEmpty;
  }

  bool get _hasAnySshConfigured {
    if (!_advancedMode.value) return _useSsh.value && !_local.value;
    final storeNodes = {for (final n in Stores.node.fetch()) n.id: n};
    final storeCreds = {for (final c in Stores.credential.fetch()) c.id: c};
    final draft = _routeDraft.value;
    final merged = draft.mergedMaps(
      serverId: _serverId,
      storeNodes: storeNodes,
      storeCreds: storeCreds,
    );
    return draft.primarySshCredential(
          allNodes: merged.nodesById,
          allCreds: merged.credsById,
        ) !=
        null;
  }

  /// Whether any SSH route (enabled or disabled) provides a credential for PVE
  /// password login, matching `PveBackend.of`.
  bool get _hasPveSshCredential {
    if (!_advancedMode.value) {
      return !_local.value && _ipController.text.trim().isNotEmpty;
    }
    final storeNodes = {for (final n in Stores.node.fetch()) n.id: n};
    final storeCreds = {for (final c in Stores.credential.fetch()) c.id: c};
    final draft = _routeDraft.value;
    final merged = draft.mergedMaps(
      serverId: _serverId,
      storeNodes: storeNodes,
      storeCreds: storeCreds,
    );
    return draft.primarySshCredential(
          allNodes: merged.nodesById,
          allCreds: merged.credsById,
          includeDisabled: true,
        ) !=
        null;
  }

  bool get _isMoshBlockedByRoute {
    if (!_advancedMode.value) return _local.value || !_useSsh.value;
    final storeNodes = {for (final n in Stores.node.fetch()) n.id: n};
    return !_routeDraft.value.hasDirectSshRoute(storeNodes);
  }

  /// Extracts and verifies a Tailcat `tc...` address from [raw] when Tailcat
  /// is available on this platform, returning `null` otherwise.
  String? _verifiedTailcatAddress(String raw) {
    if (!_tailcatAvailable) return null;
    final parsed = TailcatAddress.extractFromQr(raw);
    if (parsed == null) return null;
    if (!TailscaleManager.shared.verifyTailcatAddressIfAvailable(parsed)) {
      return null;
    }
    return parsed;
  }

  /// Validates Simple-mode SSH port and Monitor URL before materializing into
  /// Advanced mode so malformed or schemeless fields are never silently dropped.
  bool _validateSimpleBeforeAdvanced({bool allowSchemelessMonitor = false}) {
    if (!_local.value && _useSsh.value) {
      final rawPort = _portController.text.trim();
      if (rawPort.isNotEmpty) {
        final parsed = int.tryParse(rawPort);
        if (parsed == null || parsed < 1 || parsed > 65535) {
          Toast.show('${libL10n.invalid}: ${libL10n.port}');
          return false;
        }
      }
    }
    if (!_local.value && _useMonitorHttp.value) {
      final rawUrl = _monitor.addrCtrl.text.trim();
      if (rawUrl.isNotEmpty) {
        final uri = allowSchemelessMonitor
            ? parseMonitorCandidateUri(rawUrl)
            : Uri.tryParse(rawUrl);
        if (uri == null ||
            (uri.scheme != 'http' && uri.scheme != 'https') ||
            uri.host.isEmpty) {
          Toast.show(libL10n.invalidUrl);
          return false;
        }
      }
    }
    return true;
  }

  /// Switches between Simple and Advanced route editing modes.
  void _switchMode(bool toAdvanced) {
    if (toAdvanced == _advancedMode.value) return;
    final storeNodes = {for (final n in Stores.node.fetch()) n.id: n};
    final storeCreds = {for (final c in Stores.credential.fetch()) c.id: c};

    if (toAdvanced) {
      if (!_validateSimpleBeforeAdvanced()) return;
      _commitAdvancedDraft(_materializeSimpleDraftLenient());
      return;
    }

    final draft = _routeDraft.value;
    _clearedPendingViaNodeIds.addAll(draft.clearedPendingViaNodeIds);
    final merged = draft.mergedMaps(
      serverId: _serverId,
      storeNodes: storeNodes,
      storeCreds: storeCreds,
    );
    if (!RouteDraftState.isSimple(
      serverId: _serverId,
      routes: draft.routes,
      dialMode: draft.dialMode,
      allNodes: merged.nodesById,
      allCreds: merged.credsById,
    )) {
      Toast.info(l10n.routeEditorAdvanced);
      return;
    }
    _hydrateSimpleFromDraft(
      draft,
      allNodes: merged.nodesById,
      allCreds: merged.credsById,
    );
    _advancedMode.value = false;
  }

  String? _currentCloudflareTargetHost() {
    final text = _ipController.text;
    return parseCloudflaredCommand(text)?.host ??
        normalizeCloudflareProbeHost(text);
  }

  void _onSshHostChanged() {
    final current = _currentCloudflareTargetHost();
    if (_cfVerifiedApp.value case final verified? when verified.host != current) {
      _cfVerifiedApp.value = null;
    }
    if (_cfProbing.value && _cfProbingHost != current) {
      _cancelSimpleCloudflareProbe();
    }
    final dismissed = _dismissedSshHintKey.value;
    if (dismissed != null) {
      final hint = detectSshHostHint(
        _ipController.text,
        verifiedCloudflare: _cfVerifiedApp.value,
        tailcatAvailable: _tailcatAvailable,
        verifyTailcatAddress:
            TailscaleManager.shared.verifyTailcatAddressIfAvailable,
      );
      if (hint?.key != dismissed) {
        _dismissedSshHintKey.value = null;
      }
    }
  }

  void _onMonitorAddrChanged() {
    final dismissed = _dismissedMonHintKey.value;
    if (dismissed != null) {
      final hint = detectMonitorUrlHint(_monitor.addrCtrl.text);
      if (hint?.key != dismissed) {
        _dismissedMonHintKey.value = null;
      }
    }
  }

  void _cancelSimpleCloudflareProbe() {
    _cfProbeSeq++;
    _cfProbingHost = null;
    if (_cfProbing.value) _cfProbing.value = false;
  }

  Future<void> _probeSimpleCloudflareHost(String rawHost) async {
    if (_cfProbing.value) return;
    final cmdHost = parseCloudflaredCommand(rawHost)?.host;
    final host = cmdHost ?? normalizeCloudflareProbeHost(rawHost);
    if (host == null || !isPublicCloudflareProbeHost(host)) return;

    final seq = ++_cfProbeSeq;
    _cfProbingHost = host;
    _cfProbing.value = true;
    try {
      final discover =
          ServerEditPage.cloudflareDiscoverOverride ??
          CloudflareAccessManager.shared.discover;
      final app = await discover(host);
      if (!mounted ||
          seq != _cfProbeSeq ||
          _advancedMode.value ||
          _local.value ||
          !_useSsh.value) {
        return;
      }
      if (app != null) {
        final authDomain = app.authDomain.trim().toLowerCase();
        _cfVerifiedApp.value = (
          host: host,
          authDomain: authDomain.isNotEmpty ? authDomain : host,
        );
        _dismissedSshHintKey.value = null;
      } else {
        Toast.info(l10n.cloudflareNoPolicy);
      }
    } on CloudflareAccessErr catch (e) {
      if (!mounted ||
          seq != _cfProbeSeq ||
          _advancedMode.value ||
          _local.value ||
          !_useSsh.value) {
        return;
      }
      Toast.error(e.messageWithDetail);
    } catch (e, s) {
      Loggers.app.warning('Simple host Cloudflare probe failed', e, s);
      if (!mounted ||
          seq != _cfProbeSeq ||
          _advancedMode.value ||
          _local.value ||
          !_useSsh.value) {
        return;
      }
      Toast.error(libL10n.fail);
    } finally {
      if (mounted && seq == _cfProbeSeq) {
        _cfProbingHost = null;
        _cfProbing.value = false;
      }
    }
  }

  void _ensureMonitorUrlScheme() {
    final trimmed = _monitor.addrCtrl.text.trim();
    if (trimmed.isEmpty || trimmed.contains('://')) return;
    final uri = parseMonitorCandidateUri(trimmed);
    if (uri != null) {
      _monitor.addrCtrl.text = uri.toString();
    }
  }

  /// Commits a materialized Simple -> Advanced [draft] and only then clears any
  /// pasted Tailcat capability token from `_ipController`, so aborted callers
  /// (such as a failing SSH discovery jump save) never lose the pasted token.
  void _commitAdvancedDraft(RouteDraftState draft) {
    _cancelSimpleCloudflareProbe();
    if (_verifiedTailcatAddress(_ipController.text) != null &&
        draft.ownedNodes.values.any((n) => n is TailcatNode)) {
      _ipController.text = TailcatNode.displayHost;
    }
    _routeDraft.value = draft;
    _advancedMode.value = true;
  }

  Future<void> _applySimpleHostHint(
    SimpleHostHint hint, {
    required bool forMonitor,
  }) async {
    if (!_validateSimpleBeforeAdvanced(allowSchemelessMonitor: forMonitor)) {
      return;
    }

    switch (hint.kind) {
      case SimpleHostHintKind.tailscale:
        final accounts = ref.read(tailscaleAccountProvider).accounts;
        if (accounts.isEmpty) {
          if (forMonitor) {
            _ensureMonitorUrlScheme();
          } else {
            _ipController.text = SshProxy.stripBrackets(_ipController.text);
          }
          _commitAdvancedDraft(_materializeSimpleDraftLenient());
          return;
        }
        final TailscaleAccount selected;
        if (accounts.length == 1) {
          selected = accounts.first;
        } else {
          final picked = await context.showPickSheet<TailscaleAccount>(
            title: l10n.tailscaleAccount,
            items: accounts,
            display: (a) => a.name,
            multi: false,
            clearable: false,
          );
          if (picked == null || picked.isEmpty || !mounted) return;
          selected = picked.first;
        }
        if (forMonitor) {
          _ensureMonitorUrlScheme();
        } else {
          _ipController.text = SshProxy.stripBrackets(_ipController.text);
        }
        final pendingTs = <String, TailscaleNode>{};
        final viaId = _stageTailscaleHop(
          selected.id,
          accountName: selected.name,
          pendingTs: pendingTs,
        );
        final base = _materializeSimpleDraftLenient();
        final ownedNodes = Map<String, Node>.from(base.ownedNodes);
        final targetId = forMonitor ? _simpleMonitorNodeId : _simpleSshNodeId;
        if (targetId != null) {
          final current = ownedNodes[targetId];
          if (forMonitor && current is MonitorNode) {
            ownedNodes[targetId] = current.copyWith(via: () => viaId);
          } else if (!forMonitor && current is SshNode) {
            ownedNodes[targetId] = current.copyWith(
              host: SshProxy.stripBrackets(current.host),
              via: () => viaId,
            );
          }
        }
        _commitAdvancedDraft(
          base.copyWith(
            ownedNodes: ownedNodes,
            pendingTailscaleNodes: {
              ...base.pendingTailscaleNodes,
              ...pendingTs,
            },
          ),
        );

      case SimpleHostHintKind.cloudflare:
        final cleanHost = hint.isCommand
            ? (hint.extractedHost ?? '')
            : hint.host;
        _cancelSimpleCloudflareProbe();
        _ipController.text = cleanHost;
        final base = _materializeSimpleDraftLenient();
        final ownedNodes = Map<String, Node>.from(base.ownedNodes);
        final ownedCreds = Map<String, rc.Credential>.from(
          base.ownedCredentials,
        );
        final routes = List<ServerRoute>.from(base.routes);
        final cfId = RouteDraftState.newId();
        ownedNodes[cfId] = CloudflareNode(id: cfId, ownerServerId: _serverId);
        final existingSshId = _simpleSshNodeId;
        if (existingSshId != null && ownedNodes[existingSshId] is SshNode) {
          ownedNodes[existingSshId] = (ownedNodes[existingSshId]! as SshNode)
              .copyWith(host: cleanHost, via: () => cfId);
        } else {
          final cid = _simpleSshCredId ??= RouteDraftState.newId();
          final nid = _simpleSshNodeId ??= RouteDraftState.newId();
          final port = (int.tryParse(_portController.text.trim()) ?? 22).clamp(
            1,
            65535,
          );
          ownedCreds[cid] = _buildSimpleSshCredential(cid);
          ownedNodes[nid] = SshNode(
            id: nid,
            ownerServerId: _serverId,
            host: cleanHost,
            port: port,
            credentialId: cid,
            via: cfId,
            alias: _simpleSshAlias,
          );
          final sshRoute = ServerRoute(
            nodeId: nid,
            enabled: !_local.value && _useSsh.value,
          );
          if (!_preferMonitorHttp.value) {
            final insertAt = _local.value ? 1 : 0;
            routes.insert(insertAt.clamp(0, routes.length), sshRoute);
          } else {
            routes.add(sshRoute);
          }
        }
        _commitAdvancedDraft(
          base.copyWith(
            routes: routes,
            ownedNodes: ownedNodes,
            ownedCredentials: ownedCreds,
          ),
        );

      case SimpleHostHintKind.tailcat:
        final tcAddr = hint.tailcatAddress;
        if (tcAddr == null || tcAddr.isEmpty) return;
        _commitAdvancedDraft(_materializeSimpleDraftLenient());
    }
  }

  rc.SshCredential _buildSimpleSshCredential(String cid) {
    final user = _usernameController.text.trim().selfNotEmptyOrNull ?? 'root';
    return rc.SshCredential(
      id: cid,
      ownerServerId: _serverId,
      user: user,
      pwd: _passwordController.text.selfNotEmptyOrNull,
      keyIds: _useKeyAuth.value ? _keyIds.value : const [],
      identityFiles:
          _useKeyAuth.value && _keyIds.value.isEmpty && _keyPath.value != null
          ? _simpleIdentityFiles
          : const [],
      identityAgent: _identityAgent,
      forwardAgent: sshAgentSupported
          ? (_useAgent.value ? _forwardAgent.value : false)
          : _forwardAgent.value,
    );
  }

  /// Builds a [RouteDraftState] from the Simple form without rejecting
  /// half-typed fields, used when switching Simple -> Advanced.
  RouteDraftState _materializeSimpleDraftLenient() {
    final ownedNodes = <String, Node>{};
    final ownedCreds = <String, rc.Credential>{};
    final routes = <ServerRoute>[];

    final isLocal = _local.value;
    if (isLocal) {
      final lid = _simpleLocalNodeId ??= RouteDraftState.newId();
      ownedNodes[lid] = LocalNode(id: lid, ownerServerId: _serverId);
      routes.add(ServerRoute(nodeId: lid));
    }

    for (final method in _methodOrder) {
      switch (method) {
        case _Method.ssh:
          final host = _ipController.text.trim();
          if (host.isEmpty) continue;
          final port = int.tryParse(_portController.text.trim()) ?? 22;
          final cid = _simpleSshCredId ??= RouteDraftState.newId();
          final nid = _simpleSshNodeId ??= RouteDraftState.newId();
          ownedCreds[cid] = _buildSimpleSshCredential(cid);
          final tcAddr = _verifiedTailcatAddress(host);
          String? viaId;
          var effectiveHost = host;
          if (tcAddr != null) {
            final tcId = RouteDraftState.newId();
            ownedNodes[tcId] = TailcatNode(
              id: tcId,
              ownerServerId: _serverId,
              address: tcAddr,
            );
            viaId = tcId;
            effectiveHost = TailcatNode.displayHost;
          }
          ownedNodes[nid] = SshNode(
            id: nid,
            ownerServerId: _serverId,
            host: effectiveHost,
            port: port.clamp(1, 65535),
            credentialId: cid,
            via: viaId,
            alias: _simpleSshAlias,
          );
          routes.add(
            ServerRoute(nodeId: nid, enabled: !isLocal && _useSsh.value),
          );
        case _Method.monitorHttp:
          final raw = _monitor.addrCtrl.text.trim();
          final uri = Uri.tryParse(raw);
          if (uri == null ||
              (uri.scheme != 'http' && uri.scheme != 'https') ||
              uri.host.isEmpty) {
            continue;
          }
          final cid = _simpleMonitorCredId ??= RouteDraftState.newId();
          final nid = _simpleMonitorNodeId ??= RouteDraftState.newId();
          ownedCreds[cid] = rc.MonitorCredential(
            id: cid,
            ownerServerId: _serverId,
            pwd: _monitor.pwdCtrl.text.selfNotEmptyOrNull,
          );
          ownedNodes[nid] = MonitorNode(
            id: nid,
            ownerServerId: _serverId,
            url: uri,
            credentialId: cid,
            certSha256: _monitor.pinnedCertForCurrentAddr,
            allowInsecure: _monitor.allowInsecure.value,
          );
          routes.add(
            ServerRoute(
              nodeId: nid,
              enabled: !isLocal && _useMonitorHttp.value,
            ),
          );
      }
    }
    return RouteDraftState(
      routes: routes,
      ownedNodes: ownedNodes,
      ownedCredentials: ownedCreds,
      clearedPendingViaNodeIds: Set<String>.of(_clearedPendingViaNodeIds),
    );
  }

  /// Hydrates Simple form controllers from a simple [RouteDraftState].
  void _hydrateSimpleFromDraft(
    RouteDraftState draft, {
    required Map<String, Node> allNodes,
    required Map<String, rc.Credential> allCreds,
  }) {
    _local.value = false;
    _useSsh.value = false;
    _useMonitorHttp.value = false;
    _preferMonitorHttp.value = false;
    _simpleSshNodeId = null;
    _simpleSshCredId = null;
    _simpleSshAlias = null;
    _simpleMonitorNodeId = null;
    _simpleMonitorCredId = null;
    _simpleLocalNodeId = null;

    var sawSsh = false;
    var sawMonitor = false;

    for (final r in draft.routes) {
      final node = allNodes[r.nodeId];
      switch (node) {
        case LocalNode():
          if (r.enabled) {
            _local.value = true;
            _simpleLocalNodeId = node.id;
          }
        case SshNode():
          sawSsh = true;
          _useSsh.value = r.enabled;
          _simpleSshNodeId = node.id;
          _simpleSshCredId = node.credentialId;
          _simpleSshAlias = node.alias;
          _ipController.text = node.host;
          _portController.text = '${node.port}';
          final cred = allCreds[node.credentialId];
          if (cred is rc.SshCredential) {
            _usernameController.text = cred.user;
            _passwordController.text = cred.pwd ?? '';
            if (cred.pwd != null &&
                cred.pwd!.isNotEmpty &&
                _persistedCredIdsWithPwd.contains(cred.id)) {
              _storedSecrets.add(_passwordController);
            } else {
              _storedSecrets.remove(_passwordController);
            }
            final liveIds = {
              for (final k in ref.read(privateKeyProvider).keys) k.id,
            };
            final validKeyIds = [
              for (final id in cred.keyIds)
                if (liveIds.contains(id)) id,
            ];
            _keyIds.value = validKeyIds;
            _simpleIdentityFiles = List<String>.from(cred.identityFiles);
            _keyPath.value = cred.identityFiles.firstOrNull;
            _useKeyAuth.value =
                validKeyIds.isNotEmpty || cred.identityFiles.isNotEmpty;
            _simpleHiddenIdentityAgent = cred.identityAgent;
            _useAgent.value = cred.identityAgent != null;
            _forwardAgent.value = cred.forwardAgent;
            _identityAgentCtrl.text = switch (cred.identityAgent) {
              null || rc.SshCredential.authSock => '',
              final agent => agent,
            };
          }
        case MonitorNode():
          if (!sawSsh) _preferMonitorHttp.value = true;
          sawMonitor = true;
          _useMonitorHttp.value = r.enabled;
          _simpleMonitorNodeId = node.id;
          _simpleMonitorCredId = node.credentialId;
          final cred = allCreds[node.credentialId];
          _monitor.initFromNode(
            node,
            cred is rc.MonitorCredential ? cred : null,
          );
          if (cred is rc.MonitorCredential &&
              cred.pwd != null &&
              cred.pwd!.isNotEmpty &&
              _persistedCredIdsWithPwd.contains(cred.id)) {
            _storedSecrets.add(_monitor.pwdCtrl);
          } else {
            _storedSecrets.remove(_monitor.pwdCtrl);
          }
        default:
          break;
      }
    }

    if (!sawSsh) {
      _ipController.clear();
      _portController.text = '22';
      _usernameController.clear();
      _passwordController.clear();
      _storedSecrets.remove(_passwordController);
      _keyIds.value = const [];
      _simpleIdentityFiles = const [];
      _keyPath.value = null;
      _useKeyAuth.value = false;
      _simpleHiddenIdentityAgent = null;
      _useAgent.value = false;
      _forwardAgent.value = false;
      _identityAgentCtrl.clear();
    }
    if (!sawMonitor) {
      _storedSecrets.remove(_monitor.pwdCtrl);
    }

    if (!sawSsh && !sawMonitor && !_local.value) {
      _useSsh.value = true;
    }
  }

  /// Opens the "Through a server" hop picker to replace a Tailscale hop that
  /// triggered a `tailscaleTargetNotInPeers` warning.
  Future<void> _switchNodeHopThroughServer(String carriedNodeId) async {
    if (!_advancedMode.value) {
      _switchMode(true);
    }
    final current = _routeDraft.value.ownedNodes[carriedNodeId];
    if (current == null) return;
    final pickedVia = await pickThroughServerHopSheet(
      context,
      ref,
      excludeServerId: _serverId,
      currentViaId: current.via,
    );
    if (pickedVia == null || !mounted) return;
    final updated = switch (current) {
      SshNode n => n.copyWith(via: () => pickedVia, controlPath: () => null),
      MonitorNode n => MonitorNode(
        id: n.id,
        ownerServerId: n.ownerServerId,
        url: n.url,
        credentialId: n.credentialId,
        certSha256: n.certSha256,
        allowInsecure: n.allowInsecure,
        via: pickedVia,
      ),
      ProxyNode n => ProxyNode(
        id: n.id,
        ownerServerId: n.ownerServerId,
        type: n.type,
        host: n.host,
        port: n.port,
        credentialId: n.credentialId,
        via: pickedVia,
      ),
      _ => current,
    };
    final storeNodes = {for (final n in Stores.node.fetch()) n.id: n};
    _routeDraft.value = _routeDraft.value
        .copyWith(ownedNodes: {..._routeDraft.value.ownedNodes, updated.id: updated})
        .pruned(storeNodes);
  }

  Future<void> _onTapBmcAccount() async {
    final creds = ref.read(bmcCredentialProvider).creds;
    final current = _bmc.credId.value;
    final picked = await context.showPickSheet<String>(
      title: l10n.bmcAccount,
      items: [...creds.map((e) => e.id), _kNewEntity],
      display: (id) {
        if (id == _kNewEntity) return '+ ${libL10n.add}';
        final cred = creds.firstWhereOrNull((e) => e.id == id);
        return cred == null ? id : '${cred.name} (${cred.user})';
      },
      multi: false,
      initial: current == null ? null : [current],
      clearable: true,
    );
    if (picked == null || !mounted) return;

    final choice = picked.firstOrNull;
    if (choice != _kNewEntity) {
      _bmc.credId.value = choice;
      return;
    }
    final created = await BmcCredentialEditPage.route.go(context);
    if (!mounted) return;
    if (created is BmcCredential) _bmc.credId.value = created.id;
  }

  Future<void> _onTapBmcCert() async {
    final addr = _bmc.addrCtrl.text.trim();
    final cfg = BmcCfg(addr: addr);
    final uri = cfg.uri;
    final port = cfg.port;
    if (uri == null || port == null) {
      Toast.error(libL10n.fail, body: l10n.bmcAddrInvalid);
      return;
    }
    final pin = await _reviewCert(
      uri.host,
      port,
      pinned: _bmc.pinnedCertForCurrentAddr,
    );
    if (pin != null) {
      _bmc.setPinnedCert(addr: addr, pin: pin);
    }
  }

  Future<void> _onTapMonitorCert() async {
    final addr = _monitor.tlsAddr ?? _monitor.addrCtrl.text.trim();
    final uri = Uri.tryParse(addr);
    if (uri == null || uri.host.isEmpty || !uri.isScheme('https')) {
      Toast.error(libL10n.fail, body: l10n.monitorHttpsRequired);
      return;
    }
    bool routeChanged() =>
        !mounted || (_monitor.tlsAddr ?? _monitor.addrCtrl.text.trim()) != addr;
    final pin = await _reviewCert(
      uri.host,
      uri.port,
      pinned: _monitor.pinnedCertForCurrentAddr,
      isStale: routeChanged,
    );
    if (pin == null || routeChanged()) return;
    _monitor.setPinnedCert(addr: addr, pin: pin);
  }

  Future<String?> _reviewCert(
    String host,
    int port, {
    String? pinned,
    bool Function()? isStale,
  }) => reviewServerTlsCert(
    context,
    host: host,
    port: port,
    pinned: pinned,
    isStale: isStale,
  );

  Future<void> _onTapForgetPveCert() async {
    final ok = await context.showSheet<bool>(
      title: l10n.pveCertForget,
      child: Text(l10n.pveCertForgetTip),
      actions: Btnx.cancelRedOk,
    );
    if (ok != true || !mounted) return;
    _pve.forgetCert();
  }

  Future<void> _onTapSudoPassword() async {
    final controller = TextEditingController();
    controller.text = _pendingSudoPassword ?? '';
    final stored = !_sudoPasswordDirty && controller.text.isNotEmpty;
    if (!mounted) return;

    await context.showSheet(
      title: libL10n.sudoPwdTitle(libL10n.pwd),
      child: DisposeWith(
        notifiers: [controller],
        child: Input(
          controller: controller,
          type: TextInputType.visiblePassword,
          obscureText: true,
          onReveal: stored ? AppAuth.confirm : null,
          label: libL10n.pwd,
          icon: Icons.password,
          suggestion: false,
          onSubmitted: (_) async => await _saveSudoPassword(controller.text),
        ),
      ),
      actions: [
        if (_hasStoredSudoPassword.value == true)
          TextButton(
            onPressed: () async {
              _setPendingSudoPassword(null);
              if (!mounted) return;
              context.popSheet();
            },
            child: Text(libL10n.clear),
          ),
        TextButton(onPressed: context.popSheet, child: Text(libL10n.cancel)),
        TextButton(
          onPressed: () async => await _saveSudoPassword(controller.text),
          child: Text(libL10n.save),
        ),
      ],
    );
  }

  Future<void> _saveSudoPassword(String value) async {
    if (value.isEmpty) {
      Toast.show(libL10n.empty);
      return;
    }
    _setPendingSudoPassword(value);
    if (!mounted) return;
    context.popSheet();
  }

  void _setCmdTypeDisabled(
    String display,
    bool disabled, {
    bool notify = true,
  }) {
    if (disabled) {
      _disabledCmdTypes.value.add(display);
    } else {
      _disabledCmdTypes.value.remove(display);
    }
    if (notify) {
      _disabledCmdTypes.notify();
    }
  }

  bool _isCmdGroupDisabled(Iterable<ShellCmdType> cmdTypes) {
    final disabled = _disabledCmdTypes.value;
    return cmdTypes.every((cmdType) => disabled.contains(cmdType.displayName));
  }

  void _setCmdGroupDisabled(Iterable<ShellCmdType> cmdTypes, bool disabled) {
    for (final cmdType in cmdTypes) {
      _setCmdTypeDisabled(cmdType.displayName, disabled, notify: false);
    }
    _disabledCmdTypes.notify();
  }

  String _cmdTypeTitle(ShellCmdType cmdType) {
    return switch (cmdType) {
      StatusCmdType.disk ||
      BSDStatusCmdType.disk ||
      WindowsStatusCmdType.disk => libL10n.disk,
      StatusCmdType.diskSmart ||
      BSDStatusCmdType.diskSmart ||
      WindowsStatusCmdType.diskSmart => l10n.diskHealth,
      _ => cmdType.name,
    };
  }

  void _onTapCustomItem() async {
    final spi = this.spi;
    if (spi == null) {
      Toast.show('${libL10n.save} ${libL10n.server}');
      return;
    }
    await CustomCmdsPage.route.go(context, SpiRequiredArgs(spi));
  }

  void _onTapDisabledCmdTypes() async {
    final allCmdTypes = ShellCmdType.all;
    allCmdTypes.remove(StatusCmdType.time);
    await _showCmdTypesDialog(allCmdTypes);
  }

  /// Validates Simple-mode fields and builds a [RouteDraftState], returning
  /// `null` if validation fails.
  Future<RouteDraftState?> _validateSimpleDraft() async {
    final local = _local.value;
    final useSsh = !local && _useSsh.value;
    final useMonitor = !local && _useMonitorHttp.value;
    if (!local && !useSsh && !useMonitor) {
      Toast.error(l10n.routeErrNoEnabled);
      return null;
    }

    final ownedNodes = <String, Node>{};
    final ownedCreds = <String, rc.Credential>{};
    final routes = <ServerRoute>[];

    if (local) {
      final lid = _simpleLocalNodeId ??= RouteDraftState.newId();
      ownedNodes[lid] = LocalNode(id: lid, ownerServerId: _serverId);
      routes.add(ServerRoute(nodeId: lid));
    }

    SshNode? builtSshNode;
    TailcatNode? builtParkedTailcatNode;
    rc.SshCredential? builtSshCred;
    final hasParkedSsh = !useSsh && _ipController.text.trim().isNotEmpty;
    if (useSsh || hasParkedSsh) {
      final selectedKeyIds = _useKeyAuth.value ? _keyIds.value : const <String>[];
      final liveKeysById = {
        for (final k in ref.read(privateKeyProvider).keys) k.id: k,
      };
      if (useSsh && selectedKeyIds.any((id) => !liveKeysById.containsKey(id))) {
        Toast.show('${libL10n.invalid}: ${libL10n.key}');
        return null;
      }

      final host = _ipController.text.trim();
      if (useSsh && host.isEmpty) {
        Toast.show('${libL10n.empty} ${libL10n.host}');
        return null;
      }
      final verifiedTailcat = _verifiedTailcatAddress(host);
      if (useSsh && verifiedTailcat != null) {
        Toast.show(l10n.hostHintTailcatTip);
        return null;
      }
      if (useSsh && !_hostReg.hasMatch(host)) {
        Toast.show(l10n.invalidHostFormat);
        return null;
      }
      final rawPort = _portController.text.trim();
      final parsedPort = rawPort.isEmpty ? 22 : int.tryParse(rawPort);
      if (useSsh && (parsedPort == null || parsedPort < 1 || parsedPort > 65535)) {
        Toast.show('${libL10n.invalid}: ${libL10n.port}');
        return null;
      }
      final port = parsedPort;
      final hasKeyFile =
          _useKeyAuth.value &&
          selectedKeyIds.isEmpty &&
          _keyPath.value != null &&
          _simpleIdentityFiles.isNotEmpty;
      final hasAgent = _identityAgent != null;
      if (useSsh &&
          _passwordController.text.isEmpty &&
          selectedKeyIds.isEmpty &&
          !hasKeyFile &&
          !hasAgent) {
        final ok = await context.showSheet<bool>(
          title: libL10n.attention,
          child: Text(libL10n.askContinue(l10n.useNoPwd)),
          actions: Btnx.cancelRedOk,
        );
        if (ok != true || !mounted) return null;
      }

      if (host.isNotEmpty &&
          port != null &&
          port >= 1 &&
          port <= 65535 &&
          (verifiedTailcat != null || _hostReg.hasMatch(host))) {
        final cid = _simpleSshCredId ??= RouteDraftState.newId();
        final nid = _simpleSshNodeId ??= RouteDraftState.newId();
        final user = _usernameController.text.trim().selfNotEmptyOrNull ?? 'root';
        builtSshCred = rc.SshCredential(
          id: cid,
          ownerServerId: _serverId,
          user: user,
          pwd: _passwordController.text.selfNotEmptyOrNull,
          keyIds: selectedKeyIds.where(liveKeysById.containsKey).toList(),
          identityFiles: hasKeyFile ? _simpleIdentityFiles : const [],
          identityAgent: _identityAgent,
          forwardAgent: sshAgentSupported
              ? (_useAgent.value ? _forwardAgent.value : false)
              : _forwardAgent.value,
        );
        String? parkedViaId;
        if (verifiedTailcat != null) {
          final tcId = RouteDraftState.newId();
          builtParkedTailcatNode = TailcatNode(
            id: tcId,
            ownerServerId: _serverId,
            address: verifiedTailcat,
          );
          parkedViaId = tcId;
        }
        builtSshNode = SshNode(
          id: nid,
          ownerServerId: _serverId,
          host: verifiedTailcat != null ? TailcatNode.displayHost : host,
          port: port,
          credentialId: cid,
          via: parkedViaId,
          alias: _simpleSshAlias,
        );
      }
    }

    MonitorNode? builtMonitorNode;
    rc.MonitorCredential? builtMonitorCred;
    final hasParkedMonitor =
        !useMonitor && _monitor.addrCtrl.text.trim().isNotEmpty;
    if (useMonitor || hasParkedMonitor) {
      final rawUrl = _monitor.addrCtrl.text.trim();
      final uri = Uri.tryParse(rawUrl);
      if (useMonitor &&
          (uri == null ||
              (uri.scheme != 'http' && uri.scheme != 'https') ||
              uri.host.isEmpty)) {
        Toast.show(libL10n.invalidUrl);
        return null;
      }
      if (uri != null &&
          (uri.scheme == 'http' || uri.scheme == 'https') &&
          uri.host.isNotEmpty) {
        final cid = _simpleMonitorCredId ??= RouteDraftState.newId();
        final nid = _simpleMonitorNodeId ??= RouteDraftState.newId();
        builtMonitorCred = rc.MonitorCredential(
          id: cid,
          ownerServerId: _serverId,
          pwd: _monitor.pwdCtrl.text.selfNotEmptyOrNull,
        );
        builtMonitorNode = MonitorNode(
          id: nid,
          ownerServerId: _serverId,
          url: uri,
          credentialId: cid,
          certSha256: _monitor.pinnedCertForCurrentAddr,
          allowInsecure: _monitor.allowInsecure.value,
        );
      }
    }

    for (final method in _methodOrder) {
      switch (method) {
        case _Method.ssh:
          if (builtSshNode != null && builtSshCred != null) {
            if (builtParkedTailcatNode != null) {
              ownedNodes[builtParkedTailcatNode.id] = builtParkedTailcatNode;
            }
            ownedCreds[builtSshCred.id] = builtSshCred;
            ownedNodes[builtSshNode.id] = builtSshNode;
            routes.add(ServerRoute(nodeId: builtSshNode.id, enabled: useSsh));
          }
        case _Method.monitorHttp:
          if (builtMonitorNode != null && builtMonitorCred != null) {
            ownedCreds[builtMonitorCred.id] = builtMonitorCred;
            ownedNodes[builtMonitorNode.id] = builtMonitorNode;
            routes.add(
              ServerRoute(nodeId: builtMonitorNode.id, enabled: useMonitor),
            );
          }
      }
    }

    return RouteDraftState(
      routes: routes,
      ownedNodes: ownedNodes,
      ownedCredentials: ownedCreds,
      clearedPendingViaNodeIds: Set<String>.of(_clearedPendingViaNodeIds),
    );
  }

  Future<void> _onSave() async {
    if (_saving.value) return;
    FocusManager.instance.primaryFocus?.unfocus();
    _saving.value = true;
    try {
      await _onSaveBody();
    } finally {
      if (mounted) _saving.value = false;
    }
  }

  Future<void> _onSaveBody() async {
    final storeNodes = {for (final n in Stores.node.fetch()) n.id: n};
    final storeCreds = {for (final c in Stores.credential.fetch()) c.id: c};

    final RouteDraftState rawDraft;
    if (_advancedMode.value) {
      rawDraft = _routeDraft.value;
    } else {
      final validated = await _validateSimpleDraft();
      if (validated == null || !mounted) return;
      rawDraft = validated;
    }

    final pruned = rawDraft
        .rekeyCollidingPendingTailscale(storeNodes)
        .draft
        .pruned(storeNodes);
    final merged = pruned.mergedMaps(
      serverId: _serverId,
      storeNodes: storeNodes,
      storeCreds: storeCreds,
    );

    // Validate endpoint syntax for enabled owned nodes across both modes
    // (Simple -> Advanced switch is intentionally lenient for half-typed hosts).
    for (final r in pruned.routes) {
      if (!r.enabled) continue;
      final n = pruned.ownedNodes[r.nodeId];
      if (n is SshNode) {
        final viaNode = n.via == null ? null : merged.nodesById[n.via];
        if (viaNode is! TailcatNode) {
          final host = n.host.trim();
          if (host.isEmpty ||
              !SshProxy.isValidHost(SshProxy.stripBrackets(host))) {
            Toast.show(l10n.invalidHostFormat);
            return;
          }
        }
        if (n.port < 1 || n.port > 65535) {
          Toast.show('${libL10n.invalid}: ${libL10n.port}');
          return;
        }
      } else if (n is MonitorNode) {
        if ((n.url.scheme != 'http' && n.url.scheme != 'https') ||
            n.url.host.isEmpty) {
          Toast.show(libL10n.invalidUrl);
          return;
        }
      }
    }

    // Validate optional subsystems (Geo, PVE, BMC, WoL).
    final geoText = _geoCtrl.text.trim();
    final GeoCoord? geo;
    if (geoText.isEmpty) {
      geo = null;
    } else {
      geo = GeoCoord.tryParse(geoText);
      if (geo == null) {
        Toast.show('${libL10n.invalid}: ${libL10n.location}');
        return;
      }
    }

    final primarySshCred = pruned.primarySshCredential(
      allNodes: merged.nodesById,
      allCreds: merged.credsById,
    );
    final pveSshCred =
        primarySshCred ??
        pruned.primarySshCredential(
          allNodes: merged.nodesById,
          allCreds: merged.credsById,
          includeDisabled: true,
        );
    final liveKeyIds = {
      for (final k in ref.read(privateKeyProvider).keys) k.id,
    };
    final liveSshKeyId = pveSshCred?.keyIds.firstWhereOrNull(
      liveKeyIds.contains,
    );
    final PveConfig? pve;
    switch (_pve.validate(
      hasSshUser: pveSshCred != null,
      sshKeyId: liveSshKeyId,
      stored: Stores.pve.fetch(_serverId),
    )) {
      case SectionValid(:final value):
        pve = value;
      case SectionInvalid(:final error):
        Toast.show(switch (error) {
          PveValidationError.missingSshUser =>
            '${libL10n.empty} ${libL10n.user}: ${l10n.pveAuthToken}',
          PveValidationError.invalidTokenId => l10n.pveTokenIdInvalid,
          PveValidationError.missingTokenSecret =>
            '${libL10n.empty} ${l10n.pveTokenSecret}',
        });
        return;
    }

    final BmcCfg? bmc;
    switch (_bmc.validate()) {
      case SectionValid(:final value):
        bmc = value;
      case SectionInvalid(:final error):
        Toast.show(switch (error) {
          BmcValidationError.invalidAddr => l10n.bmcAddrInvalid,
          BmcValidationError.missingAccount =>
            '${libL10n.empty} ${l10n.bmcAccount}',
        });
        return;
    }

    final WakeOnLanCfg? wol;
    switch (_wol.validate()) {
      case SectionValid(:final value):
        wol = value;
      case SectionInvalid(:final error):
        Toast.error(libL10n.fail, body: error?.toString());
        return;
    }

    final hasDirectSsh = pruned.hasDirectSshRoute(merged.nodesById);
    final rawMoshPort = _moshPortCtrl.text.trim().selfNotEmptyOrNull;
    final rawMoshServerPath = _moshServerPathCtrl.text.trim().selfNotEmptyOrNull;
    if (hasDirectSsh && _moshEnabled.value) {
      if (rawMoshPort != null && !isValidMoshPort(rawMoshPort)) {
        Toast.error(libL10n.fail, body: '${l10n.moshUdpPort}: 60000:61000');
        return;
      }
      if (rawMoshServerPath != null &&
          !isValidMoshServerPath(rawMoshServerPath)) {
        Toast.error(libL10n.fail, body: l10n.moshServerPath);
        return;
      }
    } else if (hasDirectSsh && rawMoshPort != null && !isValidMoshPort(rawMoshPort)) {
      Toast.error(libL10n.fail, body: '${l10n.moshUdpPort}: 60000:61000');
      return;
    }
    final sshUsage = SshUsage(
      fileTransport: _fileTransport.value,
      moshEnabled: hasDirectSsh ? _moshEnabled.value : false,
      moshPort: hasDirectSsh ? rawMoshPort : spi?.sshUsage?.moshPort,
      moshServerPath: hasDirectSsh
          ? rawMoshServerPath
          : spi?.sshUsage?.moshServerPath,
      moshPrediction: _moshPrediction.value,
    );

    final custom = ServerCustom(
      preferTempDev: _preferTempDevCtrl.text.selfNotEmptyOrNull,
      tempIsCelsius: _tempIsCelsius.value,
      logoUrl: _logoUrlCtrl.text.selfNotEmptyOrNull,
      netDev: _netDevCtrl.text.selfNotEmptyOrNull,
      scriptDir: _scriptDirCtrl.text.selfNotEmptyOrNull,
      geo: geo,
      diskCountsNetwork: _diskCountsNetwork.value,
    );

    final defaultName = pruned.defaultServerName(
      allNodes: merged.nodesById,
      localHostname: Platform.localHostname,
    );
    final nameBeforeWait = _nameController.text;
    final draftBeforeWait = _routeDraft.value;

    // Fetch best-effort Tailscale peer lists for save-time peer warning check.
    final basePlanner = Stores.server.routePlanner();
    final referencedTsIds = pruned.referencedTailscaleAccountIds(
      merged.nodesById,
    );
    final referencedTsAccounts = [
      for (final id in referencedTsIds)
        ?basePlanner.tailscaleAccountsById[id],
    ];
    final peerMap = referencedTsAccounts.isEmpty
        ? null
        : await TailscaleManager.shared.peerAddressesForSave(
            referencedTsAccounts,
          );
    if (!mounted) return;
    // If the user edited the name or route draft while awaiting Tailscale peer
    // lists, stay on the form so edits are never silently discarded.
    if (_nameController.text != nameBeforeWait ||
        !identical(_routeDraft.value, draftBeforeWait)) {
      return;
    }

    final draftSpi = Spi(
      id: _serverId,
      name: _nameController.text.isNotEmpty ? _nameController.text : defaultName,
      routes: pruned.routes,
      dialMode: pruned.dialMode,
      sshUsage: sshUsage.isDefault ? null : sshUsage,
      tags: _tags.value.isEmpty ? null : _tags.value.toList(),
      autoConnect: _autoConnect.value,
      custom: custom,
      wolCfg: wol,
      envs: _env.value.isEmpty ? null : _env.value,
      customSystemType: _systemType.value,
      disabledCmdTypes: _disabledCmdTypes.value.isEmpty
          ? null
          : _disabledCmdTypes.value.toList(),
    );

    final planner = pruned.buildPlanner(
      serverId: _serverId,
      basePlanner: basePlanner,
      tailscalePeersByAccountId: peerMap,
    );
    final validation = planner.validate(
      draftSpi,
      requireEnabledDestination: true,
    );
    if (!validation.isValid) {
      Toast.error(routeValidationErrorMessage(validation.errors.first));
      return;
    }

    if (validation.warnings.isNotEmpty) {
      final action = await confirmRouteSaveWarnings(
        context,
        validation.warnings,
        nodesById: merged.nodesById,
        tailscaleAccountsById: basePlanner.tailscaleAccountsById,
        canSwitchThroughServer: (nodeId) =>
            pruned.ownedNodes.containsKey(nodeId),
      );
      if (!mounted) return;
      switch (action) {
        case RouteSaveWarningCancel():
          return;
        case RouteSaveWarningSwitchThroughServer(:final nodeId):
          await _switchNodeHopThroughServer(nodeId);
          return;
        case RouteSaveWarningProceed():
          break;
      }
    }

    final saved = await _persist(
      draftSpi,
      ownedCredentials: pruned.ownedCredentials.values.toList(),
      ownedNodes: pruned.ownedNodes.values.toList(),
      pendingTailscaleNodes: pruned.pendingTailscaleNodes,
      clearedPendingViaNodeIds: pruned.clearedPendingViaNodeIds,
      oldNodes: storeNodes,
      nextNodes: merged.nodesById,
      pve: pve,
      bmc: bmc,
    );
    if (!saved || !mounted) return;
    if (pruned.pendingTailscaleNodes.isNotEmpty) {
      ref.read(routeNodesProvider.notifier).reload();
    }

    _reportSaved(
      pruned: pruned,
      mergedNodes: merged.nodesById,
      primarySshCred: primarySshCred,
      geo: geo,
      pve: pve,
      bmc: bmc,
      wol: wol,
    );

    // Warn when an enabled Monitor route uses plaintext HTTP without allowInsecure.
    final needsInsecureOptIn = pruned.routes.any((r) {
      if (!r.enabled) return false;
      final n = merged.nodesById[r.nodeId];
      return n is MonitorNode && n.url.isScheme('http') && !n.allowInsecure;
    });
    if (needsInsecureOptIn) {
      Toast.warn(
        l10n.monitorHttpsRequired,
        body: l10n.monitorAllowInsecureHttpTip,
      );
    }
    context.pop();
  }

  Future<bool> _persist(
    Spi nextSpi, {
    required List<rc.Credential> ownedCredentials,
    required List<Node> ownedNodes,
    Map<String, TailscaleNode> pendingTailscaleNodes = const {},
    Set<String> clearedPendingViaNodeIds = const {},
    required Map<String, Node> oldNodes,
    required Map<String, Node> nextNodes,
    required PveConfig? pve,
    required BmcCfg? bmc,
  }) async {
    final sudoPassword = _pendingSudoPassword;
    final updateSudoPassword = _sudoPasswordDirty;
    try {
      await ref.read(serversProvider.notifier).save(
        spi,
        nextSpi,
        expectedOwnedCredentials: _initialOwnedCredentials,
        expectedOwnedNodes: _initialOwnedNodes,
        ownedCredentials: ownedCredentials,
        ownedNodes: ownedNodes,
        pendingTailscaleNodes: pendingTailscaleNodes,
        clearedPendingViaNodeIds: clearedPendingViaNodeIds,
        pve: PveSectionState.keepPinFor(
          pve,
          oldSpi: spi,
          nextSpi: nextSpi,
          oldNodes: oldNodes,
          nextNodes: nextNodes,
        ),
        bmc: bmc,
        sudoPassword: sudoPassword,
        updateSudoPassword: updateSudoPassword,
      );
      if (updateSudoPassword && _pendingSudoPassword == sudoPassword) {
        _sudoPasswordDirty = false;
        _refreshStoredSudoPasswordState();
      }
    } on RouteValidationException catch (e) {
      if (mounted && e.errors.isNotEmpty) {
        Toast.error(routeValidationErrorMessage(e.errors.first));
      }
      return false;
    } on DuplicateServerIdException catch (e) {
      if (mounted) Toast.show('${l10n.sameIdServerExist}: ${e.id}');
      return false;
    } on DuplicateNameException catch (e) {
      if (mounted) Toast.error(l10n.nameAlreadyExistsFmt(e.name));
      return false;
    } catch (e, s) {
      if (mounted) context.showErrSheet(e, s);
      return false;
    }
    return true;
  }

  void _reportSaved({
    required RouteDraftState pruned,
    required Map<String, Node> mergedNodes,
    required rc.SshCredential? primarySshCred,
    required GeoCoord? geo,
    required PveConfig? pve,
    required BmcCfg? bmc,
    required WakeOnLanCfg? wol,
  }) {
    final enabledNodes = [
      for (final r in pruned.routes)
        if (r.enabled) ?mergedNodes[r.nodeId],
    ];
    final hasLocal = enabledNodes.any((n) => n is LocalNode);
    final hasSsh = enabledNodes.any((n) => n is SshNode);
    final hasMonitor = enabledNodes.any((n) => n is MonitorNode);
    final hasHop = enabledNodes.any((n) => n.via != null);

    String auth() {
      if (primarySshCred == null) return 'none';
      if (primarySshCred.keyIds.isNotEmpty ||
          primarySshCred.identityFiles.isNotEmpty) {
        return 'key';
      }
      if (primarySshCred.pwd?.isNotEmpty == true) return 'password';
      if (primarySshCred.identityAgent != null) return 'agent';
      return 'none';
    }

    Diag.crumb(
      SbDiag.server,
      'edit saved',
      data: {
        'mode': spi == null ? 'new' : 'existing',
        'editor': _advancedMode.value ? 'advanced' : 'simple',
        'routeCount': '${pruned.routes.length}',
        'transport': hasLocal
            ? 'local'
            : hasSsh && hasMonitor
            ? 'both'
            : hasMonitor
            ? 'monitor'
            : 'ssh',
        'auth': auth(),
        'via': hasHop ? 'hop' : 'direct',
        'pve': pve == null ? 'no' : 'yes',
        'bmc': bmc == null ? 'no' : 'yes',
        'wol': wol == null ? 'no' : 'yes',
        'geo': geo == null ? 'no' : 'yes',
      },
    );
  }
}

extension _Utils on _ServerEditPageState {
  void _markSSHConfigImportHandled() {
    Stores.setting.firstTimeReadSSHCfg.put(false);
  }

  Future<void> _checkSSHConfigImport() async {
    final hasExistingServers = ref.read(serversProvider).servers.isNotEmpty;
    var hasHosts = false;
    if (!hasExistingServers && await SshConfigDiscovery.isAvailable()) {
      try {
        hasHosts = (await const SshConfigDiscovery().discover()).hosts.isNotEmpty;
      } catch (e) {
        dprint('Reading SSH config for the first server: $e');
      }
    }
    if (!hasHosts) {
      _markSSHConfigImportHandled();
      return;
    }
    if (!mounted) return;

    final shouldImport = await context.showSheet<bool>(
      title: l10n.sshConfigImport,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.sshConfigFound),
          const SizedBox(height: 8),
          Text(l10n.sshConfigImportPermission),
        ],
      ),
      actions: Btnx.cancelOk,
    );
    _markSSHConfigImportHandled();
    if (shouldImport != true || !mounted) return;
    await showSshDiscoverySheet(
      context,
      sources: const [SshConfigDiscovery()],
    );
  }

  Future<void> _showCmdTypesDialog(Set<ShellCmdType> allCmdTypes) {
    return showRowsSheet<void>(
      context,
      title: '${libL10n.disabled} ${libL10n.cmd}',
      rows: (_) => [
        for (final cmdType in allCmdTypes)
          _disabledCmdTypes.listenVal((disabled) {
            final display = cmdType.displayName;
            return CheckboxListTile(
              secondary: Icon(cmdType.sysType.icon, size: 20),
              title: Text(_cmdTypeTitle(cmdType)),
              subtitle: Text(display, style: UIs.text12Grey),
              value: disabled.contains(display),
              onChanged: (value) {
                if (value == null) return;
                _setCmdTypeDisabled(display, value);
              },
            );
          }),
      ],
      actions: (_) => Btnx.oks,
    );
  }

  void _openSection(ServerEditSection section) {
    switch (section) {
      case ServerEditSection.pve:
        _pve.ensureLocalAddr();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final ctx = _pve.key.currentContext;
          final object = ctx?.findRenderObject();
          if (ctx == null || !ctx.mounted || object == null) return;
          Scrollable.maybeOf(ctx)?.position.ensureVisible(
            object,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
          );
        });
    }
  }

  void _initWithSpi(Spi spi) {
    _nameController.text = spi.name;

    final allNodes = {for (final n in Stores.node.fetch()) n.id: n};
    final allCreds = {for (final c in Stores.credential.fetch()) c.id: c};
    final storedDraft = RouteDraftState.fromStored(
      spi,
      allNodes: allNodes,
      allCreds: allCreds,
    );
    if (spi.routes.isNotEmpty) {
      _initialOwnedCredentials = Map<String, rc.Credential>.of(
        storedDraft.ownedCredentials,
      );
      _initialOwnedNodes = Map<String, Node>.of(storedDraft.ownedNodes);
    } else {
      _initialOwnedCredentials = null;
      _initialOwnedNodes = null;
    }
    _clearedPendingViaNodeIds.clear();
    _persistedCredIdsWithPwd
      ..clear()
      ..addAll([
        for (final c in storedDraft.ownedCredentials.values)
          if (switch (c) {
            rc.SshCredential(:final pwd) => pwd != null && pwd.isNotEmpty,
            rc.MonitorCredential(:final pwd) => pwd != null && pwd.isNotEmpty,
            rc.ProxyCredential(:final pwd) => pwd != null && pwd.isNotEmpty,
            rc.CloudflareCredential() => true,
          })
            c.id,
      ]);
    _routeDraft.value = storedDraft;
    final merged = storedDraft.mergedMaps(
      serverId: spi.id,
      storeNodes: allNodes,
      storeCreds: allCreds,
    );

    final simple = RouteDraftState.isSimple(
      serverId: spi.id,
      routes: storedDraft.routes,
      dialMode: storedDraft.dialMode,
      allNodes: merged.nodesById,
      allCreds: merged.credsById,
    );
    if (simple) {
      _advancedMode.value = false;
      _hydrateSimpleFromDraft(
        storedDraft,
        allNodes: merged.nodesById,
        allCreds: merged.credsById,
      );
    } else {
      _advancedMode.value = true;
    }

    final usage = spi.sshUsage;
    _fileTransport.value = usage?.fileTransport ?? SshFileTransport.sftp;
    _moshEnabled.value = usage?.moshEnabled ?? false;
    _moshPortCtrl.text = usage?.moshPort ?? '';
    _moshServerPathCtrl.text = usage?.moshServerPath ?? '';
    _moshPrediction.value = usage?.moshPrediction ?? MoshPrediction.adaptive;

    _tags.value = spi.tags?.toSet() ?? {};
    _autoConnect.value = spi.autoConnect;

    final custom = spi.custom;
    if (custom != null) {
      _preferTempDevCtrl.text = custom.preferTempDev ?? '';
      _tempIsCelsius.value = custom.tempIsCelsius;
      _diskCountsNetwork.value = custom.diskCountsNetwork;
      _logoUrlCtrl.text = custom.logoUrl ?? '';
      _geoCtrl.text = custom.geo?.text ?? '';
    }

    _pve.init(Stores.pve.fetch(spi.id));
    _bmc.init(ref.read(bmcTargetsProvider).forServer(spi.id));
    _wol.init(spi.wolCfg);

    _storedSecrets.addAll(
      [
        _passwordController,
        ..._pve.secretControllers,
        ..._monitor.secretControllers,
        ..._wol.secretControllers,
      ].where((c) => c.text.isNotEmpty),
    );

    _env.value = spi.envs ?? {};
    _netDevCtrl.text = spi.custom?.netDev ?? '';
    _scriptDirCtrl.text = spi.custom?.scriptDir ?? '';
    _systemType.value = spi.customSystemType;

    final disabledCmdTypes = spi.disabledCmdTypes?.toSet() ?? {};
    final allAvailableCmdTypes = ShellCmdType.all.map((e) => e.displayName);
    disabledCmdTypes.removeWhere((e) => !allAvailableCmdTypes.contains(e));
    _disabledCmdTypes.value = disabledCmdTypes;
  }

  Future<void> _onTapPrivateKey(ValueNotifier<List<String>> keyIds) async {
    final pkis = ref.read(privateKeyProvider).keys;
    final liveIds = {for (final k in pkis) k.id};
    final initial = [
      for (final id in keyIds.value)
        if (liveIds.contains(id)) id,
    ];
    if (initial.length != keyIds.value.length) {
      keyIds.value = initial;
    }

    final scheme = Theme.of(context).colorScheme;
    final picked = await showRowsSheet<_KeyPickAction>(
      context,
      title: l10n.privateKey,
      header: keyIds.listenVal(
        (ids) => ids.length > _Widgets._kMaxRecommendedKeys
            ? _buildTooManyKeysWarning(padding: const EdgeInsets.only(bottom: 4))
            : UIs.placeholder,
      ),
      rows: (ctx) => [
        if (pkis.isEmpty)
          Padding(
            padding: const EdgeInsets.all(17),
            child: Text(libL10n.empty, style: UIs.textGrey),
          )
        else
          for (final pki in pkis)
            keyIds.listenVal((ids) {
              final order = ids.indexOf(pki.id);
              final selected = order >= 0;
              return SheetChoiceTile(
                leading: selected
                    ? Container(
                        width: 22,
                        height: 22,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: scheme.primary,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '${order + 1}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: scheme.onPrimary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      )
                    : const Icon(Icons.key),
                title: pki.name,
                selected: selected,
                action: IconButton(
                  tooltip: libL10n.edit,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  onPressed: () =>
                      Navigator.of(ctx).pop(_KeyPickEdit(pki)),
                ),
                onTap: () {
                  final next = List<String>.from(keyIds.value);
                  if (next.contains(pki.id)) {
                    next.remove(pki.id);
                  } else {
                    next.add(pki.id);
                    _keyPath.value = null;
                    _simpleIdentityFiles = const [];
                  }
                  keyIds.value = next;
                },
              );
            }),
        const Divider(height: 1),
        ListTile(
          leading: const Icon(Icons.add),
          title: Text(libL10n.add),
          onTap: () => Navigator.of(ctx).pop(const _KeyPickAdd()),
        ),
      ],
      actions: (ctx) => [
        keyIds.listenVal(
          (ids) => ids.isEmpty
              ? UIs.placeholder
              : TextButton(
                  onPressed: () => keyIds.value = const [],
                  child: Text(libL10n.clear),
                ),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: Text(libL10n.ok),
        ),
      ],
    );
    if (picked == null || !mounted) return;

    switch (picked) {
      case _KeyPickEdit(:final pki):
        await PrivateKeyEditPage.route.go(
          context,
          args: PrivateKeyEditPageArgs(pki: pki),
        );
        if (!mounted) return;
        final live = {for (final k in ref.read(privateKeyProvider).keys) k.id};
        keyIds.value = [
          for (final id in keyIds.value)
            if (live.contains(id)) id,
        ];
      case _KeyPickAdd():
        final created = await PrivateKeyEditPage.route.go(context);
        if (!mounted) return;
        final live = {for (final k in ref.read(privateKeyProvider).keys) k.id};
        final next = [
          for (final id in keyIds.value)
            if (live.contains(id)) id,
        ];
        if (created is PrivateKeyInfo &&
            live.contains(created.id) &&
            !next.contains(created.id)) {
          next.add(created.id);
          _keyPath.value = null;
          _simpleIdentityFiles = const [];
        }
        keyIds.value = next;
    }
  }
}

sealed class _KeyPickAction {
  const _KeyPickAction();
}

final class _KeyPickEdit extends _KeyPickAction {
  final PrivateKeyInfo pki;
  const _KeyPickEdit(this.pki);
}

final class _KeyPickAdd extends _KeyPickAction {
  const _KeyPickAdd();
}
