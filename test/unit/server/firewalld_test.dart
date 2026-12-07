import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/server/firewall/firewalld.dart';

import '../../helpers/rust_lib_helper.dart';

FirewalldZone _zone({
  String name = 'public',
  FirewalldTarget target = FirewalldTarget.defaultTarget,
  bool active = true,
  List<String> interfaces = const [],
  List<String> sources = const [],
  List<String> services = const [],
  List<FirewalldPort> ports = const [],
  List<String> protocols = const [],
  List<FirewalldPort> sourcePorts = const [],
  List<String> forwardPorts = const [],
  List<FirewalldRichRule> richRules = const [],
  bool masquerade = false,
}) => FirewalldZone(
  name: name,
  target: target,
  active: active,
  interfaces: interfaces,
  sources: sources,
  services: services,
  ports: ports,
  protocols: protocols,
  sourcePorts: sourcePorts,
  forwardPorts: forwardPorts,
  richRules: richRules,
  masquerade: masquerade,
);

FirewalldSnapshot _snapshot({
  bool running = true,
  String? defaultZone = 'public',
  List<FirewalldZone>? runtime,
  required List<FirewalldZone> permanent,
  Map<String, List<FirewalldPort>> services = const {
    'ssh': [FirewalldPort(port: '22', protocol: 'tcp')],
  },
}) => FirewalldSnapshot(
  running: running,
  version: '2.1.0',
  defaultZone: defaultZone,
  panic: false,
  runtime: runtime,
  permanent: permanent,
  services: services,
  serviceNames: services.keys.toList(),
  policies: const [],
);

void main() {
  setUpAll(initRustLibForTest);

  group('FirewalldTargetX', () {
    test('returns expected tokens and human-readable labels', () {
      expect(FirewalldTarget.defaultTarget.token, 'default');
      expect(FirewalldTarget.defaultTarget.label, 'default');

      expect(FirewalldTarget.accept.token, 'ACCEPT');
      expect(FirewalldTarget.accept.label, 'ACCEPT');

      expect(FirewalldTarget.drop.token, 'DROP');
      expect(FirewalldTarget.drop.label, 'DROP');

      expect(FirewalldTarget.reject.token, '%%REJECT%%');
      expect(FirewalldTarget.reject.label, 'REJECT');
    });
  });

  group('FirewalldPortX', () {
    test('formats port/protocol spec', () {
      expect(
        const FirewalldPort(port: '8080', protocol: 'tcp').spec,
        '8080/tcp',
      );
      expect(
        const FirewalldPort(port: '53', protocol: 'udp').spec,
        '53/udp',
      );
      expect(
        const FirewalldPort(port: '6000-6010', protocol: 'tcp').spec,
        '6000-6010/tcp',
      );
    });
  });

  group('FirewalldZoneX.copyWith', () {
    test('preserves all fields when no arguments are passed', () {
      final original = _zone(
        name: 'dmz',
        target: FirewalldTarget.drop,
        active: false,
        interfaces: ['eth0'],
        sources: ['10.0.0.0/8'],
        services: ['ssh'],
        ports: const [FirewalldPort(port: '443', protocol: 'tcp')],
        protocols: ['icmp'],
        sourcePorts: const [FirewalldPort(port: '1234', protocol: 'udp')],
        forwardPorts: ['port=80:proto=tcp:toport=8080'],
        masquerade: true,
      );

      final copy = original.copyWith();
      expect(copy, original);
    });

    test('replaces only specified fields and keeps immutable fields intact', () {
      final original = _zone(
        name: 'public',
        target: FirewalldTarget.defaultTarget,
        active: true,
        interfaces: ['eth0'],
        services: ['ssh'],
        masquerade: true,
      );

      final updated = original.copyWith(
        target: FirewalldTarget.accept,
        interfaces: ['eth1'],
        sources: ['192.168.1.0/24'],
        services: ['ssh', 'http'],
        ports: const [FirewalldPort(port: '8080', protocol: 'tcp')],
        protocols: ['gre'],
        forwardPorts: ['port=80:proto=tcp:toport=8080'],
        richRules: const [],
      );

      expect(updated.name, 'public');
      expect(updated.active, isTrue);
      expect(updated.masquerade, isTrue);
      expect(updated.target, FirewalldTarget.accept);
      expect(updated.interfaces, ['eth1']);
      expect(updated.sources, ['192.168.1.0/24']);
      expect(updated.services, ['ssh', 'http']);
      expect(updated.ports, const [FirewalldPort(port: '8080', protocol: 'tcp')]);
      expect(updated.protocols, ['gre']);
      expect(updated.forwardPorts, ['port=80:proto=tcp:toport=8080']);
    });
  });

  group('FirewalldSnapshotX', () {
    test('zones prefers runtime when present and falls back to permanent', () {
      final rtZone = _zone(name: 'public', services: ['ssh', 'http']);
      final permZone = _zone(name: 'public', services: ['ssh']);

      final withRuntime = _snapshot(runtime: [rtZone], permanent: [permZone]);
      expect(withRuntime.zones, [rtZone]);

      final withoutRuntime = _snapshot(
        running: false,
        runtime: null,
        permanent: [permZone],
      );
      expect(withoutRuntime.zones, [permZone]);
    });

    test('zone looks up by name in runtime or permanent', () {
      final rtPublic = _zone(name: 'public', services: ['ssh', 'https']);
      final permPublic = _zone(name: 'public', services: ['ssh']);
      final permWork = _zone(name: 'work', services: ['ssh']);

      final snap = _snapshot(
        runtime: [rtPublic],
        permanent: [permPublic, permWork],
      );

      expect(snap.zone('public'), rtPublic);
      expect(snap.zone('public', permanent: true), permPublic);
      expect(snap.zone('work'), isNull);
      expect(snap.zone('work', permanent: true), permWork);
      expect(snap.zone('nonexistent'), isNull);
    });

    test('drifted detects divergence between runtime and permanent', () {
      final same = _zone(name: 'public', services: ['ssh']);
      final clean = _snapshot(runtime: [same], permanent: [same]);
      expect(clean.drifted, isFalse);

      final changed = _snapshot(
        runtime: [_zone(name: 'public', services: ['ssh', 'http'])],
        permanent: [_zone(name: 'public', services: ['ssh'])],
      );
      expect(changed.drifted, isTrue);
    });

    test('zonesFor resolves matching zones and respects overrides', () {
      final publicZone = _zone(
        name: 'public',
        interfaces: ['eth0'],
        services: ['ssh'],
      );
      final trustedZone = _zone(
        name: 'trusted',
        target: FirewalldTarget.accept,
        interfaces: ['eth1'],
      );
      final snap = _snapshot(
        runtime: [publicZone, trustedZone],
        permanent: [publicZone, trustedZone],
      );

      const access = FirewallAccess(
        via: FirewallAccessVia.ssh,
        port: 22,
        iface: 'eth1',
      );
      expect(snap.zonesFor(access).map((z) => z.name), ['trusted']);

      const noIfaceAccess = FirewallAccess(
        via: FirewallAccessVia.ssh,
        port: 22,
      );
      expect(
        snap.zonesFor(noIfaceAccess, defaultZone: 'trusted').map((z) => z.name),
        contains('trusted'),
      );
    });

    test('shutByReload detects when reload would block current access', () {
      const sshAccess = FirewallAccess(
        via: FirewallAccessVia.ssh,
        port: 22,
        iface: 'eth0',
      );

      final safe = _snapshot(
        runtime: [_zone(name: 'public', interfaces: ['eth0'], services: ['ssh'])],
        permanent: [_zone(name: 'public', interfaces: ['eth0'], services: ['ssh'])],
      );
      expect(safe.shutByReload(sshAccess), isFalse);

      final dangerous = _snapshot(
        runtime: [_zone(name: 'public', interfaces: ['eth0'], services: ['ssh'])],
        permanent: [_zone(name: 'public', interfaces: ['eth0'], services: const [])],
      );
      expect(dangerous.shutByReload(sshAccess), isTrue);
    });
  });
}
