import 'package:dartssh2/dartssh2.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';

/// The algorithm sets this app proposes to a server.
///
/// dartssh2's default is modern-only. RSA host keys are still offered, but only
/// under the RFC 8332 spellings (`rsa-sha2-256`, `rsa-sha2-512`); the SHA-1
/// `ssh-rsa` name it replaced, and the SHA-1 key exchanges, CBC ciphers and
/// SHA-1/MD5 MACs around it, are not in the list at all. That is the right
/// default for anything current, and it is what makes a server that predates
/// those names fail before it can authenticate:
///
/// ```text
/// SSHAuthAbortError(... reason: SSHInternalError(
///   Bad state: No matching host key algorithm))
/// ```
///
/// A router's dropbear, a managed switch, an old embedded appliance — the
/// machine in front of the user is the only place that answer can be known, and
/// it cannot be probed for without answering the second failure behind it, so
/// [SshCredential.allowLegacyAlgorithms] is a per-server choice.
///
/// The retired algorithms are appended *after* the modern ones rather than
/// replacing them, so even on an opted-in host a server that offers anything
/// current still negotiates it. What they cannot do is tell "this daemon has
/// nothing newer" from "an attacker removed everything newer from the list":
/// KEXINIT is unauthenticated, so enabling this gives up that much. That is why
/// it is opt-in, per host, and off everywhere else.
abstract final class SshAlgorithms {
  /// What to propose for [ssh], its host keys ordered as OpenSSH's
  /// `order_hostkeyalgs` orders them.
  ///
  /// [pinnedKeyTypes] are the key types already trusted for the host, and
  /// [preferCertificates] says an authority is trusted to vouch for it. When
  /// the first choice's key is pinned the list is kept as it is; otherwise
  /// what can be relied on goes first — every certificate with an authority,
  /// and the pinned types (their certificates too) — the rest after, each
  /// half in its own order. So a host is not moved off the key it is pinned
  /// on, nor asked about one it was never pinned on, only because the list
  /// preferred another.
  static SSHAlgorithms of(
    SshCredential ssh, {
    bool preferCertificates = false,
    Set<String> pinnedKeyTypes = const {},
  }) {
    final base = ssh.allowLegacyAlgorithms ? legacy : const SSHAlgorithms();
    // Host keys this device cannot verify are never proposed (KEX capability
    // gating happens in `SSHTransport._supportedKexAlgorithms` against each
    // connection's pinned backend).
    final hasMlDsa = sshCryptoBackend?.supportsMlDsa44 ?? false;
    final hostkey = [
      for (final t in base.hostkey)
        if (!t.requiresMlDsa44 || hasMlDsa) t,
    ];
    SSHAlgorithms proposing(List<SSHHostkeyType> hostkey) => SSHAlgorithms(
      kex: base.kex,
      hostkey: hostkey,
      pubkey: base.pubkey,
      cipher: base.cipher,
      mac: base.mac,
    );
    if (hostkey.isEmpty || pinnedKeyTypes.contains(hostkey.first.keyType.name)) {
      return proposing(hostkey);
    }
    bool relied(SSHHostkeyType type) =>
        (preferCertificates && type.isCertificate) ||
        pinnedKeyTypes.contains(type.keyType.name);
    if (!hostkey.any(relied)) return proposing(hostkey);
    return proposing([
      ...hostkey.where(relied),
      ...hostkey.where((t) => !relied(t)),
    ]);
  }

  /// The defaults with the algorithms SSH has retired appended.
  ///
  /// Built from a default instance rather than a copied literal, so a change to
  /// the fork's list moves this with it and the two cannot drift apart — the
  /// only thing this adds is the tail, and the order of the tail is the order
  /// the fork itself last proposed these in.
  static final SSHAlgorithms legacy = _withLegacyAlgorithms();
}

SSHAlgorithms _withLegacyAlgorithms() {
  const modern = SSHAlgorithms();
  return SSHAlgorithms(
    kex: [
      ...modern.kex,
      // Group-exchange SHA-1 first: some old daemons offer it and not the fixed
      // groups, and having any group it accepts is what moves past the kex.
      SSHKexType.dhGexSha1,
      SSHKexType.dh14Sha1,
      SSHKexType.dh1Sha1,
    ],
    // The SHA-1 certificate before the SHA-1 key, as OpenSSH orders them.
    hostkey: [...modern.hostkey, SSHHostkeyType.rsaSha1Cert, SSHHostkeyType.rsaSha1],
    // Allow SHA-1 `ssh-rsa` publickey auth as a fallback for daemons that
    // predate RFC 8332 (`rsa-sha2-256`), such as old Dropbear/OpenSSH builds.
    pubkey: [...modern.pubkey, SSHPubkeyType.rsaSha1Cert, SSHPubkeyType.rsaSha1],
    cipher: [
      ...modern.cipher,
      SSHCipherType.aes256cbc,
      SSHCipherType.aes128cbc,
    ],
    mac: [
      ...modern.mac,
      SSHMacType.hmacSha1,
      SSHMacType.hmacMd5,
      SSHMacType.hmacSha256_96,
      SSHMacType.hmacSha512_96,
    ],
  );
}
