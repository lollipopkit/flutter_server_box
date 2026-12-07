import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/sync/coordinator.dart';
import 'package:server_box/core/sync/failure.dart';
import 'package:server_box/core/sync/file_log.dart';
import 'package:server_box/core/sync/lkc_log.dart';
import 'package:server_box/core/sync/sync.dart';
import 'package:server_box/core/utils/app_auth.dart';

abstract final class BackupPasswordActions {
  static void showLkcErr(
    BuildContext context,
    Object e,
    StackTrace s,
    String operation,
  ) {
    final err = e is LkcSyncError ? e.exception : e;
    context.showErrSheet(
      err is LkcException ? err.text(libL10n) : err,
      s,
      operation,
    );
  }

  /// Shows why an initial sync failed, optionally offering a destructive
  /// remote reset when [onResetRemote] is provided and [error] is a key error.
  static Future<bool> showEnableFailure(
    BuildContext context,
    Object error, {
    Future<bool> Function()? onResetRemote,
  }) async {
    if (!context.mounted) return false;
    final canReset =
        (error is SyncPasswordMismatch || error is SyncKeyNotHere) &&
        onResetRemote != null;
    final wantReset = await context.showSheet<bool>(
      title: libL10n.fail,
      child: Text(syncFailureText(error) ?? '$error'),
      actions: [
        if (canReset)
          TextButton(
            onPressed: () => context.popSheet(true),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            child: Text(l10n.syncResetRemote),
          ),
        Btn.ok(onTap: () => context.popSheet(false)),
      ],
    );
    if (wantReset == true && context.mounted) {
      return await onResetRemote!();
    }
    return false;
  }

  static bool get _hasEnabledRemoteSync =>
      SyncDestination.current != SyncDestination.off;

  static Future<bool> deleteBakPwd(BuildContext context) async {
    if (_hasEnabledRemoteSync) {
      Toast.show(l10n.remoteBackupPasswordRequired);
      return false;
    }
    // In iCloud Keychain: gone from every device.
    if (await SecureStoreProps.bakPwd.inSyncedStore()) {
      if (!context.mounted) return false;
      final ok = await context.showSheet<bool>(
        title: libL10n.delete,
        child: Text(l10n.backupPasswordRemoveSynced),
        actions: Btnx.cancelRedOk,
      );
      if (ok != true) return false;
    }
    await SecureStoreProps.bakPwd.write(null);
    Toast.show(l10n.backupPasswordRemoved);
    return true;
  }

  static Future<bool> setBakPwd(
    BuildContext context, {
    String? hint,
    String? emptyMessage,
    bool resync = true,
    VoidCallback? onDeleted,
  }) async {
    final currentPwd = await SecureStoreProps.bakPwd.read();
    if (!context.mounted) return false;
    final controller = TextEditingController(text: currentPwd ?? '');
    final node = FocusNode();
    final result = await context.showSheet<bool>(
      title: l10n.backupPassword,
      // Both disposed by the tree. The focus node has the same problem the
      // controller does — the field holds it while the route animates out —
      // and here they were also disposed on two paths, so an early return had
      // to remember both.
      child: DisposeWith(
        notifiers: [controller, node],
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(hint ?? l10n.backupPasswordTip, style: UIs.textGrey),
            UIs.height13,
            Input(
              label: l10n.backupPassword,
              controller: controller,
              node: node,
              obscureText: true,
              onReveal: (currentPwd?.isNotEmpty ?? false)
                  ? AppAuth.confirm
                  : null,
              onSubmitted: (_) => context.popSheet(true),
            ),
          ],
        ),
      ),
      actions: [
        if (currentPwd?.isNotEmpty ?? false)
          TextButton(
            onPressed: () {
              context.popSheet();
              unawaited(
                deleteBakPwd(context).then((deleted) {
                  if (deleted) onDeleted?.call();
                }),
              );
            },
            child: Text(
              libL10n.delete,
              style: const TextStyle(color: Colors.red),
            ),
          ),
        ...Btnx.oks,
      ],
    );
    if (result != true) return false;

    final pwd = controller.text.trim();
    if (pwd.isEmpty) {
      Toast.show(emptyMessage ?? libL10n.empty);
      return false;
    }
    final previous = currentPwd;
    final hadMismatch = SyncCoordinator.hasPasswordMismatch;
    if (previous != pwd) {
      // First: the remotes' keys are still sealed with it, and a restart
      // before they are sealed again must still open them.
      await SyncKeyring.passwordChanged(previous);
      await SecureStoreProps.bakPwd.write(pwd);
    }
    if (resync && (previous != pwd || hadMismatch)) {
      // Sealed again now (or re-checked after confirming the same password);
      // the syncs then go on with it.
      unawaited(
        SyncKeyring.recheck().whenComplete(() {
          unawaited(lkcLog.sync());
          unawaited(fileLog.sync());
          // Not to upload (the backup is sealed to the key): to clear what the
          // last one said of the password.
          if (_hasEnabledRemoteSync) {
            bakSync.syncSoon(milliDelay: 0, throttleMilli: 0);
          }
        }),
      );
    }
    Toast.show(l10n.backupPasswordSet);
    return true;
  }

  static Future<bool> ensureBakPwd(
    BuildContext context, {
    bool resync = true,
    VoidCallback? onSaved,
    VoidCallback? onDeleted,
  }) async {
    final saved = await SecureStoreProps.bakPwd.read();
    if (saved != null && saved.isNotEmpty) return true;
    if (!context.mounted) return false;

    // Remote backups contain credentials and private keys, so encryption is
    // mandatory rather than an optional warning.
    final result = await context.showSheet<bool>(
      title: l10n.backupPassword,
      child: Text(l10n.remoteBackupPasswordRequired, style: UIs.textGrey),
      actions: [
        TextButton(
          onPressed: () => context.popSheet(false),
          child: Text(libL10n.cancel),
        ),
        TextButton(
          onPressed: () => context.popSheet(true),
          child: Text(libL10n.setting),
        ),
      ],
    );

    if (result == true && context.mounted) {
      final changed = await setBakPwd(
        context,
        hint: l10n.remoteBackupPasswordRequired,
        emptyMessage: l10n.remoteBackupPasswordRequired,
        resync: resync,
        onDeleted: onDeleted,
      );
      if (changed) onSaved?.call();
      return changed;
    }

    return false;
  }
}
