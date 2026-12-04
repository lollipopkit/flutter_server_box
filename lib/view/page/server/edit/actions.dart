part of 'edit.dart';

/// Only permit ipv4 / ipv6 / domain chars (including IPv6 zone identifier like %en0)
final _hostReg = RegExp(r'^[a-zA-Z0-9\.\-_:%;]+$');

/// The BMC account picker's "create a new one" entry.
///
/// A sentinel in the same list as the ids, rather than a second button:
/// the picker takes one list, and a value `ShortId` cannot produce is
/// cheaper than a wrapper type for one entry.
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
  /// and the name only while it is still empty. Its hops are added as
  /// servers, the ones that are not already, and become its jump servers.
  Future<void> _onTapDiscover() async {
    final found = await pickDiscoveredHost(context);
    if (!mounted || found == null) return;
    final ssh = found.server.ssh;
    if (ssh == null) return;

    if (found.via.isNotEmpty) {
      final notifier = ref.read(serversProvider.notifier);
      final plan = planDiscoveredServers([
        found,
      ], ref.read(serversProvider).servers.values.toList());
      try {
        for (final hop in plan.add) {
          if (hop.id != found.server.id) await notifier.addServer(hop);
        }
      } catch (e, s) {
        if (mounted) context.showErrSheet(e, s);
        return;
      }
      _jumpServers.value = [
        for (final id in ssh.resolvedJumpIds) plan.ids[id] ?? id,
      ];
      _routeMode.value = _SshRouteMode.jump;
    }
    _ipController.text = ssh.ip;
    _portController.text = '${ssh.port}';
    if (found.userKnown) _usernameController.text = ssh.user;
    if (ssh.proxyCommand case final cmd?) {
      _proxyCommandCtrl.text = cmd;
      if (_jumpServers.value.isEmpty) {
        _routeMode.value = _SshRouteMode.command;
      }
    }
    if (ssh.tailscaleAccountId case final tsId? when tsId.trim().isNotEmpty) {
      _sshTailscaleAccountId.value = tsId.trim();
      if (_jumpServers.value.isEmpty) {
        _routeMode.value = _SshRouteMode.tailscale;
      }
    }
    if (ssh.controlPath case final path?) _controlPathCtrl.text = path;
    if (_nameController.text.isEmpty) _nameController.text = found.server.name;
  }

  void _initWithDraft(ServerDraft draft) {
    if (draft.host case final host?) _ipController.text = host;
    if (draft.port case final port?) _portController.text = '$port';
    if (draft.user case final user?) _usernameController.text = user;
    _nameController.text = draft.name ?? draft.host ?? '';
  }
}

extension _Actions on _ServerEditPageState {
  /// What the agent fields say, or what the server held where this build
  /// shows none of them: a value from another machine is carried through.
  String? get _identityAgent {
    if (!sshAgentSupported) return spi?.ssh?.identityAgent;
    if (!_useAgent.value) return null;
    return _identityAgentCtrl.text.trim().selfNotEmptyOrNull ??
        SshCredential.authSock;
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

  /// [Input.onReveal] for [ctrl]: a saved secret shows only after
  /// [AppAuth.confirm]; one typed on this page shows freely.
  Future<bool> Function() _revealStored(TextEditingController ctrl) =>
      () async => !_storedSecrets.contains(ctrl) || await AppAuth.confirm();

  void _setPendingSudoPassword(String? value) {
    _pendingSudoPassword = value;
    _sudoPasswordDirty = true;
    _hasStoredSudoPassword.value = value != null && value.isNotEmpty;
  }

  /// Picks the account this server's BMC is opened with, or opens the editor
  /// for a new one.
  ///
  /// Creating and editing are the account page's job, reached from here and
  /// from the account list — the same arrangement the private key picker
  /// already uses. A dialog owned by this page would be a second copy of that
  /// form, and the delete and the "used by N servers" warning would only exist
  /// in one of them.
  Future<void> _onTapBmcAccount() async {
    final creds = ref.read(bmcCredentialProvider).creds;
    final current = _bmcCredId.value;
    // `showPickSheet` rather than `showPickSingleSheet`, which answers null
    // for a dialog that was dismissed *and* for one whose selection was
    // cleared. Those have to be told apart here, or dismissing would silently
    // unset the account. This one answers null only for a dismissal, and an
    // empty list for a clear.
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
      // An address with no account is a state the whole stack models: the
      // column is nullable, the key action sets it null, `isComplete` answers
      // false to it and the tile has a string for it. Without this there was
      // no way back to it once an account had been picked, short of deleting
      // the address and the reviewed certificate with it.
      clearable: true,
    );
    if (picked == null || !mounted) return;

    final choice = picked.firstOrNull;
    if (choice != _kNewEntity) {
      _bmcCredId.value = choice;
      return;
    }
    final created = await BmcCredentialEditPage.route.go(context);
    // Whatever the page saved, or null if it was left without saving. Read
    // rather than assumed: the picker must not point at a record that does not
    // exist, which the foreign key would refuse at save time anyway.
    if (!mounted) return;
    if (created is BmcCredential) _bmcCredId.value = created.id;
  }

  Future<void> _onAddSshProxy() async {
    final created = await SshProxyEditPage.route.go(context);
    if (!mounted) return;
    if (created is SshProxy) {
      _proxyId.value = created.id;
      _routeMode.value = _SshRouteMode.proxy;
    }
  }

  Future<void> _onEditSshProxy(SshProxy proxy) async {
    await SshProxyEditPage.route.go(
      context,
      args: SshProxyEditPageArgs(proxy: proxy),
    );
    if (!mounted) return;
    final live = ref.read(sshProxyProvider).proxies;
    if (!live.any((e) => e.id == proxy.id)) {
      if (_proxyId.value == proxy.id) _proxyId.value = null;
      final baseline = spi;
      if (baseline != null && baseline.ssh?.proxyId == proxy.id) {
        final expected = baseline.copyWith(
          ssh: baseline.ssh!.copyWith(proxyId: () => null),
        );
        final current = ref.read(serversProvider).servers[baseline.id];
        if (current == expected) {
          spi = current;
        }
      }
    }
  }

  Future<void> _onAddTailscaleAccount() async {
    final created = await TailscaleAccountEditPage.route.go(context);
    if (!mounted) return;
    if (created is TailscaleAccount) {
      _sshTailscaleAccountId.value = created.id;
      _routeMode.value = _SshRouteMode.tailscale;
    }
  }

  Future<void> _onEditTailscaleAccount(TailscaleAccount account) async {
    await TailscaleAccountEditPage.route.go(
      context,
      args: TailscaleAccountEditPageArgs(account: account),
    );
    if (!mounted) return;
    final live = ref.read(tailscaleAccountProvider).accounts;
    if (!live.any((e) => e.id == account.id)) {
      if (_sshTailscaleAccountId.value == account.id) {
        _sshTailscaleAccountId.value = null;
      }
      if (_monitorTailscaleAccountId.value == account.id) {
        _monitorTailscaleAccountId.value = null;
      }
      final baseline = spi;
      if (baseline != null &&
          (baseline.ssh?.tailscaleAccountId == account.id ||
              baseline.monitorHttp?.tailscaleAccountId == account.id)) {
        final expected = baseline.copyWith(
          ssh: baseline.ssh?.tailscaleAccountId == account.id
              ? baseline.ssh!.copyWith(tailscaleAccountId: () => null)
              : baseline.ssh,
          monitorHttp: baseline.monitorHttp?.tailscaleAccountId == account.id
              ? baseline.monitorHttp!.withTailscaleAccountId(null)
              : baseline.monitorHttp,
        );
        final current = ref.read(serversProvider).servers[baseline.id];
        if (current == expected) {
          spi = current;
        }
      }
    }
  }

  Future<void> _onTapMonitorTailscaleAccount() async {
    final accounts = ref.read(tailscaleAccountProvider).accounts;
    final current = _monitorTailscaleAccountId.value;
    final picked = await context.showPickSheet<String>(
      title: l10n.tailscaleAccount,
      items: [...accounts.map((e) => e.id), _kNewEntity],
      display: (id) {
        if (id == _kNewEntity) return '+ ${libL10n.add}';
        final acc = accounts.firstWhereOrNull((e) => e.id == id);
        return acc == null ? id : '${acc.name} (${acc.label})';
      },
      multi: false,
      initial: current == null ? null : [current],
      clearable: true,
    );
    if (picked == null || !mounted) return;
    final choice = picked.firstOrNull;
    if (choice != _kNewEntity) {
      _monitorTailscaleAccountId.value = choice;
      return;
    }
    final created = await TailscaleAccountEditPage.route.go(context);
    if (!mounted) return;
    if (created is TailscaleAccount) {
      _monitorTailscaleAccountId.value = created.id;
    }
  }

  /// Fetches the certificate the BMC presents, shows it, and pins it if the
  /// user agrees.
  Future<void> _onTapBmcCert() async {
    final addr = _bmcAddrCtrl.text.trim();
    final cfg = BmcCfg(addr: addr);
    final uri = cfg.uri;
    final port = cfg.port;
    if (uri == null || port == null) {
      Toast.error(libL10n.fail, body: l10n.bmcAddrInvalid);
      return;
    }
    final pinned = _bmcCertAddr?.trim() == addr ? _bmcCert.value : null;
    final pin = await _reviewCert(uri.host, port, pinned: pinned);
    if (pin != null) {
      _bmcCertAddr = addr;
      _bmcCert.value = pin;
    }
  }

  /// The same for the agent at the monitor URL; the pin is kept for that
  /// address only ([_monitorCertAddr]).
  Future<void> _onTapMonitorCert() async {
    final addr = _monitorTlsAddr ?? _monitorAddrCtrl.text.trim();
    final uri = Uri.tryParse(addr);
    if (uri == null || uri.host.isEmpty || !uri.isScheme('https')) {
      Toast.error(libL10n.fail, body: l10n.monitorHttpsRequired);
      return;
    }
    final pinned = _monitorCertAddr?.trim() == addr ? _monitorCert.value : null;
    final pin = await _reviewCert(uri.host, uri.port, pinned: pinned);
    if (pin == null) return;
    _monitorCertAddr = addr;
    _monitorCert.value = pin;
  }

  /// Reads the certificate [host]:[port] presents, shows it, and answers its
  /// fingerprint if the user accepts it; null otherwise.
  ///
  /// The connection here sends nothing — it exists only to read what the far
  /// end offers — so an impostor at that address learns no password from it.
  /// That is what makes it safe to accept any certificate for this one step,
  /// and it is the only step that does.
  Future<String?> _reviewCert(String host, int port, {String? pinned}) async {
    final CertInfo info;
    try {
      info = await bmcFetchServerCert(host: host, port: port);
    } on BmcError catch (e) {
      Toast.error(libL10n.fail, body: e.message);
      return null;
    } catch (e) {
      Toast.error(libL10n.fail, body: '$e');
      return null;
    }
    if (!mounted) return null;

    final accepted = await showCertTrustSheet(
      context,
      cert: info,
      previous: pinned != info.fingerprint ? pinned : null,
      source: '$host:$port',
      // A form field is set; nothing connects until the form is saved.
      reconnects: false,
    );
    // The dialog answers; this page acts on the answer and this page is what
    // holds the field — see the dialog rules in CLAUDE.md
    if (!accepted || !mounted) return null;
    return info.fingerprint;
  }

  /// What [_pveConfigToSave] answers when the form cannot be saved; it has
  /// already said why.
  static const _pveInvalid = PveConfig(addr: '');

  /// The PVE configuration the form describes: null for none, [_pveInvalid]
  /// when it is incomplete. [sshKeyId] is the key the SSH login is saved
  /// with, which decides whether the PVE password is kept at all.
  PveConfig? _pveConfigToSave({required String? sshKeyId}) {
    final addr = _pveAddrCtrl.text.trim();
    final useToken = _pveUseToken.value;
    final tokenId = _pveTokenIdCtrl.text.trim().selfNotEmptyOrNull;
    final tokenSecret = _pveTokenSecretCtrl.text.trim().selfNotEmptyOrNull;
    if (addr.isEmpty) return null;
    // A password login is the SSH user's (`PveBackend`), and a server with no
    // SSH host saves no SSH user: refused here rather than saved to fail on
    // every connection.
    if (!useToken && !_hasPveLoginUser) {
      Toast.show('${libL10n.empty} ${libL10n.user}: ${l10n.pveAuthToken}');
      return _pveInvalid;
    }
    if (useToken) {
      if (tokenId == null || !PveConfig.tokenIdPattern.hasMatch(tokenId)) {
        Toast.show(l10n.pveTokenIdInvalid);
        return _pveInvalid;
      }
      if (tokenSecret == null) {
        Toast.show('${libL10n.empty} ${l10n.pveTokenSecret}');
        return _pveInvalid;
      }
    }
    // The pin is the stored one, read now rather than when the page opened:
    // this page never sets it, and the Virtualization tab may have confirmed
    // a certificate while it was open. Saving the copy read at open time
    // wrote that confirmation away. Three things drop it: Forget, another
    // address, and another far end ([_pveKeepsPin], once the server is
    // built) — a pin names a certificate seen at one address, and keeping it
    // for another would turn that server's first connection into a
    // "certificate changed" error instead of the confirmation it should be.
    final stored = Stores.pve.fetch(spi?.id);
    final cert = stored != null && stored.addr.trim() == addr && !_pveCertForgot
        ? stored.certSha256
        : null;
    // Only the chosen method's credentials, so the row never holds a token
    // and a password that disagree about how to log in. The password only
    // where its field is shown — SSH with a key — since only there is it what
    // a login sends (`PveConfig.loginPassword`); a hidden field's text saved
    // anyway would be a second password nothing uses.
    final ownsPwd = !useToken && PveConfig.ownsPassword(sshKeyId: sshKeyId);
    return PveConfig(
      addr: addr,
      auth: useToken ? PveAuth.token : PveAuth.password,
      pwd: ownsPwd ? _pvePwdCtrl.text.selfNotEmptyOrNull : null,
      tokenId: useToken ? tokenId : null,
      tokenSecret: useToken ? tokenSecret : null,
      certSha256: cert,
    );
  }

  /// Whether saving leaves an SSH user for a PVE password login: the SSH
  /// credential is written exactly when there is a host (see `_onSave`).
  bool get _hasPveLoginUser => _ipController.text.trim().isNotEmpty;

  /// Whether [cfg]'s pin still names the certificate it was confirmed for
  /// once the server is saved as [next]: the API's host resolves on the far
  /// end of the transport, so `https://127.0.0.1:8006` on another SSH host,
  /// behind another jump or through another agent is another machine.
  PveConfig? _pveKeepsPin(PveConfig? cfg, Spi next) {
    if (cfg == null || cfg.certSha256 == null) return cfg;
    final old = spi;
    if (old != null && _pveFarEnd(old) == _pveFarEnd(next)) return cfg;
    return cfg.copyWith(certSha256: null);
  }

  /// What decides where a PVE address resolves — see `ServerTcpDialer`.
  static String _pveFarEnd(Spi s) {
    final ssh = s.sshOn;
    return [
      s.local,
      ssh?.ip.trim(),
      ssh?.port,
      ssh?.resolvedJumpIds.join(','),
      ssh?.proxyId?.trim(),
      ssh?.tailscaleAccountId?.trim(),
      ssh?.proxyCommand?.trim(),
      s.monitorOn?.addr.trim(),
      s.monitorOn?.tailscaleAccountId?.trim(),
    ].join('\u0000');
  }

  Future<void> _onTapForgetPveCert() async {
    // The dialog answers; this page clears the field it holds — see the
    // dialog rules in CLAUDE.md.
    final ok = await context.showSheet<bool>(
      title: l10n.pveCertForget,
      child: Text(l10n.pveCertForgetTip),
      actions: Btnx.cancelRedOk,
    );
    if (ok != true || !mounted) return;
    _pveCert.value = null;
    _pveCertForgot = true;
  }

  Future<void> _onTapSudoPassword() async {
    final controller = TextEditingController();
    controller.text = _pendingSudoPassword ?? '';
    final stored = !_sudoPasswordDirty && controller.text.isNotEmpty;
    if (!mounted) return;

    // Disposed by the tree, not after this `await`: the dialog's future
    // completes on the pop, while the field is still mounted and animating.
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
    // `popSheet`, not `pop`. This runs from the dialog's Save button but
    // `context` is the *page's*, and `showSheet` puts the dialog on the
    // root navigator — so in a pane those are two navigators and `pop` closed
    // the edit page while leaving the dialog on screen.
    context.popSheet();
  }

  bool _persistPendingSudoPassword() {
    if (!_sudoPasswordDirty) return true;
    // The one saved here is the one meant from now on, not one typed earlier
    // this session (`SudoPassword.known` tries that first).
    SudoPassword.forget(_serverId);
    try {
      final pending = _pendingSudoPassword;
      SudoPassword.save(_serverId, pending ?? '');
      _refreshStoredSudoPasswordState();
      _sudoPasswordDirty = false;
      return true;
    } catch (e, s) {
      Loggers.app.warning('Failed to persist sudo password override', e, s);
      Toast.error(libL10n.saveFailed);
      return false;
    }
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

  String _validationErrorMessage(SpiValidationError error) {
    switch (error) {
      case SpiValidationError.jumpServerAndProxyCommandConflict:
        return l10n.jumpServerAndProxyCommandCannotBeUsedTogether;
      case SpiValidationError.sshProxyConflict:
        return l10n.sshProxyConflict;
      case SpiValidationError.sshTailscaleConflict:
        return l10n.sshTailscaleConflict;
      case SpiValidationError.noConnectionMethod:
        return l10n.noConnectionMethod;
    }
  }

  bool _isInvalidJumpSelection(String? candidateJumpId) {
    return _areInvalidJumpSelections(
      candidateJumpId == null ? const [] : [candidateJumpId],
    );
  }

  bool _areInvalidJumpSelections(Iterable<String> candidateJumpIds) {
    final currentServer = spi;
    return wouldCreateJumpCycleForCandidates(
      currentServerId: currentServer?.id,
      candidateJumpIds: candidateJumpIds,
      serversById: ref.read(serversProvider).servers,
    );
  }

  /// Opens the editor, which reads and writes the server's own directory.
  ///
  /// Needs a server that exists and can be reached: there is nowhere to put a
  /// command for a server that has not been saved yet.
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

    // [TimeSeq] depends on the `time` cmd type, so it should be removed from the list
    allCmdTypes.remove(StatusCmdType.time);

    await _showCmdTypesDialog(allCmdTypes);
  }

  Future<void> _onSave() async {
    final form = await _validateForm();
    if (form == null || !mounted) return;
    final spi = _buildSpi(form);
    if (spi.validate() case final error?) {
      Toast.error(_validationErrorMessage(error));
      return;
    }
    if (!await _persist(spi, form.pve, form.bmc)) return;
    if (!mounted) return;
    _reportSaved(form);
    // Saved either way — the address may well be one TLS is being set up for,
    // and refusing to store it would be this page deciding that for the user.
    // But it will not connect as it stands, and the switch that would let it
    // is on this same page under More, so saying so beats leaving them to find
    // out from the detail page's error.
    if (spi.monitorHttp?.needsInsecureOptIn == true) {
      Toast.warn(
        l10n.monitorHttpsRequired,
        body: l10n.monitorAllowInsecureHttpTip,
      );
    }
    context.pop();
  }

  /// The checks a save makes before anything is built, each saying what is
  /// wrong. Null when one refused; nothing on the form is changed.
  Future<_SaveForm?> _validateForm() async {
    final local = _local.value;
    // What is going to be dialled, which is what the checks below are about.
    // The switches themselves are stored as they are: this device parks both
    // methods rather than turning them off.
    final useSsh = _useSsh.value && !local;
    final useMonitorHttp = _useMonitorHttp.value && !local;
    final useKeyAuth = _useKeyAuth.value;
    final selectedKeyIds = useKeyAuth ? _keyIds.value : const <String>[];
    final liveKeysById = {
      for (final k in ref.read(privateKeyProvider).keys) k.id: k,
    };
    final selectedKeys = [
      for (final id in selectedKeyIds) ?liveKeysById[id],
    ];
    final hasMissingKey = selectedKeys.length != selectedKeyIds.length;

    // The SSH form is hidden when SSH is switched off, so there is nothing
    // there to validate — and requiring it is what used to make a
    // monitor-only server invent a host and a user named `monitor`.
    if (useSsh) {
      // Said rather than silently dropped: the chosen key was deleted from
      // another pane meanwhile, and going on would write a server with no
      // key and no word about why.
      if (hasMissingKey) {
        Toast.show('${libL10n.invalid}: ${libL10n.key}');
        return null;
      }
      final selectedProxyId = _routeMode.value == _SshRouteMode.proxy
          ? _proxyId.value
          : null;
      final isRetainedPendingProxy =
          selectedProxyId != null &&
          spi != null &&
          Stores.server.pendingProxyIdOf(spi!.id) == selectedProxyId;
      if (selectedProxyId != null &&
          !isRetainedPendingProxy &&
          !ref.read(sshProxyProvider).proxies.any((e) => e.id == selectedProxyId)) {
        Toast.show('${libL10n.invalid}: ${l10n.sshProxy}');
        return null;
      }
      final selectedTailscaleId = _routeMode.value == _SshRouteMode.tailscale
          ? _sshTailscaleAccountId.value
          : null;
      final isRetainedPendingTailscale =
          selectedTailscaleId != null &&
          spi != null &&
          Stores.server.pendingSshTailscaleIdOf(spi!.id) == selectedTailscaleId;
      if (selectedTailscaleId != null &&
          !isRetainedPendingTailscale &&
          !ref
              .read(tailscaleAccountProvider)
              .accounts
              .any((e) => e.id == selectedTailscaleId)) {
        Toast.show('${libL10n.invalid}: ${l10n.tailscaleAccount}');
        return null;
      }
      if (_ipController.text.isEmpty) {
        Toast.show('${libL10n.empty} ${libL10n.host}');
        return null;
      }
      if (!_hostReg.hasMatch(_ipController.text)) {
        Toast.show(l10n.invalidHostFormat);
        return null;
      }
      // Key auth switched on with no key picked and no password to fall back
      // on: refused before asking whether no authentication is meant.
      if (useKeyAuth &&
          selectedKeys.isEmpty &&
          _keyPath.value == null &&
          _passwordController.text.isEmpty) {
        Toast.show('${libL10n.empty}: ${libL10n.key}');
        return null;
      }
      // Either key source counts. A server imported with an IdentityFile has
      // a key and no password, and asking it to confirm "no authentication"
      // on every save would be asking about something that is not true.
      // An agent this build cannot reach is carried, not counted.
      final hasKey =
          selectedKeys.isNotEmpty ||
          _keyPath.value != null ||
          (sshAgentSupported && _identityAgent != null);
      if (!hasKey && _passwordController.text.isEmpty) {
        final ok = await context.showSheet<bool>(
          title: libL10n.attention,
          child: Text(libL10n.askContinue(l10n.useNoPwd)),
          actions: Btnx.cancelRedOk,
        );
        if (ok != true || !mounted) return null;
      }
      if (_routeMode.value == _SshRouteMode.jump &&
          _areInvalidJumpSelections(_jumpServers.value)) {
        Toast.show('${libL10n.invalid}: ${l10n.jumpServer}');
        return null;
      }
    }
    // Refused rather than dropped. A coordinate that does not parse is a typo
    // in something the user meant, and silently saving nothing there would
    // read as the field not working.
    final geoText = _geoCtrl.text.trim();
    final geo = GeoCoord.tryParse(geoText);
    if (geoText.isNotEmpty && geo == null) {
      Toast.show('${libL10n.invalid}: ${libL10n.location}');
      return null;
    }
    final pve = _pveConfigToSave(sshKeyId: selectedKeys.firstOrNull?.id);
    if (identical(pve, _pveInvalid)) return null;

    // Only the address is required, and only when the switch is on: there is
    // nothing to dial without it.
    if (useMonitorHttp && _monitorAddrCtrl.text.selfNotEmptyOrNull == null) {
      Toast.show('${libL10n.invalid}: Monitor URL');
      return null;
    }
    if (useMonitorHttp) {
      final monitorTsId = _monitorTailscaleAccountId.value;
      final isRetainedMonitorTs =
          monitorTsId != null &&
          spi != null &&
          Stores.server.pendingMonitorTailscaleIdOf(spi!.id) == monitorTsId;
      if (monitorTsId != null &&
          !isRetainedMonitorTs &&
          !ref
              .read(tailscaleAccountProvider)
              .accounts
              .any((e) => e.id == monitorTsId)) {
        Toast.show('${libL10n.invalid}: ${l10n.tailscaleAccount}');
        return null;
      }
    }

    final wol = _wolToSave();
    if (wol != null) {
      final wolValidation = wol.validate();
      if (!wolValidation.$2) {
        Toast.error(libL10n.fail, body: wolValidation.$1?.toString());
        return null;
      }
    }

    final bmc = _bmcToSave();
    if (bmc != null && !bmc.isComplete) {
      // Which half is missing, since `isComplete` is both and reporting either
      // as a bad address sent the user back to retype one that was fine.
      Toast.error(
        libL10n.fail,
        body: bmc.uri == null ? l10n.bmcAddrInvalid : l10n.bmcAccountUnset,
      );
      return null;
    }

    final moshBlockedByProxy = _isMoshBlockedByRoute();
    if (useSsh && _moshEnabled.value && !moshBlockedByProxy) {
      if (!isValidMoshPort(_moshPortCtrl.text)) {
        Toast.error(libL10n.fail, body: '${l10n.moshUdpPort}: 60000:61000');
        return null;
      }
      if (!isValidMoshServerPath(_moshServerPathCtrl.text)) {
        Toast.error(libL10n.fail, body: l10n.moshServerPath);
        return null;
      }
    }

    return (
      local: local,
      useSsh: useSsh,
      useMonitorHttp: useMonitorHttp,
      selectedKeyIds: [for (final k in selectedKeys) k.id],
      geo: geo,
      pve: pve,
      wol: wol,
      bmc: bmc,
    );
  }

  bool _isMoshBlockedByRoute() => switch (_routeMode.value) {
    _SshRouteMode.direct => false,
    _SshRouteMode.jump => _jumpServers.value.isNotEmpty,
    _SshRouteMode.proxy => _proxyId.value != null,
    _SshRouteMode.tailscale => _sshTailscaleAccountId.value != null,
    _SshRouteMode.command => _proxyCommandCtrl.text.trim().isNotEmpty,
  };

  WakeOnLanCfg? _wolToSave() {
    final wolEmpty =
        _wolMacCtrl.text.isEmpty &&
        _wolIpCtrl.text.isEmpty &&
        _wolPwdCtrl.text.isEmpty;
    return wolEmpty
        ? null
        : WakeOnLanCfg(
            mac: _wolMacCtrl.text,
            ip: _wolIpCtrl.text,
            pwd: _wolPwdCtrl.text.selfNotEmptyOrNull,
          );
  }

  BmcCfg? _bmcToSave() {
    // An address alone is not enough to reach a BMC, and a half-filled one
    // would poll forever against nothing — so it is all or nothing
    final bmcAddr = _bmcAddrCtrl.text.trim();
    return bmcAddr.isEmpty
        ? null
        : BmcCfg(
            addr: bmcAddr,
            credId: _bmcCredId.value,
            certSha256: _bmcCertAddr?.trim() == bmcAddr ? _bmcCert.value : null,
          );
  }

  /// The server the form describes, defaults applied once. Pure: nothing on
  /// the form is written.
  Spi _buildSpi(_SaveForm form) {
    final (:local, :selectedKeyIds, :geo, :wol, bmc: _, useSsh: _, useMonitorHttp: _, pve: _) = form;
    final proxyCommandText = _proxyCommandCtrl.text.trim();
    final custom = ServerCustom(
      preferTempDev: _preferTempDevCtrl.text.selfNotEmptyOrNull,
      tempIsCelsius: _tempIsCelsius.value,
      logoUrl: _logoUrlCtrl.text.selfNotEmptyOrNull,
      netDev: _netDevCtrl.text.selfNotEmptyOrNull,
      scriptDir: _scriptDirCtrl.text.selfNotEmptyOrNull,
      geo: geo,
      diskCountsNetwork: _diskCountsNetwork.value,
    );

    // Built from the fields whatever the switch says, and the switch travels
    // beside it as `monitorEnabled`. Off keeps the configuration — that is the
    // whole of what "off" means here — so turning a method back on is not a
    // retyping exercise. Only the address is required, and only when the
    // switch is on: there is nothing to dial without it.
    final monitorAddr = _monitorAddrCtrl.text.selfNotEmptyOrNull;
    final monitorHttp = monitorAddr == null
        ? null
        : MonitorHttpCredential(
            addr: monitorAddr,
            fallbackAddr: _monitorFallbackCtrl.text.selfNotEmptyOrNull,
            pwd: _monitorPwdCtrl.text.selfNotEmptyOrNull,
            // Not edited here: kept for the same agent only.
            // TODO: remove with `MonitorHttpCredential.legacyUser`.
            legacyUser: spi?.monitorHttp?.addr == monitorAddr
                ? spi?.monitorHttp?.legacyUser
                : null,
            // A pin names the certificate seen at one address: kept for that
            // address only, so another agent's first connection asks rather
            // than reporting a changed certificate.
            certSha256: _monitorCertAddr?.trim() == _monitorTlsAddr ? _monitorCert.value : null,
            allowInsecure: _monitorAllowInsecure.value,
            tailscaleAccountId: _monitorTailscaleAccountId.value != null &&
                    (ref
                            .read(tailscaleAccountProvider)
                            .accounts
                            .any((e) => e.id == _monitorTailscaleAccountId.value) ||
                        (spi != null &&
                            Stores.server.pendingMonitorTailscaleIdOf(spi!.id) ==
                                _monitorTailscaleAccountId.value))
                ? _monitorTailscaleAccountId.value
                : null,
          );

    // Same rule as the agent above: kept when switched off, and absent only
    // when there is no host to keep.
    final ssh = _ipController.text.trim().isEmpty
        ? null
        : SshCredential(
            ip: _ipController.text,
            port: int.tryParse(_portController.text) ?? 22,
            // Defaulted here and only here, whatever the switch says: a
            // parked configuration is still one somebody will turn back on.
            user: _usernameController.text.isEmpty
                ? 'root'
                : _usernameController.text,
            pwd: _passwordController.text.selfNotEmptyOrNull,
            keyId: selectedKeyIds.firstOrNull,
            keyIds: selectedKeyIds.isEmpty ? null : selectedKeyIds,
            // Carried through rather than rebuilt from the form: nothing on
            // this page can type a path, and dropping it on save would take
            // away the only credential an imported server has
            identityFiles: switch ((selectedKeyIds.isEmpty, _keyPath.value)) {
              (true, final path?) =>
                path == spi?.ssh?.resolvedIdentityFiles.firstOrNull
                    ? spi!.ssh!.resolvedIdentityFiles
                    : [path],
              _ => null,
            },
            identityAgent: _identityAgent,
            // Carried where this build shows no field, as the agent is.
            controlPath: controlMasterSupported
                ? _controlPathCtrl.text.trim().selfNotEmptyOrNull
                : spi?.ssh?.controlPath,
            // Carried where this build shows no agent, as the agent is.
            forwardAgent: sshAgentSupported
                ? _identityAgent != null && _forwardAgent.value
                : spi?.ssh?.forwardAgent ?? false,
            alterUrl: _altUrlController.text.selfNotEmptyOrNull,
            jumpIds:
                _routeMode.value == _SshRouteMode.jump &&
                    _jumpServers.value.isNotEmpty
                ? _jumpServers.value
                : null,
            proxyId:
                _routeMode.value == _SshRouteMode.proxy &&
                    _proxyId.value != null &&
                    (ref
                            .read(sshProxyProvider)
                            .proxies
                            .any((e) => e.id == _proxyId.value) ||
                        (spi != null &&
                            Stores.server.pendingProxyIdOf(spi!.id) ==
                                _proxyId.value))
                ? _proxyId.value
                : null,
            tailscaleAccountId:
                _routeMode.value == _SshRouteMode.tailscale &&
                    _sshTailscaleAccountId.value != null &&
                    (ref
                            .read(tailscaleAccountProvider)
                            .accounts
                            .any((e) => e.id == _sshTailscaleAccountId.value) ||
                        (spi != null &&
                            Stores.server.pendingSshTailscaleIdOf(spi!.id) ==
                                _sshTailscaleAccountId.value))
                ? _sshTailscaleAccountId.value
                : null,
            proxyCommand: _routeMode.value == _SshRouteMode.command
                ? proxyCommandText.selfNotEmptyOrNull
                : null,
            fileTransport: _fileTransport.value,
            allowLegacyAlgorithms: _allowLegacyAlgorithms.value,
            moshEnabled: _isMoshBlockedByRoute() ? false : _moshEnabled.value,
            moshPort: _isMoshBlockedByRoute()
                ? spi?.ssh?.moshPort
                : _moshPortCtrl.text.trim().selfNotEmptyOrNull,
            moshServerPath: _isMoshBlockedByRoute()
                ? spi?.ssh?.moshServerPath
                : _moshServerPathCtrl.text.trim().selfNotEmptyOrNull,
            moshPrediction: _moshPrediction.value,
          );

    return Spi(
      name: _nameController.text.isNotEmpty
          ? _nameController.text
          : local
          ? Platform.localHostname
          : (ssh?.ip ?? monitorHttp?.addr ?? ''),
      ssh: ssh,
      tags: _tags.value.isEmpty ? null : _tags.value.toList(),
      autoConnect: _autoConnect.value,
      custom: custom,
      wolCfg: wol,
      monitorHttp: monitorHttp,
      // Only meaningful with two to order. Storing it for a server with one
      // way in would leave a preference behind for a transport that is not
      // configured — which is exactly what `Spix.transport` then has to
      // ignore, so it is better never written.
      preferredTransport: ssh != null && monitorHttp != null
          ? (_preferMonitorHttp.value
                ? ServerTransport.monitorHttp
                : ServerTransport.ssh)
          : null,
      sshEnabled: _useSsh.value,
      monitorEnabled: _useMonitorHttp.value,
      local: local,
      envs: _env.value.isEmpty ? null : _env.value,
      id: _serverId,
      customSystemType: _systemType.value,
      disabledCmdTypes: _disabledCmdTypes.value.isEmpty
          ? null
          : _disabledCmdTypes.value.toList(),
    );
  }

  /// Writes [spi], its sudo password, and its PVE/BMC configs.
  /// False when it did not save, having said why.
  Future<bool> _persist(Spi spi, PveConfig? pve, BmcCfg? bmc) async {
    try {
      if (this.spi == null) {
        final existsIds = Stores.server.keys();
        if (existsIds.contains(spi.id)) {
          Toast.show('${l10n.sameIdServerExist}: ${spi.id}');
          return false;
        }
        if (!_persistPendingSudoPassword()) return false;
        await ref.read(serversProvider.notifier).addServer(spi);
      } else {
        if (!_persistPendingSudoPassword()) return false;
        await ref.read(serversProvider.notifier).updateServer(this.spi!, spi);
      }
      // A child of the server row, so only once that row exists.
      Stores.pve.put(spi.id, _pveKeepsPin(pve, spi));
      _persistLinkedBmc(spi, bmc);
      if (spi.tags case final savedTags? when savedTags.isNotEmpty) {
        ref
            .read(tagRegistryProvider(TagScope.server).notifier)
            .ensureRegistered(savedTags);
      }
    } on DuplicateNameException catch (e) {
      if (mounted) Toast.error(l10n.nameAlreadyExistsFmt(e.name));
      return false;
    } catch (e, s) {
      if (mounted) context.showErrSheet(e, s);
      return false;
    }
    return true;

  }

  void _persistLinkedBmc(Spi spi, BmcCfg? bmc) {
    if (!getIt.isRegistered<BmcTargetStore>()) return;
    final existing = Stores.bmcTarget.forServer(spi.id);
    if (bmc == null) {
      if (existing != null) Stores.bmcTarget.deleteById(existing.id);
    } else {
      final next = BmcTarget(
        id: existing?.id ?? ShortId.generate(),
        name: existing?.name.isNotEmpty == true ? existing!.name : spi.name,
        addr: bmc.addr,
        credId: bmc.credId,
        certSha256: bmc.certSha256,
        serverId: spi.id,
        // Keep existing BMC tags intact when editing the host; only seed
        // from the host's tags when creating a new linked target.
        tags: existing != null ? existing.tags : spi.tags,
      );
      if (existing != null) {
        Stores.bmcTarget.update(existing, next);
      } else {
        Stores.bmcTarget.put(next);
      }
    }
    if (mounted) {
      ref.read(bmcTargetsProvider.notifier).reload();
    }
  }

  /// Closes the funnel `edit opened` began, and is the one place that knows
  /// the whole shape of what was configured. Every value here is an enum or a
  /// flag this app defines -- no host, no name, no credential -- which is
  /// what makes "which combinations are actually used" answerable without
  /// any of them being about a particular server.
  void _reportSaved(_SaveForm form) {
    final (:useSsh, :useMonitorHttp, :local, :selectedKeyIds, :geo, pve: _, wol: _, bmc: _) = form;
    String auth() {
      if (selectedKeyIds.isNotEmpty || _keyPath.value != null) return 'key';
      if (_passwordController.text.isNotEmpty) return 'password';
      return 'none';
    }

    String via() => switch (_routeMode.value) {
      _SshRouteMode.jump when _jumpServers.value.isNotEmpty => 'jump',
      _SshRouteMode.proxy when _proxyId.value != null => 'ssh_proxy',
      _SshRouteMode.command when _proxyCommandCtrl.text.trim().isNotEmpty =>
        'proxy',
      _ => 'direct',
    };

    Diag.crumb(
      SbDiag.server,
      'edit saved',
      data: {
        'ssh': '$useSsh',
        'monitor': '$useMonitorHttp',
        'local': '$local',
        // The same two key sources the validation counts: a server imported
        // with an IdentityFile has its key in `_keyPath` and no `selectedKey`.
        // `none` is a real third answer -- the save asks the user to confirm
        // it and then goes ahead.
        if (useSsh) 'auth': auth(),
        if (useSsh) 'via': via(),
        if (useSsh) 'files': _fileTransport.value.name,
        // Whether one was typed, never what it was — a coordinate is where the
        // user's machine is.
        'geo': geo == null ? 'no' : 'yes',
      },
    );
  }
}

/// What [_Actions._validateForm] checked, for the rest of a save.
typedef _SaveForm = ({
  bool local,
  bool useSsh,
  bool useMonitorHttp,
  List<String> selectedKeyIds,
  GeoCoord? geo,
  PveConfig? pve,
  WakeOnLanCfg? wol,
  BmcCfg? bmc,
});

extension _Utils on _ServerEditPageState {
  void _markSSHConfigImportHandled() {
    Stores.setting.firstTimeReadSSHCfg.put(false);
  }

  /// Offers `~/.ssh/config` once, for the first server, when it has hosts:
  /// in the discovery sheet, where they are picked and their jumps come with
  /// them.
  Future<void> _checkSSHConfigImport() async {
    final hasExistingServers = ref.read(serversProvider).servers.isNotEmpty;
    var hasHosts = false;
    if (!hasExistingServers && await SshConfigDiscovery.isAvailable()) {
      try {
        hasHosts = (await const SshConfigDiscovery().discover()).hosts.isNotEmpty;
      } catch (e) {
        // Unreadable here, the sandboxed build's case: nothing to offer
        // unasked. Settings → SSH config import picks the file by hand.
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
        // The API as the server itself sees it, which every transport can
        // reach (`ServerTcpDialer`).
        if (_pveAddrCtrl.text.trim().isEmpty) {
          _pveAddrCtrl.text = PveConfig.localAddr;
        }
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final ctx = _pveKey.currentContext;
          final object = ctx?.findRenderObject();
          if (ctx == null || !ctx.mounted || object == null) return;
          // The page's own list only. `Scrollable.ensureVisible` walks every
          // scrollable above, physics or not — the home's tab `PageView`
          // included, which it leaves between two tabs.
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

    final ssh = spi.ssh;
    if (ssh != null) {
      _ipController.text = ssh.ip;
      _portController.text = ssh.port.toString();
      _usernameController.text = ssh.user;
      _passwordController.text = ssh.pwd ?? '';
      final storedIds = ssh.resolvedKeyIds;
      if (storedIds.isNotEmpty) {
        final existingIds = {
          for (final k in ref.read(privateKeyProvider).keys) k.id,
        };
        _useKeyAuth.value = true;
        _keyIds.value = [
          for (final id in storedIds)
            if (existingIds.contains(id)) id,
        ];
      }
      _keyPath.value = ssh.resolvedIdentityFiles.firstOrNull;
      _useAgent.value = ssh.identityAgent != null;
      _forwardAgent.value = ssh.forwardAgent;
      _identityAgentCtrl.text = switch (ssh.identityAgent) {
        null || SshCredential.authSock => '',
        final agent => agent,
      };
      _altUrlController.text = ssh.alterUrl ?? '';
      _jumpServers.value = ssh.resolvedJumpIds;
      final savedProxyId = ssh.proxyId?.trim();
      // Retain an unresolved/pending proxy ID so unrelated edits never drop it
      // or switch the route to Direct; cleared only on explicit route change
      // or confirmed proxy deletion.
      _proxyId.value =
          savedProxyId != null && savedProxyId.isNotEmpty ? savedProxyId : null;
      final savedTsId = ssh.tailscaleAccountId?.trim();
      _sshTailscaleAccountId.value =
          savedTsId != null && savedTsId.isNotEmpty ? savedTsId : null;
      _proxyCommandCtrl.text = ssh.proxyCommand ?? '';
      if (_jumpServers.value.isNotEmpty) {
        _routeMode.value = _SshRouteMode.jump;
      } else if (_proxyId.value != null) {
        _routeMode.value = _SshRouteMode.proxy;
      } else if (_sshTailscaleAccountId.value != null) {
        _routeMode.value = _SshRouteMode.tailscale;
      } else if (_proxyCommandCtrl.text.trim().isNotEmpty) {
        _routeMode.value = _SshRouteMode.command;
      } else {
        _routeMode.value = _SshRouteMode.direct;
      }
      _controlPathCtrl.text = ssh.controlPath ?? '';
      _fileTransport.value = ssh.fileTransport;
      _allowLegacyAlgorithms.value = ssh.allowLegacyAlgorithms;
      _moshEnabled.value = ssh.moshEnabled;
      _moshPortCtrl.text = ssh.moshPort ?? '';
      _moshServerPathCtrl.text = ssh.moshServerPath ?? '';
      _moshPrediction.value = ssh.moshPrediction;
    }

    /// List in dart is passed by pointer, so you need to copy it here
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

    final pve = Stores.pve.fetch(spi.id);
    if (pve != null) {
      _pveAddrCtrl.text = pve.addr;
      _pveUseToken.value = pve.auth == PveAuth.token;
      _pvePwdCtrl.text = pve.pwd ?? '';
      _pveTokenIdCtrl.text = pve.tokenId ?? '';
      _pveTokenSecretCtrl.text = pve.tokenSecret ?? '';
      _pveCert.value = pve.certSha256;
    }

    final monitorHttp = spi.monitorHttp;
    // The switch, which is configuration *and* the switch: a method with
    // nothing configured is off however the flag reads, and one that is
    // configured and switched off shows its fields under a section that says
    // it is off.
    //
    // Read as though the server were not this device: `sshOn`, `monitorOn`
    // and `transport` all answer "nothing is dialled" for one, and what the
    // form shows is what turning that off would bring back.
    final dialled = spi.copyWith(local: false);
    _local.value = spi.local;
    _useSsh.value = dialled.sshOn != null;
    _useMonitorHttp.value = dialled.monitorOn != null;
    _preferMonitorHttp.value = dialled.transport == ServerTransport.monitorHttp;
    if (monitorHttp != null) {
      _monitorAddrCtrl.text = monitorHttp.addr;
      _monitorFallbackCtrl.text = monitorHttp.fallbackAddr ?? '';
      _monitorPwdCtrl.text = monitorHttp.pwd ?? '';
      _monitorCert.value = monitorHttp.certSha256;
      _monitorCertAddr = monitorHttp.tlsAddr;
      _monitorAllowInsecure.value = monitorHttp.allowInsecure;
      final savedMonitorTsId = monitorHttp.tailscaleAccountId?.trim();
      _monitorTailscaleAccountId.value =
          savedMonitorTsId != null && savedMonitorTsId.isNotEmpty
          ? savedMonitorTsId
          : null;
    }

    final bmc = ref.read(bmcTargetsProvider).forServer(spi.id);
    if (bmc != null) {
      _bmcAddrCtrl.text = bmc.addr;
      _bmcCredId.value = bmc.credId;
      _bmcCert.value = bmc.certSha256;
      _bmcCertAddr = bmc.certSha256 != null ? bmc.addr.trim() : null;
    }

    final wol = spi.wolCfg;
    if (wol != null) {
      _wolMacCtrl.text = wol.mac;
      _wolIpCtrl.text = wol.ip;
      _wolPwdCtrl.text = wol.pwd ?? '';
    }

    _storedSecrets.addAll(
      [
        _passwordController,
        _pvePwdCtrl,
        _pveTokenSecretCtrl,
        _monitorPwdCtrl,
        _wolPwdCtrl,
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
    // Drop stale ids on open so deleted keys do not linger as phantom picks.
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
                    // At most one of the two — see `SshCredential.keyPath`
                    _keyPath.value = null;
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
