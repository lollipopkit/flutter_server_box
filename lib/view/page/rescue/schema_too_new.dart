import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/store/db_rescue.dart';
import 'package:server_box/data/store/schema.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/rescue/scaffold.dart';

final class _SchemaTooNewState {
  const _SchemaTooNewState({
    this.wipeStarted = false,
    this.wipedOk = false,
    this.busy = false,
  });

  /// True once the wipe has been *attempted*, which is what makes the export
  /// controls meaningless: `DbRescue.wipe` closes the connection before it
  /// deletes anything, so there is nothing left to read either way.
  final bool wipeStarted;

  /// True once it also succeeded.
  ///
  /// Separate from [wipeStarted] because the two answers differ, and the
  /// difference is the whole message: a delete that failed leaves a database on
  /// disk that this build still cannot open. Telling that user their data is
  /// gone is wrong in both directions — it is not gone, and the app is not
  /// usable.
  final bool wipedOk;

  final bool busy;

  _SchemaTooNewState copyWith({
    bool? wipeStarted,
    bool? wipedOk,
    bool? busy,
  }) => _SchemaTooNewState(
    wipeStarted: wipeStarted ?? this.wipeStarted,
    wipedOk: wipedOk ?? this.wipedOk,
    busy: busy ?? this.busy,
  );
}

final _schemaTooNewProvider =
    NotifierProvider.autoDispose<_SchemaTooNewNotifier, _SchemaTooNewState>(
      _SchemaTooNewNotifier.new,
    );

final class _SchemaTooNewNotifier extends Notifier<_SchemaTooNewState> {
  @override
  _SchemaTooNewState build() => const _SchemaTooNewState();

  void setBusy(bool busy) => state = state.copyWith(busy: busy);

  void startWipe() => state = state.copyWith(busy: true, wipeStarted: true);

  void markWipedOk() => state = state.copyWith(wipedOk: true);
}

/// The whole app, when the stored data was written by a newer build.
///
/// `SchemaVersion.migrate` refuses that data — see [SchemaTooNewException] for
/// why — and the refusal used to happen inside `_initApp`, before `runApp`. The
/// zone handler logged it and the launch simply stopped: no window, no message,
/// nothing on screen at all. From the outside that is indistinguishable from a
/// crash, and the one thing the user needed to know — *their data is intact,
/// reinstall the newer build* — was in a file on the device.
///
/// So this replaces the app for that launch. It states the versions, says the
/// data has not been touched, and offers the two things somebody who cannot go
/// back to the newer build actually needs: a copy of the data, and a way to
/// start over.
///
/// Deliberately thin. It runs on a half-initialised app — the database is open
/// because `Stores.init` succeeded, and nothing after `_migrateStorage` ran — so it
/// touches the database only through [DbRescue] and reads no store, no provider
/// and no setting.
class SchemaTooNewPage extends StatelessWidget {
  const SchemaTooNewPage({super.key, required this.err});

  final SchemaTooNewException err;

  @override
  Widget build(BuildContext context) {
    // Self-contained scope because [RescueApp] runs without the app's root
    // ProviderScope.
    return ProviderScope(child: _SchemaTooNewBody(err: err));
  }
}

class _SchemaTooNewBody extends ConsumerWidget {
  const _SchemaTooNewBody({required this.err});

  final SchemaTooNewException err;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final state = ref.watch(_schemaTooNewProvider);
    return RescueScaffold(
      children: state.wipeStarted
          ? _doneBody(context, l10n, state)
          : _explainBody(context, ref, l10n, state),
    );
  }

  List<Widget> _explainBody(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    _SchemaTooNewState state,
  ) => [
    RescueHeader(
      icon: Icons.history_toggle_off,
      title: l10n.schemaTooNewTitle,
    ),
    UIs.height13,
    Text(
      l10n.schemaTooNewBody(err.stored, err.supported),
      style: UIs.textGrey,
      textAlign: TextAlign.center,
    ),
    UIs.height13,
    // The way out that costs nothing, stated first and as the plain answer.
    // Everything under it is for somebody who cannot take it.
    Text(
      l10n.schemaTooNewReinstall,
      textAlign: TextAlign.center,
    ),
    UIs.height13,
    const Divider(),
    UIs.height13,
    // The copy is off the UI isolate so this can actually turn. Without it the
    // screen is three greyed-out buttons and no motion for however long tens of
    // megabytes take, which reads as the app having hung — the thing the
    // isolate was added to prevent.
    if (state.busy) ...[
      const LinearProgressIndicator(),
      UIs.height13,
    ],
    FilledButton.icon(
      onPressed: state.busy ? null : () => _onExport(context, ref),
      icon: const Icon(Icons.lock_outline),
      label: Text(libL10n.backup),
    ),
    UIs.height13,
    Btn.row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      onTap: state.busy ? null : () => _onWipe(context, ref),
      icon: Icon(
        Icons.delete_outline,
        size: 18,
        color: Theme.of(context).colorScheme.error,
      ),
      text: l10n.schemaTooNewWipe,
      textStyle: TextStyle(color: Theme.of(context).colorScheme.error),
    ),
  ];

  List<Widget> _doneBody(
    BuildContext context,
    AppLocalizations l10n,
    _SchemaTooNewState state,
  ) => [
    Icon(
      state.wipedOk ? Icons.check_circle_outline : Icons.error_outline,
      size: 57,
      color: state.wipedOk ? null : Theme.of(context).colorScheme.error,
    ),
    UIs.height13,
    Text(
      state.wipedOk ? l10n.schemaTooNewWipeDone : l10n.schemaTooNewWipeFailed,
      style: const TextStyle(fontSize: 17),
      textAlign: TextAlign.center,
    ),
    UIs.height13,
    // A button, not just the sentence above it. Reopening from the icon or the
    // dock resumes this same process and shows this same dead screen; the
    // database is closed, so nothing here can do anything either, and only a
    // force-quit actually helps. Saying so without offering it leaves the user
    // stuck on a screen that has told them what to do and cannot let them.
    FilledButton.icon(
      onPressed: state.busy ? null : _onQuit,
      icon: const Icon(Icons.power_settings_new),
      label: Text(libL10n.exit),
    ),
  ];
}

extension _Actions on _SchemaTooNewBody {
  /// The copy's name.
  ///
  /// Named for the version that wrote the data, since that is what a future
  /// reader has to match it against, and for when it was made, so a second
  /// export into the same directory sits beside the first.
  String _outName() {
    final at = DateTime.now().ymdhms(ymdSep: '', hmsSep: '', sep: '-');
    return 'serverbox-rescue-v${err.stored}-$at.db';
  }

  /// Asked twice: a typo would seal the only copy with a password nobody
  /// knows.
  Future<void> _onExport(BuildContext context, WidgetRef ref) async {
    final pwd = await context.showPwdSheet(title: libL10n.pwd);
    if (pwd == null || !context.mounted) return;
    if (pwd.isEmpty) {
      await context.showSheet(
        title: libL10n.fail,
        child: Text(context.l10n.backupPasswordRequired),
        actions: Btnx.oks,
      );
      return;
    }
    final again = await context.showPwdSheet(title: context.l10n.schemaTooNewPwdRepeat);
    if (again == null || !context.mounted) return;
    if (again != pwd) {
      await context.showSheet(
        title: libL10n.fail,
        child: Text(context.l10n.schemaTooNewPwdMismatch),
        actions: Btnx.oks,
      );
      return;
    }
    await _export(context, ref, password: pwd);
  }

  /// Writes the copy and hands it to the user: into a directory they pick on
  /// desktop, through the share sheet on mobile.
  ///
  /// Handed over rather than merely written, because a file inside the app's
  /// container is not somewhere the user can reach on iOS — and reaching it is
  /// the entire point of making it.
  Future<void> _export(
    BuildContext context,
    WidgetRef ref, {
    required String password,
  }) async {
    // Asked before the export, so a cancel costs nothing and no copy of the
    // database exists while the picker is open.
    //
    // Not `Pfs.sharePaths`, which on desktop only *reveals* the file and
    // returns at once, so removing the temp copy afterwards left the file
    // manager opening on a file that was already gone.
    //
    // Not a save panel either: file_picker_darwin sets the panel's content
    // type after its file name, and for an extension no app has registered —
    // `db` is one — macOS then appends it a second time and saves `.db.db`.
    final String? destDir;
    if (isDesktop) {
      final uri = await FilePicker.pickDirectory(dialogTitle: libL10n.backup);
      if (uri == null || !uri.isScheme('file')) return;
      destDir = p.normalize(uri.toFilePath());
    } else {
      destDir = null;
    }

    // Reached after awaiting the password sheet, and on desktop the picker.
    if (!context.mounted) return;
    ref.read(_schemaTooNewProvider.notifier).setBusy(true);
    String? savedTo;
    Object? error;
    // A temp directory, not `Paths.doc`, and removed on every platform: this
    // file is the entire database, and the only
    // copy that should outlive this call is the one the user put somewhere.
    // Sync, and symmetric with the sync delete in `finally`. Also what keeps
    // this reachable from a `testWidgets` body: real async file I/O started in
    // that fake-async zone completes on a callback the zone never pumps.
    Directory? dir;
    try {
      // Inside the `try`: a temp directory that cannot be made would
      // otherwise leave the page busy, every button off for good.
      final made = dir = Directory.systemTemp.createTempSync('sbx-rescue-');
      final name = _outName();
      final path = made.path.joinPath(name);
      // Awaited: it runs on its own isolate, so the page keeps drawing.
      await DbRescue.exportTo(path, password: password);
      if (destDir == null) {
        await Pfs.sharePaths(paths: [path], title: libL10n.backup);
      } else {
        savedTo = await _copyInto(path, destDir, name);
      }
    } catch (e, s) {
      Loggers.app.warning('Rescue export failed', e, s);
      error = e;
    } finally {
      // Before either dialog below, which waits on the user: the sheet or the
      // copy has taken what it needs, and the database should not sit in the
      // temp directory for as long as a dialog stays open.
      //
      // Best effort. A delete that throws here would skip everything after it:
      // the page would stay busy with every button disabled, and the dialog
      // saying where the copy went would never show.
      try {
        if (dir != null && dir.existsSync()) dir.deleteSync(recursive: true);
      } catch (e, s) {
        Loggers.app.warning('Could not remove the rescue temp directory', e, s);
      }
      if (context.mounted) {
        ref.read(_schemaTooNewProvider.notifier).setBusy(false);
      }
    }

    if (!context.mounted) return;
    if (error != null) {
      await context.showSheet(
        title: libL10n.fail,
        child: Text('$error'),
        actions: Btnx.oks,
      );
    } else if (savedTo != null) {
      // Nothing else on this screen changes once the copy has landed, and there
      // is no toast host in this app to say so. The path is the answer to
      // "where did it go".
      await context.showSheet(
        title: libL10n.success,
        child: SelectableText(savedTo),
        actions: Btnx.oks,
      );
    }
  }

  /// Copies [src] into [destDir] as [name], and answers the path it took.
  ///
  /// Never over an existing file. The name carries the second it was made, but
  /// two exports in one second, or a clock set back, would otherwise replace a
  /// backup the user already has — with a copy of the same data at best.
  ///
  /// Asynchronous and streamed, so the progress bar keeps moving while the
  /// bytes go across: the copy is as large as the database.
  Future<String> _copyInto(String src, String destDir, String name) async {
    final (dest, out) = await _reserve(destDir, name);
    try {
      await for (final chunk in File(src).openRead()) {
        await out.writeFrom(chunk);
      }
      await out.close();
    } catch (_) {
      // Half a database in the user's directory looks like a backup. The file
      // is this attempt's: `_reserve` created it, so removing it cannot take
      // anything that was there before.
      await _discard(out, dest);
      rethrow;
    }
    return dest;
  }

  /// Creates the first free name for [name] in [destDir] and opens it.
  ///
  /// Exclusive creation is the check. Asking whether a path exists and then
  /// writing to it leaves a gap in which another writer can take the name, and
  /// the write would then replace that file.
  Future<(String, RandomAccessFile)> _reserve(
    String destDir,
    String name,
  ) async {
    final stem = name.substring(0, name.length - '.db'.length);
    for (var n = 1; ; n++) {
      final dest = destDir.joinPath(n == 1 ? name : '$stem-$n.db');
      final file = File(dest);
      try {
        await file.create(exclusive: true);
      } on PathExistsException {
        continue;
      }
      try {
        return (dest, await file.open(mode: FileMode.writeOnly));
      } catch (_) {
        // Created a moment ago by this call, and empty.
        try {
          await file.delete();
        } catch (_) {}
        rethrow;
      }
    }
  }

  /// Closes [out] and removes [dest], both best effort: this runs while an
  /// error is already on its way to the user, and that error is the one worth
  /// reporting.
  Future<void> _discard(RandomAccessFile out, String dest) async {
    try {
      await out.close();
    } catch (_) {}
    try {
      await File(dest).delete();
    } catch (e, s) {
      Loggers.app.warning('Could not remove a partial rescue copy', e, s);
    }
  }

  /// Ends the process, which is the only thing left that helps.
  ///
  /// `SystemNavigator.pop` is the polite form and does nothing on desktop, so
  /// that falls through to `exit`. Not something to reach for anywhere else —
  /// here the alternative is a screen the user cannot leave.
  Future<void> _onQuit() async {
    await SystemNavigator.pop();
    if (isDesktop) exit(0);
  }

  Future<void> _onWipe(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final ok = await context.showSheet<bool>(
      title: libL10n.attention,
      child: Text(l10n.schemaTooNewWipeConfirm),
      actions: Btnx.cancelRedOk,
    );
    if (ok != true || !context.mounted) return;

    // Before the call, not after it: `wipe` closes the connection first and
    // deletes second, so a delete that fails leaves the database shut with the
    // export buttons still on screen. Tapping one then reports "the database is
    // not open", which is both true and useless — and it was the user's last
    // chance to get the data out.
    ref.read(_schemaTooNewProvider.notifier).startWipe();
    try {
      await DbRescue.wipe();
      if (context.mounted) {
        ref.read(_schemaTooNewProvider.notifier).markWipedOk();
      }
    } catch (e, s) {
      Loggers.app.warning('Rescue wipe failed', e, s);
      if (context.mounted) {
        await context.showSheet(
          title: libL10n.fail,
          child: Text('$e'),
        );
      }
    } finally {
      if (context.mounted) {
        ref.read(_schemaTooNewProvider.notifier).setBusy(false);
      }
    }
  }
}
