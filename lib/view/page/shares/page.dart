import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/route.dart';
import 'package:server_box/core/utils/sudo_password.dart';
import 'package:server_box/data/admin/shares_manager.dart';
import 'package:server_box/data/admin/storage_manager.dart';
import 'package:server_box/data/admin/user_manager.dart';
import 'package:server_box/data/model/admin/shares.dart';
import 'package:server_box/data/model/admin/storage.dart';
import 'package:server_box/data/model/admin/sudo_error.dart';
import 'package:server_box/data/model/admin/system_user.dart';
import 'package:server_box/data/model/server/server_exec.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/system.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/view/page/shares/cards.dart';
import 'package:server_box/view/page/shares/editors.dart';
import 'package:server_box/view/widget/pullable_issue.dart';

final class SharesPage extends ConsumerStatefulWidget {
  const SharesPage({super.key, required this.args});

  final SpiRequiredArgs args;

  static const route = AppRouteArg<void, SpiRequiredArgs>(
    page: SharesPage.new,
    path: '/shares',
  );

  @override
  ConsumerState<SharesPage> createState() => _SharesPageState();
}

enum _SharesTab { smb, nfs }

final class _SharesPageState extends ConsumerState<SharesPage> {
  late final _provider = serverProvider(widget.args.spi.id);
  Shares? _view;
  Connections? _connections;
  List<SystemUser> _users = [];
  int _uidMin = 1000;
  List<String> _folders = [];
  _SharesTab _tab = _SharesTab.smb;
  bool _busy = false;
  bool _unsupported = false;
  bool _connectionsLocked = false;
  String? _failure;
  String? _failureDetail;
  String? _passwordUser;

  void _rebuild(VoidCallback update) {
    if (mounted) setState(update);
  }

  @override
  void initState() {
    super.initState();
    Future.microtask(_refresh);
  }

  @override
  Widget build(BuildContext context) {
    final linux = ref.watch(
      _provider.select((state) => state.status.system == SystemType.linux),
    );
    return Scaffold(
      appBar: CustomAppBar(
        title: TwoLineText(up: l10n.sharingTitle, down: widget.args.spi.name),
        actions: [
          if (isDesktop)
            Btn.icon(
              text: libL10n.refresh,
              icon: const Icon(Icons.refresh, size: 18),
              onTap: _busy ? null : _refresh,
            ),
        ],
      ),
      body: !linux
          ? PageIssueView(
              title: libL10n.unsupported,
              explain: l10n.sharingConnectionsLinuxOnly,
              icon: Icons.not_interested,
              onRetry: _refresh,
            )
          : RefreshIndicator(onRefresh: _refresh, child: _body()),
      floatingActionButton: _view != null &&
              !_busy &&
              ((_tab == _SharesTab.smb && _view!.tools.contains('smbd')) ||
                  (_tab == _SharesTab.nfs && _view!.tools.contains('exportfs')))
          ? FloatingActionButton(
              tooltip: _tab == _SharesTab.smb
                  ? l10n.sharingAddShare
                  : l10n.sharingAddExport,
              onPressed: _tab == _SharesTab.smb ? _addSmb : _addNfs,
              child: const Icon(Icons.add),
            )
          : null,
    );
  }
}

extension on _SharesPageState {
  Widget _body() {
    if (_unsupported) {
      return PullableIssueView(
        title: libL10n.unsupported,
        explain: l10n.sharingConnectionsLinuxOnly,
        icon: Icons.not_interested,
        onRetry: _refresh,
      );
    }
    if (_failure case final failure?) {
      return PullableIssueView(
        title: libL10n.fail,
        detail: _failureDetail ?? failure,
        onRetry: _refresh,
      );
    }
    final view = _view;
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
              selected: _tab,
              onSelected: (tab) => _rebuild(() => _tab = tab),
            ),
          ),
        ),
        if (_busy) const SliverToBoxAdapter(child: LinearProgressIndicator()),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(13, 0, 13, 90),
          sliver: SliverList.list(
            children: _tab == _SharesTab.smb
                ? _smbContent(view)
                : _nfsContent(view),
          ),
        ),
      ],
    );
  }

  List<Widget> _smbContent(Shares view) {
    if (!view.tools.contains('smbd')) {
      return [
        SharesNoticeCard(
          text: l10n.sharingNoSamba,
          action: l10n.sharingInstallSamba,
          busy: _busy,
          onTap: () => _install(nfs: false),
        ),
      ];
    }
    return [
      SmbServiceCard(
        active: view.smbActive,
        hasSmbPasswd: view.tools.contains('smbpasswd'),
        users: _users,
        uidMin: _uidMin,
        selectedUser: _passwordUser,
        busy: _busy,
        onUserChanged: (value) => _rebuild(() => _passwordUser = value),
        onSetPassword: _setPassword,
      ),
      if (view.smb.isEmpty)
        SharesEmptyView(icon: Icons.folder_shared, title: l10n.sharingNoShares)
      else
        for (final share in view.smb)
          SmbShareCard(
            share: share,
            busy: _busy,
            onRemove: () => _removeSmb(share),
            onEdit: () => _editSmb(share),
          ),
      SharesConnectionsCard(
        connections: _connections,
        locked: _connectionsLocked,
        busy: _busy,
        onRefresh: _readConnections,
      ),
    ];
  }

  List<Widget> _nfsContent(Shares view) {
    if (!view.tools.contains('exportfs')) {
      return [
        SharesNoticeCard(
          text: l10n.sharingNoNfs,
          action: l10n.sharingInstallNfs,
          busy: _busy,
          onTap: () => _install(nfs: true),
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
            busy: _busy,
            onRemove: () => _removeNfs(export),
            onEdit: () => _editNfs(export),
          ),
      SharesConnectionsCard(
        connections: _connections,
        locked: _connectionsLocked,
        busy: _busy,
        nfs: true,
        onRefresh: _readConnections,
      ),
    ];
  }
}

extension on _SharesPageState {
  Future<CommandExec> _exec() => ref.read(_provider.notifier).ensureExec();

  Future<void> _refresh() async {
    if (_busy || !mounted) return;
    _rebuild(() {
      _busy = true;
      _failure = null;
      _failureDetail = null;
      _unsupported = false;
    });
    try {
      final view = await SharesManager.read(await _exec());
      if (!mounted) return;
      _rebuild(() => _view = view);
      unawaited(_loadUsers());
      unawaited(_loadFolders());
      if (view.tools.contains('smbd') || view.tools.contains('exportfs')) {
        unawaited(_readConnections(quiet: true));
      }
    } catch (e, s) {
      Loggers.app.warning('Read shares on ${widget.args.spi.id}', e, s);
      if (mounted) _rebuild(() => _failure = '$e');
    } finally {
      if (mounted) _rebuild(() => _busy = false);
    }
  }

  Future<void> _loadUsers() async {
    try {
      final users = await UserManager.list(await _exec());
      if (mounted) {
        _rebuild(() {
          _users = users.users;
          _uidMin = users.uidMin;
        });
      }
    } catch (e, s) {
      Loggers.app.warning(
        'Read users for shares on ${widget.args.spi.id}',
        e,
        s,
      );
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
      if (mounted) _rebuild(() => _folders = folders);
    } catch (e, s) {
      Loggers.app.warning(
        'Read mounted folders on ${widget.args.spi.id}',
        e,
        s,
      );
    }
  }

  Future<void> _readConnections({bool quiet = false}) async {
    if (quiet) {
      try {
        final connections = await SharesManager.connections(
          await _exec(),
          isRoot: widget.args.spi.isRoot,
        );
        if (mounted) {
          _rebuild(() {
            _connections = connections;
            _connectionsLocked = false;
          });
        }
      } on SudoRejected {
        if (mounted) _rebuild(() => _connectionsLocked = true);
      } catch (e, s) {
        Loggers.app.warning(
          'Read share connections on ${widget.args.spi.id}',
          e,
          s,
        );
      }
      return;
    }
    final outcome = await _withSudo<Connections>(
      (exec, password) => SharesManager.connections(
        exec,
        isRoot: widget.args.spi.isRoot,
        password: password,
      ),
    );
    if (outcome.value case final connections?) {
      if (mounted) {
        _rebuild(() {
          _connections = connections;
          _connectionsLocked = false;
        });
      }
    } else if (outcome.error is SudoCancelled ||
        outcome.error is SudoRejected) {
      if (mounted) _rebuild(() => _connectionsLocked = true);
    } else if (outcome.error != null) {
      Toast.error(shareErrorMessage(outcome.error!));
    }
  }

  Future<_ShareResult<T>> _withSudo<T extends Object>(
    Future<T> Function(CommandExec exec, String? password) run,
  ) async {
    try {
      final value = await SudoPassword.retryOnRejected(
        context,
        widget.args.spi.id,
        label: widget.args.spi.ssh?.user,
        attempt: (password) async => run(await _exec(), password),
      );
      if (value == null) return const _ShareResult.failure(SudoCancelled());
      return _ShareResult.value(value);
    } on SharesFailure catch (e) {
      return _ShareResult.failure(e);
    } on SudoRejected catch (e) {
      return _ShareResult.failure(e);
    } catch (e, s) {
      Loggers.app.warning(
        'Privileged share action on ${widget.args.spi.id}',
        e,
        s,
      );
      return _ShareResult.failure(SharesCommandFailed('$e'));
    }
  }

  Future<void> _write<T>(Future<T> Function(CommandExec, String?) action) async {
    if (_busy) return;
    _rebuild(() => _busy = true);
    try {
      final outcome = await _withSudo<bool>((exec, password) async {
        await action(exec, password);
        return true;
      });
      if (outcome.value == true) {
        if (mounted) {
          Toast.success(libL10n.success);
          _rebuild(() => _busy = false);
        }
        await _refresh();
      } else if (outcome.error is! SudoCancelled) {
        Toast.error(shareErrorMessage(outcome.error!));
      }
    } finally {
      if (mounted) _rebuild(() => _busy = false);
    }
  }

  Future<void> _install({required bool nfs}) async {
    final ok = await confirmShareAction(
      context,
      nfs ? l10n.sharingInstallNfs : l10n.sharingInstallSamba,
      nfs ? l10n.sharingInstallNfsBody : l10n.sharingInstallSambaBody,
    );
    if (!ok || !mounted) return;
    await _write<void>(
      (exec, password) => SharesManager.install(
        exec,
        nfs: nfs,
        isRoot: widget.args.spi.isRoot,
        password: password,
      ),
    );
    if (mounted) await _refresh();
  }

  Future<void> _removeSmb(SmbShare share) async {
    final ok = await confirmShareAction(
      context,
      l10n.sharingRemove,
      l10n.sharingRemoveSmbBody(share.name),
    );
    if (!ok || !mounted) return;
    await _write(
      (exec, password) => SharesManager.setSmb(
        exec,
        _managedSmb(
          _view!.smb.where((item) => item.name != share.name).toList(),
        ),
        isRoot: widget.args.spi.isRoot,
        password: password,
      ),
    );
  }

  Future<void> _removeNfs(NfsExport export) async {
    final ok = await confirmShareAction(
      context,
      l10n.sharingRemove,
      l10n.sharingRemoveNfsBody(export.path),
    );
    if (!ok || !mounted) return;
    await _write(
      (exec, password) => SharesManager.setNfs(
        exec,
        _view!.nfs.where((item) => item.path != export.path).toList(),
        isRoot: widget.args.spi.isRoot,
        password: password,
      ),
    );
  }

  Future<void> _setPassword(String user) async {
    final value = await showSmbPasswordSheet(context);
    if (value == null || !mounted) return;
    await _write<void>(
      (exec, sudoPassword) => SharesManager.setSmbPassword(
        exec,
        user,
        value,
        isRoot: widget.args.spi.isRoot,
        sudoPassword: sudoPassword,
      ),
    );
  }

  Future<void> _addSmb() => _editSmb();

  Future<void> _editSmb([SmbShare? original]) async {
    final draft = await showSmbShareEditorSheet(
      context,
      original: original,
      folders: _folders,
      users: _users,
      uidMin: _uidMin,
    );
    if (draft == null || !mounted) return;
    final confirmed = await confirmShareAction(
      context,
      l10n.sharingSave,
      l10n.sharingSaveSmbBody(draft.name, draft.path),
    );
    if (!confirmed || !mounted) return;
    final next = _managedSmb([
      ...?_view?.smb.where(
        (item) => item.managed && item.name != original?.name,
      ),
      draft,
    ]);
    await _write(
      (exec, password) => SharesManager.setSmb(
        exec,
        next,
        isRoot: widget.args.spi.isRoot,
        password: password,
      ),
    );
  }

  Future<void> _addNfs() => _editNfs();

  Future<void> _editNfs([NfsExport? original]) async {
    final draft = await showNfsExportEditorSheet(context, original: original);
    if (draft == null || !mounted) return;
    final confirmed = await confirmShareAction(
      context,
      l10n.sharingSave,
      l10n.sharingSaveNfsBody(draft.path),
    );
    if (!confirmed || !mounted) return;
    final next = [
      ...?_view?.nfs.where(
        (item) => item.managed && item.path != original?.path,
      ),
      draft,
    ];
    await _write(
      (exec, password) => SharesManager.setNfs(
        exec,
        next,
        isRoot: widget.args.spi.isRoot,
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
