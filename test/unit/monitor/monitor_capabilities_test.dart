import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/route/route_planner.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/data/model/app/menu/server_func.dart';
import 'package:server_box/data/model/route/route_graph.dart';
import 'package:server_box/data/model/server/capabilities.dart';
import 'package:server_box/data/model/server/monitor/monitor_access.dart';
import 'package:server_box/data/model/server/monitor/monitor_capabilities.dart';
import 'package:server_box/data/model/server/server_private_info.dart';

import '../../helpers/route_fixture.dart';
import '../../helpers/test_db.dart';

void main() {
  setUp(openTestDb);
  tearDown(closeTestDb);

  group('ServerCapabilities.of', () {
    const monitorUrl = 'https://agent:3770';

    test('a monitor server answers with what its agent granted', () {
      final spi = seedMonitorServer(name: 'test', id: 'b', url: monitorUrl);
      final caps = ServerCapabilities.ofSpi(spi);
      expect(caps, isA<MonitorHttpCapabilities>());
      expect(caps.shell, isFalse);
      expect(caps.terminal, isFalse);
    });

    test('an agent that grants access opens a terminal and runs commands', () {
      final spi = seedMonitorServer(name: 'test', id: 'd', url: monitorUrl);
      final caps = ServerCapabilities.ofSpi(
        spi,
        granted: MonitorAccess.granted,
      );
      expect(caps.terminal, isTrue);
      expect(caps.shell, isTrue);
      expect(caps.storedHistory, isTrue);
    });

    test('a server carrying both is valid, and answers for both', () {
      // This used to be the rejected case. Carrying both is a configuration
      // someone can ask for, and what it can do is the union: the agent's
      // stored history, and the byte stream the agent has no endpoint for.
      // Reporting only the leading transport's answers would take features
      // away over a preference that is about ordering.
      final f = dualServerFixture(
        name: 'test',
        id: 'e',
        host: '10.0.0.1',
        monitorUrl: monitorUrl,
      )..save();

      final validation = RoutePlanner(
        nodesById: f.nodesById,
        credentialsById: f.credentialsById,
        tailscaleAccountsById: const {},
      ).validate(f.spi);
      expect(validation.isValid, isTrue);

      final caps = ServerCapabilities.ofSpi(f.spi);
      // SSH's, which the agent alone cannot offer.
      expect(caps.byteStream, isTrue);
      // The agent's, which SSH alone cannot offer.
      expect(caps.storedHistory, isTrue);
    });

    test('a server with neither is what validation now rejects', () {
      // A row with no way in is not a server, it is a name. The database
      // refuses it too — see `tables_schema_test.dart`.
      const spi = Spi(name: 'test', id: 'f');
      final validation = const RoutePlanner(
        nodesById: {},
        credentialsById: {},
        tailscaleAccountsById: {},
      ).validate(spi);
      expect(
        validation.errors.map((e) => e.kind),
        contains(RouteValidationErrorKind.emptyRoutes),
      );
    });

    test('SSH leads when both are configured and nothing says otherwise', () {
      // What every such server was before the field existed, and the
      // transport that can do everything — so a server that gains an agent
      // does not quietly lose its terminal.
      final spi = seedDualServer(
        name: 'test',
        id: 'g',
        host: '10.0.0.1',
        monitorUrl: monitorUrl,
      );

      expect(SpiRouteQuery.primaryTransportOf(spi), ServerTransport.ssh);
      expect(
        SpiRouteQuery.fallbackTransportOf(spi),
        ServerTransport.monitorHttp,
      );
    });

    test('a disabled leading route is skipped in favor of the enabled route', () {
      // Switching a server's SSH off keeps the route in order while skipping
      // it when resolving enabled transports.
      final spi = seedDualServer(
        name: 'test',
        id: 'h',
        host: '10.0.0.1',
        monitorUrl: monitorUrl,
        sshEnabled: false,
        monitorEnabled: true,
      );

      expect(
        SpiRouteQuery.primaryTransportOf(spi),
        ServerTransport.monitorHttp,
      );
      expect(SpiRouteQuery.fallbackTransportOf(spi), isNull);
    });

    test('a plain SSH server is unchanged', () {
      final spi = seedSshServer(name: 'test', id: 'c', host: '10.0.0.1');
      final caps = ServerCapabilities.ofSpi(spi);
      expect(caps.shell, isTrue);
      expect(caps.persistentSession, isTrue);
      expect(caps.storedHistory, isFalse);
    });
  });

  group('MonitorHttpCapabilities', () {
    test('grants nothing before the agent has been asked', () {
      const caps = MonitorHttpCapabilities(MonitorAccess.none);
      expect(caps.shell, isFalse);
      expect(caps.terminal, isFalse);
      expect(caps.byteStream, isFalse);
      expect(caps.tcpRelay, isFalse);
      expect(caps.remoteListen, isFalse);
      expect(caps.files, isFalse);
    });

    test('access carries no SSH byte stream, but does relay TCP', () {
      // The agent has no channel this app can point at an SFTP subsystem, so
      // `byteStream` — which is what the file transfer asks — stays false and
      // the file browser keeps using the agent's own API. What it *can* do is
      // dial an address the app names, which is the question remote desktop
      // asks instead (`tcpRelay`).
      const caps = MonitorHttpCapabilities(MonitorAccess.granted);
      expect(caps.shell, isTrue);
      expect(caps.terminal, isTrue);
      expect(caps.byteStream, isFalse);
      expect(caps.tcpRelay, isTrue);
      expect(caps.remoteListen, isTrue);
      expect(caps.files, isTrue);
    });

    test('no session to be in the middle of', () {
      const caps = MonitorHttpCapabilities(MonitorAccess.granted);
      expect(caps.persistentSession, isFalse);
    });
  });

  group('ServerFuncBtn.availableWith', () {
    const ssh = SshCapabilities();
    const granted = MonitorHttpCapabilities(MonitorAccess.granted);
    const refused = MonitorHttpCapabilities(MonitorAccess.none);

    test('an SSH server offers every entry', () {
      for (final btn in ServerFuncBtn.values) {
        expect(btn.availableWith(ssh), isTrue, reason: btn.name);
      }
    });

    test('an agent that refuses offers none', () {
      for (final btn in ServerFuncBtn.values) {
        expect(btn.availableWith(refused), isFalse, reason: btn.name);
      }
    });

    test('an agent that grants access offers every entry', () {
      for (final btn in ServerFuncBtn.values) {
        expect(btn.availableWith(granted), isTrue, reason: btn.name);
      }
    });
  });

  group('ServerFuncBtn.unavailableReason', () {
    const monitorUrl = 'https://agent:3770';
    late Spi agentOnly;
    const insecure = MonitorAccess(
      ok: false,
      why: MonitorAccessWhy.insecureTransport,
    );

    setUp(() {
      agentOnly = seedMonitorServer(name: 'test', id: 'r', url: monitorUrl);
    });

    test('a plaintext link is what an agent-only server is told', () {
      for (final btn in ServerFuncBtn.values) {
        expect(
          btn.unavailableReason(agentOnly, insecure),
          l10n.funcNeedsAgentHttps(btn.toStr),
          reason: btn.name,
        );
      }
    });

    test('a refusal with no reason gets the plain answer', () {
      expect(
        ServerFuncBtn.container.unavailableReason(agentOnly, MonitorAccess.none),
        l10n.funcUnavailableFmt(ServerFuncBtn.container.toStr),
      );
    });

    test('an agent not heard from yet gets the plain answer', () {
      expect(
        ServerFuncBtn.files.unavailableReason(agentOnly, null),
        l10n.funcUnavailableFmt(ServerFuncBtn.files.toStr),
      );
    });
  });

  group('port forwarding on a server with both SSH and an agent', () {
    const monitorUrl = 'https://agent:3770';
    Spi both({required bool monitorFirst}) => seedDualServer(
      name: 'test-${monitorFirst ? 'm' : 's'}',
      id: 'b-${monitorFirst ? 'm' : 's'}',
      host: '10.0.0.1',
      monitorUrl: monitorUrl,
      monitorFirst: monitorFirst,
    );
    const insecure = MonitorAccess(
      ok: false,
      why: MonitorAccessWhy.insecureTransport,
    );

    test('the agent leading still falls back to SSH when the agent refuses', () {
      final caps = ServerCapabilities.forwardsOf(
        both(monitorFirst: true),
        granted: MonitorAccess.none,
      );
      expect(caps.tcpRelay, isTrue);
      expect(caps.remoteListen, isTrue);
    });

    test('SSH leading, answers with both', () {
      final caps = ServerCapabilities.forwardsOf(
        both(monitorFirst: false),
        granted: MonitorAccess.none,
      );
      expect(caps.tcpRelay, isTrue);
      expect(caps.remoteListen, isTrue);
    });

    test('a dual-transport server remains available when one transport refuses, while agent-only reports why', () {
      final dual = both(monitorFirst: true);
      expect(ServerFuncBtn.portForward.availableOn(dual, insecure), isTrue);
      expect(ServerFuncBtn.files.availableOn(dual, insecure), isTrue);

      final agentOnly = seedMonitorServer(
        name: 'agent-only',
        id: 'ao',
        url: monitorUrl,
      );
      expect(ServerFuncBtn.portForward.availableOn(agentOnly, insecure), isFalse);
      expect(
        ServerFuncBtn.portForward.unavailableReason(agentOnly, insecure),
        l10n.funcNeedsAgentHttps(ServerFuncBtn.portForward.toStr),
      );
    });
  });

  group('access', () {
    MonitorAccess of(Map<String, dynamic> json) => MonitorCapabilities.fromJson(json).access;

    test('is what the agent says', () {
      expect(of({'access': {'ok': true}}), MonitorAccess.granted);
      expect(
        of({'access': {'ok': false, 'why': 'insecure_transport'}}),
        const MonitorAccess(ok: false, why: MonitorAccessWhy.insecureTransport),
      );
    });

    // An agent answering protocol 1 too adds the old fields; none is read.
    test('nothing else grants anything', () {
      expect(of({'access': {'ok': false}, 'grants': {'shell': {'ok': true}}}).ok, isFalse);
      expect(of({'grants': {'shell': {'ok': true}}}), MonitorAccess.none);
      expect(of({'remote_access': {'full_access': true}}), MonitorAccess.none);
    });

    test('nothing said grants nothing', () {
      expect(of(const {}), MonitorAccess.none);
    });
  });
}
