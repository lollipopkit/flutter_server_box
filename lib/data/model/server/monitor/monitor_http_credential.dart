import 'package:json_annotation/json_annotation.dart';

part 'monitor_http_credential.g.dart';

/// How a server reached its agent before routes (#2107): read from old
/// records, backups and shares (`LegacySpi`), which the migration turns into
/// `MonitorNode`s. Nothing connects with it.
///
/// TODO: remove with `LegacySpi`.
@JsonSerializable(includeIfNull: false)
final class MonitorHttpCredential {
  /// e.g. `https://1.2.3.4:3770`
  final String addr;

  /// The same agent at another address (a Tailscale or public one), tried
  /// when [addr] cannot be connected to. [certSha256] and [allowInsecure]
  /// apply to both: they describe the agent, not the route to it.
  final String? fallbackAddr;

  final String? pwd;

  /// The account name an agent from before it had one account signed in
  /// with (`user` in an old backup).
  @JsonKey(name: 'user')
  final String? legacyUser;

  /// SHA-256 of the certificate the user accepted for this agent, lowercase
  /// hex. Read only when the system does not trust the certificate (an agent's
  /// own self-signed one): a CA-valid agent needs none. Absent, such a
  /// certificate is refused and shown for review rather than trusted.
  final String? certSha256;

  /// Permit this connection to use plaintext HTTP away from loopback.
  ///
  /// Off by default: a private address does not prove a link cannot be read or
  /// redirected. The monitor must independently allow any sensitive endpoint
  /// over plaintext: `[remote_access] allow_insecure = true`.
  final bool allowInsecure;

  /// Optional userspace Tailscale account (`TailscaleAccount.id`) used to dial
  /// this monitor endpoint without occupying the system VPN.
  final String? tailscaleAccountId;

  const MonitorHttpCredential({
    required this.addr,
    this.fallbackAddr,
    this.pwd,
    this.legacyUser,
    this.certSha256,
    this.allowInsecure = false,
    this.tailscaleAccountId,
  });

  factory MonitorHttpCredential.fromJson(Map<String, dynamic> json) =>
      _$MonitorHttpCredentialFromJson(json);

  Map<String, dynamic> toJson() => _$MonitorHttpCredentialToJson(this);

  /// The same connection dialed through [accountId] (or directly when null).
  MonitorHttpCredential withTailscaleAccountId(String? accountId) =>
      MonitorHttpCredential(
        addr: addr,
        fallbackAddr: fallbackAddr,
        pwd: pwd,
        legacyUser: legacyUser,
        certSha256: certSha256,
        allowInsecure: allowInsecure,
        tailscaleAccountId: accountId,
      );

  @override
  bool operator ==(Object other) {
    return other is MonitorHttpCredential &&
        other.addr == addr &&
        other.fallbackAddr == fallbackAddr &&
        other.pwd == pwd &&
        other.legacyUser == legacyUser &&
        other.certSha256 == certSha256 &&
        other.allowInsecure == allowInsecure &&
        other.tailscaleAccountId == tailscaleAccountId;
  }

  @override
  int get hashCode => Object.hash(
    addr,
    fallbackAddr,
    pwd,
    legacyUser,
    certSha256,
    allowInsecure,
    tailscaleAccountId,
  );
}
