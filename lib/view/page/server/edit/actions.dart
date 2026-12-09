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
      if (ssh.resolvedJumpIds.isEmpty) {
        _jumpServers.value = const [];
        _routeMode.value = _SshRouteMode.tailscale;
      }
    } else if (found.via.isEmpty &&
        ssh.proxyCommand == null &&
        _routeMode.value == _SshRouteMode.tailcat) {
      _routeMode.value = _SshRouteMode.direct;
    }
    if (ssh.controlPath case final path?) _controlPathCtrl.text = path;
    if (_nameController.text.isEmpty) _nameController.text = found.server.name;
  }

  void _initWithDraft(ServerDraft draft, {String? tailscaleAccountId}) {
    if (draft.host case final host?) _ipController.text = host;
    if (draft.port case final port?) _portController.text = '$port';
    if (draft.user case final user?) _usernameController.text = user;
    _nameController.text = draft.name ?? draft.host ?? '';
    final tsId = tailscaleAccountId?.trim();
    if (tsId != null && tsId.isNotEmpty) {
      _sshTailscaleAccountId.value = tsId;
      _routeMode.value = _SshRouteMode.tailscale;
    }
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

  Future<void> _onTapScanTailcatQr() async {
    final raw = ServerEditPage.tailcatQrScannerOverride != null
        ? await ServerEditPage.tailcatQrScannerOverride!(context)
        : (await BarcodeScannerPage.route.go(
            context,
            args: const BarcodeScannerPageArgs(
              formats: [BarcodeFormat.qrCode],
            ),
          ))?.text;
    if (!mounted || raw == null || raw.trim().isEmpty) return;

    final parsed = TailcatAddress.extractFromQr(raw);
    if (parsed == null ||
        !TailscaleManager.shared.verifyTailcatAddressIfAvailable(parsed)) {
      Toast.show(l10n.tailcatAddressInvalid);
      return;
    }

    _tailcatAddressCtrl.text = parsed;
    _storedSecrets.remove(_tailcatAddressCtrl);
  }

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
    final current = _bmc.credId.value;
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
      _bmc.credId.value = choice;
      return;
    }
    final created = await BmcCredentialEditPage.route.go(context);
    // Whatever the page saved, or null if it was left without saving. Read
    // rather than assumed: the picker must not point at a record that does not
    // exist, which the foreign key would refuse at save time anyway.
    if (!mounted) return;
    if (created is BmcCredential) _bmc.credId.value = created.id;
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
      args: SshProxyEditPageArgs(
        proxy: proxy,
        onOpenServer: (ctx, spi) => unawaited(
          ServerEditPage.route.go(ctx, args: ServerEditArgs(spi)),
        ),
      ),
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
        // TODO(#2107): compare route graph directly once ServerEditPage edits routes.
        if (current != null &&
            current.sameConfigAs(expected.copyWith(routes: const []))) {
          spi = current;
        }
      }
    }
  }

  Future<void> _onAddTailscaleAccount() async {
    TailscaleAccount? created;
    await TailscaleAccountEditPage.route.go(
      context,
      args: TailscaleAccountEditPageArgs(onSaved: (acc) => created = acc),
    );
    if (!mounted) return;
    if (created case final acc?) {
      _sshTailscaleAccountId.value = acc.id;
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
        if (_routeMode.value == _SshRouteMode.tailscale) {
          _routeMode.value = _SshRouteMode.direct;
        }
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
        // TODO(#2107): compare route graph directly once ServerEditPage edits routes.
        if (current != null &&
            current.sameConfigAs(expected.copyWith(routes: const []))) {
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
    TailscaleAccount? created;
    await TailscaleAccountEditPage.route.go(
      context,
      args: TailscaleAccountEditPageArgs(onSaved: (acc) => created = acc),
    );
    if (!mounted) return;
    if (created case final acc?) {
      _monitorTailscaleAccountId.value = acc.id;
    }
  }

  Future<void> _onPickSshTailscalePeer(TailscaleAccount account) async {
    final picked = await pickTailscalePeer(context, account: account);
    if (!mounted || picked == null) return;
    _ipController.text = picked.address;
    if (_nameController.text.trim().isEmpty) {
      _nameController.text = picked.peer.name;
    }
  }

  Future<void> _onPickMonitorTailscalePeer(TailscaleAccount account) async {
    final picked = await pickTailscalePeer(context, account: account);
    if (!mounted || picked == null) return;
    _monitor.addrCtrl.text = formatMonitorUrlForPeer(
      picked.address,
      existingUrl: _monitor.addrCtrl.text,
    );
    if (_nameController.text.trim().isEmpty) {
      _nameController.text = picked.peer.name;
    }
  }

  /// Fetches the certificate the BMC presents, shows it, and pins it if the
  /// user agrees.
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

  /// The same for the agent at the monitor URL; the pin is kept for that
  /// address only.
  Future<void> _onTapMonitorCert() async {
    final addr = _monitor.tlsAddr ?? _monitor.addrCtrl.text.trim();
    final uri = Uri.tryParse(addr);
    if (uri == null || uri.host.isEmpty || !uri.isScheme('https')) {
      Toast.error(libL10n.fail, body: l10n.monitorHttpsRequired);
      return;
    }
    final tsId = _monitorTailscaleAccountId.value?.selfNotEmptyOrNull;
    bool routeChanged() =>
        !mounted ||
        (_monitor.tlsAddr ?? _monitor.addrCtrl.text.trim()) != addr ||
        _monitorTailscaleAccountId.value?.selfNotEmptyOrNull != tsId;
    final pin = await _reviewCert(
      uri.host,
      uri.port,
      pinned: _monitor.pinnedCertFor(tailscaleAccountId: tsId),
      tailscaleAccountId: tsId,
      isStale: routeChanged,
    );
    if (pin == null || routeChanged()) return;
    _monitor.setPinnedCert(addr: addr, pin: pin, tailscaleAccountId: tsId);
  }

  Future<CertInfo> _fetchMonitorCertViaTailscale(
    TailscaleAccount account,
    String host,
    int port,
  ) async {
    const timeout = Duration(seconds: 15);
    final (:socket, :abort) = await TailscaleManager.shared
        .connectSocketWithAbort(
          account,
          host,
          port,
          timeout: timeout,
        );
    var timedOut = false;
    SecureSocket? secure;
    try {
      final handshake = SecureSocket.secure(
        socket,
        host: host,
        onBadCertificate: (_) => true,
      );
      unawaited(
        handshake.then<void>(
          (lateSock) {
            if (timedOut) lateSock.destroy();
          },
          onError: (Object _) {},
        ),
      );
      secure = await handshake.timeout(
        timeout,
        onTimeout: () {
          timedOut = true;
          abort();
          throw TimeoutException('Tailscale TLS cert fetch timed out', timeout);
        },
      );
      final peerCert = secure.peerCertificate;
      if (peerCert == null) {
        throw const SocketException('No TLS certificate presented by peer');
      }
      return certInfoOf(peerCert);
    } finally {
      timedOut = true;
      await secure?.close().catchError((Object _) {});
      abort();
    }
  }

  /// Reads the certificate [host]:[port] presents, shows it, and answers its
  /// fingerprint if the user accepts it; null otherwise.
  ///
  /// The connection here sends nothing — it exists only to read what the far
  /// end offers — so an impostor at that address learns no password from it.
  /// That is what makes it safe to accept any certificate for this one step,
  /// and it is the only step that does.
  Future<String?> _reviewCert(
    String host,
    int port, {
    String? pinned,
    String? tailscaleAccountId,
    bool Function()? isStale,
  }) async {
    final CertInfo info;
    try {
      final tsId = tailscaleAccountId?.trim();
      if (tsId != null && tsId.isNotEmpty) {
        final tsAccount =
            ref
                .read(tailscaleAccountProvider)
                .accounts
                .firstWhereOrNull((e) => e.id == tsId) ??
            Stores.tailscaleAccount.fetchOne(tsId);
        if (tsAccount == null) {
          Toast.error(
            libL10n.fail,
            body: TailscaleErr.defaultMessage(TailscaleErrType.accountNotFound),
          );
          return null;
        }
        info = await _fetchMonitorCertViaTailscale(tsAccount, host, port);
      } else {
        info = await bmcFetchServerCert(host: host, port: port);
      }
    } on TailscaleErr catch (e) {
      Toast.error(libL10n.fail, body: e.message);
      return null;
    } on BmcError catch (e) {
      Toast.error(libL10n.fail, body: e.message);
      return null;
    } catch (e) {
      Toast.error(libL10n.fail, body: '$e');
      return null;
    }
    if (!mounted || (isStale?.call() ?? false)) return null;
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

  /// Decides how SSH credentials will be persisted on save. Shared by
  /// [_hasPveLoginUser] and [_buildEffectiveSsh] so validation and persistence
  /// never disagree.
  _SshSaveMode _sshSaveMode({required bool useSsh}) {
    if (_routeMode.value != _SshRouteMode.tailcat) {
      return _ipController.text.trim().isNotEmpty
          ? _SshSaveMode.directForm
          : _SshSaveMode.none;
    }
    if (_tailcatAddressCtrl.text.trim().isNotEmpty) {
      return _SshSaveMode.tailcatForm;
    }
    if (!useSsh) {
      // Keep a parked, stripped Tailcat SSH record (e.g., restored from a plain
      // backup with SSH disabled) or an existing non-Tailcat SSH config when
      // the user merely switched to the Tailcat tab without entering an address.
      if (_isStoredTailcatRecord(spi?.ssh)) {
        return _SshSaveMode.parkedTailcatForm;
      }
      if (spi?.ssh != null) return _SshSaveMode.keepExisting;
      if (_tailcatDerpMapCtrl.text.trim().isNotEmpty) {
        return _SshSaveMode.parkedTailcatForm;
      }
    }
    return _SshSaveMode.none;
  }

  /// Whether saving leaves an SSH user for a PVE password login.
  bool get _hasPveLoginUser =>
      _sshSaveMode(useSsh: _useSsh.value && !_local.value) != _SshSaveMode.none;

  Future<void> _onTapForgetPveCert() async {
    // The dialog answers; this page clears the field it holds — see the
    // dialog rules in CLAUDE.md.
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
      case SpiValidationError.tailcatConflict:
        return l10n.tailcatConflict;
      case SpiValidationError.missingSshHost:
        return '${libL10n.empty} ${libL10n.host}';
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
    String? validatedSshTailscaleId =
        !useSsh &&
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
        : null;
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
      bool validateSelectedTailscale() {
        final selectedTailscaleId = _routeMode.value == _SshRouteMode.tailscale
            ? _sshTailscaleAccountId.value
            : null;
        if (_routeMode.value == _SshRouteMode.tailscale &&
            selectedTailscaleId == null) {
          Toast.show('${libL10n.empty}: ${l10n.tailscaleAccount}');
          return false;
        }
        final isRetainedPendingTailscale =
            selectedTailscaleId != null &&
            spi != null &&
            Stores.server.pendingSshTailscaleIdOf(spi!.id) ==
                selectedTailscaleId;
        if (selectedTailscaleId != null &&
            !isRetainedPendingTailscale &&
            !ref
                .read(tailscaleAccountProvider)
                .accounts
                .any((e) => e.id == selectedTailscaleId)) {
          Toast.show('${libL10n.invalid}: ${l10n.tailscaleAccount}');
          return false;
        }
        validatedSshTailscaleId = selectedTailscaleId;
        return true;
      }

      if (!validateSelectedTailscale()) return null;
      if (_routeMode.value == _SshRouteMode.tailcat) {
        final tailcatAddr = _tailcatAddressCtrl.text.trim();
        if (!TailscaleManager.shared.verifyTailcatAddressIfAvailable(
          tailcatAddr,
        )) {
          Toast.show(l10n.tailcatAddressInvalid);
          return null;
        }
        final derpUrl = _tailcatDerpMapCtrl.text.trim();
        if (!TailcatAddress.isValidDerpMapUrl(derpUrl)) {
          Toast.show(l10n.tailcatDerpMapUrlInvalid);
          return null;
        }
      } else {
        if (_ipController.text.isEmpty) {
          Toast.show('${libL10n.empty} ${libL10n.host}');
          return null;
        }
        if (!_hostReg.hasMatch(_ipController.text)) {
          Toast.show(l10n.invalidHostFormat);
          return null;
        }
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
        // Re-verify the selected Tailscale account in case sync deleted it
        // while the confirmation sheet was open.
        if (!validateSelectedTailscale()) return null;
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
    final liveSelectedKeyIds = [for (final k in selectedKeys) k.id];
    final (:ssh, mode: sshMode) = _buildEffectiveSsh(
      useSsh: useSsh,
      selectedKeyIds: liveSelectedKeyIds,
      sshTailscaleAccountId: validatedSshTailscaleId,
    );
    final pve = switch (_pve.validate(
      hasSshUser: ssh != null,
      sshKeyId: ssh?.resolvedKeyIds.firstOrNull,
      stored: Stores.pve.fetch(spi?.id),
    )) {
      SectionValid(:final value) => value,
      SectionInvalid(:final error) => () {
        Toast.show(switch (error) {
          PveValidationError.missingSshUser =>
            '${libL10n.empty} ${libL10n.user}: ${l10n.pveAuthToken}',
          PveValidationError.invalidTokenId => l10n.pveTokenIdInvalid,
          PveValidationError.missingTokenSecret =>
            '${libL10n.empty} ${l10n.pveTokenSecret}',
        });
        return null;
      }(),
    };
    if (pve == null && _pve.addrCtrl.text.trim().isNotEmpty) return null;

    final monitorTsId = _monitorTailscaleAccountId.value;
    final isRetainedMonitorTs =
        monitorTsId != null &&
        spi != null &&
        Stores.server.pendingMonitorTailscaleIdOf(spi!.id) == monitorTsId;
    final hasValidMonitorTs =
        monitorTsId != null &&
        (isRetainedMonitorTs ||
            ref
                .read(tailscaleAccountProvider)
                .accounts
                .any((e) => e.id == monitorTsId));
    if (useMonitorHttp && monitorTsId != null && !hasValidMonitorTs) {
      Toast.show('${libL10n.invalid}: ${l10n.tailscaleAccount}');
      return null;
    }

    final monitorHttp = switch (_monitor.validate(
      enabled: useMonitorHttp,
      previous: spi?.monitorHttp,
      tailscaleAccountId: hasValidMonitorTs ? monitorTsId : null,
    )) {
      SectionValid(:final value) => value,
      SectionInvalid(:final error) => () {
        switch (error) {
          case MonitorValidationError.missingAddr:
            Toast.show('${libL10n.invalid}: Monitor URL');
        }
        return null;
      }(),
    };
    if (useMonitorHttp && monitorHttp == null) return null;

    final wolResult = _wol.validate();
    final WakeOnLanCfg? wol;
    switch (wolResult) {
      case SectionValid(:final value):
        wol = value;
      case SectionInvalid(:final error):
        Toast.error(libL10n.fail, body: error?.toString());
        return null;
    }

    final bmcResult = _bmc.validate();
    final BmcCfg? bmc;
    switch (bmcResult) {
      case SectionValid(:final value):
        bmc = value;
      case SectionInvalid(:final error):
        Toast.error(
          libL10n.fail,
          body: switch (error) {
            BmcValidationError.invalidAddr => l10n.bmcAddrInvalid,
            BmcValidationError.missingAccount => l10n.bmcAccountUnset,
          },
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
      selectedKeyIds: liveSelectedKeyIds,
      ssh: ssh,
      sshMode: sshMode,
      geo: geo,
      monitorHttp: monitorHttp,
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
    _SshRouteMode.tailcat => true,
  };

  String _defaultTailcatName() {
    final existingNames = {
      for (final s in ref.read(serversProvider).servers.values)
        if (s.id != _serverId) s.name,
    };
    const base = SshCredential.tailcatDisplayHost;
    if (!existingNames.contains(base)) return base;
    for (var i = 2;; i++) {
      final candidate = '$base-$i';
      if (!existingNames.contains(candidate)) return candidate;
    }
  }

  /// Builds the effective SSH credential and persistence mode for the current
  /// form state. Shared by [_validateForm] (for PVE password ownership) and
  /// [_buildSpi] so validation and persistence always inspect the same record.
  ({SshCredential? ssh, _SshSaveMode mode}) _buildEffectiveSsh({
    required bool useSsh,
    required List<String> selectedKeyIds,
    required String? sshTailscaleAccountId,
  }) {
    final proxyCommandText = _proxyCommandCtrl.text.trim();
    // Same rule as the agent above: kept when switched off, and absent only
    // when there is no host (or Tailcat peer) to keep. In Tailcat mode, never
    // read the hidden `_ipController` and always store an empty `ip`.
    final sshMode = _sshSaveMode(useSsh: useSsh);
    final tailcatAddrText = _tailcatAddressCtrl.text.trim();
    final tailcatDerpText = _tailcatDerpMapCtrl.text.trim();
    final isTailcat = sshMode == _SshSaveMode.tailcatForm;
    final isParkedTailcat = sshMode == _SshSaveMode.parkedTailcatForm;
    final ssh = switch (sshMode) {
      _SshSaveMode.none => null,
      _SshSaveMode.keepExisting => spi!.ssh,
      _SshSaveMode.directForm ||
      _SshSaveMode.tailcatForm ||
      _SshSaveMode.parkedTailcatForm => SshCredential(
        ip: (isTailcat || isParkedTailcat) ? '' : _ipController.text,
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
        tailscaleAccountId: sshTailscaleAccountId,
        proxyCommand: _routeMode.value == _SshRouteMode.command
            ? proxyCommandText.selfNotEmptyOrNull
            : null,
        tailcatAddress: isTailcat ? tailcatAddrText : null,
        tailcatDerpMapUrl: (isTailcat || isParkedTailcat)
            ? tailcatDerpText.selfNotEmptyOrNull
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
      ),
    };
    return (ssh: ssh, mode: sshMode);
  }

  /// The server the form describes, defaults applied once. Pure: nothing on
  /// the form is written.
  Spi _buildSpi(_SaveForm form) {
    final (
      :local,
      :ssh,
      :sshMode,
      :geo,
      :monitorHttp,
      :wol,
      selectedKeyIds: _,
      useSsh: _,
      bmc: _,
      useMonitorHttp: _,
      pve: _,
    ) = form;
    final custom = ServerCustom(
      preferTempDev: _preferTempDevCtrl.text.selfNotEmptyOrNull,
      tempIsCelsius: _tempIsCelsius.value,
      logoUrl: _logoUrlCtrl.text.selfNotEmptyOrNull,
      netDev: _netDevCtrl.text.selfNotEmptyOrNull,
      scriptDir: _scriptDirCtrl.text.selfNotEmptyOrNull,
      geo: geo,
      diskCountsNetwork: _diskCountsNetwork.value,
    );
    final isTailcat = sshMode == _SshSaveMode.tailcatForm;
    final isParkedTailcat = sshMode == _SshSaveMode.parkedTailcatForm;

    return Spi(
      name: _nameController.text.isNotEmpty
          ? _nameController.text
          : local
          ? Platform.localHostname
          : isTailcat
          ? _defaultTailcatName()
          : (ssh?.ip.trim().selfNotEmptyOrNull ??
                monitorHttp?.addr ??
                (isParkedTailcat ? _defaultTailcatName() : '')),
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

  /// Writes [spi], its sudo password, and its PVE/BMC configs atomically.
  /// False when it did not save, having said why.
  Future<bool> _persist(Spi spi, PveConfig? pve, BmcCfg? bmc) async {
    // What this save writes: a password set while it runs is still pending.
    final sudoPassword = _pendingSudoPassword;
    final updateSudoPassword = _sudoPasswordDirty;
    try {
      await ref.read(serversProvider.notifier).save(
        this.spi,
        spi,
        pve: PveSectionState.keepPinFor(pve, oldSpi: this.spi, nextSpi: spi),
        bmc: bmc,
        sudoPassword: sudoPassword,
        updateSudoPassword: updateSudoPassword,
      );
      if (updateSudoPassword && _pendingSudoPassword == sudoPassword) {
        _sudoPasswordDirty = false;
        _refreshStoredSudoPasswordState();
      }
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

  /// Closes the funnel `edit opened` began, and is the one place that knows
  /// the whole shape of what was configured. Every value here is an enum or a
  /// flag this app defines -- no host, no name, no credential -- which is
  /// what makes "which combinations are actually used" answerable without
  /// any of them being about a particular server.
  void _reportSaved(_SaveForm form) {
    final (
      :useSsh,
      :useMonitorHttp,
      :local,
      :selectedKeyIds,
      :geo,
      monitorHttp: _,
      pve: _,
      wol: _,
      bmc: _,
      ssh: _,
      sshMode: _,
    ) = form;
    String auth() {
      if (selectedKeyIds.isNotEmpty || _keyPath.value != null) return 'key';
      if (_passwordController.text.isNotEmpty) return 'password';
      return 'none';
    }

    String via() => switch (_routeMode.value) {
      _SshRouteMode.jump when _jumpServers.value.isNotEmpty => 'jump',
      _SshRouteMode.proxy when _proxyId.value != null => 'ssh_proxy',
      _SshRouteMode.tailscale when _sshTailscaleAccountId.value != null =>
        'tailscale',
      _SshRouteMode.command when _proxyCommandCtrl.text.trim().isNotEmpty =>
        'proxy',
      _SshRouteMode.tailcat when _tailcatAddressCtrl.text.trim().isNotEmpty =>
        'tailcat',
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

/// How [_ServerEditPageState._buildSpi] persists SSH credentials.
enum _SshSaveMode {
  none,
  directForm,
  tailcatForm,
  parkedTailcatForm,
  keepExisting,
}

/// What [_Actions._validateForm] checked, for the rest of a save.
typedef _SaveForm = ({
  bool local,
  bool useSsh,
  bool useMonitorHttp,
  List<String> selectedKeyIds,
  SshCredential? ssh,
  _SshSaveMode sshMode,
  GeoCoord? geo,
  MonitorHttpCredential? monitorHttp,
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
        _pve.ensureLocalAddr();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final ctx = _pve.key.currentContext;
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

  bool _isStoredTailcatRecord(SshCredential? ssh) {
    if (ssh == null) return false;
    return ssh.hasTailcat ||
        (ssh.ip.trim().isEmpty &&
            ssh.resolvedJumpIds.isEmpty &&
            (ssh.proxyId?.trim().isEmpty ?? true) &&
            (ssh.tailscaleAccountId?.trim().isEmpty ?? true) &&
            (ssh.proxyCommand?.trim().isEmpty ?? true));
  }

  void _initWithSpi(Spi spi) {
    _nameController.text = spi.name;

    final ssh = spi.ssh;
    if (ssh != null) {
      final isTailcatRecord = _isStoredTailcatRecord(ssh);
      _ipController.text = isTailcatRecord ? '' : ssh.ip;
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
      _tailcatAddressCtrl.text = ssh.tailcatAddress ?? '';
      _tailcatDerpMapCtrl.text = ssh.tailcatDerpMapUrl ?? '';
      if (_jumpServers.value.isNotEmpty) {
        _routeMode.value = _SshRouteMode.jump;
      } else if (_proxyId.value != null) {
        _routeMode.value = _SshRouteMode.proxy;
      } else if (_sshTailscaleAccountId.value != null) {
        _routeMode.value = _SshRouteMode.tailscale;
      } else if (_proxyCommandCtrl.text.trim().isNotEmpty) {
        _routeMode.value = _SshRouteMode.command;
      } else if (_tailcatAddressCtrl.text.trim().isNotEmpty || isTailcatRecord) {
        _routeMode.value = _SshRouteMode.tailcat;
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

    _pve.init(Stores.pve.fetch(spi.id));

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
    _monitor.init(monitorHttp);
    final savedMonitorTsId = monitorHttp?.tailscaleAccountId?.trim();
    _monitorTailscaleAccountId.value =
        savedMonitorTsId != null && savedMonitorTsId.isNotEmpty
        ? savedMonitorTsId
        : null;

    _bmc.init(ref.read(bmcTargetsProvider).forServer(spi.id));
    _wol.init(spi.wolCfg);

    _storedSecrets.addAll(
      [
        _passwordController,
        _tailcatAddressCtrl,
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
