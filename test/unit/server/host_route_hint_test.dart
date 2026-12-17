import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/view/page/server/edit/host_route_hint.dart';

void main() {
  const sampleTailcat =
      'tco2FwWCDivNzXCmXJFJTNWGEyzFvTBxEhLpcNwyAppjTOLyI0S2FrWCCBYiRc1wicESP20oKnaespZ2GJ96KMYsycpXMZVEUuRGFpAQ';

  group('detectSshHostHint - Tailscale', () {
    test('detects CGNAT IPv4 boundaries 100.64.0.0/10', () {
      for (final ip in ['100.64.0.0', '100.64.1.2', '100.100.100.100', '100.127.255.255']) {
        final hint = detectSshHostHint(ip);
        expect(hint?.kind, SimpleHostHintKind.tailscale, reason: ip);
        expect(hint?.host, ip);
      }
      for (final ip in ['100.63.255.255', '100.128.0.0', '192.168.1.1', '10.0.0.1']) {
        expect(detectSshHostHint(ip), isNull, reason: ip);
      }
    });

    test('detects Tailscale IPv6 fd7a:115c:a1e0::/48 with or without brackets or zone id', () {
      for (final raw in [
        'fd7a:115c:a1e0::1',
        '[fd7a:115c:a1e0::ab12]',
        'FD7A:115C:A1E0::42',
        'fd7a:115c:a1e0::1%utun0',
      ]) {
        final hint = detectSshHostHint(raw);
        expect(hint?.kind, SimpleHostHintKind.tailscale, reason: raw);
      }
      expect(detectSshHostHint('fd7a:115c:a1e1::1'), isNull);
    });

    test('detects *.ts.net MagicDNS hostnames and rejects malformed or bare ts.net', () {
      final hint = detectSshHostHint('PVE.tail8a2c.ts.net.');
      expect(hint?.kind, SimpleHostHintKind.tailscale);
      expect(hint?.host, 'pve.tail8a2c.ts.net');

      for (final bad in ['ts.net', '.ts.net', '..ts.net', '*.ts.net', 'not-ts.net', 'bad host.ts.net']) {
        expect(detectSshHostHint(bad), isNull, reason: bad);
      }
    });
  });

  group('detectSshHostHint - Cloudflare', () {
    test('detects Cloudflare tunnel syntax domains', () {
      for (final raw in [
        'abc-123.trycloudflare.com',
        'tunnel.cfargotunnel.com',
        'team.cloudflareaccess.com',
        'https://SSH.TRYCLOUDFLARE.COM/',
      ]) {
        final hint = detectSshHostHint(raw);
        expect(hint?.kind, SimpleHostHintKind.cloudflare, reason: raw);
        expect(hint?.isSyntax, isTrue);
        expect(hint?.isCommand, isFalse);
        expect(hint?.probeHost, isNotNull);
      }
      for (final bad in [
        'trycloudflare.com',
        'cfargotunnel.com',
        '.trycloudflare.com',
        '..trycloudflare.com',
        '*.trycloudflare.com',
        'foo.trycloudflare.com:garbage',
        'foo.trycloudflare.com:2222',
        'https://foo.trycloudflare.com:8443',
        'https://foo.trycloudflare.com/path',
        'https://foo.trycloudflare.com?q=1',
        'https://foo.trycloudflare.com#frag',
      ]) {
        expect(detectSshHostHint(bad), isNull, reason: bad);
      }
    });

    test('detects pasted cloudflared commands and extracts concrete hostname', () {
      final cases = <(String, String?)>[
        ('cloudflared access ssh --hostname ssh.example.com', 'ssh.example.com'),
        (
          '/usr/local/bin/cloudflared access ssh --hostname=SSH.Example.COM.',
          'ssh.example.com',
        ),
        (
          r'C:\Program Files\cloudflared\cloudflared.exe access ssh --hostname bastion.corp.io',
          'bastion.corp.io',
        ),
        (
          'ProxyCommand cloudflared access tcp --url https://db.example.com/ws',
          null,
        ),
        (
          'ProxyCommand="cloudflared access ssh --hostname quoted.example.com"',
          'quoted.example.com',
        ),
        (
          'ssh -o ProxyCommand="cloudflared access ssh --hostname jump.example.com" root@jump',
          'jump.example.com',
        ),
        (
          'ssh -o ProxyCommand="cloudflared access ssh --hostname %h" admin@ssh.example.com',
          'ssh.example.com',
        ),
        (
          'ssh -p 2222 -o ProxyCommand="cloudflared access ssh --hostname %h" ssh://admin@bastion.example.com:22',
          'bastion.example.com',
        ),
        (
          'ssh -o ProxyCommand="cloudflared access ssh --hostname %h" root@jump',
          null,
        ),
        (
          'cloudflared access tcp --url 127.0.0.1:9210 --hostname tcp.example.com',
          'tcp.example.com',
        ),
        (
          'cloudflared access tcp --url https://local.example.com --hostname remote.example.com',
          'remote.example.com',
        ),
        ('cloudflared access tcp --url 127.0.0.1:9210', null),
        ('cloudflared access ssh --hostname %h', null),
        ('ProxyCommand cloudflared access ssh --hostname %n', null),
        ('cloudflared access ssh --hostname <your-host.example.com>', null),
      ];

      for (final (cmd, expectedHost) in cases) {
        final hint = detectSshHostHint(cmd);
        expect(hint?.kind, SimpleHostHintKind.cloudflare, reason: cmd);
        expect(hint?.isCommand, isTrue, reason: cmd);
        expect(hint?.extractedHost, expectedHost, reason: cmd);
        expect(hint?.probeHost, expectedHost, reason: cmd);
      }
    });

    test('does not misclassify non-tunnel commands or bare cloudflared hostname', () {
      for (final nonCmd in [
        'cloudflared',
        'ssh cloudflared',
        'brew install cloudflared',
        'sudo cloudflared',
        'cloudflared tunnel --url https://origin.example.com:8443',
      ]) {
        expect(parseCloudflaredCommand(nonCmd), isNull, reason: nonCmd);
        expect(detectSshHostHint(nonCmd), isNull, reason: nonCmd);
      }
    });

    test('matches verified Cloudflare Access probe result case-insensitively', () {
      const verified = (
        host: 'ssh.example.com',
        authDomain: 'corp.cloudflareaccess.com',
      );
      final hint = detectSshHostHint(
        'https://SSH.Example.COM.',
        verifiedCloudflare: verified,
      );
      expect(hint?.kind, SimpleHostHintKind.cloudflare);
      expect(hint?.host, 'ssh.example.com');
      expect(hint?.authDomain, 'corp.cloudflareaccess.com');
      expect(hint?.probeHost, isNull);

      expect(
        detectSshHostHint('other.example.com', verifiedCloudflare: verified),
        isNull,
      );
    });
  });

  group('detectSshHostHint - Tailcat', () {
    test('detects bare tc... and tailcat:// URI when available without leaking token in key/host', () {
      for (final raw in [sampleTailcat, 'tailcat://$sampleTailcat', 'TAILCAT://$sampleTailcat/']) {
        final hint = detectSshHostHint(raw, tailcatAvailable: true);
        expect(hint?.kind, SimpleHostHintKind.tailcat, reason: raw);
        expect(hint?.host, TailcatNode.displayHost);
        expect(hint?.tailcatAddress, sampleTailcat);
        expect(hint?.key, isNot(contains(sampleTailcat)));
        expect(hint?.key, startsWith('tailcat:'));
      }
    });

    test('respects tailcatAvailable and verifyTailcatAddress', () {
      expect(detectSshHostHint(sampleTailcat, tailcatAvailable: false), isNull);
      expect(
        detectSshHostHint(
          sampleTailcat,
          tailcatAvailable: true,
          verifyTailcatAddress: (_) => false,
        ),
        isNull,
      );
    });
  });

  group('detectMonitorUrlHint', () {
    test('detects Tailnet Monitor URLs with or without scheme', () {
      for (final (raw, expected) in [
        ('https://100.64.1.2:3770', '100.64.1.2'),
        ('http://pve.tail8a2c.ts.net:3770', 'pve.tail8a2c.ts.net'),
        ('100.100.2.3:3770', '100.100.2.3'),
        ('pve.tail8a2c.ts.net:3770', 'pve.tail8a2c.ts.net'),
        ('fd7a:115c:a1e0::1', 'fd7a:115c:a1e0::1'),
        ('[fd7a:115c:a1e0::1]:3770', 'fd7a:115c:a1e0::1'),
      ]) {
        final hint = detectMonitorUrlHint(raw);
        expect(hint?.kind, SimpleHostHintKind.tailscale, reason: raw);
        expect(hint?.host, expected, reason: raw);
      }
    });

    test('ignores non-Tailnet or non-HTTP(S) Monitor URLs', () {
      for (final raw in [
        '',
        'https://192.168.1.10:3770',
        'https://monitor.example.com:3770',
        'https://demo.trycloudflare.com',
        'ssh://100.64.1.2:22',
        'https://ts.net:3770',
        'https://.ts.net:3770',
      ]) {
        expect(detectMonitorUrlHint(raw), isNull, reason: raw);
      }
    });
  });

  group('isCloudflareProbeCandidate', () {
    test('returns true for public multi-label domains', () {
      for (final raw in [
        'ssh.example.com',
        'BASTION.CORP.IO.',
        'https://ssh.example.com',
        'node-1.xn--bcher-kva.example',
      ]) {
        expect(isCloudflareProbeCandidate(raw), isTrue, reason: raw);
      }
    });

    test('returns false for IPs, local domains, proxy URIs, and already-hinted hosts', () {
      for (final raw in [
        '',
        '192.168.1.1',
        '2001:db8::1',
        'localhost',
        'nas.local',
        'router.lan',
        'server.internal',
        'singlelabel',
        '100.64.1.2',
        'pve.tail8a2c.ts.net',
        'demo.trycloudflare.com',
        'cloudflared access ssh --hostname ssh.example.com',
        sampleTailcat,
        'http://ssh.example.com',
        'https://ssh.example.com:notaport',
        'https://ssh.example.com:8443',
        'https://ssh.example.com/path',
        'https://ssh.example.com?q=1',
        'https://ssh.example.com#frag',
        'ssh.example.com:notaport',
        'ssh.example.com:2222',
        'ssh.example.com/path',
        'socks5://proxy.example.com:1080',
        'ssh://ssh.example.com',
      ]) {
        expect(isCloudflareProbeCandidate(raw), isFalse, reason: raw);
      }
    });
  });
}
