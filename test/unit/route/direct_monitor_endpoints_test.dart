/// `SpiRouteQuery.directMonitorEndpointsOf`: which direct Monitor endpoints a
/// server has, a legacy primary/fallback pair read together, and
/// `insecureMonitorEndpointOf` over them.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/legacy_spi.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/server_private_info.dart';

void main() {
  const sid = 'srv';
  final credId = RouteIds.monitorCredential(sid);
  final creds = {
    credId: route.MonitorCredential(id: credId, ownerServerId: sid, pwd: 'pw'),
  };

  MonitorNode node(String id, String url, {bool allowInsecure = false}) =>
      MonitorNode(
        id: id,
        ownerServerId: sid,
        url: Uri.parse(url),
        credentialId: credId,
        allowInsecure: allowInsecure,
      );

  List<DirectMonitorEndpoint> endpointsOf(List<MonitorNode> nodes) =>
      SpiRouteQuery.directMonitorEndpointsOf(
        Spi(
          id: sid,
          name: sid,
          routes: [for (final n in nodes) ServerRoute(nodeId: n.id)],
        ),
        nodesById: {for (final n in nodes) n.id: n},
        credentialsById: creds,
        pendingNodeVias: const {},
      );

  test('a legacy pair is tried at both addresses, each first in turn', () {
    final eps = endpointsOf([
      node(RouteIds.monitorNode(sid), 'https://10.0.0.1:3770'),
      node(RouteIds.monitorNodeAlt(sid), 'https://wan.example.com:3770'),
    ]);
    expect(
      [for (final e in eps[0].withLegacyPeer) e.url],
      ['https://10.0.0.1:3770', 'https://wan.example.com:3770'],
    );
    expect(
      [for (final e in eps[1].withLegacyPeer) e.url],
      ['https://wan.example.com:3770', 'https://10.0.0.1:3770'],
    );
    // A token minted at either address of the pair is reached at both.
    expect(
      [for (final e in eps[0].withLegacyPeerAt('https://wan.example.com:3770')) e.url],
      ['https://wan.example.com:3770', 'https://10.0.0.1:3770'],
    );
    // One minted at an address the pair no longer has is reached there only.
    expect(
      [for (final e in eps[0].withLegacyPeerAt('https://10.0.0.9:3770')) e.url],
      ['https://10.0.0.9:3770'],
    );
  });

  test('a pair is found wherever its routes are', () {
    final eps = endpointsOf([
      node('other', 'https://other.example:3770'),
      node(RouteIds.monitorNodeAlt(sid), 'https://wan.example.com:3770'),
      node(RouteIds.monitorNode(sid), 'https://10.0.0.1:3770'),
    ]);
    expect(eps[0].legacyPeer, isNull);
    expect(eps[1].legacyPeer?.url, 'https://10.0.0.1:3770');
    expect(eps[2].legacyPeer?.url, 'https://wan.example.com:3770');
  });

  test('independent nodes are never each other\'s fallback, at the same URL either', () {
    final eps = endpointsOf([
      node('a', 'https://10.0.0.1:3770'),
      node('b', 'https://10.0.0.1:3770'),
    ]);
    for (final ep in eps) {
      expect(ep.legacyPeer, isNull);
      expect(ep.withLegacyPeer, [ep]);
    }
  });

  test('the first plaintext address needing the opt-in is reported', () {
    Spi spiOf(List<MonitorNode> nodes) => Spi(
      id: sid,
      name: sid,
      routes: [for (final n in nodes) ServerRoute(nodeId: n.id)],
    );
    final nodes = [
      node('a', 'https://a.example:3770'),
      node('b', 'http://100.64.0.1:3770'),
    ];
    expect(
      SpiRouteQuery.insecureMonitorEndpointOf(
        spiOf(nodes),
        nodesById: {for (final n in nodes) n.id: n},
      ),
      (addr: 'http://100.64.0.1:3770', isPrimary: false),
    );
    final optedIn = [
      nodes[0],
      node('b', 'http://100.64.0.1:3770', allowInsecure: true),
    ];
    expect(
      SpiRouteQuery.insecureMonitorEndpointOf(
        spiOf(optedIn),
        nodesById: {for (final n in optedIn) n.id: n},
      ),
      isNull,
    );
  });
}
