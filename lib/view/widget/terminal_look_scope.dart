import 'package:material_ui/material_ui.dart';
import 'package:server_box/data/res/terminal.dart';
import 'package:server_box/data/res/terminal_palettes.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/data/terminal/terminal_session.dart';

/// Listens to terminal appearance settings, resolves [TerminalLookData]
/// against the ambient app theme, and optionally adapts the descendant [Theme]
/// via `buildAppTheme` when the terminal is pinned opposite to the app's
/// brightness.
///
/// The look is always resolved from the *outer* `BuildContext` before any
/// cross-brightness [Theme] wrapper is inserted, so `termFollowAppBg` compares
/// against the real app brightness while descendants (AppBar, tmux bar, Mosh
/// banner, connection overlay, metrics bar, virtual key indicators, scrollbars)
/// receive the adapted theme.
class TerminalLookScope extends StatefulWidget {
  const TerminalLookScope({
    super.key,
    this.adaptTheme = true,
    required this.builder,
  });

  final bool adaptTheme;
  final Widget Function(BuildContext context, TerminalLookData look) builder;

  @override
  State<TerminalLookScope> createState() => _TerminalLookScopeState();
}

class _TerminalLookScopeState extends State<TerminalLookScope> {
  late final _listenable = TerminalPalettes.listenableOf(Stores.setting);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _listenable,
      builder: (context, _) {
        final look = TerminalLook.resolve(context);
        if (!widget.adaptTheme) {
          return widget.builder(context, look);
        }
        // Keep the same `Theme` + `Builder` shape in both matching and opposite
        // brightness so toggling `termTheme` updates the subtree in place
        // instead of unmounting and remounting `TerminalView`.
        return Theme(
          data: TerminalLook.chromeThemeOf(context, brightness: look.brightness),
          child: Builder(builder: (inner) => widget.builder(inner, look)),
        );
      },
    );
  }
}

/// Keeps [TerminalSession.colorScheme] on the terminal's look, for the
/// sessions no view shows. Above every page, where the app's theme and the
/// terminal settings both reach.
class TerminalColorSchemeSync extends StatelessWidget {
  const TerminalColorSchemeSync({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TerminalLookScope(
      adaptTheme: false,
      builder: (_, look) {
        TerminalSession.colorScheme.value = look.theme.toColorScheme();
        return child;
      },
    );
  }
}
