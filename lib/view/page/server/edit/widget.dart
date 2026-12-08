part of 'edit.dart';

/// One of the two ways into a server, as the connection list draws it.
enum _Method {
  monitorHttp,
  ssh;

  IconData get icon => switch (this) {
    _Method.monitorHttp => MingCute.web_line,
    _Method.ssh => Icons.terminal,
  };

  String get label => switch (this) {
    _Method.monitorHttp => l10n.monitorAgent,
    _Method.ssh => 'SSH',
  };

  /// What the method is, where it needs saying: the agent has to be
  /// installed first, and the docs say how.
  String? get tip => switch (this) {
    _Method.monitorHttp => l10n.monitorHttpTip(Urls.monitorAgentDoc),
    _Method.ssh => null,
  };
}

extension _Widgets on _ServerEditPageState {
  Widget _buildGroupTitle(String title, {String? tip}) =>
      GroupTitle(title, tip: tip);

  /// A line of explanation under a group, in the form's own voice.
  Widget _buildGroupNote(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(3, 0, 3, 7),
    child: Text(text, style: UIs.text12Grey),
  );

  // --- The two ways in ---

  /// The order the two methods are dialled in, first to last.
  List<_Method> get _methodOrder => _preferMonitorHttp.value
      ? const [_Method.monitorHttp, _Method.ssh]
      : const [_Method.ssh, _Method.monitorHttp];

  bool _methodOn(_Method method) => switch (method) {
    _Method.monitorHttp => _useMonitorHttp.value,
    _Method.ssh => _useSsh.value,
  };

  /// The address below an enabled connection method.
  String _methodSummary(_Method method) {
    if (!_methodOn(method)) return '';
    return switch (method) {
      _Method.monitorHttp => _monitor.addrCtrl.text.selfNotEmptyOrNull ?? '',
      _Method.ssh => [
        if (_ipController.text.trim().isNotEmpty)
          '${_usernameController.text.selfNotEmptyOrNull ?? 'root'}'
              '@${_ipController.text.trim()}'
              ':${_portController.text.selfNotEmptyOrNull ?? '22'}',
      ].join(),
    };
  }

  /// Both ways in, in the order they are dialled, each with its own switch.
  ///
  /// One list rather than two switches and a segmented control below them. The
  /// order *is* the list, so there is nothing to keep in step: a method that is
  /// off has no number, and the one at the top is the one that is tried first.
  ///
  /// Turning the last one off is allowed, and says so rather than being
  /// refused. What it produces is a server with no way in, which the save
  /// refuses through `Spix.validate` — a switch that will not move leaves the
  /// user guessing which of the two the app objected to.
  /// [otherIsLocal] is whether another server already is this device.
  Widget _buildConnectionGroup({required bool otherIsLocal}) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        _useSsh,
        _useMonitorHttp,
        _preferMonitorHttp,
        _local,
      ]),
      builder: (_, _) {
        // Offered where this build can read this device and no other server
        // already is it — two would be one machine polled twice under two
        // names. Kept on screen wherever this record already says it is one:
        // a server synced from a desktop has to be switchable back on a phone.
        final localRow =
            (LocalServer.isSupported && !otherIsLocal) || _local.value
            ? _buildLocalRow()
            : null;
        if (_local.value) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildGroupTitle(l10n.connection),
              ?localRow,
              _buildGroupNote(
                LocalServer.isSupported
                    ? l10n.localServerTip
                    : l10n.localServerUnsupported,
              ),
            ],
          );
        }

        final order = _methodOrder;
        final live = order.where(_methodOn).toList();
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildGroupTitle(l10n.connection),
            ?localRow,
            _buildGroupNote(l10n.connectionTip),
            ReorderableListView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              // The handle is drawn where the design puts it, at the start of
              // the row: the default listener wraps the whole tile, which on a
              // row carrying a switch means a long press anywhere picks it up.
              buildDefaultDragHandles: false,
              onReorderItem: (_, _) =>
                  _preferMonitorHttp.value = !_preferMonitorHttp.value,
              children: [
                for (final (at, method) in order.indexed)
                  _buildMethodRow(method, at: at, live: live),
              ],
            ),
            if (live.isEmpty) _buildGroupNote(l10n.transportNoneOn),
          ],
        );
      },
    );
  }

  /// The switch that makes this server the device the app runs on.
  ///
  /// Above the two methods rather than a third row among them: those are
  /// ordered and this is not, and while it is on they are not dialled at all.
  Widget _buildLocalRow() {
    return ListTile(
      leading: const Icon(Icons.computer),
      title: Text(l10n.thisDevice),
      subtitle: Text(
        Platform.localHostname,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: UIs.text12Grey,
      ),
      trailing: SwitchX(
        value: _local.value,
        onChanged: (v) => _local.value = v,
      ),
      onTap: () => _local.value = !_local.value,
    ).cardx;
  }

  Widget _buildMethodRow(
    _Method method, {
    required int at,
    required List<_Method> live,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final on = _methodOn(method);
    final ordinal = on ? '${live.indexOf(method) + 1}' : '—';
    final leads = on && live.firstOrNull == method;
    final summary = _methodSummary(method);

    return CardX(
      key: ValueKey(method),
      child: InkWell(
          // Tapping the row promotes it, so the order is reachable without a
          // drag: two rows are a long press and a short travel, which is a lot
          // of gesture for a choice between two things.
          onTap: () => _preferMonitorHttp.value =
              method == _Method.monitorHttp,
          child: Padding(
            // 5 rather than the design's 9, because Material's switch is not
            // the design's. `shrinkWrap` already dropped its tap target, and
            // what is left — `_kSwitchMinSize`, 40 — is still taller than the
            // two lines of text beside it, so the row's height is the switch's
            // and the padding is the only part of it this page decides.
            padding: const EdgeInsets.fromLTRB(7, 5, 13, 5),
            child: Row(
              children: [
                ReorderableDragStartListener(
                  index: at,
                  child: Icon(
                    Icons.drag_indicator,
                    size: 19,
                    color: UIs.textGrey.color,
                  ),
                ),
                const SizedBox(width: 9),
                Container(
                  width: 19,
                  height: 19,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: leads
                        ? scheme.primary
                        : scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    ordinal,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: leads
                          ? scheme.onPrimary
                          : on
                          ? null
                          : UIs.textGrey.color,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(width: 9),
                Icon(method.icon, size: 19, color: UIs.textGrey.color),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              method.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: on ? null : UIs.textGrey.color,
                              ),
                            ),
                          ),
                          if (method.tip case final tip?) ...[
                            const SizedBox(width: 5),
                            TipButton(tip, isMarkdown: true),
                          ],
                        ],
                      ),
                      if (summary.isNotEmpty)
                        Text(
                          summary,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: UIs.text12Grey,
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 9),
                SwitchX(
                  value: on,
                  onChanged: (val) => switch (method) {
                    _Method.monitorHttp => _useMonitorHttp.value = val,
                    _Method.ssh => _useSsh.value = val,
                  },
                ),
              ],
            ),
          ),
        ),
    );
  }

  /// One method's own fields, under a heading that says what it is for.
  ///
  /// The fields stay on the page when the switch is off — that is what off
  /// means — but a section that showed them with nothing to say about them
  /// would read as a method that is on, so what a switched-off section carries
  /// is one line saying they are kept.
  Widget _buildMethodSection(_Method method, Widget fields) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        _useSsh,
        _useMonitorHttp,
        _preferMonitorHttp,
      ]),
      builder: (_, _) {
        final title = method.label;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildGroupTitle(title, tip: method.tip),
            if (!_methodOn(method))
              _buildGroupNote(l10n.transportSectionOff)
            else
              fields,
          ],
        );
      },
    );
  }

  static const _kMaxRecommendedKeys = 3;

  Widget _buildAuth() {
    // Reads both sources: a server imported with an IdentityFile authenticates
    // with a key even though nothing is selected among the stored ones, and a
    // switch that showed "off" there would be describing the wrong thing.
    final switch_ = ListTile(
      title: Text(l10n.keyAuth),
      trailing: _useKeyAuth.listenVal(
        (useKey) => _keyPath.listenVal(
          (path) => SwitchX(
            value: useKey || path != null,
            onChanged: (on) {
              if (on) {
                // Already on by way of a file: leave the file alone rather
                // than adding an empty stored-key selection beside it
                if (path == null) _useKeyAuth.value = true;
              } else {
                _useKeyAuth.value = false;
                _keyIds.value = const [];
                _keyPath.value = null;
              }
            },
          ),
        ),
      ),
    );
    final password = Input(
      controller: _passwordController,
      obscureText: true,
      onReveal: _revealStored(_passwordController),
      type: TextInputType.text,
      label: libL10n.pwd,
      icon: Icons.password,
      suggestion: false,
      onSubmitted: (_) => _onSave(),
    );

    /// Keep static auth fields outside [ValueBuilder] to avoid rebuilding them.
    return _useKeyAuth.listenVal((on) {
      final children = <Widget>[switch_];
      if (on) {
        children.add(_buildKeyAuth());
      }
      children.add(_buildKeyPath());
      if (sshAgentSupported) children.add(_buildAgent());
      children.add(password);
      return Column(children: children);
    });
  }

  /// The key file an `~/.ssh/config` import pointed at, when there is one.
  ///
  /// Read-only: nothing on this page writes a path, and the field exists so a
  /// server imported with an `IdentityFile` shows what it authenticates with
  /// instead of an empty key picker. Clearing it is offered because the only
  /// other way off it is to pick a stored key, which not every setup wants.
  Widget _buildKeyPath() {
    return _keyPath.listenVal((path) {
      if (path == null) return UIs.placeholder;
      return ListTile(
        leading: const Icon(Icons.description),
        title: Text(path, style: UIs.text13),
        subtitle: Text(l10n.sshConfigImport, style: UIs.textGrey),
        trailing: IconButton(
          tooltip: libL10n.close,
          icon: const Icon(Icons.close, size: 20),
          onPressed: () => _keyPath.value = null,
        ),
      ).cardx;
    });
  }

  Widget _buildAgent() {
    return _useAgent.listenVal((on) {
      final toggle = ListTile(
        title: Text(l10n.sshAgent),
        trailing: SwitchX(value: on, onChanged: (v) => _useAgent.value = v),
      );
      if (!on) return toggle;
      return Column(
        children: [
          toggle,
          Input(
            controller: _identityAgentCtrl,
            type: TextInputType.text,
            label: 'IdentityAgent',
            hint: SshCredential.authSock,
            icon: Icons.cable,
            suggestion: false,
          ),
          _forwardAgent.listenVal(
            (forward) => ListTile(
              title: Text(l10n.sshAgentForward),
              trailing: SwitchX(
                value: forward,
                onChanged: (v) => _forwardAgent.value = v,
              ),
            ),
          ),
        ],
      );
    });
  }

  Widget _buildKeyAuth() => _buildKeyAuthFor(_keyIds);

  /// The private-key picker, parameterised by which selection it drives.
  ///
  /// Two independent SSH credentials can be on this page — the direct one and
  /// the tunnel's — and they must not share a selection.
  Widget _buildKeyAuthFor(ValueNotifier<List<String>> keyIds) {
    final pkis = ref.watch(privateKeyProvider).keys;
    final byId = {for (final k in pkis) k.id: k};
    return keyIds.listenVal((ids) {
      final selected = [for (final id in ids) ?byId[id]];
      final hasMissing = selected.length != ids.length;
      final tile = LayoutBuilder(
        builder: (context, cons) {
          final maxSummaryWidth = cons.maxWidth.isFinite
              ? math.min(180.0, math.max(72.0, cons.maxWidth * 0.42))
              : 160.0;
          return ListTile(
            leading: Icon(
              Icons.key,
              color: hasMissing ? Theme.of(context).colorScheme.error : null,
            ),
            title: Text(l10n.privateKey),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxSummaryWidth),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          selected.isEmpty
                              ? libL10n.empty
                              : selected.first.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: selected.isNotEmpty
                              ? UIs.text15
                              : UIs.text15.copyWith(color: UIs.textGrey.color),
                        ),
                      ),
                      if (selected.length > 1)
                        Text(' +${selected.length - 1}', style: UIs.text15),
                    ],
                  ),
                ),
                UIs.width7,
                const Icon(Icons.keyboard_arrow_right),
              ],
            ),
            onTap: () => _onTapPrivateKey(keyIds),
          ).cardx;
        },
      );
      if (!hasMissing && selected.length <= _kMaxRecommendedKeys) return tile;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          tile,
          if (hasMissing)
            _buildKeyWarning('${libL10n.invalid}: ${libL10n.key}'),
          if (selected.length > _kMaxRecommendedKeys)
            _buildTooManyKeysWarning(),
        ],
      );
    });
  }

  Widget _buildTooManyKeysWarning({
    EdgeInsetsGeometry padding = const EdgeInsets.fromLTRB(7, 2, 7, 7),
  }) => _buildKeyWarning(l10n.sshTooManyKeysWarning, padding: padding);

  Widget _buildKeyWarning(
    String message, {
    EdgeInsetsGeometry padding = const EdgeInsets.fromLTRB(7, 2, 7, 7),
  }) {
    final color = Theme.of(context).colorScheme.error;
    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.warning_amber_rounded, size: 16, color: color),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              message,
              style: UIs.text12Grey.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEnvs() {
    return _env.listenVal((val) {
      final subtitle = val.isEmpty
          ? null
          : Text(val.keys.join(','), style: UIs.textGrey);
      return ListTile(
        leading: const Icon(HeroIcons.variable),
        subtitle: subtitle,
        title: Text(l10n.envVars),
        trailing: const Icon(Icons.keyboard_arrow_right),
        onTap: () async {
          final res = await KvEditor.route.go(
            context,
            KvEditorArgs(data: spi?.envs ?? {}),
          );
          if (res == null) return;
          _env.value = res;
        },
      ).cardx;
    });
  }

  /// What this server does once it is reachable.
  ///
  /// Separate from the connection above because none of it is about getting
  /// there, and separate from `Optional` below because every server has an
  /// answer to all three whether or not anybody set one.
  Widget _buildBehaviourGroup({bool topAligned = false}) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        topAligned
            ? GroupTitle(
                l10n.behaviour,
                padding: const EdgeInsets.fromLTRB(3, 4, 3, 7),
              )
            : _buildGroupTitle(l10n.behaviour),
        ListTile(
          leading: const Icon(Icons.bolt),
          title: Text(l10n.autoConnect),
          trailing: _autoConnect.listenVal(
            (val) => SwitchX(
              value: val,
              onChanged: (val) {
                _autoConnect.value = val;
              },
            ),
          ),
        ).cardx,
        _buildSudoPassword(),
        _buildEnvs(),
      ],
    );
  }

  /// Everything a server can have and most do not.
  ///
  /// One `More` held fifteen entries in a flat list, so finding Wake on LAN
  /// meant reading past a logo URL and a coordinate. They are grouped by the
  /// question they answer and each group is folded, which also gives the four
  /// that are whole subsystems — PVE, the BMC, Wake on LAN, what the status
  /// script collects — a name on the page instead of a row in the middle of
  /// one.
  ///
  /// [ExpandTile] rather than a page each: a group's fields belong to the
  /// server being edited, and a page would be a second form with its own save.
  Widget _buildOptionalGroup({
    required Map<String, Spi> servers,
    required List<SshProxy> proxies,
    required List<TailscaleAccount> tailscaleAccounts,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildGroupTitle(l10n.optional),
        _buildOptionalTile(
          icon: Icons.tune,
          title: l10n.sshAdvanced,
          summary: Text(l10n.sshAdvancedTip),
          children: [
            _buildSshRoute(
              servers: servers,
              proxies: proxies,
              tailscaleAccounts: tailscaleAccounts,
            ),
            if (controlMasterSupported) _buildControlPath(),
            _buildFileTransport(),
            _buildAllowLegacyAlgorithms(),
            _buildMosh(),
            _buildScriptDir(),
            _buildSystemType(),
          ],
        ),
        _buildFallbacks(),
        _buildOptionalTile(
          icon: Icons.image_outlined,
          title: l10n.appearanceAndPlace,
          summary: Text(l10n.appearanceAndPlaceTip),
          children: [
            Input(
              controller: _logoUrlCtrl,
              type: TextInputType.url,
              icon: Icons.image,
              label: 'Logo URL',
              hint: 'https://example.com/logo.png',
              suggestion: false,
            ),
            _buildGeo(),
          ],
        ),
        // Where "remove temperature from the status script" is actually done,
        // which is what the detail page's advice on an unreadable section
        // points at.
        _buildOptionalTile(
          icon: MingCute.dashboard_line,
          title: l10n.statusCollection,
          summary: Text(l10n.statusCollectionTip),
          children: [
            _buildDisabledCmdTypes(),
            _buildCustomCmds(),
            _buildStorageCollection(),
            _buildCustomDev(),
          ],
        ),
        _buildOptionalTile(
          key: _pve.key,
          icon: MingCute.server_line,
          title: 'PVE',
          summary: const Text('Proxmox VE'),
          initiallyExpanded: widget.args?.section == ServerEditSection.pve,
          children: [_buildPVEs()],
        ),
        _buildOptionalTile(
          icon: MingCute.chip_line,
          title: 'BMC (Redfish)',
          // The mark, not the word: a right-aligned summary is a phrase read
          // at a glance, and this one is the same word in every locale. The
          // sentence is under the heading's `?`, first, because what matters
          // about this one is that nothing here is guaranteed and this is
          // where someone decides to turn it on.
          summary: Feature.bmc.mark(),
          tip: _withBetaTip(Feature.bmc, l10n.bmcTip),
          children: [_buildBmc()],
        ),
        _buildOptionalTile(
          icon: Icons.power_settings_new,
          title: 'Wake on LAN',
          summary: Feature.wakeOnLan.mark(),
          tip: _withBetaTip(Feature.wakeOnLan, l10n.wolTip),
          children: [_buildWOLs()],
        ),
      ],
    );
  }

  /// A folded group: what it is on the left, what it amounts to on the right,
  /// and its fields as rows below rather than inside it.
  ///
  /// [ExpandableTile] rather than `ExpandTile`, because an `ExpansionTile`
  /// holds its children inside itself: a card around it put the fields inside
  /// the header's card, and no card left the header the one row on this page
  /// without one. Every other row of this form is a card, and opening a group
  /// should add rows, not grow a box.
  ///
  /// [tip] is what the group used to spend a row of its own explaining. A
  /// whole tile for a paragraph nobody reads twice was the first thing inside
  /// two of these groups, above the fields they describe; on the heading it is
  /// one glyph, and it is there before the group is opened.
  /// [tip] led by the sentence that [feature] is in beta, while it is.
  String _withBetaTip(Feature feature, String tip) =>
      feature.beta ? '${l10n.betaTip}\n\n$tip' : tip;

  Widget _buildOptionalTile({
    required IconData icon,
    required String title,
    required Widget? summary,
    required List<Widget> children,
    String? tip,
    Key? key,
    bool initiallyExpanded = false,
  }) {
    return ExpandableTile(
      key: key,
      initiallyExpanded: initiallyExpanded,
      leading: Icon(icon),
      title: tip == null ? Text(title) : TipText(title, tip),
      summary: summary,
      children: children,
    );
  }

  Widget _buildSudoPassword() {
    return _hasStoredSudoPassword.listenVal((hasValue) {
      final subtitle = switch (hasValue) {
        true => Text(libL10n.configured, style: UIs.textGrey),
        false => Text(libL10n.empty, style: UIs.textGrey),
        null => Text(libL10n.loadingEllipsis, style: UIs.textGrey),
      };
      return ListTile(
        leading: const Icon(Icons.password),
        title: Text(libL10n.sudoPassword),
        subtitle: subtitle,
        trailing: const Icon(Icons.keyboard_arrow_right),
        onTap: _onTapSudoPassword,
      ).cardx;
    });
  }

  Widget _buildScriptDir() {
    return Input(
      controller: _scriptDirCtrl,
      type: TextInputType.text,
      label: '${l10n.remotePath} (Shell ${libL10n.install})',
      icon: Icons.folder,
      hint: '~/.config/server_box',
      suggestion: false,
    );
  }

  /// Where this server is, when the app has no way to find out.
  ///
  /// The tip is its own row because [Input] takes a label rather than a
  /// widget, so there is nowhere in the field itself to say what the numbers
  /// are for — and "Location" on a page full of addresses reads as another
  /// one.
  Widget _buildGeo() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(
          leading: const Icon(MingCute.question_line),
          title: TipText(libL10n.location, l10n.locationTip),
        ).cardx,
        Input(
          controller: _geoCtrl,
          // The plain text keyboard, not a numeric one. Android's numeric IME
          // offers digits, `-` and `.` and neither a comma nor a space — so
          // with `numberWithOptions` the only thing that could be typed here
          // was `39.9042116.4074`, which does not parse, and saving is now
          // refused rather than silently dropped. The comment that used to sit
          // here said this and the code did the opposite.
          type: TextInputType.text,
          icon: Icons.public,
          label: '${libL10n.location} (lat, lon)',
          hint: '39.9042, 116.4074',
          suggestion: false,
        ),
      ],
    );
  }

  Widget _buildCustomDev() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildGroupTitle(l10n.specifyDev, tip: l10n.specifyDevTip),
        Input(
          controller: _preferTempDevCtrl,
          type: TextInputType.text,
          label: libL10n.temperature,
          icon: MingCute.low_temperature_line,
          hint: 'nvme-pci-0400',
          suggestion: false,
        ),
        _tempIsCelsius.listenVal(
          (v) => ListTile(
            leading: const Icon(Icons.thermostat),
            title: TipText('${libL10n.temperature} (°C)', l10n.tempIsCelsiusTip),
            trailing: SwitchX(
              value: v,
              onChanged: (val) => _tempIsCelsius.value = val,
            ),
            onTap: () => _tempIsCelsius.value = !v,
          ).cardx,
        ),
        Input(
          controller: _netDevCtrl,
          type: TextInputType.text,
          label: libL10n.net,
          icon: ZondIcons.network,
          hint: 'eth0',
          suggestion: false,
        ),
      ],
    );
  }

  Widget _buildSystemType() {
    return _systemType.listenVal((val) {
      return ListTile(
        leading: Icon(MingCute.laptop_2_line),
        title: Text(libL10n.system),
        trailing: ContextMenuButton(
          actions: () => [
            for (final (type, name) in [
              (null, libL10n.auto),
              (SystemType.linux, 'Linux'),
              (SystemType.bsd, 'BSD'),
              (SystemType.windows, 'Windows'),
            ])
              ContextMenuAction(
                text: name,
                checked: type == val,
                onTap: () => _systemType.value = type,
              ),
          ],
          child: ContextMenuButton.value(
            Text(
              val?.name ?? libL10n.auto,
              style: TextStyle(color: val == null ? Colors.grey : null),
            ),
          ),
        ),
      ).cardx;
    });
  }

  /// Where each enabled method is dialled when its address does not answer:
  /// another route to the same machine, such as a Tailscale or public one.
  Widget _buildFallbacks() {
    return ListenableBuilder(
      listenable: Listenable.merge([_useSsh, _useMonitorHttp, _local]),
      builder: (_, _) {
        final ssh = _useSsh.value;
        final monitor = _useMonitorHttp.value;
        if (_local.value || (!ssh && !monitor)) return UIs.placeholder;
        return _buildOptionalTile(
          icon: MingCute.link_line,
          title: l10n.fallbackAddrs,
          summary: ListenableBuilder(
            listenable: Listenable.merge([
              _altUrlController,
              _monitor.fallbackCtrl,
            ]),
            builder: (_, _) => Text(
              [
                if (ssh) _altUrlController.text.trim(),
                if (monitor) _monitor.fallbackCtrl.text.trim(),
              ].where((e) => e.isNotEmpty).join(' · '),
            ),
          ),
          children: [
            if (ssh)
              Input(
                controller: _altUrlController,
                type: TextInputType.url,
                icon: Icons.terminal,
                label: 'SSH',
                hint: 'user@ip:port',
                suggestion: false,
              ),
            if (monitor)
              Input(
                controller: _monitor.fallbackCtrl,
                type: TextInputType.url,
                icon: MingCute.web_line,
                label: 'Monitor URL',
                hint: 'https://100.64.0.1:3770',
                suggestion: false,
              ),
          ],
        );
      },
    );
  }

  Widget _buildProxyCommand() {
    final input = Input(
      controller: _proxyCommandCtrl,
      type: TextInputType.multiline,
      node: _proxyCommandFocus,
      label: 'ProxyCommand',
      icon: MingCute.command_line,
      hint: 'socat - PROXY:x.x.x.x:%h:%p,proxyport=5002',
      suggestion: false,
      maxLines: 3,
    );
    // On a phone the command runs in the Linux system, where `nc` and the
    // like have to be installed before anything can.
    final tip = isAndroid || isIOS ? l10n.proxyCommandMobileTip : null;
    if (tip == null) return input;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        input,
        ListTile(
          leading: const Icon(MingCute.question_line),
          title: TipText(libL10n.note, tip),
        ).cardx,
      ],
    );
  }

  Widget _buildControlPath() {
    return Input(
      controller: _controlPathCtrl,
      type: TextInputType.text,
      label: 'ControlPath',
      icon: Icons.hub_outlined,
      hint: '~/.ssh/cm-%C',
      suggestion: false,
    );
  }

  /// Which protocol this server's files move over.
  ///
  /// Offered rather than probed: opening an SFTP session and falling back when
  /// it fails would take a link that dropped, or an account that was locked,
  /// for a host with no subsystem — and answer the second failure instead of
  /// the first. Nobody has to come here unless SFTP does not work, and the
  /// browser's own failure says so when it does not.
  Widget _buildFileTransport() {
    // Follows the *SSH* switch. Nothing to set with SSH off: saving then
    // writes `ssh: null`, so a choice made here would be accepted, saved and
    // discarded without a word. It used to follow the monitor switch, which
    // was the same question only while the two were exclusive — a server
    // carrying both had its file transport hidden and could not be told to
    // use SCP.
    return _useSsh.listenVal((useSsh) {
      if (!useSsh) return UIs.placeholder;
      return _buildFileTransportTile();
    });
  }

  Widget _buildFileTransportTile() {
    return _fileTransport.listenVal((val) {
      return ListTile(
        leading: const Icon(MingCute.transfer_2_line),
        title: TipText(libL10n.file, l10n.sshFileTransportTip),
        trailing: ContextMenuButton(
          actions: () => [
            for (final (t, name) in [
              (SshFileTransport.sftp, 'SFTP'),
              (SshFileTransport.scp, 'SCP'),
            ])
              ContextMenuAction(
                text: name,
                checked: t == val,
                onTap: () => _fileTransport.value = t,
              ),
          ],
          child: ContextMenuButton.value(
            Text(val == SshFileTransport.scp ? 'SCP' : 'SFTP'),
          ),
        ),
      ).cardx;
    });
  }

  /// Whether this host is allowed the algorithms SSH has retired.
  ///
  /// Follows the *SSH* switch, for the file transport's reason: with SSH off
  /// the save writes `ssh: null`, so a choice made here would be accepted,
  /// saved and discarded without a word.
  ///
  /// A switch rather than something the app finds out for itself. The handshake
  /// is where the answer would be, and the only way to get there is to try a
  /// set the server has already refused — which for a host that *is* current
  /// means giving a stranger a list containing SHA-1 that they do not need.
  Widget _buildAllowLegacyAlgorithms() {
    return _useSsh.listenVal((useSsh) {
      if (!useSsh) return UIs.placeholder;
      return _allowLegacyAlgorithms.listenVal((val) {
        return ListTile(
          leading: const Icon(MingCute.lock_line),
          title: TipText(
            l10n.sshLegacyAlgorithms,
            l10n.sshLegacyAlgorithmsTip,
          ),
          trailing: SwitchX(
            value: val,
            onChanged: (v) => _allowLegacyAlgorithms.value = v,
          ),
          onTap: () => _allowLegacyAlgorithms.value = !val,
        ).cardx;
      });
    });
  }

  Widget _buildMosh() {
    return ListenableBuilder(
      listenable: Listenable.merge([
        _useSsh,
        _moshEnabled,
        _moshPrediction,
        _routeMode,
        _jumpServers,
        _proxyId,
        _sshTailscaleAccountId,
        _proxyCommandCtrl,
      ]),
      builder: (_, _) {
        if (!_useSsh.value) return UIs.placeholder;
        final blockedByProxy = switch (_routeMode.value) {
          _SshRouteMode.direct => false,
          _SshRouteMode.jump => _jumpServers.value.isNotEmpty,
          _SshRouteMode.proxy => _proxyId.value != null,
          _SshRouteMode.tailscale => _sshTailscaleAccountId.value != null,
          _SshRouteMode.command => _proxyCommandCtrl.text.trim().isNotEmpty,
        };
        final enabled = _moshEnabled.value && !blockedByProxy;
        final prediction = _moshPrediction.value;
        String predictionLabel(MoshPrediction mode) => switch (mode) {
          MoshPrediction.adaptive => l10n.moshPredictionAdaptive,
          MoshPrediction.always => l10n.moshPredictionAlways,
          MoshPrediction.never => l10n.moshPredictionNever,
        };
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(MingCute.signal_line),
              title: TipText(l10n.mosh, l10n.moshTip),
              subtitle: blockedByProxy
                  ? Text(l10n.moshUnavailableViaProxy, style: UIs.textGrey)
                  : null,
              trailing: SwitchX(
                value: enabled,
                onChanged: blockedByProxy
                    ? null
                    : (v) => _moshEnabled.value = v,
              ),
              onTap: blockedByProxy
                  ? null
                  : () => _moshEnabled.value = !_moshEnabled.value,
            ).cardx,
            if (enabled) ...[
              ListTile(
                leading: const Icon(MingCute.flash_line),
                title: Text(l10n.moshPrediction),
                trailing: ContextMenuButton(
                  actions: () => [
                    for (final mode in MoshPrediction.values)
                      ContextMenuAction(
                        text: predictionLabel(mode),
                        checked: mode == prediction,
                        onTap: () => _moshPrediction.value = mode,
                      ),
                  ],
                  child: ContextMenuButton.value(
                    Text(predictionLabel(prediction)),
                  ),
                ),
              ).cardx,
              Input(
                controller: _moshPortCtrl,
                icon: Icons.cable,
                label: l10n.moshUdpPort,
                hint: '60000:61000',
                suggestion: false,
              ),
              Input(
                controller: _moshServerPathCtrl,
                icon: MingCute.terminal_box_line,
                label: l10n.moshServerPath,
                hint: 'mosh-server',
                suggestion: false,
              ),
            ],
          ],
        );
      },
    );
  }

  /// The PVE address, how to log in, and the certificate that was confirmed.
  ///
  /// Token first: it is what a new configuration gets, and what PVE itself
  /// recommends for an app — its permissions are its own and it never asks for
  /// a TOTP code. The password stays for configurations that already use it.
  Widget _buildPVEs() {
    const addr = PveConfig.localAddr;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Input(
          controller: _pve.addrCtrl,
          type: TextInputType.url,
          icon: MingCute.web_line,
          label: 'URL',
          hint: addr,
          suggestion: false,
        ),
        _buildPveAuthMode(),
        _pve.useToken.listenVal((useToken) {
          if (useToken) return _buildPveToken();
          return _buildPvePassword();
        }),
        _buildPveCert(),
      ],
    );
  }

  Widget _buildPveAuthMode() {
    // A password login is the SSH user's; with no SSH host there is none, and
    // saving refuses it.
    return ListenableBuilder(
      listenable: Listenable.merge([_pve.useToken, _ipController]),
      builder: (_, _) => _buildPveAuthModeTile(_pve.useToken.value),
    );
  }

  Widget _buildPveAuthModeTile(bool useToken) {
    final token = l10n.pveAuthToken;
    final pwd = libL10n.pwd;
    return ListTile(
      leading: const Icon(MingCute.key_2_line),
      title: TipText(
        libL10n.login,
        useToken
            ? [
                l10n.pveTokenTip,
                l10n.pveTokenTipCreate,
                l10n.pveTokenTipHardware,
                l10n.pveTokenTipBackup,
                l10n.pveTokenTipStorage,
              ].join('\n')
            : l10n.pvePasswordAuthTip,
      ),
      trailing: ContextMenuButton(
        actions: () => [
          ContextMenuAction(
            text: token,
            checked: useToken,
            onTap: () => _pve.useToken.value = true,
          ),
          ContextMenuAction(
            text: pwd,
            checked: !useToken,
            enabled: _hasPveLoginUser,
            onTap: () => _pve.useToken.value = false,
          ),
        ],
        child: ContextMenuButton.value(Text(useToken ? token : pwd)),
      ),
    ).cardx;
  }

  Widget _buildPveToken() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Input(
          controller: _pve.tokenIdCtrl,
          type: TextInputType.text,
          icon: MingCute.user_2_line,
          label: l10n.pveTokenId,
          hint: 'root@pam!serverbox',
          suggestion: false,
        ),
        Input(
          controller: _pve.tokenSecretCtrl,
          type: TextInputType.visiblePassword,
          icon: MingCute.lock_line,
          label: l10n.pveTokenSecret,
          hint: 'xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx',
          obscureText: true,
          onReveal: _revealStored(_pve.tokenSecretCtrl),
          suggestion: false,
        ),
      ],
    );
  }

  /// The PVE password, only where the SSH login has none to lend: with a
  /// password there, that is what is sent.
  Widget _buildPvePassword() {
    final liveIds = {
      for (final k in ref.watch(privateKeyProvider).keys) k.id,
    };
    return ListenableBuilder(
      listenable: _keyAuthChanges,
      builder: (_, _) {
        final useKeyAuth =
            _useKeyAuth.value && _keyIds.value.any(liveIds.contains);
        if (!useKeyAuth) return UIs.placeholder;
        return Input(
          controller: _pve.pwdCtrl,
          type: TextInputType.visiblePassword,
          icon: MingCute.lock_line,
          label: l10n.pvePassword,
          hint: l10n.pvePasswordHint,
          obscureText: true,
          onReveal: _revealStored(_pve.pwdCtrl),
          suggestion: false,
        );
      },
    );
  }

  /// The certificate the user confirmed, and the way to make the next
  /// connection ask again.
  ///
  /// Nothing here sets it. PVE's certificate is seen when the app connects,
  /// through whichever transport the server uses — which this page cannot
  /// reach — so the confirmation is asked for there.
  Widget _buildPveCert() {
    return _pve.cert.listenVal((pinned) {
      final has = pinned != null && pinned.isNotEmpty;
      return ListTile(
        leading: Icon(has ? Icons.verified_user : MingCute.certificate_line),
        title: Text(l10n.bmcCert),
        subtitle: has
            ? SelectableText(
                'SHA-256: ${prettyCertFingerprint(pinned)}',
                style: UIs.textGrey,
              )
            : Text(l10n.pveCertUnpinned, style: UIs.textGrey),
        trailing: has
            ? Btn.icon(
                text: libL10n.delete,
                icon: const Icon(Icons.delete_outline),
                onTap: _onTapForgetPveCert,
              )
            : null,
      ).cardx;
    });
  }

  /// SSH+shell and monitor's HTTP API — peer ways of reaching this server
  /// (see `Spi.monitorHttp`'s doc comment), either or both.
  ///
  /// Two switches rather than the segmented control this replaced. Both at
  /// once is a real configuration: an agent that reports status without
  /// holding a shell open, and sshd for the things the agent has no endpoint
  /// for. What survives of the exclusivity is the order, which only has to be
  /// asked when there are two things to order.
  Widget _buildSshConnFields() {
    final hostField = Input(
      controller: _ipController,
      type: TextInputType.url,
      onSubmitted: (_) => _focusScope.requestFocus(_portFocus),
      node: _ipFocus,
      label: libL10n.host,
      icon: BoxIcons.bx_server,
      hint: 'example.com',
      suggestion: false,
    );
    final portField = Input(
      controller: _portController,
      type: TextInputType.number,
      node: _portFocus,
      onSubmitted: (_) => _focusScope.requestFocus(_usernameFocus),
      label: libL10n.port,
      icon: Bootstrap.number_123,
      hint: '22',
      suggestion: false,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _FieldPair(
          first: hostField,
          second: portField,
          firstFlex: 5,
          secondFlex: 3,
        ),
        Input(
          controller: _usernameController,
          type: TextInputType.text,
          node: _usernameFocus,
          label: libL10n.user,
          icon: Icons.account_box,
          hint: 'root',
          suggestion: false,
        ),
      ],
    );
  }

  /// The agent's own fields.
  ///
  /// Which of the last two rows is here is decided by the URL, because they
  /// answer questions only one scheme raises: a certificate to trust is an
  /// `https://` question, and permission to send a password in the clear is an
  /// `http://` one. Showing both put a switch on the page that could not
  /// matter whichever way it was set.
  ///
  /// Read as "anything that is not explicitly `http://`", so typing
  /// `https://…` never passes through the plaintext warning on its way: the
  /// callout appears when the user has actually declared plaintext, not while
  /// they are still typing the scheme.
  Widget _buildMonitorHttpFields() {
    const addr = 'https://127.0.0.1:3770';
    return ListenableBuilder(
      listenable: Listenable.merge([_monitor.addrCtrl, _monitor.fallbackCtrl]),
      builder: (_, _) {
        bool http(TextEditingController c) =>
            c.text.trim().toLowerCase().startsWith('http://');
        final plain = http(_monitor.addrCtrl);
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Input(
              controller: _monitor.addrCtrl,
              type: TextInputType.url,
              icon: MingCute.web_line,
              label: 'URL',
              hint: addr,
              suggestion: false,
            ),
            // Prefixed to say which password this is: the agent's own login,
            // not a system account's on the far host.
            Input(
              controller: _monitor.pwdCtrl,
              type: TextInputType.visiblePassword,
              icon: MingCute.lock_line,
              label: 'Monitor ${libL10n.pwd}',
              obscureText: true,
              onReveal: _revealStored(_monitor.pwdCtrl),
              suggestion: false,
            ),
            // Wherever either address is TLS — the pin is the agent's, and
            // `_monitor.tlsAddr` is the one of the two that is `https://`.
            // Never with neither: there would be no certificate to review,
            // and the pin of an earlier address to delete.
            if (_monitor.tlsAddr != null) _buildMonitorCert(),
            _buildMonitorTailscalePicker(),
            // The fallback is the same agent, so permission for plaintext is
            // asked whichever of the two is `http://`.
            if (plain || http(_monitor.fallbackCtrl)) _buildPlainHttpCallout(),
          ],
        );
      },
    );
  }

  /// The warning a plaintext URL raises, with the permission it is about
  /// inside it.
  ///
  /// `Allow HTTP` is not a setting that happens to sit near a warning — it *is*
  /// the warning's answer, and the app refuses to call a plain-http URL
  /// without it. Separated, the switch read as an option and the warning read
  /// as something that had already been decided.
  Widget _buildPlainHttpCallout() {
    final scheme = Theme.of(context).colorScheme;
    return CardX(
      // Lifted off the colour every other row uses. This is the one thing on
      // the page that is not a field but a warning about one, and on the card
      // colour it read as another field that had failed to draw.
      color: scheme.surfaceContainerHigh,
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  size: 19,
                  color: scheme.error,
                ),
                const SizedBox(width: 9),
                // Both lines beside the icon rather than the heading alone:
                // the icon marks the whole warning, and a body that started
                // back at the card's edge put the two halves of one paragraph
                // on two different margins.
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.plainHttpTitle,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        l10n.plainHttpEditTip,
                        style: UIs.text12Grey.copyWith(height: 1.5),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 9),
            // Inside the warning, not the next row of the form. Allowing
            // plain http *is* what the warning is about, and a switch below
            // the card would read as one more setting that happened to follow
            // it.
            Material(
              color: scheme.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(13),
              clipBehavior: Clip.hardEdge,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.monitorAllowInsecureHttp,
                            style: const TextStyle(fontSize: 14),
                          ),
                          Text(
                            l10n.monitorAllowInsecureHttpTip,
                            style: UIs.text12Grey,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 13),
                    _monitor.allowInsecure.listenVal(
                      (v) => SwitchX(
                        value: v,
                        onChanged: (val) {
                          _monitor.allowInsecure.value = val;
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCustomCmds() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildGroupTitle(l10n.customCmd),
        // No count and no preview: the commands are on the server, and this
        // page has not asked it. The editor is what reads them.
        ListTile(
          leading: const Icon(MingCute.command_line),
          title: Text(libL10n.edit),
          trailing: const Icon(Icons.keyboard_arrow_right),
          onTap: _onTapCustomItem,
        ).cardx,
        ListTile(
          leading: const Icon(MingCute.doc_line),
          title: Text(libL10n.doc),
          trailing: const Icon(Icons.open_in_new, size: 17),
          onTap: libL10n.customCmdDocUrl.launchUrl,
        ).cardx,
      ],
    );
  }

  Widget _buildStorageCollection() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildGroupTitle(libL10n.disk),
        _disabledCmdTypes.listenVal((_) {
          final diskInfoEnabled = !_isCmdGroupDisabled(_diskInfoCmdTypes);
          final diskHealthEnabled = !_isCmdGroupDisabled(_diskHealthCmdTypes);
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.storage),
                title: Text(libL10n.disk),
                subtitle: Text(
                  _diskInfoCmdTypes.map((e) => e.displayName).join(', '),
                  style: UIs.textGrey,
                ),
                trailing: SwitchX(
                  value: diskInfoEnabled,
                  onChanged: (value) {
                    _setCmdGroupDisabled(_diskInfoCmdTypes, !value);
                  },
                ),
                onTap: () {
                  _setCmdGroupDisabled(_diskInfoCmdTypes, diskInfoEnabled);
                },
              ).cardx,
              ListTile(
                leading: const Icon(MingCute.heartbeat_line),
                title: Text(l10n.diskHealth),
                subtitle: Text(
                  _diskHealthCmdTypes.map((e) => e.displayName).join(', '),
                  style: UIs.textGrey,
                ),
                trailing: SwitchX(
                  value: diskHealthEnabled,
                  onChanged: (value) {
                    _setCmdGroupDisabled(_diskHealthCmdTypes, !value);
                  },
                ),
                onTap: () {
                  _setCmdGroupDisabled(_diskHealthCmdTypes, diskHealthEnabled);
                },
              ).cardx,
            ],
          );
        }),
        _diskCountsNetwork.listenVal(
          (v) => ListTile(
            leading: const Icon(Icons.lan_outlined),
            title: TipText(l10n.diskCountsNetwork, l10n.diskCountsNetworkTip),
            trailing: SwitchX(
              value: v,
              onChanged: (val) => _diskCountsNetwork.value = val,
            ),
            onTap: () => _diskCountsNetwork.value = !v,
          ).cardx,
        ),
      ],
    );
  }

  Widget _buildDisabledCmdTypes() {
    return _disabledCmdTypes.listenVal((disabled) {
      return ListTile(
        leading: const Icon(Icons.disabled_by_default),
        title: Text('${libL10n.disabled} ${libL10n.cmd}'),
        subtitle: disabled.isEmpty
            ? null
            : Text(disabled.join(', '), style: UIs.textGrey),
        trailing: const Icon(Icons.keyboard_arrow_right),
        onTap: _onTapDisabledCmdTypes,
      );
    }).cardx;
  }

  Widget _buildBmc() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Input(
          controller: _bmc.addrCtrl,
          type: TextInputType.url,
          label: libL10n.addr,
          icon: MingCute.web_line,
          hint: 'https://10.0.0.9',
          suggestion: false,
        ),
        _buildBmcAccount(),
        _buildBmcCert(),
      ],
    );
  }

  /// Which account this server's BMC is opened with.
  ///
  /// A picker rather than a user and a password field, because the account is
  /// shared: BMCs are provisioned a rack at a time, so the same credentials
  /// open twenty of them. Typed per server, a rotation means twenty edits and
  /// no way to tell which one was missed.
  ///
  /// The subtitle says how many servers point at the record, since editing it
  /// here changes what all of them use.
  Widget _buildBmcAccount() {
    return _bmc.credId.listenVal((id) {
      // Watched rather than fetched: editing the account from the page this
      // tile opens has to be visible here when it returns.
      final creds = ref.watch(bmcCredentialProvider).creds;
      final cred = creds.firstWhereOrNull((e) => e.id == id);
      final shared = cred == null
          ? 0
          : ref.read(bmcCredentialProvider.notifier).serversUsing(cred.id);
      return ListTile(
        leading: Icon(
          cred == null ? Icons.person_off_outlined : Icons.person,
          color: cred == null ? Colors.orange : null,
        ),
        title: Text(l10n.bmcAccount),
        subtitle: Text(switch (cred) {
          null => l10n.bmcAccountUnset,
          final c when shared > 1 =>
            '${c.name} (${c.user}) - ${l10n.bmcAccountShared(shared)}',
          final c => '${c.name} (${c.user})',
        }, style: UIs.textGrey),
        trailing: cred == null
            ? const Icon(Icons.keyboard_arrow_right)
            : IconButton(
                tooltip: libL10n.edit,
                icon: const Icon(Icons.edit),
                // Awaited, and the result read back. That page can delete the
                // account, and leaving without doing so left `_bmcCredId`
                // naming a row that is gone: the tile rebuilt as "none picked"
                // from the provider while the value behind it did not move, so
                // the two disagreed with nothing on screen to say so, and Save
                // took a foreign key error out of the editor.
                onPressed: () async {
                  await BmcCredentialEditPage.route.go(
                    context,
                    args: BmcCredentialEditPageArgs(
                      cred: cred,
                      onOpenTarget: (ctx, target) => unawaited(
                        BmcTargetEditPage.route.go(
                          ctx,
                          args: BmcTargetEditArgs(target: target),
                        ),
                      ),
                    ),
                  );
                  if (!mounted) return;
                  final live = ref.read(bmcCredentialProvider).creds;
                  if (!live.any((e) => e.id == cred.id)) {
                    _bmc.credId.value = null;
                  }
                },
              ),
        onTap: _onTapBmcAccount,
      ).cardx;
    });
  }

  /// The certificate accepted for an agent the system does not trust. Tapping
  /// reads the one it presents now; connecting asks too, so nothing has to be
  /// set here.
  Widget _buildMonitorCert() {
    return _monitor.cert.listenVal((_) {
      // Rebuilt with the URL field (`_buildMonitorHttpFields`): a pin taken
      // at another address is not this one's.
      final pinned = _monitor.pinnedCertForCurrentAddr;
      final has = pinned != null && pinned.isNotEmpty;
      return ListTile(
        leading: Icon(has ? Icons.verified_user : MingCute.certificate_line),
        title: Text('Monitor ${l10n.bmcCert}'),
        subtitle: has
            ? SelectableText(
                'SHA-256: ${prettyCertFingerprint(pinned)}',
                style: UIs.textGrey,
              )
            : Text(l10n.pveCertUnpinned, style: UIs.textGrey),
        trailing: has
            ? Btn.icon(
                text: libL10n.delete,
                icon: const Icon(Icons.delete_outline),
                onTap: _monitor.clearCert,
              )
            : const Icon(Icons.keyboard_arrow_right),
        onTap: _onTapMonitorCert,
      ).cardx;
    });
  }

  /// The certificate the BMC presents, and whether it has been reviewed.
  ///
  /// A step of its own because it has to be: the TLS callbacks that decide
  /// whether to accept a certificate are synchronous, so the question cannot be
  /// put to anyone from inside them. Reviewing here means the check at request
  /// time answers by itself, with nothing to interrupt — see `cert_pin.dart`.
  Widget _buildBmcCert() {
    return ListenableBuilder(
      listenable: Listenable.merge([_bmc.cert, _bmc.addrCtrl]),
      builder: (_, _) {
        final pinned = _bmc.pinnedCertForCurrentAddr;
        final has = pinned?.isNotEmpty == true;
        return ListTile(
          leading: Icon(
            has ? Icons.verified_user : Icons.gpp_maybe,
            color: has ? null : Colors.orange,
          ),
          title: Text(l10n.bmcCert),
          subtitle: Text(
            has ? l10n.bmcCertPinned : l10n.bmcCertUnreviewed,
            style: UIs.textGrey,
          ),
          trailing: const Icon(Icons.keyboard_arrow_right),
          onTap: _onTapBmcCert,
        ).cardx;
      },
    );
  }

  Widget _buildWOLs() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Input(
          controller: _wol.macCtrl,
          type: TextInputType.text,
          label: 'MAC ${libL10n.addr}',
          icon: Icons.computer,
          hint: '00:11:22:33:44:55',
          suggestion: false,
        ),
        Input(
          controller: _wol.ipCtrl,
          type: TextInputType.text,
          label: 'IP ${libL10n.addr}',
          icon: ZondIcons.network,
          hint: '192.168.1.x',
          suggestion: false,
        ),
        Input(
          controller: _wol.pwdCtrl,
          type: TextInputType.text,
          obscureText: true,
          onReveal: _revealStored(_wol.pwdCtrl),
          label: libL10n.pwd,
          icon: Icons.password,
          suggestion: false,
        ),
      ],
    );
  }

  /// The one button that writes anything.
  ///
  /// A filled button rather than an icon, because it is the page's only
  /// outcome and the two icons beside it are not: `Delete` and the script tip
  /// are recognised by their glyphs, and a third glyph among them would be a
  /// save that looks like a third utility.
  Widget _buildSaveBtn() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 7),
      child: FilledButton(
        onPressed: _onSave,
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 17),
          visualDensity: VisualDensity.compact,
        ),
        child: Text(libL10n.save),
      ),
    );
  }

  Widget _buildMonitorTailscalePicker() {
    final accounts = ref.watch(tailscaleAccountProvider).accounts;
    return _monitorTailscaleAccountId.listenVal((selectedId) {
      final selected = accounts.firstWhereOrNull((e) => e.id == selectedId);
      final trimmedId = selectedId?.trim();
      final subtitle = selected != null
          ? selected.name
          : (trimmedId != null && trimmedId.isNotEmpty
                ? '${l10n.tailscaleAccount} ($trimmedId)'
                : l10n.sshRouteDirect);
      final accountTile = ListTile(
        leading: const Icon(Icons.hub_outlined),
        title: Text(l10n.tailscaleAccounts),
        subtitle: Text(
          subtitle,
          style: UIs.textGrey,
        ),
        trailing: const Icon(Icons.keyboard_arrow_right),
        onTap: _onTapMonitorTailscaleAccount,
      );
      if (selected == null) return accountTile.cardx;
      return CardX(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            accountTile,
            Divider(
              height: Hairline.thickness,
              thickness: Hairline.thickness,
              indent: 16,
              endIndent: 16,
              color: Hairline.color(context),
            ),
            ListTile(
              dense: true,
              leading: const Icon(Icons.devices_outlined, size: 20),
              title: Text(l10n.tailscalePickPeer),
              trailing: const Icon(Icons.chevron_right, size: 20),
              onTap: () => _onPickMonitorTailscalePeer(selected),
            ),
          ],
        ),
      );
    });
  }

  Widget _buildSshRoute({
    required Map<String, Spi> servers,
    required List<SshProxy> proxies,
    required List<TailscaleAccount> tailscaleAccounts,
  }) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        _routeMode,
        _jumpServers,
        _proxyId,
        _sshTailscaleAccountId,
        _proxyCommandCtrl,
      ]),
      builder: (context, _) {
        final mode = _routeMode.value;
        final scheme = Theme.of(context).colorScheme;
        final isNonDirect = mode != _SshRouteMode.direct;
        final summary = _sshRouteSummary(
          mode,
          servers: servers,
          proxies: proxies,
          tailscaleAccounts: tailscaleAccounts,
        );

        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.alt_route, size: 20),
                  UIs.width13,
                  Text(
                    l10n.sshRoute,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  UIs.width13,
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: isNonDirect
                              ? scheme.primaryContainer
                              : scheme.surfaceContainerHigh,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          summary,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: isNonDirect
                                ? scheme.onPrimaryContainer
                                : scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              UIs.height13,
              _buildSshRouteSegments(context, mode),
              if (mode != _SshRouteMode.direct) ...[
                UIs.height13,
                switch (mode) {
                  _SshRouteMode.direct => UIs.placeholder,
                  _SshRouteMode.jump => _buildJumpChoices(servers),
                  _SshRouteMode.proxy => _buildProxyChoices(context, proxies),
                  _SshRouteMode.tailscale => _buildTailscaleChoices(
                    context,
                    tailscaleAccounts,
                  ),
                  _SshRouteMode.command => _buildProxyCommand(),
                },
              ],
            ],
          ),
        ).cardx;
      },
    );
  }

  String _sshRouteSummary(
    _SshRouteMode mode, {
    required Map<String, Spi> servers,
    required List<SshProxy> proxies,
    required List<TailscaleAccount> tailscaleAccounts,
  }) {
    switch (mode) {
      case _SshRouteMode.direct:
        return l10n.sshRouteDirect;
      case _SshRouteMode.jump:
        final names = [
          for (final id in _jumpServers.value) ?servers[id]?.name,
        ];
        return names.isEmpty ? l10n.sshRouteJump : names.join(' → ');
      case _SshRouteMode.proxy:
        final id = _proxyId.value;
        if (id == null) return l10n.sshProxy;
        final proxy = proxies.firstWhereOrNull((e) => e.id == id);
        return proxy == null
            ? l10n.sshProxy
            : '${proxy.name} · ${proxy.type.label}';
      case _SshRouteMode.tailscale:
        final id = _sshTailscaleAccountId.value;
        if (id == null) return l10n.tailscaleAccounts;
        final account = tailscaleAccounts.firstWhereOrNull((e) => e.id == id);
        return account == null
            ? '${l10n.tailscaleAccount} ($id)'
            : account.name;
      case _SshRouteMode.command:
        return l10n.sshRouteCommand;
    }
  }

  Widget _buildSshRouteSegments(BuildContext context, _SshRouteMode current) {
    final scheme = Theme.of(context).colorScheme;
    final items = [
      (_SshRouteMode.direct, l10n.sshRouteDirect),
      (_SshRouteMode.jump, l10n.sshRouteJump),
      (_SshRouteMode.proxy, l10n.sshProxy),
      (_SshRouteMode.tailscale, l10n.tailscaleAccounts),
      (_SshRouteMode.command, l10n.sshRouteCommand),
    ];
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          for (final (mode, label) in items)
            Expanded(
              child: Material(
                color: current == mode
                    ? scheme.primaryContainer
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(9),
                child: InkWell(
                  borderRadius: BorderRadius.circular(9),
                  onTap: () => _routeMode.value = mode,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 8,
                      horizontal: 4,
                    ),
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: current == mode
                            ? FontWeight.w600
                            : FontWeight.w500,
                        color: current == mode
                            ? scheme.onPrimaryContainer
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildProxyChoices(BuildContext context, List<SshProxy> proxies) {
    final scheme = Theme.of(context).colorScheme;
    final selectedId = _proxyId.value;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final proxy in proxies) ...[
          Material(
            color: selectedId == proxy.id
                ? scheme.primaryContainer
                : scheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(11),
            child: InkWell(
              borderRadius: BorderRadius.circular(11),
              onTap: () {
                _proxyId.value = selectedId == proxy.id ? null : proxy.id;
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    Icon(
                      selectedId == proxy.id
                          ? Icons.radio_button_checked
                          : Icons.radio_button_off,
                      size: 18,
                      color: selectedId == proxy.id
                          ? scheme.primary
                          : scheme.onSurfaceVariant,
                    ),
                    UIs.width7,
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            proxy.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w500,
                              color: selectedId == proxy.id
                                  ? scheme.onPrimaryContainer
                                  : null,
                            ),
                          ),
                          Text(
                            proxy.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: UIs.text13Grey.copyWith(
                              color: selectedId == proxy.id
                                  ? scheme.onPrimaryContainer.withValues(
                                      alpha: 0.78,
                                    )
                                  : null,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        proxy.type.label,
                        style: const TextStyle(fontSize: 10.5),
                      ),
                    ),
                    IconButton(
                      tooltip: libL10n.edit,
                      icon: const Icon(Icons.edit, size: 18),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _onEditSshProxy(proxy),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
        ],
        OutlinedButton.icon(
          onPressed: _onAddSshProxy,
          icon: const Icon(Icons.add, size: 18),
          label: Text(libL10n.add),
        ),
      ],
    );
  }

  Widget _buildTailscaleChoices(
    BuildContext context,
    List<TailscaleAccount> accounts,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final selectedId = _sshTailscaleAccountId.value;
    final selectedAccount = accounts.firstWhereOrNull((e) => e.id == selectedId);
    final missingSelected =
        selectedId != null &&
        selectedId.trim().isNotEmpty &&
        !accounts.any((e) => e.id == selectedId);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (missingSelected) ...[
          Material(
            color: scheme.primaryContainer,
            borderRadius: BorderRadius.circular(11),
            child: InkWell(
              borderRadius: BorderRadius.circular(11),
              onTap: () => _sshTailscaleAccountId.value = null,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.radio_button_checked,
                      size: 18,
                      color: scheme.primary,
                    ),
                    UIs.width7,
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${l10n.tailscaleAccount} ($selectedId)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w500,
                              color: scheme.onPrimaryContainer,
                            ),
                          ),
                          Text(
                            libL10n.empty,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: UIs.text13Grey.copyWith(
                              color: scheme.onPrimaryContainer.withValues(
                                alpha: 0.78,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
        ],
        for (final account in accounts) ...[
          Material(
            color: selectedId == account.id
                ? scheme.primaryContainer
                : scheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(11),
            child: InkWell(
              borderRadius: BorderRadius.circular(11),
              onTap: () {
                _sshTailscaleAccountId.value =
                    selectedId == account.id ? null : account.id;
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    Icon(
                      selectedId == account.id
                          ? Icons.radio_button_checked
                          : Icons.radio_button_off,
                      size: 18,
                      color: selectedId == account.id
                          ? scheme.primary
                          : scheme.onSurfaceVariant,
                    ),
                    UIs.width7,
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            account.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w500,
                              color: selectedId == account.id
                                  ? scheme.onPrimaryContainer
                                  : null,
                            ),
                          ),
                          Text(
                            account.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: UIs.text13Grey.copyWith(
                              color: selectedId == account.id
                                  ? scheme.onPrimaryContainer.withValues(
                                      alpha: 0.78,
                                    )
                                  : null,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: libL10n.edit,
                      icon: const Icon(Icons.edit, size: 18),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _onEditTailscaleAccount(account),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
        ],
        if (selectedAccount != null)
          Row(
            children: [
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: () => _onPickSshTailscalePeer(selectedAccount),
                  icon: const Icon(Icons.devices_outlined, size: 18),
                  label: Text(l10n.tailscalePickPeer),
                ),
              ),
              UIs.width7,
              OutlinedButton.icon(
                onPressed: _onAddTailscaleAccount,
                icon: const Icon(Icons.add, size: 18),
                label: Text(libL10n.add),
              ),
            ],
          )
        else
          OutlinedButton.icon(
            onPressed: _onAddTailscaleAccount,
            icon: const Icon(Icons.add, size: 18),
            label: Text(libL10n.add),
          ),
      ],
    );
  }

  Widget _buildJumpChoices(Map<String, Spi> servers) {
    final srvs = servers.values
        .where((e) => e.id != spi?.id)
        .where((e) => !_isInvalidJumpSelection(e.id))
        .toList();
    if (srvs.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(
          libL10n.empty,
          textAlign: TextAlign.center,
          style: UIs.textGrey,
        ),
      );
    }
    final val = _jumpServers.value;
    final selectedSrvs = <Spi>[
      for (final id in val) ?srvs.firstWhereOrNull((e) => e.id == id),
    ];
    return Choice<Spi>(
      multiple: true,
      clearable: true,
      value: selectedSrvs,
      builder: (state, _) => Wrap(
        children: List<Widget>.generate(srvs.length, (index) {
          final item = srvs[index];
          final selectedIndex = val.indexOf(item.id);
          return ChoiceChipX<Spi>(
            key: ValueKey(item),
            label: selectedIndex == -1
                ? item.name
                : '${selectedIndex + 1}. ${item.name}',
            state: state,
            value: item,
            onSelected: (srv, on) {
              final next = List<String>.from(_jumpServers.value);
              if (on) {
                if (next.contains(srv.id)) return;
                if (next.length >= 2) {
                  Toast.show('${l10n.jumpServer}: 2');
                  return;
                }
                next.add(srv.id);
              } else {
                next.remove(srv.id);
              }
              _jumpServers.value = next;
            },
          );
        }),
      ),
    );
  }

  Widget _buildDiscoverBtn() {
    return IconButton(
      tooltip: l10n.discoverSshServers,
      onPressed: _onTapDiscover,
      icon: const Icon(Icons.radar),
    );
  }

  Widget _buildWriteScriptTip() {
    return ListenableBuilder(
      listenable: Listenable.merge([_useSsh, _local]),
      builder: (_, _) {
        if (!_useSsh.value || _local.value) return UIs.placeholder;
        return IconButton(
          tooltip: libL10n.attention,
          onPressed: () {
            context.showSheet(
              title: libL10n.attention,
              child: SimpleMarkdown(data: l10n.writeScriptTip),
              actions: Btnx.oks,
            );
          },
          icon: const Icon(Icons.tips_and_updates),
        );
      },
    );
  }

  Widget _buildDelBtn() {
    return IconButton(
      tooltip: libL10n.delete,
      onPressed: () async {
        final cur = spi;
        if (cur == null) return;
        // The dialog answers; this — which is on the page — acts on the answer
        // and then closes the page. Doing both from inside the button meant
        // two pops in a row from a callback that can see two navigators: the
        // dialog is on the root one, and this page may be inside a pane, so
        // whichever `pop` was written first decided which of the two closed.
        final confirmed = await context.showSheet<bool>(
          title: libL10n.attention,
          child: Text(
            libL10n.askContinue(
              '${libL10n.delete} ${libL10n.server}(${cur.name})',
            ),
          ),
          actions: Btn.ok(red: true).toList,
        );
        if (confirmed != true || !mounted) return;
        try {
          await ref.read(serversProvider.notifier).delServer(cur.id);
        } catch (e, s) {
          if (mounted) context.showErrSheet(e, s);
          return;
        }
        if (!mounted) return;
        context.pop(true);
      },
      icon: const Icon(Icons.delete),
    );
  }
}

/// Places two related form inputs side by side when the column is wide enough
/// (`>= 480px`) and stacks them vertically on narrower widths.
final class _FieldPair extends StatelessWidget {
  const _FieldPair({
    required this.first,
    required this.second,
    this.firstFlex = 1,
    this.secondFlex = 1,
  });

  final Widget first;
  final Widget second;
  final int firstFlex;
  final int secondFlex;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (_, cons) {
        if (cons.maxWidth < 480) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [first, second],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: firstFlex, child: first),
            const SizedBox(width: 2),
            Expanded(flex: secondFlex, child: second),
          ],
        );
      },
    );
  }
}
