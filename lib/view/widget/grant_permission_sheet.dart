import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/ssh/exec.dart';
import 'package:server_box/core/utils/privileged_exec.dart';
import 'package:server_box/core/utils/sudo_password.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/server_exec.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/terminal/terminal_source.dart';
import 'package:server_box/src/rust/api/parser.dart' as parser_ffi;
import 'package:server_box/view/page/ssh/page/page.dart';

/// One configurable way to grant a non-root account access to a Linux resource
/// (group membership or a scoped `/etc/sudoers.d/zz-*` `NOPASSWD` rule).
final class GrantPermissionOption {
  const GrantPermissionOption({
    required this.label,
    required this.commandsFor,
    required this.note,
    this.reconnectSsh = false,
    this.onApplied,
    this.manualRecheckLabel,
  });

  final String label;

  /// Builds the command pair for the given authenticated SSH username so
  /// `applyNow` always targets the account on the connection it actually uses.
  final parser_ffi.GrantPermissionCommands Function(String? user) commandsFor;
  final String note;

  /// Group membership changes only take effect on a fresh SSH login session.
  final bool reconnectSsh;

  /// Optional extra hook run right after the script succeeds (or when the user
  /// explicitly confirms manual setup via [manualRecheckLabel]).
  final VoidCallback? onApplied;

  /// Optional label for an explicit post-manual-setup action (e.g. "Enable &
  /// Recheck" for `NOPASSWD` after running the command in a terminal).
  final String? manualRecheckLabel;
}

/// Resolves the active authenticated SSH username from [srv] when SSH is the
/// effective transport: prefers the live connected `SSHClient.username` (which
/// reflects failover credentials), then falls back to `srv.spi.sshOn?.user`.
/// Returns `null` when SSH is not the active transport so display commands
/// never target an unrelated SSH account.
String? _activeSshUser(ServerState srv) {
  if (srv.effectiveTransport != ServerTransport.ssh) return null;
  final liveUser = srv.client?.username.trim();
  if (liveUser != null && liveUser.isNotEmpty) return liveUser;
  final fallback = SpiRouteQuery.primarySshUserOf(srv.spi)?.trim();
  return (fallback != null && fallback.isNotEmpty) ? fallback : null;
}

/// Returns a builder for Rust-generated commands that add `user` to [group].
parser_ffi.GrantPermissionCommands Function(String? user)
grantGroupCommandsBuilder(String group) =>
    (user) => parser_ffi.grantGroupCommands(user: user, group: group);

/// Returns a builder for Rust-generated commands that write a per-account
/// sudoers drop-in under `/etc/sudoers.d/zz-serverbox-smartctl-*`.
parser_ffi.GrantPermissionCommands Function(String? user)
grantSmartctlSudoersCommandsBuilder() =>
    (user) => parser_ffi.grantSmartctlSudoersCommands(user: user);

/// Runs [script] as root over [exec] without first probing `sudo -n` on
/// non-root accounts (avoiding a `mail_badpass` root alert email when no
/// password is cached).
Future<ExecResult?> _runSetupPrivileged(
  BuildContext sheetCtx,
  Spi spi,
  String activeUser,
  SshExec exec,
  String script,
) async {
  if (activeUser == 'root') {
    return PrivilegedExec.run(exec, script, isRoot: true);
  }
  final known = SudoPassword.known(spi.id);
  if (known != null) {
    final res = await PrivilegedExec.run(
      exec,
      script,
      isRoot: false,
      password: known,
    );
    if (!res.sudoRejected) return res;
    SudoPassword.forget(spi.id);
  }
  if (!sheetCtx.mounted) return null;
  final pwd = await SudoPassword.ask(
    sheetCtx,
    spi.id,
    label: activeUser,
  );
  if (pwd == null) return null;
  final res = await PrivilegedExec.run(
    exec,
    script,
    isRoot: false,
    password: pwd,
  );
  if (res.sudoRejected) SudoPassword.forget(spi.id);
  return res;
}

/// Unified bottom sheet that guides and applies Linux permission setup in-app
/// via `PrivilegedExec`, with copyable command and an SSH terminal fallback.
Future<bool> showGrantPermissionSheet({
  required BuildContext context,
  required WidgetRef ref,
  required Spi spi,
  required String title,
  required String subtitle,
  required List<GrantPermissionOption> options,
  required bool canApplyInApp,
  required String appliedToast,
  Widget Function(VoidCallback refreshSheet)? extraContent,
  Future<void> Function()? onCompleted,
}) async {
  assert(options.isNotEmpty);
  final pageContext = context;
  // Capture the container and notifier up front so completion bookkeeping
  // stays valid even if the user navigates away while the privileged script
  // is running.
  final container = ProviderScope.containerOf(pageContext, listen: false);
  var tab = 0;
  var copied = false;
  var running = false;
  var applied = false;
  var sshExecUnavailable = false;
  String? errMsg;

  await pageContext.showSheet<void>(
    title: title,
    child: StatefulBuilder(
      builder: (sheetCtx, setSheetState) {
        final opt = options[tab];
        final srv = container.read(serverProvider(spi.id));
        final hasSshTerminal = SpiRouteQuery.hasEnabledKind(
          srv.spi,
          NodeKind.ssh,
        );
        final sshActive =
            !sshExecUnavailable &&
            hasSshTerminal &&
            srv.effectiveTransport == ServerTransport.ssh;
        final canApplyNow = canApplyInApp && sshActive;
        final displayCmd = opt
            .commandsFor(sshActive ? _activeSshUser(srv) : null)
            .display;

        Future<void> finishSuccess({required bool showToast}) async {
          final notifier = container.read(serverProvider(spi.id).notifier);
          opt.onApplied?.call();
          if (opt.reconnectSsh) {
            notifier.closeConnection();
          }
          applied = true;
          if (sheetCtx.mounted) {
            pageContext.popSheet();
          }
          if (showToast) Toast.show(appliedToast);
          if (onCompleted != null) {
            unawaited(onCompleted());
          } else {
            unawaited(notifier.refresh(interactive: true));
          }
        }

        Future<void> applyNow() async {
          if (running) return;
          setSheetState(() {
            running = true;
            errMsg = null;
          });
          try {
            final notifier = container.read(serverProvider(spi.id).notifier);
            final exec = await notifier.ensureExec();
            if (exec is! SshExec) {
              if (!sheetCtx.mounted) return;
              setSheetState(() {
                running = false;
                sshExecUnavailable = true;
                errMsg = l10n.smartPermFailed;
              });
              return;
            }
            // Derive the target account directly from the SSH executor that
            // runs the script so command generation and execution cannot target
            // different users or transports.
            final activeUser = exec.client.username.trim();
            if (activeUser.isEmpty) {
              if (!sheetCtx.mounted) return;
              setSheetState(() {
                running = false;
                errMsg = l10n.smartPermFailed;
              });
              return;
            }
            final script = opt.commandsFor(activeUser).script;
            if (!sheetCtx.mounted) return;
            final result = await _runSetupPrivileged(
              sheetCtx,
              spi,
              activeUser,
              exec,
              script,
            );
            if (result == null) {
              if (sheetCtx.mounted) setSheetState(() => running = false);
              return;
            }
            if (!result.succeeded) {
              if (!sheetCtx.mounted) return;
              final detail = result.stderr.trim().isNotEmpty
                  ? result.stderr.trim()
                  : result.stdout.trim();
              setSheetState(() {
                running = false;
                errMsg = detail.isNotEmpty ? detail : l10n.smartPermFailed;
              });
              return;
            }
            // Always run success bookkeeping even if the user dismissed the
            // sheet or left the initiating page while the script ran.
            await finishSuccess(showToast: true);
          } catch (e) {
            if (!sheetCtx.mounted) return;
            setSheetState(() {
              running = false;
              errMsg = e.toString();
            });
          }
        }

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(subtitle, style: UIs.text13Grey),
            if (options.length > 1) ...[
              UIs.height13,
              SegmentedTabs<int>(
                expand: true,
                selected: tab,
                onSelected: (v) {
                  if (running) return;
                  setSheetState(() {
                    tab = v;
                    copied = false;
                    errMsg = null;
                  });
                },
                segments: [
                  for (var i = 0; i < options.length; i++)
                    SegmentedTab(value: i, label: options[i].label),
                ],
              ),
            ],
            UIs.height13,
            CardX(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: SelectableText(
                        displayCmd,
                        style: UIs.text12.copyWith(fontFamily: 'monospace'),
                      ),
                    ),
                    Btn.icon(
                      icon: Icon(
                        copied ? Icons.check : Icons.copy,
                        size: 18,
                      ),
                      text: libL10n.copy,
                      onTap: () {
                        Pfs.copy(displayCmd);
                        setSheetState(() => copied = true);
                      },
                    ),
                  ],
                ),
              ),
            ),
            UIs.height7,
            Text(opt.note, style: UIs.text12Grey),
            if (errMsg case final err?) ...[
              UIs.height7,
              Text(
                err,
                style: UIs.text12.copyWith(
                  color: Theme.of(sheetCtx).colorScheme.error,
                ),
              ),
            ],
            if (extraContent != null) extraContent(() => setSheetState(() {})),
            UIs.height13,
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: [
                if (hasSshTerminal)
                  Btn.text(
                    text: l10n.smartOpenTerminal,
                    onTap: running
                        ? null
                        : () {
                            // Opening the terminal does NOT mark setup applied.
                            pageContext.popSheet();
                            unawaited(
                              SSHPage.route.go(
                                pageContext,
                                SshPageArgs(
                                  source: ServerSource(spi),
                                  initCmd: displayCmd,
                                  notFromTab: true,
                                ),
                              ),
                            );
                          },
                  ),
                if (canApplyNow && opt.manualRecheckLabel != null)
                  Btn.text(
                    text: opt.manualRecheckLabel!,
                    onTap: running
                        ? null
                        : () => unawaited(finishSuccess(showToast: false)),
                  ),
                if (canApplyNow)
                  FilledButton(
                    onPressed: running ? null : applyNow,
                    child: running
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                              UIs.width7,
                              Text(l10n.smartPermApplying),
                            ],
                          )
                        : Text(l10n.smartPermApply),
                  )
                else
                  FilledButton(
                    onPressed: () {
                      pageContext.popSheet();
                      if (onCompleted != null) {
                        unawaited(onCompleted());
                      } else {
                        unawaited(
                          container
                              .read(serverProvider(spi.id).notifier)
                              .refresh(interactive: true),
                        );
                      }
                    },
                    child: Text(l10n.smartPermRecheck),
                  ),
              ],
            ),
          ],
        );
      },
    ),
  );
  return applied;
}
