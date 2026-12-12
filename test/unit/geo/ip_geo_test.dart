import 'dart:convert';
import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/service/geo_data.dart';
import 'package:server_box/core/service/ip_geo.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/custom.dart';
import 'package:server_box/data/model/server/geo.dart';
import 'package:server_box/data/model/server/geo_source.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/store/stores.dart';

import '../../helpers/geo_fixture.dart';
import '../../helpers/route_fixture.dart';
import '../../helpers/test_db.dart';

/// The chain, and the two things it must never do: look anything up for a
/// private address, or do anything at all with the globe switched off.
///
/// Every host here is an IP literal. A name would send the test suite to a
/// resolver, and what would be under test then is the network.
void main() {
  late GeoData data;
  late IpGeo geo;
  Future<List<InternetAddress>> Function(String) lookup =
      InternetAddress.lookup;
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tmp;

  // `Paths.doc` is `late final`, so it is set once for the file and the geo
  // directory under it is what each test starts fresh.
  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('ip-geo-');
    Paths.doc = tmp.path;
  });

  tearDownAll(() => tmp.delete(recursive: true));

  setUp(() async {
    await openTestDb();
    data = GeoData();
    lookup = InternetAddress.lookup;
    geo = IpGeo(data, (host) => lookup(host));
    await installGeoVectors(data: data);
  });

  tearDown(() async {
    await removeGeoVectors(data: data);
    lookup = InternetAddress.lookup;
    await getIt.reset();
    await closeTestDb();
  });

  Spi sshServer(String ip, {ServerCustom? custom}) => seedSshServer(
    name: 'srv',
    id: 'srv-1',
    host: ip,
    custom: custom,
  );

  group('the switch', () {
    test('off means nothing is answered, data installed or not', () async {
      // The vectors are installed by `setUp`, so this is the case that matters:
      // off has to mean the feature is not there, not that it stopped
      // refreshing while still answering from what it has.
      Stores.setting.globeEnabled.put(false);
      expect((await geo.locateHost('8.8.8.8')).geo, isNull);
    });

    test('off still does not hide a coordinate the user typed', () async {
      // It is on the record, showing it involves nothing outside the device,
      // and it is what the editor just saved. Blanking it would read as the
      // field having been lost.
      Stores.setting.globeEnabled.put(false);
      final coord = GeoCoord.tryNew(51.5072, -0.1276)!;
      final resolved = (await geo.locate(
        sshServer('8.8.8.8', custom: ServerCustom(geo: coord)),
      )).geo;
      expect(resolved?.coord, coord);
      expect(resolved?.source, GeoSource.manual);
    });

    test('on is the default', () {
      expect(Stores.setting.globeEnabled.fetch(), isTrue);
    });


  });

  group('the chain', () {
    test('a manual coordinate wins over the database', () async {
      final coord = GeoCoord.tryNew(51.5072, -0.1276)!;
      final resolved = (await geo.locate(
        sshServer('8.8.8.8', custom: ServerCustom(geo: coord)),
      )).geo;
      expect(resolved?.coord, coord, reason: 'not the US capital');
      expect(resolved?.source, GeoSource.manual);
    });

    test('the bundled database answers when nothing else does', () async {
      final resolved = (await geo.locateHost('8.8.8.8')).geo;
      expect(resolved?.source, GeoSource.city);
      expect(resolved?.coord.lon, closeTo(-122.0838, 0.01));
    });

    test(
      'an IPv4 address carried inside a v6 one reaches the v4 data',
      () async {
        // `::ffff:8.8.8.8` has `type` IPv6, so choosing the family from that
        // asked the v6 file for a key whose leading 48 bits are zero — bucket 0,
        // no record, and a placeable server reported as having no data.
        // `isPrivateAddress` has always unwrapped, so the chain got this far.
        final found = await geo.locateHost('::ffff:8.8.8.8');

        expect(found.miss, isNull);
        expect(found.geo?.source, GeoSource.city);
        expect(found.geo?.coord.lon, closeTo(-122.0838, 0.01));
      },
    );

    test(
      'and one wins a dual-stack answer, as a bare v4 address would',
      () async {
        // The tie-break reads `type` too. Without the unwrap the mapped address
        // looked like v6, so the server was placed by whichever the resolver
        // happened to list first.
        lookup = (_) async => [
          InternetAddress('2400:cb00::1'),
          InternetAddress('::ffff:8.8.8.8'),
        ];

        final found = (await geo.locateHost('example.com')).geo;

        expect(found?.coord.lon, closeTo(-122.0838, 0.01));
      },
    );

    test('an address the database has never heard of is nowhere', () async {
      // 8/8 is the only bucket the vector fills; everything else is empty.
      expect((await geo.locateHost('8.8.8.8')).geo, isNotNull);
      expect((await geo.locateHost('200.1.2.3')).geo, isNull);
    });

    test('no database at all is not an error', () async {
      // The ordinary state until someone accepts the download: there is no
      // bundled fallback underneath it any more, so the globe places only
      // what was typed by hand and says so for everything else.
      await removeGeoVectors(data: data);
      expect((await geo.locateHost('8.8.8.8')).geo, isNull);
    });

    test('a bundle from a different month is refused', () async {
      final manifestFile = File(data.dir.joinPath('installed.json'));
      final manifest =
          jsonDecode(await manifestFile.readAsString()) as Map<String, dynamic>;
      manifest['generated'] = '2026-08';
      await manifestFile.writeAsString(jsonEncode(manifest));
      data = GeoData();
      geo = IpGeo(data, (host) => lookup(host));

      expect((await geo.locateHost('8.8.8.8')).geo, isNull);
    });
  });

  /// Why there is no coordinate, which is the whole of what the strip along
  /// the bottom of the globe has to say. "Unknown" over a tab of LAN servers
  /// is true and useless: it is the ordinary state of an install with nothing
  /// on the public internet, and nothing on screen said so.
  group('the reason there is no answer', () {
    test('a private address says so, and says it before any lookup', () async {
      lookup = (_) async => throw StateError('must not be reached');
      final found = await geo.locateHost('192.168.1.10');
      expect(found.geo, isNull);
      expect(found.miss, GeoMiss.private);
    });

    test('so does a name that only resolves on this network', () async {
      lookup = (_) async => throw StateError('must not be reached');
      expect((await geo.locateHost('nas.local')).miss, GeoMiss.private);
      expect((await geo.locateHost('printer')).miss, GeoMiss.private);
    });

    test('a public name resolving to a LAN address says so too', () async {
      // Split-horizon DNS, which the name alone cannot be read for.
      lookup = (_) async => [InternetAddress('10.0.0.4')];
      final found = await geo.locateHost('nas.example.com');
      expect(found.geo, isNull);
      expect(found.miss, GeoMiss.private);
    });

    test('an address no database covers is a different reason', () async {
      // Public, and in a bucket the vector leaves empty — so it reaches the
      // end of the chain rather than being turned back at the top of it.
      // Not `2001:db8::`, which is the documentation range and so private.
      final found = await geo.locateHost('2400:cb00::1');
      expect(found.geo, isNull);
      expect(found.miss, GeoMiss.noData);
    });

    test('a name that will not resolve is the same one', () async {
      lookup = (_) async => throw const SocketException('nope');
      expect(
        (await geo.locateHost('nowhere.example.com')).miss,
        GeoMiss.noData,
      );
    });

    test('a server with no host to take an address from, as well', () async {
      final spi = seedMonitorServer(
        name: 'srv',
        id: 'srv-1',
        url: 'not a url',
      );
      expect(geo.geoHostOf(spi), isNull);
      expect((await geo.locate(spi)).miss, GeoMiss.noData);
    });

    test('an answer carries no reason at all', () async {
      final found = await geo.locateHost('8.8.8.8');
      expect(found.geo?.source, GeoSource.city);
      expect(found.miss, isNull);
    });

    test('a machine that reported a public address is placed by it', () async {
      // The hole the private gate leaves: the app connects at 192.168.x, but
      // the machine's own interfaces carry an address that is placeable.
      final spi = sshServer('192.168.1.10');
      expect((await geo.locate(spi)).miss, GeoMiss.private);

      Stores.selfAddr.put(spi.id, InternetAddress('8.8.8.8'));
      final found = await geo.locate(spi);
      expect(found.geo?.coord.lon, closeTo(-122.0838, 0.01));
      expect(
        found.geo?.source,
        GeoSource.selfReported,
        reason:
            'the source names how the address was found, not which table '
            'answered it',
      );
      expect(found.miss, isNull);
    });

    test('a machine that reported nothing stays private', () async {
      // What a box behind NAT answers, recorded so it is not asked again.
      final spi = sshServer('192.168.1.10');
      Stores.selfAddr.put(spi.id, null);
      final found = await geo.locate(spi);
      expect(found.geo, isNull);
      expect(found.miss, GeoMiss.private);
    });

    test('a reported address no database covers is still private', () async {
      // Not `noData`: the server *is* on a LAN as far as this app can reach
      // it, and the strip's advice — set a coordinate by hand — is the same.
      final spi = sshServer('192.168.1.10');
      Stores.selfAddr.put(spi.id, InternetAddress('2001:db8::1'));
      expect((await geo.locate(spi)).miss, GeoMiss.private);
    });

    test('a public host is never overruled by what a machine says', () async {
      // The app already connects at the address the world sees, so there is
      // nothing for a self-report to improve on — and asking would be a
      // command run on every server rather than only the ones it could help.
      final spi = sshServer('8.8.8.8');
      Stores.selfAddr.put(spi.id, InternetAddress('10.0.0.1'));
      final found = await geo.locate(spi);
      expect(found.geo?.source, GeoSource.city);
      expect(found.geo?.coord.lon, closeTo(-122.0838, 0.01));
    });

    test('the address is what is kept, never the coordinate', () async {
      // The store holds server → address, and the lookup is redone from it
      // every time. Keeping the coordinate instead would have to key it
      // somewhere, and under the public address every other server reached at
      // 8.8.8.8 would inherit a `selfReported` claim nobody made about it.
      final spi = sshServer('192.168.1.10');
      Stores.selfAddr.put(spi.id, InternetAddress('8.8.8.8'));
      expect((await geo.locate(spi)).geo, isNotNull);

      // With the data gone the same record answers nothing, which is what
      // "the coordinate is not stored" means from the outside.
      await removeGeoVectors(data: data);
      final after = await geo.locate(spi);
      expect(after.geo, isNull);
      expect(after.miss, GeoMiss.private);
      expect(Stores.selfAddr.addrOf(spi.id)?.address, '8.8.8.8');
    });

    test('the globe being off is neither an answer nor a reason', () async {
      // Nothing was asked, so there is nothing to explain — and a caption on a
      // strip that is not on screen would be the only thing this produced.
      Stores.setting.globeEnabled.put(false);
      final found = await geo.locateHost('192.168.1.10');
      expect(found.geo, isNull);
      expect(found.miss, isNull);
    });
  });

  group('a name rather than a literal', () {
    // Through the seam, so what is under test is what happens *to* a
    // resolver's answer rather than whether this machine has one.
    test('is resolved, and the address is what gets looked up', () async {
      final asked = <String>[];
      lookup = (host) async {
        asked.add(host);
        return [InternetAddress('8.8.8.8')];
      };
      final resolved = (await geo.locateHost('example.com')).geo;
      expect(asked, ['example.com']);
      expect(resolved?.coord.lon, closeTo(-122.0838, 0.01));
    });

    test('IPv4 wins on a dual-stack host', () async {
      // A tie-break, so that a resolver listing the two in either order does
      // not move the server between runs. The v6 address here is deliberately
      // one the fixture knows nothing about, which is what makes the
      // preference visible at all.
      lookup = (_) async => [
        InternetAddress('2606:4700::1111'),
        InternetAddress('8.8.8.8'),
      ];
      final resolved = (await geo.locateHost('example.com')).geo;
      expect(resolved?.coord.lon, closeTo(-122.0838, 0.01));
    });

    test('v6 is used when it is all there is', () async {
      // And it is answered by the v6 bundle, which the sharded build had no
      // equivalent of — IPv6 was country level then and is city level now.
      lookup = (_) async => [InternetAddress('2620:fe::fe')];
      final found = (await geo.locateHost('example.com')).geo;
      expect(found?.coord.lat, closeTo(37.8793, 0.01));
    });

    test('a name that resolves to a private address is dropped', () async {
      // Split-horizon DNS: a public name pointing at a machine on this LAN.
      // The name passed the gate; the address it points at must not.
      lookup = (_) async => [InternetAddress('192.168.1.10')];
      expect((await geo.locateHost('nas.example.com')).geo, isNull);
    });

    test('a name that will not resolve is not an error', () async {
      lookup = (_) async => throw const SocketException('no such host');
      expect((await geo.locateHost('nope.example.com')).geo, isNull);
    });

    test('a resolver answering nothing is not an error either', () async {
      lookup = (_) async => [];
      expect((await geo.locateHost('empty.example.com')).geo, isNull);
    });

    test('a literal never reaches the resolver', () async {
      var asked = false;
      lookup = (_) async {
        asked = true;
        return const [];
      };
      (await geo.locateHost('8.8.8.8')).geo;
      expect(asked, isFalse);
    });
  });

  group('private addresses', () {
    test('are not looked up', () async {
      for (final host in const ['192.168.1.10', '10.0.0.1', 'nas.local']) {
        final found = await geo.locateHost(host);
        expect(found.geo, isNull, reason: host);
        expect(found.miss, GeoMiss.private, reason: host);
      }
    });

    test('are refused before the resolver is reached', () async {
      var asked = false;
      lookup = (_) async {
        asked = true;
        return const [];
      };
      expect((await geo.locateHost('nas.local')).geo, isNull);
      expect(asked, isFalse);
    });
  });

  /// Nothing is remembered between lookups, and that is the behaviour rather
  /// than an omission.
  ///
  /// There was a store here keyed by host. It dated from when a lookup meant
  /// fetching a shard over the network, and it outlived that: it answered from
  /// itself instead of from the installed month, so a coordinate never changed
  /// after a data update, and it could not notice a name resolving somewhere
  /// new. These pin what replaced it — an answer that always comes from the
  /// data currently on disk.
  group('nothing is cached', () {
    test('an answer does not survive the data it came from', () async {
      expect((await geo.locateHost('8.8.8.8')).geo, isNotNull);

      await removeGeoVectors(data: data);

      // The whole point. With a cache this still answered, from a database the
      // user had since deleted.
      final again = await geo.locateHost('8.8.8.8');
      expect(again.geo, isNull);
      expect(again.miss, GeoMiss.noData);
    });

    test('and comes back when the data does', () async {
      // The other half: an answer withheld while the data was gone is not a
      // remembered miss either. Both directions are the same property — every
      // answer comes from what is on disk at the moment it is asked for.
      await removeGeoVectors(data: data);
      expect((await geo.locateHost('8.8.8.8')).geo, isNull);

      data = GeoData();
      lookup = InternetAddress.lookup;
      geo = IpGeo(data, (host) => lookup(host));
      await installGeoVectors(data: data);

      expect(
        (await geo.locateHost('8.8.8.8')).geo?.coord.lon,
        closeTo(-122.0838, 0.01),
      );
    });

    test('a repeated lookup is repeated, not remembered', () async {
      var lookups = 0;
      lookup = (host) async {
        lookups++;
        return [InternetAddress('8.8.8.8')];
      };
      (await geo.locateHost('example.com')).geo;
      (await geo.locateHost('example.com')).geo;
      expect(lookups, 2);
    });

    test('and a lookup writes nothing anywhere', () async {
      expect((await geo.locateHost('8.8.8.8')).geo, isNotNull);
      // `self_addr` is the only store the globe still writes, and only the
      // globe widget writes it — from what a server reported, never from a
      // lookup this made.
      expect(Stores.selfAddr.count, 0);
    });
  });

  group('which address a server is placed by', () {
    test('SSH leads when it is the leading transport', () {
      final spi = seedDualServer(
        name: 'both',
        id: 'b',
        host: '1.2.3.4',
        monitorUrl: 'https://5.6.7.8:3770',
      );
      expect(geo.geoHostOf(spi), '1.2.3.4');
    });

    test('the agent leads when it is preferred', () {
      final spi = seedDualServer(
        name: 'both',
        id: 'b',
        host: '1.2.3.4',
        monitorUrl: 'https://5.6.7.8:3770',
        monitorFirst: true,
      );
      expect(geo.geoHostOf(spi), '5.6.7.8');
    });

    test('a monitor-only server is placed by its agent', () {
      final spi = seedMonitorServer(
        name: 'agent',
        id: 'a',
        url: 'https://5.6.7.8:3770',
      );
      expect(geo.geoHostOf(spi), '5.6.7.8');
    });

    test('a monitor address that is not a URL places nothing', () {
      final spi = seedMonitorServer(
        name: 'agent',
        id: 'a',
        url: 'not a url',
      );
      expect(geo.geoHostOf(spi), isNull);
    });

    test('a v6 agent address comes out as a parseable literal', () {
      // `Uri.host` drops the brackets a v6 authority is written with, so what
      // reaches `InternetAddress.tryParse` is already the bare address.
      // `isPrivateHost` unwraps them anyway, for a value that arrives some
      // other way — see `private_address_test.dart`.
      final spi = seedMonitorServer(
        name: 'agent',
        id: 'a',
        url: 'https://[2606:4700::1]:3770',
      );
      expect(geo.geoHostOf(spi), '2606:4700::1');
    });

    test('falls back to the second transport host when the lead host is a private LAN IP', () async {
      final spi = seedDualServer(
        name: 'lan-plus-monitor',
        id: 'lan-mon',
        host: '192.168.1.50',
        monitorUrl: 'https://8.8.8.8:3770',
      );
      expect(geo.geoHostsOf(spi), ['192.168.1.50', '8.8.8.8']);
      final found = await geo.locate(spi);
      expect(found.miss, isNull);
      expect(found.geo?.source, GeoSource.city);
      expect(found.geo?.coord.lon, closeTo(-122.0838, 0.01));
    });

    test('ignores disabled transports when collecting candidate geo hosts', () {
      final sshDisabled = seedDualServer(
        name: 'ssh-off',
        id: 's-off',
        host: '1.2.3.4',
        sshEnabled: false,
        monitorUrl: 'https://8.8.8.8:3770',
      );
      expect(geo.geoHostsOf(sshDisabled), ['8.8.8.8']);

      final monitorDisabled = seedDualServer(
        name: 'mon-off',
        id: 'm-off',
        host: '192.168.1.50',
        monitorUrl: 'https://8.8.8.8:3770',
        monitorEnabled: false,
      );
      expect(geo.geoHostsOf(monitorDisabled), ['192.168.1.50']);
    });

    test('Tailcat servers skip SshNode.host and fall back to monitor host if present', () {
      Spi seedTailcat({
        required String id,
        required String name,
        String host = '',
        String? monitorUrl,
      }) {
        final tcNode = TailcatNode(
          id: '$id:tc',
          ownerServerId: id,
          address: 'tcAQIDBAUGBwgJCgsMDQ4PEA',
        );
        final sshCred = route.SshCredential(
          id: '$id:ssh-cred',
          ownerServerId: id,
          user: 'root',
        );
        final sshNode = SshNode(
          id: '$id:ssh',
          ownerServerId: id,
          host: host,
          credentialId: sshCred.id,
          via: tcNode.id,
        );
        final nodes = <Node>[tcNode, sshNode];
        final creds = <route.Credential>[sshCred];
        final routes = <ServerRoute>[ServerRoute(nodeId: sshNode.id)];
        if (monitorUrl != null) {
          final monCred = route.MonitorCredential(
            id: '$id:mon-cred',
            ownerServerId: id,
          );
          final monNode = MonitorNode(
            id: '$id:mon',
            ownerServerId: id,
            url: Uri.parse(monitorUrl),
            credentialId: monCred.id,
          );
          creds.add(monCred);
          nodes.add(monNode);
          routes.add(ServerRoute(nodeId: monNode.id));
        }
        final spi = Spi(id: id, name: name, routes: routes);
        Stores.server.saveWithOwned(spi, credentials: creds, nodes: nodes);
        return spi;
      }

      final tcOnly = seedTailcat(id: 'tc-1', name: 'tc-only');
      expect(geo.geoHostsOf(tcOnly), isEmpty);
      expect(geo.geoHostOf(tcOnly), isNull);

      final tcStaleIp = seedTailcat(
        id: 'tc-2',
        name: 'tc-stale',
        host: '8.8.8.8',
      );
      expect(geo.geoHostsOf(tcStaleIp), isEmpty);
      expect(geo.geoHostOf(tcStaleIp), isNull);

      final tcWithMonitor = seedTailcat(
        id: 'tc-3',
        name: 'tc-mon',
        monitorUrl: 'https://5.6.7.8:3770',
      );
      expect(geo.geoHostsOf(tcWithMonitor), ['5.6.7.8']);
      expect(geo.geoHostOf(tcWithMonitor), '5.6.7.8');
    });
  });
}
