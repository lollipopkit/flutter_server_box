// TODO(#2107): remove legacy SSH proxy UI in PR 7 once SharedNodesPage replaces it completely.
import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/utils/app_auth.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_proxy.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/ssh_proxy.dart';
import 'package:server_box/data/store/entity_store.dart';
import 'package:server_box/view/widget/group_title.dart';
import 'package:server_box/view/widget/status/server_side_tile.dart';

final class SshProxyEditPageArgs {
  /// The proxy being edited, or null to create one.
  final SshProxy? proxy;
  final bool embedded;
  final ValueChanged<SshProxy>? onSaved;
  final VoidCallback? onDeleted;
  final ValueChanged<bool>? onDirtyChanged;
  final void Function(BuildContext context, Spi spi)? onOpenServer;

  const SshProxyEditPageArgs({
    this.proxy,
    this.embedded = false,
    this.onSaved,
    this.onDeleted,
    this.onDirtyChanged,
    this.onOpenServer,
  });
}

/// Creates or edits one reusable SOCKS5 / HTTP CONNECT proxy.
class SshProxyEditPage extends ConsumerStatefulWidget {
  final SshProxyEditPageArgs? args;

  const SshProxyEditPage({super.key, this.args});

  @override
  ConsumerState<SshProxyEditPage> createState() => _SshProxyEditPageState();

  static const route = AppRoute<SshProxy?, SshProxyEditPageArgs>(
    page: SshProxyEditPage.new,
    path: '/ssh_proxy/edit',
  );
}

final class _PwdRevisionNotifier extends Notifier<int> {
  _PwdRevisionNotifier(this._key);

  // ignore: unused_field
  final Object _key;

  @override
  int build() => 0;

  void bump() => state = state + 1;
}

final _pwdRevisionProvider = NotifierProvider.autoDispose
    .family<_PwdRevisionNotifier, int, Object>(_PwdRevisionNotifier.new);

class _SshProxyEditPageState extends ConsumerState<SshProxyEditPage> {
  final _stateKey = Object();
  final _nameCtrl = TextEditingController();
  final _hostCtrl = TextEditingController();
  final _hostFocus = FocusNode();
  final _portCtrl = TextEditingController();
  final _userCtrl = TextEditingController();
  final _pwdCtrl = TextEditingController();
  final _type = ValueNotifier<SshProxyType>(SshProxyType.socks5);

  var _lastHostLen = 0;
  (SshProxyType, String, int)? _userEndpoint;
  (SshProxyType, String, int)? _pwdEndpoint;
  var _userFromOrigin = false;
  var _pwdFromOrigin = false;

  /// What the form was loaded from, to tell a change saved elsewhere since.
  SshProxy? _baselineProxy;
  String _baselineName = '';
  SshProxyType _baselineType = SshProxyType.socks5;
  String _baselineHost = '';
  String _baselinePort = '${SshProxyType.socks5.defaultPort}';
  String _baselineUser = '';
  String _baselinePwd = '';
  int _pwdRevision = 0;
  bool _lastReportedDirty = false;

  /// Set while [_syncFromProxy] fills the fields, whose listeners would
  /// otherwise report each half-filled state.
  bool _syncing = false;

  late final _notifier = ref.read(sshProxyProvider.notifier);

  SshProxy? get proxy => widget.args?.proxy;
  bool get _embedded => widget.args?.embedded ?? false;

  bool get _hasUnsavedEdits =>
      _nameCtrl.text != _baselineName ||
      _type.value != _baselineType ||
      _hostCtrl.text != _baselineHost ||
      _portCtrl.text != _baselinePort ||
      _userCtrl.text != _baselineUser ||
      _pwdCtrl.text != _baselinePwd;

  void _notifyDirty() {
    if (_syncing) return;
    final dirty = _hasUnsavedEdits;
    if (dirty == _lastReportedDirty) return;
    _lastReportedDirty = dirty;
    widget.args?.onDirtyChanged?.call(dirty);
  }

  void _syncFromProxy(SshProxy? existing) {
    _syncing = true;
    try {
      _fillFrom(existing);
    } finally {
      _syncing = false;
    }
    _notifyDirty();
  }

  void _fillFrom(SshProxy? existing) {
    _baselineProxy = existing;
    _baselineName = existing?.name ?? '';
    _baselineType = existing?.type ?? SshProxyType.socks5;
    _baselineHost = existing?.host ?? '';
    _baselinePort = '${existing?.port ?? SshProxyType.socks5.defaultPort}';
    _baselineUser = existing?.user ?? '';
    _baselinePwd = existing?.pwd ?? '';

    _nameCtrl.text = _baselineName;
    _type.value = _baselineType;
    _hostCtrl.text = _baselineHost;
    _lastHostLen = _baselineHost.length;
    _portCtrl.text = _baselinePort;
    _userCtrl.text = _baselineUser;
    _pwdCtrl.text = _baselinePwd;
    _pwdRevision++;

    if (existing == null) {
      _userEndpoint = null;
      _userFromOrigin = false;
      _pwdEndpoint = null;
      _pwdFromOrigin = false;
      return;
    }
    final endpoint = (
      existing.type,
      SshProxy.stripBrackets(existing.host).toLowerCase(),
      existing.port,
    );
    if (existing.user?.isNotEmpty ?? false) {
      _userEndpoint = endpoint;
      _userFromOrigin = true;
    } else {
      _userEndpoint = null;
      _userFromOrigin = false;
    }
    if (existing.pwd?.isNotEmpty ?? false) {
      _pwdEndpoint = endpoint;
      _pwdFromOrigin = true;
    } else {
      _pwdEndpoint = null;
      _pwdFromOrigin = false;
    }
  }

  void _applySaved(SshProxy saved) {
    _syncFromProxy(saved);
    ref.read(_pwdRevisionProvider(_stateKey).notifier).bump();
  }

  @override
  void initState() {
    super.initState();
    _hostFocus.addListener(_onHostFocusChange);
    final existing = proxy;
    if (existing == null) {
      _portCtrl.text = _baselinePort;
    } else {
      _syncFromProxy(existing);
    }
    _nameCtrl.addListener(_notifyDirty);
    _hostCtrl.addListener(_notifyDirty);
    _portCtrl.addListener(_notifyDirty);
    _userCtrl.addListener(_notifyDirty);
    _pwdCtrl.addListener(_notifyDirty);
    _type.addListener(_notifyDirty);
  }

  @override
  void didUpdateWidget(covariant SshProxyEditPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = widget.args?.proxy;
    final prev = oldWidget.args?.proxy;
    if (next?.id != prev?.id) {
      _syncFromProxy(next);
    } else if (next != null && next != prev && !_hasUnsavedEdits) {
      _syncFromProxy(next);
    }
  }

  @override
  void dispose() {
    _nameCtrl.removeListener(_notifyDirty);
    _hostCtrl.removeListener(_notifyDirty);
    _portCtrl.removeListener(_notifyDirty);
    _userCtrl.removeListener(_notifyDirty);
    _pwdCtrl.removeListener(_notifyDirty);
    _type.removeListener(_notifyDirty);
    _hostFocus.removeListener(_onHostFocusChange);
    _nameCtrl.dispose();
    _hostCtrl.dispose();
    _hostFocus.dispose();
    _portCtrl.dispose();
    _userCtrl.dispose();
    _pwdCtrl.dispose();
    _type.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final savedRevision = ref.watch(_pwdRevisionProvider(_stateKey));
    final existing = proxy;
    final serversState = ref.watch(serversProvider);
    final orderedServers = serversState.serverOrder.isEmpty
        ? serversState.servers.values
        : [
            for (final id in serversState.serverOrder)
              ?serversState.servers[id],
            for (final entry in serversState.servers.entries)
              if (!serversState.serverOrder.contains(entry.key)) entry.value,
          ];
    final linkedServers = existing == null
        ? const <Spi>[]
        : [
            for (final spi in orderedServers)
              if (spi.ssh?.proxyId == existing.id) spi,
          ];
    final shared = linkedServers.length;

    final body = GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => FocusScope.of(context).unfocus(),
      child: SafeArea(
        top: !_embedded,
        child: SingleChildScrollView(
          padding: _embedded
              ? const EdgeInsets.fromLTRB(20, 14, 20, 32)
              : const EdgeInsets.fromLTRB(17, 10, 17, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (shared > 1) ...[
                    ListTile(
                      leading: const Icon(Icons.groups_outlined),
                      title: Text(l10n.bmcAccountShared(shared)),
                      subtitle: Text(
                        l10n.sshProxySharedTip,
                        style: UIs.textGrey,
                      ),
                    ).cardx,
                    const SizedBox(height: 6),
                  ],
                  Input(
                    controller: _nameCtrl,
                    label: libL10n.name,
                    icon: Icons.label_outline,
                    hint: 'office-socks5',
                    suggestion: false,
                    autoFocus: existing == null && !_embedded,
                  ),
                  _type.listenVal(
                    (val) => ListTile(
                      leading: const Icon(Icons.alt_route),
                      title: Text(l10n.uptimerType),
                      trailing: ContextMenuButton(
                        actions: () => [
                          for (final item in SshProxyType.values)
                            ContextMenuAction(
                              text: item.label,
                              checked: item == val,
                              onTap: () => _onTypeChanged(item),
                            ),
                        ],
                        child: ContextMenuButton.value(Text(val.label)),
                      ),
                    ).cardx,
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 5,
                        child: Input(
                          controller: _hostCtrl,
                          node: _hostFocus,
                          label: libL10n.host,
                          icon: Icons.dns_outlined,
                          hint: '127.0.0.1 / socks5://user:pass@host:1080',
                          type: TextInputType.url,
                          suggestion: false,
                          onChanged: _onHostChanged,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        flex: 3,
                        child: Input(
                          controller: _portCtrl,
                          label: libL10n.port,
                          hint: '1080',
                          type: TextInputType.number,
                          suggestion: false,
                        ),
                      ),
                    ],
                  ),
                  Input(
                    controller: _userCtrl,
                    label: libL10n.user,
                    icon: Icons.person_outline,
                    suggestion: false,
                    onChanged: (_) => _onUserChanged(),
                  ),
                  Input(
                    key: ValueKey('proxy-pwd-$_pwdRevision-$savedRevision'),
                    controller: _pwdCtrl,
                    label: libL10n.pwd,
                    icon: Icons.password,
                    obscureText: true,
                    onReveal: (proxy?.pwd?.isNotEmpty ?? false)
                        ? AppAuth.confirm
                        : null,
                    suggestion: false,
                    onChanged: (_) => _onPwdChanged(),
                    onSubmitted: (_) => _onSave(),
                  ),
                  if (existing != null) ...[
                    const SizedBox(height: 8),
                    GroupTitle('${libL10n.server} (${linkedServers.length})'),
                    _buildLinkedServers(context, linkedServers),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );

    if (_embedded) {
      return Scaffold(
        body: Column(
          children: [
            _buildEmbeddedHeader(context, existing, shared),
            Expanded(child: body),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: CustomAppBar(
        title: Text(existing == null ? libL10n.add : existing.name),
        actions: _buildHeaderActions(existing, shared),
      ),
      body: body,
    );
  }

  Widget _buildEmbeddedHeader(
    BuildContext context,
    SshProxy? existing,
    int shared,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: CustomAppBar.appBarHeight,
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(18, 4, 8, 4),
            child: Row(
              children: [
                Expanded(
                  child: existing == null
                      ? Text(
                          '${libL10n.add} ${l10n.sshProxy}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        )
                      : Row(
                          children: [
                            Flexible(
                              child: Text(
                                existing.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            SidePillBadge(
                              label: existing.type.label,
                              mono: true,
                            ),
                          ],
                        ),
                ),
                ..._buildHeaderActions(existing, shared),
              ],
            ),
          ),
        ),
        Divider(
          height: Hairline.thickness,
          thickness: Hairline.thickness,
          color: Hairline.color(context),
        ),
      ],
    );
  }

  List<Widget> _buildHeaderActions(SshProxy? existing, int shared) {
    return [
      if (existing != null)
        Btn.icon(
          text: libL10n.delete,
          onTap: () => _onDelete(existing, shared),
          icon: const Icon(Icons.delete_outline, size: 18),
        ),
      Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(4, 0, 8, 0),
        child: FilledButton(
          onPressed: _onSave,
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 17),
            visualDensity: VisualDensity.compact,
          ),
          child: Text(libL10n.save),
        ),
      ),
    ];
  }

  Widget _buildLinkedServers(BuildContext context, List<Spi> servers) {
    if (servers.isEmpty) {
      return CardX(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Text(libL10n.none, style: UIs.text12Grey),
        ),
      );
    }
    final onOpenServer = widget.args?.onOpenServer;
    return CardX(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final spi in servers)
              if (onOpenServer != null)
                ActionChip(
                  avatar: const Icon(Icons.dns_outlined, size: 15),
                  label: Text(
                    spi.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => onOpenServer(context, spi),
                )
              else
                Chip(
                  avatar: const Icon(Icons.dns_outlined, size: 15),
                  label: Text(
                    spi.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  visualDensity: VisualDensity.compact,
                ),
          ],
        ),
      ),
    );
  }
}

extension on _SshProxyEditPageState {
  void _onTypeChanged(SshProxyType next) {
    final prev = _type.value;
    if (prev == next) return;
    _type.value = next;
    final portText = _portCtrl.text.trim();
    if (portText.isEmpty || portText == '${prev.defaultPort}') {
      _portCtrl.text = '${next.defaultPort}';
    }
  }

  /// Expands a pasted proxy URI (length jump >= 6) without interrupting manual
  /// character-by-character typing; typing a URI manually is expanded on blur
  /// or save instead.
  void _onHostChanged(String value) {
    final delta = value.length - _lastHostLen;
    _lastHostLen = value.length;
    if (delta < 6) return;
    _applyUriIfValid(value);
  }

  void _onHostFocusChange() {
    if (!_hostFocus.hasFocus) {
      _applyUriIfValid(_hostCtrl.text);
    }
  }

  (SshProxyType, String, int)? _currentEndpoint() {
    final host = SshProxy.stripBrackets(_hostCtrl.text).toLowerCase();
    final port = int.tryParse(_portCtrl.text.trim());
    if (host.isEmpty || port == null || port < 1 || port > 65535) return null;
    return (_type.value, host, port);
  }

  void _onUserChanged() {
    _userFromOrigin = false;
    _userEndpoint = _userCtrl.text.trim().isEmpty ? null : _currentEndpoint();
  }

  void _onPwdChanged() {
    _pwdFromOrigin = false;
    _pwdEndpoint = _pwdCtrl.text.isEmpty ? null : _currentEndpoint();
  }

  bool _applyUriIfValid(String value) {
    final parsed = SshProxy.tryParseUri(value);
    if (parsed == null) return false;
    final nextEndpoint = (parsed.type, parsed.host.toLowerCase(), parsed.port);
    final userChanged = _userEndpoint != null && _userEndpoint != nextEndpoint;
    final pwdChanged = _pwdEndpoint != null && _pwdEndpoint != nextEndpoint;
    _type.value = parsed.type;
    _hostCtrl.text = parsed.host;
    _lastHostLen = parsed.host.length;
    _portCtrl.text = '${parsed.port}';

    // Replace credentials tied to a previous endpoint so secrets cannot leak
    // onto a different proxy, while preserving credentials on same-endpoint URIs.
    if (parsed.user != null) {
      _userCtrl.text = parsed.user!;
      _userEndpoint = nextEndpoint;
      _userFromOrigin = true;
    } else if (userChanged) {
      _userCtrl.text = '';
      _userEndpoint = null;
      _userFromOrigin = false;
    } else if (_userCtrl.text.trim().isNotEmpty) {
      _userEndpoint ??= nextEndpoint;
    }

    if (parsed.pwd != null) {
      _pwdCtrl.text = parsed.pwd!;
      _pwdEndpoint = nextEndpoint;
      _pwdFromOrigin = true;
    } else if (pwdChanged) {
      _pwdCtrl.text = '';
      _pwdEndpoint = null;
      _pwdFromOrigin = false;
    } else if (_pwdCtrl.text.isNotEmpty) {
      _pwdEndpoint ??= nextEndpoint;
    }

    if (_nameCtrl.text.trim().isEmpty) {
      _nameCtrl.text = parsed.host;
    }
    return true;
  }

  Future<void> _onSave() async {
    _applyUriIfValid(_hostCtrl.text);
    // One snapshot of the form: the sheet below can outlast an edit of it.
    final type = _type.value;
    final host = SshProxy.stripBrackets(_hostCtrl.text);
    final name = _nameCtrl.text.trim();
    final port = int.tryParse(_portCtrl.text.trim());
    if (name.isEmpty ||
        !SshProxy.isValidHost(host) ||
        port == null ||
        port < 1 ||
        port > 65535) {
      Toast.error(libL10n.fail, body: libL10n.invalid);
      return;
    }

    final user = _userCtrl.text.trim().selfNotEmptyOrNull;
    final pwd = _pwdCtrl.text.selfNotEmptyOrNull;

    // Refuse stale credentials belonging to a previous saved/URI endpoint when
    // the user changed type, host (including plain non-URI edits), or port
    // without updating or clearing each credential.
    final effectiveEndpoint = (type, host.toLowerCase(), port);
    final staleUser =
        user != null &&
        _userFromOrigin &&
        _userEndpoint != null &&
        _userEndpoint != effectiveEndpoint;
    final stalePwd =
        pwd != null &&
        _pwdFromOrigin &&
        _pwdEndpoint != null &&
        _pwdEndpoint != effectiveEndpoint;
    if (staleUser || stalePwd) {
      Toast.error(libL10n.fail, body: libL10n.invalid);
      return;
    }

    switch (type) {
      case SshProxyType.socks5:
        if (!SshProxy.isValidSocks5Auth(user, pwd)) {
          Toast.error(libL10n.fail, body: libL10n.invalid);
          return;
        }
      case SshProxyType.http:
        if (user != null && user.contains(':')) {
          Toast.error(libL10n.fail, body: libL10n.invalid);
          return;
        }
    }

    // Every field comes from the form, so a change stored since it loaded
    // (another editor of the same proxy, a sync) is overwritten only once
    // confirmed — and checked again after the sheet, which it can outlast.
    var existing = proxy;
    // What this form was loaded from when the save began: `_baselineProxy`
    // moves if the page re-syncs while the sheet is open.
    final loaded = _baselineProxy;
    // Deleted elsewhere since it opened: saving brings it back, id and all,
    // so the servers naming it reach it again.
    var stored = existing != null;
    SshProxy? confirmed;
    while (existing != null) {
      final id = existing.id;
      final latest = ref
          .read(sshProxyProvider)
          .proxies
          .firstWhereOrNull((p) => p.id == id);
      if (latest == null) {
        stored = false;
        break;
      }
      existing = latest;
      if (latest == loaded || latest == confirmed) break;
      final overwrite = await context.showSheet<bool>(
        title: libL10n.attention,
        child: Text(l10n.changedElsewhereOverwrite(latest.name)),
        actions: Btnx.cancelRedOk,
      );
      if (overwrite != true || !mounted) return;
      confirmed = latest;
    }
    final saved =
        existing?.copyWith(
          name: name,
          type: type,
          host: host,
          port: port,
          user: () => user,
          pwd: () => pwd,
        ) ??
        SshProxy(
          id: ShortId.generate(),
          name: name,
          type: type,
          host: host,
          port: port,
          user: user,
          pwd: pwd,
        );

    try {
      if (!stored) {
        _notifier.add(saved);
      } else {
        _notifier.update(existing!, saved);
      }
    } on DuplicateNameException catch (e) {
      Toast.error(l10n.nameAlreadyExistsFmt(e.name));
      return;
    } catch (e, s) {
      Loggers.app.warning('SshProxy save failed', e, s);
      Toast.error(libL10n.fail);
      return;
    }
    _applySaved(saved);
    if (_embedded) {
      Toast.success(libL10n.saved);
      widget.args?.onSaved?.call(saved);
    } else {
      context.pop(saved);
    }
  }

  Future<void> _onDelete(SshProxy existing, int shared) async {
    final sure = await context.showSheet<bool>(
      title: libL10n.attention,
      child: Text(
        shared > 0
            ? '${libL10n.askContinue(libL10n.delete)}\n\n'
                  '${l10n.sshProxyInUse(shared)}'
            : libL10n.askContinue('${libL10n.delete}(${existing.name})'),
      ),
      actions: Btnx.cancelRedOk,
    );
    if (sure != true || !mounted) return;

    try {
      _notifier.delete(existing);
    } catch (e, s) {
      Loggers.app.warning('SshProxy delete failed', e, s);
      if (mounted) Toast.error(libL10n.fail);
      return;
    }
    if (!mounted) return;
    if (_embedded) {
      widget.args?.onDeleted?.call();
    } else {
      context.pop();
    }
  }
}
