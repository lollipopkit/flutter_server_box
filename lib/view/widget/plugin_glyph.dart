import 'package:material_ui/material_ui.dart';

/// Shared visual icon badge mapping a plugin's semantic `glyph` and `tone` to
/// native Material icons and theme-aware tinted containers.
class PluginGlyphBadge extends StatelessWidget {
  final String glyph;
  final String tone;
  final double size;

  const PluginGlyphBadge({
    super.key,
    required this.glyph,
    required this.tone,
    this.size = 40,
  });

  static IconData resolveGlyph(String glyph) => switch (glyph) {
    'dashboard' => Icons.dashboard_outlined,
    'timer' || 'schedule' || 'cron' || 'clock' => Icons.schedule_rounded,
    'terminal' || 'code' => Icons.terminal_rounded,
    'shield' || 'security' => Icons.shield_outlined,
    'storage' || 'dns' => Icons.dns_outlined,
    'folder' || 'folder_shared' || 'shares' => Icons.folder_shared_outlined,
    'cleaning_services' || 'delete_sweep' => Icons.cleaning_services_outlined,
    'network_check' || 'network' || 'lan' || 'iperf' => Icons.lan_outlined,
    'speed' || 'benchmark' => Icons.speed_rounded,
    'memory' || 'process' || 'activity' => Icons.memory_rounded,
    'list' => Icons.format_list_bulleted_rounded,
    'smart_toy' => Icons.smart_toy_outlined,
    'neurology' => Icons.psychology_outlined,
    'alt_route' => Icons.alt_route_rounded,
    'hub' => Icons.hub_outlined,
    'verified_user' => Icons.verified_user_outlined,
    'people' || 'group' || 'users' => Icons.group_outlined,
    'settings_applications' || 'services' =>
      Icons.settings_applications_outlined,
    'notifications' => Icons.notifications_outlined,
    'battery_full' || 'battery' => Icons.battery_std_rounded,
    'thermostat' || 'sensors' => Icons.thermostat_rounded,
    'sticky_note_2' || 'note' => Icons.sticky_note_2_outlined,
    _ => Icons.extension_outlined,
  };

  static Color resolveTone(BuildContext context, String tone) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return switch (tone) {
      'teal' || 'cyan' => dark ? const Color(0xFF2DD4BF) : const Color(0xFF0F766E),
      'blue' || 'sky' || 'info' => dark ? const Color(0xFF38BDF8) : const Color(0xFF0369A1),
      'amber' || 'orange' || 'warn' =>
        dark ? const Color(0xFFF59E0B) : const Color(0xFFB45309),
      'green' || 'leaf' || 'ok' => dark ? const Color(0xFF22C55E) : const Color(0xFF15803D),
      'purple' || 'violet' => dark ? const Color(0xFFC084FC) : const Color(0xFF7E22CE),
      'red' || 'danger' => scheme.error,
      _ => scheme.primary,
    };
  }

  @override
  Widget build(BuildContext context) {
    final fg = resolveTone(context, tone);
    final radius = size <= 28 ? 8.0 : 12.0;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: fg.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(radius),
      ),
      alignment: Alignment.center,
      child: Icon(resolveGlyph(glyph), size: size * 0.5, color: fg),
    );
  }
}
