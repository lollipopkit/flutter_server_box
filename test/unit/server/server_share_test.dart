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
import 'package:server_box/core/utils/server_share_codec.dart';
import 'package:server_box/data/model/app/share/server_share.dart';
import 'package:server_box/data/model/bmc/bmc_credential.dart';
import 'package:server_box/data/model/bmc/bmc_target.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/legacy_spi.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/monitor/monitor_http_credential.dart';
import 'package:server_box/data/model/server/private_key_info.dart';
import 'package:server_box/data/model/server/pve_config.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/model/server/ssh_proxy.dart';
import 'package:server_box/data/store/pending_ref.dart';
import 'package:server_box/data/store/stores.dart';

import '../../helpers/test_db.dart';

const _keyMaterial = '-----BEGIN OPENSSH PRIVATE KEY-----\nabc\n-----END-----';
const _otherMaterial = '-----BEGIN OPENSSH PRIVATE KEY-----\nxyz\n-----END-----';

Spi _spi({
  String id = 'srv1',
  String name = 'web',
  String ip = '10.0.0.1',
  String? keyId,
  String? jumpId,
  String? keyPath,
}) => Spi(
  id: id,
  name: name,
  ssh: SshCredential(
    ip: ip,
    port: 22,
    user: 'root',
    pwd: 'hunter2',
    keyId: keyId,
    identityFiles: keyPath == null ? null : [keyPath],
    jumpIds: jumpId == null ? null : [jumpId],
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
      final share = ServerShare.of(_spi(keyId: 'k1'));

      expect(share.keys, hasLength(1));
      expect(share.keys.single.key, _keyMaterial);
      expect(share.spi.ssh?.keyId, 'k1');
      // The point of carrying it at all: the password is not the only
      // credential a server has, and a QR that dropped this was a server the
      // receiver could not connect with.
      expect(share.spi.ssh?.pwd, 'hunter2');
    });

    test('references that only mean something here are dropped', () {
      final host = _spi(
        jumpId: 'other-server',
        keyPath: '/home/me/.ssh/id_ed25519',
      );
      Stores.server.put(host);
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

      expect(share.spi.ssh?.resolvedJumpIds.firstOrNull, isNull);
      expect(share.spi.ssh?.resolvedIdentityFiles.firstOrNull, isNull);
      expect(share.bmc?.credId, isNull);
      // The address is not a reference and survives; only the account goes.
      expect(share.bmc?.addr, 'https://bmc.local');
    });

    test('tailscale account bindings are stripped and reported as omitted', () {
      const withTailscale = Spi(
        id: 'srv-ts',
        name: 'ts-host',
        ssh: SshCredential(
          ip: '100.64.0.10',
          port: 22,
          user: 'root',
          tailscaleAccountId: 'ts-acc-1',
        ),
        monitorHttp: MonitorHttpCredential(
          addr: 'https://100.64.0.10:3770',
          tailscaleAccountId: 'ts-acc-1',
        ),
      );

      expect(
        ServerShare.omissionsOf(withTailscale),
        contains(ServerShareOmission.tailscale),
      );
      final share = ServerShare.of(withTailscale);
      expect(share.spi.ssh?.tailscaleAccountId, isNull);
      expect(share.spi.monitorHttp?.tailscaleAccountId, isNull);
    });

    test('a key id nothing can resolve is dropped, not handed over', () {
      // The sender's store has no `k-gone`. Keeping the id would hand over a
      // server that looks like it uses key auth and cannot authenticate.
      final share = ServerShare.of(_spi(keyId: 'k-gone'));
      expect(share.keys, isEmpty);
      expect(share.spi.ssh?.keyId, isNull);
    });

    test('omissionsOf names each of them', () {
      expect(ServerShare.omissionsOf(_spi()), isEmpty);
      expect(
        ServerShare.omissionsOf(_spi(jumpId: 'x')),
        contains(ServerShareOmission.jumpServer),
      );
      expect(
        ServerShare.omissionsOf(_spi(keyPath: '/x')),
        contains(ServerShareOmission.localKeyPath),
      );
      expect(
        ServerShare.omissionsOf(_spi(keyId: 'k-gone')),
        contains(ServerShareOmission.missingKey),
      );
      final hostWithBmc = _spi(id: 'srv-bmc');
      Stores.server.put(hostWithBmc);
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
      final bare = Spi(
        id: 'srv1',
        name: 'web',
        ssh: const SshCredential(ip: '10.0.0.1', port: 22, user: 'root'),
      );
      expect(ServerShare.of(bare).carriesSecret, isFalse);
      expect(ServerShare.of(_spi()).carriesSecret, isTrue);

      Stores.server.put(bare);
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

      const tailcatBare = Spi(
        id: 'srv-tc-bare',
        name: 'tc-bare',
        ssh: SshCredential(
          ip: '',
          port: 22,
          user: 'root',
          tailcatAddress: 'tcAQIDBAUGBwgJCgsMDQ4PEA',
        ),
      );
      final tcShare = ServerShare.of(tailcatBare);
      expect(tcShare.carriesSecret, isTrue);
      expect(tcShare.version, 4);
      expect(ServerShare.of(bare).version, 1);
    });
  });

  group('codec', () {
    test('a QR payload round-trips under its code', () {
      final share = ServerShare.of(_spi(), ttl: ShareCarrier.qr.ttl);
      final code = ServerShareCodec.generateCode();
      final text = ServerShareCodec.encode(share, code, ShareCarrier.qr);

      expect(ServerShareCodec.needsPassword(text), isTrue);
      final back = ServerShareCodec.decode(text, password: code);
      expect(back.spi.name, 'web');
      expect(back.spi.ssh?.pwd, 'hunter2');
    });

    test('generateCode is six digits', () {
      for (var i = 0; i < 50; i++) {
        final code = ServerShareCodec.generateCode();
        expect(code, hasLength(ServerShareCodec.codeDigits));
        expect(int.tryParse(code), isNotNull);
      }
    });

    test('a file payload round-trips under its passphrase', () {
      final share = ServerShare.of(_spi());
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
        ServerShare.of(_spi()),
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
        ServerShare.of(_spi()),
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
      final expired = ServerShare(
        version: ServerShare.formatVer,
        spi: _spi(),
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
      expect(ServerShare.of(_spi()).isExpired(), isFalse);
    });

    test('the boundary is exclusive', () {
      final at = DateTime(2026, 1, 1);
      final share = ServerShare(
        version: ServerShare.formatVer,
        spi: _spi(),
        expiresAt: at.millisecondsSinceEpoch,
      );
      expect(share.isExpired(at), isFalse);
      expect(share.isExpired(at.add(const Duration(milliseconds: 1))), isTrue);
    });

    /// Every QR shared before this format is a bare `Spi` in clear text. One
    /// printed and stuck on a rack has to keep working.
    test('a clear-text Spi from an older build still reads', () {
      final legacy = json.encode(_spi(name: 'old').toJson());
      expect(ServerShareCodec.needsPassword(legacy), isFalse);
      final share = ServerShareCodec.decode(legacy);
      expect(share.spi.name, 'old');
      expect(share.keys, isEmpty);
      expect(share.bmc, isNull);
    });

    test('a clear-text Spi with legacy nested bmc lifts bmc and strips credId', () {
      final raw = Map<String, dynamic>.from(_spi(name: 'old-bmc').toJson())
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
        ServerShare(
          version: ServerShare.formatVer + 1,
          spi: _spi(),
        ),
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
        'spi': _spi().toJson(),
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
        <String, Object?>{'version': '1', 'spi': _spi().toJson()},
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
      final spi = _spi();
      Stores.server.put(spi);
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
      final json = ServerShare(version: 1, spi: _spi()).toJson();
      final spiJson = Map<String, dynamic>.from(
        jsonDecode(jsonEncode(json['spi'])) as Map,
      );
      spiJson['custom'] = {
        'pveAddr': 'https://10.0.0.9:8006',
        'pveIgnoreCert': true,
        'pvePwd': 'p',
      };
      json
        ..['spi'] = spiJson
        ..remove('pve');

      final share = ServerShare.fromJson(
        jsonDecode(jsonEncode(json)) as Map<String, dynamic>,
      );
      expect(share.pve, isNull);
      expect(share.spi.name, _spi().name);
    });

    test('a clear-text QR from an older build installs without PVE', () {
      final record = Map<String, dynamic>.from(
        jsonDecode(jsonEncode(_spi(name: 'old').toJson())) as Map,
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
      final spi = _spi();
      Stores.server.put(spi);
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
      final share = ServerShare(
        version: ServerShare.formatVer,
        spi: _spi(keyId: 'k1'),
        keys: const [
          PrivateKeyInfo(id: 'k1', name: 'laptop', key: _keyMaterial),
        ],
      );

      final result = ServerShareInstaller.install(share);
      expect(result.addedKeys, hasLength(1));

      final stored = Stores.server.fetchOneRaw(result.spi.id);
      expect(stored, isNotNull);
      final keyId = stored!.ssh?.keyId;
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
        ServerShare(
          version: ServerShare.formatVer,
          spi: _spi(keyId: 'k1'),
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
      Stores.server.put(_spi(id: 'ours', name: 'web', ip: '192.168.1.9'));
      Stores.key.put(
        const PrivateKeyInfo(id: 'mine', name: 'laptop', key: _otherMaterial),
      );

      final result = ServerShareInstaller.install(
        ServerShare(
          version: ServerShare.formatVer,
          spi: _spi(keyId: 'k1'),
          keys: const [
            PrivateKeyInfo(id: 'k1', name: 'laptop', key: _keyMaterial),
          ],
        ),
      );

      expect(result.spi.name, 'web (1)');
      expect(Stores.key.fetchOne(result.spi.ssh?.keyId)?.name, 'laptop (1)');
    });

    test('a key the device already has by material is reused, not copied', () {
      Stores.key.put(
        const PrivateKeyInfo(id: 'mine', name: 'laptop', key: _keyMaterial),
      );

      final result = ServerShareInstaller.install(
        ServerShare(
          version: ServerShare.formatVer,
          spi: _spi(keyId: 'k1'),
          // A different id and a different name, the same key.
          keys: const [
            PrivateKeyInfo(id: 'k1', name: 'their laptop', key: _keyMaterial),
          ],
        ),
      );

      expect(result.addedKeys, isEmpty);
      expect(Stores.key.fetch(), hasLength(1));
      expect(result.spi.ssh?.keyId, 'mine');
    });

    test('installing the same share twice adds a second server, not a fork of '
        'the first', () {
      final share = ServerShare(
        version: ServerShare.formatVer,
        spi: _spi(keyId: 'k1'),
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
      Stores.server.put(_spi(id: 'ours', name: 'ours', ip: '192.168.1.9'));
      Stores.key.put(
        const PrivateKeyInfo(id: 'ourkey', name: 'ours', key: _otherMaterial),
      );

      ServerShareInstaller.install(
        ServerShare(version: ServerShare.formatVer, spi: _spi()),
      );

      expect(Stores.server.fetchOneRaw('ours'), isNotNull);
      expect(Stores.key.fetchOne('ourkey'), isNotNull);
    });

    group('findExisting', () {
      test('matches on id', () {
        Stores.server.put(_spi(id: 'srv1'));
        expect(ServerShareInstaller.findExisting(_spi(id: 'srv1')), isNotNull);
      });

      test('matches on the ssh endpoint', () {
        Stores.server.put(_spi(id: 'a', ip: '10.0.0.1'));
        expect(
          ServerShareInstaller.findExisting(_spi(id: 'b', ip: '10.0.0.1'))?.id,
          'a',
        );
      });

      test('a different endpoint is a different machine', () {
        Stores.server.put(_spi(id: 'a', ip: '10.0.0.1'));
        expect(
          ServerShareInstaller.findExisting(_spi(id: 'b', ip: '10.0.0.2')),
          isNull,
        );
      });

      /// `Spi.isSameAs` used to answer yes here, comparing SSH credentials
      /// and nothing else; with no SSH on either side it now compares the
      /// agents' addresses, and the two paths agree.
      test('two monitor-only servers are not the same machine', () {
        const a = Spi(
          id: 'a',
          name: 'a',
          monitorHttp: MonitorHttpCredential(addr: 'https://a.example'),
        );
        const b = Spi(
          id: 'b',
          name: 'b',
          monitorHttp: MonitorHttpCredential(addr: 'https://b.example'),
        );
        Stores.server.put(a);
        expect(ServerShareInstaller.findExisting(b), isNull);
        expect(a.isSameAs(b), isFalse);
      });

      test('Tailcat servers match on tailcatAddress and ignore placeholder host', () {
        const addr1 = 'tcAQIDBAUGBwgJCgsMDQ4PEA';
        const addr2 = 'tcEBESExQVFhcYGRobHB0eHw';
        const tcA = Spi(
          id: 'tc-a',
          name: 'tc-a',
          ssh: SshCredential(
            ip: '',
            port: 22,
            user: 'ops',
            tailcatAddress: addr1,
          ),
        );
        Stores.server.put(tcA);

        const tcSame = Spi(
          id: 'tc-other-id',
          name: 'tc-same',
          ssh: SshCredential(
            ip: '',
            port: 22,
            user: 'ops',
            tailcatAddress: '  $addr1  ',
          ),
        );
        expect(ServerShareInstaller.findExisting(tcSame)?.id, 'tc-a');

        const tcDiffAddr = Spi(
          id: 'tc-b',
          name: 'tc-b',
          ssh: SshCredential(
            ip: '',
            port: 22,
            user: 'ops',
            tailcatAddress: addr2,
          ),
        );
        expect(ServerShareInstaller.findExisting(tcDiffAddr), isNull);
      });

      test('stripped parked Tailcat servers with empty ip do not collide', () {
        const parkedA = Spi(
          id: 'parked-a',
          name: 'parked-a',
          sshEnabled: false,
          monitorEnabled: true,
          ssh: SshCredential(ip: '', port: 22, user: 'root'),
          monitorHttp: MonitorHttpCredential(addr: 'https://10.0.0.1:3770'),
        );
        const parkedB = Spi(
          id: 'parked-b',
          name: 'parked-b',
          sshEnabled: false,
          monitorEnabled: true,
          ssh: SshCredential(ip: '', port: 22, user: 'root'),
          monitorHttp: MonitorHttpCredential(addr: 'https://10.0.0.2:3770'),
        );
        Stores.server.put(parkedA);
        expect(ServerShareInstaller.findExisting(parkedB), isNull);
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
          const payload = ServerShare(
            version: 4,
            spi: Spi(
              id: 'srv-px',
              name: 'srv-px',
              ssh: SshCredential(
                ip: '10.0.0.9',
                port: 22,
                user: 'root',
                proxyId: incomingId,
              ),
            ),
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
          expect(installed.spi.ssh?.proxyId, installedProxies.single.id);
        },
      );

      test(
        'legacy share omits a proxy whose credential reference is pending and keeps unauthenticated proxies',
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

          const spiPending = Spi(
            id: 'srv-pending-px',
            name: 'srv-pending-px',
            ssh: SshCredential(
              ip: '10.0.0.10',
              port: 22,
              user: 'root',
              proxyId: pendingProxyId,
            ),
          );
          expect(
            ServerShare.omissionsOf(spiPending),
            contains(ServerShareOmission.missingProxy),
          );
          final pendingShare = ServerShare.of(spiPending);
          expect(pendingShare.proxy, isNull);
          expect(pendingShare.spi.ssh?.proxyId, isNull);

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
          const spiUnauth = Spi(
            id: 'srv-unauth-px',
            name: 'srv-unauth-px',
            ssh: SshCredential(
              ip: '10.0.0.11',
              port: 22,
              user: 'root',
              proxyId: unauthProxyId,
            ),
          );
          expect(
            ServerShare.omissionsOf(spiUnauth),
            isNot(contains(ServerShareOmission.missingProxy)),
          );
          final unauthShare = ServerShare.of(spiUnauth);
          expect(unauthShare.proxy?.id, unauthProxyId);
          expect(unauthShare.proxy?.user, isNull);
          expect(unauthShare.proxy?.pwd, isNull);
          expect(unauthShare.spi.ssh?.proxyId, unauthProxyId);
        },
      );
    });
  });
}
