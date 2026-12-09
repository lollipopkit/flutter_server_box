import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart' show DioException;
import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:icons_plus/icons_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/lkc.dart';
import 'package:server_box/core/sync/backup_restore.dart';
import 'package:server_box/core/sync/category.dart';
import 'package:server_box/core/sync/coordinator.dart';
import 'package:server_box/core/sync/failure.dart';
import 'package:server_box/core/sync/file_log.dart';
import 'package:server_box/core/sync/lkc_log.dart';
import 'package:server_box/core/sync/lkc_prefs.dart';
import 'package:server_box/core/sync/remotes.dart';
import 'package:server_box/core/sync/sync.dart';
import 'package:server_box/core/utils/pending_ops.dart';
import 'package:server_box/data/res/misc.dart';
import 'package:server_box/data/store/schema.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/view/page/backup/import_actions.dart';
import 'package:server_box/view/page/backup/password_actions.dart';
import 'package:server_box/view/page/backup/service.dart';
import 'package:server_box/view/page/backup/source.dart';
import 'package:server_box/view/page/backup/webdav_sheet.dart';
import 'package:server_box/view/page/server/widget/server_share.dart';
import 'package:server_box/view/page/setting/group.dart';
import 'package:webdav_client_plus/webdav_client_plus.dart' show WebdavException;

part 'backup/sync.dart';

/// Which half of the page to show.
///
/// The two halves answer different questions — "keep this somewhere else" and
/// "bring something in" — and only ever shared a page because both are about
/// moving data. The settings menu lists them as two rows, so each opens on its
/// own.
enum BackupSection { sync, import }

class BackupPage extends ConsumerStatefulWidget {
  /// Null shows all sync and import groups together in one [PageColumns] grid.
  ///
  /// That is the standalone [route], which the DMG notice opens directly: there
  /// is no menu around it to say which half you are looking at, so it shows all
  /// groups together. Inside the settings page the row that opened it already
  /// selects a section.
  final BackupSection? section;

  const BackupPage({super.key, this.section});

  @override
  ConsumerState<BackupPage> createState() => _BackupPageState();

  static const route = AppRouteNoArg(page: BackupPage.new, path: '/backup');
}

/// Whether iCloud holds versions of the backup it could not reconcile.
Future<bool> _loadIcloudConflict() async {
  if (!isICloudSupported) return false;
  try {
    final files = await icloud.list();
    return files.any(
      (file) => file.relativePath == Paths.bakName && file.hasUnresolvedConflicts,
    );
  } catch (e, s) {
    Loggers.app.warning('Check iCloud conflict failed', e, s);
    return false;
  }
}

final class _BackupFuturesState {
  const _BackupFuturesState({
    required this.bakPwd,
    required this.icloudConflict,
  });

  final Future<String?> bakPwd;
  final Future<bool> icloudConflict;

  _BackupFuturesState copyWith({
    Future<String?>? bakPwd,
    Future<bool>? icloudConflict,
  }) => _BackupFuturesState(
    bakPwd: bakPwd ?? this.bakPwd,
    icloudConflict: icloudConflict ?? this.icloudConflict,
  );
}

final _backupFuturesProvider = NotifierProvider.autoDispose
    .family<_BackupFuturesNotifier, _BackupFuturesState, Object>(
      _BackupFuturesNotifier.new,
    );

final class _BackupFuturesNotifier extends Notifier<_BackupFuturesState> {
  _BackupFuturesNotifier(this.key);

  final Object key;

  @override
  _BackupFuturesState build() => _BackupFuturesState(
    bakPwd: SecureStoreProps.bakPwd.read(),
    icloudConflict: isICloudSupported
        ? _loadIcloudConflict()
        : Future.value(false),
  );

  void reloadBakPwd() {
    state = state.copyWith(bakPwd: SecureStoreProps.bakPwd.read());
  }

  void refreshIcloudStatus() {
    if (!isICloudSupported) return;
    state = state.copyWith(icloudConflict: _loadIcloudConflict());
  }
}

final class _BackupPageState extends ConsumerState<BackupPage>
    with AutomaticKeepAliveClientMixin {
  final _stateKey = Object();

  /// A restore from or a backup to the remote (WebDAV, iCloud) running.
  final remoteLoading = false.vn;
  final lkcOps = PendingOps();
  ValueListenable<bool> get lkcLoading => lkcOps.loading;

  /// A sync started here running.
  final _syncing = false.vn;

  /// The WebDAV settings saved here, which name the server shown.
  final _webdavEdited = 0.vn;

  Future<bool> get _icloudConflict =>
      ref.read(_backupFuturesProvider(_stateKey)).icloudConflict;

  /// Built once: a new one each build would subscribe again each time.
  late final _destChanges = Listenable.merge([
    SyncDestination.changes,
    _webdavEdited,
  ]);
  late final _manualChanges = Listenable.merge([
    _destChanges,
    remoteLoading,
    lkcLoading,
  ]);
  late final _syncStatus = SyncStatusListenable(extraRunning: _syncing);

  /// Anchor for the sync-channel context menu so every tap opens in one place.
  final _destAnchorKey = GlobalKey();

  /// A channel being switched to.
  bool _selectingDest = false;

  @override
  void dispose() {
    _syncStatus.dispose();
    remoteLoading.dispose();
    lkcOps.dispose();
    _syncing.dispose();
    _webdavEdited.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    ref.watch(_backupFuturesProvider(_stateKey));

    final section = widget.section;
    if (section == null) {
      return Scaffold(
        appBar: CustomAppBar(title: Text(libL10n.backup)),
        body: SafeArea(
          top: false,
          bottom: false,
          child: _buildGrid([..._syncGroups, _buildImportGroup]),
        ),
      );
    }

    // Shown in the settings content pane, which brings the Scaffold and the
    // bar. No page heading either, for the reason [AppSettingsPage] gives: the
    // menu names the group and the bar repeats it.
    if (section == BackupSection.sync) return _buildGrid(_syncGroups);
    return _buildGrid([_buildImportGroup]);
  }

  Widget _buildGrid(List<Widget> children) {
    return PageColumns(
      padding: kSettingsGridPadding,
      spacing: kSettingsGridSpacing,
      bottomInset: MediaQuery.paddingOf(context).bottom,
      children: children,
    );
  }

  Widget get _buildImportGroup {
    return SettingsGroupView(
      SettingsGroup(libL10n.import, [
        SettingsRow(l10n.shareImportTitle, () => _buildImportSharedServer),
        SettingsRow(libL10n.server, () => _buildBulkImportServers),
        SettingsRow(libL10n.snippet, () => _buildImportSnippet),
      ]),
    );
  }

  Widget get _buildBakPwd {
    final bakPwd = ref.read(_backupFuturesProvider(_stateKey)).bakPwd;
    return FutureBuilder<String?>(
      future: bakPwd,
      builder: (context, snapshot) {
        final hasPwd = snapshot.data?.isNotEmpty == true;
        return ListTile(
          leading: const Icon(Icons.lock_outline),
          title: Text(l10n.backupPassword),
          trailing: Text(
            hasPwd ? l10n.bakPwdSet : l10n.bakPwdNotSet,
            style: hasPwd
                ? UIs.text15
                : UIs.text15.copyWith(color: UIs.textGrey.color),
          ),
          onTap: () async => _onTapSetBakPwd(context),
        );
      },
    );
  }

  void _reloadBakPwd() {
    if (!mounted) return;
    ref.read(_backupFuturesProvider(_stateKey).notifier).reloadBakPwd();
  }

  Future<bool> _showEnableFailure(
    Object error, {
    Future<bool> Function()? onResetRemote,
  }) async {
    if (!mounted) return false;
    return BackupPasswordActions.showEnableFailure(
      context,
      error,
      onResetRemote: onResetRemote,
    );
  }

  Future<bool> _onTapSetBakPwd(
    BuildContext context, {
    String? hint,
    String? emptyMessage,
    bool resync = true,
  }) async {
    final changed = await BackupPasswordActions.setBakPwd(
      context,
      hint: hint,
      emptyMessage: emptyMessage,
      resync: resync,
      onDeleted: _reloadBakPwd,
    );
    if (changed) _reloadBakPwd();
    return changed;
  }

  /// A new key and a new backup password together: a device that still knows
  /// the password reads the new key from LK Cloud.
  Future<void> _onTapRotateSyncKey(BuildContext context) async {
    final ok = await context.showSheet<bool>(
      title: l10n.syncKeyRotate,
      actions: Btnx.cancelRedOk,
    );
    if (ok != true || !context.mounted) return;
    await lkcOps.run('rotate-key', () async {
      // Keep the operation registered through password save so it can finish
      // if the page is disposed after the password is confirmed.
      try {
        await lkcLog.key();
      } on SyncPasswordMismatch catch (e) {
        Toast.show(syncFailureText(e) ?? l10n.syncPasswordMismatch);
        return;
      } catch (e, s) {
        if (mounted) _showLkcErr(e, s, l10n.syncKeyRotate);
        return;
      }
      if (!context.mounted || !await _onTapSetBakPwd(context)) return;
      try {
        await lkcLog.rotateKey();
        Toast.show(libL10n.success);
      } catch (e, s) {
        if (mounted) {
          _showLkcErr(e, s, l10n.syncKeyRotate);
        } else {
          Loggers.app.warning('Failed to rotate the LK Cloud sync key', e, s);
          Toast.show(l10n.syncKeyRotate, body: libL10n.fail);
        }
      }
    });
  }

  void _showLkcErr(Object e, StackTrace s, String operation) =>
      BackupPasswordActions.showLkcErr(context, e, s, operation);

  void _refreshIcloudStatus() {
    // Also after a sync that outlived the page.
    if (!isICloudSupported || !mounted) return;
    ref.read(_backupFuturesProvider(_stateKey).notifier).refreshIcloudStatus();
  }

  /// The other half of the share button on a server's page.
  ///
  /// Separate from [_buildBulkImportServers], which takes a plain JSON array
  /// of servers and carries no keys: this one takes an encrypted payload made
  /// by another device, which does.
  Widget get _buildImportSharedServer {
    return ListTile(
      title: Text(l10n.shareImportTitle),
      leading: const Icon(Icons.ios_share),
      onTap: () => ServerShareUi.receiveFromFile(context, ref),
      trailing: const Icon(Icons.keyboard_arrow_right),
    );
  }

  Widget get _buildBulkImportServers {
    return ListTile(
      title: Text(libL10n.server),
      leading: const Icon(BoxIcons.bx_server),
      onTap: () => BackupImportActions.bulkImportServers(context),
      trailing: const Icon(Icons.keyboard_arrow_right),
    );
  }

  Widget get _buildImportSnippet {
    return ListTile(
      title: Text(libL10n.snippet),
      leading: const Icon(MingCute.code_line),
      trailing: const Icon(Icons.keyboard_arrow_right),
      onTap: () => BackupImportActions.importSnippet(context, ref),
    );
  }

  @override
  bool get wantKeepAlive => true;
}

extension on _BackupPageState {
  Future<void> _onTapWebdavDl(BuildContext context) async {
    if (!SyncRemotes.hasWebdav) {
      Toast.show(l10n.webdavSettingEmpty);
      return;
    }
    remoteLoading.value = true;
    try {
      final files = await SyncRemotes.webdav.list();
      if (!context.mounted) return;
      if (files.isEmpty) return Toast.show(l10n.dirEmpty);

      final fileName = await context.showPickSingleSheet(
        title: libL10n.restore,
        items: files,
      );
      if (fileName == null || !context.mounted) return;

      await SyncRemotes.webdav.download(relativePath: fileName);
      final dlFile = await File('${Paths.doc}/$fileName').readAsBytes();
      if (!context.mounted) return;
      await BackupService.restoreData(context, dlFile);
    } catch (e, s) {
      if (context.mounted) {
        context.showErrSheet(syncFailureText(e) ?? e, s, libL10n.restore);
      }
      Loggers.app.warning('Download webdav backup failed', e, s);
    } finally {
      if (mounted) remoteLoading.value = false;
    }
  }

  Future<void> _onTapWebdavUp(BuildContext context) async {
    if (!SyncRemotes.hasWebdav) {
      Toast.show(l10n.webdavSettingEmpty);
      return;
    }
    remoteLoading.value = true;
    final date = DateTime.now().ymdhms(ymdSep: '-', hmsSep: '-', sep: '-');
    final bakName = '$date-${Miscs.exportBakFileName}';
    try {
      final ok = await _ensureBakPwd(context);
      if (!ok || !context.mounted) return;
      final pwd = await SecureStoreProps.bakPwd.read();
      if (pwd == null || pwd.isEmpty) return Toast.show(l10n.backupPasswordRequired);
      await BackupArchive.backup(bakName, SealWithPassword(pwd));
      await SyncRemotes.webdav.upload(relativePath: bakName);
      Loggers.app.info('Upload webdav backup success');
    } catch (e, s) {
      if (context.mounted) {
        context.showErrSheet(syncFailureText(e) ?? e, s, libL10n.upload);
      }
      Loggers.app.warning('Upload webdav backup failed', e, s);
    } finally {
      if (mounted) remoteLoading.value = false;
    }
  }

  /// The synced backup as it is, or one of the versions LK Cloud kept of it.
  Future<void> _onTapLkcRestore(BuildContext context) async {
    if (!Lkc.client.signedIn) return Toast.show(libL10n.lkcNotSignedIn);
    await lkcOps.run('restore', () async {
      Directory? dir;
      try {
        // First: nothing of the account is listed while the password here does
        // not open its key.
        final SyncKeyHandle key;
        try {
          key = await lkcLog.key(create: false);
        } on SyncKeyNotHere {
          return Toast.show(l10n.dirEmpty);
        }
        dir = await Directory.systemTemp.createTemp('sb-lkc-restore-');
        final sync = await Lkc.client.sync(Lkc.app);
        final name = Miscs.bakFileName;
        final current = (await sync.list()).where((f) => f.name == name);
        final versions = await sync.versions(name: name);
        final items = [
          for (final f in current) (f.etag, f.updatedAt, true),
          for (final v in versions) (v.etag, v.writtenAt, false),
        ];
        if (items.isEmpty) return Toast.show(l10n.dirEmpty);
        if (!context.mounted) return;

        String when(String at) =>
            DateTime.tryParse(at)?.toLocal().ymdhms() ?? at;
        final picked = await context.showPickSingleSheet(
          title: libL10n.restore,
          items: items,
          display: (e) => e.$3 ? '${when(e.$2)} ✓' : when(e.$2),
        );
        if (picked == null) return;

        final path = '${dir.path}/$name';
        final fetched = picked.$3
            ? await sync.download(name: name, to: path)
            : await sync.downloadVersion(name: name, etag: picked.$1, to: path);
        if (fetched.missing) return Toast.show(l10n.dirEmpty);
        final bytes = await key.open(sealed: await File(path).readAsBytes());
        if (context.mounted) await BackupService.restoreData(context, bytes);
      } on SyncPasswordMismatch catch (e) {
        // Said as the card above says it: no error to report.
        Toast.show(syncFailureText(e) ?? l10n.syncPasswordMismatch);
      } catch (e, s) {
        if (context.mounted) _showLkcErr(e, s, libL10n.restore);
        Loggers.app.warning('Restore LK Cloud backup failed', e, s);
      } finally {
        await dir?.delete(recursive: true);
      }
    });
  }

  Future<WebdavEditOutcome?> _onTapWebdavSetting(
    BuildContext context, {
    String? initialError,
  }) => showWebdavSettingSheet(
    context,
    initialError: initialError,
    onEdited: () {
      if (mounted) _webdavEdited.value++;
    },
  );

  Future<bool> _ensureBakPwd(BuildContext context, {bool resync = true}) =>
      BackupPasswordActions.ensureBakPwd(
        context,
        resync: resync,
        onSaved: _reloadBakPwd,
        onDeleted: _reloadBakPwd,
      );
}
