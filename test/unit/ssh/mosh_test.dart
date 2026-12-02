import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/ssh/mosh.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/terminal/terminal_session.dart';

void main() {
  group('SshCredential Mosh fields', () {
    test('defaults and backwards-compatible JSON decoding', () {
      final cred = SshCredential.fromJson({
        'ip': '192.0.2.10',
        'port': 22,
        'user': 'root',
      });
      expect(cred.moshEnabled, isFalse);
      expect(cred.moshPort, isNull);
      expect(cred.moshServerPath, isNull);
      expect(cred.moshPrediction, MoshPrediction.adaptive);
      expect(cred.canUseMosh, isFalse);

      // Unknown enum values from newer builds fall back cleanly.
      final futureCred = SshCredential.fromJson({
        'ip': '192.0.2.10',
        'moshEnabled': true,
        'moshPrediction': 'future_mode',
      });
      expect(futureCred.moshEnabled, isTrue);
      expect(futureCred.moshPrediction, MoshPrediction.adaptive);
    });

    test('roundtrip, equality, hashCode, and isSameAs', () {
      const base = SshCredential(ip: '192.0.2.10', user: 'ops');
      final withMosh = base.copyWith(
        moshEnabled: true,
        moshPort: () => '60000:60100',
        moshServerPath: () => '/opt/homebrew/bin/mosh-server',
        moshPrediction: MoshPrediction.always,
      );

      final roundtrip = SshCredential.fromJson(withMosh.toJson());
      expect(roundtrip, equals(withMosh));
      expect(roundtrip.hashCode, equals(withMosh.hashCode));
      expect(roundtrip.canUseMosh, isTrue);

      // Mosh settings change equality, not the underlying SSH TCP identity.
      expect(withMosh == base, isFalse);
      expect(withMosh.isSameAs(base), isTrue);
    });

    test('canUseMosh is false when jump host, proxy, or ProxyCommand is set', () {
      const withJump = SshCredential(
        ip: '192.0.2.10',
        moshEnabled: true,
        jumpIds: ['bastion'],
      );
      expect(withJump.canUseMosh, isFalse);

      const withProxyId = SshCredential(
        ip: '192.0.2.10',
        moshEnabled: true,
        proxyId: 'proxy-1',
      );
      expect(withProxyId.canUseMosh, isFalse);

      const withBlankProxyId = SshCredential(
        ip: '192.0.2.10',
        moshEnabled: true,
        proxyId: '   ',
      );
      expect(withBlankProxyId.canUseMosh, isTrue);

      const withProxy = SshCredential(
        ip: '192.0.2.10',
        moshEnabled: true,
        proxyCommand: 'nc %h %p',
      );
      expect(withProxy.canUseMosh, isFalse);

      const direct = SshCredential(ip: '192.0.2.10', moshEnabled: true);
      expect(direct.canUseMosh, isTrue);
    });
  });

  group('Mosh helpers', () {
    test('parseNativeSocketHost handles DirectSshSocket, IPv4, IPv6, and unix sockets', () {
      expect(parseNativeSocketHost('DirectSshSocket(203.0.113.5:22)'), '203.0.113.5');
      expect(parseNativeSocketHost('_SSHNativeSocket(203.0.113.5:22)'), '203.0.113.5');
      expect(parseNativeSocketHost('_SSHNativeSocket([2001:db8::1]:22)'), '2001:db8::1');
      expect(parseNativeSocketHost('_SSHNativeSocket(2001:db8::1:22)'), '2001:db8::1');
      expect(parseNativeSocketHost('_SSHNativeSocket(alt.example.com:22)'), 'alt.example.com');
      expect(parseNativeSocketHost('_SSHNativeSocket(/tmp/ssh.sock)'), isNull);
      expect(parseNativeSocketHost('OwningSocket(...)'), isNull);
    });

    test('redactMoshSecrets masks keys anywhere in output', () {
      expect(
        redactMoshSecrets('warn: MOSH CONNECT 60001 4NeCCgvZFe2RnPgrcU1PQw tail'),
        'warn: MOSH CONNECT [REDACTED] tail',
      );
    });

    test('selectMoshLocaleFromEnv prefers UTF-8 locale assignments', () {
      expect(selectMoshLocaleFromEnv(null), isNull);
      expect(selectMoshLocaleFromEnv({'LANG': 'C'}), isNull);
      expect(
        selectMoshLocaleFromEnv({'LANG': 'en_US.UTF-8', 'LC_ALL': 'C.UTF-8'}),
        'LC_ALL=C.UTF-8',
      );
      expect(selectMoshLocaleFromEnv({'LANG': 'en_US.UTF-8;id'}), isNull);
    });

    test('isValidMoshPort accepts empty, single port, and valid ranges', () {
      expect(isValidMoshPort(''), isTrue);
      expect(isValidMoshPort('60001'), isTrue);
      expect(isValidMoshPort('60000:61000'), isTrue);
      expect(isValidMoshPort('60000:60000'), isTrue);
      expect(isValidMoshPort('0'), isFalse);
      expect(isValidMoshPort('65536'), isFalse);
      expect(isValidMoshPort('61000:60000'), isFalse);
      expect(isValidMoshPort('60000:61000:62000'), isFalse);
      expect(isValidMoshPort('60000;id'), isFalse);
    });

    test('isValidMoshServerPath rejects shell metacharacters and leading dash', () {
      expect(isValidMoshServerPath(''), isTrue);
      expect(isValidMoshServerPath('mosh-server'), isTrue);
      expect(isValidMoshServerPath('/opt/homebrew/bin/mosh-server'), isTrue);
      expect(isValidMoshServerPath('-p'), isFalse);
      expect(isValidMoshServerPath('mosh=server'), isFalse);
      expect(isValidMoshServerPath('mosh-server; id'), isFalse);
      expect(isValidMoshServerPath('mosh-server \$(id)'), isFalse);
    });

    test('MoshException is not blindly retried', () {
      expect(
        isRetryableTerminalConnectionError(
          const MoshException(MoshErrType.udpTimeout, 'timeout'),
        ),
        isFalse,
      );
      expect(
        isRetryableTerminalConnectionError(
          const MoshException(MoshErrType.serverNotFound, 'missing'),
        ),
        isFalse,
      );
    });

    test('MoshLinkStatus.isStale threshold allows idle heartbeat headroom', () {
      expect(const MoshLinkStatus(connected: true, lastContactMs: 3500).isStale, isFalse);
      expect(const MoshLinkStatus(connected: true, lastContactMs: 7499).isStale, isFalse);
      expect(const MoshLinkStatus(connected: true, lastContactMs: 7500).isStale, isTrue);
      expect(const MoshLinkStatus(connected: false, lastContactMs: 0).isStale, isTrue);
    });
  });
}
