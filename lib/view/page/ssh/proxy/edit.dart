import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/utils/app_auth.dart';
import 'package:server_box/data/model/server/ssh_proxy.dart';
import 'package:server_box/data/provider/server/ssh_proxy.dart';
import 'package:server_box/data/store/entity_store.dart';

final class SshProxyEditPageArgs {
  /// The proxy being edited, or null to create one.
  final SshProxy? proxy;

  const SshProxyEditPageArgs({this.proxy});
}

/// Creates or edits one reusable SOCKS5 / HTTP CONNECT proxy.
class SshProxyEditPage extends ConsumerStatefulWidget {
  final SshProxyEditPageArgs? args;

  const SshProxyEditPage({super.key, this.args});

  @override
  ConsumerState<SshProxyEditPage> createState() => _SshProxyEditPageState();

  static const route = AppRoute(
    page: SshProxyEditPage.new,
    path: '/ssh_proxy/edit',
  );
}

class _SshProxyEditPageState extends ConsumerState<SshProxyEditPage> {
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

  late final _notifier = ref.read(sshProxyProvider.notifier);

  SshProxy? get proxy => widget.args?.proxy;

  @override
  void initState() {
    super.initState();
    _hostFocus.addListener(_onHostFocusChange);
    final existing = proxy;
    if (existing == null) {
      _portCtrl.text = '${SshProxyType.socks5.defaultPort}';
      return;
    }
    _nameCtrl.text = existing.name;
    _type.value = existing.type;
    _hostCtrl.text = existing.host;
    _lastHostLen = existing.host.length;
    _portCtrl.text = '${existing.port}';
    _userCtrl.text = existing.user ?? '';
    _pwdCtrl.text = existing.pwd ?? '';
    final endpoint = (
      existing.type,
      SshProxy.stripBrackets(existing.host).toLowerCase(),
      existing.port,
    );
    if (existing.user?.isNotEmpty ?? false) {
      _userEndpoint = endpoint;
      _userFromOrigin = true;
    }
    if (existing.pwd?.isNotEmpty ?? false) {
      _pwdEndpoint = endpoint;
      _pwdFromOrigin = true;
    }
  }

  @override
  void dispose() {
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
    final existing = proxy;
    final shared = existing == null ? 0 : _notifier.serversUsing(existing.id);

    return Scaffold(
      appBar: CustomAppBar(
        title: Text(existing == null ? libL10n.add : l10n.sshProxy),
        actions: [
          if (existing != null)
            IconButton(
              tooltip: libL10n.delete,
              onPressed: () => _onDelete(existing, shared),
              icon: const Icon(Icons.delete),
            ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 17),
          children: [
            if (shared > 1)
              ListTile(
                leading: const Icon(Icons.groups_outlined),
                title: Text(l10n.bmcAccountShared(shared)),
                subtitle: Text(l10n.sshProxySharedTip, style: UIs.textGrey),
              ).cardx,
            Input(
              controller: _nameCtrl,
              label: libL10n.name,
              icon: Icons.label_outline,
              hint: 'office-socks5',
              suggestion: false,
              autoFocus: existing == null,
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
            Input(
              controller: _hostCtrl,
              node: _hostFocus,
              label: libL10n.host,
              icon: Icons.dns_outlined,
              hint: '127.0.0.1 / socks5://user:pass@host:1080',
              type: TextInputType.url,
              suggestion: false,
              onChanged: _onHostChanged,
            ),
            Input(
              controller: _portCtrl,
              label: libL10n.port,
              icon: Icons.numbers,
              hint: '1080',
              type: TextInputType.number,
              suggestion: false,
            ),
            Input(
              controller: _userCtrl,
              label: libL10n.user,
              icon: Icons.person_outline,
              suggestion: false,
              onChanged: (_) => _onUserChanged(),
            ),
            Input(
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
            const SizedBox(height: 17),
            Btn.tile(
              text: libL10n.save,
              icon: const Icon(Icons.save),
              onTap: _onSave,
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

  void _onSave() {
    _applyUriIfValid(_hostCtrl.text);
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
    final effectiveEndpoint = (_type.value, host.toLowerCase(), port);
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

    switch (_type.value) {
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

    final existing = proxy;
    final saved =
        existing?.copyWith(
          name: name,
          type: _type.value,
          host: host,
          port: port,
          user: () => user,
          pwd: () => pwd,
        ) ??
        SshProxy(
          id: ShortId.generate(),
          name: name,
          type: _type.value,
          host: host,
          port: port,
          user: user,
          pwd: pwd,
        );

    try {
      if (existing == null) {
        _notifier.add(saved);
      } else {
        _notifier.update(existing, saved);
      }
    } on DuplicateNameException catch (e) {
      Toast.error(l10n.nameAlreadyExistsFmt(e.name));
      return;
    } catch (e) {
      Toast.error(libL10n.fail, body: '$e');
      return;
    }
    context.pop(saved);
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
    if (sure != true) return;

    _notifier.delete(existing);
    if (mounted) context.pop();
  }
}
