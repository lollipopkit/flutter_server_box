import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/bmc/bmc_cfg.dart';
import 'package:server_box/data/model/bmc/bmc_target.dart';
import 'package:server_box/data/model/route/credential.dart' as rc;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/pve_config.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/wol_cfg.dart';
import 'package:server_box/view/page/server/edit/sections.dart';

import '../../helpers/route_fixture.dart';

void main() {
  group('PveSectionState', () {
    test('init, ensureLocalAddr, secretControllers, and forgetCert', () {
      final state = PveSectionState();
      addTearDown(state.dispose);

      expect(state.secretControllers, [state.pwdCtrl, state.tokenSecretCtrl]);
      expect(state.useToken.value, isTrue);

      state.init(null);
      expect(state.addrCtrl.text, isEmpty);

      state.ensureLocalAddr();
      expect(state.addrCtrl.text, PveConfig.localAddr);

      // Does not overwrite an existing address
      state.addrCtrl.text = 'https://10.0.0.2:8006';
      state.ensureLocalAddr();
      expect(state.addrCtrl.text, 'https://10.0.0.2:8006');

      const cfg = PveConfig(
        addr: 'https://pve.local:8006',
        auth: PveAuth.password,
        pwd: 'secret',
        tokenId: 'root@pam!tok',
        tokenSecret: 'tsec',
        certSha256: 'deadbeef',
      );
      state.init(cfg);
      expect(state.addrCtrl.text, cfg.addr);
      expect(state.useToken.value, isFalse);
      expect(state.pwdCtrl.text, 'secret');
      expect(state.tokenIdCtrl.text, 'root@pam!tok');
      expect(state.tokenSecretCtrl.text, 'tsec');
      expect(state.cert.value, 'deadbeef');

      state.forgetCert();
      expect(state.cert.value, isNull);
    });

    test('validate handles blank, token auth, password auth, and cert pinning', () {
      final state = PveSectionState();
      addTearDown(state.dispose);

      // Blank address -> valid null
      final blank = state.validate(
        hasSshUser: true,
        sshKeyId: null,
        stored: null,
      );
      expect(blank, isA<SectionValid<PveConfig?, PveValidationError>>());
      expect((blank as SectionValid).value, isNull);

      // Token mode: invalid tokenId
      state.addrCtrl.text = 'https://127.0.0.1:8006';
      state.useToken.value = true;
      state.tokenIdCtrl.text = 'not-a-token';
      expect(
        (state.validate(hasSshUser: true, sshKeyId: null, stored: null)
                as SectionInvalid)
            .error,
        PveValidationError.invalidTokenId,
      );

      // Token mode: missing secret
      state.tokenIdCtrl.text = 'root@pam!box';
      state.tokenSecretCtrl.text = '   ';
      expect(
        (state.validate(hasSshUser: true, sshKeyId: null, stored: null)
                as SectionInvalid)
            .error,
        PveValidationError.missingTokenSecret,
      );

      // Token mode: valid, preserves stored cert when addr matches
      state.tokenSecretCtrl.text = 'my-secret';
      const stored = PveConfig(
        addr: 'https://127.0.0.1:8006',
        certSha256: 'aabbcc',
      );
      final validTok =
          state.validate(hasSshUser: false, sshKeyId: null, stored: stored)
              as SectionValid<PveConfig?, PveValidationError>;
      expect(validTok.value?.auth, PveAuth.token);
      expect(validTok.value?.tokenId, 'root@pam!box');
      expect(validTok.value?.tokenSecret, 'my-secret');
      expect(validTok.value?.pwd, isNull);
      expect(validTok.value?.certSha256, 'aabbcc');

      // Forgetting cert drops pinnedCert even when stored has it
      state.forgetCert();
      final afterForget =
          state.validate(hasSshUser: false, sshKeyId: null, stored: stored)
              as SectionValid<PveConfig?, PveValidationError>;
      expect(afterForget.value?.certSha256, isNull);

      // Password mode: requires SSH user
      state.useToken.value = false;
      state.pwdCtrl.text = 'pve-pass';
      expect(
        (state.validate(hasSshUser: false, sshKeyId: 'k1', stored: null)
                as SectionInvalid)
            .error,
        PveValidationError.missingSshUser,
      );

      // Password mode with SSH key keeps PVE password; without SSH key clears it
      final withKey =
          state.validate(hasSshUser: true, sshKeyId: 'key-1', stored: null)
              as SectionValid<PveConfig?, PveValidationError>;
      expect(withKey.value?.auth, PveAuth.password);
      expect(withKey.value?.pwd, 'pve-pass');

      final withoutKey =
          state.validate(hasSshUser: true, sshKeyId: null, stored: null)
              as SectionValid<PveConfig?, PveValidationError>;
      expect(withoutKey.value?.pwd, isNull);
    });

    test('keepPinFor preserves pin only when far end is unchanged', () {
      const cfg = PveConfig(
        addr: 'https://127.0.0.1:8006',
        certSha256: 'pin123',
      );
      final oldSrv = sshServerFixture(id: '1', name: 'A', host: '10.0.0.1', port: 22);
      final sameEnd = sshServerFixture(id: '1', name: 'Renamed', host: '10.0.0.1', port: 22);
      final diffIp = sshServerFixture(id: '1', name: 'A', host: '10.0.0.2', port: 22);

      expect(
        PveSectionState.keepPinFor(
          null,
          oldSpi: oldSrv.spi,
          nextSpi: sameEnd.spi,
          oldNodes: oldSrv.nodesById,
          nextNodes: sameEnd.nodesById,
        ),
        isNull,
      );
      expect(
        PveSectionState.keepPinFor(
          cfg,
          oldSpi: oldSrv.spi,
          nextSpi: sameEnd.spi,
          oldNodes: oldSrv.nodesById,
          nextNodes: sameEnd.nodesById,
        )?.certSha256,
        'pin123',
      );
      expect(
        PveSectionState.keepPinFor(
          cfg,
          oldSpi: oldSrv.spi,
          nextSpi: diffIp.spi,
          oldNodes: oldSrv.nodesById,
          nextNodes: diffIp.nodesById,
        )?.certSha256,
        isNull,
      );
      expect(
        PveSectionState.keepPinFor(
          cfg,
          oldSpi: null,
          nextSpi: sameEnd.spi,
          nextNodes: sameEnd.nodesById,
        )?.certSha256,
        isNull,
      );
    });

    test('keepPinFor drops cert pin when owned TailcatNode or CommandNode hop target changes in place', () {
      const cfg = PveConfig(
        addr: 'https://127.0.0.1:8006',
        auth: PveAuth.password,
        pwd: 'pw',
        certSha256: 'pin-abc',
      );
      const spi = Spi(
        id: 's1',
        name: 'S1',
        routes: [ServerRoute(nodeId: 'n-ssh')],
      );
      const sshNode = SshNode(
        id: 'n-ssh',
        ownerServerId: 's1',
        host: 'tailcat',
        port: 22,
        credentialId: 'c1',
        via: 'n-hop',
      );
      final oldTailcatNodes = <String, Node>{
        'n-ssh': sshNode,
        'n-hop': const TailcatNode(
          id: 'n-hop',
          ownerServerId: 's1',
          address: 'tc-host-a',
        ),
      };
      final sameTailcatNodes = Map<String, Node>.from(oldTailcatNodes);
      final changedTailcatNodes = <String, Node>{
        'n-ssh': sshNode,
        'n-hop': const TailcatNode(
          id: 'n-hop',
          ownerServerId: 's1',
          address: 'tc-host-b',
        ),
      };
      expect(
        PveSectionState.keepPinFor(
          cfg,
          oldSpi: spi,
          nextSpi: spi,
          oldNodes: oldTailcatNodes,
          nextNodes: sameTailcatNodes,
        )?.certSha256,
        'pin-abc',
      );
      expect(
        PveSectionState.keepPinFor(
          cfg,
          oldSpi: spi,
          nextSpi: spi,
          oldNodes: oldTailcatNodes,
          nextNodes: changedTailcatNodes,
        )?.certSha256,
        isNull,
      );

      final oldCmdNodes = <String, Node>{
        'n-ssh': sshNode,
        'n-hop': const CommandNode(
          id: 'n-hop',
          ownerServerId: 's1',
          command: 'nc host-a 22',
        ),
      };
      final changedCmdNodes = <String, Node>{
        'n-ssh': sshNode,
        'n-hop': const CommandNode(
          id: 'n-hop',
          ownerServerId: 's1',
          command: 'nc host-b 22',
        ),
      };
      expect(
        PveSectionState.keepPinFor(
          cfg,
          oldSpi: spi,
          nextSpi: spi,
          oldNodes: oldCmdNodes,
          nextNodes: changedCmdNodes,
        )?.certSha256,
        isNull,
      );

      // Changing SSH controlPath must also invalidate the PVE cert pin.
      final cpA = <String, Node>{
        'n-ssh': const SshNode(
          id: 'n-ssh',
          ownerServerId: 's1',
          host: '10.0.0.1',
          port: 22,
          credentialId: 'c1',
          controlPath: '/tmp/cm-a',
        ),
      };
      final cpB = <String, Node>{
        'n-ssh': const SshNode(
          id: 'n-ssh',
          ownerServerId: 's1',
          host: '10.0.0.1',
          port: 22,
          credentialId: 'c1',
          controlPath: '/tmp/cm-b',
        ),
      };
      expect(
        PveSectionState.keepPinFor(
          cfg,
          oldSpi: spi,
          nextSpi: spi,
          oldNodes: cpA,
          nextNodes: cpB,
        )?.certSha256,
        isNull,
      );
    });
  });

  group('BmcSectionState', () {
    test('init, pinning, build, and validate cover empty, invalidAddr, missingAccount, and valid', () {
      final state = BmcSectionState();
      addTearDown(state.dispose);

      expect(state.build(), isNull);
      expect(
        (state.validate() as SectionValid<BmcCfg?, BmcValidationError>).value,
        isNull,
      );

      state.init(
        const BmcTarget(
          id: 'bmc-1',
          name: 'Rack1',
          addr: 'https://10.0.0.9',
          credId: 'cred-1',
          certSha256: 'ff00',
        ),
      );
      expect(state.pinnedCertForCurrentAddr, 'ff00');

      final valid = state.validate() as SectionValid<BmcCfg?, BmcValidationError>;
      expect(valid.value?.addr, 'https://10.0.0.9');
      expect(valid.value?.credId, 'cred-1');
      expect(valid.value?.certSha256, 'ff00');

      // Changing addr invalidates pinnedCertForCurrentAddr
      state.addrCtrl.text = 'https://10.0.0.10';
      expect(state.pinnedCertForCurrentAddr, isNull);
      state.setPinnedCert(addr: 'https://10.0.0.10', pin: '1122');
      expect(state.pinnedCertForCurrentAddr, '1122');

      // Missing account
      state.credId.value = null;
      expect(
        (state.validate() as SectionInvalid<BmcCfg?, BmcValidationError>).error,
        BmcValidationError.missingAccount,
      );

      // Invalid (non-https) address
      state.addrCtrl.text = 'http://10.0.0.10';
      expect(
        (state.validate() as SectionInvalid<BmcCfg?, BmcValidationError>).error,
        BmcValidationError.invalidAddr,
      );
    });
  });

  group('MonitorSectionState', () {
    test('init, initFromNode, tlsAddr, and cert pinning', () {
      final state = MonitorSectionState();
      addTearDown(state.dispose);

      expect(state.secretControllers, [state.pwdCtrl]);
      expect(state.tlsAddr, isNull);

      final prevNode = MonitorNode(
        id: 'mon-1',
        ownerServerId: 's1',
        url: Uri.parse('https://agent.example.com:3770'),
        credentialId: 'mc-1',
        certSha256: 'abc123',
        allowInsecure: true,
      );
      const prevCred = rc.MonitorCredential(
        id: 'mc-1',
        ownerServerId: 's1',
        pwd: 'pw',
      );
      state.initFromNode(prevNode, prevCred);
      expect(state.tlsAddr, 'https://agent.example.com:3770');
      expect(state.pinnedCertForCurrentAddr, 'abc123');
      expect(state.allowInsecure.value, isTrue);

      state.clearCert();
      expect(state.pinnedCertForCurrentAddr, isNull);

      var notifications = 0;
      state.certListenable.addListener(() => notifications++);
      state.setPinnedCert(addr: 'https://agent.example.com:3770', pin: 'newpin');
      expect(notifications, 1);
      expect(state.pinnedCertForCurrentAddr, 'newpin');

      // Changing the URL invalidates the pin for the previous URL.
      state.addrCtrl.text = 'https://other.example.com:3770';
      expect(state.pinnedCertForCurrentAddr, isNull);

      // Plaintext HTTP URL never retains a cert pin even when cert is set.
      state.initFromNode(
        MonitorNode(
          id: 'mon-2',
          ownerServerId: 's1',
          url: Uri.parse('http://10.0.0.1:3770'),
          credentialId: 'mc-1',
          certSha256: 'stale-pin',
        ),
        prevCred,
      );
      expect(state.tlsAddr, isNull);
      expect(state.pinnedCertForCurrentAddr, isNull);
    });
  });

  group('WolSectionState', () {
    test('init, build, and validate handle empty, invalid, and valid WOL configs', () {
      final state = WolSectionState();
      addTearDown(state.dispose);

      expect(state.secretControllers, [state.pwdCtrl]);
      expect(state.build(), isNull);
      expect((state.validate() as SectionValid).value, isNull);

      state.init(
        const WakeOnLanCfg(
          mac: 'AA:BB:CC:DD:EE:FF',
          ip: '192.168.1.255',
          pwd: '00:11:22:33:44:55',
        ),
      );
      final valid = state.validate() as SectionValid<WakeOnLanCfg?, Object?>;
      expect(valid.value?.mac, 'AA:BB:CC:DD:EE:FF');
      expect(valid.value?.ip, '192.168.1.255');
      expect(valid.value?.pwd, '00:11:22:33:44:55');

      // Invalid MAC fails validation
      state.macCtrl.text = 'not-a-mac';
      expect(state.validate(), isA<SectionInvalid<WakeOnLanCfg?, Object?>>());
    });
  });
}
