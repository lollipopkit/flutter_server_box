import 'package:fl_lib/fl_lib.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/view/widget/plugin_glyph.dart';

/// Shows a risk-grouped permission review sheet before granting plugin capabilities.
///
/// High-risk capabilities (`root`, `process`) are separated and highlighted
/// above standard capabilities alongside signer verification status.
Future<bool> showPluginPermissionSheet(
  BuildContext context, {
  required String title,
  required String id,
  required String version,
  required List<String> permissions,
  String glyph = 'extension',
  String tone = 'teal',
  String? signer,
  bool isBuiltIn = false,
  bool readOnly = false,
}) async {
  const highRiskSet = {'root', 'process'};
  final high = [for (final p in permissions) if (highRiskSet.contains(p)) p];
  final standard = [
    for (final p in permissions)
      if (!highRiskSet.contains(p)) p,
  ];
  final scheme = Theme.of(context).colorScheme;
  final okColor = PluginGlyphBadge.resolveTone(context, 'ok');
  final warnColor = PluginGlyphBadge.resolveTone(context, 'warn');
  final badgeColor = (signer != null || isBuiltIn) ? okColor : warnColor;
  final badgeLabel =
      signer ?? (isBuiltIn ? l10n.pluginBuiltIn : l10n.pluginUnsigned);

  String? describePermission(String perm) {
    return switch (perm) {
      'process' => l10n.pluginPermProcess,
      'root' => l10n.pluginPermRoot,
      'status' => l10n.pluginPermStatus,
      'metrics' => l10n.pluginPermMetrics,
      'network' => l10n.pluginPermNetwork,
      'notifications' => l10n.pluginPermNotifications,
      'background' => l10n.pluginPermBackground,
      'providers' => l10n.pluginPermProviders,
      _ => null,
    };
  }

  Widget permTile(String perm, {required bool elevated}) {
    final fg = elevated ? scheme.onErrorContainer : scheme.onSurface;
    final subFg = elevated
        ? scheme.onErrorContainer.withValues(alpha: 0.85)
        : scheme.onSurfaceVariant;
    final bg = elevated ? scheme.errorContainer : scheme.surfaceContainerHigh;
    final desc = describePermission(perm);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(11),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(
              elevated ? Icons.gpp_maybe_outlined : Icons.shield_outlined,
              size: 16,
              color: elevated ? scheme.onErrorContainer : scheme.onSurfaceVariant,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(
                  perm,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: fg,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (desc != null)
                  Text(
                    desc,
                    style: TextStyle(fontSize: 12, color: subFg),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  final ok = await context.showSheet<bool>(
    title: l10n.pluginPermissions,
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Row(
            spacing: 12,
            children: [
              PluginGlyphBadge(glyph: glyph, tone: tone, size: 40),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      '$id · v$version',
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11.5,
                        color: scheme.onSurfaceVariant,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 120),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    badgeLabel,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: badgeColor,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
          if (permissions.isEmpty)
            Text(libL10n.empty, style: UIs.text13Grey)
          else ...[
            for (final perm in high) permTile(perm, elevated: true),
            for (final perm in standard) permTile(perm, elevated: false),
          ],
        ],
      ),
    ),
    actions: readOnly
        ? Btnx.oks
        : [
            Btn.cancel(),
            Btn.text(
              text: l10n.pluginGrant,
              textStyle: high.isNotEmpty
                  ? TextStyle(color: scheme.error)
                  : null,
              onTap: () => context.popSheet(true),
            ),
          ],
  );
  return !readOnly && ok == true;
}
