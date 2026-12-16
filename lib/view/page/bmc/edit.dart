import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/app/feature.dart';
import 'package:server_box/data/model/bmc/bmc_cfg.dart';
import 'package:server_box/data/model/bmc/bmc_credential.dart';
import 'package:server_box/data/model/bmc/bmc_target.dart';
import 'package:server_box/data/provider/bmc/bmc_credential.dart';
import 'package:server_box/data/provider/bmc/targets.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/tag_registry.dart';
import 'package:server_box/data/res/chart_palette.dart';
import 'package:server_box/src/rust/api/bmc.dart';
import 'package:server_box/view/page/bmc/common.dart';
import 'package:server_box/view/page/bmc/credential/edit.dart';
import 'package:server_box/view/widget/group_title.dart';
import 'package:server_box/view/widget/marked_title.dart';
import 'package:server_box/view/widget/server_picker.dart';
import 'package:server_box/view/widget/tag_manager_sheet.dart';

/// Editor for a standalone or server-linked [BmcTarget].
final class BmcTargetEditPage extends ConsumerStatefulWidget {
  final BmcTargetEditArgs? args;

  const BmcTargetEditPage({super.key, this.args});

  static const route = AppRoute<BmcTarget?, BmcTargetEditArgs>(
    page: BmcTargetEditPage.new,
    path: '/bmc/edit',
  );

  @override
  ConsumerState<BmcTargetEditPage> createState() => _BmcTargetEditPageState();
}

const _unset = Object();

final class _BmcTargetEditKey {
  final _BmcTargetEditState initial;
  _BmcTargetEditKey(this.initial);
}

final class _BmcTargetEditState {
  final String addr;
  final String? credId;
  final String? certSha256;

  /// The trimmed URL [certSha256] was pinned against. Changing the address
  /// clears the pin so the new host's certificate is reviewed rather than
  /// rejected as a changed certificate.
  final String? certAddr;
  final String? serverId;
  final bool testing;
  final ({bool ok, String label})? testResult;

  const _BmcTargetEditState({
    this.addr = '',
    this.credId,
    this.certSha256,
    this.certAddr,
    this.serverId,
    this.testing = false,
    this.testResult,
  });

  String? get effectiveCertSha256 =>
      certAddr == addr.trim() ? certSha256 : null;

  _BmcTargetEditState copyWith({
    String? addr,
    Object? credId = _unset,
    Object? certSha256 = _unset,
    Object? certAddr = _unset,
    Object? serverId = _unset,
    bool? testing,
    Object? testResult = _unset,
  }) => _BmcTargetEditState(
    addr: addr ?? this.addr,
    credId: identical(credId, _unset) ? this.credId : credId as String?,
    certSha256: identical(certSha256, _unset)
        ? this.certSha256
        : certSha256 as String?,
    certAddr: identical(certAddr, _unset) ? this.certAddr : certAddr as String?,
    serverId: identical(serverId, _unset) ? this.serverId : serverId as String?,
    testing: testing ?? this.testing,
    testResult: identical(testResult, _unset)
        ? this.testResult
        : testResult as ({bool ok, String label})?,
  );
}

final _bmcTargetEditProvider = NotifierProvider.autoDispose
    .family<_BmcTargetEditNotifier, _BmcTargetEditState, _BmcTargetEditKey>(
      _BmcTargetEditNotifier.new,
    );

final class _BmcTargetEditNotifier extends Notifier<_BmcTargetEditState> {
  _BmcTargetEditNotifier(this._key);
  final _BmcTargetEditKey _key;

  @override
  _BmcTargetEditState build() => _key.initial;

  void setAddr(String addr) =>
      state = state.copyWith(addr: addr, testing: false, testResult: null);

  void setCredId(String? credId) =>
      state = state.copyWith(credId: credId, testing: false, testResult: null);

  void setCert(String? sha256, String? addr) => state = state.copyWith(
    certSha256: sha256,
    certAddr: addr,
    testing: false,
    testResult: null,
  );

  void setServerId(String? serverId) =>
      state = state.copyWith(serverId: serverId);

  void clearTest() {
    if (state.testing || state.testResult != null) {
      state = state.copyWith(testing: false, testResult: null);
    }
  }

  void startTest() => state = state.copyWith(testing: true, testResult: null);

  void setTestResult(({bool ok, String label}) result) =>
      state = state.copyWith(testResult: result);

  void finishTest() => state = state.copyWith(testing: false);
}

final class _BmcTargetEditPageState extends ConsumerState<BmcTargetEditPage> {
  final _nameCtrl = TextEditingController();
  final _addrCtrl = TextEditingController();
  final _tags = ValueNotifier<Set<String>>({});
  Set<String> _baselineTags = const {};
  late final _BmcTargetEditKey _stateKey;

  BmcClient? _testClient;
  int _testGen = 0;

  BmcTarget? get _existing => widget.args?.target;
  _BmcTargetEditState get _editState => ref.read(_bmcTargetEditProvider(_stateKey));
  _BmcTargetEditNotifier get _notifier =>
      ref.read(_bmcTargetEditProvider(_stateKey).notifier);

  @override
  void initState() {
    super.initState();
    final existing = _existing;
    if (existing != null) {
      _nameCtrl.text = existing.name;
      _addrCtrl.text = existing.addr;
      _tags.value = Set<String>.from(existing.tags ?? const []);
      _baselineTags = Set<String>.from(_tags.value);
      _stateKey = _BmcTargetEditKey(
        _BmcTargetEditState(
          addr: existing.addr,
          credId: existing.credId,
          certSha256: existing.certSha256,
          certAddr: existing.certSha256 != null ? existing.addr.trim() : null,
          serverId: existing.serverId,
        ),
      );
    } else {
      _stateKey = _BmcTargetEditKey(
        _BmcTargetEditState(serverId: widget.args?.serverId),
      );
    }
  }

  void _cancelTest({bool updateState = true}) {
    _testGen++;
    final client = _testClient;
    _testClient = null;
    if (client != null) {
      unawaited(client.close().whenComplete(client.dispose));
    }
    if (updateState && mounted) {
      _notifier.clearTest();
    }
  }

  @override
  void dispose() {
    _cancelTest(updateState: false);
    _nameCtrl.dispose();
    _addrCtrl.dispose();
    _tags.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(_bmcTargetEditProvider(_stateKey));
    final creds = ref.watch(bmcCredentialProvider).creds;
    final servers = ref.watch(serversProvider).servers;
    ref.listen(tagRegistryProvider(TagScope.server), (prev, next) {
      syncTagSelectionOnRegistryChange(_tags, prev, next);
      _baselineTags = applyTagRegistryChangeToSet(_baselineTags, prev, next);
    });
    final tagRegistry = ref.watch(tagRegistryProvider(TagScope.server));
    final currentCred = s.credId == null
        ? null
        : creds.firstWhereOrNull((c) => c.id == s.credId);
    final linkedServer = s.serverId == null ? null : servers[s.serverId];
    final parsedUri = BmcCfg.parseUri(s.addr);
    final effectiveCertSha256 = s.effectiveCertSha256;

    final connColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GroupTitle(l10n.connection),
        Input(
          controller: _nameCtrl,
          label: libL10n.name,
          hint: 'BMC / iDRAC / iLO',
          icon: Icons.label_outline,
          autoCorrect: false,
        ),
        Input(
          controller: _addrCtrl,
          label: libL10n.addr,
          hint: 'https://10.0.0.9',
          icon: Icons.link,
          autoCorrect: false,
          type: TextInputType.url,
          onChanged: (v) {
            _cancelTest(updateState: false);
            _notifier.setAddr(v);
          },
        ),
        CardX(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.key_outlined),
                title: Text(l10n.bmcAccount),
                subtitle: Text(
                  currentCred?.name ?? libL10n.empty,
                  style: UIs.text12Grey,
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: _pickCredential,
              ),
              ListTile(
                leading: Icon(
                  effectiveCertSha256 != null
                      ? Icons.verified_user
                      : Icons.verified_user_outlined,
                ),
                title: Text(l10n.bmcCert),
                subtitle: Text(
                  effectiveCertSha256 == null
                      ? l10n.bmcCertUnreviewed
                      : '${effectiveCertSha256.substring(0, effectiveCertSha256.length.clamp(0, 16))}…',
                  style: UIs.text12Grey.copyWith(
                    fontFamily: effectiveCertSha256 != null ? 'monospace' : null,
                  ),
                ),
                trailing: effectiveCertSha256 != null
                    ? Btn.icon(
                        text: libL10n.clear,
                        icon: const Icon(Icons.close, size: 18),
                        onTap: () {
                          _cancelTest(updateState: false);
                          _notifier.setCert(null, null);
                        },
                      )
                    : const Icon(Icons.chevron_right),
                onTap: parsedUri == null ? null : _reviewCert,
              ),
            ],
          ),
        ),
      ],
    );

    final canTest =
        !s.testing &&
        parsedUri != null &&
        currentCred != null &&
        effectiveCertSha256 != null;

    final linkColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GroupTitle(libL10n.server),
        CardX(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.dns_outlined),
                title: Text(libL10n.server),
                subtitle: Text(
                  linkedServer?.name ?? libL10n.none,
                  style: UIs.text12Grey,
                ),
                trailing: linkedServer != null
                    ? Btn.icon(
                        text: libL10n.clear,
                        icon: const Icon(Icons.close, size: 18),
                        onTap: () => _notifier.setServerId(null),
                      )
                    : const Icon(Icons.chevron_right),
                onTap: servers.isEmpty ? null : _pickServer,
              ),
              TagTile(
                tags: _tags,
                allTags: tagRegistry.allNameSet,
                onEdit: (_) => _editTags(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        CardX(
          child: Padding(
            padding: const EdgeInsets.all(13),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    FilledButton.tonalIcon(
                      onPressed: canTest
                          ? () => _testConnection(currentCred)
                          : null,
                      icon: s.testing
                          ? const SizedLoading(
                              14,
                              padding: 0,
                              builder: SizedLoading.circularBuilder,
                            )
                          : const Icon(Icons.bolt, size: 17),
                      label: Text(l10n.uptimerTest),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        parsedUri?.host ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: UIs.text12Grey.copyWith(fontFamily: 'monospace'),
                      ),
                    ),
                  ],
                ),
                if (s.testResult case final res?) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: (res.ok
                              ? StatePalette.running
                              : StatePalette.failed)
                          .withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      res.label,
                      style: TextStyle(
                        fontFamily: res.ok ? 'monospace' : null,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: res.ok
                            ? StatePalette.running
                            : StatePalette.failed,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );

    return Scaffold(
      appBar: CustomAppBar(
        title: MarkedTitle(
          _existing == null ? '${libL10n.add} BMC' : '${libL10n.edit} BMC',
          mark: Feature.bmc.mark(),
        ),
        actions: [
          if (_existing != null)
            Btn.icon(
              text: libL10n.delete,
              icon: const Icon(Icons.delete_outline),
              onTap: _onDelete,
            ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(4, 0, 10, 0),
            child: FilledButton(
              onPressed: _onSave,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 17),
                visualDensity: VisualDensity.compact,
              ),
              child: Text(libL10n.save),
            ),
          ),
        ],
      ),
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => FocusScope.of(context).unfocus(),
        child: LayoutBuilder(
          builder: (context, cons) {
            final wide = cons.maxWidth >= 860;
            return SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                wide ? 20 : 15,
                10,
                wide ? 20 : 15,
                34,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: wide ? 1080 : 640),
                  child: wide
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: connColumn),
                            const SizedBox(width: 20),
                            Expanded(child: linkColumn),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [connColumn, linkColumn],
                        ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _testConnection(BmcCredential cred) async {
    final s = _editState;
    final addr = _addrCtrl.text.trim();
    final cert = s.effectiveCertSha256;
    if (s.testing || BmcCfg.parseUri(addr) == null || cert == null) return;
    _cancelTest(updateState: false);
    final gen = _testGen;
    _notifier.startTest();
    BmcClient? client;
    try {
      client = BmcClient(
        baseUrl: addr,
        user: cred.user,
        password: cred.pwd,
        pinnedSha256: cert,
      );
      _testClient = client;
      final topo = await client.discover();
      final parts = <String>[
        if (topo.root.version case final v? when v.isNotEmpty) 'Redfish $v',
        if (topo.system?.manufacturer case final m? when m.isNotEmpty) m,
        if (topo.system?.model case final model? when model.isNotEmpty)
          model
        else if (topo.root.product case final p? when p.isNotEmpty)
          p,
      ];
      if (mounted && gen == _testGen) {
        _notifier.setTestResult((
          ok: true,
          label: parts.isEmpty ? libL10n.success : parts.join(' · '),
        ));
      }
    } catch (e) {
      if (mounted && gen == _testGen) {
        _notifier.setTestResult((ok: false, label: bmcErrorText(e)));
      }
    } finally {
      if (client != null && identical(_testClient, client)) {
        _testClient = null;
        await client.close().whenComplete(client.dispose);
      }
      if (mounted && gen == _testGen) _notifier.finishTest();
    }
  }

  Future<void> _pickCredential() async {
    final creds = ref.read(bmcCredentialProvider).creds;
    final selectedCredId = _editState.credId;
    await context.showSheet<void>(
      title: l10n.bmcAccount,
      childBuilder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final cred in creds)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                cred.id == selectedCredId
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
              ),
              title: Text(cred.name),
              subtitle: Text(cred.user, style: UIs.text12Grey),
              trailing: Btn.icon(
                text: libL10n.edit,
                icon: const Icon(Icons.edit_outlined, size: 18),
                onTap: () async {
                  ctx.popSheet();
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
                  if (mounted && cred.id == _editState.credId) {
                    _cancelTest();
                  }
                },
              ),
              onTap: () {
                if (_editState.credId != cred.id) {
                  _cancelTest(updateState: false);
                  _notifier.setCredId(cred.id);
                }
                ctx.popSheet();
              },
            ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.add),
            title: Text(libL10n.add),
            onTap: () async {
              ctx.popSheet();
              final created = await BmcCredentialEditPage.route.go(context);
              if (!mounted || created is! BmcCredential) return;
              _cancelTest(updateState: false);
              _notifier.setCredId(created.id);
            },
          ),
        ],
      ),
    );
  }

  Future<void> _reviewCert() async {
    final addr = _addrCtrl.text.trim();
    final fp = await reviewBmcCert(
      context,
      addr: addr,
      pinned: _editState.effectiveCertSha256,
    );
    if (fp == null || !mounted) return;
    _cancelTest(updateState: false);
    _notifier.setCert(fp, addr);
  }

  Future<void> _pickServer() async {
    final currentServerId = _editState.serverId;
    final pick = await pickServerOr<bool>(
      context,
      title: libL10n.server,
      selectedId: currentServerId,
      extras: [
        ServerPickerExtra(
          icon: Icons.developer_board,
          title: libL10n.none,
          value: true,
          selected: currentServerId == null,
        ),
      ],
    );
    if (!mounted || pick == null) return;
    switch (pick) {
      case PickedExtra():
        _notifier.setServerId(null);
      case PickedServer(:final spi):
        _notifier.setServerId(spi.id);
        if (_nameCtrl.text.trim().isEmpty) {
          _nameCtrl.text = spi.name;
        }
    }
  }

  Future<void> _editTags() {
    return showManagedTagPicker(
      context,
      scope: TagScope.server,
      tags: _tags,
    );
  }

  void _onSave() {
    final s = _editState;
    final addr = _addrCtrl.text.trim();
    final effectiveCertSha256 = s.certAddr == addr ? s.certSha256 : null;
    final existing = _existing;
    final notifier = ref.read(bmcTargetsProvider.notifier);

    if (existing != null) {
      final latest = ref.read(bmcTargetsProvider).targets[existing.id];
      final nameText = _nameCtrl.text.trim();
      final nameChanged = nameText != existing.name.trim();
      final addrChanged = addr != existing.addr.trim();
      final credChanged = s.credId != existing.credId;
      final certChanged = effectiveCertSha256 != existing.certSha256;
      final serverChanged = s.serverId != existing.serverId;
      final tagsChanged =
          _tags.value.length != _baselineTags.length ||
          !_tags.value.containsAll(_baselineTags);

      if (latest != null &&
          !addrChanged &&
          certChanged &&
          latest.addr.trim() != existing.addr.trim()) {
        Toast.error(libL10n.fail, body: l10n.bmcStaleWrite);
        return;
      }

      final base = latest ?? existing;
      final finalAddr = addrChanged ? addr : base.addr;
      final uri = BmcCfg.parseUri(finalAddr);
      if (uri == null) {
        Toast.error(l10n.bmcAddrInvalid);
        return;
      }
      final finalCredId = credChanged ? s.credId : base.credId;
      final creds = ref.read(bmcCredentialProvider).creds;
      final hasCred =
          finalCredId != null &&
          finalCredId.isNotEmpty &&
          creds.any((c) => c.id == finalCredId);
      if (!hasCred) {
        Toast.error(l10n.bmcAccountMissing);
        return;
      }

      final finalName = nameChanged
          ? (nameText.isEmpty ? uri.host : nameText)
          : base.name;
      final finalTags = tagsChanged
          ? (_tags.value.isEmpty ? null : List<String>.from(_tags.value))
          : base.tags;
      final finalCert = addrChanged
          ? effectiveCertSha256
          : (certChanged ? effectiveCertSha256 : base.certSha256);

      final merged = BmcTarget(
        id: base.id,
        name: finalName,
        addr: finalAddr,
        credId: finalCredId,
        certSha256: finalCert,
        serverId: serverChanged ? s.serverId : base.serverId,
        tags: finalTags,
      );
      if (latest != null) {
        notifier.update(latest, merged);
      } else {
        notifier.add(merged);
      }
      if (finalTags != null && finalTags.isNotEmpty) {
        ref
            .read(tagRegistryProvider(TagScope.server).notifier)
            .ensureRegistered(finalTags);
      }
      context.pop(merged);
      return;
    }

    final uri = BmcCfg.parseUri(addr);
    if (uri == null) {
      Toast.error(l10n.bmcAddrInvalid);
      return;
    }
    final creds = ref.read(bmcCredentialProvider).creds;
    final hasCred =
        s.credId != null &&
        s.credId!.isNotEmpty &&
        creds.any((c) => c.id == s.credId);
    if (!hasCred) {
      Toast.error(l10n.bmcAccountMissing);
      return;
    }
    final name = _nameCtrl.text.trim().isEmpty
        ? uri.host
        : _nameCtrl.text.trim();
    final tags = _tags.value.isEmpty ? null : List<String>.from(_tags.value);

    final target = BmcTarget(
      id: ShortId.generate(),
      name: name,
      addr: addr,
      credId: s.credId,
      certSha256: effectiveCertSha256,
      serverId: s.serverId,
      tags: tags,
    );
    notifier.add(target);
    if (tags != null && tags.isNotEmpty) {
      ref
          .read(tagRegistryProvider(TagScope.server).notifier)
          .ensureRegistered(tags);
    }
    context.pop(target);
  }

  Future<void> _onDelete() async {
    final existing = _existing;
    if (existing == null) return;
    final ok = await context.showSheet<bool>(
      title: libL10n.attention,
      child: Text(libL10n.askContinue('${libL10n.delete} ${existing.name}')),
      actions: Btnx.cancelRedOk,
    );
    if (ok != true || !mounted) return;
    ref.read(bmcTargetsProvider.notifier).delete(existing.id);
    context.pop();
  }
}
