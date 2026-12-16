import 'dart:async';

import 'package:dio/dio.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:fl_tty/fl_tty.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/app/feature.dart';
import 'package:server_box/data/store/stores.dart';

/// Puts a Linux userland on this device, asking first.
///
/// Returns whether this request completed — an already installed implicit
/// system counts, while cancellation or failure does not.
///
/// This is a download of executable code, so it says so before starting rather
/// than fetching several megabytes on a tap. What makes it safe to run is in
/// `LinuxDistro`: the release is pinned and its digest is checked.
///
/// The size is named because the three differ by more than an order of
/// magnitude — 4 MB against 81 — and "several megabytes" is only true of one
/// of them. So is the package manager in the update warning: what replacing a
/// system destroys is whatever installed things inside it, and telling someone
/// running Ubuntu that they will lose what `apk` put there names a command
/// they have never typed.
Future<bool> installRootfs(
  BuildContext context, {
  LinuxProfile? into,
  ({LinuxDistro distro, RootfsRelease release})? picked,
  bool another = false,
  String? label,
}) async {
  // Both platforms fetch the same release of the same distribution; what
  // differs is what they do with it — Android unpacks a rootfs for proot, iOS a
  // tree for the engine — and neither difference reaches this dialog.
  final present = isIOS
      ? await IosRootfs.isInstalled
      : await AndroidRootfs.isInstalled;
  // This early return is for the one caller that means "there has to be one to
  // enter": a terminal was opened and had nothing to open into. Adding another
  // and replacing one both mean to install *although* something is there, and
  // both were silently doing nothing.
  //
  // An outdated one is still one, so the terminal path does not offer to
  // replace it: that means downloading the release again and losing everything
  // installed in the old tree, which is a decision and not something to raise
  // in the way of opening a terminal.
  if (present && into == null && !another) return true;
  if (!context.mounted) return false;

  // Before anything is downloaded, because this is where the feature is first
  // met: a system has to be installed before it can be entered, so a warning
  // here is one nobody reaches a Linux shell without having seen.
  if (!await _confirmBeta(context)) return false;
  if (!context.mounted) return false;

  // What is being installed, decided in one place — see `Rootfs.target` for
  // why a replacement never crosses into another series.
  final target = Rootfs.target(into: into, picked: picked);
  if (target == null) {
    if (context.mounted) {
      Toast.error(libL10n.notAvailable);
    }
    return false;
  }
  final distro = target.distro;
  final chosen = target.release;

  final confirm = await context.showSheet<bool>(
    title: into == null ? libL10n.install : libL10n.update,
    child: Text(
      into == null
          ? context.l10n.rootfsInstallTip(
              distro.label,
              chosen.version,
              chosen.source.sizeMb,
            )
          : context.l10n.rootfsUpdateTip(
              distro.label,
              into.version,
              chosen.version,
              distro.packageManager,
            ),
    ),
    actions: Btnx.cancelOk,
  );
  if (confirm != true) return false;
  if (!context.mounted) return false;

  final progress = ValueNotifier<double?>(null);
  final cancel = CancelToken();
  // Told apart from a failure: someone who cancelled knows why it stopped, and
  // an error dialog about their own tap is noise.
  var cancelled = false;

  // Not awaited: this dialog has no answer to give. It is closed below, when
  // the work it is describing ends — which is the only thing that should close
  // it, so there is no barrier dismiss either. By its own handle: what is
  // raised over it meanwhile is not what ends here, and the page may be gone.
  VoidCallback? close;
  unawaited(
    context.showSheet(
      onShown: (c) => close = c,
      title: libL10n.download,
      // Disposed with the dialog, which is still animating out when the work
      // below returns. See [DisposeWith].
      child: DisposeWith(
        notifiers: [progress],
        child: ValueListenableBuilder(
          valueListenable: progress,
          builder: (_, value, _) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              LinearProgressIndicator(value: value),
              UIs.height13,
              // Indeterminate until the server says how large it is, which it
              // may never do.
              Text(
                value == null ? '...' : '${(value * 100).toStringAsFixed(0)}%',
                style: UIs.text13Grey,
              ),
            ],
          ),
        ),
      ),
      dismissible: false,
      actions: [
        Btn.text(
          text: libL10n.cancel,
          onTap: () {
            cancelled = true;
            cancel.cancel();
          },
        ),
      ],
    ),
  );

  try {
    await Rootfs.install(
      distro: distro,
      release: chosen,
      into: into,
      label: label,
      onProgress: (value) => progress.value = value,
      cancel: cancel,
    );
    close?.call();
    return true;
  } catch (e, s) {
    close?.call();
    if (!context.mounted) return false;
    if (!cancelled) context.showErrSheet(e, s);
    return false;
  }
}

/// Says that the Linux feature is beta, once, and lets it be dismissed for
/// good. Returns whether to go on.
///
/// Its own dialog rather than a line added to the install confirmation: that
/// one asks about downloading a particular release, and answering it yes is
/// not the same as having read this.
///
/// The flag is written only when the answer is yes. A box ticked on a dialog
/// that was then cancelled has agreed to nothing, and writing on the tick — as
/// the port forward warning does, where there is nothing to cancel — would
/// suppress a warning the user backed out of.
final _betaNoMoreProvider = NotifierProvider.autoDispose
    .family<_BetaNoMoreNotifier, bool, Object>(_BetaNoMoreNotifier.new);

final class _BetaNoMoreNotifier extends Notifier<bool> {
  _BetaNoMoreNotifier(Object _);

  @override
  bool build() => false;

  void set(bool value) => state = value;
}

Future<bool> _confirmBeta(BuildContext context) async {
  if (!Feature.linux.beta) return true;
  if (Stores.setting.linuxBetaWarned.fetch()) return true;
  final stateKey = Object();
  final container = ProviderScope.containerOf(context, listen: false);
  final sub = container.listen(_betaNoMoreProvider(stateKey), (_, _) {});
  try {
    final ok = await context.showSheet<bool>(
      title: libL10n.attention,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: Text(context.l10n.betaTip)),
          UIs.height13,
          Consumer(
            builder: (_, ref, _) {
              final noMore = ref.watch(_betaNoMoreProvider(stateKey));
              return Row(
                children: [
                  Checkbox(
                    value: noMore,
                    onChanged: (v) => ref
                        .read(_betaNoMoreProvider(stateKey).notifier)
                        .set(v ?? false),
                  ),
                  Expanded(child: Text(l10n.noPromptAgain)),
                ],
              );
            },
          ),
        ],
      ),
      actions: Btnx.cancelOk,
    );
    if (ok != true) return false;
    if (sub.read()) Stores.setting.linuxBetaWarned.put(true);
    return true;
  } finally {
    sub.close();
  }
}

/// Removes one Linux system, asking first.
///
/// Everything installed inside it goes too, which is why this asks in the same
/// words as deleting anything else. The others are untouched.
Future<bool> removeRootfs(BuildContext context, {LinuxProfile? profile}) async {
  final target = profile ?? Rootfs.selected;
  if (target == null) return false;

  // Asked before the confirmation, not after. Detaching hangs up whatever is
  // running in the system, which is the right last resort and the wrong
  // surprise: a shell someone left a half-typed command in is not something to
  // close on their behalf. And it is what the delete would fail on anyway —
  // the engine cannot unmount a `/dev/pts` a session still holds — so this
  // turns an error after the fact into something to do first.
  if (Rootfs.openSessions(target) > 0) {
    await context.showSheet(
      title: libL10n.attention,
      child: Text(context.l10n.linuxSystemInUse(target.label)),
      actions: [Btnx.okRed],
    );
    return false;
  }

  final confirm = await context.showSheet<bool>(
    title: libL10n.attention,
    child: Text(libL10n.askContinue('${libL10n.delete} ${target.label}')),
    actions: Btnx.cancelRedOk,
  );
  if (confirm != true) return false;
  if (!context.mounted) return false;

  // Shown because this is not instant and has no business looking like it is:
  // the engine has to let go of the system's filesystems before the tree can
  // go, which means waiting on a shell to take SIGHUP and exit, and then
  // deleting a directory of a few hundred megabytes. Without it a tap did
  // nothing visible for seconds and then either succeeded silently or
  // produced an error about something the user had not been told was
  // happening.
  //
  // No answer to give and nothing to cancel: stopping halfway is what leaves
  // a tree with its `/dev` half unmounted, so there is no barrier dismiss
  // either. Closed below, whatever happened, by its own handle.
  VoidCallback? close;
  unawaited(
    context.showSheet(
      onShown: (c) => close = c,
      title: libL10n.delete,
      child: const SizedBox(
        height: 48,
        child: Center(
          child: SizedLoading(
            36,
            padding: 0,
            builder: SizedLoading.circularBuilder,
          ),
        ),
      ),
      dismissible: false,
      actions: const [],
    ),
  );

  try {
    await Rootfs.removeProfile(target.id, expected: target);
  } catch (e, s) {
    // Refused rather than half-done: the tree is still there, and so is
    // whatever was using it. Deleting it anyway is what froze the app.
    Loggers.app.warning('Remove ${target.id}', e, s);
    close?.call();
    if (context.mounted) Toast.error('${libL10n.fail}: $e');
    return false;
  }
  close?.call();
  return true;
}
