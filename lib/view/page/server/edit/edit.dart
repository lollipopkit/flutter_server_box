import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:choice/choice.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:fl_lib_scan/fl_lib_scan.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:icons_plus/icons_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/diag.dart';
import 'package:server_box/core/extension/bmc.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/local/server.dart';
import 'package:server_box/core/route.dart';
import 'package:server_box/core/ssh/agent.dart';
import 'package:server_box/core/ssh/control_master.dart';
import 'package:server_box/core/ssh/jump_chain.dart';
import 'package:server_box/core/ssh/mosh.dart';
import 'package:server_box/core/ssh_discovery/sources.dart';
import 'package:server_box/core/ssh_discovery/ssh_config.dart';
import 'package:server_box/core/tailscale/errors.dart';
import 'package:server_box/core/tailscale/manager.dart';
import 'package:server_box/core/tailscale/peers.dart';
import 'package:server_box/core/tailscale/tailcat_addr.dart';
import 'package:server_box/core/utils/app_auth.dart';
import 'package:server_box/core/utils/cert_fingerprint.dart';
import 'package:server_box/core/utils/sudo_password.dart';
import 'package:server_box/data/model/app/feature.dart';
import 'package:server_box/data/model/app/scripts/cmd_types.dart';
import 'package:server_box/data/model/bmc/bmc_cfg.dart';
import 'package:server_box/data/model/bmc/bmc_credential.dart';
import 'package:server_box/data/model/server/custom.dart';
import 'package:server_box/data/model/server/geo.dart';
import 'package:server_box/data/model/server/monitor/monitor_http_credential.dart';
import 'package:server_box/data/model/server/private_key_info.dart';
import 'package:server_box/data/model/server/pve_config.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/model/server/ssh_proxy.dart';
import 'package:server_box/data/model/server/system.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/model/server/wol_cfg.dart';
import 'package:server_box/data/provider/bmc/bmc_credential.dart';
import 'package:server_box/data/provider/bmc/targets.dart';
import 'package:server_box/data/provider/private_key.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/ssh_proxy.dart';
import 'package:server_box/data/provider/server/tailscale_account.dart';
import 'package:server_box/data/provider/tag_registry.dart';
import 'package:server_box/data/res/url.dart';
import 'package:server_box/data/store/entity_store.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/src/rust/api/bmc.dart';
import 'package:server_box/view/page/bmc/common.dart';
import 'package:server_box/view/page/bmc/credential/edit.dart';
import 'package:server_box/view/page/bmc/edit.dart';
import 'package:server_box/view/page/private_key/edit.dart';
import 'package:server_box/view/page/server/custom_cmds.dart';
import 'package:server_box/view/page/server/edit/sections.dart';
import 'package:server_box/view/page/ssh/proxy/edit.dart';
import 'package:server_box/view/page/tailscale/edit.dart';
import 'package:server_box/view/widget/cert_sheet.dart';
import 'package:server_box/view/widget/group_title.dart';
import 'package:server_box/view/widget/ssh_discovery/view.dart';
import 'package:server_box/view/widget/tag_manager_sheet.dart';
import 'package:server_box/view/widget/tailscale_peers_sheet.dart';

part 'actions.dart';
part 'widget.dart';

/// A group of the editor to open on arrival, for a page that sent the user
/// here to fill in that group.
enum ServerEditSection {
  /// Proxmox VE, from a server the Virtualization tab found running it.
  /// Gets the local API address when nothing is configured yet.
  pve,
}

enum _SshRouteMode { direct, jump, proxy, tailscale, command, tailcat }

/// What a new server's form starts with, from outside the app. Nothing
/// secret: see `AddServerLink`.
typedef ServerDraft = ({String? name, String? host, int? port, String? user});

final class ServerEditArgs {
  /// The server being edited. Null for a new one.
  final Spi? spi;

  /// Filled into a new server's form. Saved only by the user.
  final ServerDraft? draft;

  /// Pre-selects a userspace Tailscale account for SSH when drafting from a peer.
  final String? tailscaleAccountId;

  /// Pre-filled Tailcat peer address (`tc...`), opening the editor in Tailcat mode.
  final String? tailcatAddress;

  /// Opened and scrolled to once the page is laid out.
  final ServerEditSection? section;

  const ServerEditArgs(Spi this.spi, {this.section})
    : draft = null,
      tailscaleAccountId = null,
      tailcatAddress = null;

  const ServerEditArgs.draft(
    ServerDraft this.draft, {
    this.tailscaleAccountId,
  }) : spi = null,
       tailcatAddress = null,
       section = null;

  const ServerEditArgs.tailcat(String this.tailcatAddress)
    : spi = null,
      draft = null,
      tailscaleAccountId = null,
      section = null;
}

class ServerEditPage extends ConsumerStatefulWidget {
  final ServerEditArgs? args;

  const ServerEditPage({super.key, this.args});

  static const route = AppRoute<bool, ServerEditArgs>(
    page: ServerEditPage.new,
    path: '/servers/edit',
  );

  @visibleForTesting
  static Future<String?> Function(BuildContext context)?
      tailcatQrScannerOverride;

  @visibleForTesting
  static bool? tailcatAvailableOverride;

  @override
  ConsumerState<ServerEditPage> createState() => _ServerEditPageState();
}

class _ServerEditPageState extends ConsumerState<ServerEditPage>
    with AfterLayoutMixin {
  late Spi? spi = widget.args?.spi;
  late final String _serverId;
  final _nameController = TextEditingController();
  final _ipController = TextEditingController();
  final _altUrlController = TextEditingController();
  final _proxyCommandCtrl = TextEditingController();
  final _tailcatAddressCtrl = TextEditingController();
  final _tailcatDerpMapCtrl = TextEditingController();
  final _controlPathCtrl = TextEditingController();
  final _portController = TextEditingController();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _pve = PveSectionState();
  final _monitor = MonitorSectionState();
  final _bmc = BmcSectionState();
  final _wol = WolSectionState();
  final _preferTempDevCtrl = TextEditingController();
  final _logoUrlCtrl = TextEditingController();
  final _netDevCtrl = TextEditingController();
  final _scriptDirCtrl = TextEditingController();

  /// The coordinate, as `lat, lon` — see [GeoCoord.tryParse].
  ///
  /// One field rather than two, because that is the shape it gets pasted in:
  /// every map copies a place out as one string with both numbers in it.
  final _geoCtrl = TextEditingController();

  final _nameFocus = FocusNode();
  final _ipFocus = FocusNode();
  final _primaryColKey = GlobalKey();
  final _secondaryColKey = GlobalKey();
  final _proxyCommandFocus = FocusNode();
  final _portFocus = FocusNode();
  final _usernameFocus = FocusNode();

  late FocusScopeNode _focusScope;

  /// Whether stored-key authentication is switched on.
  final _useKeyAuth = ValueNotifier<bool>(false);

  /// Ordered stored [PrivateKeyInfo.id]s selected for SSH authentication.
  final _keyIds = ValueNotifier<List<String>>(const []);

  late final _keyAuthChanges = Listenable.merge([_useKeyAuth, _keyIds]);

  /// A key file on this machine, as `~/.ssh/config` named one — see
  /// `SshCredential.keyPath`. Not a selection among stored keys, which is what
  /// [_keyIds] is, and mutually exclusive with it.
  ///
  /// Held here so that opening an imported server and saving it does not
  /// quietly drop the key it was connecting with.
  final _keyPath = ValueNotifier<String?>(null);

  /// Whether the keys of an ssh-agent are offered, and which one
  /// (`SshCredential.identityAgent`); an empty field is `SSH_AUTH_SOCK`.
  final _useAgent = ValueNotifier(false);
  final _forwardAgent = ValueNotifier(false);
  final _identityAgentCtrl = TextEditingController();
  final _autoConnect = ValueNotifier(true);
  final _routeMode = ValueNotifier<_SshRouteMode>(_SshRouteMode.direct);
  final _jumpServers = <String>[].vn;
  final _proxyId = ValueNotifier<String?>(null);
  final _sshTailscaleAccountId = ValueNotifier<String?>(null);
  final _monitorTailscaleAccountId = ValueNotifier<String?>(null);
  late final bool _tailcatAvailable =
      ServerEditPage.tailcatAvailableOverride ??
      TailscaleManager.shared.isAvailable;

  /// Whether this device has a discovery source at all.
  late final _discoverable = availableSshDiscoveries().then(
    (sources) => sources.isNotEmpty,
  );

  /// Connection method for this server: SSH+shell (false) or monitor's HTTP
  /// API (true) — mutually exclusive, see the switch at the top of the form.
  /// The two ways in, each switched on independently.
  ///
  /// They used to be one boolean, because a server could carry exactly one.
  /// Both at once is now a configuration someone can ask for — an agent for
  /// status without a shell open, sshd for the things the agent has no
  /// endpoint for — so what is left of the old exclusivity is
  /// [_preferMonitorHttp], which orders them rather than excluding either.
  final _useSsh = ValueNotifier(true);
  final _useMonitorHttp = ValueNotifier(false);

  /// Which one is tried first. Only shown, and only stored, when both are on.
  final _preferMonitorHttp = ValueNotifier(false);

  /// Whether this server is the device the app runs on — see `Spi.local`.
  ///
  /// Beside the two switches rather than replacing them: turning it on hides
  /// both methods and keeps what they hold, so turning it back off is not a
  /// retyping exercise either.
  final _local = ValueNotifier(false);

  /// Which protocol this server's files move over — see [SshFileTransport].
  ///
  /// A field of the SSH credential rather than a preference, so it lives here
  /// beside `ProxyCommand` and the fallback address: all three are "how this
  /// one host has to be talked to", and none of them is a question the app can
  /// answer by itself.
  final _fileTransport = ValueNotifier(SshFileTransport.sftp);

  /// Whether this host is allowed the algorithms SSH has retired — see
  /// [SshCredential.allowLegacyAlgorithms]. Beside the file transport because
  /// it is the same kind of answer: a fact about one old host that the app
  /// cannot work out for itself.
  final _allowLegacyAlgorithms = ValueNotifier(false);
  final _moshEnabled = ValueNotifier(false);
  final _moshPrediction = ValueNotifier(MoshPrediction.adaptive);
  final _moshPortCtrl = TextEditingController();
  final _moshServerPathCtrl = TextEditingController();

  final _tempIsCelsius = ValueNotifier(false);

  /// [ServerCustom.diskCountsNetwork].
  final _diskCountsNetwork = ValueNotifier(false);
  final _env = <String, String>{}.vn;

  final _tags = <String>{}.vn;
  final _systemType = ValueNotifier<SystemType?>(null);
  final _disabledCmdTypes = <String>{}.vn;
  final _hasStoredSudoPassword = ValueNotifier<bool?>(null);
  String? _pendingSudoPassword;

  /// Fields [_initWithSpi] filled with a saved secret; see [_revealStored].
  final _storedSecrets = <TextEditingController>{};
  bool _sudoPasswordDirty = false;

  @override
  void initState() {
    super.initState();
    _serverId = widget.args?.spi?.id ?? ShortId.generate();
    if (widget.args?.tailcatAddress case final tailcatAddr?) {
      _tailcatAddressCtrl.text = tailcatAddr;
      _routeMode.value = _SshRouteMode.tailcat;
    }
    // The open half of a funnel that `edit saved` closes. Without it, giving
    // up partway through adding a server is indistinguishable from never
    // having started -- neither leaves a record of any kind.
    Diag.crumb(
      SbDiag.server,
      'edit opened',
      data: {'mode': widget.args?.spi == null ? 'new' : 'existing'},
    );
    _refreshStoredSudoPasswordState();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _ipController.dispose();
    _altUrlController.dispose();
    _proxyCommandCtrl.dispose();
    _tailcatAddressCtrl.dispose();
    _tailcatDerpMapCtrl.dispose();
    _controlPathCtrl.dispose();
    _portController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _pve.dispose();
    _monitor.dispose();
    _bmc.dispose();
    _wol.dispose();
    _preferTempDevCtrl.dispose();
    _logoUrlCtrl.dispose();
    _netDevCtrl.dispose();
    _scriptDirCtrl.dispose();
    _geoCtrl.dispose();

    _nameFocus.dispose();
    _ipFocus.dispose();
    _proxyCommandFocus.dispose();
    _portFocus.dispose();
    _usernameFocus.dispose();

    _useKeyAuth.dispose();
    _keyIds.dispose();
    _keyPath.dispose();
    _useAgent.dispose();
    _forwardAgent.dispose();
    _identityAgentCtrl.dispose();
    _autoConnect.dispose();
    _routeMode.dispose();
    _jumpServers.dispose();
    _proxyId.dispose();
    _sshTailscaleAccountId.dispose();
    _monitorTailscaleAccountId.dispose();
    _useSsh.dispose();
    _useMonitorHttp.dispose();
    _preferMonitorHttp.dispose();
    _local.dispose();
    _fileTransport.dispose();
    _allowLegacyAlgorithms.dispose();
    _moshEnabled.dispose();
    _moshPrediction.dispose();
    _moshPortCtrl.dispose();
    _moshServerPathCtrl.dispose();
    _tempIsCelsius.dispose();
    _diskCountsNetwork.dispose();
    _env.dispose();
    _tags.dispose();
    _systemType.dispose();
    _disabledCmdTypes.dispose();
    _hasStoredSudoPassword.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _focusScope = FocusScope.of(context);
  }

  @override
  Widget build(BuildContext context) {
    // The tip is about the form as a whole rather than any one field, so it
    // belongs beside the other page-level action rather than inside the
    // scrolling content, where it took a row of its own and moved away.
    final actions = <Widget>[
      // Only while adding. Sweeping the network for hosts is how someone with
      // an empty form finds what to put in it; on a server that already exists
      // it answers a question nobody is asking.
      if (spi == null)
        FutureBuilder(
          future: _discoverable,
          builder: (_, snap) =>
              snap.data == true ? _buildDiscoverBtn() : UIs.placeholder,
        ),
      _buildWriteScriptTip(),
      if (spi != null) _buildDelBtn(),
      // In the bar, beside the rest of what is done to this page rather than
      // floating over its last row. A form's last field was under the button
      // that saves it, and the agent's own settings page — the one this page's
      // neighbour opens — has always put Save here.
      _buildSaveBtn(),
    ];

    return Scaffold(
      appBar: CustomAppBar(title: Text(libL10n.edit), actions: actions),
      body: GestureDetector(
        onTap: () => _focusScope.unfocus(),
        child: _buildForm(),
      ),
    );
  }

  /// Breakpoint above which the form splits into two semantic columns
  /// (identity & connection on the left, behaviour & optional subsystems on the
  /// right) so wide windows use horizontal space without separating a toggle
  /// from the fields it governs.
  static const _kTwoColumnWidth = 920.0;

  Widget _buildForm() {
    // Read here rather than inside the group below: that one is rebuilt by a
    // notifier as well as by this method, and a `ref.watch` reached on the
    // notifier's path is one made outside a build.
    final servers = ref.watch(serversProvider);
    ref.listen(tagRegistryProvider(TagScope.server), _onTagRegistryChanged);
    final tagRegistry = ref.watch(tagRegistryProvider(TagScope.server));
    final proxies = ref.watch(sshProxyProvider).proxies;
    final tailscaleAccounts = ref.watch(tailscaleAccountProvider).accounts;
    final tagTile = TagTile(
      tags: _tags,
      allTags: tagRegistry.allNameSet,
      onEdit: _onEditTags,
    ).cardx;
    // Here for the same reason as the tags: the group is rebuilt by notifiers.
    final otherIsLocal = servers.servers.values.any(
      (e) => e.local && e.id != _serverId,
    );

    final primaryColumn = Column(
      key: _primaryColKey,
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Input(
          controller: _nameController,
          type: TextInputType.text,
          node: _nameFocus,
          onSubmitted: (_) => _focusScope.unfocus(),
          hint: libL10n.example,
          label: libL10n.name,
          icon: BoxIcons.bx_rename,
          obscureText: false,
          autoCorrect: true,
          suggestion: true,
        ),
        tagTile,
        _buildConnectionGroup(otherIsLocal: otherIsLocal),
        // In the order they are dialled, which is the order the list above is
        // in: a section that stayed put while its row moved would make the drag
        // look like it had done nothing.
        //
        // None of them for this device: nothing is dialled.
        ListenableBuilder(
          listenable: Listenable.merge([_preferMonitorHttp, _local]),
          builder: (_, _) => _local.value
              ? UIs.placeholder
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final method in _methodOrder)
                      _buildMethodSection(method, switch (method) {
                        _Method.monitorHttp => _buildMonitorHttpFields(),
                        _Method.ssh => Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [_buildSshConnFields(), _buildAuth()],
                        ),
                      }),
                  ],
                ),
        ),
      ],
    );

    Widget buildSecondaryColumn({required bool topAligned}) => Column(
      key: _secondaryColKey,
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildBehaviourGroup(topAligned: topAligned),
        _buildOptionalGroup(
          servers: servers.servers,
          proxies: proxies,
          tailscaleAccounts: tailscaleAccounts,
        ),
      ],
    );

    return LayoutBuilder(
      builder: (_, cons) {
        final twoColumn = cons.maxWidth >= _kTwoColumnWidth;
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            twoColumn ? 24 : 13,
            twoColumn ? 12 : 7,
            twoColumn ? 24 : 13,
            34,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: twoColumn ? 1120 : 620),
              child: twoColumn
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 53, child: primaryColumn),
                        const SizedBox(width: 22),
                        Expanded(
                          flex: 47,
                          child: buildSecondaryColumn(topAligned: true),
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        primaryColumn,
                        buildSecondaryColumn(topAligned: false),
                      ],
                    ),
            ),
          ),
        );
      },
    );
  }

  @override
  void afterFirstLayout(BuildContext context) {
    if (spi != null) {
      _initWithSpi(spi!);
      if (widget.args?.section case final section?) {
        _openSection(section);
      } else {
        _nameFocus.requestFocus();
      }
    } else if (widget.args?.draft case final draft?) {
      // A form someone else started; the SSH config offer below would
      // replace what it brought.
      _initWithDraft(
        draft,
        tailscaleAccountId: widget.args?.tailscaleAccountId,
      );
      _nameFocus.requestFocus();
    } else if (widget.args?.tailcatAddress != null) {
      _nameFocus.requestFocus();
    } else if (isDesktop && Stores.setting.firstTimeReadSSHCfg.fetch()) {
      _checkSSHConfigImport();
    } else {
      _nameFocus.requestFocus();
    }
  }
}
