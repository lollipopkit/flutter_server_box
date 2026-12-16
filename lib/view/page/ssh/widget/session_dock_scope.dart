import 'package:flutter/widgets.dart';

/// Builds the narrow-layout session switcher dock.
///
/// [safeBottom] is `true` when the dock sits at the bottom edge of the screen
/// (no virtual keys underneath it) and `false` when anchored directly above
/// virtual keys.
///
/// [active] is `true` only on the currently visible tab; inactive kept-alive
/// tabs render a height-matched placeholder so tab switches never change
/// terminal height (avoiding spurious PTY resizes) and never duplicate dock
/// keys or listeners.
typedef TerminalSessionDockBuilder = Widget Function(
  BuildContext context, {
  required bool safeBottom,
  required bool active,
});

/// Provides the narrow-layout session switcher dock to embedded [SSHPage]
/// descendants so they can anchor it directly above their virtual keys and
/// animate it in and out via [Reveal].
final class TerminalSessionDockScope extends InheritedWidget {
  const TerminalSessionDockScope({
    super.key,
    required this.dockBuilder,
    required this.visible,
    required super.child,
  });

  /// Builds the dock content in narrow-layout tab view, or `null` in wide
  /// split view / when there are no sessions (immediately removing the dock
  /// without a collapse animation). Kept non-null while [visible] toggles on
  /// software keyboard open/close so [Reveal] can animate smoothly.
  final TerminalSessionDockBuilder? dockBuilder;

  /// Whether the dock should be revealed (false while the software keyboard is
  /// open).
  final bool visible;

  static TerminalSessionDockScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TerminalSessionDockScope>();

  @override
  bool updateShouldNotify(TerminalSessionDockScope oldWidget) =>
      oldWidget.dockBuilder != dockBuilder || oldWidget.visible != visible;
}
