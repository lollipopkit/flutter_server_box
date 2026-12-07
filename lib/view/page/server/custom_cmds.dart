import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/route.dart';
import 'package:server_box/data/admin/custom_cmd_manager.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/src/rust/api/script.dart' as ffi;

/// One custom command as the editor holds it, before it becomes a file.
typedef _Cmd = ({String name, String cmd});

const _unset = Object();

final class _CustomCmdsState {
  const _CustomCmdsState({
    this.cmds,
    this.err,
    this.dirty = false,
    this.saving = false,
  });

  /// Null until the server has answered.
  final List<_Cmd>? cmds;
  final String? err;
  final bool dirty;
  final bool saving;

  _CustomCmdsState copyWith({
    Object? cmds = _unset,
    Object? err = _unset,
    bool? dirty,
    bool? saving,
  }) => _CustomCmdsState(
    cmds: identical(cmds, _unset) ? this.cmds : cmds as List<_Cmd>?,
    err: identical(err, _unset) ? this.err : err as String?,
    dirty: dirty ?? this.dirty,
    saving: saving ?? this.saving,
  );
}

final _customCmdsProvider = NotifierProvider.autoDispose
    .family<_CustomCmdsNotifier, _CustomCmdsState, String>(
      _CustomCmdsNotifier.new,
    );

final class _CustomCmdsNotifier extends Notifier<_CustomCmdsState> {
  _CustomCmdsNotifier(this.serverId);

  final String serverId;

  @override
  _CustomCmdsState build() {
    Future.microtask(load);
    return const _CustomCmdsState();
  }

  Future<void> load() async {
    if (!ref.mounted) return;
    state = state.copyWith(err: null, cmds: null);
    try {
      final system = ref.read(serverProvider(serverId)).status.system;
      final exec = await ref.read(serverProvider(serverId).notifier).ensureExec();
      if (!ref.mounted) return;
      final parsed = await CustomCmdManager.list(exec, system);
      if (!ref.mounted) return;
      state = state.copyWith(
        cmds: [for (final c in parsed) (name: c.name, cmd: c.cmd)],
        dirty: false,
      );
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(err: '$e');
    }
  }

  Future<String?> save() async {
    final submitted = state.cmds;
    if (submitted == null) return null;
    state = state.copyWith(saving: true);
    try {
      final system = ref.read(serverProvider(serverId)).status.system;
      final exec = await ref.read(serverProvider(serverId).notifier).ensureExec();
      if (!ref.mounted) return null;
      await CustomCmdManager.save(exec, system, [
        for (final c in submitted) ffi.CustomCmd(name: c.name, cmd: c.cmd),
      ]);
      if (!ref.mounted) return null;
      if (identical(state.cmds, submitted)) {
        state = state.copyWith(dirty: false);
      }
      return null;
    } catch (e) {
      return '$e';
    } finally {
      if (ref.mounted) state = state.copyWith(saving: false);
    }
  }

  void reorder(int o, int n) {
    final cmds = state.cmds;
    if (cmds == null || o == n) return;
    final next = [...cmds];
    next.insert(n, next.removeAt(o));
    state = state.copyWith(cmds: next, dirty: true);
  }

  void add(_Cmd cmd) {
    final cmds = state.cmds;
    if (cmds == null) return;
    state = state.copyWith(cmds: [...cmds, cmd], dirty: true);
  }

  void edit(int idx, _Cmd cmd) {
    final cmds = state.cmds;
    if (cmds == null) return;
    final next = [...cmds];
    next[idx] = cmd;
    state = state.copyWith(cmds: next, dirty: true);
  }

  void removeAt(int idx) {
    final cmds = state.cmds;
    if (cmds == null) return;
    final next = [...cmds]..removeAt(idx);
    state = state.copyWith(cmds: next, dirty: true);
  }

  void clearDirty() => state = state.copyWith(dirty: false);
}

/// Editor for a server's custom status commands.
///
/// The commands are files in a directory on the server, and that directory is
/// the only copy: this page reads it on open and writes it back on save. So
/// the page needs the server to be reachable, and says so when it is not,
/// rather than collecting edits that would have nowhere to go.
///
/// Order is part of what is stored — it is the order the status page lists
/// them in — which is why this is a reorderable list and not the key/value
/// editor it replaced.
final class CustomCmdsPage extends ConsumerWidget {
  final SpiRequiredArgs args;

  const CustomCmdsPage({super.key, required this.args});

  static const route = AppRouteArg<void, SpiRequiredArgs>(
    page: CustomCmdsPage.new,
    path: '/server/custom_cmds',
  );

  Spi get _spi => args.spi;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(_customCmdsProvider(_spi.id));
    return PopScope(
      canPop: !s.dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmDiscard(context, ref);
      },
      child: Scaffold(
        appBar: CustomAppBar(
          title: TwoLineText(up: l10n.customCmd, down: _spi.name),
          actions: [
            if (s.cmds != null)
              if (s.saving)
                const Padding(
                  padding: EdgeInsets.all(13),
                  child: SizedBox.square(
                    dimension: 17,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              else
                Btn.icon(
                  text: libL10n.save,
                  icon: const Icon(Icons.save),
                  onTap: () => _save(context, ref),
                ),
          ],
        ),
        floatingActionButton: s.cmds == null
            ? null
            : FloatingActionButton(
                onPressed: () => _onAdd(context, ref),
                child: const Icon(Icons.add),
              ),
        body: _buildBody(context, ref, s),
      ),
    );
  }
}

// --- Widget build ---

extension on CustomCmdsPage {
  Widget _buildBody(
    BuildContext context,
    WidgetRef ref,
    _CustomCmdsState s,
  ) {
    final err = s.err;
    if (err != null) {
      return PageIssueView(
        title: libL10n.error,
        detail: err,
        onRetry: () => ref.read(_customCmdsProvider(_spi.id).notifier).load(),
      );
    }

    final cmds = s.cmds;
    if (cmds == null) return UIs.centerLoading;
    if (cmds.isEmpty) {
      return Center(child: Text(libL10n.empty, style: UIs.textGrey));
    }

    return ReorderableListView.builder(
      padding: const EdgeInsets.only(left: 7, right: 7, top: 7, bottom: 77),
      itemCount: cmds.length,
      itemBuilder: (_, idx) => _buildItem(context, ref, cmds[idx], idx),
      onReorderItem: (o, n) =>
          ref.read(_customCmdsProvider(_spi.id).notifier).reorder(o, n),
    );
  }

  Widget _buildItem(BuildContext context, WidgetRef ref, _Cmd cmd, int idx) {
    return CardX(
      key: ValueKey('${idx}_${cmd.name}'),
      child: ListTile(
        title: Text(cmd.name),
        subtitle: Text(
          cmd.cmd,
          style: UIs.textGrey,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        onTap: () => _onEdit(context, ref, idx),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: libL10n.delete,
              icon: const Icon(Icons.delete, size: 19),
              onPressed: () => _onDelete(context, ref, idx),
            ),
            ReorderableDragStartListener(
              index: idx,
              child: const Icon(Icons.drag_handle),
            ),
          ],
        ),
      ),
    );
  }
}

// --- Actions ---

extension on CustomCmdsPage {
  Future<void> _save(BuildContext context, WidgetRef ref) async {
    final err = await ref.read(_customCmdsProvider(_spi.id).notifier).save();
    if (!context.mounted) return;
    if (err != null) {
      Toast.error(libL10n.saveFailed, body: err);
    } else {
      Toast.show(libL10n.saved);
    }
  }

  Future<void> _onAdd(BuildContext context, WidgetRef ref) async {
    final res = await _showEditSheet(context, ref);
    if (res == null || !context.mounted) return;
    ref.read(_customCmdsProvider(_spi.id).notifier).add(res);
  }

  Future<void> _onEdit(BuildContext context, WidgetRef ref, int idx) async {
    final cmds = ref.read(_customCmdsProvider(_spi.id)).cmds;
    if (cmds == null || idx >= cmds.length) return;
    final res = await _showEditSheet(
      context,
      ref,
      initial: cmds[idx],
      editingIdx: idx,
    );
    if (res == null || !context.mounted) return;
    ref.read(_customCmdsProvider(_spi.id).notifier).edit(idx, res);
  }

  Future<void> _onDelete(BuildContext context, WidgetRef ref, int idx) async {
    final cmds = ref.read(_customCmdsProvider(_spi.id)).cmds;
    if (cmds == null || idx >= cmds.length) return;
    final ok = await context.showSheet<bool>(
      title: libL10n.attention,
      child: Text(libL10n.delFmt(libL10n.cmd, cmds[idx].name)),
      actions: Btnx.cancelRedOk,
    );
    if (ok != true || !context.mounted) return;
    ref.read(_customCmdsProvider(_spi.id).notifier).removeAt(idx);
  }

  /// Closes the page when the user gives up the unsaved edits.
  ///
  /// The dialog's own buttons close the dialog; this is the caller, and it is
  /// on the page, so it is the one that may pop the page.
  Future<void> _confirmDiscard(BuildContext context, WidgetRef ref) async {
    final ok = await context.showSheet<bool>(
      title: libL10n.attention,
      child: Text(libL10n.goBackQ),
      actions: Btnx.cancelRedOk,
    );
    if (ok != true || !context.mounted) return;
    ref.read(_customCmdsProvider(_spi.id).notifier).clearDirty();
    context.pop();
  }
}

// --- Utils ---

extension on CustomCmdsPage {
  /// [editingIdx] is the entry being edited, excluded from the duplicate-name
  /// check so that renaming nothing is not a conflict with itself.
  Future<_Cmd?> _showEditSheet(
    BuildContext context,
    WidgetRef ref, {
    _Cmd? initial,
    int? editingIdx,
  }) {
    return showResizableSheet<_Cmd>(
      context,
      restLimit: SheetScaffold.restLimit,
      builder: (_) => _CustomCmdEditor(
        initial: initial,
        validate: (name, cmd) => _validate(ref, name, cmd, editingIdx),
      ),
    );
  }

  String? _validate(WidgetRef ref, String name, String cmd, int? editingIdx) {
    if (name.isEmpty) return '${libL10n.empty} ${libL10n.name}';
    if (cmd.isEmpty) return '${libL10n.empty} ${libL10n.cmd}';
    // The name is base64-encoded into the file name, so it may contain
    // anything — but a file name has a length limit, and encoding grows it by
    // a third. 64 characters leaves room on every filesystem worth naming.
    if (name.characters.length > 64) return '${libL10n.invalid}: ${libL10n.name}';
    final cmds = ref.read(_customCmdsProvider(_spi.id)).cmds;
    if (cmds == null) return null;
    for (var i = 0; i < cmds.length; i++) {
      // One file per name: two commands sharing one would be a single file,
      // and the second would silently replace the first on save.
      if (i != editingIdx && cmds[i].name == name) {
        return '${libL10n.invalid}: ${libL10n.name}';
      }
    }
    return null;
  }
}

final class _CustomCmdEditor extends StatefulWidget {
  const _CustomCmdEditor({required this.initial, required this.validate});

  final _Cmd? initial;
  final String? Function(String name, String cmd) validate;

  @override
  State<_CustomCmdEditor> createState() => _CustomCmdEditorState();
}

final class _CustomCmdEditorState extends State<_CustomCmdEditor> {
  late final _nameCtrl = TextEditingController(
    text: widget.initial?.name ?? '',
  );
  late final _cmdCtrl = TextEditingController(text: widget.initial?.cmd ?? '');

  @override
  void dispose() {
    _nameCtrl.dispose();
    _cmdCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameCtrl.text.trim();
    final cmd = _cmdCtrl.text.trim();
    if (widget.validate(name, cmd) case final err?) {
      Toast.error(err);
      return;
    }
    context.popSheet((name: name, cmd: cmd));
  }

  @override
  Widget build(BuildContext context) {
    return SheetScaffold(
      title: Text(widget.initial == null ? libL10n.add : libL10n.edit),
      actions: [
        Btn.cancel(),
        Btn.ok(onTap: _submit),
      ],
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Input(
              controller: _nameCtrl,
              label: libL10n.name,
              icon: Icons.label_outline,
              autoFocus: widget.initial == null,
            ),
            Input(
              controller: _cmdCtrl,
              label: libL10n.cmd,
              icon: Icons.terminal,
              maxLines: 5,
              minLines: 2,
            ),
          ],
        ),
      ),
    );
  }
}
