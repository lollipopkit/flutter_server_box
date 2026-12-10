import 'package:server_box/core/tailscale/engine.dart';
import 'package:server_box/data/model/bmc/bmc_target.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';

/// Every string this install knows to be the user's, and what replaces it.
///
/// Precise rather than pattern-based, which is the whole point. A regex for
/// "things that look like a host" both misses — a machine called `nas` is not
/// a pattern — and overreaches, since a package name in a stack trace looks
/// like a domain. The app holds the actual records, so it can replace exactly
/// the strings that came out of them.
///
/// **Two readers want opposite things from the same text.** In the Logs page
/// the user needs to see which machine a line is about; in an issue, or in an
/// uploaded crash report, nobody may. Substitution is what separates them, and
/// it belongs here rather than at the point the line was written.
///
/// Numbered rather than hashed. A reader following one server through a log
/// needs to see the same token twice; they do not need it to mean anything.
abstract final class KnownIdentifiers {
  /// The identifiers of [servers], [nodes], [credentials], [bmcTargets], and
  /// [tailscaleAccounts], in the order they are stored (#2107).
  static Map<String, String> of(
    List<Spi> servers, {
    List<Node> nodes = const [],
    List<route.Credential> credentials = const [],
    List<BmcTarget> bmcTargets = const [],
    List<TailscaleAccount> tailscaleAccounts = const [],
    Map<String, TailscaleNodeState> tailscaleStates = const {},
  }) {
    final out = <String, String>{};
    final serverNumbers = <String, int>{};
    for (var i = 0; i < servers.length; i++) {
      final spi = servers[i];
      final n = i + 1;
      serverNumbers[spi.id] = n;
      _add(out, spi.name, '<server-$n>');
      // TODO(#2107): remove legacy Spi fallback once PR 7 drops derived getters.
      final ssh = spi.ssh;
      _add(out, ssh?.ip, '<host-$n>');
      _add(out, ssh?.tailcatAddress, '<tailcat-$n>');
      _add(out, ssh?.tailcatDerpMapUrl, '<derp-$n>');
      _add(out, _hostOf(ssh?.tailcatDerpMapUrl), '<derp-$n>');
      _add(out, ssh?.user, '<user-$n>');
      // Both the address as configured and the host inside it: a message may
      // quote the whole URL, and a dio or socket error names the host alone.
      // Longest-first ordering in [substitute] keeps the two from colliding.
      _add(out, spi.monitorHttp?.addr, '<agent-$n>');
      _add(out, _hostOf(spi.monitorHttp?.addr), '<agent-$n>');
      _add(out, spi.monitorHttp?.fallbackAddr, '<agent-$n>');
      _add(out, _hostOf(spi.monitorHttp?.fallbackAddr), '<agent-$n>');
    }
    var nextStandalone = servers.length + 1;
    for (final node in nodes) {
      final n = serverNumbers[node.ownerServerId] ?? nextStandalone++;
      switch (node) {
        case SshNode():
          _add(out, node.name, '<node-$n>');
          _add(out, node.host, '<host-$n>');
        case MonitorNode():
          _add(out, node.name, '<node-$n>');
          final url = node.url.toString();
          _add(out, url, '<agent-$n>');
          _add(out, _hostOf(url), '<agent-$n>');
        case ProxyNode():
          _add(out, node.name, '<proxy-name-$n>');
          _add(out, node.host, '<proxy-$n>');
        case TailcatNode():
          _add(out, node.name, '<node-$n>');
          _add(out, node.address, '<tailcat-$n>');
          _add(out, node.derpMapUrl, '<derp-$n>');
          _add(out, _hostOf(node.derpMapUrl), '<derp-$n>');
        case CommandNode():
          _add(out, node.name, '<node-$n>');
          _add(out, node.command, '<cmd-$n>');
        case TailscaleNode() || LocalNode():
          _add(out, node.name, '<node-$n>');
      }
    }
    for (final cred in credentials) {
      final n = serverNumbers[cred.ownerServerId] ?? nextStandalone++;
      _add(out, cred.name, '<cred-$n>');
      switch (cred) {
        case route.SshCredential():
          _add(out, cred.user, '<user-$n>');
        case route.ProxyCredential():
          _add(out, cred.user, '<proxy-user-$n>');
        case route.MonitorCredential():
          break;
      }
    }
    for (final bmc in bmcTargets) {
      final n = serverNumbers[bmc.serverId] ?? nextStandalone++;
      _add(out, bmc.name, '<bmc-name-$n>');
      _add(out, bmc.addr, '<bmc-$n>');
      _add(out, _hostOf(bmc.addr), '<bmc-$n>');
    }
    final seenStateIds = <String>{};
    for (var i = 0; i < tailscaleAccounts.length; i++) {
      final account = tailscaleAccounts[i];
      final n = i + 1;
      _add(out, account.name, '<tailscale-$n>');
      _add(out, account.hostname, '<tailscale-host-$n>');
      _add(out, account.controlUrl, '<tailscale-ctrl-$n>');
      _add(out, _hostOf(account.controlUrl), '<tailscale-ctrl-$n>');
      _add(out, account.authKey, '<tailscale-key-$n>');
      if (tailscaleStates[account.id] case final state?) {
        seenStateIds.add(account.id);
        _addTailscaleState(out, state, n);
      }
    }
    var nextTsState = tailscaleAccounts.length + 1;
    for (final entry in tailscaleStates.entries) {
      if (seenStateIds.contains(entry.key)) continue;
      _addTailscaleState(out, entry.value, nextTsState++);
    }
    return out;
  }

  static void _addTailscaleState(
    Map<String, String> out,
    TailscaleNodeState state,
    int n,
  ) {
    _add(out, state.tailnet, '<tailscale-tailnet-$n>');
    _add(out, state.selfName, '<tailscale-self-$n>');
    _add(out, state.selfDnsName, '<tailscale-dns-$n>');
    _add(out, state.authUrl, '<tailscale-auth-$n>');
    _add(out, _hostOf(state.authUrl), '<tailscale-auth-host-$n>');
    for (var j = 0; j < state.ips.length; j++) {
      _add(out, state.ips[j], '<tailscale-ip-$n-${j + 1}>');
    }
  }

  /// Applies [identifiers] to [text] in a single pass, longest match first.
  ///
  /// One pass, and that is the point rather than an optimisation. Replacing
  /// key by key means each pass can match inside a placeholder an earlier pass
  /// wrote: with servers named `prod-server` and `server`, the first becomes
  /// `<server-1>`, and the second's pass then rewrites the `server` inside it
  /// into `<<server-2>-1>`. The same happens to anything named `host`, `user`
  /// or `agent`. A scan over the original text can only match the original
  /// text.
  ///
  /// Longest first is still needed, for a different overlap: a machine called
  /// `db` and one called `db-prod` both match at the same position, and the
  /// short one winning would leave `<server-1>-prod` — still disclosing
  /// `-prod`, and no longer showing that two lines named different machines.
  /// Alternation in a Dart regex is ordered, so sorting decides it.
  static String substitute(String text, Map<String, String> identifiers) {
    if (identifiers.isEmpty || text.isEmpty) return text;
    final keys = identifiers.keys.toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    final pattern = RegExp(keys.map(RegExp.escape).join('|'));
    return text.replaceAllMapped(
      pattern,
      (m) => identifiers[m[0]] ?? m[0]!,
    );
  }

  /// Too short to substitute safely is left alone: a two-character name occurs
  /// inside ordinary words, and replacing it would corrupt the log rather than
  /// redact it. Such a name identifies little in any case.
  static void _add(Map<String, String> out, String? value, String replacement) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.length < 3) return;
    // First writer wins: the same string configured on two servers is one
    // machine as far as a reader is concerned, and renumbering it per record
    // would say it was two.
    out.putIfAbsent(trimmed, () => replacement);
  }

  /// The host inside a configured address, or null when there is not one.
  ///
  /// An address is stored as the user typed it — with a scheme for the agent
  /// and the BMC, sometimes with a port, sometimes neither. Anything that does
  /// not parse as a URL with a host contributes nothing here and is dropped;
  /// the address itself is already a key.
  static String? _hostOf(String? addr) {
    if (addr == null || addr.isEmpty) return null;
    final host = Uri.tryParse(addr.trim())?.host;
    return host == null || host.isEmpty ? null : host;
  }
}
