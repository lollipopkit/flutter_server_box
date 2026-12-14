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
/// descendants so they can anchor it directly above their virtual keys.
final class TerminalSessionDockScope extends InheritedWidget {
  const TerminalSessionDockScope({
    super.key,
    required this.dockBuilder,
    required super.child,
  });

  /// The dock builder when the dock should be shown, or `null` when hidden
  /// (wide split view, no sessions, or software keyboard open).
  final TerminalSessionDockBuilder? dockBuilder;

  static TerminalSessionDockBuilder? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<TerminalSessionDockScope>()
      ?.dockBuilder;

  @override
  bool updateShouldNotify(TerminalSessionDockScope oldWidget) =>
      oldWidget.dockBuilder != dockBuilder;
}
