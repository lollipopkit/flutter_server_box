import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:server_box/core/route/route_planner.dart';
import 'package:server_box/core/utils/server_dedup.dart';
import 'package:server_box/data/model/app/share/server_share.dart';
import 'package:server_box/data/model/bmc/bmc_cfg.dart';
import 'package:server_box/data/model/bmc/bmc_target.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/legacy_spi.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/route_graph.dart';
import 'package:server_box/data/model/route/route_ids.dart';
import 'package:server_box/data/model/server/private_key_info.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_proxy.dart';
import 'package:server_box/data/store/pending_ref.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/data/store/tailscale_account.dart';

/// How a share payload is carried to the other device.
///
/// The carrier decides the KDF cost and whether the payload expires, because
/// the two carriers fail in different ways. A QR is on a screen for a minute
/// and is protected by a code spoken out loud, so its password is short and
/// the cost has to make up for it; a file is saved deliberately and protected
/// by a passphrase the user chose, so it gets the same cost every backup does.
enum ShareCarrier {
  /// Six digits is twenty bits. Nothing makes that a strong password — the
  /// cost and the deadline together are what make guessing it not worth
  /// starting, and both are stated in the dialog rather than implied.
  ///
  /// 600k is the OWASP figure for PBKDF2-HMAC-SHA256 and is roughly 0.6s on a
  /// phone, paid once per share and once per scan.
  qr(iterations: 600000, ttl: Duration(minutes: 10)),

  /// What a backup gets, against a passphrase the user chose. No deadline: a
  /// file is saved to be opened later, and expiring it would only mean the
  /// user's own copy stopped working.
  file(iterations: Cryptor.defaultIterations, ttl: null);

  const ShareCarrier({required this.iterations, required this.ttl});

  final int iterations;
  final Duration? ttl;
}

/// Raised when a payload decoded but its deadline has passed.
class ServerShareExpiredException implements Exception {
  const ServerShareExpiredException();

  @override
  String toString() => 'ServerShareExpiredException';
}

/// Raised when the text is neither an encrypted payload nor a bare server.
class ServerShareUnreadableException implements Exception {
  const ServerShareUnreadableException(this.cause);

  final Object cause;

  @override
  String toString() => 'ServerShareUnreadableException: $cause';
}

/// Collects a decompression, and refuses one that is producing too much.
///
/// Between the filter and the buffer, because the check has to happen while
/// the output is still arriving in pieces: asking a finished buffer how large
/// it is means it has already been allocated.
final class _CappedSink implements Sink<List<int>> {
  const _CappedSink(this._out, this._limit);

  final BytesBuilder _out;
  final int _limit;

  @override
  void add(List<int> chunk) {
    if (_out.length + chunk.length > _limit) {
      throw const ServerShareUnreadableException('payload too large');
    }
    _out.add(chunk);
  }

  @override
  void close() {}
}

/// Packs a server into a string, and reads one back.
abstract final class ServerShareCodec {
  /// How many digits [generateCode] produces.
  ///
  /// Read by the dialog so the field's length and the code's cannot drift.
  static const codeDigits = 6;

  /// A one-time code for the [ShareCarrier.qr] flavour, from a CSPRNG.
  ///
  /// `Random.secure()` rather than `Random()`: the sender's code is the only
  /// thing between a photographed QR and the plaintext, and a predictable one
  /// would leave nothing at all.
  static String generateCode() {
    final random = Random.secure();
    return List.generate(codeDigits, (_) => random.nextInt(10)).join();
  }

  /// What a compressed plaintext starts with.
  ///
  /// A payload written before compression is UTF-8 JSON, so its first byte is
  /// `{`. One byte tells the two apart, which is why neither the envelope nor
  /// the JSON needed a field for it — and why a share written by this build is
  /// readable by nothing older, which is stated in [decode].
  static const _packedMarker = 0x01;

  /// Raw deflate, with no zlib framing: the marker already says what this is,
  /// and the six bytes a zlib header costs are six bytes of QR.
  static final _deflate = ZLibCodec(raw: true, level: ZLibOption.maxLevel);

  /// The bytes that get encrypted.
  ///
  /// Compressed first, because the size of the QR is the whole problem: a
  /// server alone goes from 308 JSON bytes to 223, and one carrying an ed25519
  /// key from 985 to 748. That is a version and a half off the symbol, and a
  /// version is four more modules across a code the camera already struggles
  /// to resolve.
  ///
  /// Compressing before encrypting means the ciphertext length says roughly
  /// how compressible the plaintext was. Accepted: the payload is one
  /// self-contained record with no attacker-chosen part, and its length was
  /// already visible in the size of the code on screen.
  static List<int> _pack(String jsonText) => [
    _packedMarker,
    ..._deflate.encode(utf8.encode(jsonText)),
  ];

  /// The most a payload may decompress to.
  ///
  /// Deflate reaches about 1000:1, so compression is also where the size of
  /// what this app is handed stopped bounding what it allocates — and what it
  /// is handed is a code or a file somebody else made, decrypted with a
  /// password that somebody else chose and read out. A real payload is a
  /// server and at most a key or two, which is kilobytes.
  static const _maxPlainBytes = 1 << 20;

  /// The most an encrypted payload may be, checked before the key derivation
  /// is paid.
  ///
  /// A QR cannot exceed [qrCapacity] by construction. A file has no natural
  /// limit, and running 600k rounds of PBKDF2 and AES-GCM across a hundred
  /// megabytes only to reject what comes out is work done on request.
  static const _maxEncodedChars = 1 << 20;

  /// The inverse of [_pack], which also accepts what came before it.
  static String _unpack(Uint8List bytes) {
    if (bytes.isNotEmpty && bytes.first == _packedMarker) {
      try {
        return utf8.decode(_inflate(bytes.sublist(1)));
      } on ServerShareUnreadableException {
        // Already the sentence this should throw. Falling into the catch below
        // would wrap it in a second one.
        rethrow;
      } catch (e) {
        throw ServerShareUnreadableException('$e');
      }
    }
    try {
      return utf8.decode(bytes);
    } on FormatException catch (e) {
      // What `Cryptor.decrypt` would have said. A payload that authenticated
      // and is still not text is not a wrong password, and reporting it as one
      // sends the user to change something that was right.
      throw ServerShareUnreadableException('$e');
    }
  }

  /// Decompresses, and stops if the output runs away.
  ///
  /// Chunked rather than `ZLibCodec.decode`, which answers one buffer and so
  /// has already allocated whatever it was asked for by the time its size can
  /// be looked at. The filter hands its output over as it produces it, so the
  /// running total can be checked while there is still something to refuse.
  static Uint8List _inflate(Uint8List body) {
    final out = BytesBuilder(copy: false);
    final sink = _deflate.decoder.startChunkedConversion(
      _CappedSink(out, _maxPlainBytes),
    );
    sink.add(body);
    sink.close();
    return out.takeBytes();
  }

  static String encode(
    ServerShare share,
    String password,
    ShareCarrier carrier,
  ) {
    return Cryptor.encryptBytes(
      _pack(json.encode(share.toJson())),
      password,
      iterations: carrier.iterations,
    );
  }

  /// [encode] on another isolate.
  ///
  /// 600k rounds of PBKDF2 is most of a second, which on the isolate drawing
  /// frames is the share button appearing not to work. `compute`, not
  /// `Computer.shared`, for the reason `ssh_key_unlock` gives: the shared one
  /// has to be turned on and is not under `flutter test`.
  static Future<String> encodeAsync(
    ServerShare share,
    String password,
    ShareCarrier carrier,
  ) => compute(_encrypt, (
    json.encode(share.toJson()),
    password,
    carrier.iterations,
  ));

  static String _encrypt((String, String, int) args) =>
      Cryptor.encryptBytes(_pack(args.$1), args.$2, iterations: args.$3);

  /// The largest symbol a share may be offered as, counted in modules across.
  ///
  /// Not the largest a QR can be. A version-40 symbol is 177 modules across,
  /// and a camera streaming 1080p sees a code held far enough away for the
  /// lens to focus at well under two pixels per module — under what any
  /// decoder needs. Offering one is offering a code that cannot be read, so
  /// the cap is what the scanner can actually manage and anything past it is
  /// sent as a file.
  static const qrMaxModules = 125;

  /// The most bytes that fits in [qrMaxModules] at error correction level L,
  /// which is the level the share dialog asks `QrView` for.
  ///
  /// Held against the real encoder by `test/unit/server/server_share_qr_test.dart`, since
  /// this pair is two numbers out of a table that has to agree.
  static const qrCapacity = 1465;

  /// How long [encode] will make this payload, without paying the KDF to find
  /// out.
  ///
  /// Exact, not an estimate: AES-GCM ciphertext is the plaintext's length plus
  /// a 16-byte tag, and everything else in the envelope is fixed width. The
  /// compression is run for real, because how well a payload compresses is the
  /// one part that cannot be predicted from its length. Used to decide whether
  /// to offer a QR at all — an RSA key does not fit in one, and finding that
  /// out from `QrCode.fromData` throwing is finding it out too late.
  static int encodedLengthOf(
    ServerShare share, {
    ShareCarrier carrier = ShareCarrier.qr,
  }) {
    final plain = _pack(json.encode(share.toJson())).length;
    // magic(12) + salt(32) + nonce(12) + tag(16), and four more for the
    // iteration count — which `Cryptor` writes only when the cost is not its
    // default, so the carrier decides whether those four are there.
    final envelope = carrier.iterations == Cryptor.defaultIterations ? 72 : 76;
    return ((plain + envelope + 2) ~/ 3) * 4;
  }

  static bool fitsInQr(ServerShare share) =>
      encodedLengthOf(share, carrier: ShareCarrier.qr) <= qrCapacity;

  /// Answers bytes rather than the unpacked text so that [_unpack] runs on the
  /// calling isolate: everything it throws is this file's own exception, and
  /// an exception raised inside `compute` has to survive being sent back.
  static Uint8List _decrypt((String, String) args) =>
      Cryptor.decryptBytes(args.$1, args.$2);

  /// Whether [text] has to be decrypted before it can be read.
  ///
  /// False for a QR written by a build that predates this format, which is a
  /// bare `Spi` in clear text. Asked before prompting, so a user scanning an
  /// old code is not asked for a code that was never generated.
  static bool needsPassword(String text) => Cryptor.isEncrypted(text.trim());

  /// Reads [text] into a payload, or throws saying why it could not.
  ///
  /// Accepts two shapes, in this order:
  /// - an encrypted [ServerShare], compressed or not — this build writes the
  ///   compressed form, and a build between the format landing and compression
  ///   arriving wrote the other;
  /// - a bare `Spi` JSON, which is every QR code shared before this format.
  ///
  /// A clear-text `ServerShare` is **not** one of them, and [_fromPlain] says
  /// why. The second shape is why this cannot simply parse and throw: dropping
  /// it would mean a code printed and stuck on a rack stopped working on
  /// upgrade. The compatibility runs one way only — a build that predates
  /// [_packedMarker] reads a compressed payload as a failure to decrypt —
  /// which is what the ten-minute deadline on a QR share makes affordable.
  static ServerShare decode(String text, {String? password}) {
    final trimmed = text.trim();
    if (trimmed.length > _maxEncodedChars) {
      throw const ServerShareUnreadableException('payload too large');
    }

    String plain;
    if (Cryptor.isEncrypted(trimmed)) {
      if (password == null || password.isEmpty) {
        throw const ServerShareUnreadableException('password required');
      }
      // Whatever `decryptBytes` throws — a wrong password and a corrupt
      // payload are the same `Exception` — is the caller's to show. Not
      // wrapped, so the message the user reads is the one that says which.
      plain = _unpack(Cryptor.decryptBytes(trimmed, password));
    } else {
      plain = trimmed;
    }
    return _fromPlain(plain, wasEncrypted: Cryptor.isEncrypted(trimmed));
  }

  /// [decode] with the key derivation on another isolate. See [encodeAsync].
  static Future<ServerShare> decodeAsync(
    String text, {
    String? password,
  }) async {
    final trimmed = text.trim();
    if (trimmed.length > _maxEncodedChars) {
      throw const ServerShareUnreadableException('payload too large');
    }
    if (!Cryptor.isEncrypted(trimmed)) {
      return _fromPlain(trimmed, wasEncrypted: false);
    }
    if (password == null || password.isEmpty) {
      throw const ServerShareUnreadableException('password required');
    }
    return _fromPlain(
      _unpack(await compute(_decrypt, (trimmed, password))),
      wasEncrypted: true,
    );
  }

  static ServerShare _fromPlain(String plain, {required bool wasEncrypted}) {
    final Object? decoded;
    try {
      decoded = json.decode(plain);
    } catch (e) {
      throw ServerShareUnreadableException(e);
    }
    if (decoded is! Map<String, dynamic>) {
      throw const ServerShareUnreadableException('not an object');
    }

    // **Only a payload that was encrypted may be a `ServerShare`.** Nothing
    // has ever written a clear-text one, so accepting it bought no
    // compatibility and cost the format's only guarantee: a file carrying
    // `keys` would have been taken in with no password asked for, and
    // `needsPassword` would have answered false so the user was never
    // prompted. The clear-text branch below is the one that does have a
    // compatibility claim -- every QR shared before this format is a bare
    // `Spi`, and one printed and stuck on a rack has to keep working.
    if (wasEncrypted) {
      final ServerShare share;
      try {
        final rawShare = ServerShare.fromJson(decoded);
        // Backwards compatibility: payloads written before v44 nested `bmc`
        // under `spi`. Lift it onto `share.bmc` when top-level `bmc` is absent.
        if (rawShare.bmc == null &&
            decoded['spi'] is Map &&
            (decoded['spi'] as Map)['bmc'] is Map) {
          final legacyBmc = BmcCfg.fromJson(
            Map<String, dynamic>.from((decoded['spi'] as Map)['bmc'] as Map),
          );
          share = rawShare.copyWith(
            bmc: legacyBmc.copyWith(credId: () => null),
          );
        } else {
          share = rawShare;
        }
        // Validate bundled v5 route records inside the decode error boundary
        // so malformed nodes/credentials fail cleanly before previewing.
        if (share.nodes.isNotEmpty || share.credentials.isNotEmpty) {
          share.decodedNodes;
          share.decodedCredentials;
        }
      } catch (e) {
        // Wrapped for the same reason the `Spi` branch below is. A truncated
        // or hand-edited payload — `{"version": 1}`, a `version` that is a
        // string — reaches the generated decoder and comes out as a bare
        // `TypeError`, which the caller renders verbatim: the user is shown
        // "type 'Null' is not a subtype of type 'Map<String, dynamic>'"
        // instead of the sentence this exception exists to produce.
        throw ServerShareUnreadableException(e);
      }
      // Outside the catch: these two are answers about the payload, not
      // failures to read it, and each has its own message.
      share.validate();
      if (share.isExpired()) throw const ServerShareExpiredException();
      return share;
    }

    try {
      final legacyBmc = decoded['bmc'] is Map
          ? BmcCfg.fromJson(
              Map<String, dynamic>.from(decoded['bmc'] as Map),
            ).copyWith(credId: () => null)
          : null;
      final legacy = LegacySpiData.fromJson(decoded);
      return ServerShare(
        version: ServerShare.formatVer,
        spi: legacy.base,
        bmc: legacyBmc,
        legacySpi: legacy.hasLegacyConnectionFields ? legacy : null,
      );
    } catch (e) {
      throw ServerShareUnreadableException(e);
    }
  }
}

/// What installing a payload did.
final class ServerShareResult {
  const ServerShareResult({
    required this.spi,
    required this.addedKeys,
    this.addedProxy,
  });

  /// The server as it was actually written, with its id, name and key
  /// reference resolved against what was already here.
  final Spi spi;

  /// Keys this added. Empty when the payload carried one the device already
  /// had, which is what re-importing the same share does.
  final List<PrivateKeyInfo> addedKeys;

  /// Proxy this added, or null when no proxy was carried or an identical one
  /// already existed locally.
  final SshProxy? addedProxy;
}

/// Writes a decoded payload into the local stores.
///
/// Additive, always. Nothing here can remove or overwrite a record the user
/// already had — which is the one hard difference from a backup restore, where
/// an absent key means a deletion.
abstract final class ServerShareInstaller {
  /// Same as [findExistingShare], matching either v5 route-based payloads or
  /// legacy v1–v4 payloads against the stored servers by ID or endpoint.
  static Spi? findExistingShare(ServerShare share) {
    final spi = share.spi;
    if (spi.routes.isNotEmpty) {
      return _findExistingByRoutes(
        spi,
        incomingNodes: {for (final n in share.decodedNodes) n.id: n},
        incomingCreds: {for (final c in share.decodedCredentials) c.id: c},
      );
    }
    if (share.legacySpi case final legacy?) {
      return _findExistingByLegacy(legacy);
    }
    return Stores.server.fetchOneRaw(spi.id);
  }

  static Set<Object> _routeIdentityTokens(
    Spi spi,
    Map<String, Node> nodesById,
    Map<String, route.Credential> credsById,
  ) {
    final out = <Object>{};
    for (final r in spi.routes) {
      if (!r.enabled) continue;
      final n = nodesById[r.nodeId];
      if (n is SshNode) {
        final c = credsById[n.credentialId];
        if (c is! route.SshCredential) continue;
        final via = n.via == null ? null : nodesById[n.via!];
        if (via is TailcatNode) {
          final addr = via.address.trim();
          if (addr.isNotEmpty) out.add(('tailcat', addr, n.port, c.user));
        } else if (n.host.trim().isNotEmpty) {
          out.add(('ssh', n.host, n.port, c.user));
        }
      } else if (n is MonitorNode) {
        out.add(('mon', n.url.toString()));
      }
    }
    return out;
  }

  static Spi? _findExistingByRoutes(
    Spi incoming, {
    required Map<String, Node> incomingNodes,
    required Map<String, route.Credential> incomingCreds,
  }) {
    final allExisting = Stores.server.fetch();
    // Always match exact server ID before comparing endpoints so an unrelated
    // server sharing an endpoint never shadows the exact ID match.
    for (final existing in allExisting) {
      if (existing.id == incoming.id) return existing;
    }
    final incomingTokens = _routeIdentityTokens(
      incoming,
      incomingNodes,
      incomingCreds,
    );
    if (incomingTokens.isEmpty) return null;
    final storeNodes = {for (final n in Stores.node.fetch()) n.id: n};
    final storeCreds = {for (final c in Stores.credential.fetch()) c.id: c};
    for (final existing in allExisting) {
      final existingTokens = _routeIdentityTokens(
        existing,
        storeNodes,
        storeCreds,
      );
      if (existingTokens.any(incomingTokens.contains)) return existing;
    }
    return null;
  }

  static Spi? _findExistingByLegacy(LegacySpiData incoming) {
    final allExisting = Stores.server.fetch();
    for (final existing in allExisting) {
      if (existing.id == incoming.base.id) return existing;
    }
    final incomingTokens = <Object>{};
    if (incoming.ssh case final a? when incoming.sshEnabled) {
      if (a.hasTailcat) {
        incomingTokens.add(('tailcat', a.tailcatAddress!.trim(), a.port, a.user));
      } else if (a.ip.trim().isNotEmpty) {
        incomingTokens.add(('ssh', a.ip, a.port, a.user));
      }
    }
    if (incoming.monitorHttp case final ma? when incoming.monitorEnabled) {
      final uri = Uri.tryParse(ma.addr.trim());
      incomingTokens.add(('mon', uri?.toString() ?? ma.addr.trim()));
    }
    if (incomingTokens.isEmpty) return null;
    final storeNodes = {for (final n in Stores.node.fetch()) n.id: n};
    final storeCreds = {for (final c in Stores.credential.fetch()) c.id: c};
    for (final existing in allExisting) {
      final existingTokens = _routeIdentityTokens(
        existing,
        storeNodes,
        storeCreds,
      );
      if (existingTokens.any(incomingTokens.contains)) return existing;
    }
    return null;
  }

  /// Writes [share] and answers what it did.
  ///
  /// One unit: a payload whose server is rejected must not leave its key
  /// behind, which is a credential the user never agreed to hold.
  static ServerShareResult install(ServerShare share) {
    final ServerShareResult result;
    try {
      result = SqliteStore.transact(() => _install(share));
    } catch (_) {
      // Drop any in-memory caches populated before the transaction rolled back.
      Stores.key.dropCache();
      Stores.credential.dropCache();
      Stores.node.dropCache();
      Stores.server.dropCache();
      rethrow;
    }
    Stores.credential.invalidate();
    Stores.node.invalidate();
    Stores.server.invalidate();
    return result;
  }

  static ServerShareResult _install(ServerShare share) {
    if (share.nodes.isNotEmpty || share.spi.routes.isNotEmpty) {
      return _installRoutes(share);
    }

    final added = <PrivateKeyInfo>[];
    final keyIds = <String, String>{};
    for (final key in share.keys) {
      final (id, isNew) = _installKey(key);
      keyIds[key.id] = id;
      if (isNew) added.add(key.copyWith(id: id));
    }

    SshProxy? addedProxy;
    String? mappedProxyId;
    final incomingProxy = share.proxy;
    if (incomingProxy != null && incomingProxy.isComplete) {
      final (written, isNew) = _installProxy(incomingProxy);
      mappedProxyId = written.id;
      if (isNew) {
        addedProxy = written;
      }
    }

    var legacy = share.legacySpi ?? LegacySpiData(base: share.spi);
    final sshKeyIds = legacy.ssh?.resolvedKeyIds ?? const <String>[];
    if (sshKeyIds.isNotEmpty) {
      // A payload whose `keys` does not carry an id its server names is one
      // the sender could not complete. Dropped rather than kept, for the same
      // reason `ServerShare._portable` drops it: a dangling reference looks
      // like key auth and behaves like nothing.
      final mapped = [
        for (final id in sshKeyIds) ?keyIds[id],
      ];
      legacy = legacy.copyWith(
        ssh: () => legacy.ssh?.copyWith(
          keyId: () => mapped.firstOrNull,
          keyIds: () => mapped.isEmpty ? null : mapped,
        ),
      );
    }
    if (legacy.ssh != null &&
        (legacy.ssh!.proxyId != null ||
            mappedProxyId != null ||
            legacy.ssh!.tailscaleAccountId != null)) {
      legacy = legacy.copyWith(
        ssh: () => legacy.ssh!.copyWith(
          proxyId: () => mappedProxyId,
          tailscaleAccountId: () => null,
        ),
      );
    }
    if (legacy.monitorHttp?.tailscaleAccountId != null) {
      legacy = legacy.copyWith(
        monitorHttp: () => legacy.monitorHttp!.withTailscaleAccountId(null),
      );
    }

    final existing = Stores.server.fetch();
    var spiId = legacy.base.id.trim();
    while (spiId.isEmpty ||
        Stores.server.db
            .select('SELECT 1 FROM server WHERE id = ? LIMIT 1;', [spiId])
            .isNotEmpty) {
      spiId = ShortId.generate();
    }
    var base = legacy.base;
    if (spiId != base.id) {
      base = base.copyWith(id: spiId);
    }
    // `existingServers` passed: the list just read, with the id fixed above.
    base = ServerDeduplication.resolveNameConflicts(
      [base],
      existingServers: existing,
    ).first;
    legacy = legacy.copyWith(base: base);

    final lifted = LegacySpi.liftData(
      legacy,
      resolveJumpNodes: Stores.server.dialableSshNodeIdsOf,
      proxyExists: (id) =>
          id == mappedProxyId || Stores.node.fetchOneRaw(id) is ProxyNode,
    );

    // Remap any derived owned node/credential IDs that collide with existing
    // rows in SQLite (including promoted shared or held rows) so installing a
    // legacy share never overwrites records it does not own.
    final db = SqliteDb.instance;
    final existingCredIds = {
      for (final row in db.select('SELECT id FROM credential;'))
        row['id'] as String,
    };
    final existingNodeIds = {
      for (final row in db.select('SELECT id FROM node;')) row['id'] as String,
    };
    final credIdMap = <String, String>{};
    final creds = <route.Credential>[];
    for (final rawCred in lifted.credentials) {
      var newId = rawCred.id;
      while (existingCredIds.contains(newId)) {
        newId = ShortId.generate();
      }
      credIdMap[rawCred.id] = newId;
      existingCredIds.add(newId);
      creds.add(newId == rawCred.id ? rawCred : rawCred.withId(newId));
    }
    final nodeIdMap = <String, String>{};
    for (final rawNode in lifted.nodes) {
      var newId = rawNode.id;
      while (existingNodeIds.contains(newId)) {
        newId = ShortId.generate();
      }
      nodeIdMap[rawNode.id] = newId;
      existingNodeIds.add(newId);
    }
    final nodes = <Node>[
      for (final rawNode in lifted.nodes)
        _remapOwnedNode(
          rawNode,
          ownerServerId: lifted.spi.id,
          newId: nodeIdMap[rawNode.id]!,
          nodeIdMap: nodeIdMap,
          credIdMap: credIdMap,
        ),
    ];
    final remappedRoutes = [
      for (final r in lifted.spi.routes)
        r.copyWith(nodeId: nodeIdMap[r.nodeId] ?? r.nodeId),
    ];
    final remappedPendingVias = [
      for (final pvr in lifted.pendingViaRefs)
        PendingViaRef(
          nodeId: nodeIdMap[pvr.nodeId] ?? pvr.nodeId,
          targetNodeId: nodeIdMap[pvr.targetNodeId] ?? pvr.targetNodeId,
        ),
    ];
    final spiToSave = lifted.spi.copyWith(routes: remappedRoutes);

    final planner = RoutePlanner(
      nodesById: {
        for (final n in Stores.node.fetch()) n.id: n,
        for (final n in nodes) n.id: n,
      },
      credentialsById: {
        for (final c in Stores.credential.fetch()) c.id: c,
        for (final c in creds) c.id: c,
      },
      tailscaleAccountsById: getIt.isRegistered<TailscaleAccountStore>()
          ? {for (final t in Stores.tailscaleAccount.fetch()) t.id: t}
          : const {},
      pendingNodeVias: {
        ...PendingRefs.allNodeVias(db),
        for (final pvr in remappedPendingVias) pvr.nodeId: pvr.targetNodeId,
      },
      pendingNodeCreds: PendingRefs.allNodeCreds(db),
    );
    if (spiToSave.routes.isEmpty) {
      throw const RouteValidationException([
        RouteValidationError(kind: RouteValidationErrorKind.emptyRoutes),
      ]);
    }
    final enabledRoutes = [
      for (final r in spiToSave.routes)
        if (r.enabled) r,
    ];
    if (enabledRoutes.isEmpty) {
      throw const RouteValidationException([
        RouteValidationError(
          kind: RouteValidationErrorKind.noEnabledDestination,
        ),
      ]);
    }
    // Validate only enabled legacy routes so parked disabled routes (e.g. a
    // disabled SSH jump missing on this device while Monitor is enabled) are
    // preserved with their pending links instead of blocking the import, while
    // any enabled unresolved jump still fails closed.
    final validation = planner.validate(
      spiToSave.copyWith(routes: enabledRoutes),
    );
    if (!validation.isValid) {
      throw RouteValidationException(validation.errors);
    }

    Stores.server.saveWithOwned(
      spiToSave,
      credentials: creds,
      nodes: nodes,
      pendingViaRefs: remappedPendingVias,
      insideTransaction: true,
    );
    Stores.credential.dropCache();
    Stores.node.dropCache();
    Stores.server.dropCache();
    final saved = Stores.server.fetchOneRaw(spiToSave.id) ?? spiToSave;
    final pve = share.pve;
    if (pve != null) Stores.pve.put(saved.id, pve);
    final bmc = share.bmc;
    if (bmc != null && bmc.addr.trim().isNotEmpty) {
      Stores.bmcTarget.put(
        BmcTarget(
          id: ShortId.generate(),
          name: saved.name,
          addr: bmc.addr,
          certSha256: bmc.certSha256,
          serverId: saved.id,
          tags: saved.tags,
        ),
      );
    }
    return ServerShareResult(
      spi: saved,
      addedKeys: added,
      addedProxy: addedProxy,
    );
  }

  /// Installs a v5 route-based [ServerShare] payload, rewriting all bundled
  /// owned credential/node IDs to fresh collision-free IDs and validating the
  /// resulting topology with [RoutePlanner].
  static ServerShareResult _installRoutes(ServerShare share) {
    final added = <PrivateKeyInfo>[];
    final keyIds = <String, String>{};
    for (final key in share.keys) {
      final (id, isNew) = _installKey(key);
      keyIds[key.id] = id;
      if (isNew) added.add(key.copyWith(id: id));
    }

    final db = SqliteDb.instance;
    final existing = Stores.server.fetch();
    // Query ALL ids (including `held = 1`) so an imported share can never
    // overwrite or unhold a local row.
    final allServerIds = {
      for (final row in db.select('SELECT id FROM server;'))
        row['id'] as String,
    };
    var spi = share.spi;
    if (spi.id.isEmpty || allServerIds.contains(spi.id)) {
      spi = spi.copyWith(id: ShortId.generate());
    }
    spi = ServerDeduplication.resolveNameConflicts(
      [spi],
      existingServers: existing,
    ).first;

    final existingCredIds = {
      for (final row in db.select('SELECT id FROM credential;'))
        row['id'] as String,
    };
    final existingNodeIds = {
      for (final row in db.select('SELECT id FROM node;')) row['id'] as String,
    };

    final credIdMap = <String, String>{};
    final creds = <route.Credential>[];
    for (final rawCred in share.decodedCredentials) {
      final newId = existingCredIds.contains(rawCred.id)
          ? ShortId.generate()
          : rawCred.id;
      credIdMap[rawCred.id] = newId;
      existingCredIds.add(newId);
      final owned = rawCred.withId(newId).withOwnership(
        name: null,
        ownerServerId: spi.id,
      );
      if (owned is route.SshCredential) {
        creds.add(
          owned.copyWith(
            keyIds: [for (final k in owned.keyIds) ?keyIds[k]],
            identityFiles: const [],
          ),
        );
      } else {
        creds.add(owned);
      }
    }

    final decodedNodes = share.decodedNodes;
    final nodeIdMap = <String, String>{};
    for (final rawNode in decodedNodes) {
      final newId = existingNodeIds.contains(rawNode.id)
          ? ShortId.generate()
          : rawNode.id;
      nodeIdMap[rawNode.id] = newId;
      existingNodeIds.add(newId);
    }

    final nodes = <Node>[
      for (final rawNode in decodedNodes)
        _remapOwnedNode(
          rawNode,
          ownerServerId: spi.id,
          newId: nodeIdMap[rawNode.id]!,
          nodeIdMap: nodeIdMap,
          credIdMap: credIdMap,
        ),
    ];

    final mappedRoutes = [
      for (final r in spi.routes)
        if (nodeIdMap[r.nodeId] case final mappedId?)
          r.copyWith(nodeId: mappedId),
    ];
    spi = spi.copyWith(routes: mappedRoutes);

    final planner = RoutePlanner(
      nodesById: {for (final n in nodes) n.id: n},
      credentialsById: {for (final c in creds) c.id: c},
      tailscaleAccountsById: getIt.isRegistered<TailscaleAccountStore>()
          ? {for (final t in Stores.tailscaleAccount.fetch()) t.id: t}
          : const {},
    );
    final validation = planner.validate(spi);
    if (!validation.isValid) {
      throw RouteValidationException(validation.errors);
    }

    Stores.server.saveWithOwned(
      spi,
      credentials: creds,
      nodes: nodes,
      insideTransaction: true,
    );
    Stores.credential.dropCache();
    Stores.node.dropCache();
    Stores.server.dropCache();
    final saved = Stores.server.fetchOneRaw(spi.id) ?? spi;

    final pve = share.pve;
    if (pve != null) Stores.pve.put(saved.id, pve);
    final bmc = share.bmc;
    if (bmc != null && bmc.addr.trim().isNotEmpty) {
      Stores.bmcTarget.put(
        BmcTarget(
          id: ShortId.generate(),
          name: saved.name,
          addr: bmc.addr,
          certSha256: bmc.certSha256,
          serverId: saved.id,
          tags: saved.tags,
        ),
      );
    }
    return ServerShareResult(spi: saved, addedKeys: added);
  }

  static Node _remapOwnedNode(
    Node rawNode, {
    required String ownerServerId,
    required String newId,
    required Map<String, String> nodeIdMap,
    required Map<String, String> credIdMap,
  }) {
    // Preserve unmapped `via` / `credentialId` so `RoutePlanner.validate`
    // rejects malformed shares instead of silently stripping a hop or auth.
    final mappedVia = rawNode.via == null
        ? null
        : (nodeIdMap[rawNode.via!] ?? rawNode.via!);
    final mappedCred = rawNode.credentialId == null
        ? null
        : (credIdMap[rawNode.credentialId!] ?? rawNode.credentialId!);
    return switch (rawNode) {
      SshNode() => rawNode.copyWith(
        id: newId,
        name: () => null,
        ownerServerId: () => ownerServerId,
        credentialId: mappedCred ?? rawNode.credentialId,
        via: () => mappedVia,
      ),
      MonitorNode() => rawNode.copyWith(
        id: newId,
        name: () => null,
        ownerServerId: () => ownerServerId,
        credentialId: mappedCred ?? rawNode.credentialId,
        via: () => mappedVia,
      ),
      ProxyNode() => rawNode.copyWith(
        id: newId,
        name: () => null,
        ownerServerId: () => ownerServerId,
        credentialId: () => mappedCred,
        via: () => mappedVia,
      ),
      TailscaleNode() => rawNode.copyWith(
        id: newId,
        name: () => null,
        ownerServerId: () => ownerServerId,
      ),
      TailcatNode() => rawNode.copyWith(
        id: newId,
        name: () => null,
        ownerServerId: () => ownerServerId,
      ),
      CommandNode() => rawNode.copyWith(
        id: newId,
        name: () => null,
        ownerServerId: () => ownerServerId,
      ),
      CloudflareNode() => rawNode.copyWith(
        id: newId,
        name: () => null,
        ownerServerId: () => ownerServerId,
        credentialId: () => mappedCred,
      ),
      LocalNode() => rawNode.copyWith(
        id: newId,
        name: () => null,
        ownerServerId: () => ownerServerId,
      ),
    };
  }

  /// Installs a legacy v3/v4 [incoming] proxy into [Stores.node] /
  /// [Stores.credential] or reuses an identical local shared [ProxyNode]
  /// without overwriting another proxy that merely shares the same name.
  static (SshProxy proxy, bool isNew) _installProxy(SshProxy incoming) {
    final existingNodes = Stores.node.fetch().whereType<ProxyNode>().where(
      (n) => n.isShared && n.via == null,
    );
    final credsById = {
      for (final c in Stores.credential.fetch().whereType<route.ProxyCredential>())
        c.id: c,
    };
    for (final node in existingNodes) {
      if (PendingRefs.nodeViaOf(Stores.node.db, node.id) != null) continue;
      final route.ProxyCredential? cred;
      if (node.credentialId case final credId?) {
        cred = credsById[credId];
        if (cred == null) continue;
      } else {
        if (PendingRefs.nodeCredOf(Stores.node.db, node.id) != null) continue;
        cred = null;
      }
      final existingProxy = SshProxy(
        id: node.id,
        name: node.name ?? node.id,
        type: node.type.toLegacy(),
        host: node.host,
        port: node.port,
        user: cred?.user,
        pwd: cred?.pwd,
      );
      if (existingProxy.sameTargetAs(incoming)) {
        return (existingProxy, false);
      }
    }

    final names = <String>{
      ...Stores.node.fetch().map((n) => n.name).whereType<String>(),
      if (incoming.hasAuth)
        ...credsById.values
            .where((c) => c.isShared)
            .map((c) => c.name)
            .whereType<String>(),
    };
    final name = ServerDeduplication.uniqueName(
      incoming.name.trim(),
      taken: names.contains,
    );
    // Check raw SQLite tables (including `held = 1` rows that `fetch()` hides)
    // for both the derived node ID and derived credential ID so importing a
    // proxy can never upsert over an existing node or leftover credential row.
    bool idTaken(String candidate) {
      final nodeId = RouteIds.proxyNode(candidate);
      if (Stores.node.db
          .select('SELECT 1 FROM node WHERE id = ? LIMIT 1;', [nodeId])
          .isNotEmpty) {
        return true;
      }
      final credId = RouteIds.proxyCredential(candidate);
      return Stores.credential.db
          .select('SELECT 1 FROM credential WHERE id = ? LIMIT 1;', [credId])
          .isNotEmpty;
    }

    var id = incoming.id.trim();
    while (id.isEmpty || idTaken(id)) {
      id = ShortId.generate();
    }
    final saved = incoming.copyWith(id: id, name: name);
    final lifted = LegacySpi.liftProxy(saved);
    if (lifted.credential case final cred?) {
      Stores.credential.put(cred);
    }
    Stores.node.put(lifted.node);
    return (saved, true);
  }

  /// Returns the id to point the server at, and whether a row was written.
  ///
  /// Key material decides identity here, not the name and not the id. A name
  /// match would be wrong in the direction that costs the most: `Stores.key`
  /// has a UNIQUE name and `EntityStore.reconcile` resolves a collision by
  /// *taking the existing row's id* — which through `put` would overwrite the
  /// receiver's own key with the sender's. That is right for restoring a
  /// backup of one's own device and wrong for a payload from someone else's.
  static (String id, bool isNew) _installKey(PrivateKeyInfo incoming) {
    final existing = Stores.key.fetch();

    final same = existing.firstWhereOrNull(
      (e) => e.key.trim() == incoming.key.trim(),
    );
    if (same != null) return (same.id, false);

    final names = existing.map((e) => e.name).toSet();
    // The same helper the server's own rename goes through, eleven lines
    // below. Two loops with different starting numbers meant one collision
    // produced a server named `web (1)` beside its key named `laptop (2)`.
    final name = ServerDeduplication.uniqueName(
      incoming.name,
      taken: names.contains,
    );

    final id = existing.any((e) => e.id == incoming.id)
        ? ShortId.generate()
        : incoming.id;
    Stores.key.put(incoming.copyWith(id: id, name: name));
    return (id, true);
  }
}
