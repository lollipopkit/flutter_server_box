import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/server/remote_desktop.dart';
import 'package:server_box/view/page/remote_desktop/input.dart';

typedef RemoteDesktopSendKey = void Function(
  int code,
  bool down, {
  bool extended,
});

enum RemoteDesktopStickyMod { ctrl, alt, meta }

final class RemoteDesktopKeybarModNotifier
    extends Notifier<Set<RemoteDesktopStickyMod>> {
  RemoteDesktopKeybarModNotifier(this._scopeKey);

  // ignore: unused_field
  final Object _scopeKey;

  @override
  Set<RemoteDesktopStickyMod> build() => const {};

  void toggle(RemoteDesktopStickyMod mod) {
    final next = Set<RemoteDesktopStickyMod>.of(state);
    if (!next.remove(mod)) next.add(mod);
    state = Set.unmodifiable(next);
  }

  void clear() {
    if (ref.mounted && state.isNotEmpty) state = const {};
  }
}

final remoteDesktopKeybarModsProvider = NotifierProvider.autoDispose
    .family<RemoteDesktopKeybarModNotifier, Set<RemoteDesktopStickyMod>, Object>(
      RemoteDesktopKeybarModNotifier.new,
    );

/// Sends [key] wrapped in [activeMods] press/release events for [protocol].
void sendRemoteDesktopKeyChord({
  required Set<RemoteDesktopStickyMod> activeMods,
  required RemoteDesktopProtocol protocol,
  required RemoteDesktopKey key,
  required RemoteDesktopSendKey onSendKey,
}) {
  final mods = [
    for (final m in activeMods) RemoteDesktopKeybar.modKey(m, protocol),
    if (key.shift)
      protocol == RemoteDesktopProtocol.rdp
          ? const RemoteDesktopKey(0x2a)
          : const RemoteDesktopKey(0xffe1),
  ];
  for (final m in mods) {
    onSendKey(m.code, true, extended: m.extended);
  }
  onSendKey(key.code, true, extended: key.extended);
  onSendKey(key.code, false, extended: key.extended);
  for (final m in mods.reversed) {
    onSendKey(m.code, false, extended: m.extended);
  }
}

/// Compact virtual shortcut bar for remote desktop sessions.
///
/// Sticky modifiers (`Ctrl`, `Alt`, `Win`) stay lit until the next key tap or
/// soft-keyboard character, then send the full chord (modifiers down -> key
/// down/up -> modifiers up) and release automatically.
class RemoteDesktopKeybar extends ConsumerWidget {
  const RemoteDesktopKeybar({
    super.key,
    required this.scopeKey,
    required this.protocol,
    required this.enabled,
    required this.onSendKey,
    required this.onSendCtrlAltDelete,
    this.onMouseClick,
    this.onDismissKeyboard,
  });

  final Object scopeKey;
  final RemoteDesktopProtocol protocol;
  final bool enabled;
  final RemoteDesktopSendKey onSendKey;
  final VoidCallback onSendCtrlAltDelete;
  final void Function(int buttons)? onMouseClick;
  final VoidCallback? onDismissKeyboard;

  static RemoteDesktopKey modKey(
    RemoteDesktopStickyMod mod,
    RemoteDesktopProtocol proto,
  ) => switch ((mod, proto)) {
    (RemoteDesktopStickyMod.ctrl, RemoteDesktopProtocol.rdp) =>
      const RemoteDesktopKey(0x1d),
    (RemoteDesktopStickyMod.ctrl, RemoteDesktopProtocol.vnc) =>
      const RemoteDesktopKey(0xffe3),
    (RemoteDesktopStickyMod.alt, RemoteDesktopProtocol.rdp) =>
      const RemoteDesktopKey(0x38),
    (RemoteDesktopStickyMod.alt, RemoteDesktopProtocol.vnc) =>
      const RemoteDesktopKey(0xffe9),
    (RemoteDesktopStickyMod.meta, RemoteDesktopProtocol.rdp) =>
      const RemoteDesktopKey(0x5b, extended: true),
    (RemoteDesktopStickyMod.meta, RemoteDesktopProtocol.vnc) =>
      const RemoteDesktopKey(0xffeb),
  };

  void _sendChord(
    Set<RemoteDesktopStickyMod> activeMods,
    RemoteDesktopKeybarModNotifier notifier,
    RemoteDesktopKey key,
  ) {
    if (!enabled) return;
    sendRemoteDesktopKeyChord(
      activeMods: activeMods,
      protocol: protocol,
      key: key,
      onSendKey: onSendKey,
    );
    notifier.clear();
  }

  RemoteDesktopKey _k(int rdp, int vnc, {bool rdpExtended = false}) =>
      protocol == RemoteDesktopProtocol.rdp
          ? RemoteDesktopKey(rdp, extended: rdpExtended)
          : RemoteDesktopKey(vnc);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeMods = ref.watch(remoteDesktopKeybarModsProvider(scopeKey));
    final modNotifier = ref.read(
      remoteDesktopKeybarModsProvider(scopeKey).notifier,
    );
    if (!enabled && activeMods.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => modNotifier.clear());
    }
    final scheme = Theme.of(context).colorScheme;
    final l10n = context.l10n;

    Widget keyBtn(String label, RemoteDesktopKey key, {String? id}) => _KeyCap(
      key: ValueKey('rd:key:${id ?? label.toLowerCase()}'),
      label: label,
      enabled: enabled,
      active: false,
      onTap: () => _sendChord(activeMods, modNotifier, key),
    );

    Widget modBtn(String label, RemoteDesktopStickyMod mod) => _KeyCap(
      key: ValueKey('rd:key:mod:${mod.name}'),
      label: label,
      enabled: enabled,
      active: activeMods.contains(mod),
      isToggle: true,
      onTap: () => modNotifier.toggle(mod),
    );

    Widget sep() => Container(
      width: 1,
      height: 18,
      margin: const EdgeInsets.symmetric(horizontal: 4),
      color: scheme.outlineVariant.withValues(alpha: 0.45),
    );

    return Material(
      color: scheme.surfaceContainerLowest,
      child: Container(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: scheme.outlineVariant.withValues(alpha: 0.5),
            ),
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              keyBtn('Esc', _k(0x01, 0xff1b)),
              const SizedBox(width: 5),
              keyBtn('Tab', _k(0x0f, 0xff09)),
              sep(),
              modBtn('Ctrl', RemoteDesktopStickyMod.ctrl),
              const SizedBox(width: 5),
              modBtn('Alt', RemoteDesktopStickyMod.alt),
              const SizedBox(width: 5),
              modBtn('Win', RemoteDesktopStickyMod.meta),
              if (onMouseClick case final click?) ...[
                sep(),
                _KeyCap(
                  key: const ValueKey('rd:key:rclick'),
                  label: l10n.remoteDesktopRightClick,
                  enabled: enabled,
                  active: false,
                  onTap: () => click(4),
                ),
                const SizedBox(width: 5),
                _KeyCap(
                  key: const ValueKey('rd:key:mclick'),
                  label: l10n.remoteDesktopMiddleClick,
                  enabled: enabled,
                  active: false,
                  onTap: () => click(2),
                ),
              ],
              sep(),
              keyBtn('←', _k(0x4b, 0xff51, rdpExtended: true), id: 'left'),
              const SizedBox(width: 5),
              keyBtn('↑', _k(0x48, 0xff52, rdpExtended: true), id: 'up'),
              const SizedBox(width: 5),
              keyBtn('↓', _k(0x50, 0xff54, rdpExtended: true), id: 'down'),
              const SizedBox(width: 5),
              keyBtn('→', _k(0x4d, 0xff53, rdpExtended: true), id: 'right'),
              sep(),
              keyBtn('Del', _k(0x53, 0xffff, rdpExtended: true)),
              const SizedBox(width: 5),
              _KeyCap(
                key: const ValueKey('rd:key:cad'),
                label: 'Ctrl+Alt+Del',
                enabled: enabled,
                active: false,
                onTap: () {
                  modNotifier.clear();
                  onSendCtrlAltDelete();
                },
              ),
              if (onDismissKeyboard case final dismiss?) ...[
                sep(),
                _IconKeyCap(
                  key: const ValueKey('rd:key:hide-kb'),
                  icon: Icons.keyboard_hide_outlined,
                  tooltip: l10n.remoteDesktopHideKeyboard,
                  onTap: dismiss,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _IconKeyCap extends StatelessWidget {
  const _IconKeyCap({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: scheme.surfaceContainer,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(6),
          side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.5)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: onTap,
          child: SizedBox(
            height: 30,
            width: 34,
            child: Icon(icon, size: 16, color: scheme.onSurface),
          ),
        ),
      ),
    );
  }
}

class _KeyCap extends StatelessWidget {
  const _KeyCap({
    super.key,
    required this.label,
    required this.enabled,
    required this.active,
    this.isToggle = false,
    required this.onTap,
  });

  final String label;
  final bool enabled;
  final bool active;
  final bool isToggle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = active ? scheme.primary : scheme.surfaceContainer;
    final fg = active ? scheme.onPrimary : scheme.onSurface;
    return Semantics(
      button: true,
      enabled: enabled,
      toggled: isToggle ? active : null,
      child: Opacity(
        opacity: enabled ? 1 : 0.4,
        child: Material(
          color: bg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(6),
            side: active
                ? BorderSide.none
                : BorderSide(
                    color: scheme.outlineVariant.withValues(alpha: 0.5),
                  ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(6),
            onTap: enabled ? onTap : null,
            child: Container(
              height: 30,
              constraints: const BoxConstraints(minWidth: 34),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              alignment: Alignment.center,
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
