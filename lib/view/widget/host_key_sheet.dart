import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/app_navigator.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/ssh/host_keys.dart';

/// Puts the host key sheet behind [showHostKeyPrompt]. Once, at launch.
void installHostKeySheet() => HostKeySheet.show = _showHostKeySheet;

Future<bool> _showHostKeySheet(
  HostKeyPromptInfo info,
  BuildContext? context,
) async {
  final ctx = context?.mounted == true ? context : AppNavigator.context;
  if (ctx == null) {
    Loggers.app.warning(
      'Host key prompt skipped: navigator context unavailable.',
    );
    return false;
  }

  final hostLine = info.endpoint ?? SpiRouteQuery.displayAddrOf(info.spi);
  final description = info.isMismatch
      ? l10n.sshHostKeyChangedDesc(info.spi.name)
      : l10n.sshHostKeyNewDesc(info.spi.name);

  final cancel = info.cancel;
  if (cancel?.isCancelled == true) return false;
  void Function()? disposeCancel;
  final result = await ctx.showSheet<bool>(
    title: libL10n.attention,
    dismissible: false,
    onShown: cancel == null
        ? null
        : (close) => disposeCancel = cancel.listen(close),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(description),
        const SizedBox(height: 12),
        SelectableText('${libL10n.server}: ${info.spi.name}'),
        SelectableText('${libL10n.addr}: $hostLine'),
        SelectableText('${l10n.sshHostKeyType}: ${info.keyType}'),
        // Verbatim, which is the whole point of it: this is character for
        // character what `ssh-keygen -l` prints on the server, so it can be
        // compared against that without anyone having to strip a label off
        // first. It names its own algorithm, so a `(SHA256)` around it said
        // SHA256 twice.
        SelectableText(info.fingerprint),
        if (info.previousFingerprint != null) ...[
          const SizedBox(height: 12),
          SelectableText(
            l10n.sshHostKeyStoredFingerprint(info.previousFingerprint!),
          ),
        ],
      ],
    ),
    actions: [
      TextButton(onPressed: () => ctx.popSheet(false), child: Text(libL10n.cancel)),
      TextButton(onPressed: () => ctx.popSheet(true), child: Text(libL10n.ok)),
    ],
  );

  disposeCancel?.call();
  return result ?? false;
}
