import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/route.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/utils/sudo_password.dart';
import 'package:server_box/data/admin/shares_manager.dart';
import 'package:server_box/data/admin/storage_manager.dart';
import 'package:server_box/data/admin/user_manager.dart';
import 'package:server_box/data/model/admin/shares.dart';
import 'package:server_box/data/model/admin/storage.dart';
import 'package:server_box/data/model/admin/sudo_error.dart';
import 'package:server_box/data/model/admin/system_user.dart';
import 'package:server_box/data/model/server/server_exec.dart';
import 'package:server_box/data/model/server/system.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/view/page/shares/cards.dart';
import 'package:server_box/view/page/shares/editors.dart';
import 'package:server_box/view/widget/pullable_issue.dart';

const _unset = Object();

enum _SharesTab { smb, nfs }

final class _SharesState {
  const _SharesState({
    this.view,
    this.connections,
    this.users = const [],
    this.uidMin = 1000,
    this.folders = const [],
    this.tab = _SharesTab.smb,
    this.busy = false,
    this.unsupported = false,
    this.connectionsLocked = false,
    this.failure,
    this.failureDetail,
    this.passwordUser,
  });

  final Shares? view;
  final Connections? connections;
  final List<SystemUser> users;
  final int uidMin;
  final List<String> folders;
  final _SharesTab tab;
  final bool busy;
  final bool unsupported;
  final bool connectionsLocked;
  final String? failure;
  final String? failureDetail;
  final String? passwordUser;

  _SharesState copyWith({
    Object? view = _unset,
    Object? connections = _unset,
    List<SystemUser>? users,
    int? uidMin,
    List<String>? folders,
    _SharesTab? tab,
    bool? busy,
    bool? unsupported,
    bool? connectionsLocked,
    Object? failure = _unset,
    Object? failureDetail = _unset,
    Object? passwordUser = _unset,
  }) {
    return _SharesState(
      view: identical(view, _unset) ? this.view : view as Shares?,
      connections: identical(connections, _unset)
          ? this.connections
          : connections as Connections?,
      users: users ?? this.users,
      uidMin: uidMin ?? this.uidMin,
      folders: folders ?? this.folders,
      tab: tab ?? this.tab,
      busy: busy ?? this.busy,
      unsupported: unsupported ?? this.unsupported,
      connectionsLocked: connectionsLocked ?? this.connectionsLocked,
      failure: identical(failure, _unset) ? this.failure : failure as String?,
      failureDetail: identical(failureDetail, _unset)
          ? this.failureDetail
          : failureDetail as String?,
      passwordUser: identical(passwordUser, _unset)
          ? this.passwordUser
          : passwordUser as String?,
    );
  }
}

final _sharesPageProvider = NotifierProvider.autoDispose
    .family<_SharesPageNotifier, _SharesState, (String, bool)>(
      _SharesPageNotifier.new,
    );

final class _SharesPageNotifier extends Notifier<_SharesState> {
  _SharesPageNotifier(this._arg);

  final (String, bool) _arg;

  String get _serverId => _arg.$1;
  bool get _isRoot => _arg.$2;

  @override
  _SharesState build() {
    Future.microtask(refresh);
    return const _SharesState();
  }

  Future<CommandExec> _exec() =>
      ref.read(serverProvider(_serverId).notifier).ensureExec();

  void setTab(_SharesTab tab) {
    if (state.tab == tab) return;
    state = state.copyWith(tab: tab);
  }

  void setPasswordUser(String? user) =>
      state = state.copyWith(passwordUser: user);

  void setBusy(bool value) {
    if (!ref.mounted || state.busy == value) return;
    state = state.copyWith(busy: value);
  }

  void setConnections(Connections connections) {
    if (!ref.mounted) return;
    state = state.copyWith(connections: connections, connectionsLocked: false);
  }

  void setConnectionsLocked() {
    if (!ref.mounted) return;
    state = state.copyWith(connectionsLocked: true);
  }

  Future<void> refresh() async {
    if (!ref.mounted || state.busy) return;
    state = state.copyWith(
      busy: true,
      failure: null,
      failureDetail: null,
      unsupported: false,
    );
    try {
      final view = await SharesManager.read(await _exec());
      if (!ref.mounted) return;
      state = state.copyWith(view: view);
      if (view.tools.contains('smbd') || view.tools.contains('exportfs')) {
        unawaited(readConnectionsQuiet());
      }
      await Future.wait([_loadUsers(), _loadFolders()]);
    } catch (e, s) {
      Loggers.app.warning('Read shares on $_serverId', e, s);
      if (ref.mounted) state = state.copyWith(failure: '$e');
    } finally {
      if (ref.mounted) state = state.copyWith(busy: false);
    }
  }

  Future<void> _loadUsers() async {
    try {
      final users = await UserManager.list(await _exec());
      if (!ref.mounted) return;
      state = state.copyWith(users: users.users, uidMin: users.uidMin);
    } catch (e, s) {
      Loggers.app.warning('Read users for shares on $_serverId', e, s);
    }
  }

  Future<void> _loadFolders() async {
    try {
      final storage = await StorageManager.view(await _exec());
      final system = storage.system.toSet();
      final folders = <String>{
        for (final device in storage.devices)
          if (!system.contains(device.path))
            for (final path in device.mountpoints)
              if (path.startsWith('/') &&
                  path != '/' &&
                  path != '/boot' &&
                  path != '/boot/efi')
                path,
      }.toList();
      if (!ref.mounted) return;
      state = state.copyWith(folders: folders);
    } catch (e, s) {
      Loggers.app.warning('Read mounted folders on $_serverId', e, s);
    }
  }

  String? _rejectedQuietPassword;

  Future<void> readConnectionsQuiet() async {
    try {
      final exec = await _exec();
      Connections connections;
      try {
        connections = await SharesManager.connections(exec, isRoot: _isRoot);
      } on SudoRejected {
        final pwd = SudoPassword.known(_serverId);
        if (pwd == null || pwd == _rejectedQuietPassword) rethrow;
        try {
          connections = await SharesManager.connections(
            exec,
            isRoot: _isRoot,
            password: pwd,
          );
        } on SudoRejected {
          _rejectedQuietPassword = pwd;
          SudoPassword.forget(_serverId, onlyIf: pwd);
          rethrow;
        }
      }
      if (!ref.mounted) return;
      _rejectedQuietPassword = null;
      state = state.copyWith(connections: connections, connectionsLocked: false);
    } on SudoRejected {
      if (ref.mounted) state = state.copyWith(connectionsLocked: true);
    } catch (e, s) {
      Loggers.app.warning('Read share connections on $_serverId', e, s);
    }
  }
}

final class SharesPage extends ConsumerWidget {
  const SharesPage({super.key, required this.args});

  final SpiRequiredArgs args;

  static const route = AppRouteArg<void, SpiRequiredArgs>(
    page: SharesPage.new,
    path: '/shares',
  );

  (String, bool) get _stateKey => (args.spi.id, SpiRouteQuery.isRootUserOf(args.spi));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ui = ref.watch(_sharesPageProvider(_stateKey));
    final notifier = ref.read(_sharesPageProvider(_stateKey).notifier);
    final linux = ref.watch(
      serverProvider(
        args.spi.id,
      ).select((state) => state.status.system == SystemType.linux),
    );
    return Scaffold(
      appBar: CustomAppBar(
        title: TwoLineText(up: l10n.sharingTitle, down: args.spi.name),
        actions: [
          if (isDesktop)
            Btn.icon(
              text: libL10n.refresh,
              icon: const Icon(Icons.refresh, size: 18),
              onTap: ui.busy ? null : notifier.refresh,
            ),
        ],
      ),
      body: !linux
          ? PageIssueView(
              title: libL10n.unsupported,
              explain: l10n.sharingConnectionsLinuxOnly,
              icon: Icons.not_interested,
              onRetry: notifier.refresh,
            )
          : RefreshIndicator(
              onRefresh: notifier.refresh,
              child: _body(context, ref, ui, notifier),
            ),
      floatingActionButton: ui.view != null &&
              !ui.busy &&
              ((ui.tab == _SharesTab.smb && ui.view!.tools.contains('smbd')) ||
                  (ui.tab == _SharesTab.nfs &&
                      ui.view!.tools.contains('exportfs')))
          ? FloatingActionButton(
              tooltip: ui.tab == _SharesTab.smb
                  ? l10n.sharingAddShare
                  : l10n.sharingAddExport,
              onPressed: ui.tab == _SharesTab.smb
                  ? () => _addSmb(context, ref)
                  : () => _addNfs(context, ref),
              child: const Icon(Icons.add),
            )
          : null,
    );
  }
}

extension on SharesPage {
  Widget _body(
    BuildContext context,
    WidgetRef ref,
    _SharesState ui,
    _SharesPageNotifier notifier,
  ) {
    if (ui.unsupported) {
      return PullableIssueView(
        title: libL10n.unsupported,
        explain: l10n.sharingConnectionsLinuxOnly,
        icon: Icons.not_interested,
        onRetry: notifier.refresh,
      );
    }
    if (ui.failure case final failure?) {
      return PullableIssueView(
        title: libL10n.fail,
        detail: ui.failureDetail ?? failure,
        onRetry: notifier.refresh,
      );
    }
    final view = ui.view;
    if (view == null) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: const [SizedBox(height: 280, child: UIs.centerLoading)],
      );
    }
    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(13, 8, 13, 13),
            child: SegmentedTabs<_SharesTab>(
              expand: true,
              segments: [
                SegmentedTab(value: _SharesTab.smb, label: l10n.sharingSmb),
                SegmentedTab(value: _SharesTab.nfs, label: l10n.sharingNfs),
              ],
              selected: ui.tab,
              onSelected: notifier.setTab,
            ),
          ),
        ),
        if (ui.busy) const SliverToBoxAdapter(child: LinearProgressIndicator()),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(13, 0, 13, 90),
          sliver: SliverList.list(
            children: ui.tab == _SharesTab.smb
                ? _smbContent(context, ref, ui, notifier, view)
                : _nfsContent(context, ref, ui, view),
          ),
        ),
      ],
    );
  }

  List<Widget> _smbContent(
    BuildContext context,
    WidgetRef ref,
    _SharesState ui,
    _SharesPageNotifier notifier,
    Shares view,
  ) {
    if (!view.tools.contains('smbd')) {
      return [
        SharesNoticeCard(
          text: l10n.sharingNoSamba,
          action: l10n.sharingInstallSamba,
          busy: ui.busy,
          onTap: () => _install(context, ref, nfs: false),
        ),
      ];
    }
    return [
      SmbServiceCard(
        active: view.smbActive,
        hasSmbPasswd: view.tools.contains('smbpasswd'),
        users: ui.users,
        uidMin: ui.uidMin,
        selectedUser: ui.passwordUser,
        busy: ui.busy,
        onUserChanged: notifier.setPasswordUser,
        onSetPassword: (user) => _setPassword(context, ref, user),
      ),
      if (view.smb.isEmpty)
        SharesEmptyView(icon: Icons.folder_shared, title: l10n.sharingNoShares)
      else
        for (final share in view.smb)
          SmbShareCard(
            share: share,
            busy: ui.busy,
            onRemove: () => _removeSmb(context, ref, share),
            onEdit: () => _editSmb(context, ref, share),
          ),
      SharesConnectionsCard(
        connections: ui.connections,
        locked: ui.connectionsLocked,
        busy: ui.busy,
        onRefresh: () => _readConnections(context, ref),
      ),
    ];
  }

  List<Widget> _nfsContent(
    BuildContext context,
    WidgetRef ref,
    _SharesState ui,
    Shares view,
  ) {
    if (!view.tools.contains('exportfs')) {
      return [
        SharesNoticeCard(
          text: l10n.sharingNoNfs,
          action: l10n.sharingInstallNfs,
          busy: ui.busy,
          onTap: () => _install(context, ref, nfs: true),
        ),
      ];
    }
    return [
      NfsServiceCard(active: view.nfsActive),
      if (view.nfs.isEmpty)
        SharesEmptyView(icon: Icons.lan, title: l10n.sharingNoExports)
      else
        for (final export in view.nfs)
          NfsExportCard(
            export: export,
            busy: ui.busy,
            onRemove: () => _removeNfs(context, ref, export),
            onEdit: () => _editNfs(context, ref, export),
          ),
      SharesConnectionsCard(
        connections: ui.connections,
        locked: ui.connectionsLocked,
        busy: ui.busy,
        nfs: true,
        onRefresh: () => _readConnections(context, ref),
      ),
    ];
  }
}

extension on SharesPage {
  Future<CommandExec> _exec(WidgetRef ref) =>
      ref.read(serverProvider(args.spi.id).notifier).ensureExec();

  Future<void> _readConnections(BuildContext context, WidgetRef ref) async {
    final notifier = ref.read(_sharesPageProvider(_stateKey).notifier);
    final outcome = await _withSudo<Connections>(
      context,
      ref,
      (exec, password) => SharesManager.connections(
        exec,
        isRoot: SpiRouteQuery.isRootUserOf(args.spi),
        password: password,
      ),
    );
    if (outcome.value case final connections?) {
      if (context.mounted) notifier.setConnections(connections);
    } else if (outcome.error is SudoCancelled ||
        outcome.error is SudoRejected) {
      if (context.mounted) notifier.setConnectionsLocked();
    } else if (outcome.error != null) {
      Toast.error(shareErrorMessage(outcome.error!));
    }
  }

  Future<_ShareResult<T>> _withSudo<T extends Object>(
    BuildContext context,
    WidgetRef ref,
    Future<T> Function(CommandExec exec, String? password) run,
  ) async {
    try {
      final value = await SudoPassword.retryOnRejected(
        context,
        args.spi.id,
        label: SpiRouteQuery.primarySshUserOf(args.spi),
        attempt: (password) async => run(await _exec(ref), password),
      );
      if (value == null) return const _ShareResult.failure(SudoCancelled());
      return _ShareResult.value(value);
    } on SharesFailure catch (e) {
      return _ShareResult.failure(e);
    } on SudoRejected catch (e) {
      return _ShareResult.failure(e);
    } catch (e, s) {
      Loggers.app.warning(
        'Privileged share action on ${args.spi.id}',
        e,
        s,
      );
      return _ShareResult.failure(SharesCommandFailed('$e'));
    }
  }

  Future<void> _write<T>(
    BuildContext context,
    WidgetRef ref,
    Future<T> Function(CommandExec, String?) action,
  ) async {
    if (ref.read(_sharesPageProvider(_stateKey)).busy) return;
    final notifier = ref.read(_sharesPageProvider(_stateKey).notifier);
    notifier.setBusy(true);
    try {
      final outcome = await _withSudo<bool>(context, ref, (
        exec,
        password,
      ) async {
        await action(exec, password);
        return true;
      });
      if (outcome.value == true) {
        if (context.mounted) {
          Toast.success(libL10n.success);
          notifier.setBusy(false);
        }
        await notifier.refresh();
      } else if (outcome.error is! SudoCancelled) {
        Toast.error(shareErrorMessage(outcome.error!));
      }
    } finally {
      if (context.mounted) notifier.setBusy(false);
    }
  }

  Future<void> _install(
    BuildContext context,
    WidgetRef ref, {
    required bool nfs,
  }) async {
    final ok = await confirmShareAction(
      context,
      nfs ? l10n.sharingInstallNfs : l10n.sharingInstallSamba,
      nfs ? l10n.sharingInstallNfsBody : l10n.sharingInstallSambaBody,
    );
    if (!ok || !context.mounted) return;
    await _write<void>(
      context,
      ref,
      (exec, password) => SharesManager.install(
        exec,
        nfs: nfs,
        isRoot: SpiRouteQuery.isRootUserOf(args.spi),
        password: password,
      ),
    );
    if (context.mounted) {
      await ref.read(_sharesPageProvider(_stateKey).notifier).refresh();
    }
  }

  Future<void> _removeSmb(
    BuildContext context,
    WidgetRef ref,
    SmbShare share,
  ) async {
    final ok = await confirmShareAction(
      context,
      l10n.sharingRemove,
      l10n.sharingRemoveSmbBody(share.name),
    );
    if (!ok || !context.mounted) return;
    final view = ref.read(_sharesPageProvider(_stateKey)).view;
    if (view == null) return;
    await _write(
      context,
      ref,
      (exec, password) => SharesManager.setSmb(
        exec,
        _managedSmb(
          view.smb.where((item) => item.name != share.name).toList(),
        ),
        isRoot: SpiRouteQuery.isRootUserOf(args.spi),
        password: password,
      ),
    );
  }

  Future<void> _removeNfs(
    BuildContext context,
    WidgetRef ref,
    NfsExport export,
  ) async {
    final ok = await confirmShareAction(
      context,
      l10n.sharingRemove,
      l10n.sharingRemoveNfsBody(export.path),
    );
    if (!ok || !context.mounted) return;
    final view = ref.read(_sharesPageProvider(_stateKey)).view;
    if (view == null) return;
    await _write(
      context,
      ref,
      (exec, password) => SharesManager.setNfs(
        exec,
        view.nfs.where((item) => item.path != export.path).toList(),
        isRoot: SpiRouteQuery.isRootUserOf(args.spi),
        password: password,
      ),
    );
  }

  Future<void> _setPassword(
    BuildContext context,
    WidgetRef ref,
    String user,
  ) async {
    final value = await showSmbPasswordSheet(context);
    if (value == null || !context.mounted) return;
    await _write<void>(
      context,
      ref,
      (exec, sudoPassword) => SharesManager.setSmbPassword(
        exec,
        user,
        value,
        isRoot: SpiRouteQuery.isRootUserOf(args.spi),
        sudoPassword: sudoPassword,
      ),
    );
  }

  Future<void> _addSmb(BuildContext context, WidgetRef ref) =>
      _editSmb(context, ref);

  Future<void> _editSmb(
    BuildContext context,
    WidgetRef ref, [
    SmbShare? original,
  ]) async {
    final ui = ref.read(_sharesPageProvider(_stateKey));
    final draft = await showSmbShareEditorSheet(
      context,
      original: original,
      folders: ui.folders,
      users: ui.users,
      uidMin: ui.uidMin,
    );
    if (draft == null || !context.mounted) return;
    final confirmed = await confirmShareAction(
      context,
      l10n.sharingSave,
      l10n.sharingSaveSmbBody(draft.name, draft.path),
    );
    if (!confirmed || !context.mounted) return;
    final latest = ref.read(_sharesPageProvider(_stateKey));
    final next = _managedSmb([
      ...?latest.view?.smb.where(
        (item) => item.managed && item.name != original?.name,
      ),
      draft,
    ]);
    await _write(
      context,
      ref,
      (exec, password) => SharesManager.setSmb(
        exec,
        next,
        isRoot: SpiRouteQuery.isRootUserOf(args.spi),
        password: password,
      ),
    );
  }

  Future<void> _addNfs(BuildContext context, WidgetRef ref) =>
      _editNfs(context, ref);

  Future<void> _editNfs(
    BuildContext context,
    WidgetRef ref, [
    NfsExport? original,
  ]) async {
    final draft = await showNfsExportEditorSheet(context, original: original);
    if (draft == null || !context.mounted) return;
    final confirmed = await confirmShareAction(
      context,
      l10n.sharingSave,
      l10n.sharingSaveNfsBody(draft.path),
    );
    if (!confirmed || !context.mounted) return;
    final latest = ref.read(_sharesPageProvider(_stateKey));
    final next = [
      ...?latest.view?.nfs.where(
        (item) => item.managed && item.path != original?.path,
      ),
      draft,
    ];
    await _write(
      context,
      ref,
      (exec, password) => SharesManager.setNfs(
        exec,
        next,
        isRoot: SpiRouteQuery.isRootUserOf(args.spi),
        password: password,
      ),
    );
  }

  List<SmbShare> _managedSmb(List<SmbShare> list) => [
    for (final item in list)
      if (item.managed) item,
  ];
}

final class _ShareResult<T> {
  const _ShareResult.value(this.value) : error = null;
  const _ShareResult.failure(this.error) : value = null;

  final T? value;
  final Exception? error;

  bool get succeeded => error == null && value != null;
}
