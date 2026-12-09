import 'dart:convert';

import 'package:fl_lib/fl_lib.dart';
import 'package:fl_lib/theme.dart' show ThemeRestoreReport;
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/diag.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/sync/backup_restore.dart';
import 'package:server_box/core/utils/app_auth.dart';
import 'package:server_box/data/model/app/bak/backup.dart';
import 'package:server_box/data/model/app/bak/backup2.dart';
import 'package:server_box/data/model/app/bak/backup_reader.dart';
import 'package:server_box/view/page/backup/source.dart';

/// Coordinates backup and restore operations with their UI feedback.
class BackupService {
  /// Creates a backup sealed with the backup password and writes it to
  /// [source]; [ensurePassword] asks for one when none is set.
  static Future<void> backup(
    BuildContext context,
    BackupSource source, {
    required Future<bool> Function(BuildContext) ensurePassword,
  }) async {
    if (!await AppAuth.confirm()) return;
    if (!context.mounted) return;
    final kind = source.diagKind;
    try {
      if (!await ensurePassword(context)) return;
      final password = await SecureStoreProps.bakPwd.read();
      if (password == null || password.isEmpty) {
        Toast.show(l10n.backupPasswordRequired);
        return;
      }
      if (!context.mounted) return;
      Diag.crumb(SbDiag.backup, 'save', data: {'to': kind});

      final path = await BackupArchive.backup(null, SealWithPassword(password));
      await source.saveContent(path);

      if (source.toastsOnSave) {
        Toast.success(libL10n.success);
      }
    } catch (e, s) {
      Diag.crumb(
        SbDiag.backup,
        'save failed',
        level: DiagLevel.warning,
        data: {'to': kind},
      );
      if (context.mounted) {
        context.showErrSheet(e, s, libL10n.backup);
      }
    }
  }

  /// Reads and restores a backup from [source].
  static Future<void> restore(BuildContext context, BackupSource source) async {
    final data = await source.getContent();
    if (data == null) {
      if (source.toastsOnEmpty) {
        Toast.show(libL10n.empty);
      }
      return;
    }

    if (context.mounted) {
      await restoreData(context, data);
    }
  }

  /// [restoreData] for text: a paste, or the import dialog.
  static Future<void> restoreFromText(BuildContext context, String text) =>
      restoreData(context, utf8.encode(text));

  /// Decodes [data], prompting for a password when it is encrypted.
  ///
  /// The saved password is tried first, and a wrong one asks for another
  /// without saying so: it is only out of date. A typed one that is wrong asks
  /// whether to try again.
  static Future<void> restoreData(BuildContext context, List<int> data) async {
    // A synced backup, sealed to a sync key this device keeps.
    if (SyncKeyring.sealedToKey(Uint8List.fromList(data))) {
      final (plain, err) = await context.showLoadingSheet(
        fn: () => SyncKeyring.openKept(Uint8List.fromList(data)),
      );
      if (plain == null || err != null || !context.mounted) return;
      await _open(context, plain, null);
      return;
    }
    // TODO: remove once legacy plain exports (`srvbox_bak_v4.json`, no longer
    // written) and pastes of them are gone.
    if (!AgeCryptor.isEncrypted(data)) {
      await _open(context, data, null);
      return;
    }

    final saved = await SecureStoreProps.bakPwd.read();
    if (!context.mounted) return;
    if (saved != null && saved.isNotEmpty) {
      if (await _open(context, data, saved) != _Opened.wrongPassword) return;
    }

    while (context.mounted) {
      final password = await _showPasswordDialog(
        context,
        title: libL10n.pwd,
        hint: l10n.backupEncrypted,
      );
      if (password == null || !context.mounted) return;
      if (await _open(context, data, password) != _Opened.wrongPassword) return;
      if (!context.mounted || !await _askRetry(context)) return;
    }
  }

  /// Opens [data] with [password], then confirms and restores it.
  ///
  /// A failure is reported once, by the loading dialog; a wrong password is
  /// an answer instead, left to [restoreData].
  static Future<_Opened> _open(
    BuildContext context,
    List<int> data,
    String? password,
  ) async {
    final (opened, err) = await context.showLoadingSheet(
      // A slow device takes its time over the key derivation.
      timeout: null,
      fn: () async {
        try {
          return (backup: await _decode(data, password), wrongPassword: false);
        } on WrongPasswordException {
          return (backup: null, wrongPassword: true);
        }
      },
    );
    if (err != null || opened == null) return _Opened.failed;
    if (opened.wrongPassword) return _Opened.wrongPassword;
    final backup = opened.backup;
    if (!context.mounted) return _Opened.failed;
    if (backup == null) {
      context.showErrSheet('${libL10n.empty}: ${libL10n.backup}', null, libL10n.restore);
      return _Opened.failed;
    }
    await _confirmAndRestore(context, backup);
    return _Opened.restored;
  }

  /// Asks whether to try another password after a wrong one.
  static Future<bool> _askRetry(BuildContext context) async {
    final retry = await context.showSheet<bool>(
      title: l10n.backupPasswordWrong,
      actions: [
        TextButton(
          onPressed: () => context.popSheet(false),
          child: Text(libL10n.cancel),
        ),
        TextButton(
          onPressed: () => context.popSheet(true),
          child: Text(libL10n.retry),
        ),
      ],
    );
    return retry == true;
  }

  /// Confirm and execute restore operation
  static Future<void> _confirmAndRestore(
    BuildContext context,
    (Object, String) backup,
  ) async {
    if (!context.mounted) return;
    // Its own handle: the page may be gone when the restore ends, and only
    // this is to close — not what was raised over it meanwhile, nor the sheet
    // it may be a page of.
    VoidCallback? close;
    await context.showSheet(
      title: libL10n.restore,
      onShown: (c) => close = c,
      child: Text(
        libL10n.askContinue(
          '${libL10n.restore} ${libL10n.backup}(${backup.$2})',
        ),
      ),
      actions: [
        Btn.cancel(),
        Btn.ok(
          onTap: () async {
            try {
              final payload = backup.$1;
              ThemeRestoreReport? themes;
              switch (payload) {
                case final BackupV2 v2:
                  themes = await v2.restoreStores(force: true);
                case final BackupV1 v1:
                  await v1.merge(force: true);
                default:
                  throw UnsupportedError(
                    'Unsupported backup payload: ${payload.runtimeType}',
                  );
              }
              close?.call();
              // Said once the restore is done, not as a failure of it: the
              // rest of the backup is in place, and these can be installed
              // again by hand.
              if (themes != null && themes.failed.isNotEmpty) {
                Toast.show(
                  l10n.backupThemesNotRestored,
                  body: themes.failed.join(', '),
                  duration: const Duration(seconds: 8),
                  level: ToastLevel.warn,
                );
              }
            } catch (e, s) {
              close?.call();
              if (context.mounted) context.showErrSheet(e, s, libL10n.restore);
            }
          },
        ),
      ],
    );
  }

  /// Decrypted in rage's isolate, decoded in a worker: neither on this one.
  static Future<(Object, String)?> _decode(
    List<int> data,
    String? password,
  ) async {
    final plain = await BackupV2.unlock(data, password);
    return compute(BackupReader.fromBytes, plain);
  }

  /// Prompts for the backup password.
  static Future<String?> _showPasswordDialog(
    BuildContext context, {
    String? initial,
    String? title,
    String? hint,
  }) async {
    final controller = TextEditingController(text: initial ?? '');
    final result = await context.showSheet<String>(
      title: title ?? libL10n.pwd,
      // Disposed by the tree: this future completes on the pop, and the
      // field is still there while the route animates out.
      child: DisposeWith(
        notifiers: [controller],
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(hint ?? l10n.backupPasswordTip, style: UIs.textGrey),
            UIs.height13,
            Input(
              label: l10n.backupPassword,
              controller: controller,
              obscureText: true,
              onSubmitted: (_) => context.popSheet(controller.text),
            ),
          ],
        ),
      ),
      actions: [
        Btn.cancel(),
        TextButton(
          onPressed: () => context.popSheet(controller.text),
          child: Text(libL10n.ok),
        ),
      ],
    );
    return result;
  }
}

/// What [BackupService._open] came to.
enum _Opened { restored, wrongPassword, failed }
