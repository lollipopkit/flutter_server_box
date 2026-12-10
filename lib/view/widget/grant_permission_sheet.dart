import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/utils/privileged_exec.dart';
import 'package:server_box/core/utils/sudo_password.dart';
import 'package:server_box/data/model/server/server_exec.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/terminal/terminal_source.dart';
import 'package:server_box/view/page/ssh/page/page.dart';

/// One configurable way to grant a non-root account access to a Linux resource
/// (group membership or a scoped `/etc/sudoers.d/zz-*` `NOPASSWD` rule).
final class GrantPermissionOption {
  const GrantPermissionOption({
    required this.label,
    required this.displayCmd,
    required this.script,
    required this.note,
    this.reconnectSsh = false,
    this.onApplied,
  });

  final String label;
  final String displayCmd;
  final String script;
  final String note;

  /// Group membership changes only take effect on a fresh SSH login session.
  final bool reconnectSsh;

  /// Optional extra hook run right after the script succeeds (e.g. opting a
  /// server into `SBM_SMARTCTL_SUDO=1`).
  final VoidCallback? onApplied;
}

/// Safe POSIX username for shell interpolation; falls back to `$USER` when
/// absent or containing unexpected characters.
String safeShellUserOf(Spi spi) {
  final u = spi.ssh?.user ?? '';
  if (RegExp(r'^[a-zA-Z0-9._-]+$').hasMatch(u)) return u;
  return r'$USER';
}

/// Builds a distro-compatible script (`usermod` or Alpine `addgroup`) that adds
/// [user] to [group].
String addUserToGroupScript(String user, String group) =>
    'PATH="\$PATH:/usr/sbin:/sbin"; '
    'if command -v usermod >/dev/null 2>&1; then usermod -aG $group $user; '
    'elif command -v addgroup >/dev/null 2>&1; then addgroup $user $group; '
    'else echo "usermod/addgroup not found" >&2; exit 1; fi';

/// Builds a `visudo`-validated script that writes a `0440` `NOPASSWD` drop-in
/// under `/etc/sudoers.d/[dropInFile]`.
String writeSudoersDropInScript({
  required String dropInFile,
  required String ruleExpr,
  String prelude = '',
}) =>
    'PATH="\$PATH:/usr/sbin:/sbin"; '
    '$prelude'
    'TMP=\$(mktemp); '
    'printf \'%s\\n\' $ruleExpr > "\$TMP" '
    '&& chmod 440 "\$TMP" '
    '&& if command -v visudo >/dev/null 2>&1; then visudo -cf "\$TMP" >/dev/null || { rm -f "\$TMP"; exit 1; }; fi '
    '&& mv "\$TMP" /etc/sudoers.d/$dropInFile';

/// Unified bottom sheet that guides and applies Linux permission setup in-app
/// via `PrivilegedExec` + `SudoPassword.retry`, with copyable command and an
/// SSH terminal fallback.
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
  final hasSshTerminal = !spi.local && spi.ssh != null;
  var tab = 0;
  var copied = false;
  var running = false;
  var applied = false;
  String? errMsg;

  await pageContext.showSheet<void>(
    title: title,
    child: StatefulBuilder(
      builder: (sheetCtx, setSheetState) {
        final opt = options[tab];

        Future<void> applyNow() async {
          if (running) return;
          setSheetState(() {
            running = true;
            errMsg = null;
          });
          try {
            final notifier = ref.read(serverProvider(spi.id).notifier);
            final exec = await notifier.ensureExec();
            if (!sheetCtx.mounted) return;
            final result = await SudoPassword.retry(
              sheetCtx,
              spi.id,
              label: spi.ssh?.user,
              attempt: (password) => PrivilegedExec.run(
                exec,
                opt.script,
                isRoot: password == null && spi.isRoot,
                password: password,
              ),
              rejected: (r) => r.sudoRejected,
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
            // sheet while the privileged script was in flight.
            opt.onApplied?.call();
            if (opt.reconnectSsh) {
              notifier.closeConnection();
            }
            applied = true;
            if (sheetCtx.mounted) {
              pageContext.popSheet();
            }
            Toast.show(appliedToast);
            if (onCompleted != null) {
              unawaited(onCompleted());
            } else {
              unawaited(notifier.refresh(interactive: true));
            }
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
                        opt.displayCmd,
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
                        Pfs.copy(opt.displayCmd);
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
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (hasSshTerminal) ...[
                  Btn.text(
                    text: l10n.smartOpenTerminal,
                    onTap: running
                        ? null
                        : () {
                            pageContext.popSheet();
                            unawaited(
                              SSHPage.route.go(
                                pageContext,
                                SshPageArgs(
                                  source: ServerSource(spi),
                                  initCmd: opt.displayCmd,
                                  notFromTab: true,
                                ),
                              ),
                            );
                          },
                  ),
                  UIs.width7,
                ],
                if (canApplyInApp)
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
                          ref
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
