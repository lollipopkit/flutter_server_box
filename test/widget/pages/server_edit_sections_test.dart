import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/bmc/bmc_cfg.dart';
import 'package:server_box/data/model/bmc/bmc_target.dart';
import 'package:server_box/data/model/server/monitor/monitor_http_credential.dart';
import 'package:server_box/data/model/server/pve_config.dart';
import 'package:server_box/data/model/server/wol_cfg.dart';
import 'package:server_box/view/page/server/edit/sections.dart';

import '../../helpers/spi_fixture.dart';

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
      final oldSpi = spiFixture(id: '1', name: 'A', ip: '10.0.0.1', port: 22);
      final sameEnd = spiFixture(id: '1', name: 'Renamed', ip: '10.0.0.1', port: 22);
      final diffIp = spiFixture(id: '1', name: 'A', ip: '10.0.0.2', port: 22);

      expect(PveSectionState.keepPinFor(null, oldSpi: oldSpi, nextSpi: sameEnd), isNull);
      expect(
        PveSectionState.keepPinFor(cfg, oldSpi: oldSpi, nextSpi: sameEnd)?.certSha256,
        'pin123',
      );
      expect(
        PveSectionState.keepPinFor(cfg, oldSpi: oldSpi, nextSpi: diffIp)?.certSha256,
        isNull,
      );
      expect(
        PveSectionState.keepPinFor(cfg, oldSpi: null, nextSpi: sameEnd)?.certSha256,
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
    test('init, tlsAddr, cert pinning, and validate', () {
      final state = MonitorSectionState();
      addTearDown(state.dispose);

      expect(state.secretControllers, [state.pwdCtrl]);

      // Enabled with empty addr -> missingAddr
      expect(
        (state.validate(enabled: true, previous: null) as SectionInvalid).error,
        MonitorValidationError.missingAddr,
      );
      // Disabled with empty addr -> valid null
      expect(
        (state.validate(enabled: false, previous: null) as SectionValid).value,
        isNull,
      );

      const prev = MonitorHttpCredential(
        addr: 'http://10.0.0.1:3770',
        fallbackAddr: 'https://agent.example.com:3770',
        pwd: 'pw',
        legacyUser: 'admin',
        certSha256: 'abc123',
        allowInsecure: true,
      );
      state.init(prev);
      expect(state.tlsAddr, 'https://agent.example.com:3770');
      expect(state.pinnedCertForCurrentAddr, 'abc123');
      expect(state.allowInsecure.value, isTrue);

      final res =
          state.validate(enabled: true, previous: prev)
              as SectionValid<MonitorHttpCredential?, MonitorValidationError>;
      expect(res.value?.legacyUser, 'admin');
      expect(res.value?.certSha256, 'abc123');
      expect(res.value?.allowInsecure, isTrue);

      // clearCert clears certSha256
      state.clearCert();
      expect(state.pinnedCertForCurrentAddr, isNull);

      // setPinnedCert binds to addr; changing addr drops legacyUser
      state.setPinnedCert(addr: 'https://agent.example.com:3770', pin: 'newpin');
      state.addrCtrl.text = 'http://10.0.0.2:3770';
      final changed =
          state.validate(enabled: true, previous: prev)
              as SectionValid<MonitorHttpCredential?, MonitorValidationError>;
      expect(changed.value?.legacyUser, isNull);
      expect(changed.value?.certSha256, 'newpin');

      // Pin is bound to the selected Tailscale account as well as the address.
      state.setPinnedCert(
        addr: 'https://agent.example.com:3770',
        pin: 'pin-a',
        tailscaleAccountId: 'ts-a',
      );
      expect(state.pinnedCertFor(tailscaleAccountId: 'ts-a'), 'pin-a');
      expect(state.pinnedCertFor(tailscaleAccountId: 'ts-b'), isNull);
      expect(state.pinnedCertFor(), isNull);

      final sameRoute =
          state.validate(
                enabled: true,
                previous: prev,
                tailscaleAccountId: 'ts-a',
              )
              as SectionValid<MonitorHttpCredential?, MonitorValidationError>;
      expect(sameRoute.value?.certSha256, 'pin-a');

      final switchedRoute =
          state.validate(
                enabled: true,
                previous: prev,
                tailscaleAccountId: 'ts-b',
              )
              as SectionValid<MonitorHttpCredential?, MonitorValidationError>;
      expect(switchedRoute.value?.certSha256, isNull);
      expect(switchedRoute.value?.tailscaleAccountId, 'ts-b');

      // Re-approving the same fingerprint for a different Tailscale account
      // still notifies certListenable even though `cert.value` is unchanged.
      var notifications = 0;
      state.certListenable.addListener(() => notifications++);
      state.setPinnedCert(
        addr: 'https://agent.example.com:3770',
        pin: 'pin-a',
        tailscaleAccountId: 'ts-b',
      );
      expect(notifications, 1);
      expect(state.pinnedCertFor(tailscaleAccountId: 'ts-b'), 'pin-a');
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
