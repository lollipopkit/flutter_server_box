import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/cloudflare/errors.dart';
import 'package:server_box/core/cloudflare/manager.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/route/dial_cancel.dart';
import 'package:server_box/core/route/route_dial_service.dart';
import 'package:server_box/core/ssh/control_master.dart';
import 'package:server_box/core/tailscale/manager.dart';
import 'package:server_box/core/tailscale/tailcat_addr.dart';
import 'package:server_box/data/model/route/credential.dart' as rc;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/route_graph.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_proxy.dart';
import 'package:server_box/data/provider/route/topology.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/tailscale_account.dart';
import 'package:server_box/data/store/entity_store.dart';
import 'package:server_box/data/store/pending_ref.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/view/page/route/credentials_page.dart';
import 'package:server_box/view/page/server/edit/edit.dart';
import 'package:server_box/view/page/server/edit/route_draft.dart';
import 'package:server_box/view/widget/cert_sheet.dart';
import 'package:server_box/view/widget/route_delete_confirm.dart';
import 'package:server_box/view/widget/search_pill.dart';

const _editableSharedNodeKinds = [
  NodeKind.ssh,
  NodeKind.monitor,
  NodeKind.proxy,
  NodeKind.tailcat,
  NodeKind.cloudflare,
  NodeKind.command,
];

String nodeKindLabel(NodeKind kind) => switch (kind) {
  NodeKind.ssh => 'SSH',
  NodeKind.monitor => l10n.monitorAgent,
  NodeKind.proxy => l10n.sshProxy,
  NodeKind.tailscale => l10n.tailscaleAccounts,
  NodeKind.tailcat => l10n.sshRouteTailcat,
  NodeKind.command => l10n.sshRouteCommand,
  NodeKind.cloudflare => l10n.sshRouteCloudflare,
  NodeKind.local => l10n.thisDevice,
};

IconData nodeKindIcon(NodeKind kind) => switch (kind) {
  NodeKind.ssh => Icons.terminal,
  NodeKind.monitor => Icons.monitor_heart_outlined,
  NodeKind.proxy => Icons.alt_route,
  NodeKind.tailscale => Icons.hub_outlined,
  NodeKind.tailcat => Icons.qr_code_2,
  NodeKind.command => Icons.code,
  NodeKind.cloudflare => Icons.cloud_outlined,
  NodeKind.local => Icons.computer,
};

/// Settings page listing all shared network nodes (SSH, Monitor, Proxy,
/// Tailcat, Command) (#2107 Credentials & Network).
class SharedNodesPage extends ConsumerStatefulWidget {
  const SharedNodesPage({super.key});

  @override
  ConsumerState<SharedNodesPage> createState() => _SharedNodesPageState();
}

class _SharedNodesPageState extends ConsumerState<SharedNodesPage> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  NodeKind? _kindFilter;
  String? _selectedId;
  bool _creating = false;
  GlobalKey _detailKey = GlobalKey();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final allNodes = ref.watch(routeNodesProvider);
    ref.watch(serversProvider);
    ref.watch(routeCredentialsProvider);

    // TailscaleNodes are managed via Tailscale Accounts; exclude them here so
    // they don't appear as duplicate editable rows.
    final shared = [
      for (final n in allNodes)
        if (n.isShared && n is! TailscaleNode && n is! LocalNode) n,
    ]..sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));

    final needle = _query.trim().toLowerCase();
    final filtered = [
      for (final n in shared)
        if ((_kindFilter == null || n.kind == _kindFilter) &&
            (needle.isEmpty ||
                (n.name ?? '').toLowerCase().contains(needle) ||
                n.derivedLabel().toLowerCase().contains(needle)))
          n,
    ];

    final usageCount = <String, int>{
      for (final n in shared) n.id: Stores.node.dependantsOf(n.id).length,
    };

    final active = _selectedId == null
        ? null
        : shared.firstWhereOrNull((n) => n.id == _selectedId);
    if (_selectedId != null && active == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _selectedId = null);
      });
    }

    return LayoutBuilder(
      builder: (context, cons) {
        final wide = cons.maxWidth >= AdaptivePanes.kSplitWidth;
        final listPane = _buildListPane(
          context,
          filtered: filtered,
          usageCount: usageCount,
          wide: wide,
          selectedId: _creating ? null : active?.id,
        );
        final Widget? activeEditor = _creating
            ? SharedNodeEditPage(
                key: _detailKey,
                args: SharedNodeEditArgs(
                  initialKind: _kindFilter ?? NodeKind.ssh,
                  embedded: true,
                  onSaved: (saved) => setState(() {
                    _creating = false;
                    _selectedId = saved.id;
                    _detailKey = GlobalKey();
                  }),
                  onDeleted: () => setState(() {
                    _creating = false;
                    _selectedId = null;
                    _detailKey = GlobalKey();
                  }),
                ),
              )
            : active != null
            ? SharedNodeEditPage(
                key: _detailKey,
                args: SharedNodeEditArgs(
                  node: active,
                  embedded: true,
                  onSaved: (saved) => setState(() => _selectedId = saved.id),
                  onDeleted: () => setState(() {
                    _selectedId = null;
                    _detailKey = GlobalKey();
                  }),
                ),
              )
            : null;

        if (!wide) {
          if (activeEditor == null) return listPane;
          return Stack(
            children: [
              listPane,
              Positioned.fill(
                child: ExcludeFocus(
                  excluding: true,
                  child: Offstage(
                    offstage: true,
                    child: TickerMode(enabled: false, child: activeEditor),
                  ),
                ),
              ),
            ],
          );
        }

        final detail =
            activeEditor ??
            EmptyPane(
              icon: Icons.hub_outlined,
              title: l10n.sharedNodes,
              action: FilledButton.icon(
                onPressed: () => setState(() {
                  _creating = true;
                  _selectedId = null;
                  _detailKey = GlobalKey();
                }),
                icon: const Icon(Icons.add),
                label: Text(libL10n.add),
              ),
            );

        return Row(
          children: [
            SizedBox(width: 288, child: listPane),
            VerticalDivider(
              width: Hairline.thickness,
              thickness: Hairline.thickness,
              color: Hairline.color(context),
            ),
            Expanded(child: detail),
          ],
        );
      },
    );
  }

  Widget _buildListPane(
    BuildContext context, {
    required List<Node> filtered,
    required Map<String, int> usageCount,
    required bool wide,
    required String? selectedId,
  }) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: Row(
            children: [
              Expanded(
                child: SearchPill(
                  controller: _searchCtrl,
                  hint: libL10n.search,
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
              UIs.width7,
              Btn.icon(
                icon: const Icon(Icons.add),
                text: libL10n.add,
                onTap: () => _onAdd(wide),
              ),
            ],
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          child: SegmentedTabs<NodeKind?>(
            selected: _kindFilter,
            onSelected: (v) => setState(() => _kindFilter = v),
            segments: [
              SegmentedTab(value: null, label: libL10n.all),
              for (final kind in _editableSharedNodeKinds)
                SegmentedTab(value: kind, label: nodeKindLabel(kind)),
            ],
          ),
        ),
        Divider(
          height: Hairline.thickness,
          thickness: Hairline.thickness,
          color: Hairline.color(context),
        ),
        Expanded(
          child: filtered.isEmpty
              ? Center(child: Text(libL10n.empty, style: UIs.textGrey))
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  itemCount: filtered.length,
                  itemBuilder: (context, i) {
                    final node = filtered[i];
                    final count = usageCount[node.id] ?? 0;
                    final title = node.name ?? node.derivedLabel();
                    final sub =
                        '${nodeKindLabel(node.kind)} · ${l10n.routeAffectedServers(count)}';
                    if (wide) {
                      return SideBarTile(
                        title: title,
                        icon: nodeKindIcon(node.kind),
                        selected: node.id == selectedId,
                        trailing: count > 0
                            ? Text('$count', style: UIs.text12Grey)
                            : null,
                        onTap: () => setState(() {
                          if (_creating || _selectedId != node.id) {
                            _detailKey = GlobalKey();
                          }
                          _creating = false;
                          _selectedId = node.id;
                        }),
                      );
                    }
                    return CardTile(
                      title: title,
                      subtitle: sub,
                      icon: nodeKindIcon(node.kind),
                      onTap: () => SharedNodeEditPage.route.go(
                        context,
                        args: SharedNodeEditArgs(node: node),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  void _onAdd(bool wide) {
    if (wide) {
      setState(() {
        if (!_creating) _detailKey = GlobalKey();
        _creating = true;
        _selectedId = null;
      });
      return;
    }
    SharedNodeEditPage.route.go(
      context,
      args: SharedNodeEditArgs(initialKind: _kindFilter ?? NodeKind.ssh),
    );
  }
}

final class SharedNodeEditArgs {
  const SharedNodeEditArgs({
    this.node,
    this.initialKind = NodeKind.ssh,
    this.lockKind = false,
    this.embedded = false,
    this.onSaved,
    this.onDeleted,
  });

  final Node? node;
  final NodeKind initialKind;
  final bool lockKind;
  final bool embedded;
  final ValueChanged<Node>? onSaved;
  final VoidCallback? onDeleted;
}

/// Creates or edits one shared [Node] (SSH, Monitor, Proxy, Tailcat, Command).
class SharedNodeEditPage extends ConsumerStatefulWidget {
  const SharedNodeEditPage({super.key, this.args});

  final SharedNodeEditArgs? args;

  static const route = AppRoute<Node?, SharedNodeEditArgs>(
    page: SharedNodeEditPage.new,
    path: '/route/node/edit',
  );

  @override
  ConsumerState<SharedNodeEditPage> createState() => _SharedNodeEditPageState();
}

class _SharedNodeEditPageState extends ConsumerState<SharedNodeEditPage> {
  late NodeKind _kind;
  final _nameCtrl = TextEditingController();
  final _hostCtrl = TextEditingController();
  final _portCtrl = TextEditingController();
  final _urlCtrl = TextEditingController();
  final _certCtrl = TextEditingController();
  final _controlPathCtrl = TextEditingController();
  final _tailcatAddrCtrl = TextEditingController();
  final _derpCtrl = TextEditingController();
  final _commandCtrl = TextEditingController();
  final _cfHostnameCtrl = TextEditingController();
  final _cfTokenIdCtrl = TextEditingController();
  final _cfTokenSecretCtrl = TextEditingController();

  ProxyType _proxyType = ProxyType.socks5;
  bool _cfUseServiceToken = false;
  bool _cfSigningIn = false;
  DialCancel? _cfSignInCancel;
  String? _credentialId;
  bool _credEdited = false;
  String? _viaNodeId;
  bool _viaEdited = false;
  bool _legacyAlgorithms = false;
  bool _allowInsecure = false;
  String? _certPinnedUrl;
  String? _certPinnedHopSnapshot;
  Node? _loaded;
  String? _loadedPendingVia;
  String? _loadedPendingCred;

  Node? get _existing => _loaded;
  bool get _embedded => widget.args?.embedded ?? false;

  String? _currentEffectiveVia() {
    if (_viaNodeId != null) return _viaNodeId;
    if (!_viaEdited && _existing != null) {
      return PendingRefs.nodeViaOf(Stores.node.db, _existing!.id);
    }
    return null;
  }

  String _liveHopSnapshot() {
    final nodesMap = {for (final n in Stores.node.fetch()) n.id: n};
    return RouteDraftState.hopEndpointSnapshot(
      _currentEffectiveVia(),
      nodesMap,
    );
  }

  @override
  void initState() {
    super.initState();
    final cur = _loaded = widget.args?.node;
    _loadedPendingVia = cur == null
        ? null
        : PendingRefs.nodeViaOf(Stores.node.db, cur.id);
    _loadedPendingCred = cur is ProxyNode
        ? PendingRefs.allNodeCreds(Stores.node.db)[cur.id]
        : null;
    _kind = cur?.kind ?? widget.args?.initialKind ?? NodeKind.ssh;
    if (cur != null) {
      _nameCtrl.text = cur.name ?? '';
      switch (cur) {
        case SshNode(
          :final host,
          :final port,
          :final credentialId,
          :final via,
          :final legacyAlgorithms,
          :final controlPath,
        ):
          _hostCtrl.text = host;
          _portCtrl.text = '$port';
          _credentialId = credentialId;
          _viaNodeId = via;
          _legacyAlgorithms = legacyAlgorithms;
          _controlPathCtrl.text = controlPath ?? '';
        case MonitorNode(
          :final url,
          :final credentialId,
          :final certSha256,
          :final allowInsecure,
          :final via,
        ):
          _urlCtrl.text = url.toString();
          _credentialId = credentialId;
          _certCtrl.text = certSha256 ?? '';
          _allowInsecure = allowInsecure;
          _viaNodeId = via;
          if (certSha256 != null && certSha256.isNotEmpty) {
            _certPinnedUrl = url.toString();
            _certPinnedHopSnapshot = _liveHopSnapshot();
          }
        case ProxyNode(
          :final type,
          :final host,
          :final port,
          :final credentialId,
          :final via,
        ):
          _proxyType = type;
          _hostCtrl.text = host;
          _portCtrl.text = '$port';
          _credentialId = credentialId;
          _viaNodeId = via;
        case TailcatNode(:final address, :final derpMapUrl):
          _tailcatAddrCtrl.text = address;
          _derpCtrl.text = derpMapUrl ?? '';
        case CommandNode(:final command):
          _commandCtrl.text = command;
        case CloudflareNode(
          :final hostname,
          :final serviceTokenId,
          :final serviceTokenSecret,
        ):
          _cfHostnameCtrl.text = hostname ?? '';
          _cfTokenIdCtrl.text = serviceTokenId ?? '';
          _cfTokenSecretCtrl.text = serviceTokenSecret ?? '';
          _cfUseServiceToken =
              (serviceTokenId != null && serviceTokenId.isNotEmpty) ||
              (serviceTokenSecret != null && serviceTokenSecret.isNotEmpty);
        case TailscaleNode():
        case LocalNode():
          break;
      }
    } else {
      _portCtrl.text = _kind == NodeKind.proxy ? '1080' : '22';
    }
  }

  @override
  void dispose() {
    _cfSignInCancel?.cancel();
    _nameCtrl.dispose();
    _hostCtrl.dispose();
    _portCtrl.dispose();
    _urlCtrl.dispose();
    _certCtrl.dispose();
    _controlPathCtrl.dispose();
    _tailcatAddrCtrl.dispose();
    _derpCtrl.dispose();
    _commandCtrl.dispose();
    _cfHostnameCtrl.dispose();
    _cfTokenIdCtrl.dispose();
    _cfTokenSecretCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final existing = _existing;
    final allCreds = ref.watch(routeCredentialsProvider);
    final allNodes = ref.watch(routeNodesProvider);
    final tsAccounts = ref.watch(tailscaleAccountProvider).accounts;
    ref.watch(serversProvider);

    final impact = existing == null
        ? null
        : Stores.node.deleteImpact(existing.id);

    final neededCredKind = _kind.credentialKind;
    final sharedCreds = neededCredKind == null
        ? const <rc.Credential>[]
        : ([
            for (final c in allCreds)
              if (c.isShared && c.kind == neededCredKind) c,
          ]..sort((a, b) => (a.name ?? '').compareTo(b.name ?? '')));

    final canHaveVia =
        _kind == NodeKind.ssh ||
        _kind == NodeKind.monitor ||
        _kind == NodeKind.proxy;

    final content = SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(17, 12, 17, 32),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (existing != null && impact != null) ...[
                buildAffectedServersCard(
                  context,
                  affectedServerIds: impact.affectedServerIds,
                  referencingNodeIds: impact.referencingNodeIds,
                  onOpenServer: _openServer,
                ),
                UIs.height13,
              ],
              if (existing == null && !(widget.args?.lockKind ?? false)) ...[
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SegmentedTabs<NodeKind>(
                    selected: _kind,
                    onSelected: (v) => setState(() {
                      _kind = v;
                      _credentialId = null;
                      _viaNodeId = null;
                      if (v == NodeKind.ssh) _portCtrl.text = '22';
                      if (v == NodeKind.proxy) {
                        _portCtrl.text =
                            _proxyType == ProxyType.socks5 ? '1080' : '8080';
                      }
                    }),
                    segments: [
                      for (final k in _editableSharedNodeKinds)
                        SegmentedTab(value: k, label: nodeKindLabel(k)),
                    ],
                  ),
                ),
                UIs.height13,
              ],
              Input(
                controller: _nameCtrl,
                label: libL10n.name,
                icon: Icons.label_outline,
                autoFocus: existing == null && !_embedded,
              ),
              ..._buildKindFields(sharedCreds, neededCredKind, allNodes),
              if (canHaveVia)
                _buildViaTile(
                  allNodes: allNodes,
                  tsAccountNames: {for (final a in tsAccounts) a.id: a.name},
                ),
            ],
          ),
        ),
      ),
    );

    final actions = [
      if (existing != null)
        Btn.icon(
          icon: Icon(
            Icons.delete_outline,
            color: Theme.of(context).colorScheme.error,
          ),
          text: libL10n.delete,
          onTap: () => _onDelete(existing),
        ),
      Padding(
        padding: const EdgeInsets.only(right: 8),
        child: FilledButton(
          onPressed: _onSave,
          child: Text(libL10n.save),
        ),
      ),
    ];

    if (_embedded) {
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(17, 10, 9, 6),
            child: Row(
              children: [
                Icon(nodeKindIcon(_kind), size: 18),
                UIs.width7,
                Expanded(
                  child: Text(
                    existing?.name ?? l10n.sharedNodes,
                    style: UIs.text15Bold,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                ...actions,
              ],
            ),
          ),
          Divider(
            height: Hairline.thickness,
            thickness: Hairline.thickness,
            color: Hairline.color(context),
          ),
          Expanded(child: content),
        ],
      );
    }

    return Scaffold(
      appBar: CustomAppBar(
        title: Text(existing?.name ?? l10n.sharedNodes),
        actions: actions,
      ),
      body: content,
    );
  }

  List<Widget> _buildKindFields(
    List<rc.Credential> sharedCreds,
    rc.CredentialKind? neededCredKind,
    List<Node> allNodes,
  ) {
    switch (_kind) {
      case NodeKind.ssh:
        return [
          Input(
            controller: _hostCtrl,
            label: libL10n.host,
            icon: Icons.dns_outlined,
          ),
          Input(
            controller: _portCtrl,
            label: libL10n.port,
            icon: Icons.numbers,
            type: TextInputType.number,
          ),
          _buildCredentialPicker(sharedCreds, neededCredKind!, required: true),
          ListTile(
            leading: const Icon(Icons.history),
            title: Text(l10n.sshLegacyAlgorithms),
            trailing: SwitchX(
              value: _legacyAlgorithms,
              onChanged: (v) => setState(() => _legacyAlgorithms = v),
            ),
            onTap: () => setState(() => _legacyAlgorithms = !_legacyAlgorithms),
          ).cardx,
          if (controlMasterSupported && _viaNodeId == null)
            Input(
              controller: _controlPathCtrl,
              label: 'ControlPath',
              icon: Icons.cable_outlined,
              hint: '~/.ssh/cm-%r@%h:%p',
            ),
        ];
      case NodeKind.monitor:
        final isHttp = _urlCtrl.text.trim().toLowerCase().startsWith('http://');
        return [
          Input(
            controller: _urlCtrl,
            label: 'URL',
            icon: Icons.link,
            hint: 'https://host:3770',
            onChanged: (v) => setState(() {
              if (_certPinnedUrl != null && v.trim() != _certPinnedUrl) {
                _certCtrl.clear();
                _certPinnedUrl = null;
                _certPinnedHopSnapshot = null;
              }
            }),
          ),
          _buildCredentialPicker(sharedCreds, neededCredKind!, required: true),
          Input(
            controller: _certCtrl,
            label: 'TLS SHA-256',
            icon: Icons.verified_user_outlined,
            onChanged: (v) {
              final url = _urlCtrl.text.trim();
              if (v.trim().isEmpty || url.isEmpty) {
                _certPinnedUrl = null;
                _certPinnedHopSnapshot = null;
              } else {
                _certPinnedUrl = url;
                _certPinnedHopSnapshot = _liveHopSnapshot();
              }
            },
          ),
          if (!isHttp)
            ListTile(
              leading: const Icon(Icons.security_outlined),
              title: Text(l10n.bmcCert),
              trailing: const Icon(Icons.keyboard_arrow_right),
              onTap: () => _reviewMonitorCert(allNodes),
            ).cardx,
          if (isHttp || _allowInsecure)
            ListTile(
              leading: const Icon(Icons.warning_amber_rounded),
              title: Text(l10n.monitorAllowInsecureHttp),
              trailing: SwitchX(
                value: _allowInsecure,
                onChanged: (v) => setState(() => _allowInsecure = v),
              ),
              onTap: () => setState(() => _allowInsecure = !_allowInsecure),
            ).cardx,
        ];
      case NodeKind.proxy:
        return [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: SegmentedTabs<ProxyType>(
              expand: true,
              selected: _proxyType,
              onSelected: (v) => setState(() {
                _proxyType = v;
                if (_existing == null) {
                  _portCtrl.text = v == ProxyType.socks5 ? '1080' : '8080';
                }
              }),
              segments: const [
                SegmentedTab(value: ProxyType.socks5, label: 'SOCKS5'),
                SegmentedTab(value: ProxyType.http, label: 'HTTP'),
              ],
            ),
          ),
          Input(
            controller: _hostCtrl,
            label: libL10n.host,
            icon: Icons.dns_outlined,
          ),
          Input(
            controller: _portCtrl,
            label: libL10n.port,
            icon: Icons.numbers,
            type: TextInputType.number,
          ),
          _buildCredentialPicker(sharedCreds, neededCredKind!, required: false),
        ];
      case NodeKind.tailcat:
        final canScan = ServerEditPage.canScanTailcatQr;
        final addrInput = Input(
          controller: _tailcatAddrCtrl,
          label: l10n.tailcatAddress,
          icon: Icons.qr_code_2,
          hint: 'tc...',
          noWrap: canScan,
        );
        return [
          if (canScan)
            CardX(
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 3),
                child: Row(
                  children: [
                    Expanded(child: addrInput),
                    Btn.icon(
                      key: const ValueKey('tailcat_scan_qr'),
                      text: l10n.tailcatScanQr,
                      icon: const Icon(Icons.qr_code_scanner),
                      onTap: _onScanTailcatQr,
                    ),
                  ],
                ),
              ),
            )
          else
            addrInput,
          Input(
            controller: _derpCtrl,
            label: l10n.tailcatDerpMapUrl,
            icon: Icons.map_outlined,
            hint: 'https://...',
          ),
        ];
      case NodeKind.command:
        return [
          Input(
            controller: _commandCtrl,
            label: 'ProxyCommand',
            icon: Icons.code,
            hint: 'nc -X connect -x proxy:8080 %h %p',
            maxLines: 3,
          ),
        ];
      case NodeKind.cloudflare:
        final hostForSession = _cfHostnameCtrl.text.trim();
        final cachedToken = !_cfUseServiceToken && hostForSession.isNotEmpty
            ? CloudflareAccessManager.shared.tokenForHost(hostForSession)
            : null;
        return [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: SegmentedTabs<bool>(
              expand: true,
              selected: _cfUseServiceToken,
              onSelected: (v) => setState(() => _cfUseServiceToken = v),
              segments: [
                SegmentedTab(value: false, label: l10n.cloudflareAuthBrowser),
                SegmentedTab(
                  value: true,
                  label: l10n.cloudflareAuthServiceToken,
                ),
              ],
            ),
          ),
          Input(
            controller: _cfHostnameCtrl,
            label: l10n.cloudflareHostname,
            icon: Icons.cloud_outlined,
            hint: l10n.cloudflareHostnameHint,
            onChanged: (_) => setState(() {}),
          ),
          if (_cfUseServiceToken) ...[
            Input(
              controller: _cfTokenIdCtrl,
              label: l10n.cloudflareServiceTokenId,
              icon: Icons.badge_outlined,
              hint: 'xxxxxxxx.access',
            ),
            Input(
              controller: _cfTokenSecretCtrl,
              label: l10n.cloudflareServiceTokenSecret,
              icon: Icons.password,
              obscureText: true,
            ),
          ] else if (hostForSession.isNotEmpty)
            ListTile(
              leading: Icon(
                cachedToken != null
                    ? Icons.verified_user_outlined
                    : Icons.login,
              ),
              title: Text(
                cachedToken != null
                    ? l10n.cloudflareSignedIn
                    : l10n.cloudflareNotSignedIn,
              ),
              subtitle: cachedToken != null
                  ? Text(cachedToken.authDomain, style: UIs.text12Grey)
                  : null,
              trailing: cachedToken != null
                  ? Btn.text(
                      text: l10n.cloudflareSignOut,
                      onTap: () {
                        CloudflareAccessManager.shared.signOut(hostForSession);
                        Toast.show(l10n.cloudflareSessionCleared);
                        setState(() {});
                      },
                    )
                  : _cfSigningIn
                  ? const SizedLoading(
                      18,
                      builder: SizedLoading.circularBuilder,
                    )
                  : Btn.text(
                      text: l10n.tailscaleSignIn,
                      onTap: () => _signInCloudflare(hostForSession),
                    ),
            ).cardx,
        ];
      case NodeKind.tailscale:
      case NodeKind.local:
        return const [];
    }
  }

  Widget _buildCredentialPicker(
    List<rc.Credential> sharedCreds,
    rc.CredentialKind kind, {
    required bool required,
  }) {
    final pendingCredId =
        (!_credEdited &&
            _existing is ProxyNode &&
            _credentialId == null)
        ? PendingRefs.allNodeCreds(Stores.node.db)[_existing!.id]
        : null;
    final current = _credentialId == null
        ? null
        : sharedCreds.firstWhereOrNull((c) => c.id == _credentialId);
    final subtitleText = current != null
        ? (current.name ?? current.derivedLabel)
        : pendingCredId != null
        ? '?$pendingCredId'
        : (required ? libL10n.empty : libL10n.none);
    return ListTile(
      leading: const Icon(Icons.key_outlined),
      title: Text(l10n.settingsCredentials),
      subtitle: Text(
        subtitleText,
        style: current == null ? UIs.text12Grey : null,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Btn.icon(
            icon: const Icon(Icons.add),
            text: libL10n.add,
            onTap: () async {
              final created = await SharedCredentialEditPage.route.go(
                context,
                args: SharedCredentialEditArgs(
                  initialKind: kind,
                  lockKind: true,
                ),
              );
              if (created != null && created.kind == kind && mounted) {
                setState(() {
                  _credentialId = created.id;
                  _credEdited = true;
                });
              }
            },
          ),
          const Icon(Icons.keyboard_arrow_right),
        ],
      ),
      onTap: () async {
        if (sharedCreds.isEmpty) {
          final created = await SharedCredentialEditPage.route.go(
            context,
            args: SharedCredentialEditArgs(
              initialKind: kind,
              lockKind: true,
            ),
          );
          if (created != null && created.kind == kind && mounted) {
            setState(() {
              _credentialId = created.id;
              _credEdited = true;
            });
          }
          return;
        }
        final picked = await context.showPickSheet<rc.Credential>(
          title: l10n.sharedCredentials,
          items: sharedCreds,
          display: (c) => c.name ?? c.derivedLabel,
          initial: current == null ? const [] : [current],
          multi: false,
          clearable: !required,
        );
        if (picked == null || !mounted) return;
        setState(() {
          _credentialId = picked.firstOrNull?.id;
          _credEdited = true;
        });
      },
    ).cardx;
  }

  Widget _buildViaTile({
    required List<Node> allNodes,
    required Map<String, String> tsAccountNames,
  }) {
    final selfId = _existing?.id;
    final candidates = _validSharedViaCandidates(allNodes, selfId: selfId);
    final pendingViaId = (!_viaEdited && selfId != null && _viaNodeId == null)
        ? PendingRefs.nodeViaOf(Stores.node.db, selfId)
        : null;
    final effectiveViaId = _viaNodeId ?? pendingViaId;
    final current = effectiveViaId == null
        ? null
        : allNodes.firstWhereOrNull((n) => n.id == effectiveViaId);
    final label = effectiveViaId == null
        ? l10n.sshRouteDirect
        : current == null
        ? '?$effectiveViaId'
        : (current.name ??
              current.derivedLabel(
                tailscaleAccountName: switch (current) {
                  TailscaleNode(:final accountId) => tsAccountNames[accountId],
                  _ => null,
                },
              ));

    return ListTile(
      leading: const Icon(Icons.alt_route),
      title: Text(l10n.routeHop),
      subtitle: Text(label),
      trailing: const Icon(Icons.keyboard_arrow_right),
      onTap: () async {
        final tsAccounts = ref.read(tailscaleAccountProvider).accounts;
        final choices = <_ViaOption>[
          const _ViaOption.direct(),
          for (final n in candidates) _ViaOption.node(n),
          for (final acc in tsAccounts) _ViaOption.tailscaleAccount(acc.id, acc.name),
        ];
        final picked = await showRowsSheet<_ViaOption>(
          context,
          title: l10n.routeHop,
          rows: (sheetCtx) => [
            for (final opt in choices)
              SheetChoiceTile(
                icon: opt.icon,
                title: opt.title,
                subtitle: opt.subtitle,
                selected: opt.matches(effectiveViaId, allNodes),
                onTap: () => sheetCtx.popSheet(opt),
              ),
          ],
        );
        if (picked == null || !mounted) return;
        if (picked.isDirect) {
          setState(() {
            _viaNodeId = null;
            _viaEdited = true;
          });
        } else if (picked.node != null) {
          setState(() {
            _viaNodeId = picked.node!.id;
            _viaEdited = true;
          });
        } else if (picked.tailscaleAccountId != null) {
          final tsNode = Stores.node.ensureTailscaleNode(
            picked.tailscaleAccountId!,
            accountName: picked.tailscaleAccountName,
          );
          ref.read(routeNodesProvider.notifier).reload();
          setState(() {
            _viaNodeId = tsNode.id;
            _viaEdited = true;
          });
        }
      },
    ).cardx;
  }

  List<Node> _validSharedViaCandidates(
    List<Node> allNodes, {
    required String? selfId,
  }) {
    final byId = {for (final n in allNodes) n.id: n};
    bool wouldCycle(String candidateId) {
      if (selfId == null) return false;
      var cur = candidateId;
      final seen = <String>{selfId};
      while (true) {
        if (!seen.add(cur)) return true;
        final next = byId[cur]?.via;
        if (next == null) return false;
        cur = next;
      }
    }

    return [
      for (final n in allNodes)
        if (n.isShared &&
            n.id != selfId &&
            n is! LocalNode &&
            n is! TailscaleNode &&
            (_kind == NodeKind.ssh ||
                (n is! TailcatNode &&
                    n is! CommandNode &&
                    n is! CloudflareNode)) &&
            !wouldCycle(n.id))
          n,
    ]..sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
  }

  Future<void> _onScanTailcatQr() async {
    final parsed = await ServerEditPage.scanTailcatQr(context);
    if (!mounted || parsed == null) return;
    setState(() => _tailcatAddrCtrl.text = parsed);
  }

  Future<void> _reviewMonitorCert(List<Node> allNodes) async {
    final raw = _urlCtrl.text.trim();
    final uri = Uri.tryParse(raw);
    if (uri == null || uri.host.isEmpty || !uri.isScheme('https')) {
      Toast.error(libL10n.fail, body: l10n.monitorHttpsRequired);
      return;
    }
    final selfId = _existing?.id;
    final pendingViaId = (!_viaEdited && selfId != null && _viaNodeId == null)
        ? PendingRefs.nodeViaOf(Stores.node.db, selfId)
        : null;
    if (pendingViaId != null) {
      Toast.error(l10n.routeErrPendingRef);
      return;
    }
    final capturedViaId = _viaNodeId;
    final nodesMap = {for (final n in allNodes) n.id: n};
    final viaNode = capturedViaId == null ? null : nodesMap[capturedViaId];
    if (capturedViaId != null && viaNode == null) {
      Toast.error(l10n.routeErrMissingNode);
      return;
    }
    final capturedHopSnapshot = RouteDraftState.hopEndpointSnapshot(
      capturedViaId,
      nodesMap,
    );
    final tsId = viaNode is TailscaleNode ? viaNode.accountId : null;
    final useViaHop = capturedViaId != null && viaNode is! TailscaleNode;
    final credsMap = useViaHop
        ? {for (final c in ref.read(routeCredentialsProvider)) c.id: c}
        : const <String, rc.Credential>{};
    bool stale() =>
        !mounted ||
        _urlCtrl.text.trim() != raw ||
        _currentEffectiveVia() != capturedViaId ||
        _liveHopSnapshot() != capturedHopSnapshot;
    final pinMatchesScope =
        _certPinnedUrl == null ||
        (_certPinnedUrl == raw &&
            _certPinnedHopSnapshot == capturedHopSnapshot);
    final pin = await reviewServerTlsCert(
      context,
      host: uri.host,
      port: uri.port,
      pinned: pinMatchesScope
          ? _certCtrl.text.trim().selfNotEmptyOrNull
          : null,
      tailscaleAccountId: tsId,
      connectSocket: useViaHop
          ? () => RouteDialService.openTcpViaHop(
                host: uri.host,
                port: uri.port,
                viaNodeId: capturedViaId,
                nodesById: nodesMap,
                credentialsById: credsMap,
              )
          : null,
      isStale: stale,
    );
    if (pin == null || stale()) return;
    setState(() {
      _certCtrl.text = pin;
      _certPinnedUrl = raw;
      _certPinnedHopSnapshot = capturedHopSnapshot;
    });
  }

  void _openServer(Spi spi) {
    ServerEditPage.route.go(context, args: ServerEditArgs(spi));
  }

  Future<void> _signInCloudflare(String host) async {
    if (_cfSigningIn) return;
    final cancel = DialCancel();
    _cfSignInCancel = cancel;
    setState(() => _cfSigningIn = true);
    try {
      await CloudflareAccessManager.shared.signIn(host: host, cancel: cancel);
      if (mounted) setState(() {});
    } on DialCancelledException {
      return;
    } on CloudflareAccessErr catch (e) {
      if (e.type != CloudflareAccessErrType.loginCancelled) {
        Toast.error(e.message);
      }
    } finally {
      if (identical(_cfSignInCancel, cancel)) {
        _cfSignInCancel = null;
      }
      if (mounted) {
        setState(() => _cfSigningIn = false);
      }
    }
  }

  Future<void> _onDelete(Node existing) async {
    final impact = Stores.node.deleteImpact(existing.id);
    final confirmed = await confirmDeleteSharedObject(
      context,
      label: existing.name ?? existing.derivedLabel(),
      affectedServerIds: impact.affectedServerIds,
      referencingNodeIds: impact.referencingNodeIds,
      onOpenServer: _openServer,
    );
    if (!confirmed || !mounted) return;
    try {
      ref.read(routeNodesProvider.notifier).delete(existing.id);
    } on SharedObjectInUseException catch (e) {
      if (mounted) {
        await confirmDeleteSharedObject(
          context,
          label: existing.name ?? existing.derivedLabel(),
          affectedServerIds: e.affectedServerIds,
          referencingNodeIds: e.referencingNodeIds,
          onOpenServer: _openServer,
        );
      }
      return;
    }
    if (_embedded) {
      widget.args?.onDeleted?.call();
    } else {
      context.pop();
    }
  }

  Future<void> _onSave() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      Toast.show('${libL10n.empty}: ${libL10n.name}');
      return;
    }
    final id = _existing?.id ?? ShortId.generate();

    final Node built;
    switch (_kind) {
      case NodeKind.ssh:
        final host = _hostCtrl.text.trim();
        final port = int.tryParse(_portCtrl.text.trim());
        if (host.isEmpty) {
          Toast.show('${libL10n.empty}: ${libL10n.host}');
          return;
        }
        if (!SshProxy.isValidHost(SshProxy.stripBrackets(host))) {
          Toast.show(l10n.invalidHostFormat);
          return;
        }
        if (port == null || port < 1 || port > 65535) {
          Toast.show('${libL10n.invalid}: ${libL10n.port}');
          return;
        }
        if (_credentialId == null) {
          Toast.show('${libL10n.empty}: ${l10n.settingsCredentials}');
          return;
        }
        final cp = _controlPathCtrl.text.trim();
        final loaded = _loaded;
        built = SshNode(
          id: id,
          name: name,
          host: host,
          port: port,
          credentialId: _credentialId!,
          via: _viaNodeId,
          legacyAlgorithms: _legacyAlgorithms,
          controlPath: _viaNodeId == null && cp.isNotEmpty ? cp : null,
          alias: loaded is SshNode ? loaded.alias : null,
        );
      case NodeKind.monitor:
        final rawUrl = _urlCtrl.text.trim();
        final uri = Uri.tryParse(rawUrl);
        if (uri == null ||
            (uri.scheme != 'http' && uri.scheme != 'https') ||
            uri.host.isEmpty) {
          Toast.show(libL10n.invalidUrl);
          return;
        }
        if (_credentialId == null) {
          Toast.show('${libL10n.empty}: ${l10n.settingsCredentials}');
          return;
        }
        final rawCert = _certCtrl.text.trim();
        final currentHopSnapshot = _liveHopSnapshot();
        final stalePin =
            _certPinnedUrl != null &&
            (_certPinnedUrl != rawUrl ||
                _certPinnedHopSnapshot != currentHopSnapshot);
        if (stalePin) {
          _certCtrl.clear();
          _certPinnedUrl = null;
          _certPinnedHopSnapshot = null;
        }
        final cert = (!stalePin && rawCert.isNotEmpty) ? rawCert : null;
        if (cert != null) {
          _certPinnedUrl = rawUrl;
          _certPinnedHopSnapshot = currentHopSnapshot;
        }
        built = MonitorNode(
          id: id,
          name: name,
          url: uri,
          credentialId: _credentialId!,
          certSha256: cert,
          allowInsecure: _allowInsecure,
          via: _viaNodeId,
        );
      case NodeKind.proxy:
        final host = _hostCtrl.text.trim();
        final port = int.tryParse(_portCtrl.text.trim());
        if (!SshProxy.isValidHost(SshProxy.stripBrackets(host))) {
          Toast.show('${libL10n.invalid}: ${libL10n.host}');
          return;
        }
        if (port == null || port < 1 || port > 65535) {
          Toast.show('${libL10n.invalid}: ${libL10n.port}');
          return;
        }
        if (_proxyType == ProxyType.socks5 && _credentialId != null) {
          final cred = Stores.credential.fetchOneRaw(_credentialId!);
          if (cred is rc.ProxyCredential &&
              !SshProxy.isValidSocks5Auth(cred.user, cred.pwd)) {
            Toast.show('${libL10n.invalid}: ${libL10n.user}/${libL10n.pwd}');
            return;
          }
        }
        built = ProxyNode(
          id: id,
          name: name,
          type: _proxyType,
          host: host,
          port: port,
          credentialId: _credentialId,
          via: _viaNodeId,
        );
      case NodeKind.tailcat:
        final addr = _tailcatAddrCtrl.text.trim();
        if (!TailscaleManager.shared.verifyTailcatAddressIfAvailable(addr)) {
          Toast.show(l10n.tailcatAddressInvalid);
          return;
        }
        final derp = _derpCtrl.text.trim();
        if (derp.isNotEmpty && !TailcatAddress.isValidDerpMapUrl(derp)) {
          Toast.show(l10n.tailcatDerpMapUrlInvalid);
          return;
        }
        built = TailcatNode(
          id: id,
          name: name,
          address: addr,
          derpMapUrl: derp.isEmpty ? null : derp,
        );
      case NodeKind.command:
        final cmd = _commandCtrl.text.trim();
        if (cmd.isEmpty) {
          Toast.show('${libL10n.empty}: ProxyCommand');
          return;
        }
        built = CommandNode(id: id, name: name, command: cmd);
      case NodeKind.cloudflare:
        final cfHost = _cfHostnameCtrl.text.trim();
        final tokenId = _cfUseServiceToken ? _cfTokenIdCtrl.text.trim() : '';
        final tokenSecret = _cfUseServiceToken
            ? _cfTokenSecretCtrl.text.trim()
            : '';
        if (_cfUseServiceToken &&
            (tokenId.isEmpty || tokenSecret.isEmpty)) {
          Toast.show(l10n.cloudflareServiceTokenIncomplete);
          return;
        }
        built = CloudflareNode(
          id: id,
          name: name,
          hostname: cfHost.isEmpty ? null : cfHost,
          serviceTokenId: tokenId.isEmpty ? null : tokenId,
          serviceTokenSecret: tokenSecret.isEmpty ? null : tokenSecret,
        );
      case NodeKind.tailscale:
      case NodeKind.local:
        return;
    }

    if (_existing != null) {
      Node? observedNode = _existing;
      var observedPendingVia = _loadedPendingVia;
      var observedPendingCred = _loadedPendingCred;
      while (true) {
        final latestNode = Stores.node.fetchOneRaw(_existing!.id);
        final latestPendingVia = PendingRefs.nodeViaOf(
          Stores.node.db,
          _existing!.id,
        );
        final latestPendingCred = latestNode is ProxyNode
            ? PendingRefs.allNodeCreds(Stores.node.db)[_existing!.id]
            : null;
        if (latestNode == observedNode &&
            latestPendingVia == observedPendingVia &&
            latestPendingCred == observedPendingCred) {
          break;
        }
        final overwrite = await context.showSheet<bool>(
          title: libL10n.attention,
          child: Text(const ServerChangedConcurrently().toString()),
          actions: Btnx.cancelRedOk,
        );
        if (overwrite != true || !mounted) return;
        // Recheck after the confirmation sheet closes: if sync wrote yet
        // another revision (including its `via` or pending refs) while the
        // prompt was open, confirm again.
        final afterNode = Stores.node.fetchOneRaw(_existing!.id);
        final afterPendingVia = PendingRefs.nodeViaOf(
          Stores.node.db,
          _existing!.id,
        );
        final afterPendingCred = afterNode is ProxyNode
            ? PendingRefs.allNodeCreds(Stores.node.db)[_existing!.id]
            : null;
        if (afterNode == latestNode &&
            afterPendingVia == latestPendingVia &&
            afterPendingCred == latestPendingCred) {
          break;
        }
        observedNode = latestNode;
        observedPendingVia = latestPendingVia;
        observedPendingCred = latestPendingCred;
      }
    }

    // Re-read the selected credential immediately before persisting in case a
    // concurrent sync modified it while the overwrite prompt was open.
    if (built is ProxyNode &&
        built.type == ProxyType.socks5 &&
        built.credentialId != null) {
      final cred = Stores.credential.fetchOneRaw(built.credentialId!);
      if (cred is rc.ProxyCredential &&
          !SshProxy.isValidSocks5Auth(cred.user, cred.pwd)) {
        Toast.show('${libL10n.invalid}: ${libL10n.user}/${libL10n.pwd}');
        return;
      }
    }

    // Re-check Monitor cert pin against the latest upstream hop endpoint in
    // case sync modified the hop while the overwrite prompt was open.
    var toSave = built;
    if (toSave is MonitorNode && toSave.certSha256 != null) {
      final latestHopSnapshot = _liveHopSnapshot();
      if (_certPinnedUrl != null &&
          (_certPinnedUrl != toSave.url.toString() ||
              _certPinnedHopSnapshot != latestHopSnapshot)) {
        _certCtrl.clear();
        _certPinnedUrl = null;
        _certPinnedHopSnapshot = null;
        toSave = MonitorNode(
          id: toSave.id,
          name: toSave.name,
          url: toSave.url,
          credentialId: toSave.credentialId,
          certSha256: null,
          allowInsecure: toSave.allowInsecure,
          via: toSave.via,
        );
      }
    }

    try {
      ref
          .read(routeNodesProvider.notifier)
          .save(
            toSave,
            clearPendingVia: _viaEdited,
            clearPendingCred: _credEdited,
          );
    } on DuplicateNameException catch (e) {
      Toast.error(l10n.nameAlreadyExistsFmt(e.name));
      return;
    } on RouteValidationException catch (e) {
      if (e.errors.isNotEmpty) {
        Toast.error(routeValidationErrorMessage(e.errors.first));
      }
      return;
    } catch (e, s) {
      context.showErrSheet(e, s);
      return;
    }
    _loaded = toSave;
    _loadedPendingVia = PendingRefs.nodeViaOf(Stores.node.db, toSave.id);
    _loadedPendingCred = toSave is ProxyNode
        ? PendingRefs.allNodeCreds(Stores.node.db)[toSave.id]
        : null;
    _viaEdited = false;
    _credEdited = false;
    if (_embedded) {
      widget.args?.onSaved?.call(toSave);
      Toast.success(libL10n.success);
    } else {
      context.pop(toSave);
    }
  }
}

final class _ViaOption {
  const _ViaOption.direct()
    : isDirect = true,
      node = null,
      tailscaleAccountId = null,
      tailscaleAccountName = null;

  const _ViaOption.node(Node this.node)
    : isDirect = false,
      tailscaleAccountId = null,
      tailscaleAccountName = null;

  const _ViaOption.tailscaleAccount(
    String this.tailscaleAccountId,
    String this.tailscaleAccountName,
  ) : isDirect = false,
      node = null;

  final bool isDirect;
  final Node? node;
  final String? tailscaleAccountId;
  final String? tailscaleAccountName;

  IconData get icon {
    if (isDirect) return Icons.near_me_outlined;
    if (node != null) return nodeKindIcon(node!.kind);
    return Icons.hub_outlined;
  }

  String get title {
    if (isDirect) return l10n.sshRouteDirect;
    if (node != null) return node!.name ?? node!.derivedLabel();
    return tailscaleAccountName ?? tailscaleAccountId ?? '';
  }

  String? get subtitle {
    if (isDirect) return null;
    if (node != null) return nodeKindLabel(node!.kind);
    return l10n.routeHopThisDeviceTailscale;
  }

  bool matches(String? viaNodeId, List<Node> allNodes) {
    if (isDirect) return viaNodeId == null;
    if (node != null) return viaNodeId == node!.id;
    if (viaNodeId == null) return false;
    final current = allNodes.firstWhereOrNull((n) => n.id == viaNodeId);
    return current is TailscaleNode && current.accountId == tailscaleAccountId;
  }
}
