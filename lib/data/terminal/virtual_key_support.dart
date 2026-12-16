import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/data/model/route/node.dart' show NodeKind;
import 'package:server_box/data/model/server/monitor/monitor_capabilities.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/terminal/shell_backend.dart';
import 'package:server_box/data/model/terminal/virtual_key.dart';
import 'package:server_box/data/terminal/terminal_source.dart';

/// Resolves whether tmux is supported for a terminal session (from its live
/// [backend] when connected, or predicted from [agentCapabilities] and Mosh
/// configuration before connecting). Returns `null` to defer to
/// [VirtualKeySupport.worksOn]'s source-based fallback.
bool? resolveTerminalTmuxSupport({
  required ShellBackend? backend,
  required Spi? spi,
  required bool shellUsesAgent,
  bool bypassMosh = false,
  MonitorCapabilities? agentCapabilities,
}) {
  if (backend != null) return backend.supportsTmux;
  if (shellUsesAgent) {
    return agentCapabilities?.features.contains(MonitorFeature.tmuxControl) ??
        false;
  }
  if (spi != null &&
      spi.sshUsage?.moshEnabled == true &&
      !bypassMosh &&
      SpiRouteQuery.primarySshNodeOf(spi)?.via == null) {
    return false;
  }
  return null;
}

extension VirtualKeySupport on VirtualKey {
  /// Whether a terminal on [source] can do what this key does.
  ///
  /// Some of these keys act on a *server*, and on a shell that is not on one
  /// they returned without a word: the strip drew them, they took a tap, and
  /// nothing happened. The strip now draws them disabled. Answered here beside
  /// the rest of what a key is, rather
  /// than in the page that draws them, so the toolbar and the strip cannot
  /// come to different conclusions about the same button.
  bool worksOn(
    TerminalSource source, {
    bool shellUsesAgent = false,
    bool? supportsTmux,
    String? connectedSshUser,
  }) {
    final spi = switch (source) {
      ServerSource(:final spi) => spi,
      LocalSource() || ConsoleSource() => null,
    };
    return switch (this) {
      // Opens the files of the server this shell is on. This device has its own
      // browser, in the files tab.
      VirtualKey.sftp => spi != null,
      // Inserts the password stored for this server. There is none for a shell
      // that is not on one, none worth inserting for a session already root, and
      // none at all on a server reached only through its monitor agent.
      VirtualKey.sudo =>
        spi != null &&
            !shellUsesAgent &&
            SpiRouteQuery.hasEnabledKind(spi, NodeKind.ssh) &&
            (connectedSshUser != null
                ? connectedSshUser != 'root'
                : !SpiRouteQuery.isRootUserOf(spi)),
      VirtualKey.tmux =>
        supportsTmux ??
        switch (source) {
          // TODO: iOS once the guest's realfs reports its files as root's; see
          // `IulShellBackend.supportsTmux`.
          LocalSource() => !isWindows && !isIOS,
          ServerSource(:final spi) when SpiRouteQuery.isLocalServer(spi) =>
            !isWindows,
          ServerSource(:final spi) =>
            SpiRouteQuery.hasEnabledKind(spi, NodeKind.ssh) && !shellUsesAgent,
          ConsoleSource() => false,
        },
      // Everything else is the terminal's own — keys, modifiers,
      // the IME, and snippets, which are a script typed into whatever is there.
      _ => true,
    };
  }
}
