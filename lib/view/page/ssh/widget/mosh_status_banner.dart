import 'dart:math' as math;

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/ssh/mosh.dart';

/// Compact top pill shown when an active Mosh UDP link has gone silent, with a
/// one-tap button to rebind the local UDP socket immediately.
class MoshStatusBanner extends StatelessWidget {
  const MoshStatusBanner({
    super.key,
    required this.linkStatus,
    required this.onRebind,
  });

  final ValueListenable<MoshLinkStatus?> linkStatus;
  final VoidCallback onRebind;

  @override
  Widget build(BuildContext context) {
    return linkStatus.listenVal((status) {
      if (status == null || !status.isStale) return const SizedBox.shrink();
      final sec = math.max(1, (status.lastContactMs / 1000).round());
      final scheme = Theme.of(context).colorScheme;
      return Align(
        alignment: Alignment.topCenter,
        child: Material(
          color: scheme.surfaceContainerHigh.withValues(alpha: 0.92),
          elevation: 2,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.wifi_off, size: 15, color: scheme.error),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    context.l10n.moshLastContactFmt(sec),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  iconSize: 16,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 28,
                    minHeight: 28,
                  ),
                  tooltip: libL10n.retry,
                  icon: const Icon(Icons.refresh),
                  onPressed: onRebind,
                ),
              ],
            ),
          ),
        ),
      );
    });
  }
}
