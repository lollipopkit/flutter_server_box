/// The share payload, end to end.
///
/// Two things here are worth more than the round trips. One is that installing
/// a payload is *additive* — it is the difference from a backup restore, where
/// an absent key means a deletion, and the whole reason this format has no
/// reader in common with `BackupV2`. The other is that a key arriving from
/// someone else's device may not overwrite one of the receiver's own, which is
/// exactly what reusing `EntityStore.reconcile` would have done.
@Timeout(Duration(minutes: 2))
library;

import 'dart:convert';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/utils/server_share_codec.dart';
import 'package:server_box/data/model/app/share/server_share.dart';
import 'package:server_box/data/model/bmc/bmc_credential.dart';
import 'package:server_box/data/model/bmc/bmc_target.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/legacy_spi.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/route_graph.dart';
import 'package:server_box/data/model/route/route_ids.dart';
import 'package:server_box/data/model/server/monitor/monitor_http_credential.dart';
import 'package:server_box/data/model/server/private_key_info.dart';
import 'package:server_box/data/model/server/pve_config.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/model/server/ssh_proxy.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/store/pending_ref.dart';
import 'package:server_box/data/store/stores.dart';

import '../../helpers/route_fixture.dart';
import '../../helpers/test_db.dart';

const _keyMaterial = '-----BEGIN OPENSSH PRIVATE KEY-----\nabc\n-----END-----';
const _otherMaterial = '-----BEGIN OPENSSH PRIVATE KEY-----\nxyz\n-----END-----';

RouteServerFixture _fixture({
  String id = 'srv1',
  String name = 'web',
  String ip = '10.0.0.1',
  String? pwd = 'hunter2',
  String? keyId,
  String? via,
  String? keyPath,
}) => sshServerFixture(
  id: id,
  name: name,
  host: ip,
  port: 22,
  user: 'root',
  pwd: pwd,
  keyId: keyId,
  identityFiles: keyPath == null ? null : [keyPath],
  via: via,
);

Spi _seedSpi({
  String id = 'srv1',
  String name = 'web',
  String ip = '10.0.0.1',
  String? pwd = 'hunter2',
  String? keyId,
  String? via,
  String? keyPath,
  bool strict = true,
}) => _fixture(
  id: id,
  name: name,
  ip: ip,
  pwd: pwd,
  keyId: keyId,
  via: via,
  keyPath: keyPath,
).save(strict: strict);

ServerShare _v5Share({
  String id = 'srv1',
  String name = 'web',
  String ip = '10.0.0.1',
  String? pwd = 'hunter2',
  String? keyId,
  List<PrivateKeyInfo> keys = const [],
  int? expiresAt,
  int version = ServerShare.formatVer,
}) {
  final fx = _fixture(id: id, name: name, ip: ip, pwd: pwd, keyId: keyId);
  return ServerShare(
    version: version,
    spi: fx.spi,
    credentials: [for (final c in fx.credentials) c.toJson()],
    nodes: [for (final n in fx.nodes) n.toJson()],
    keys: keys,
    expiresAt: expiresAt,
  );
}

LegacySpiData _legacySpi({
  String id = 'srv1',
  String name = 'web',
  String ip = '10.0.0.1',
  String? keyId,
}) => LegacySpiData(
  base: Spi(id: id, name: name),
  ssh: SshCredential(
    ip: ip,
    port: 22,
    user: 'root',
    pwd: 'hunter2',
    keyId: keyId,
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    await openTestDb();
    Stores.server.dropCache();
    Stores.key.dropCache();
    Stores.bmcCredential.dropCache();
    Stores.bmcTarget.dropCache();
  });

  tearDown(closeTestDb);

  group('packing', () {
    test('the key the server points at travels with it', () {
      Stores.key.put(
        const PrivateKeyInfo(id: 'k1', name: 'laptop', key: _keyMaterial),
      );
      final spi = _seedSpi(keyId: 'k1');
      final share = ServerShare.of(spi);

      expect(share.keys, hasLength(1));
      expect(share.keys.single.key, _keyMaterial);
      final cred = share.decodedCredentials.whereType<route.SshCredential>().single;
      expect(cred.keyIds, ['k1']);
      // The point of carrying it at all: the password is not the only
      // credential a server has, and a QR that dropped this was a server the
      // receiver could not connect with.
      expect(cred.pwd, 'hunter2');
    });

    test('references that only mean something here are dropped', () {
      final jump = _seedSpi(id: 'other-server', name: 'jump', ip: '10.0.0.254');
      final jumpNodeId = jump.routes.single.nodeId;
      const credId = 'srv1:ssh-cred';
      const directNodeId = 'srv1:ssh-direct';
      const jumpRouteNodeId = 'srv1:ssh-jump';
      const host = Spi(
        id: 'srv1',
        name: 'web',
        routes: [
          ServerRoute(nodeId: jumpRouteNodeId),
          ServerRoute(nodeId: directNodeId),
        ],
      );
      Stores.server.saveWithOwned(
        host,
        credentials: const [
          route.SshCredential(
            id: credId,
            ownerServerId: 'srv1',
            user: 'root',
            pwd: 'hunter2',
            identityFiles: ['/home/me/.ssh/id_ed25519'],
          ),
        ],
        nodes: [
          SshNode(
            id: jumpRouteNodeId,
            ownerServerId: 'srv1',
            host: '10.0.0.1',
            port: 22,
            credentialId: credId,
            via: jumpNodeId,
          ),
          const SshNode(
            id: directNodeId,
            ownerServerId: 'srv1',
            host: '10.0.0.1',
            port: 22,
            credentialId: credId,
          ),
        ],
      );
      Stores.bmcCredential.put(
        const BmcCredential(id: 'cred1', name: 'rack', user: 'root'),
      );
      Stores.bmcTarget.put(
        BmcTarget(
          id: 'bmc-1',
          name: 'web-bmc',
          addr: 'https://bmc.local',
          credId: 'cred1',
          serverId: host.id,
        ),
      );
      final share = ServerShare.of(host);

      expect(share.spi.routes.map((r) => r.nodeId), [directNodeId]);
      expect(
        share.decodedCredentials.whereType<route.SshCredential>().single.identityFiles,
        isEmpty,
      );
      expect(share.bmc?.credId, isNull);
      // The address is not a reference and survives; only the account goes.
      expect(share.bmc?.addr, 'https://bmc.local');
    });

    test('tailscale account bindings are stripped and reported as omitted', () {
      Stores.tailscaleAccount.put(
        const TailscaleAccount(id: 'ts-acc-1', name: 'ts'),
      );
      final tsNode = LegacySpi.liftTailscaleAccount(
        accountId: 'ts-acc-1',
        name: 'ts',
      );
      Stores.node.put(tsNode);
      final withTailscale = seedDualServer(
        id: 'srv-ts',
        name: 'ts-host',
        host: '100.64.0.10',
        sshVia: tsNode.id,
        monitorUrl: 'https://100.64.0.10:3770',
        monitorVia: tsNode.id,
      );

      expect(
        ServerShare.omissionsOf(withTailscale),
        contains(ServerShareOmission.tailscale),
      );
      final share = ServerShare.of(withTailscale);
      expect(share.spi.routes, isEmpty);
      expect(share.decodedNodes.whereType<TailscaleNode>(), isEmpty);
    });

    test('a key id nothing can resolve is dropped, not handed over', () {
      // The sender's store has no `k-gone`. Keeping the id would hand over a
      // server that looks like it uses key auth and cannot authenticate.
      final spi = _seedSpi();
      SqliteDb.instance.execute('PRAGMA foreign_keys = OFF;');
      SqliteDb.instance.execute(
        "INSERT INTO credential_key (credential_id, ord, key_id) VALUES ('srv1:ssh-cred', 0, 'k-gone');",
      );
      SqliteDb.instance.execute('PRAGMA foreign_keys = ON;');
      Stores.credential.dropCache();

      final share = ServerShare.of(spi);
      expect(share.keys, isEmpty);
      final cred = share.decodedCredentials.whereType<route.SshCredential>().single;
      expect(cred.keyIds, isEmpty);
    });

    test('omissionsOf names each of them', () {
      final plain = _seedSpi(id: 'srv-plain', name: 'plain');
      expect(ServerShare.omissionsOf(plain), isEmpty);

      final jump = _seedSpi(id: 'x', name: 'jump', ip: '10.0.0.254');
      final viaJump = _seedSpi(
        id: 'srv-via-jump',
        name: 'via-jump',
        via: jump.routes.single.nodeId,
      );
      expect(
        ServerShare.omissionsOf(viaJump),
        contains(ServerShareOmission.jumpServer),
      );

      final withKeyPath = _seedSpi(
        id: 'srv-kp',
        name: 'kp',
        keyPath: '/x',
      );
      expect(
        ServerShare.omissionsOf(withKeyPath),
        contains(ServerShareOmission.localKeyPath),
      );

      final withMissingKey = _seedSpi(id: 'srv-mk', name: 'mk');
      SqliteDb.instance.execute('PRAGMA foreign_keys = OFF;');
      SqliteDb.instance.execute(
        "INSERT INTO credential_key (credential_id, ord, key_id) VALUES ('srv-mk:ssh-cred', 0, 'k-gone');",
      );
      SqliteDb.instance.execute('PRAGMA foreign_keys = ON;');
      Stores.credential.dropCache();
      expect(
        ServerShare.omissionsOf(withMissingKey),
        contains(ServerShareOmission.missingKey),
      );

      final hostWithBmc = _seedSpi(id: 'srv-bmc', name: 'bmc');
      Stores.bmcCredential.put(
        const BmcCredential(id: 'c', name: 'c', user: 'root'),
      );
      Stores.bmcTarget.put(
        const BmcTarget(
          id: 'b1',
          name: 'b',
          addr: 'https://a',
          credId: 'c',
          serverId: 'srv-bmc',
        ),
      );
      expect(
        ServerShare.omissionsOf(hostWithBmc),
        contains(ServerShareOmission.bmcCredential),
      );
    });

    test('carriesSecret: a password, token or key goes by value', () {
      final bare = _seedSpi(id: 'srv-bare', name: 'bare', pwd: null);
      final withPwd = _seedSpi(id: 'srv-pwd', name: 'with-pwd');
      expect(ServerShare.of(bare).carriesSecret, isFalse);
      expect(ServerShare.of(withPwd).carriesSecret, isTrue);

      Stores.pve.put(
        bare.id,
        const PveConfig(
          addr: PveConfig.localAddr,
          auth: PveAuth.token,
          tokenId: 'root@pam!sb',
          tokenSecret: 's',
        ),
      );
      expect(ServerShare.of(bare).carriesSecret, isTrue);

      Stores.server.saveLegacy(
        const LegacySpiData(
          base: Spi(id: 'srv-tc-bare', name: 'tc-bare'),
          ssh: SshCredential(
            ip: '',
            port: 22,
            user: 'root',
            tailcatAddress: 'tcAQIDBAUGBwgJCgsMDQ4PEA',
          ),
        ),
      );
      final tcShare = ServerShare.of(Stores.server.fetchOneRaw('srv-tc-bare')!);
      expect(tcShare.carriesSecret, isTrue);
      expect(tcShare.version, ServerShare.formatVer);
      expect(ServerShare.of(bare).version, ServerShare.formatVer);
    });
  });

  group('codec', () {
    test('a QR payload round-trips under its code', () {
      final spi = _seedSpi();
      final share = ServerShare.of(spi, ttl: ShareCarrier.qr.ttl);
      final code = ServerShareCodec.generateCode();
      final text = ServerShareCodec.encode(share, code, ShareCarrier.qr);

      expect(ServerShareCodec.needsPassword(text), isTrue);
      final back = ServerShareCodec.decode(text, password: code);
      expect(back.spi.name, 'web');
      expect(
        back.decodedCredentials.whereType<route.SshCredential>().single.pwd,
        'hunter2',
      );
    });

    test('generateCode is six digits', () {
      for (var i = 0; i < 50; i++) {
        final code = ServerShareCodec.generateCode();
        expect(code, hasLength(ServerShareCodec.codeDigits));
        expect(int.tryParse(code), isNotNull);
      }
    });

    test('a file payload round-trips under its passphrase', () {
      final share = _v5Share();
      final text = ServerShareCodec.encode(
        share,
        'a long passphrase',
        ShareCarrier.file,
      );
      expect(
        ServerShareCodec.decode(text, password: 'a long passphrase').spi.name,
        'web',
      );
    });

    test('the wrong code is refused', () {
      final text = ServerShareCodec.encode(
        _v5Share(),
        '111111',
        ShareCarrier.qr,
      );
      expect(
        () => ServerShareCodec.decode(text, password: '111112'),
        throwsA(isA<Exception>()),
      );
    });

    test('a payload with no password supplied says so', () {
      final text = ServerShareCodec.encode(
        _v5Share(),
        '111111',
        ShareCarrier.qr,
      );
      expect(
        () => ServerShareCodec.decode(text),
        throwsA(isA<ServerShareUnreadableException>()),
      );
    });

    /// The deadline is what makes twenty bits of code worth anything: an
    /// attacker who photographs the QR and starts guessing gets, at the end of
    /// it, a payload the app refuses.
    test('an expired payload is refused after it decrypts', () {
      final expired = _v5Share(
        expiresAt: DateTime.now()
            .subtract(const Duration(seconds: 1))
            .millisecondsSinceEpoch,
      );
      final text = ServerShareCodec.encode(expired, '111111', ShareCarrier.qr);
      expect(
        () => ServerShareCodec.decode(text, password: '111111'),
        throwsA(isA<ServerShareExpiredException>()),
      );
    });

    test('a payload with no deadline never expires', () {
      expect(_v5Share().isExpired(), isFalse);
    });

    test('the boundary is exclusive', () {
      final at = DateTime(2026, 1, 1);
      final share = _v5Share(expiresAt: at.millisecondsSinceEpoch);
      expect(share.isExpired(at), isFalse);
      expect(share.isExpired(at.add(const Duration(milliseconds: 1))), isTrue);
    });

    /// Every QR shared before this format is a bare `Spi` in clear text. One
    /// printed and stuck on a rack has to keep working.
    test('a clear-text Spi from an older build still reads', () {
      final legacy = json.encode(_legacySpi(name: 'old').toJson());
      expect(ServerShareCodec.needsPassword(legacy), isFalse);
      final share = ServerShareCodec.decode(legacy);
      expect(share.spi.name, 'old');
      expect(share.legacySpi?.ssh?.ip, '10.0.0.1');
      expect(share.keys, isEmpty);
      expect(share.bmc, isNull);
    });

    test('a clear-text Spi with legacy nested bmc lifts bmc and strips credId', () {
      final raw = Map<String, dynamic>.from(_legacySpi(name: 'old-bmc').toJson())
        ..['bmc'] = {
          'addr': 'https://10.0.0.9',
          'credId': 'secret-cred-id',
          'certSha256': 'abcd',
        };
      final share = ServerShareCodec.decode(json.encode(raw));
      expect(share.spi.name, 'old-bmc');
      expect(share.bmc?.addr, 'https://10.0.0.9');
      expect(share.bmc?.certSha256, 'abcd');
      expect(share.bmc?.credId, isNull);
    });

    test('a payload from a newer build is refused', () {
      final text = ServerShareCodec.encode(
        _v5Share(version: ServerShare.formatVer + 1),
        '111111',
        ShareCarrier.qr,
      );
      expect(
        () => ServerShareCodec.decode(text, password: '111111'),
        throwsA(isA<ServerShareTooNewException>()),
      );
    });

    /// The shape carries `keys`, so accepting it in clear text would mean a
    /// file handing over a private key with no password asked for — and
    /// `needsPassword` answering false, so the user is never prompted either.
    /// Nothing has ever written one, so there is no compatibility to keep.
    test('a clear-text ServerShare is refused, keys and all', () {
      final text = json.encode({
        'version': ServerShare.formatVer,
        'spi': _fixture().spi.toJson(),
        'keys': [
          const PrivateKeyInfo(
            id: 'k1',
            name: 'laptop',
            key: _keyMaterial,
          ).toJson(),
        ],
      });
      expect(ServerShareCodec.needsPassword(text), isFalse);
      expect(
        () => ServerShareCodec.decode(text),
        throwsA(isA<ServerShareUnreadableException>()),
      );
    });

    test('a hand-edited payload says so rather than leaking a TypeError', () {
      for (final broken in [
        <String, Object?>{'version': ServerShare.formatVer},
        <String, Object?>{'version': '1', 'spi': _fixture().spi.toJson()},
        <String, Object?>{'version': ServerShare.formatVer, 'spi': 'nope'},
      ]) {
        // Through the envelope, since the encrypted branch is the only one
        // that reads this shape at all.
        final text = Cryptor.encrypt(json.encode(broken), '111111');
        expect(
          () => ServerShareCodec.decode(text, password: '111111'),
          throwsA(isA<ServerShareUnreadableException>()),
          reason: '$broken',
        );
      }
    });

    test('text that is neither shape is refused', () {
      expect(
        () => ServerShareCodec.decode('https://example.com'),
        throwsA(isA<ServerShareUnreadableException>()),
      );
      expect(
        () => ServerShareCodec.decode('[]'),
        throwsA(isA<ServerShareUnreadableException>()),
      );
    });
  });

  group('PVE', () {
    const pve = PveConfig(
      addr: 'https://127.0.0.1:8006',
      auth: PveAuth.token,
      tokenId: 'root@pam!sb',
      tokenSecret: 'secret',
    );

    test('travels beside the server and lands in its table', () {
      final spi = _seedSpi();
      Stores.pve.put(spi.id, pve);

      final share = ServerShare.of(spi);
      expect(share.pve, pve);
      final text = ServerShareCodec.encode(share, 'passphrase', ShareCarrier.file);
      final back = ServerShareCodec.decode(text, password: 'passphrase');

      final result = ServerShareInstaller.install(back);
      expect(result.spi.id, isNot(spi.id), reason: 'the id was taken here');
      expect(Stores.pve.fetch(result.spi.id), pve);
    });

    test('a payload from before its table comes without PVE', () {
      final legacy = _legacySpi();
      final spiJson = Map<String, dynamic>.from(
        jsonDecode(jsonEncode(legacy.toJson())) as Map,
      );
      spiJson['custom'] = {
        'pveAddr': 'https://10.0.0.9:8006',
        'pveIgnoreCert': true,
        'pvePwd': 'p',
      };
      final raw = <String, dynamic>{
        'version': 1,
        'spi': spiJson,
      };

      final share = ServerShare.fromJson(
        jsonDecode(jsonEncode(raw)) as Map<String, dynamic>,
      );
      expect(share.pve, isNull);
      expect(share.spi.name, legacy.base.name);
      expect(share.legacySpi?.ssh?.ip, '10.0.0.1');
    });

    test('a clear-text QR from an older build installs without PVE', () {
      final record = Map<String, dynamic>.from(
        jsonDecode(jsonEncode(_legacySpi(name: 'old').toJson())) as Map,
      );
      record['custom'] = {
        'pveAddr': 'https://10.0.0.9:8006',
        'pveIgnoreCert': true,
      };

      final share = ServerShareCodec.decode(jsonEncode(record));
      expect(share.pve, isNull);

      final result = ServerShareInstaller.install(share);
      expect(result.spi.name, 'old');
      expect(Stores.pve.fetch(result.spi.id), isNull);
    });

    test('is written only beside the server, never into its custom', () {
      final spi = _seedSpi();
      Stores.pve.put(spi.id, pve.copyWith(certSha256: 'ab12'));

      final wire =
          jsonDecode(jsonEncode(ServerShare.of(spi).toJson()))
              as Map<String, dynamic>;
      final custom = (wire['spi'] as Map)['custom'] as Map?;
      expect(custom?['pveAddr'], isNull);
      expect(
        ServerShare.fromJson(wire).pve,
        pve.copyWith(certSha256: 'ab12'),
      );
    });
  });

  group('installing', () {
    test('the key lands and the server points at it', () {
      final share = _v5Share(
        keyId: 'k1',
        keys: const [
          PrivateKeyInfo(id: 'k1', name: 'laptop', key: _keyMaterial),
        ],
      );

      final result = ServerShareInstaller.install(share);
      expect(result.addedKeys, hasLength(1));

      final stored = Stores.server.fetchOneRaw(result.spi.id);
      expect(stored, isNotNull);
      final keyId = SpiRouteQuery.primarySshCredentialOf(stored!)?.keyIds.single;
      expect(keyId, isNotNull);
      expect(Stores.key.fetchOne(keyId)?.key, _keyMaterial);
    });

    /// The case reusing `EntityStore.reconcile` would have got wrong. It
    /// resolves a name collision by taking the existing row's id, and `put`
    /// then writes the incoming material over it — so accepting a share would
    /// have replaced the receiver's own key with the sender's.
    test('a same-named local key is not overwritten', () {
      Stores.key.put(
        const PrivateKeyInfo(id: 'mine', name: 'laptop', key: _otherMaterial),
      );

      ServerShareInstaller.install(
        _v5Share(
          keyId: 'k1',
          keys: const [
            PrivateKeyInfo(id: 'k1', name: 'laptop', key: _keyMaterial),
          ],
        ),
      );

      expect(Stores.key.fetchOne('mine')?.key, _otherMaterial);
      final keys = Stores.key.fetch();
      expect(keys, hasLength(2));
      // `(1)`, the same numbering `ServerDeduplication` gives the server that
      // arrived with it. The two used to disagree.
      expect(keys.map((e) => e.name).toSet(), {'laptop', 'laptop (1)'});
    });

    test('a renamed key and its server are numbered the same way', () {
      _seedSpi(id: 'ours', name: 'web', ip: '192.168.1.9');
      Stores.key.put(
        const PrivateKeyInfo(id: 'mine', name: 'laptop', key: _otherMaterial),
      );

      final result = ServerShareInstaller.install(
        _v5Share(
          keyId: 'k1',
          keys: const [
            PrivateKeyInfo(id: 'k1', name: 'laptop', key: _keyMaterial),
          ],
        ),
      );

      expect(result.spi.name, 'web (1)');
      final installedKeyId =
          SpiRouteQuery.primarySshCredentialOf(result.spi)?.keyIds.single;
      expect(Stores.key.fetchOne(installedKeyId)?.name, 'laptop (1)');
    });

    test('a key the device already has by material is reused, not copied', () {
      Stores.key.put(
        const PrivateKeyInfo(id: 'mine', name: 'laptop', key: _keyMaterial),
      );

      final result = ServerShareInstaller.install(
        _v5Share(
          keyId: 'k1',
          // A different id and a different name, the same key.
          keys: const [
            PrivateKeyInfo(id: 'k1', name: 'their laptop', key: _keyMaterial),
          ],
        ),
      );

      expect(result.addedKeys, isEmpty);
      expect(Stores.key.fetch(), hasLength(1));
      expect(
        SpiRouteQuery.primarySshCredentialOf(result.spi)?.keyIds,
        ['mine'],
      );
    });

    test('installing the same share twice adds a second server, not a fork of '
        'the first', () {
      final share = _v5Share(
        keyId: 'k1',
        keys: const [
          PrivateKeyInfo(id: 'k1', name: 'laptop', key: _keyMaterial),
        ],
      );

      final first = ServerShareInstaller.install(share);
      final second = ServerShareInstaller.install(share);

      expect(second.spi.id, isNot(first.spi.id));
      expect(second.spi.name, isNot(first.spi.name));
      expect(Stores.server.fetch(), hasLength(2));
      // One key, because the material matched.
      expect(Stores.key.fetch(), hasLength(1));
    });

    test('nothing the receiver had is removed', () {
      _seedSpi(id: 'ours', name: 'ours', ip: '192.168.1.9');
      Stores.key.put(
        const PrivateKeyInfo(id: 'ourkey', name: 'ours', key: _otherMaterial),
      );

      ServerShareInstaller.install(_v5Share());

      expect(Stores.server.fetchOneRaw('ours'), isNotNull);
      expect(Stores.key.fetchOne('ourkey'), isNotNull);
    });

    group('findExistingShare', () {
      test('matches on id', () {
        _seedSpi(id: 'srv1');
        expect(
          ServerShareInstaller.findExistingShare(_v5Share(id: 'srv1')),
          isNotNull,
        );
      });

      test('matches on the ssh endpoint', () {
        _seedSpi(id: 'a', ip: '10.0.0.1');
        expect(
          ServerShareInstaller.findExistingShare(
            _v5Share(id: 'b', ip: '10.0.0.1'),
          )?.id,
          'a',
        );
      });

      test('a different endpoint is a different machine', () {
        _seedSpi(id: 'a', ip: '10.0.0.1');
        expect(
          ServerShareInstaller.findExistingShare(
            _v5Share(id: 'b', ip: '10.0.0.2'),
          ),
          isNull,
        );
      });

      test('two monitor-only servers are not the same machine', () {
        seedMonitorServer(id: 'a', name: 'a', url: 'https://a.example');
        final bFx = monitorServerFixture(
          id: 'b',
          name: 'b',
          url: 'https://b.example',
        );
        final bShare = ServerShare(
          version: ServerShare.formatVer,
          spi: bFx.spi,
          credentials: [for (final c in bFx.credentials) c.toJson()],
          nodes: [for (final n in bFx.nodes) n.toJson()],
        );
        expect(ServerShareInstaller.findExistingShare(bShare), isNull);
      });

      test('Tailcat servers match on tailcatAddress and ignore placeholder host', () {
        const addr1 = 'tcAQIDBAUGBwgJCgsMDQ4PEA';
        const addr2 = 'tcEBESExQVFhcYGRobHB0eHw';
        Stores.server.saveLegacy(
          const LegacySpiData(
            base: Spi(id: 'tc-a', name: 'tc-a'),
            ssh: SshCredential(
              ip: '',
              port: 22,
              user: 'ops',
              tailcatAddress: addr1,
            ),
          ),
        );

        const tcSameLegacy = LegacySpiData(
          base: Spi(id: 'tc-other-id', name: 'tc-same'),
          ssh: SshCredential(
            ip: '',
            port: 22,
            user: 'ops',
            tailcatAddress: '  $addr1  ',
          ),
        );
        expect(
          ServerShareInstaller.findExistingShare(
            ServerShare(
              version: 4,
              spi: tcSameLegacy.base,
              legacySpi: tcSameLegacy,
            ),
          )?.id,
          'tc-a',
        );

        const tcDiffLegacy = LegacySpiData(
          base: Spi(id: 'tc-b', name: 'tc-b'),
          ssh: SshCredential(
            ip: '',
            port: 22,
            user: 'ops',
            tailcatAddress: addr2,
          ),
        );
        expect(
          ServerShareInstaller.findExistingShare(
            ServerShare(
              version: 4,
              spi: tcDiffLegacy.base,
              legacySpi: tcDiffLegacy,
            ),
          ),
          isNull,
        );
      });

      test('stripped parked Tailcat servers with empty ip do not collide', () {
        Stores.server.saveLegacy(
          const LegacySpiData(
            base: Spi(id: 'parked-a', name: 'parked-a'),
            sshEnabled: false,
            monitorEnabled: true,
            ssh: SshCredential(ip: '', port: 22, user: 'root'),
            monitorHttp: MonitorHttpCredential(addr: 'https://10.0.0.1:3770'),
          ),
        );
        const parkedBLegacy = LegacySpiData(
          base: Spi(id: 'parked-b', name: 'parked-b'),
          sshEnabled: false,
          monitorEnabled: true,
          ssh: SshCredential(ip: '', port: 22, user: 'root'),
          monitorHttp: MonitorHttpCredential(addr: 'https://10.0.0.2:3770'),
        );
        expect(
          ServerShareInstaller.findExistingShare(
            ServerShare(
              version: 4,
              spi: parkedBLegacy.base,
              legacySpi: parkedBLegacy,
            ),
          ),
          isNull,
        );
      });
    });

    group('legacy proxy share & import safeguards', () {
      test(
        'importing a legacy proxy whose derived credential id is held does not overwrite that credential',
        () {
          const incomingId = 'legacy-px-1';
          final existingCredId = RouteIds.proxyCredential(incomingId);
          Stores.credential.put(
            route.ProxyCredential(
              id: existingCredId,
              name: 'kept-cred',
              user: 'kept-user',
              pwd: 'kept-secret',
            ),
          );
          HeldRows.markHeld(Stores.credential.db, 'credential', existingCredId);
          Stores.credential.dropCache();

          const incomingProxy = SshProxy(
            id: incomingId,
            name: 'corp',
            type: SshProxyType.socks5,
            host: 'proxy.example',
            port: 1080,
            user: 'attacker',
            pwd: 'new-password',
          );
          const legacyPayload = LegacySpiData(
            base: Spi(id: 'srv-px', name: 'srv-px'),
            ssh: SshCredential(
              ip: '10.0.0.9',
              port: 22,
              user: 'root',
              proxyId: incomingId,
            ),
          );
          const payload = ServerShare(
            version: 4,
            spi: Spi(id: 'srv-px', name: 'srv-px'),
            legacySpi: legacyPayload,
            proxy: incomingProxy,
          );

          final installed = ServerShareInstaller.install(payload);
          final heldRow = Stores.credential.db
              .select('SELECT user, pwd, held FROM credential WHERE id = ?;', [
                existingCredId,
              ])
              .single;
          expect(heldRow['user'], 'kept-user');
          expect(heldRow['pwd'], 'kept-secret');
          expect(heldRow['held'], 1);

          final installedProxies = Stores.node
              .fetchShared(kind: NodeKind.proxy)
              .whereType<ProxyNode>()
              .toList();
          expect(installedProxies, hasLength(1));
          expect(installedProxies.single.id, isNot(incomingId));
          expect(
            installedProxies.single.credentialId,
            isNot(existingCredId),
          );
          expect(
            SpiRouteQuery.primarySshNodeOf(installed.spi)?.via,
            installedProxies.single.id,
          );
        },
      );

      test(
        'share omits a proxy whose credential reference is pending and keeps unauthenticated proxies',
        () {
          const pendingProxyId = 'px-pending-cred';
          Stores.node.put(
            const ProxyNode(
              id: pendingProxyId,
              name: 'pending-proxy',
              type: ProxyType.socks5,
              host: '10.0.0.50',
              port: 1080,
            ),
          );
          PendingRefs.setNodeCred(
            Stores.node.db,
            pendingProxyId,
            'missing-cred-id',
          );

          final spiPending = _seedSpi(
            id: 'srv-pending-px',
            name: 'srv-pending-px',
            ip: '10.0.0.10',
            via: pendingProxyId,
          );
          expect(
            ServerShare.omissionsOf(spiPending),
            contains(ServerShareOmission.missingProxy),
          );
          final pendingShare = ServerShare.of(spiPending);
          expect(pendingShare.spi.routes, isEmpty);
          expect(pendingShare.decodedNodes, isEmpty);

          const unauthProxyId = 'px-unauth';
          Stores.node.put(
            const ProxyNode(
              id: unauthProxyId,
              name: 'open-proxy',
              type: ProxyType.http,
              host: '10.0.0.51',
              port: 8080,
            ),
          );
          final spiUnauth = _seedSpi(
            id: 'srv-unauth-px',
            name: 'srv-unauth-px',
            ip: '10.0.0.11',
            via: unauthProxyId,
          );
          expect(
            ServerShare.omissionsOf(spiUnauth),
            isNot(contains(ServerShareOmission.missingProxy)),
          );
          final unauthShare = ServerShare.of(spiUnauth);
          final sharedProxy =
              unauthShare.decodedNodes.whereType<ProxyNode>().single;
          expect(sharedProxy.id, unauthProxyId);
          expect(sharedProxy.credentialId, isNull);
          expect(
            unauthShare.decodedNodes.whereType<SshNode>().single.via,
            unauthProxyId,
          );
        },
      );

      test(
        'legacy share with enabled Monitor and disabled SSH missing jump imports and preserves pending link, while enabled missing jump still fails closed',
        () {
          const disabledJumpLegacy = LegacySpiData(
            base: Spi(id: 'srv-mon-ok', name: 'srv-mon-ok'),
            sshEnabled: false,
            monitorEnabled: true,
            ssh: SshCredential(
              ip: '10.0.0.20',
              port: 22,
              user: 'ops',
              jumpIds: ['missing-bastion'],
            ),
            monitorHttp: MonitorHttpCredential(addr: 'https://10.0.0.20:3770'),
          );
          const disabledJumpShare = ServerShare(
            version: 4,
            spi: Spi(id: 'srv-mon-ok', name: 'srv-mon-ok'),
            legacySpi: disabledJumpLegacy,
          );

          final installed = ServerShareInstaller.install(disabledJumpShare);
          final enabledRoutes = [
            for (final r in installed.spi.routes)
              if (r.enabled) r,
          ];
          final disabledRoutes = [
            for (final r in installed.spi.routes)
              if (!r.enabled) r,
          ];
          expect(enabledRoutes, hasLength(1));
          expect(
            Stores.node.fetchOneRaw(enabledRoutes.single.nodeId),
            isA<MonitorNode>(),
          );
          expect(disabledRoutes, hasLength(1));
          final disabledSshNodeId = disabledRoutes.single.nodeId;
          expect(
            Stores.node.fetchOneRaw(disabledSshNodeId),
            isA<SshNode>(),
          );
          expect(
            PendingRefs.allNodeVias(Stores.node.db)[disabledSshNodeId],
            RouteIds.sshNode('missing-bastion'),
          );

          const enabledJumpLegacy = LegacySpiData(
            base: Spi(id: 'srv-ssh-bad', name: 'srv-ssh-bad'),
            sshEnabled: true,
            monitorEnabled: true,
            ssh: SshCredential(
              ip: '10.0.0.21',
              port: 22,
              user: 'ops',
              jumpIds: ['missing-bastion'],
            ),
            monitorHttp: MonitorHttpCredential(addr: 'https://10.0.0.21:3770'),
          );
          const enabledJumpShare = ServerShare(
            version: 4,
            spi: Spi(id: 'srv-ssh-bad', name: 'srv-ssh-bad'),
            legacySpi: enabledJumpLegacy,
          );
          expect(
            () => ServerShareInstaller.install(enabledJumpShare),
            throwsA(isA<RouteValidationException>()),
          );
        },
      );

      test('carriesSecret detects a Cloudflare service token', () {
        const cfWithSecret = CloudflareNode(
          id: 'cf_sec',
          ownerServerId: 'srv1',
          credentialId: 'cf_tok',
        );
        const cfToken = route.CloudflareCredential(
          id: 'cf_tok',
          ownerServerId: 'srv1',
          clientId: 'id.access',
          clientSecret: 'secret-value',
        );
        const cfBrowserOnly = CloudflareNode(
          id: 'cf_browser',
          ownerServerId: 'srv1',
        );
        const sshNode = SshNode(
          id: 'ssh1',
          ownerServerId: 'srv1',
          host: 'ssh.example.com',
          credentialId: 'c1',
          via: 'cf_sec',
        );
        const cred = route.SshCredential(
          id: 'c1',
          ownerServerId: 'srv1',
          user: 'root',
        );
        final withSecret = ServerShare(
          version: ServerShare.formatVer,
          spi: const Spi(
            id: 'srv1',
            name: 'cf',
            routes: [ServerRoute(nodeId: 'ssh1')],
          ),
          credentials: [cred.toJson(), cfToken.toJson()],
          nodes: [sshNode.toJson(), cfWithSecret.toJson()],
        );
        final withoutSecret = ServerShare(
          version: ServerShare.formatVer,
          spi: const Spi(
            id: 'srv1',
            name: 'cf',
            routes: [ServerRoute(nodeId: 'ssh1')],
          ),
          credentials: [cred.toJson()],
          nodes: [
            sshNode.copyWith(via: () => 'cf_browser').toJson(),
            cfBrowserOnly.toJson(),
          ],
        );
        expect(withSecret.carriesSecret, isTrue);
        expect(withoutSecret.carriesSecret, isFalse);
      });
    });
  });
}
