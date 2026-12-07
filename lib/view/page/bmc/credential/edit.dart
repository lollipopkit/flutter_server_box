import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/utils/app_auth.dart';
import 'package:server_box/data/model/bmc/bmc_credential.dart';
import 'package:server_box/data/model/bmc/bmc_target.dart';
import 'package:server_box/data/provider/bmc/bmc_credential.dart';
import 'package:server_box/data/provider/bmc/targets.dart';
import 'package:server_box/data/store/entity_store.dart';
import 'package:server_box/view/widget/group_title.dart';

final class BmcCredentialEditPageArgs {
  /// The account being edited, or null to create one.
  final BmcCredential? cred;
  final bool embedded;
  final ValueChanged<BmcCredential>? onSaved;
  final VoidCallback? onDeleted;
  final ValueChanged<bool>? onDirtyChanged;
  final void Function(BuildContext context, BmcTarget target)? onOpenTarget;

  const BmcCredentialEditPageArgs({
    this.cred,
    this.embedded = false,
    this.onSaved,
    this.onDeleted,
    this.onDirtyChanged,
    this.onOpenTarget,
  });
}

/// One BMC account.
///
/// A page rather than a dialog because it is reached from two places — the
/// account list, and the picker on the server editor — and a dialog owned by
/// one of them would have to be duplicated by the other. The private key pages
/// are the same arrangement for the same reason.
class BmcCredentialEditPage extends ConsumerStatefulWidget {
  final BmcCredentialEditPageArgs? args;

  const BmcCredentialEditPage({super.key, this.args});

  @override
  ConsumerState<BmcCredentialEditPage> createState() =>
      _BmcCredentialEditPageState();

  static const route = AppRoute<BmcCredential?, BmcCredentialEditPageArgs>(
    page: BmcCredentialEditPage.new,
    path: '/bmc_credential/edit',
  );
}

final _pwdRevisionProvider = NotifierProvider.autoDispose
    .family<_PwdRevisionNotifier, int, Object>(_PwdRevisionNotifier.new);

final class _PwdRevisionNotifier extends Notifier<int> {
  _PwdRevisionNotifier(Object _);

  @override
  int build() => 0;

  void bump() => state = state + 1;
}

class _BmcCredentialEditPageState extends ConsumerState<BmcCredentialEditPage> {
  final _stateKey = Object();
  final _nameCtrl = TextEditingController();
  final _userCtrl = TextEditingController();
  final _pwdCtrl = TextEditingController();

  late final _notifier = ref.read(bmcCredentialProvider.notifier);

  String _baselineName = '';
  String _baselineUser = '';
  String _baselinePwd = '';
  bool _lastReportedDirty = false;

  BmcCredential? get cred => widget.args?.cred;
  bool get _embedded => widget.args?.embedded ?? false;

  bool get _hasUnsavedEdits =>
      _nameCtrl.text != _baselineName ||
      _userCtrl.text != _baselineUser ||
      _pwdCtrl.text != _baselinePwd;

  void _notifyDirty() {
    final dirty = _hasUnsavedEdits;
    if (dirty == _lastReportedDirty) return;
    _lastReportedDirty = dirty;
    widget.args?.onDirtyChanged?.call(dirty);
  }

  void _syncFromCred(BmcCredential? existing) {
    _baselineName = existing?.name ?? '';
    _baselineUser = existing?.user ?? '';
    _baselinePwd = existing?.pwd ?? '';
    _nameCtrl.text = _baselineName;
    _userCtrl.text = _baselineUser;
    _pwdCtrl.text = _baselinePwd;
    _notifyDirty();
  }

  void _applySaved(BmcCredential saved) {
    _syncFromCred(saved);
    ref.read(_pwdRevisionProvider(_stateKey).notifier).bump();
  }

  @override
  void initState() {
    super.initState();
    final existing = cred;
    if (existing != null) _syncFromCred(existing);
    _nameCtrl.addListener(_notifyDirty);
    _userCtrl.addListener(_notifyDirty);
    _pwdCtrl.addListener(_notifyDirty);
  }

  @override
  void didUpdateWidget(covariant BmcCredentialEditPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = widget.args?.cred;
    final prev = oldWidget.args?.cred;
    if (next?.id != prev?.id) {
      _syncFromCred(next);
      Future.microtask(() {
        if (mounted) ref.read(_pwdRevisionProvider(_stateKey).notifier).bump();
      });
    } else if (next != null && next != prev && !_hasUnsavedEdits) {
      _syncFromCred(next);
      Future.microtask(() {
        if (mounted) ref.read(_pwdRevisionProvider(_stateKey).notifier).bump();
      });
    }
  }

  @override
  void dispose() {
    _nameCtrl.removeListener(_notifyDirty);
    _userCtrl.removeListener(_notifyDirty);
    _pwdCtrl.removeListener(_notifyDirty);
    _nameCtrl.dispose();
    _userCtrl.dispose();
    _pwdCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final existing = cred;
    final pwdRevision = ref.watch(_pwdRevisionProvider(_stateKey));
    final targetsState = ref.watch(bmcTargetsProvider);
    final orderedTargets = targetsState.order.isEmpty
        ? targetsState.targets.values
        : [
            for (final id in targetsState.order) ?targetsState.targets[id],
            for (final entry in targetsState.targets.entries)
              if (!targetsState.order.contains(entry.key)) entry.value,
          ];
    final linkedTargets = existing == null
        ? const <BmcTarget>[]
        : [
            for (final target in orderedTargets)
              if (target.credId == existing.id) target,
          ];
    final shared = linkedTargets.length;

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
                  // Said before the fields rather than after them: it is a
                  // reason someone might not want to edit this record at all,
                  // and the targets it would change are shown below.
                  if (shared > 1) ...[
                    ListTile(
                      leading: const Icon(Icons.groups_outlined),
                      title: Text(l10n.bmcAccountShared(shared)),
                      subtitle: Text(
                        l10n.bmcAccountSharedTip,
                        style: UIs.textGrey,
                      ),
                    ).cardx,
                    const SizedBox(height: 6),
                  ],
                  Input(
                    controller: _nameCtrl,
                    label: libL10n.name,
                    icon: Icons.label_outline,
                    hint: 'rack-a',
                    suggestion: false,
                    autoFocus: existing == null && !_embedded,
                  ),
                  Input(
                    controller: _userCtrl,
                    label: libL10n.user,
                    icon: Icons.person,
                    hint: 'ADMIN',
                    suggestion: false,
                  ),
                  Input(
                    key: ValueKey('bmc-pwd-${existing?.id ?? ''}-$pwdRevision'),
                    controller: _pwdCtrl,
                    label: libL10n.pwd,
                    icon: Icons.password,
                    obscureText: true,
                    onReveal: (existing?.pwd?.isNotEmpty ?? false)
                        ? AppAuth.confirm
                        : null,
                    suggestion: false,
                    onSubmitted: (_) => _onSave(),
                  ),
                  if (existing != null) ...[
                    const SizedBox(height: 8),
                    GroupTitle('BMC (${linkedTargets.length})'),
                    _buildLinkedTargets(context, linkedTargets),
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
    BmcCredential? existing,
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
                  child: Text(
                    existing == null
                        ? '${libL10n.add} ${l10n.bmcAccount}'
                        : existing.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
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

  List<Widget> _buildHeaderActions(BmcCredential? existing, int shared) {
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

  Widget _buildLinkedTargets(BuildContext context, List<BmcTarget> targets) {
    if (targets.isEmpty) {
      return CardX(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Text(libL10n.none, style: UIs.text12Grey),
        ),
      );
    }
    final onOpenTarget = widget.args?.onOpenTarget;
    return CardX(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final target in targets)
              if (onOpenTarget != null)
                ActionChip(
                  avatar: const Icon(Icons.developer_board, size: 15),
                  label: Text(
                    target.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => onOpenTarget(context, target),
                )
              else
                Chip(
                  avatar: const Icon(Icons.developer_board, size: 15),
                  label: Text(
                    target.name,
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

extension on _BmcCredentialEditPageState {
  void _onSave() {
    final name = _nameCtrl.text.trim();
    final user = _userCtrl.text.trim();
    if (name.isEmpty || user.isEmpty) {
      Toast.error(libL10n.fail, body: libL10n.empty);
      return;
    }
    final pwd = _pwdCtrl.text.selfNotEmptyOrNull;

    final existing = cred;
    final saved =
        existing?.copyWith(name: name, user: user, pwd: () => pwd) ??
        BmcCredential(
          id: ShortId.generate(),
          name: name,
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
      // The name is `UNIQUE` in the schema, so the collision is found here
      // rather than in whichever dialog last remembered to check for it. The
      // page stays open on the name the user has to change.
      Toast.error(l10n.nameAlreadyExistsFmt(e.name));
      return;
    } catch (e, s) {
      Loggers.app.warning('BmcCredential save failed', e, s);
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

  Future<void> _onDelete(BmcCredential existing, int shared) async {
    final sure = await context.showSheet<bool>(
      title: libL10n.attention,
      child: Text(
        shared > 0
            ? '${libL10n.askContinue(libL10n.delete)}\n\n'
                  '${l10n.bmcAccountInUse(shared)}'
            : libL10n.askContinue('${libL10n.delete}(${existing.name})'),
      ),
      actions: Btnx.cancelRedOk,
    );
    if (sure != true || !mounted) return;

    try {
      _notifier.delete(existing);
    } catch (e, s) {
      Loggers.app.warning('BmcCredential delete failed', e, s);
      if (mounted) Toast.error(libL10n.fail);
      return;
    }
    if (!mounted) return;
    if (_embedded) {
      widget.args?.onDeleted?.call();
    } else {
      // The page is closed by the code that awaited the dialog, on the page's
      // own navigator — see the dialog rules in CLAUDE.md.
      context.pop();
    }
  }
}
