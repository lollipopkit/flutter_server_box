part of '../backup.dart';

extension _SyncDestUi on SyncDestination {
  String get name => switch (this) {
    SyncDestination.off => l10n.syncOff,
    SyncDestination.icloud => 'iCloud',
    SyncDestination.webdav => 'WebDAV',
    SyncDestination.lkc => 'LK Cloud',
  };

  IconData get icon => switch (this) {
    SyncDestination.off => Icons.sync_disabled,
    SyncDestination.icloud => Icons.cloud,
    SyncDestination.webdav => Icons.storage,
    SyncDestination.lkc => Icons.cloud_sync,
  };

  /// Which one of its kind: the server, the account.
  String? get note => switch (this) {
    SyncDestination.off || SyncDestination.icloud => null,
    SyncDestination.webdav => _webdavHostLabel(SyncRemotes.webdavUrl),
    SyncDestination.lkc => Lkc.client.user.value?.name ?? libL10n.lkcNotSignedIn,
  };
}

enum _SyncResetMode { local, remote }

String? _webdavHostLabel(String? url) {
  if (url == null || url.isEmpty) return null;
  final uri = Uri.tryParse(url);
  if (uri == null || uri.host.isEmpty) return url;
  final path = uri.path.replaceFirst(RegExp(r'/+$'), '');
  return path.isEmpty ? uri.host : '${uri.host}$path';
}

/// The sync group: where it goes and how that went, what it carries, and the
/// one-off copies to a file or the clipboard.
extension _SyncWidgets on _BackupPageState {
  List<Widget> get _syncGroups => [
    _buildSyncAutoGroup,
    _buildSyncContentGroup,
    _buildSyncManualGroup,
  ];

  Widget get _buildSyncAutoGroup {
    return ListenableBuilder(
      listenable: _destChanges,
      builder: (context, _) {
        final dest = SyncDestination.current;
        return SettingsGroupView(
          SettingsGroup(l10n.syncAuto, [
            SettingsRow(l10n.syncChannel, () => _buildDestPicker(dest)),
            if (dest != SyncDestination.off) ..._buildDestDetailRows(dest),
          ]),
        );
      },
    );
  }

  Widget get _buildSyncContentGroup {
    return SettingsGroupView(
      SettingsGroup(libL10n.content, [
        SettingsRow(l10n.backupPassword, () => _buildBakPwd),
        SettingsRow(l10n.syncedData, () => _buildSyncedData),
      ]),
    );
  }

  /// A file, the clipboard, and the remotes that are not the channel: one
  /// copy, either way, whatever syncs on its own.
  Widget get _buildSyncManualGroup {
    return ListenableBuilder(
      listenable: _manualChanges,
      builder: (context, _) {
        final channel = SyncDestination.current;
        return SettingsGroupView(
          SettingsGroup(libL10n.manual, [
            SettingsRow(
              libL10n.file,
              () => _manualRow(
                Icons.insert_drive_file_outlined,
                libL10n.file,
                onRestore: () => BackupService.restore(context, const FileBackupSource()),
                action: libL10n.export,
                onAction: () => BackupService.backup(context, const FileBackupSource(), ensurePassword: _ensureBakPwd),
              ),
            ),
            SettingsRow(
              libL10n.clipboard,
              () => _manualRow(
                Icons.content_paste,
                libL10n.clipboard,
                onRestore: () => BackupService.restore(context, const ClipboardBackupSource()),
                action: libL10n.copy,
                onAction: () => BackupService.backup(context, const ClipboardBackupSource(), ensurePassword: _ensureBakPwd),
              ),
            ),
            if (isICloudSupported && channel != SyncDestination.icloud)
              SettingsRow(
                SyncDestination.icloud.name,
                () => _manualRow(
                  SyncDestination.icloud.icon,
                  SyncDestination.icloud.name,
                  busy: remoteLoading.value,
                  onRestore: _onTapIcloudRestore,
                ),
              ),
            if (SyncRemotes.hasWebdav && channel != SyncDestination.webdav)
              SettingsRow(
                SyncDestination.webdav.name,
                () => _manualRow(
                  SyncDestination.webdav.icon,
                  SyncDestination.webdav.name,
                  subtitle: _webdavSubtitle,
                  onTap: () => _onTapWebdavSetting(context),
                  busy: remoteLoading.value,
                  onRestore: () => _onTapWebdavDl(context),
                  action: libL10n.backup,
                  onAction: () => _onTapWebdavUp(context),
                ),
              ),
            if (Lkc.enabled && Lkc.client.signedIn && channel != SyncDestination.lkc)
              SettingsRow(
                SyncDestination.lkc.name,
                () => _manualRow(
                  SyncDestination.lkc.icon,
                  SyncDestination.lkc.name,
                  busy: lkcLoading.value,
                  onRestore: () => _onTapLkcRestore(context),
                ),
              ),
          ]),
        );
      },
    );
  }

  Widget _buildDestPicker(SyncDestination dest) {
    final scheme = Theme.of(context).colorScheme;
    List<ContextMenuAction> actions() => [
      for (final d in SyncDestination.offered)
        ContextMenuAction(
          text: d.name,
          icon: d.icon,
          note: d.note,
          checked: d == dest,
          onTap: () => _selectDest(d),
        ),
    ];
    return ListTile(
      leading: Icon(
        dest.icon,
        color: dest == SyncDestination.off ? null : scheme.primary,
      ),
      title: Text(l10n.syncChannel),
      trailing: IconTheme.merge(
        key: _destAnchorKey,
        data: IconThemeData(color: scheme.onSurfaceVariant),
        child: ContextMenuButton.value(
          Text(
            dest.name,
            style: dest == SyncDestination.off
                ? UIs.text15.copyWith(color: UIs.textGrey.color)
                : UIs.text15,
          ),
        ),
      ),
      onTap: () {
        final anchor = _destAnchorKey.currentContext ?? context;
        showContextMenu(
          anchor,
          actions(),
          at: contextMenuAnchorBelow(anchor),
        );
      },
    );
  }

  List<SettingsRow> _buildDestDetailRows(SyncDestination dest) {
    final loading = dest == SyncDestination.lkc ? lkcLoading : remoteLoading;
    return [
      SettingsRow(l10n.syncNow, () => _buildSyncStatus(dest)),
      if (dest == SyncDestination.webdav)
        SettingsRow(
          libL10n.server,
          () => ListTile(
            leading: const Icon(Icons.dns_outlined),
            title: Text(libL10n.server),
            subtitle: Text(
              _webdavSubtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: UIs.textGrey,
            ),
            trailing: const Icon(Icons.keyboard_arrow_right),
            onTap: () => _editWebdavAndResync(context),
          ),
        ),
      if (dest == SyncDestination.lkc) ...[
        SettingsRow(
          libL10n.lkcAccount,
          () => ListTile(
            leading: const Icon(Icons.account_circle_outlined),
            title: Text(libL10n.lkcAccount),
            subtitle: Text(SyncDestination.lkc.note ?? '', style: UIs.textGrey),
            trailing: const Icon(Icons.keyboard_arrow_right),
            onTap: () => LkcAccountPage.route.go(context, LkcPageArgs(Lkc.client)),
          ),
        ),
        SettingsRow(
          l10n.syncKeyRotate,
          () => ListTile(
            leading: const Icon(Icons.key_outlined),
            title: Text(l10n.syncKeyRotate),
            trailing: const Icon(Icons.keyboard_arrow_right),
            onTap: () => _onTapRotateSyncKey(context),
          ),
        ),
      ],
      SettingsRow(
        libL10n.restore,
        () => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
          child: ListenableBuilder(
            listenable: Listenable.merge([loading, _syncing]),
            builder: (context, _) {
              if (loading.value || _syncing.value) {
                return const Align(
                  alignment: Alignment.centerRight,
                  child: SizedLoading.small,
                );
              }
              final scheme = Theme.of(context).colorScheme;
              return SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 7,
                  runSpacing: 4,
                  children: [
                    TextButton(
                      onPressed: () => _onTapResetSync(dest),
                      style: TextButton.styleFrom(
                        foregroundColor: scheme.error,
                        visualDensity: VisualDensity.compact,
                      ),
                      child: Text(libL10n.reset),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextButton(
                          onPressed: () => _onTapDestRestore(dest),
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                          ),
                          child: Text(libL10n.restore),
                        ),
                        if (dest == SyncDestination.webdav) ...[
                          UIs.width7,
                          FilledButton.tonal(
                            onPressed: () => _onTapWebdavUp(context),
                            child: Text(libL10n.backup),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    ];
  }

  /// How the last sync went, and when; the one thing to do about it where
  /// there is one (the password).
  Widget _buildSyncStatus(SyncDestination dest) {
    return ValueListenableBuilder<SyncStatus>(
      valueListenable: _syncStatus,
      builder: (context, status, _) {
        return FutureBuilder<bool>(
          future: dest == SyncDestination.icloud ? _icloudConflict : null,
          builder: (context, icloudStatus) {
            final scheme = Theme.of(context).colorScheme;
            final at = status.lastSyncAt;
            final last = at == null
                ? null
                : l10n.syncLastAt(
                    DateTime.fromMillisecondsSinceEpoch(at).ymdhms(),
                  );
            final isRunning = status is SyncStatusRunning;
            final (icon, color, title, detail, onTap) = switch (status) {
              SyncStatusRunning() => (
                Icons.sync,
                scheme.primary,
                l10n.syncStateRunning,
                last,
                null,
              ),
              SyncStatusPasswordMismatch() => (
                Icons.key_off,
                scheme.error,
                l10n.syncStatePassword,
                l10n.syncPasswordMismatch,
                () => _onTapSetBakPwd(context),
              ),
              SyncStatusRemoteTooNew() => (
                Icons.system_update,
                Colors.orange,
                l10n.syncStateUpdate,
                l10n.syncRemoteTooNew,
                null,
              ),
              SyncStatusFailed(:final error) => (
                Icons.warning_rounded,
                Colors.orange,
                l10n.syncStateFailed,
                syncFailureText(error) ?? '$error',
                dest == SyncDestination.webdav
                    ? () => _editWebdavAndResync(
                        context,
                        initialError: syncFailureText(error) ?? '$error',
                      )
                    : null,
              ),
              SyncStatusDone() when icloudStatus.data ?? false => (
                Icons.warning_rounded,
                Colors.orange,
                l10n.icloudBackupStateConflict,
                last,
                null,
              ),
              SyncStatusDone() => (
                Icons.check_circle,
                Colors.green,
                l10n.syncDone,
                last,
                null,
              ),
              SyncStatusIdle() when icloudStatus.data ?? false => (
                Icons.warning_rounded,
                Colors.orange,
                l10n.icloudBackupStateConflict,
                last,
                null,
              ),
              SyncStatusIdle() => (
                Icons.sync,
                scheme.onSurfaceVariant,
                l10n.syncNow,
                null,
                _syncNow,
              ),
            };
            return ListTile(
              leading: Icon(icon, color: color),
              title: Text(title),
              subtitle: detail == null ? null : Text(detail, style: UIs.textGrey),
              onTap: onTap,
              trailing: isRunning
                  ? SizedLoading.small
                  : IconButton(
                      onPressed: _syncNow,
                      icon: const Icon(Icons.sync),
                      tooltip: l10n.syncNow,
                    ),
            );
          },
        );
      },
    );
  }

  /// What the sync carries, switched in a sheet.
  Widget get _buildSyncedData {
    return ListTile(
      leading: const Icon(Icons.tune),
      title: Text(l10n.syncedData),
      trailing: const Icon(Icons.keyboard_arrow_right),
      onTap: () => showRowsSheet<void>(
        context,
        title: l10n.syncedData,
        rows: (_) => [
          for (final c in SyncCategory.values)
            if (c == SyncCategory.passphrases)
              Stores.setting.rememberKeyPassphrase.listenable().listenVal(
                (remember) => remember ? _syncCategoryTile(c) : UIs.placeholder,
              )
            else
              _syncCategoryTile(c),
        ],
      ),
    );
  }

  (IconData, String) _category(SyncCategory c) => switch (c) {
    SyncCategory.settings => (Icons.settings, libL10n.setting),
    SyncCategory.ai => (Icons.auto_awesome, libL10n.ai),
    SyncCategory.secrets => (Icons.password, l10n.syncSecrets),
    SyncCategory.passphrases => (Icons.key, l10n.keyPassphrases),
    SyncCategory.files => (Icons.folder, l10n.syncFiles),
    SyncCategory.benchmarks => (Icons.speed, l10n.benchmark),
  };

  Widget _syncCategoryTile(SyncCategory c) {
    final (icon, label) = _category(c);
    return ListTile(
      leading: Icon(icon),
      title: Text(label),
      trailing: StoreSwitch(prop: c.pref),
    );
  }

  Widget _manualRow(
    IconData icon,
    String title, {
    String? subtitle,
    VoidCallback? onTap,
    required VoidCallback onRestore,
    String? action,
    VoidCallback? onAction,
    bool busy = false,
  }) {
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: subtitle == null || subtitle.isEmpty
          ? null
          : Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: UIs.textGrey,
            ),
      onTap: busy ? null : onTap,
      trailing: busy
          ? SizedLoading.small
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextButton(onPressed: onRestore, child: Text(libL10n.restore)),
                if (action != null && onAction != null) TextButton(onPressed: onAction, child: Text(action)),
              ],
            ),
    );
  }
}

extension _SyncActions on _BackupPageState {
  /// [to] on in place of the one on now, once it synced: a destination that
  /// cannot be reached, or whose key the password here does not open, is not
  /// switched to. Switching between two asks first.
  Future<void> _selectDest(SyncDestination to) async {
    if (_selectingDest) return;
    _selectingDest = true;
    try {
      await _switchDest(to);
    } finally {
      _selectingDest = false;
    }
  }

  Future<void> _switchDest(SyncDestination to) async {
    final from = SyncDestination.current;
    if (to == from) return;
    if (from != SyncDestination.off && to != SyncDestination.off) {
      final ok = await context.showSheet<bool>(
        title: l10n.switchTo(to.name),
        child: Text(l10n.syncSwitchBody(from.name)),
        actions: Btnx.cancelOk,
      );
      if (ok != true || !mounted) return;
    }
    if (to != SyncDestination.off && !await _enable(to)) return;
    // The page may be gone; the choice stands.
    if (to == SyncDestination.off) {
      SyncCoordinator.clearFailures();
    }
    for (final d in SyncDestination.offered) {
      final p = d.pref;
      if (p != null && d != to) await p.set(false);
    }
    await to.pref?.set(true);
  }

  /// Synced once with [to], as the first sync there.
  Future<bool> _enable(SyncDestination to) async {
    if (!await _ensureBakPwd(context)) return false;
    if (!mounted) return false;
    switch (to) {
      case SyncDestination.off:
        return true;
      case SyncDestination.icloud:
        _syncing.value = true;
        final SyncEnableResult result;
        try {
          result = await SyncCoordinator.enableDestination(SyncDestination.icloud);
        } finally {
          if (mounted) _syncing.value = false;
        }
        _refreshIcloudStatus();
        return switch (result) {
          SyncEnableOk() => true,
          SyncEnablePasswordMismatch(:final error) => _showEnableFailure(
            error,
            onResetRemote: () =>
                _confirmAndResetRemoteSync(SyncDestination.icloud, enabling: true),
          ),
          SyncEnableRemoteTooNew(:final error) ||
          SyncEnableFailed(:final error) => _showEnableFailure(error),
          SyncEnableNotWritten() => false,
        };
      case SyncDestination.webdav:
        if (!SyncRemotes.hasWebdav) {
          final outcome = await _onTapWebdavSetting(context);
          if (!mounted || outcome != WebdavEditOutcome.saved || !SyncRemotes.hasWebdav) {
            return false;
          }
        }
        while (mounted && SyncRemotes.hasWebdav) {
          remoteLoading.value = true;
          final SyncEnableResult result;
          try {
            result = await SyncCoordinator.enableDestination(SyncDestination.webdav);
          } finally {
            if (mounted) remoteLoading.value = false;
          }
          switch (result) {
            case SyncEnableOk():
              return true;
            case SyncEnablePasswordMismatch(:final error):
              return _showEnableFailure(
                error,
                onResetRemote: () =>
                    _confirmAndResetRemoteSync(SyncDestination.webdav, enabling: true),
              );
            case SyncEnableRemoteTooNew(:final error):
              return _showEnableFailure(error);
            case SyncEnableNotWritten():
              return false;
            case SyncEnableFailed(:final error, :final stackTrace):
              if (stackTrace != null) {
                Loggers.app.warning('Enable WebDAV sync failed', error, stackTrace);
              }
              if (!mounted) return false;
              final errText = syncFailureText(error) ?? '$error';
              final edit = await context.showSheet<bool>(
                title: l10n.syncStateFailed,
                child: Text(errText),
                actions: [
                  TextButton(
                    onPressed: () => context.popSheet(false),
                    child: Text(libL10n.close),
                  ),
                  FilledButton.tonal(
                    onPressed: () => context.popSheet(true),
                    child: Text(libL10n.edit),
                  ),
                ],
              );
              if (edit != true || !mounted) return false;
              final outcome = await _onTapWebdavSetting(context, initialError: errText);
              if (outcome != WebdavEditOutcome.saved) return false;
          }
        }
        return false;
      case SyncDestination.lkc:
        if (!Lkc.client.signedIn) {
          unawaited(LkcAccountPage.route.go(context, LkcPageArgs(Lkc.client)));
          return false;
        }
        final ok = await lkcOps.run('enable-sync', () async {
          final result = await SyncCoordinator.enableDestination(SyncDestination.lkc);
          switch (result) {
            case SyncEnableOk():
              return true;
            case SyncEnableNotWritten():
              Toast.show(libL10n.fail);
              return false;
            case SyncEnablePasswordMismatch(:final error):
              return _showEnableFailure(
                error,
                onResetRemote: () => _confirmAndResetRemoteSync(
                  SyncDestination.lkc,
                  enabling: true,
                  inLkcOp: true,
                ),
              );
            case SyncEnableRemoteTooNew(:final error):
              return _showEnableFailure(error);
            case SyncEnableFailed(:final error, :final stackTrace):
              if (stackTrace != null) {
                if (mounted) _showLkcErr(error, stackTrace, libL10n.sync);
                return false;
              }
              return _showEnableFailure(error);
          }
        });
        return ok == true;
    }
  }

  String get _webdavSubtitle => [SyncRemotes.webdavUrl, SyncRemotes.webdavUser].nonNulls.join(' · ');

  Future<void> _editWebdavAndResync(
    BuildContext context, {
    String? initialError,
  }) async {
    final outcome = await _onTapWebdavSetting(context, initialError: initialError);
    if (mounted &&
        outcome == WebdavEditOutcome.saved &&
        SyncDestination.current == SyncDestination.webdav) {
      unawaited(_syncNow());
    }
  }

  /// The backup and the log, now; what went wrong is the status line's.
  Future<void> _syncNow() async {
    if (_syncing.value) return;
    _syncing.value = true;
    try {
      await SyncCoordinator.syncNow();
    } catch (e, s) {
      Loggers.app.warning('Sync now', e, s);
    } finally {
      if (mounted) _syncing.value = false;
      _refreshIcloudStatus();
    }
  }

  Future<bool> _blockResetIfReadsAhead() async {
    if (!SchemaVersion.readsAhead) return false;
    if (mounted) {
      await context.showSheet<void>(
        title: l10n.syncStateUpdate,
        child: Text(l10n.syncRemoteTooNew),
        actions: Btnx.oks,
      );
    }
    return true;
  }

  Future<void> _onTapResetSync(SyncDestination dest) async {
    if (dest == SyncDestination.off || _syncing.value) return;
    if (await _blockResetIfReadsAhead()) return;
    if (!mounted) return;
    final scheme = Theme.of(context).colorScheme;
    final mode = await showRowsSheet<_SyncResetMode>(
      context,
      title: l10n.syncReset,
      rows: (ctx) => [
        ListTile(
          leading: const Icon(Icons.restart_alt),
          title: Text(l10n.syncResetLocal),
          subtitle: Text(l10n.syncResetLocalTip(dest.name), style: UIs.textGrey),
          onTap: () => Navigator.of(ctx).pop(_SyncResetMode.local),
        ),
        ListTile(
          leading: Icon(Icons.delete_forever_outlined, color: scheme.error),
          title: Text(l10n.syncResetRemote, style: TextStyle(color: scheme.error)),
          subtitle: Text(l10n.syncResetRemoteTip(dest.name), style: UIs.textGrey),
          onTap: () => Navigator.of(ctx).pop(_SyncResetMode.remote),
        ),
      ],
    );
    if (!mounted || mode == null) return;
    switch (mode) {
      case _SyncResetMode.local:
        await _resetLocalSync(dest);
      case _SyncResetMode.remote:
        await _confirmAndResetRemoteSync(dest);
    }
  }

  /// Clears local sync state for [dest] and re-syncs without modifying cloud data.
  Future<void> _resetLocalSync(SyncDestination dest) async {
    if (dest == SyncDestination.off || _syncing.value) return;
    if (await _blockResetIfReadsAhead()) return;
    if (!mounted) return;
    Future<void> run() async {
      _syncing.value = true;
      try {
        await bakSync.runPaused(() async {
          await BakSyncer.forgetCheckpoint();
          bakSync.lastFailure.value = null;
          switch (dest) {
            case SyncDestination.lkc:
              LkcSyncPrefs.storage.clearCache();
              await lkcLog.resetLocal();
            case SyncDestination.icloud:
              await fileLog.resetLocal(rs: icloud);
            case SyncDestination.webdav:
              await fileLog.resetLocal(rs: SyncRemotes.webdav);
            case SyncDestination.off:
              return;
          }
        });
        await bakSync.sync(throttleMilli: 0);
        await Future.wait([lkcLog.sync(), fileLog.sync()]);
        final failed = bakSync.lastFailure.value != null ||
            switch (dest) {
              SyncDestination.lkc => lkcLog.lastFailure.value != null,
              SyncDestination.icloud || SyncDestination.webdav => fileLog.lastFailure.value != null,
              SyncDestination.off => false,
            };
        if (!failed) Toast.success(libL10n.success);
      } catch (e, s) {
        Loggers.app.warning('Reset local sync failed', e, s);
        if (mounted) {
          dest == SyncDestination.lkc
              ? _showLkcErr(e, s, l10n.syncResetLocal)
              : context.showErrSheet(syncFailureText(e) ?? e, s, l10n.syncResetLocal);
        }
      } finally {
        if (mounted) _syncing.value = false;
        _refreshIcloudStatus();
      }
    }

    if (dest == SyncDestination.lkc) {
      await lkcOps.run('reset-local', run);
    } else {
      remoteLoading.value = true;
      try {
        await run();
      } finally {
        if (mounted) remoteLoading.value = false;
      }
    }
  }

  /// Confirms and wipes remote sync data & key for [dest], then re-uploads from
  /// this device. Returns true when reset and initial upload succeeded.
  Future<bool> _confirmAndResetRemoteSync(
    SyncDestination dest, {
    bool enabling = false,
    bool inLkcOp = false,
  }) async {
    if (dest == SyncDestination.off) return false;
    if (await _blockResetIfReadsAhead()) return false;
    if (!mounted) return false;
    final confirmed = await context.showSheet<bool>(
      title: l10n.syncResetRemote,
      child: Text(l10n.syncResetRemoteConfirm(dest.name)),
      actions: Btnx.cancelRedOk,
    );
    if (confirmed != true || !mounted) return false;
    if (!await _ensureBakPwd(context, resync: false) || !mounted) return false;

    Future<bool> reportFailure(Object? err) async {
      final msg = err == null ? libL10n.fail : (syncFailureText(err) ?? '$err');
      if (enabling && mounted) {
        await context.showSheet<void>(
          title: l10n.syncResetRemote,
          child: Text(msg),
          actions: Btnx.oks,
        );
      } else {
        Toast.show(msg);
      }
      return false;
    }

    Future<bool> run() async {
      _syncing.value = true;
      try {
        switch (dest) {
          case SyncDestination.lkc:
            await bakSync.runPaused(() async {
              await lkcLog.resetRemote();
              LkcSyncPrefs.storage.clearCache();
              await BakSyncer.forgetCheckpoint();
              bakSync.lastFailure.value = null;
            });
            await lkcLog.syncAndCompact(force: true);
            await bakSync.sync(rs: LkcSyncPrefs.storage, throttleMilli: 0);
            final err = bakSync.lastFailure.value ?? lkcLog.lastFailure.value;
            if (err != null) return await reportFailure(err);
            if (enabling && LkcSyncPrefs.storage.writtenTag(Miscs.bakFileName) == null) {
              return await reportFailure(null);
            }
            Toast.success(libL10n.success);
            return true;
          case SyncDestination.icloud:
          case SyncDestination.webdav:
            final RemoteStorage<Object?> rs =
                dest == SyncDestination.icloud ? icloud : SyncRemotes.webdav;
            await bakSync.runPaused(() async {
              await _deleteSyncedBackupFiles(rs);
              await fileLog.resetRemote(rs);
              await BakSyncer.forgetCheckpoint();
              bakSync.lastFailure.value = null;
            });
            await bakSync.sync(rs: rs, throttleMilli: 0);
            if (bakSync.lastFailure.value != null) {
              return await reportFailure(bakSync.lastFailure.value);
            }
            await fileLog.syncAndCompact(rs: rs);
            final err = bakSync.lastFailure.value ?? (!enabling ? fileLog.lastFailure.value : null);
            if (err != null) return await reportFailure(err);
            Toast.success(libL10n.success);
            return true;
          case SyncDestination.off:
            return false;
        }
      } catch (e, s) {
        Loggers.app.warning('Reset remote sync failed', e, s);
        if (mounted) {
          dest == SyncDestination.lkc
              ? _showLkcErr(e, s, l10n.syncResetRemote)
              : context.showErrSheet(syncFailureText(e) ?? e, s, l10n.syncResetRemote);
        }
        return false;
      } finally {
        if (mounted) _syncing.value = false;
        _refreshIcloudStatus();
      }
    }

    if (dest == SyncDestination.lkc) {
      if (inLkcOp) return await run();
      return (await lkcOps.run('reset-remote', run)) == true;
    }
    remoteLoading.value = true;
    try {
      return await run();
    } finally {
      if (mounted) remoteLoading.value = false;
    }
  }

  /// Removes only auto-synced backup files (never dated manual WebDAV backups).
  /// Uses a single [RemoteStorage.list] call so network/auth failures abort the
  /// reset rather than silently skipping deletion as `exists()` would.
  Future<void> _deleteSyncedBackupFiles(RemoteStorage<Object?> rs) async {
    final targets = {Paths.bakName, ...Miscs.legacyBakFileNames};
    final Set<String> existing;
    try {
      existing = switch (rs) {
        final ICloud ic => {
          for (final f in await ic.list())
            if (!f.isDirectory) f.relativePath,
        },
        _ => {
          for (final item in await rs.list())
            if (item is String) item,
        },
      };
    } catch (e) {
      final status = switch (e) {
        WebdavException(:final statusCode) => statusCode,
        DioException(:final response) => response?.statusCode,
        _ => null,
      };
      if (status == 404) return;
      rethrow;
    }
    for (final name in targets) {
      if (!existing.contains(name)) continue;
      try {
        await rs.delete(name);
      } catch (e) {
        final status = switch (e) {
          WebdavException(:final statusCode) => statusCode,
          DioException(:final response) => response?.statusCode,
          _ => null,
        };
        if (status == 404) continue;
        rethrow;
      }
    }
  }

  Future<void> _onTapDestRestore(SyncDestination dest) => switch (dest) {
    SyncDestination.off => Future.value(),
    SyncDestination.icloud => _onTapIcloudRestore(),
    SyncDestination.webdav => _onTapWebdavDl(context),
    SyncDestination.lkc => _onTapLkcRestore(context),
  };

  /// The backup iCloud holds, as it is.
  Future<void> _onTapIcloudRestore() async {
    remoteLoading.value = true;
    Directory? dir;
    try {
      if (!await icloud.exists(Paths.bakName)) return Toast.show(l10n.dirEmpty);
      dir = await Directory.systemTemp.createTemp('sb-icloud-restore-');
      final path = '${dir.path}/${Paths.bakName}';
      await icloud.download(relativePath: Paths.bakName, localPath: path);
      final bytes = await File(path).readAsBytes();
      if (mounted) await BackupService.restoreData(context, bytes);
    } catch (e, s) {
      if (mounted) context.showErrSheet(e, s, libL10n.restore);
      Loggers.app.warning('Restore iCloud backup failed', e, s);
    } finally {
      await dir?.delete(recursive: true);
      if (mounted) remoteLoading.value = false;
    }
  }
}
