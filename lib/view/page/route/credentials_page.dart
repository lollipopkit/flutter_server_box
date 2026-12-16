import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/ssh/agent.dart';
import 'package:server_box/core/utils/app_auth.dart';
import 'package:server_box/data/model/route/credential.dart' as rc;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/private_key_info.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_proxy.dart';
import 'package:server_box/data/provider/private_key.dart';
import 'package:server_box/data/provider/route/topology.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/store/entity_store.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/view/page/server/edit/edit.dart';
import 'package:server_box/view/widget/route_delete_confirm.dart';
import 'package:server_box/view/widget/search_pill.dart';

String credentialKindLabel(rc.CredentialKind kind) => switch (kind) {
  rc.CredentialKind.ssh => 'SSH',
  rc.CredentialKind.monitor => l10n.monitorAgent,
  rc.CredentialKind.proxy => l10n.sshProxy,
  rc.CredentialKind.cloudflare => 'Cloudflare',
};

IconData credentialKindIcon(rc.CredentialKind kind) => switch (kind) {
  rc.CredentialKind.ssh => Icons.terminal,
  rc.CredentialKind.monitor => Icons.monitor_heart_outlined,
  rc.CredentialKind.proxy => Icons.alt_route,
  rc.CredentialKind.cloudflare => Icons.cloud_outlined,
};

/// Settings page listing all shared SSH, Monitor, Proxy, and Cloudflare credentials
/// (#2107 Credentials & Network).
class SharedCredentialsPage extends ConsumerStatefulWidget {
  const SharedCredentialsPage({super.key});

  @override
  ConsumerState<SharedCredentialsPage> createState() =>
      _SharedCredentialsPageState();
}

class _SharedCredentialsPageState extends ConsumerState<SharedCredentialsPage> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  rc.CredentialKind? _kindFilter;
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
    final allCreds = ref.watch(routeCredentialsProvider);
    ref.watch(serversProvider);
    ref.watch(routeNodesProvider);

    final shared = [
      for (final c in allCreds)
        if (c.isShared) c,
    ]..sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));

    final needle = _query.trim().toLowerCase();
    final filtered = [
      for (final c in shared)
        if ((_kindFilter == null || c.kind == _kindFilter) &&
            (needle.isEmpty ||
                (c.name ?? '').toLowerCase().contains(needle) ||
                c.derivedLabel.toLowerCase().contains(needle)))
          c,
    ];

    final usageCount = <String, int>{
      for (final c in shared) c.id: Stores.credential.dependantsOf(c.id).length,
    };

    final active = _selectedId == null
        ? null
        : shared.firstWhereOrNull((c) => c.id == _selectedId);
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
            ? SharedCredentialEditPage(
                key: _detailKey,
                args: SharedCredentialEditArgs(
                  initialKind: _kindFilter ?? rc.CredentialKind.ssh,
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
            ? SharedCredentialEditPage(
                key: _detailKey,
                args: SharedCredentialEditArgs(
                  credential: active,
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
              icon: Icons.key_outlined,
              title: l10n.sharedCredentials,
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
    required List<rc.Credential> filtered,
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
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SegmentedTabs<rc.CredentialKind?>(
              selected: _kindFilter,
              onSelected: (v) => setState(() => _kindFilter = v),
              segments: [
                SegmentedTab(value: null, label: libL10n.all),
                for (final kind in rc.CredentialKind.values)
                  SegmentedTab(value: kind, label: credentialKindLabel(kind)),
              ],
            ),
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
                    final cred = filtered[i];
                    final count = usageCount[cred.id] ?? 0;
                    final title = cred.name ?? cred.derivedLabel;
                    final sub =
                        '${credentialKindLabel(cred.kind)} · ${l10n.routeAffectedServers(count)}';
                    if (wide) {
                      return SideBarTile(
                        title: title,
                        icon: credentialKindIcon(cred.kind),
                        selected: cred.id == selectedId,
                        trailing: count > 0
                            ? Text('$count', style: UIs.text12Grey)
                            : null,
                        onTap: () => setState(() {
                          if (_creating || _selectedId != cred.id) {
                            _detailKey = GlobalKey();
                          }
                          _creating = false;
                          _selectedId = cred.id;
                        }),
                      );
                    }
                    return CardTile(
                      title: title,
                      subtitle: sub,
                      icon: credentialKindIcon(cred.kind),
                      onTap: () => SharedCredentialEditPage.route.go(
                        context,
                        args: SharedCredentialEditArgs(credential: cred),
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
    SharedCredentialEditPage.route.go(
      context,
      args: SharedCredentialEditArgs(
        initialKind: _kindFilter ?? rc.CredentialKind.ssh,
      ),
    );
  }
}

final class SharedCredentialEditArgs {
  const SharedCredentialEditArgs({
    this.credential,
    this.initialKind = rc.CredentialKind.ssh,
    this.lockKind = false,
    this.embedded = false,
    this.onSaved,
    this.onDeleted,
  });

  final rc.Credential? credential;
  final rc.CredentialKind initialKind;
  final bool lockKind;
  final bool embedded;
  final ValueChanged<rc.Credential>? onSaved;
  final VoidCallback? onDeleted;
}

/// Creates or edits one shared [rc.Credential] (SSH, Monitor, Proxy, or
/// Cloudflare service token).
class SharedCredentialEditPage extends ConsumerStatefulWidget {
  const SharedCredentialEditPage({super.key, this.args});

  final SharedCredentialEditArgs? args;

  static const route = AppRoute<rc.Credential?, SharedCredentialEditArgs>(
    page: SharedCredentialEditPage.new,
    path: '/route/credential/edit',
  );

  @override
  ConsumerState<SharedCredentialEditPage> createState() =>
      _SharedCredentialEditPageState();
}

class _SharedCredentialEditPageState
    extends ConsumerState<SharedCredentialEditPage> {
  late rc.CredentialKind _kind;
  final _nameCtrl = TextEditingController();
  final _userCtrl = TextEditingController();
  final _pwdCtrl = TextEditingController();
  final _agentCtrl = TextEditingController();
  List<String> _keyIds = [];
  bool _forwardAgent = false;
  rc.Credential? _loaded;

  rc.Credential? get _existing => _loaded;
  bool get _embedded => widget.args?.embedded ?? false;

  @override
  void initState() {
    super.initState();
    final cur = _loaded = widget.args?.credential;
    _kind = cur?.kind ?? widget.args?.initialKind ?? rc.CredentialKind.ssh;
    if (cur != null) {
      _nameCtrl.text = cur.name ?? '';
      switch (cur) {
        case rc.SshCredential(:final user, :final pwd, :final keyIds, :final identityAgent, :final forwardAgent):
          _userCtrl.text = user;
          _pwdCtrl.text = pwd ?? '';
          _keyIds = List<String>.from(keyIds);
          _agentCtrl.text = identityAgent ?? '';
          _forwardAgent = forwardAgent;
        case rc.MonitorCredential(:final pwd):
          _pwdCtrl.text = pwd ?? '';
        case rc.ProxyCredential(:final user, :final pwd):
          _userCtrl.text = user ?? '';
          _pwdCtrl.text = pwd ?? '';
        case rc.CloudflareCredential(:final clientId, :final clientSecret):
          _userCtrl.text = clientId;
          _pwdCtrl.text = clientSecret;
      }
    } else if (_kind == rc.CredentialKind.ssh) {
      _userCtrl.text = 'root';
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _userCtrl.dispose();
    _pwdCtrl.dispose();
    _agentCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final existing = _existing;
    final pkis = ref.watch(privateKeyProvider).keys;
    ref.watch(serversProvider);
    ref.watch(routeNodesProvider);

    final impact = existing == null
        ? null
        : Stores.credential.deleteImpact(existing.id);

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
                SegmentedTabs<rc.CredentialKind>(
                  expand: true,
                  selected: _kind,
                  onSelected: (v) => setState(() {
                    _kind = v;
                    if (v == rc.CredentialKind.ssh &&
                        _userCtrl.text.trim().isEmpty) {
                      _userCtrl.text = 'root';
                    }
                  }),
                  segments: [
                    for (final k in rc.CredentialKind.values)
                      SegmentedTab(value: k, label: credentialKindLabel(k)),
                  ],
                ),
                UIs.height13,
              ],
              Input(
                controller: _nameCtrl,
                label: libL10n.name,
                icon: Icons.label_outline,
                autoFocus: existing == null && !_embedded,
              ),
              if (_kind != rc.CredentialKind.monitor)
                Input(
                  controller: _userCtrl,
                  label: _kind == rc.CredentialKind.cloudflare
                      ? l10n.cloudflareServiceTokenId
                      : libL10n.user,
                  icon: _kind == rc.CredentialKind.cloudflare
                      ? Icons.badge_outlined
                      : Icons.person_outline,
                  hint: _kind == rc.CredentialKind.ssh ? 'root' : null,
                ),
              Input(
                controller: _pwdCtrl,
                label: _kind == rc.CredentialKind.cloudflare
                    ? l10n.cloudflareServiceTokenSecret
                    : libL10n.pwd,
                icon: Icons.lock_outline,
                obscureText: true,
                onReveal: _hasStoredSecret ? AppAuth.confirm : null,
              ),
              if (_kind == rc.CredentialKind.ssh) ...[
                _buildKeysTile(pkis),
                if (sshAgentSupported) ...[
                  Input(
                    controller: _agentCtrl,
                    label: 'IdentityAgent',
                    icon: Icons.badge_outlined,
                    hint: 'SSH_AUTH_SOCK',
                  ),
                  ListTile(
                    leading: const Icon(Icons.forward_outlined),
                    title: const Text('ForwardAgent'),
                    trailing: SwitchX(
                      value: _forwardAgent,
                      onChanged: (v) => setState(() => _forwardAgent = v),
                    ),
                    onTap: () => setState(() => _forwardAgent = !_forwardAgent),
                  ).cardx,
                ],
              ],
            ],
          ),
        ),
      ),
    );

    final actions = [
      if (existing != null)
        Btn.icon(
          icon: Icon(Icons.delete_outline, color: Theme.of(context).colorScheme.error),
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
                Icon(credentialKindIcon(_kind), size: 18),
                UIs.width7,
                Expanded(
                  child: Text(
                    existing?.name ?? l10n.sharedCredentials,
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
        title: Text(existing?.name ?? l10n.sharedCredentials),
        actions: actions,
      ),
      body: content,
    );
  }

  bool get _hasStoredSecret => switch (_existing) {
    rc.SshCredential(:final pwd) => pwd != null && pwd.isNotEmpty,
    rc.MonitorCredential(:final pwd) => pwd != null && pwd.isNotEmpty,
    rc.ProxyCredential(:final pwd) => pwd != null && pwd.isNotEmpty,
    rc.CloudflareCredential() => true,
    null => false,
  };

  Widget _buildKeysTile(List<PrivateKeyInfo> pkis) {
    final names = [
      for (final id in _keyIds)
        pkis.firstWhereOrNull((k) => k.id == id)?.name ?? id,
    ];
    return ListTile(
      leading: const Icon(Icons.vpn_key_outlined),
      title: Text(l10n.privateKey),
      subtitle: names.isEmpty ? null : Text(names.join(', ')),
      trailing: const Icon(Icons.keyboard_arrow_right),
      onTap: () async {
        if (pkis.isEmpty) {
          Toast.show(l10n.noPrivateKeyTip);
          return;
        }
        final picked = await context.showPickSheet<PrivateKeyInfo>(
          title: l10n.privateKey,
          items: pkis,
          display: (k) => k.name,
          initial: [
            for (final id in _keyIds) ?pkis.firstWhereOrNull((k) => k.id == id),
          ],
          multi: true,
          clearable: true,
        );
        if (picked == null || !mounted) return;
        setState(() => _keyIds = [for (final k in picked) k.id]);
      },
    ).cardx;
  }

  void _openServer(Spi spi) {
    ServerEditPage.route.go(context, args: ServerEditArgs(spi));
  }

  Future<void> _onDelete(rc.Credential existing) async {
    final impact = Stores.credential.deleteImpact(existing.id);
    final confirmed = await confirmDeleteSharedObject(
      context,
      label: existing.name ?? existing.derivedLabel,
      affectedServerIds: impact.affectedServerIds,
      referencingNodeIds: impact.referencingNodeIds,
      onOpenServer: _openServer,
    );
    if (!confirmed || !mounted) return;
    try {
      ref.read(routeCredentialsProvider.notifier).delete(existing.id);
    } on SharedObjectInUseException catch (e) {
      if (mounted) {
        await confirmDeleteSharedObject(
          context,
          label: existing.name ?? existing.derivedLabel,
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
    final pwd = _pwdCtrl.text.isEmpty ? null : _pwdCtrl.text;

    final rc.Credential built;
    switch (_kind) {
      case rc.CredentialKind.ssh:
        final user = _userCtrl.text.trim();
        if (user.isEmpty) {
          Toast.show('${libL10n.empty}: ${libL10n.user}');
          return;
        }
        final agent = _agentCtrl.text.trim();
        final existingFiles = _existing is rc.SshCredential
            ? (_existing as rc.SshCredential).identityFiles
            : const <String>[];
        built = rc.SshCredential(
          id: id,
          name: name,
          user: user,
          pwd: pwd,
          keyIds: _keyIds,
          identityFiles: existingFiles,
          identityAgent: agent.isEmpty ? null : agent,
          forwardAgent: _forwardAgent,
        );
      case rc.CredentialKind.monitor:
        built = rc.MonitorCredential(
          id: id,
          name: name,
          pwd: pwd,
        );
      case rc.CredentialKind.proxy:
        final user = _userCtrl.text.trim();
        final resolvedUser = user.isEmpty ? null : user;
        if (!_isValidProxyAuth(resolvedUser, pwd)) {
          Toast.show('${libL10n.invalid}: ${libL10n.user}/${libL10n.pwd}');
          return;
        }
        built = rc.ProxyCredential(
          id: id,
          name: name,
          user: resolvedUser,
          pwd: pwd,
        );
      case rc.CredentialKind.cloudflare:
        final clientId = _userCtrl.text.trim();
        final clientSecret = _pwdCtrl.text.trim();
        if (clientId.isEmpty || clientSecret.isEmpty) {
          Toast.show(l10n.cloudflareServiceTokenIncomplete);
          return;
        }
        built = rc.CloudflareCredential(
          id: id,
          name: name,
          clientId: clientId,
          clientSecret: clientSecret,
        );
    }

    if (_existing != null) {
      rc.Credential? observed = _existing;
      while (true) {
        final latest = Stores.credential.fetchOneRaw(_existing!.id);
        if (latest == observed) break;
        final overwrite = await context.showSheet<bool>(
          title: libL10n.attention,
          child: Text(const ServerChangedConcurrently().toString()),
          actions: Btnx.cancelRedOk,
        );
        if (overwrite != true || !mounted) return;
        // Recheck after the confirmation sheet closes: if sync wrote yet
        // another revision while the prompt was open, confirm again.
        final afterPrompt = Stores.credential.fetchOneRaw(_existing!.id);
        if (afterPrompt == latest) break;
        observed = latest;
      }
    }

    // Re-check SOCKS5 references right before persisting in case a concurrent
    // sync attached a SOCKS5 ProxyNode while the overwrite prompt was open.
    if (built is rc.ProxyCredential &&
        !_isValidProxyAuth(built.user, built.pwd)) {
      Toast.show('${libL10n.invalid}: ${libL10n.user}/${libL10n.pwd}');
      return;
    }

    try {
      ref.read(routeCredentialsProvider.notifier).save(built);
    } on DuplicateNameException catch (e) {
      Toast.error(l10n.nameAlreadyExistsFmt(e.name));
      return;
    } catch (e, s) {
      context.showErrSheet(e, s);
      return;
    }
    _loaded = built;
    if (_embedded) {
      widget.args?.onSaved?.call(built);
      Toast.success(libL10n.success);
    } else {
      context.pop(built);
    }
  }

  bool _isValidProxyAuth(String? user, String? pwd) {
    final existing = _existing;
    if (existing == null) return true;
    final usedBySocks5 = Stores.node.fetch().any(
      (n) =>
          n is ProxyNode &&
          n.credentialId == existing.id &&
          n.type == ProxyType.socks5,
    );
    return !usedBySocks5 || SshProxy.isValidSocks5Auth(user, pwd);
  }
}

/// Picks or creates the shared [rc.Credential] of [kind] a node uses.
class SharedCredentialTile extends StatelessWidget {
  const SharedCredentialTile({
    super.key,
    required this.kind,
    required this.credentials,
    required this.selectedId,
    required this.onChanged,
    this.required = false,
    this.pendingId,
    this.navTarget,
  });

  final rc.CredentialKind kind;

  /// The shared credentials of [kind] to pick from. [selectedId] may name
  /// another (one owned by a server, as a share installs it).
  final List<rc.Credential> credentials;
  final String? selectedId;
  final ValueChanged<String?> onChanged;
  final bool required;

  /// A credential synced in without its row yet.
  final String? pendingId;

  /// Where the editor opens; [NavTarget.root] from inside a sheet.
  final NavTarget? navTarget;

  rc.Credential? get _current {
    final id = selectedId;
    if (id == null) return null;
    final c = credentials.firstWhereOrNull((c) => c.id == id) ??
        Stores.credential.fetchOne(id);
    return c?.kind == kind ? c : null;
  }

  @override
  Widget build(BuildContext context) {
    final current = _current;
    final subtitle = current != null
        ? current.displayName
        : pendingId != null
        ? '?$pendingId'
        : (required ? libL10n.empty : libL10n.none);
    return ListTile(
      leading: const Icon(Icons.key_outlined),
      title: Text(l10n.settingsCredentials),
      subtitle: Text(subtitle, style: current == null ? UIs.text12Grey : null),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Btn.icon(
            icon: const Icon(Icons.add),
            text: libL10n.add,
            onTap: () => _create(context),
          ),
          const Icon(Icons.keyboard_arrow_right),
        ],
      ),
      onTap: () => choose(context),
    ).cardx;
  }

  /// Opens the pick sheet, or the editor when there is nothing to pick.
  Future<void> choose(BuildContext context) async {
    final current = _current;
    final items = [
      ?current,
      for (final c in credentials)
        if (c.id != current?.id) c,
    ];
    if (items.isEmpty) return _create(context);
    final picked = await context.showPickSheet<rc.Credential>(
      title: l10n.sharedCredentials,
      items: items,
      display: (c) => c.displayName,
      initial: current == null ? const [] : [current],
      multi: false,
      clearable: !required,
    );
    if (picked == null || !context.mounted) return;
    onChanged(picked.firstOrNull?.id);
  }

  Future<void> _create(BuildContext context) async {
    final created = await SharedCredentialEditPage.route.go(
      context,
      args: SharedCredentialEditArgs(initialKind: kind, lockKind: true),
      target: navTarget,
    );
    if (created == null || created.kind != kind || !context.mounted) return;
    onChanged(created.id);
  }
}
