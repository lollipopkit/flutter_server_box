import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/data/model/server/remote_desktop.dart';
import 'package:server_box/view/page/remote_desktop/input.dart';

typedef RemoteDesktopSendKey = void Function(
  int code,
  bool down, {
  bool extended,
});

enum _StickyMod { ctrl, alt, meta }

final class _KeybarModNotifier extends Notifier<Set<_StickyMod>> {
  _KeybarModNotifier(this._scopeKey);

  // ignore: unused_field
  final Object _scopeKey;

  @override
  Set<_StickyMod> build() => const {};

  void toggle(_StickyMod mod) {
    final next = Set<_StickyMod>.of(state);
    if (!next.remove(mod)) next.add(mod);
    state = Set.unmodifiable(next);
  }

  void clear() {
    if (ref.mounted && state.isNotEmpty) state = const {};
  }
}

final _keybarModProvider = NotifierProvider.autoDispose
    .family<_KeybarModNotifier, Set<_StickyMod>, Object>(
      _KeybarModNotifier.new,
    );

/// Compact virtual shortcut bar for remote desktop sessions.
///
/// Sticky modifiers (`Ctrl`, `Alt`, `Win`) stay lit until the next key tap,
/// then send the full chord (modifiers down -> key down/up -> modifiers up)
/// and release automatically.
class RemoteDesktopKeybar extends ConsumerWidget {
  const RemoteDesktopKeybar({
    super.key,
    required this.scopeKey,
    required this.protocol,
    required this.enabled,
    required this.onSendKey,
    required this.onSendCtrlAltDelete,
  });

  final Object scopeKey;
  final RemoteDesktopProtocol protocol;
  final bool enabled;
  final RemoteDesktopSendKey onSendKey;
  final VoidCallback onSendCtrlAltDelete;

  static RemoteDesktopKey _modKey(_StickyMod mod, RemoteDesktopProtocol proto) =>
      switch ((mod, proto)) {
        (_StickyMod.ctrl, RemoteDesktopProtocol.rdp) => const RemoteDesktopKey(0x1d),
        (_StickyMod.ctrl, RemoteDesktopProtocol.vnc) => const RemoteDesktopKey(0xffe3),
        (_StickyMod.alt, RemoteDesktopProtocol.rdp) => const RemoteDesktopKey(0x38),
        (_StickyMod.alt, RemoteDesktopProtocol.vnc) => const RemoteDesktopKey(0xffe9),
        (_StickyMod.meta, RemoteDesktopProtocol.rdp) =>
          const RemoteDesktopKey(0x5b, extended: true),
        (_StickyMod.meta, RemoteDesktopProtocol.vnc) => const RemoteDesktopKey(0xffeb),
      };

  void _sendChord(
    Set<_StickyMod> activeMods,
    _KeybarModNotifier notifier,
    RemoteDesktopKey key,
  ) {
    if (!enabled) return;
    final mods = [for (final m in activeMods) _modKey(m, protocol)];
    for (final m in mods) {
      onSendKey(m.code, true, extended: m.extended);
    }
    onSendKey(key.code, true, extended: key.extended);
    onSendKey(key.code, false, extended: key.extended);
    for (final m in mods.reversed) {
      onSendKey(m.code, false, extended: m.extended);
    }
    notifier.clear();
  }

  RemoteDesktopKey _k(int rdp, int vnc, {bool rdpExtended = false}) =>
      protocol == RemoteDesktopProtocol.rdp
          ? RemoteDesktopKey(rdp, extended: rdpExtended)
          : RemoteDesktopKey(vnc);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeMods = ref.watch(_keybarModProvider(scopeKey));
    final modNotifier = ref.read(_keybarModProvider(scopeKey).notifier);
    if (!enabled && activeMods.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => modNotifier.clear());
    }
    final scheme = Theme.of(context).colorScheme;

    Widget keyBtn(String label, RemoteDesktopKey key, {String? id}) => _KeyCap(
      key: ValueKey('rd:key:${id ?? label.toLowerCase()}'),
      label: label,
      enabled: enabled,
      active: false,
      onTap: () => _sendChord(activeMods, modNotifier, key),
    );

    Widget modBtn(String label, _StickyMod mod) => _KeyCap(
      key: ValueKey('rd:key:mod:${mod.name}'),
      label: label,
      enabled: enabled,
      active: activeMods.contains(mod),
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
              modBtn('Ctrl', _StickyMod.ctrl),
              const SizedBox(width: 5),
              modBtn('Alt', _StickyMod.alt),
              const SizedBox(width: 5),
              modBtn('Win', _StickyMod.meta),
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
            ],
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
    required this.onTap,
  });

  final String label;
  final bool enabled;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = active ? scheme.primary : scheme.surfaceContainer;
    final fg = active ? scheme.onPrimary : scheme.onSurface;
    return Opacity(
      opacity: enabled ? 1 : 0.4,
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(6),
          side: active
              ? BorderSide.none
              : BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.5)),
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
    );
  }
}
