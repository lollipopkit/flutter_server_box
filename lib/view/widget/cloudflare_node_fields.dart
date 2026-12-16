import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/cloudflare/errors.dart';
import 'package:server_box/core/cloudflare/manager.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/route/dial_cancel.dart';
import 'package:server_box/data/model/route/credential.dart' as rc;
import 'package:server_box/data/store/cloudflare_token.dart';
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

  /// Rebuilds when the shown session stops counting as signed in.
  Timer? _expiryTimer;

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
    _expiryTimer?.cancel();
    super.dispose();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  bool get _usesToken =>
      widget.credentialId != null || widget.pendingCredentialId != null;

  String get _sessionHost {
    final typed = widget.hostCtrl.text.trim();
    return typed.isNotEmpty ? typed : widget.fallbackHost.trim();
  }

  SharedCredentialTile _tokenTile() => SharedCredentialTile(
    kind: rc.CredentialKind.cloudflare,
    credentials: Stores.credential.fetchShared(
      kind: rc.CredentialKind.cloudflare,
    )..sort((a, b) => a.displayName.compareTo(b.displayName)),
    selectedId: widget.credentialId,
    pendingId: widget.pendingCredentialId,
    required: true,
    onChanged: widget.onCredentialChanged,
    // The root navigator, so its editor also stands above a sheet.
    navTarget: NavTarget.root,
  );

  @override
  Widget build(BuildContext context) {
    _expiryTimer?.cancel();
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
            onSelected: (v) => v
                ? _tokenTile().choose(context)
                : widget.onCredentialChanged(null),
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
          _tokenTile()
        else if (sessionHost.isNotEmpty)
          _buildSessionTile(sessionHost),
      ],
    );
  }

  Widget _buildSessionTile(String host) {
    final now = DateTime.now().toUtc();
    final cached = CloudflareAccessManager.shared.tokenForHost(host, now: now);
    if (cached?.expiresAt case final exp?) {
      // The store stops handing a token out this long before it expires; a
      // little after that, so the rebuild never lands just before it.
      final left =
          exp.difference(now) -
          CloudflareAccessTokenRecord.expiryMargin +
          const Duration(milliseconds: 50);
      _expiryTimer = Timer(left.isNegative ? Duration.zero : left, _rebuild);
    }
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
          ? const SizedLoading(
              18,
              padding: 0,
              builder: SizedLoading.circularBuilder,
            )
          : Btn.text(
              text: l10n.tailscaleSignIn,
              onTap: () => _signIn(host),
            ),
    ).cardx;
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
      if (!e.isUserDecision) Toast.error(e.messageWithDetail);
    } finally {
      if (identical(_signInCancel, cancel)) _signInCancel = null;
      if (mounted) setState(() {});
    }
  }
}
