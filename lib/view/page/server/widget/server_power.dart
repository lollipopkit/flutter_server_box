import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/utils/sudo_password.dart';
import 'package:server_box/data/model/app/scripts/shell_func.dart';
import 'package:server_box/data/model/server/server_exec.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/store/stores.dart';

/// Suspending, shutting down or rebooting a server.
///
/// Shared because two places offer it — the flipped server card and the
/// function-button row — and none of the interesting part is the button: the
/// confirmation, the sudo password that turns out to be needed, and reading
/// the result rather than assuming it worked.
abstract final class ServerPower {
  /// The three, in the order they get less drastic to be wrong about.
  static const funcs = [
    ShellFunc.suspend,
    ShellFunc.reboot,
    ShellFunc.shutdown,
  ];

  static String label(ShellFunc func) => switch (func) {
    ShellFunc.suspend => libL10n.suspend,
    ShellFunc.reboot => libL10n.reboot,
    ShellFunc.shutdown => libL10n.shutdown,
    _ => func.name,
  };

  static IconData icon(ShellFunc func) => switch (func) {
    ShellFunc.suspend => Icons.stop,
    ShellFunc.reboot => Icons.restart_alt,
    ShellFunc.shutdown => Icons.power_off,
    _ => Icons.power_settings_new,
  };

  /// Asks which of the three, then does it.
  ///
  /// For the function-button row, which has one button for all three — three
  /// buttons of its own would be three of the eight entries a user can fit on
  /// that row spent on the same thing.
  static Future<void> pick(
    BuildContext context,
    WidgetRef ref,
    Spi spi,
  ) async {
    final func = await context.showPickSingleSheet<ShellFunc>(
      title: l10n.power,
      items: funcs,
      display: label,
    );
    if (func == null || !context.mounted) return;
    await confirmAndRun(context, ref, spi, func);
  }

  /// Confirms, then runs it.
  static Future<void> confirmAndRun(
    BuildContext context,
    WidgetRef ref,
    Spi spi,
    ShellFunc func,
  ) async {
    // Said once, and before the confirmation rather than after it: it is a
    // reason someone might answer no.
    if (func == ShellFunc.suspend && Stores.setting.showSuspendTip.fetch()) {
      await context.showSheet(
        title: libL10n.attention,
        child: Text(l10n.suspendTip),
      );
      Stores.setting.showSuspendTip.put(false);
      if (!context.mounted) return;
    }

    final sure = await context.showSheet<bool>(
      title: libL10n.attention,
      child: Text(
        libL10n.askContinue('${label(func)} ${libL10n.server}(${spi.name})'),
      ),
      actions: Btnx.cancelOk,
    );
    if (sure != true || !context.mounted) return;
    await _run(context, ref, spi, func);
  }

  static Future<void> _run(
    BuildContext context,
    WidgetRef ref,
    Spi spi,
    ShellFunc func,
  ) async {
    try {
      final notifier = ref.read(serverProvider(spi.id).notifier);
      // It is the *script* these run, so the script has to be there: a monitor
      // server's status never writes one, and a shell that cannot find it
      // exits 127 quietly, which reads as a machine that ignored the request.
      final exec = await notifier.ensureScriptExec();
      final cmd = func.exec(
        spi.id,
        systemType: ref.read(serverProvider(spi.id)).status.system,
        customDir: spi.custom?.scriptDir,
      );

      // Tried without one first, then any known (session or saved) password,
      // then prompting through the shared [SudoPassword] flow.
      final result = await SudoPassword.retry(
        context,
        spi.id,
        label: SpiRouteQuery.primarySshUserOf(spi),
        attempt: (pwd) => exec.runWithSudo(cmd, password: pwd),
        rejected: (r) => r.sudoRejected,
      );
      if (result == null) return;

      // Checked rather than assumed: powering a machine down and being told
      // nothing is indistinguishable from it having worked, right up until the
      // status keeps refreshing.
      if (!result.succeeded && context.mounted) {
        final said = result.combined.trim();
        Toast.error(libL10n.fail, body: said.isEmpty ? null : said);
      }
    } catch (e, s) {
      Loggers.app.warning('${func.name} ${spi.name}', e, s);
      if (context.mounted) Toast.error('$e');
    }
  }
}
