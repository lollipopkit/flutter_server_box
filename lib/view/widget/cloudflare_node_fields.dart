import 'package:fl_lib/fl_lib.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/cloudflare/errors.dart';
import 'package:server_box/core/cloudflare/manager.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/route/dial_cancel.dart';
import 'package:server_box/data/model/route/credential.dart' as rc;
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/view/page/route/credentials_page.dart';

/// Hostname, sign-in method and session of a `CloudflareNode`: a browser
/// sign-in, or a shared [rc.CloudflareCredential] (service token).
class CloudflareNodeFields extends StatefulWidget {
  const CloudflareNodeFields({
    super.key,
    required this.hostCtrl,
    required this.credentialId,
    required this.onCredentialChanged,
    this.fallbackHost = '',
    this.pendingCredentialId,
  });

  final TextEditingController hostCtrl;
  final String? credentialId;
  final ValueChanged<String?> onCredentialChanged;

  /// The host a browser session is for while [hostCtrl] is empty.
  final String fallbackHost;

  /// A credential synced in without its row yet.
  final String? pendingCredentialId;

  @override
  State<CloudflareNodeFields> createState() => _CloudflareNodeFieldsState();
}

class _CloudflareNodeFieldsState extends State<CloudflareNodeFields> {
  DialCancel? _signInCancel;

  @override
  void initState() {
    super.initState();
    widget.hostCtrl.addListener(_rebuild);
  }

  @override
  void didUpdateWidget(CloudflareNodeFields old) {
    super.didUpdateWidget(old);
    if (!identical(old.hostCtrl, widget.hostCtrl)) {
      old.hostCtrl.removeListener(_rebuild);
      widget.hostCtrl.addListener(_rebuild);
    }
  }

  @override
  void dispose() {
    widget.hostCtrl.removeListener(_rebuild);
    _signInCancel?.cancel();
    super.dispose();
  }

  void _rebuild() => setState(() {});

  bool get _usesToken =>
      widget.credentialId != null || widget.pendingCredentialId != null;

  String get _sessionHost {
    final typed = widget.hostCtrl.text.trim();
    return typed.isNotEmpty ? typed : widget.fallbackHost.trim();
  }

  static List<rc.Credential> get _tokens =>
      Stores.credential.fetchShared(kind: rc.CredentialKind.cloudflare);

  @override
  Widget build(BuildContext context) {
    final sessionHost = _sessionHost;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: SegmentedTabs<bool>(
            expand: true,
            selected: _usesToken,
            onSelected: (v) => v ? _pickToken() : widget.onCredentialChanged(null),
            segments: [
              SegmentedTab(value: false, label: l10n.cloudflareAuthBrowser),
              SegmentedTab(value: true, label: l10n.cloudflareAuthServiceToken),
            ],
          ),
        ),
        Input(
          controller: widget.hostCtrl,
          label: l10n.cloudflareHostname,
          icon: Icons.cloud_outlined,
        ),
        if (_usesToken)
          _buildTokenTile()
        else if (sessionHost.isNotEmpty)
          _buildSessionTile(sessionHost),
      ],
    );
  }

  Widget _buildTokenTile() {
    final id = widget.credentialId ?? widget.pendingCredentialId;
    final cred = id == null ? null : Stores.credential.fetchOne(id);
    return ListTile(
      leading: const Icon(Icons.key_outlined),
      title: Text(l10n.cloudflareAuthServiceToken),
      subtitle: Text(
        cred?.displayName ?? '?$id',
        style: cred == null ? UIs.text12Grey : null,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Btn.icon(
            icon: const Icon(Icons.add),
            text: libL10n.add,
            onTap: _createToken,
          ),
          const Icon(Icons.keyboard_arrow_right),
        ],
      ),
      onTap: _pickToken,
    ).cardx;
  }

  Widget _buildSessionTile(String host) {
    final cached = CloudflareAccessManager.shared.tokenForHost(host);
    final signingIn = _signInCancel != null;
    return ListTile(
      leading: Icon(
        cached != null ? Icons.verified_user_outlined : Icons.login,
      ),
      title: Text(
        cached != null ? l10n.cloudflareSignedIn : l10n.cloudflareNotSignedIn,
      ),
      subtitle: cached != null
          ? Text(cached.authDomain, style: UIs.text12Grey)
          : null,
      trailing: cached != null
          ? Btn.text(
              text: l10n.cloudflareSignOut,
              onTap: () {
                CloudflareAccessManager.shared.signOut(host);
                setState(() {});
              },
            )
          : signingIn
          ? const SizedLoading(18, builder: SizedLoading.circularBuilder)
          : Btn.text(
              text: l10n.tailscaleSignIn,
              onTap: () => _signIn(host),
            ),
    ).cardx;
  }

  Future<void> _pickToken() async {
    final tokens = _tokens;
    if (tokens.isEmpty) return _createToken();
    final current = tokens.firstWhereOrNull((c) => c.id == widget.credentialId);
    final picked = await context.showPickSheet<rc.Credential>(
      title: l10n.cloudflareAuthServiceToken,
      items: tokens,
      display: (c) => c.displayName,
      initial: current == null ? const [] : [current],
      multi: false,
    );
    final id = picked?.firstOrNull?.id;
    if (id == null || !mounted) return;
    widget.onCredentialChanged(id);
  }

  Future<void> _createToken() async {
    // The root navigator, so it also stands above the sheet this may be in.
    final created = await SharedCredentialEditPage.route.go(
      context,
      args: const SharedCredentialEditArgs(
        initialKind: rc.CredentialKind.cloudflare,
        lockKind: true,
      ),
      target: NavTarget.root,
    );
    if (created is! rc.CloudflareCredential || !mounted) return;
    widget.onCredentialChanged(created.id);
  }

  Future<void> _signIn(String host) async {
    if (_signInCancel != null) return;
    final cancel = DialCancel();
    setState(() => _signInCancel = cancel);
    try {
      await CloudflareAccessManager.shared.signIn(host: host, cancel: cancel);
    } on DialCancelledException {
      return;
    } on CloudflareAccessErr catch (e) {
      if (!e.isUserDecision) Toast.error(e.message);
    } finally {
      if (identical(_signInCancel, cancel)) _signInCancel = null;
      if (mounted) setState(() {});
    }
  }
}
