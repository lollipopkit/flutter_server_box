import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dartssh2/dartssh2.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/ssh/identities.dart';
import 'package:server_box/core/ssh/key_passphrase.dart';
import 'package:server_box/core/ssh/key_unlock.dart';
import 'package:server_box/core/ssh/keygen.dart';
import 'package:server_box/core/utils/app_auth.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/server/private_key_info.dart';
import 'package:server_box/data/provider/private_key.dart';
import 'package:server_box/data/provider/route/topology.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/res/misc.dart';
import 'package:server_box/data/store/entity_store.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/view/widget/group_title.dart';
import 'package:server_box/view/widget/route_delete_confirm.dart';

const _format = 'text/plain';
final _whitespaceRegex = RegExp(r'\s+');
final _pemBeginRegex = RegExp(r'^-----BEGIN ([A-Z0-9 ]+)-----$');
final _pemEndRegex = RegExp(r'^-----END ([A-Z0-9 ]+)-----$');

int privateKeyUtf8Length(String value) => utf8.encode(value).length;

String standardizePrivateKeyLineSeparators(String value) {
  return value.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
}

/// Normalizes PEM body whitespace and ensures a trailing newline.
String normalizePrivateKeyText(String key) {
  final lines = key.split('\n');
  if (lines.length < 3) return key;

  final header = lines.first;
  final footer = lines.last;
  final headerMatch = _pemBeginRegex.firstMatch(header);
  final footerMatch = _pemEndRegex.firstMatch(footer);
  if (headerMatch == null || footerMatch == null) return key;
  if (headerMatch.group(1) != footerMatch.group(1)) return key;

  final bodyLines = lines.sublist(1, lines.length - 1);
  final hasMetadataHeaders = bodyLines.any(
    (line) => line.contains(':') && !line.startsWith('-----'),
  );
  if (hasMetadataHeaders) return key.endsWith('\n') ? key : '$key\n';

  final cleanBody = bodyLines.join('').replaceAll(_whitespaceRegex, '');
  final buffer = StringBuffer()..writeln(header);
  for (var i = 0; i < cleanBody.length; i += 64) {
    final end = (i + 64 < cleanBody.length) ? i + 64 : cleanBody.length;
    buffer.writeln(cleanBody.substring(i, end));
  }
  buffer.writeln(footer);
  return buffer.toString();
}

final class PrivateKeyEditPageArgs {
  final PrivateKeyInfo? pki;
  final bool embedded;
  final ValueChanged<PrivateKeyInfo>? onSaved;
  final VoidCallback? onDeleted;
  final ValueChanged<bool>? onDirtyChanged;

  const PrivateKeyEditPageArgs({
    this.pki,
    this.embedded = false,
    this.onSaved,
    this.onDeleted,
    this.onDirtyChanged,
  });
}

class PrivateKeyEditPage extends ConsumerStatefulWidget {
  final PrivateKeyEditPageArgs? args;
  const PrivateKeyEditPage({super.key, this.args});

  @override
  ConsumerState<PrivateKeyEditPage> createState() => _PrivateKeyEditPageState();

  static const route = AppRoute<PrivateKeyInfo, PrivateKeyEditPageArgs>(
    page: PrivateKeyEditPage.new,
    path: '/private_key/edit',
  );
}

class _PrivateKeyEditPageState extends ConsumerState<PrivateKeyEditPage> {
  final _nameController = TextEditingController();
  final _keyController = TextEditingController();
  final _pwdController = TextEditingController();
  final _commentController = TextEditingController();
  final _nameNode = FocusNode();
  final _keyNode = FocusNode();
  final _pwdNode = FocusNode();

  late FocusScopeNode _focusScope;

  final _loading = ValueNotifier<Widget?>(null);

  late final _notifier = ref.read(privateKeyProvider.notifier);

  PrivateKeyInfo? get pki => widget.args?.pki;

  /// A stored key opens hidden, and shows only after [AppAuth.confirm]: a
  /// glance at the screen should not be enough to read it. One being added
  /// is what the user has just pasted or picked.
  late final _keyShown = ValueNotifier(pki == null);

  /// A passphrase read back from the vault opens hidden, and shows behind the
  /// same [AppAuth.confirm] as the key.
  final _pwdShown = ValueNotifier(true);

  /// The passphrase read back from the vault, while it is in the field.
  String? _kept;

  /// Baseline key bytes currently synced into [_keyController] so external
  /// sync updates can refresh untouched fields without overwriting user edits.
  String _baselineName = '';
  String _baselineKey = '';
  String _baselineComment = '';
  int _keyAuthGen = 0;
  int _pwdAuthGen = 0;
  bool _lastReportedDirty = false;

  bool get _hasUnsavedEdits =>
      _nameController.text != _baselineName ||
      _keyController.text != _baselineKey ||
      _commentController.text != _baselineComment;

  void _notifyDirty() {
    final dirty = _hasUnsavedEdits;
    if (dirty == _lastReportedDirty) return;
    _lastReportedDirty = dirty;
    widget.args?.onDirtyChanged?.call(dirty);
  }

  void _syncFromPki(PrivateKeyInfo pki) {
    final keyBytesChanged = _baselineKey.isNotEmpty && pki.key != _baselineKey;
    _baselineName = pki.name;
    _baselineKey = pki.key;
    _baselineComment = pki.comment ?? describeSshKey(pki.key).comment ?? '';
    _nameController.text = _baselineName;
    _keyController.text = _baselineKey;
    _commentController.text = _baselineComment;
    if (keyBytesChanged) {
      _keyAuthGen++;
      _keyShown.value = false;
    }
    final kept = KeyPassphrases.read(pki.key);
    _kept = kept;
    _pwdAuthGen++;
    if (kept != null) {
      _pwdController.text = kept;
      _pwdShown.value = false;
    } else {
      _pwdController.clear();
      _pwdShown.value = true;
    }
    _notifyDirty();
  }

  void _onKeyTextChanged() {
    final kept = _kept;
    if (kept == null || _keyController.text == _baselineKey) return;
    _kept = null;
    if (_pwdController.text == kept) _pwdController.clear();
    _pwdShown.value = true;
  }

  @override
  void dispose() {
    _nameController.removeListener(_notifyDirty);
    _keyController.removeListener(_notifyDirty);
    _commentController.removeListener(_notifyDirty);
    _keyController.removeListener(_onKeyTextChanged);
    super.dispose();
    _nameController.dispose();
    _keyController.dispose();
    _pwdController.dispose();
    _commentController.dispose();
    _nameNode.dispose();
    _keyNode.dispose();
    _pwdNode.dispose();
    _loading.dispose();
    _keyShown.dispose();
    _pwdShown.dispose();
  }

  @override
  void initState() {
    super.initState();
    final pki = this.pki;
    if (pki != null) {
      _syncFromPki(pki);
      // The kept one is for these bytes: another key needs its own. One the
      // user has typed over is theirs, and stays.
      _keyController.addListener(_onKeyTextChanged);
    } else {
      Clipboard.getData(_format).then((value) {
        if (!mounted) return;
        if (value == null) return;
        final clipdata = value.text?.trim() ?? '';
        if (clipdata.startsWith('-----BEGIN') && clipdata.endsWith('-----')) {
          if (!mounted || _keyController.text.isNotEmpty) return;
          _keyController.text = clipdata;
        }
      });
    }
    _nameController.addListener(_notifyDirty);
    _keyController.addListener(_notifyDirty);
    _commentController.addListener(_notifyDirty);
  }

  @override
  void didUpdateWidget(covariant PrivateKeyEditPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = widget.args?.pki;
    final prev = oldWidget.args?.pki;
    if (next != null && next.id != prev?.id) {
      _syncFromPki(next);
    } else if (next != null && next != prev && !_hasUnsavedEdits) {
      _syncFromPki(next);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _focusScope = FocusScope.of(context);
  }

  bool get _embedded => widget.args?.embedded ?? false;

  @override
  Widget build(BuildContext context) {
    final content = GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => FocusScope.of(context).unfocus(),
      child: _buildBody(),
    );
    if (_embedded) {
      return Scaffold(
        body: Column(
          children: [
            _buildEmbeddedHeader(context),
            Expanded(child: content),
          ],
        ),
      );
    }
    return Scaffold(appBar: _buildAppBar(), body: content);
  }

  Widget _buildHeaderTitle(BuildContext context) {
    final pki = this.pki;
    final digest = pki == null ? null : describeSshKey(pki.key);
    final scheme = Theme.of(context).colorScheme;
    final alg = digest?.shortAlgorithm ?? pki?.type;
    if (pki == null) {
      return Text('${libL10n.add} ${l10n.privateKey}');
    }
    return Row(
      children: [
        Flexible(
          child: Text(
            pki.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
        ),
        if (alg != null && alg.isNotEmpty) ...[
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 84),
            child: _KeyMetaPill(label: alg),
          ),
        ],
        if (digest?.isEncrypted ?? false) ...[
          const SizedBox(width: 6),
          Icon(Icons.lock_outline, size: 15, color: scheme.primary),
        ],
      ],
    );
  }

  List<Widget> _buildHeaderActions() {
    final pki = this.pki;
    return [
      if (pki != null)
        Btn.icon(
          text: libL10n.delete,
          onTap: () => _onTapDelete(pki),
          icon: const Icon(Icons.delete_outline, size: 18),
        ),
      ValBuilder(
        listenable: _loading,
        builder: (loading) => Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(4, 0, 10, 0),
          child: FilledButton(
            onPressed: loading != null ? null : _onTapSave,
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 15),
              visualDensity: VisualDensity.compact,
            ),
            child: loading != null
                ? const SizedBox.square(
                    dimension: 15,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(libL10n.save),
          ),
        ),
      ),
    ];
  }

  Widget _buildEmbeddedHeader(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: CustomAppBar.appBarHeight,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 2, 0),
            child: Row(
              children: [
                Expanded(child: _buildHeaderTitle(context)),
                ..._buildHeaderActions(),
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

  CustomAppBar _buildAppBar() {
    return CustomAppBar(
      title: _buildHeaderTitle(context),
      actions: _buildHeaderActions(),
    );
  }

  Future<void> _onTapDelete(PrivateKeyInfo pki) async {
    final confirmed = await confirmDeletePrivateKey(context, pki);
    if (!confirmed || !mounted) return;
    try {
      await _notifier.delete(pki);
    } catch (e, s) {
      if (mounted) context.showErrSheet(e, s);
      return;
    }
    PrivateKeyUnlock.forget(route.SshCredential.keyRefForId(pki.id));
    forgetParsedIdentities();
    if (!mounted) return;
    if (_embedded) {
      widget.args?.onDeleted?.call();
    } else {
      context.pop();
    }
  }

  /// Derives the public half and offers it for copying.
  ///
  /// Derived rather than stored: only the private key is kept, and the public
  /// key is a function of it. For an encrypted key this is the same unlock a
  /// connection does, so it asks once and both paths share the answer.
  Future<void> _showPublicKey(PrivateKeyInfo pki) async {
    String line;
    try {
      final opened = await PrivateKeyUnlock.open(
        pki.key,
        cacheKey: route.SshCredential.keyRefForId(pki.id),
        keyName: pki.name,
      );
      line = publicKeyLine(
        SSHKeyPair.fromPem(opened).first,
        // Read from `opened`, not from the stored bytes: for an encrypted key
        // the comment is inside the part that was just decrypted, and asking
        // the locked form yields nothing.
        pki.comment ?? describeSshKey(opened).comment ?? pki.name,
      );
    } catch (e) {
      Toast.error(e.toString());
      return;
    }
    if (!mounted) return;
    await context.showSheet(
      title: l10n.sshKeyPublicKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.sshKeyPublicKeyTip, style: UIs.textGrey),
          const SizedBox(height: 12),
          SelectableText(
            line,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: line));
            Toast.success(libL10n.success);
          },
          child: Text(libL10n.copy),
        ),
        TextButton(onPressed: context.popSheet, child: Text(libL10n.ok)),
      ],
    );
  }

  /// What stands in for the key until it is shown: the type and fingerprint
  /// say which key it is without saying what it is.
  Widget _buildHiddenKey() {
    final digest = describeSshKey(_keyController.text);
    final about = [?digest.keyType, ?digest.fingerprint].join('\n');
    return CardX(
      child: ListTile(
        leading: const Icon(Icons.vpn_key),
        title: Text(l10n.privateKey),
        subtitle: about.isEmpty ? null : Text(about, style: UIs.textGrey),
        trailing: IconButton(
          tooltip: libL10n.view,
          onPressed: _onTapShowKey,
          icon: const Icon(Icons.visibility),
        ),
      ),
    );
  }

  Widget _buildHiddenPwd() {
    return CardX(
      child: ListTile(
        leading: const Icon(Icons.password),
        title: Text(libL10n.pwd),
        subtitle: const Text('••••••••', style: UIs.textGrey),
        trailing: IconButton(
          tooltip: libL10n.showPwd,
          onPressed: _onTapShowPwd,
          icon: const Icon(Icons.visibility),
        ),
      ),
    );
  }

  Widget _buildBody() {
    final pki = this.pki;
    final scheme = Theme.of(context).colorScheme;
    final serversState = ref.watch(serversProvider);
    ref.watch(routeCredentialsProvider);
    ref.watch(routeNodesProvider);
    final keyDependants = pki == null ? null : Stores.key.dependantsOf(pki.id);
    final linkedServers = keyDependants == null
        ? const <String>[]
        : [
            for (final id in serversState.serverOrder)
              if (keyDependants.affectedServerIds.contains(id) &&
                  serversState.servers[id] != null)
                serversState.servers[id]!.name,
            for (final id in keyDependants.affectedServerIds)
              if (!serversState.serverOrder.contains(id) &&
                  serversState.servers[id] != null)
                serversState.servers[id]!.name,
          ];
    final digest = pki == null ? null : describeSshKey(pki.key);

    return LayoutBuilder(
      builder: (context, cons) {
        final pairFields = cons.maxWidth >= 560;
        final nameInput = Input(
          autoFocus: pki == null && !_embedded,
          controller: _nameController,
          type: TextInputType.text,
          node: _nameNode,
          onSubmitted: (_) =>
              _focusScope.requestFocus(_keyShown.value ? _keyNode : _pwdNode),
          label: libL10n.name,
          icon: Icons.info_outline,
          suggestion: true,
        );
        final commentInput = Input(
          controller: _commentController,
          type: TextInputType.text,
          label: l10n.sshKeyComment,
          icon: Icons.comment_outlined,
          suggestion: false,
          onSubmitted: (_) => _onTapSave(),
        );

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (pki != null) ...[
                    GroupTitle(l10n.sshKeyPublicKey),
                    CardX(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (digest?.fingerprint case final fp?)
                                    SelectableText(
                                      fp,
                                      style: TextStyle(
                                        fontFamily: 'monospace',
                                        fontSize: 12,
                                        color: scheme.onSurface,
                                      ),
                                    )
                                  else
                                    Text(
                                      digest?.keyType ??
                                          pki.type ??
                                          libL10n.unknown,
                                      style: UIs.text12Grey,
                                    ),
                                  if (pki.comment ?? digest?.comment case final c?
                                      when c.isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      c,
                                      style: UIs.text12Grey,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Btn.row(
                              mainAxisSize: MainAxisSize.min,
                              icon: Icon(
                                Icons.copy_outlined,
                                size: 15,
                                color: scheme.primary,
                              ),
                              text: l10n.sshKeyPublicKey,
                              textStyle: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                color: scheme.primary,
                              ),
                              onTap: () => _showPublicKey(pki),
                            ),
                          ],
                        ),
                      ),
                    ),
                    GroupTitle(
                      '${libL10n.server} (${linkedServers.length})',
                    ),
                    CardX(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        child: linkedServers.isEmpty
                            ? Text(libL10n.none, style: UIs.text12Grey)
                            : Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  for (final name in linkedServers)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 9,
                                        vertical: 4,
                                      ),
                                      decoration: ShapeDecoration(
                                        shape: const StadiumBorder(),
                                        color: scheme.primaryContainer,
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.dns_outlined,
                                            size: 13,
                                            color: scheme.onPrimaryContainer,
                                          ),
                                          const SizedBox(width: 5),
                                          Text(
                                            name,
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w500,
                                              color: scheme.onPrimaryContainer,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                      ),
                    ),
                  ],
                  GroupTitle(l10n.privateKey),
                  if (pairFields)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: nameInput),
                        const SizedBox(width: 10),
                        Expanded(child: commentInput),
                      ],
                    )
                  else ...[
                    nameInput,
                    commentInput,
                  ],
                  ValBuilder(
                    listenable: _pwdShown,
                    builder: (shown) => shown
                        ? Input(
                            controller: _pwdController,
                            type: TextInputType.text,
                            node: _pwdNode,
                            obscureText: true,
                            label: libL10n.pwd,
                            icon: Icons.password,
                            suggestion: false,
                          )
                        : _buildHiddenPwd(),
                  ),
                  ValBuilder(
                    listenable: _keyShown,
                    builder: (shown) => shown
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Input(
                                controller: _keyController,
                                minLines: 4,
                                maxLines: 10,
                                type: TextInputType.text,
                                node: _keyNode,
                                onSubmitted: (_) =>
                                    _focusScope.requestFocus(_pwdNode),
                                label: l10n.privateKey,
                                icon: Icons.vpn_key,
                                suggestion: false,
                              ),
                              Align(
                                alignment: AlignmentDirectional.centerEnd,
                                child: Btn.row(
                                  mainAxisSize: MainAxisSize.min,
                                  icon: Icon(
                                    Icons.file_open_outlined,
                                    size: 15,
                                    color: scheme.primary,
                                  ),
                                  text: libL10n.import,
                                  textStyle: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                    color: scheme.primary,
                                  ),
                                  onTap: _onTapPickFile,
                                ),
                              ),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _buildHiddenKey(),
                              Align(
                                alignment: AlignmentDirectional.centerEnd,
                                child: Btn.row(
                                  mainAxisSize: MainAxisSize.min,
                                  icon: Icon(
                                    Icons.file_open_outlined,
                                    size: 15,
                                    color: scheme.primary,
                                  ),
                                  text: libL10n.import,
                                  textStyle: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                    color: scheme.primary,
                                  ),
                                  onTap: _onTapPickFile,
                                ),
                              ),
                            ],
                          ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

final class _KeyMetaPill extends StatelessWidget {
  const _KeyMetaPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontFamily: 'monospace',
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          color: scheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

extension _Actions on _PrivateKeyEditPageState {
  Future<void> _onTapShowKey() async {
    final gen = _keyAuthGen;
    final expectedKey = _keyController.text;
    if (!await AppAuth.confirm()) return;
    if (!mounted || gen != _keyAuthGen || _keyController.text != expectedKey) {
      return;
    }
    _keyShown.value = true;
  }

  Future<void> _onTapShowPwd() async {
    final gen = _pwdAuthGen;
    final expectedPwd = _pwdController.text;
    if (!await AppAuth.confirm()) return;
    if (!mounted || gen != _pwdAuthGen || _pwdController.text != expectedPwd) {
      return;
    }
    _pwdShown.value = true;
  }

  void _onTapSave() async {
    if (_loading.value != null) return;
    final name = _nameController.text;
    final rawKey = _keyController.text.trim();
    final rawSize = privateKeyUtf8Length(rawKey);
    if (rawSize > Miscs.privateKeyMaxSize) {
      Toast.error(
        l10n.fileTooLarge(
          'key',
          rawSize.bytes2Str,
          Miscs.privateKeyMaxSize.bytes2Str,
        ),
      );
      return;
    }
    final key = normalizePrivateKeyText(
      standardizePrivateKeyLineSeparators(rawKey),
    );
    final normalizedSize = privateKeyUtf8Length(key);
    if (normalizedSize > Miscs.privateKeyMaxSize) {
      Toast.error(
        l10n.fileTooLarge(
          'key',
          normalizedSize.bytes2Str,
          Miscs.privateKeyMaxSize.bytes2Str,
        ),
      );
      return;
    }
    final pwd = _pwdController.text;
    if (name.isEmpty || key.isEmpty) {
      Toast.show(libL10n.empty);
      return;
    }
    FocusScope.of(context).unfocus();
    _loading.value = SizedLoading.medium;
    PrivateKeyInfo? saved;
    try {
      // Stored as it was given. An encrypted key stays encrypted — the
      // passphrase is what protects it, and stripping it here left every
      // imported key lying in the database in the clear.
      //
      // Parsed either way, which is what rejects a key that is not one. The
      // old code got that for free from always decrypting; guarding the call
      // on "is it encrypted" lost it, because `isLocked` answers false for
      // anything it cannot read rather than throwing.
      //
      // A passphrase typed alongside it is checked rather than applied: a typo
      // found now says so on this page, where it can be fixed, instead of at
      // the next connection as a key that will not open.
      //
      // `compute`, not `Computer.shared`, for the same reason the unlocker
      // uses it: one that has to be turned on cannot be called from a test.
      final opened = await compute(decryptPem, [key, pwd]);
      // The id of the record being edited: renaming a key must not detach the
      // servers pointing at it, which is what happened when the two were one
      // value.
      final comment = _commentController.text.trim();
      final pki = PrivateKeyInfo(
        id: this.pki?.id ?? ShortId.generate(),
        name: name,
        key: key,
        // Null rather than empty, so an untouched field goes on meaning
        // "whatever the key itself says" instead of "no comment".
        comment: comment.isEmpty ? null : comment,
      );
      // The bytes may have changed under an id that has not, so whatever was
      // opened for it no longer describes what is stored — and then the
      // passphrase just verified is put back, rather than asking for it again
      // seconds later on the first connection.
      final cacheKey = route.SshCredential.keyRefForId(pki.id);
      PrivateKeyUnlock.forget(cacheKey);
      forgetParsedIdentities();
      if (pwd.isNotEmpty && opened != key) {
        PrivateKeyUnlock.remember(cacheKey, opened, sourcePem: key);
      }
      final originPki = this.pki;
      if (originPki != null) {
        _notifier.update(originPki, pki);
      } else {
        _notifier.add(pki);
      }
      saved = pki;
      // Only for a key that was stored.
      if (pwd.isNotEmpty && opened != key) {
        KeyPassphrases.write(key, pwd);
        _kept = pwd;
      } else {
        _kept = null;
      }
      _baselineName = saved.name;
      _baselineKey = saved.key;
      _baselineComment = saved.comment ?? describeSshKey(saved.key).comment ?? '';
    } on DuplicateNameException catch (e) {
      // The name is unique in the schema, so this is where a collision is
      // found. The page stays open on the name the user has to change.
      Toast.error(l10n.nameAlreadyExistsFmt(e.name));
      return;
    } catch (e) {
      Toast.error(e.toString());
      return;
    } finally {
      // `decryptPem` runs on another isolate, so the page can be gone by the
      // time this runs — and `_loading` is disposed with it.
      if (mounted) _loading.value = null;
    }
    if (!mounted) return;
    if (_embedded) {
      Toast.success(libL10n.saved);
      widget.args?.onSaved?.call(saved);
    } else {
      context.pop(saved);
    }
  }

  Future<void> _onTapPickFile() async {
    final path = await Pfs.pickFilePath();
    if (path == null || !mounted) return;

    final file = File(path);
    final String content;
    try {
      if (!await file.exists()) {
        if (!mounted) return;
        Toast.show(libL10n.notExistFmt(path));
        return;
      }
      final size = (await file.stat()).size;
      if (!mounted) return;
      if (size > Miscs.privateKeyMaxSize) {
        Toast.show(
          l10n.fileTooLarge(
            path,
            size.bytes2Str,
            Miscs.privateKeyMaxSize.bytes2Str,
          ),
        );
        return;
      }
      content = await file.readAsString();
    } catch (e) {
      if (!mounted) return;
      Toast.error('${libL10n.fail}: $e');
      return;
    }
    if (!mounted) return;
    // dartssh2 accepts only LF (but not CRLF or CR)
    _keyController.text = standardizePrivateKeyLineSeparators(content.trim());
    // A key the user picked is theirs to see.
    _keyShown.value = true;
  }
}
