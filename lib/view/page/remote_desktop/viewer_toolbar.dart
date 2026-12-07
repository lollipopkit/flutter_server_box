import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/server/remote_desktop.dart';
import 'package:server_box/data/provider/remote_desktop.dart';
import 'package:server_box/src/rust/api/remote_desktop.dart' as ffi;
import 'package:server_box/view/page/remote_desktop/geometry.dart';
import 'package:server_box/view/page/remote_desktop/input.dart';

/// Where the session on screen sits among the open ones, and what opens the
/// rest.
typedef RemoteDesktopSwitcher = ({
  int position,
  int total,
  VoidCallback onTap,
});

enum RemoteDesktopTouchMode { trackpad, direct }

/// Every tab's bar for [RemoteDesktopViewer] — see [SwitcherBar].
class RemoteDesktopViewerToolbar extends StatelessWidget {
  const RemoteDesktopViewerToolbar({
    super.key,
    required this.session,
    required this.fullScreen,
    required this.showName,
    required this.switcher,
    required this.scaleMode,
    required this.customScale,
    required this.touchMode,
    required this.viewOnlyKey,
    required this.keyboardKey,
    required this.moreKey,
    required this.onToggleViewOnly,
    required this.onShowKeyboard,
    required this.onSetScaleMode,
    required this.onSetCustomScale,
    required this.onToggleFullScreen,
    required this.onSendClipboard,
    required this.onSendCtrlAltDelete,
    required this.onToggleTouchMode,
    required this.onReconnect,
    required this.onCloseSession,
    this.keybarOpen = false,
    this.onToggleKeybar,
    this.onCollapseHud,
  });

  final RemoteDesktopSessionView session;
  final bool fullScreen;
  final bool showName;
  final RemoteDesktopSwitcher? switcher;
  final RemoteDesktopScaleMode scaleMode;
  final double customScale;
  final RemoteDesktopTouchMode touchMode;
  final GlobalKey viewOnlyKey;
  final GlobalKey keyboardKey;
  final GlobalKey moreKey;
  final VoidCallback onToggleViewOnly;
  final VoidCallback onShowKeyboard;
  final ValueChanged<RemoteDesktopScaleMode> onSetScaleMode;
  final ValueChanged<double> onSetCustomScale;
  final VoidCallback onToggleFullScreen;
  final VoidCallback onSendClipboard;
  final VoidCallback onSendCtrlAltDelete;
  final VoidCallback onToggleTouchMode;
  final VoidCallback onReconnect;
  final VoidCallback onCloseSession;
  final bool keybarOpen;
  final VoidCallback? onToggleKeybar;
  final VoidCallback? onCollapseHud;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final connected =
        session.connectionState == ffi.RemoteDesktopConnectionState.connected;
    final input = connected && !session.viewOnly;

    return Material(
      color: scheme.surface,
      child: SwitcherBar(
        switcher: showName
            ? SessionSwitcherLabel(
                name: session.profile.name,
                position: switcher?.position,
                total: switcher?.total ?? 0,
                leading: _connectionDot(context, session.connectionState),
                onTap: switcher?.onTap,
              )
            : Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(left: 17),
                  child: _connectionDot(context, session.connectionState),
                ),
              ),
        // Most needed first: what does not fit folds into the menu from the
        // end.
        actions: [
          if (isMobile)
            BarAction(
              icon: touchMode == RemoteDesktopTouchMode.trackpad
                  ? Icons.mouse
                  : Icons.touch_app,
              label: touchMode == RemoteDesktopTouchMode.trackpad
                  ? l10n.remoteDesktopUseDirectPointer
                  : l10n.remoteDesktopUseTouchpadPointer,
              onTap: onToggleTouchMode,
            ),
          BarAction(
            key: viewOnlyKey,
            icon: session.viewOnly ? Icons.lock : Icons.lock_open,
            label: session.viewOnly
                ? l10n.remoteDesktopDisableViewOnly
                : l10n.remoteDesktopViewOnly,
            // Locked is the exception: input is not reaching the desktop.
            color: session.viewOnly ? scheme.primary : null,
            onTap: onToggleViewOnly,
          ),
          BarAction(
            key: keyboardKey,
            icon: Icons.keyboard,
            label: l10n.remoteDesktopShowKeyboard,
            onTap: session.viewOnly ? null : onShowKeyboard,
          ),
          if (onToggleKeybar != null)
            BarAction(
              icon: Icons.keyboard_alt_outlined,
              label: l10n.remoteDesktopShortcuts,
              color: keybarOpen ? scheme.primary : null,
              onTap: session.viewOnly ? null : onToggleKeybar,
            ),
          _scaleAction(context),
          BarAction(
            icon: fullScreen ? Icons.fullscreen_exit : Icons.fullscreen,
            label: fullScreen
                ? l10n.remoteDesktopExitFullScreen
                : l10n.remoteDesktopFullScreen,
            onTap: onToggleFullScreen,
          ),
          if (fullScreen && onCollapseHud != null)
            BarAction(
              icon: Icons.keyboard_arrow_up,
              label: l10n.remoteDesktopHideToolbar,
              onTap: onCollapseHud,
            ),
          BarAction(
            icon: Icons.content_paste,
            label: l10n.remoteDesktopSendClipboardText,
            onTap: input ? onSendClipboard : null,
          ),
        ],
        menuKey: moreKey,
        menuLabel: l10n.remoteDesktopMoreControls,
        menu: () => [
          ContextMenuAction(
            text: l10n.remoteDesktopSendCtrlAltDelete,
            icon: Icons.keyboard_command_key,
            enabled: input,
            onTap: onSendCtrlAltDelete,
          ),
          ContextMenuAction(
            text: l10n.remoteDesktopReconnect,
            icon: Icons.refresh,
            onTap: onReconnect,
          ),
          ContextMenuAction(
            text: l10n.remoteDesktopCloseSession,
            icon: Icons.link_off,
            destructive: true,
            onTap: onCloseSession,
          ),
        ],
      ),
    );
  }

  /// Fit, actual size and the zoom steps are one choice, so one button: its
  /// icon says which is in effect, the menu ticks it.
  BarAction _scaleAction(BuildContext context) {
    final l10n = context.l10n;
    ContextMenuAction item(
      String text,
      bool current,
      VoidCallback onTap,
    ) => ContextMenuAction(text: text, checked: current, onTap: onTap);
    final custom = scaleMode == RemoteDesktopScaleMode.custom;
    return BarAction.menu(
      label: switch (scaleMode) {
        RemoteDesktopScaleMode.fit => l10n.remoteDesktopFitToWindow,
        RemoteDesktopScaleMode.actual => l10n.remoteDesktopActualSize,
        RemoteDesktopScaleMode.custom =>
          '${l10n.remoteDesktopZoom} ${(customScale * 100).round()}%',
      },
      icon: switch (scaleMode) {
        RemoteDesktopScaleMode.fit => Icons.fit_screen,
        RemoteDesktopScaleMode.actual => Icons.crop_free,
        RemoteDesktopScaleMode.custom => Icons.zoom_in,
      },
      menu: () => [
        item(
          l10n.remoteDesktopFitToWindow,
          scaleMode == RemoteDesktopScaleMode.fit,
          () => onSetScaleMode(RemoteDesktopScaleMode.fit),
        ),
        item(
          l10n.remoteDesktopActualSize,
          scaleMode == RemoteDesktopScaleMode.actual,
          () => onSetScaleMode(RemoteDesktopScaleMode.actual),
        ),
        for (final zoom in const [0.5, 0.75, 1.25, 1.5, 2.0])
          item(
            '${(zoom * 100).round()}%',
            custom && customScale == zoom,
            () => onSetCustomScale(zoom),
          ),
      ],
    );
  }

  Widget _connectionDot(
    BuildContext context,
    ffi.RemoteDesktopConnectionState state,
  ) {
    final l10n = context.l10n;
    final color = switch (state) {
      ffi.RemoteDesktopConnectionState.connected => Colors.green,
      ffi.RemoteDesktopConnectionState.connecting ||
      ffi.RemoteDesktopConnectionState.reconnecting => Colors.orange,
      ffi.RemoteDesktopConnectionState.disconnected => Colors.red,
    };
    return Tooltip(
      message: switch (state) {
        ffi.RemoteDesktopConnectionState.connected =>
          l10n.remoteDesktopConnected,
        ffi.RemoteDesktopConnectionState.connecting =>
          l10n.remoteDesktopConnecting,
        ffi.RemoteDesktopConnectionState.reconnecting =>
          l10n.remoteDesktopReconnecting,
        ffi.RemoteDesktopConnectionState.disconnected =>
          l10n.remoteDesktopDisconnected,
      },
      child: Container(
        width: 9,
        height: 9,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
    );
  }
}

/// Compact floating pill shown in fullscreen mode when the toolbar is hidden.
class RemoteDesktopFullscreenHudPill extends StatelessWidget {
  const RemoteDesktopFullscreenHudPill({
    super.key,
    required this.name,
    required this.connectionState,
    required this.onExpand,
  });

  final String name;
  final ffi.RemoteDesktopConnectionState connectionState;
  final VoidCallback onExpand;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final color = switch (connectionState) {
      ffi.RemoteDesktopConnectionState.connected => Colors.green,
      ffi.RemoteDesktopConnectionState.connecting ||
      ffi.RemoteDesktopConnectionState.reconnecting => Colors.orange,
      ffi.RemoteDesktopConnectionState.disconnected => Colors.red,
    };
    final stateLabel = switch (connectionState) {
      ffi.RemoteDesktopConnectionState.connected => l10n.remoteDesktopConnected,
      ffi.RemoteDesktopConnectionState.connecting => l10n.remoteDesktopConnecting,
      ffi.RemoteDesktopConnectionState.reconnecting =>
        l10n.remoteDesktopReconnecting,
      ffi.RemoteDesktopConnectionState.disconnected =>
        l10n.remoteDesktopDisconnected,
    };
    return Semantics(
      button: true,
      label: '$name, $stateLabel, ${l10n.remoteDesktopMoreControls}',
      child: Tooltip(
        message: '$name · $stateLabel',
        child: Material(
          color: scheme.surface.withValues(alpha: 0.90),
          shape: StadiumBorder(
            side: BorderSide(
              color: scheme.outlineVariant.withValues(alpha: 0.55),
            ),
          ),
          elevation: 4,
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: onExpand,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 7),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 160),
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.keyboard_arrow_down, size: 16),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> sendRemoteDesktopClipboard(
  BuildContext context,
  RemoteDesktopSessions notifier,
  RemoteDesktopSessionView session,
) async {
  if (session.profile.protocol == RemoteDesktopProtocol.vnc) {
    final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    if (text != null && text.runes.any((rune) => rune > 0xff)) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.l10n.remoteDesktopVncClipboardLatin1Only),
          ),
        );
      }
      return;
    }
  }
  await notifier.sendClipboard(session.id);
}

void sendRemoteDesktopCtrlAltDelete(
  RemoteDesktopSessions notifier,
  RemoteDesktopSessionView session,
) {
  final keys = session.profile.protocol == RemoteDesktopProtocol.rdp
      ? const [
          RemoteDesktopKey(0x1d),
          RemoteDesktopKey(0x38),
          RemoteDesktopKey(0x53, extended: true),
        ]
      : const [
          RemoteDesktopKey(0xffe3),
          RemoteDesktopKey(0xffe9),
          RemoteDesktopKey(0xffff),
        ];
  for (final key in keys) {
    notifier.sendKey(session.id, key.code, true, extended: key.extended);
  }
  for (final key in keys.reversed) {
    notifier.sendKey(session.id, key.code, false, extended: key.extended);
  }
}

/// Hidden 1x1 text field that receives soft-keyboard / IME input and forwards
/// committed text to the remote desktop session.
class RemoteDesktopImeField extends StatelessWidget {
  const RemoteDesktopImeField({
    super.key,
    required this.focusNode,
    required this.controller,
    required this.viewOnly,
    required this.onText,
  });

  final FocusNode focusNode;
  final TextEditingController controller;
  final bool viewOnly;
  final ValueChanged<String> onText;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 1,
    height: 1,
    child: Opacity(
      opacity: 0,
      child: TextField(
        focusNode: focusNode,
        controller: controller,
        autocorrect: false,
        enableSuggestions: false,
        onChanged: (text) {
          if (text.isNotEmpty && !viewOnly) onText(text);
          controller.clear();
        },
      ),
    ),
  );
}

int remoteDesktopButtonMask(int buttons) {
  var mask = 0;
  if (buttons & kPrimaryMouseButton != 0) mask |= 1;
  if (buttons & kMiddleMouseButton != 0) mask |= 2;
  if (buttons & kSecondaryMouseButton != 0) mask |= 4;
  return mask;
}

void sendRemoteDesktopWheel(
  RemoteDesktopSessions notifier,
  String sessionId,
  Offset point,
  Offset delta,
) {
  notifier.sendWheel(
    sessionId,
    point.dx.round(),
    point.dy.round(),
    deltaX: (-delta.dx * 8).round(),
    deltaY: (-delta.dy * 8).round(),
  );
}

Future<void> toggleRemoteDesktopFullScreen(
  BuildContext context, {
  required bool fullScreen,
  required WidgetBuilder pageBuilder,
}) async {
  if (fullScreen) {
    Navigator.of(context).pop();
    return;
  }
  if (isMobile) {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }
  if (!context.mounted) return;
  await Navigator.of(context).push<void>(AppPageRoute(builder: pageBuilder));
}
