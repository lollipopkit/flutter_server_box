import 'dart:convert';

import 'package:server_box/src/rust/api/digest.dart';

/// Deterministic BLAKE3 ids for a server's own route objects, derived from
/// its id: two devices making the same object (a lift of the same v52
/// record, a discovered host) arrive at one id (#2107).
///
/// Fields are joined with a NUL byte (`0x00`), which ids never contain.
abstract final class RouteIds {
  static String _hash(List<String> parts) {
    final bytes = <int>[];
    for (var i = 0; i < parts.length; i++) {
      if (i > 0) bytes.add(0);
      bytes.addAll(utf8.encode(parts[i]));
    }
    return blake3Hex(data: bytes);
  }

  static String sshCredential(String serverId) =>
      _hash([serverId, 'ssh-credential']);

  static String sshCredentialAlt(String serverId) =>
      _hash([serverId, 'ssh-credential-alt']);

  static String sshNode(String serverId, {String? via}) =>
      _hash([serverId, 'ssh-node', via ?? '']);

  static String sshNodeAlt(String serverId, {String? via}) =>
      _hash([serverId, 'ssh-node-alt', via ?? '']);

  static String commandNode(String serverId) =>
      _hash([serverId, 'command-node']);

  static String cloudflareNode(String serverId) =>
      _hash([serverId, 'cloudflare-node']);

  static String tailcatNode(String serverId) =>
      _hash([serverId, 'tailcat-node']);

  static String monitorCredential(String serverId) =>
      _hash([serverId, 'monitor-credential']);

  static String monitorNode(String serverId, {String? via}) =>
      _hash([serverId, 'monitor-node', via ?? '']);

  static String monitorNodeAlt(String serverId, {String? via}) =>
      _hash([serverId, 'monitor-node-alt', via ?? '']);

  static String localNode(String serverId) => _hash([serverId, 'local-node']);

  static String proxyNode(String proxyId) => proxyId;

  static String proxyCredential(String proxyId) =>
      _hash(['proxy-credential', proxyId]);

  static String tailscaleNode(String accountId) =>
      _hash(['tailscale', accountId]);
}
