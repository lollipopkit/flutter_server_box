import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/ssh/config.dart';
import 'package:server_box/core/ssh_discovery/ssh_discovery.dart';
import 'package:server_box/data/model/route/legacy_spi.dart';

/// The `Host` entries of `~/.ssh/config`, with the `ProxyJump` hops each one
/// needs.
final class SshConfigDiscovery implements SshDiscovery {
  const SshConfigDiscovery();

  static const _path = '~/.ssh/config';

  /// Where the file can be: a desktop. One the sandboxed macOS build cannot
  /// see is still offered, to be picked by hand.
  static Future<bool> isAvailable() async {
    if (!isDesktop) return false;
    final (_, exists) = await SSHConfig.configExistsAsync();
    return exists;
  }

  @override
  String get id => 'ssh_config';

  @override
  String get label => l10n.sshConfig;

  @override
  IconData get icon => Icons.terminal;

  @override
  bool get auto => true;

  @override
  SshDiscoveryCredential? get credential => null;

  @override
  Future<String?> scope() async => _path;

  @override
  Future<SshDiscoveryRun> discover({String? input}) async {
    final List<LegacySpiData> servers;
    try {
      servers = await SSHConfig.parseConfig(input);
    } on FileSystemException catch (e) {
      if (!isPermissionDeniedError(e)) {
        rethrow;
      }
      throw SshDiscoveryException(
        l10n.sshConfigPermissionDenied,
        tip: l10n.sshConfigManualSelect,
        needsFile: true,
      );
    }
    return (hosts: hostsOf(servers), scope: input ?? _path);
  }

  /// Whether [e] represents an OS-level permission error (`PathAccessException`,
  /// POSIX `EPERM`/`EACCES`, or Windows `ERROR_ACCESS_DENIED`).
  @visibleForTesting
  static bool isPermissionDeniedError(
    FileSystemException e, {
    bool? isWindows,
  }) {
    if (e is PathAccessException) return true;
    final code = e.osError?.errorCode;
    if (code == null) return false;
    final windows = isWindows ?? Platform.isWindows;
    return windows ? code == 5 : (code == 1 || code == 13);
  }

  /// One host per server, each carrying the servers its jumps name.
  @visibleForTesting
  static List<DiscoveredSshHost> hostsOf(List<LegacySpiData> servers) {
    final byId = {for (final s in servers) s.base.id: s};
    List<LegacySpiData> via(LegacySpiData data, Set<String> seen) => [
      for (final id in data.ssh?.resolvedJumpIds ?? const <String>[])
        if (byId[id] case final jump? when seen.add(id)) ...[
          ...via(jump, seen),
          jump,
        ],
    ];
    return [
      for (final s in servers)
        DiscoveredSshHost(
          key: s.base.name,
          server: s,
          detail: [
            if (s.ssh?.resolvedJumpIds.isNotEmpty ?? false)
              'ProxyJump ${s.ssh!.resolvedJumpIds.map((id) => byId[id]?.base.name ?? id).join(',')}',
            if (s.ssh?.proxyCommand case final cmd?) 'ProxyCommand $cmd',
          ].join(' · ').selfNotEmptyOrNull,
          via: via(s, {s.base.id}),
          userKnown: true,
        ),
    ];
  }
}
