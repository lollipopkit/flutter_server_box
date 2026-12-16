import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:fl_lib/fl_lib.dart';
import 'package:fl_lib_scan/fl_lib_scan.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:icons_plus/icons_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/cloudflare/errors.dart';
import 'package:server_box/core/cloudflare/manager.dart';
import 'package:server_box/core/diag.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/local/server.dart';
import 'package:server_box/core/route.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/ssh/agent.dart';
import 'package:server_box/core/ssh/mosh.dart'
    show isValidMoshPort, isValidMoshServerPath;
import 'package:server_box/core/ssh_discovery/sources.dart';
import 'package:server_box/core/ssh_discovery/ssh_config.dart';
import 'package:server_box/core/tailscale/manager.dart';
import 'package:server_box/core/tailscale/tailcat_addr.dart';
import 'package:server_box/core/utils/app_auth.dart';
import 'package:server_box/core/utils/cert_fingerprint.dart';
import 'package:server_box/core/utils/sudo_password.dart';
import 'package:server_box/data/model/app/feature.dart';
import 'package:server_box/data/model/app/scripts/cmd_types.dart';
import 'package:server_box/data/model/bmc/bmc_cfg.dart';
import 'package:server_box/data/model/bmc/bmc_credential.dart';
import 'package:server_box/data/model/route/credential.dart' as rc;

import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/route_graph.dart';
import 'package:server_box/data/model/route/route_ids.dart';
import 'package:server_box/data/model/server/custom.dart';
import 'package:server_box/data/model/server/geo.dart';
import 'package:server_box/data/model/server/private_key_info.dart';
import 'package:server_box/data/model/server/pve_config.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_proxy.dart' show SshProxy;
import 'package:server_box/data/model/server/system.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/model/server/wol_cfg.dart';
import 'package:server_box/data/provider/bmc/bmc_credential.dart';
import 'package:server_box/data/provider/bmc/targets.dart';
import 'package:server_box/data/provider/private_key.dart';
import 'package:server_box/data/provider/route/topology.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/tailscale_account.dart';
import 'package:server_box/data/provider/tag_registry.dart';
import 'package:server_box/data/res/url.dart';
import 'package:server_box/data/store/entity_store.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/src/rust/api/cloudflare.dart';
import 'package:server_box/view/page/bmc/common.dart';
import 'package:server_box/view/page/bmc/credential/edit.dart';
import 'package:server_box/view/page/bmc/edit.dart';
import 'package:server_box/view/page/private_key/edit.dart';
import 'package:server_box/view/page/route/nodes_page.dart' show nodeKindIcon;
import 'package:server_box/view/page/server/custom_cmds.dart';
import 'package:server_box/view/page/server/edit/host_route_hint.dart';
import 'package:server_box/view/page/server/edit/route_draft.dart';
import 'package:server_box/view/page/server/edit/route_editor.dart';
import 'package:server_box/view/page/server/edit/sections.dart';
import 'package:server_box/view/widget/cert_sheet.dart';
import 'package:server_box/view/widget/group_title.dart';
import 'package:server_box/view/widget/route_delete_confirm.dart';
import 'package:server_box/view/widget/ssh_discovery/view.dart';
import 'package:server_box/view/widget/tag_manager_sheet.dart';

part 'actions.dart';
part 'widget.dart';

/// A group of the editor to open on arrival, for a page that sent the user
/// here to fill in that group.
enum ServerEditSection {
  /// Proxmox VE, from a server the Virtualization tab found running it.
  /// Gets the local API address when nothing is configured yet.
  pve,
}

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

  /// Pre-filled Tailcat peer address (`tc...`), opening the editor in Advanced mode.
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

  @visibleForTesting
  static Future<CloudflareAccessApp?> Function(String host)?
  cloudflareDiscoverOverride;

  /// Whether QR scanning for Tailcat addresses is available on this platform
  /// (or overridden in tests).
  static bool get canScanTailcatQr =>
      isMobile || tailcatQrScannerOverride != null;

  /// Scans and validates a Tailcat QR code (or bare `tc...` payload).
  static Future<String?> scanTailcatQr(BuildContext context) async {
    final raw = tailcatQrScannerOverride != null
        ? await tailcatQrScannerOverride!(context)
        : (await BarcodeScannerPage.route.go(
            context,
            args: const BarcodeScannerPageArgs(
              formats: [BarcodeFormat.qrCode],
            ),
          ))?.text;
    if (raw == null || raw.trim().isEmpty) return null;
    final parsed = TailcatAddress.extractFromQr(raw);
    if (parsed == null ||
        !TailscaleManager.shared.verifyTailcatAddressIfAvailable(parsed)) {
      Toast.show(l10n.tailcatAddressInvalid);
      return null;
    }
    return parsed;
  }

  @override
  ConsumerState<ServerEditPage> createState() => _ServerEditPageState();
}

class _ServerEditPageState extends ConsumerState<ServerEditPage>
    with AfterLayoutMixin {
  late Spi? spi = widget.args?.spi;
  late final String _serverId;

  final _nameController = TextEditingController();
  final _ipController = TextEditingController();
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
  final _geoCtrl = TextEditingController();

  final _nameFocus = FocusNode();
  final _ipFocus = FocusNode();
  final _primaryColKey = GlobalKey();
  final _secondaryColKey = GlobalKey();
  final _portFocus = FocusNode();
  final _usernameFocus = FocusNode();

  late FocusScopeNode _focusScope;

  // --- Simple vs Advanced route state ---
  final _advancedMode = ValueNotifier<bool>(false);
  final _routeDraft = ValueNotifier<RouteDraftState>(const RouteDraftState());

  // Preserved owned IDs in Simple mode so saving keeps host keys & login devices.
  String? _simpleSshNodeId;
  String? _simpleSshCredId;
  String? _simpleSshAlias;
  String? _simpleMonitorNodeId;
  String? _simpleMonitorCredId;
  String? _simpleLocalNodeId;
  List<String> _simpleIdentityFiles = const [];
  String? _simpleHiddenIdentityAgent;

  final _useKeyAuth = ValueNotifier<bool>(false);
  final _keyIds = ValueNotifier<List<String>>(const []);
  late final _keyAuthChanges = Listenable.merge([_useKeyAuth, _keyIds]);
  final _keyPath = ValueNotifier<String?>(null);
  final _useAgent = ValueNotifier(false);
  final _forwardAgent = ValueNotifier(false);
  final _identityAgentCtrl = TextEditingController();

  final _autoConnect = ValueNotifier(true);
  late final bool _tailcatAvailable =
      ServerEditPage.tailcatAvailableOverride ??
      TailscaleManager.shared.isAvailable;

  late final _discoverable = availableSshDiscoveries().then(
    (sources) => sources.isNotEmpty,
  );

  // Simple mode toggles
  final _useSsh = ValueNotifier(true);
  final _useMonitorHttp = ValueNotifier(false);
  final _preferMonitorHttp = ValueNotifier(false);
  final _local = ValueNotifier(false);

  // SshUsage (shared by Simple and Advanced modes)
  final _fileTransport = ValueNotifier(SshFileTransport.sftp);
  final _moshEnabled = ValueNotifier(false);
  final _moshPrediction = ValueNotifier(MoshPrediction.adaptive);
  final _moshPortCtrl = TextEditingController();
  final _moshServerPathCtrl = TextEditingController();

  final _tempIsCelsius = ValueNotifier(false);
  final _diskCountsNetwork = ValueNotifier(false);
  final _env = <String, String>{}.vn;
  final _tags = <String>{}.vn;
  final _systemType = ValueNotifier<SystemType?>(null);
  final _disabledCmdTypes = <String>{}.vn;
  final _hasStoredSudoPassword = ValueNotifier<bool?>(null);
  String? _pendingSudoPassword;

  final _storedSecrets = <TextEditingController>{};
  final _persistedCredIdsWithPwd = <String>{};
  final _clearedPendingViaNodeIds = <String>{};
  Map<String, rc.Credential>? _initialOwnedCredentials;
  Map<String, Node>? _initialOwnedNodes;
  bool _sudoPasswordDirty = false;
  final _saving = ValueNotifier<bool>(false);

  // Simple-mode inline host route hint & opt-in Cloudflare Access probe state.
  final _cfProbing = ValueNotifier<bool>(false);
  final _cfVerifiedApp =
      ValueNotifier<({String host, String authDomain})?>(null);
  final _dismissedSshHintKey = ValueNotifier<String?>(null);
  final _dismissedMonHintKey = ValueNotifier<String?>(null);
  int _cfProbeSeq = 0;
  String? _cfProbingHost;

  @override
  void initState() {
    super.initState();
    _ipController.addListener(_onSshHostChanged);
    _monitor.addrCtrl.addListener(_onMonitorAddrChanged);
    _serverId = widget.args?.spi?.id ?? ShortId.generate();
    if (widget.args?.tailcatAddress?.trim() case final tailcatAddr?
        when tailcatAddr.isNotEmpty) {
      final tcNodeId = RouteDraftState.newId();
      final credId = RouteDraftState.newId();
      final sshNodeId = RouteDraftState.newId();
      _routeDraft.value = RouteDraftState(
        routes: [ServerRoute(nodeId: sshNodeId, enabled: true)],
        ownedNodes: {
          tcNodeId: TailcatNode(
            id: tcNodeId,
            ownerServerId: _serverId,
            address: tailcatAddr,
          ),
          sshNodeId: SshNode(
            id: sshNodeId,
            ownerServerId: _serverId,
            host: TailcatNode.displayHost,
            port: 22,
            credentialId: credId,
            via: tcNodeId,
          ),
        },
        ownedCredentials: {
          credId: rc.SshCredential(
            id: credId,
            ownerServerId: _serverId,
            user: 'root',
          ),
        },
      );
      _advancedMode.value = true;
    }
    Diag.crumb(
      SbDiag.server,
      'edit opened',
      data: {'mode': widget.args?.spi == null ? 'new' : 'existing'},
    );
    _refreshStoredSudoPasswordState();
  }

  @override
  void dispose() {
    _cfProbeSeq++;
    _ipController.removeListener(_onSshHostChanged);
    _monitor.addrCtrl.removeListener(_onMonitorAddrChanged);
    _nameController.dispose();
    _ipController.dispose();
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
    _portFocus.dispose();
    _usernameFocus.dispose();

    _advancedMode.dispose();
    _routeDraft.dispose();
    _saving.dispose();
    _useKeyAuth.dispose();
    _keyIds.dispose();
    _keyPath.dispose();
    _useAgent.dispose();
    _forwardAgent.dispose();
    _identityAgentCtrl.dispose();
    _autoConnect.dispose();
    _useSsh.dispose();
    _useMonitorHttp.dispose();
    _preferMonitorHttp.dispose();
    _local.dispose();
    _fileTransport.dispose();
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
    _cfProbing.dispose();
    _cfVerifiedApp.dispose();
    _dismissedSshHintKey.dispose();
    _dismissedMonHintKey.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _focusScope = FocusScope.of(context);
  }

  @override
  Widget build(BuildContext context) {
    final actions = <Widget>[
      if (spi == null)
        FutureBuilder(
          future: _discoverable,
          builder: (_, snap) =>
              snap.data == true ? _buildDiscoverBtn() : UIs.placeholder,
        ),
      _buildWriteScriptTip(),
      if (spi != null) _buildDelBtn(),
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

  static const _kTwoColumnWidth = 920.0;

  Widget _buildForm() {
    final servers = ref.watch(serversProvider);
    final routeNodes = ref.watch(routeNodesProvider);
    ref.watch(routeCredentialsProvider);
    ref.listen(tagRegistryProvider(TagScope.server), _onTagRegistryChanged);
    final tagRegistry = ref.watch(tagRegistryProvider(TagScope.server));
    final tagTile = TagTile(
      tags: _tags,
      allTags: tagRegistry.allNameSet,
      onEdit: _onEditTags,
    ).cardx;
    final nodesById = SpiRouteQuery.nodesByIdFor(
      servers.servers.values,
      routeNodes,
    );
    final otherIsLocal = servers.servers.values.any(
      (e) =>
          SpiRouteQuery.isLocalServer(e, nodesById: nodesById) &&
          e.id != _serverId,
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
        _buildConnectionSection(otherIsLocal: otherIsLocal),
      ],
    );

    Widget buildSecondaryColumn({required bool topAligned}) => Column(
      key: _secondaryColKey,
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildBehaviourGroup(topAligned: topAligned),
        _buildOptionalGroup(),
      ],
    );

    return _saving.listenVal(
      (saving) => FocusScope(
        canRequestFocus: !saving,
        child: AbsorbPointer(
          absorbing: saving,
          child: LayoutBuilder(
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
                    constraints: BoxConstraints(
                      maxWidth: twoColumn ? 1120 : 620,
                    ),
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
          ),
        ),
      ),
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
      return;
    }
    if (widget.args?.draft case final draft?) {
      _initWithDraft(
        draft,
        tailscaleAccountId: widget.args?.tailscaleAccountId,
      );
      _nameFocus.requestFocus();
      return;
    }
    if (widget.args?.tailcatAddress != null) {
      _nameFocus.requestFocus();
      return;
    }
    if (isDesktop && Stores.setting.firstTimeReadSSHCfg.get()) {
      unawaited(_checkSSHConfigImport());
    } else {
      _nameFocus.requestFocus();
    }
  }
}
