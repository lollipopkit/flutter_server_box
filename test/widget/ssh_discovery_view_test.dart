/// The discovery view: one tab per source, each started the way it asks,
/// hosts that are already servers marked, and the checked ones added in one
/// go with the servers they jump through.
library;

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/core/local/server.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/ssh/host_keys.dart';
import 'package:server_box/core/ssh_discovery/ssh_discovery.dart';
import 'package:server_box/core/ssh_discovery/ssh_host_draft.dart';
import 'package:server_box/data/model/bmc/bmc_cfg.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/pve_config.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/provider/route/topology.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/generated/l10n/l10n_en.dart';
import 'package:server_box/view/widget/ssh_discovery/view.dart';

import '../helpers/route_fixture.dart';
import '../helpers/rust_lib_helper.dart';
import '../helpers/test_db.dart';

final _l10n = AppLocalizationsEn();

Future<HostKeyId?> _noKey(SshNode _, {String? prefer}) async => null;

/// A draft with a fixed [id], for asserting where it goes.
SshHostDraft _draft(
  String id,
  String host, {
  String? name,
  int port = 22,
  String? tailscaleAccountId,
  List<String> jumps = const [],
  ({String host, int port})? alternate,
}) => SshHostDraft(
  name: name ?? host,
  host: host,
  port: port,
  tailscaleAccountId: tailscaleAccountId,
  jumpServerIds: jumps,
).withId(id).withAlternate(alternate);

DiscoveredSshHost _host(
  String ip, {
  int port = 22,
  String? name,
  String? detail,
  List<SshHostDraft> via = const [],
}) => DiscoveredSshHost(
  key: '$ip:$port',
  server: _draft(
    'id-$ip',
    ip,
    name: name,
    port: port,
    jumps: [for (final v in via) v.id],
  ),
  detail: detail,
  via: via,
);

void main() {
  setUpAll(initRustLibForTest);

  setUp(() async {
    await openTestDb();
    await Stores.setting.init();
  });

  tearDown(closeTestDb);

  final hosts = [
    _host('192.168.1.2', detail: 'SSH-2.0-OpenSSH_9.6'),
    _host('192.168.1.10'),
    _host('192.168.1.23', port: 2222, name: 'pi'),
  ];

  late _Servers servers;

  Future<void> pump(WidgetTester tester, Widget child, {Spi? initial}) async {
    final existing =
        initial ??
        seedSshServer(
          name: 'nas',
          id: 'nas',
          host: '192.168.1.10',
        );
    servers = _Servers(existing);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [serversProvider.overrideWith(() => servers)],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: app_locale.appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              return Scaffold(body: child);
            },
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('one source: no tabs, its scope, then its hosts', (tester) async {
    await pump(
      tester,
      SshDiscoveryView.batch(thisDevice: false, probe: _noKey, sources: [_Source('lan', hosts)]),
    );
    expect(find.byType(SegmentedTabs<String>), findsNothing);
    expect(find.text('10.0.0.0/24'), findsOneWidget);

    await tester.tap(find.text(_l10n.discoveryScan));
    await tester.pump();

    expect(find.text('10.0.0.0/24 · ${_l10n.discoveryFound(3)}'), findsOneWidget);
    expect(find.text('192.168.1.2'), findsOneWidget);
    expect(find.text('pi'), findsOneWidget);
    // Already a server: no checkbox to tick.
    expect(find.text(_l10n.discoveryExists), findsOneWidget);
    expect(find.byType(Checkbox), findsNWidgets(2));
  });

  testWidgets('checked hosts are added as servers', (tester) async {
    await pump(
      tester,
      SshDiscoveryView.batch(thisDevice: false, probe: _noKey, sources: [_Source('lan', hosts)]),
    );
    await tester.tap(find.text(_l10n.discoveryScan));
    await tester.pump();

    await tester.tap(find.text(_l10n.discoverySelectAll));
    await tester.pump();
    expect(find.text(_l10n.discoverySelected(2)), findsOneWidget);

    await tester.tap(find.text(_l10n.discoveryAddN(2)));
    await tester.pump();

    final added = servers.state.servers.values.where((e) => e.id != 'nas');
    expect(
      added.map((e) {
        final node = SpiRouteQuery.primarySshNodeOf(e);
        return (e.name, node?.host, node?.port);
      }).toSet(),
      {('192.168.1.2', '192.168.1.2', 22), ('pi', '192.168.1.23', 2222)},
    );
    expect(find.text(_l10n.discoveryAdded), findsNWidgets(2));
  });

  testWidgets('select all takes the rows the filter shows', (tester) async {
    await pump(
      tester,
      SshDiscoveryView.batch(
        thisDevice: false,
        probe: _noKey,
        sources: [
          _Source('lan', [
            for (var i = 1; i <= 8; i++)
              _host('10.0.0.$i', name: i.isEven ? 'web$i' : 'db$i'),
          ]),
        ],
      ),
    );
    await tester.tap(find.text(_l10n.discoveryScan));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'web');
    await tester.pump();
    await tester.tap(find.text(_l10n.discoverySelectAll));
    await tester.pump();
    expect(find.text(_l10n.discoverySelected(4)), findsOneWidget);
  });

  testWidgets('a tab per source; one that runs by itself starts when shown', (
    tester,
  ) async {
    final auto = _Source('auto', [_host('example.com')], auto: true);
    await pump(
      tester,
      SshDiscoveryView.batch(
        thisDevice: false,
        probe: _noKey,
        sources: [_Source('lan', hosts), auto],
      ),
    );
    expect(find.byType(SegmentedTabs<String>), findsOneWidget);
    expect(auto.runs, 0);

    await tester.tap(find.text('auto'));
    await tester.pump();
    await tester.pump();
    expect(auto.runs, 1);
    expect(find.text('example.com'), findsOneWidget);
    expect(find.text('auto 1'), findsOneWidget);
  });

  testWidgets('a token source runs with what was typed, and forgets it', (
    tester,
  ) async {
    final source = _Source('cf', [_host('ssh.example.com')], token: true);
    await pump(
      tester,
      SshDiscoveryView.batch(thisDevice: false, probe: _noKey, sources: [source]),
    );
    expect(find.text('needs read'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'secret');
    await tester.tap(find.text(_l10n.connect));
    await tester.pump();
    expect(source.inputs, ['secret']);
    expect(find.text('ssh.example.com'), findsOneWidget);

    await tester.tap(find.text(_l10n.disconnect));
    await tester.pump();
    expect(find.text('ssh.example.com'), findsNothing);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
  });

  testWidgets('a failed run says why, and offers a file when it can', (
    tester,
  ) async {
    final source = _Source(
      'cfg',
      const [],
      auto: true,
      error: const SshDiscoveryException('denied', tip: 'pick', needsFile: true),
    );
    await pump(
      tester,
      SshDiscoveryView.batch(thisDevice: false, probe: _noKey, sources: [source]),
    );
    await tester.pump();
    expect(find.text('denied'), findsOneWidget);
    expect(find.text(_l10n.discoveryChooseFile), findsOneWidget);
  });

  testWidgets('pick hands one host back', (tester) async {
    DiscoveredSshHost? picked;
    await pump(
      tester,
      SshDiscoveryView.pick(
        onPick: (h) => picked = h,
        sources: [_Source('lan', hosts)],
      ),
    );
    await tester.tap(find.text(_l10n.discoveryScan));
    await tester.pump();

    expect(find.byType(Checkbox), findsNothing);
    await tester.tap(find.text('pi'));
    expect(picked, hosts[2]);
  });

  testWidgets('one machine at two addresses becomes one server, as picked', (
    tester,
  ) async {
    Future<HostKeyId?> sameKey(SshNode node, {String? prefer}) async =>
        (type: 'ssh-ed25519', fingerprint: 'SHA256:same');
    final ts = DiscoveredSshHost(
      key: 'nas-ts',
      server: _draft('ts-nas', 'nas.example.ts.net', name: 'nas'),
    );
    await pump(
      tester,
      SshDiscoveryView.batch(
        thisDevice: false,
        probe: sameKey,
        sources: [
          _Source('lan', [_host('192.168.1.5')]),
          _Source('tailscale', [ts]),
        ],
      ),
    );
    await tester.tap(find.text(_l10n.discoveryScan));
    await tester.pump();
    await tester.tap(find.text('192.168.1.5'));
    await tester.tap(find.text('tailscale'));
    await tester.pump();
    await tester.tap(find.text(_l10n.discoveryScan));
    await tester.pump();
    await tester.tap(find.text('nas'));
    await tester.pump();
    await tester.tap(find.text(_l10n.discoveryAddN(2)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text(_l10n.discoverySameMachine), findsOneWidget);
    // The first source leads by default; pick the tailnet address instead.
    await tester.tap(find.text('nas · nas.example.ts.net:22').first);
    await tester.pump();
    await tester.tap(find.text(libL10n.ok));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final added = servers.state.servers.values.where((e) => e.id != 'nas').single;
    final addedNodes = [
      for (final r in added.routes) Stores.node.fetchOne(r.nodeId) as SshNode,
    ];
    final addedCreds = [
      for (final n in addedNodes)
        Stores.credential.fetchOne(n.credentialId) as route.SshCredential,
    ];
    expect(
      [
        for (var i = 0; i < addedNodes.length; i++)
          (addedCreds[i].user, addedNodes[i].host, addedNodes[i].port),
      ],
      [('root', 'nas.example.ts.net', 22), ('root', '192.168.1.5', 22)],
    );
  });

  group('groupByHostKey', () {
    const a = (type: 'ssh-ed25519', fingerprint: 'SHA256:a');
    const b = (type: 'ssh-ed25519', fingerprint: 'SHA256:b');
    final srv = sshServerFixture(name: 'srv', id: 'srv', host: '10.0.0.9');
    final known = {'srv::ssh-ed25519': 'SHA256:b'};

    test('a server\'s key is a server already; a shared one groups', () {
      final got = groupByHostKey(
        {
          'lan/1': (ids: [a], user: null),
          'ts/1': (ids: [a], user: null),
          'lan/2': (ids: [b], user: null),
        },
        known,
        {'srv': srv.spi},
        nodesById: srv.nodesById,
        credentialsById: srv.credentialsById,
      );
      expect(got.known, {'lan/2'});
      expect(got.groups, [
        ['lan/1', 'ts/1'],
      ]);
    });

    test('a key under no server is no server', () {
      final got = groupByHostKey(
        {'lan/2': (ids: [b], user: null)},
        known,
        const {},
        nodesById: const {},
        credentialsById: const {},
      );
      expect(got.known, isEmpty);
    });

    test('another account on a known machine is a new server', () {
      final got = groupByHostKey(
        {'cfg/git': (ids: [b], user: 'git')},
        known,
        {'srv': srv.spi},
        nodesById: srv.nodesById,
        credentialsById: srv.credentialsById,
      );
      expect(got.known, isEmpty);
    });

    test('two named accounts stay apart; an unnamed one joins the first', () {
      final got = groupByHostKey(
        {
          'cfg/root': (ids: [a], user: 'root'),
          'cfg/git': (ids: [a], user: 'git'),
          'lan/1': (ids: [a], user: null),
        },
        const {},
        const {},
        nodesById: const {},
        credentialsById: const {},
      );
      expect(got.groups, [
        ['cfg/root', 'lan/1'],
      ]);
    });

    test('a key of another type matches the one remembered', () {
      const ecdsa = (type: 'ecdsa-sha2-nistp256', fingerprint: 'SHA256:e');
      final got = groupByHostKey(
        {'lan/3': (ids: [a, ecdsa], user: null)},
        {'srv::ecdsa-sha2-nistp256': 'SHA256:e'},
        {'srv': srv.spi},
        nodesById: srv.nodesById,
        credentialsById: srv.credentialsById,
      );
      expect(got.known, {'lan/3'});
    });

    test('a saved Tailscale server does not suppress a direct LAN endpoint', () {
      const tsNode = TailscaleNode(
        id: 'ts-node-1',
        name: 'ts',
        accountId: 'acct-1',
      );
      final tsSrv = sshServerFixture(
        name: 'ts-srv',
        id: 'ts-srv',
        host: '100.64.0.9',
        via: tsNode.id,
      );
      final got = groupByHostKey(
        {'lan/1': (ids: [b], user: 'root')},
        {'ts-srv::ssh-ed25519': 'SHA256:b'},
        {'ts-srv': tsSrv.spi},
        nodesById: {...tsSrv.nodesById, tsNode.id: tsNode},
        credentialsById: tsSrv.credentialsById,
      );
      expect(got.known, isEmpty);

      // Direct duplicate of a saved direct server is still suppressed.
      final directDup = groupByHostKey(
        {'lan/2': (ids: [b], user: 'root')},
        known,
        {'srv': srv.spi},
        nodesById: srv.nodesById,
        credentialsById: srv.credentialsById,
      );
      expect(directDup.known, {'lan/2'});
    });
  });

  group('planDiscoveredServers', () {
    final bastion = _draft('b', 'bastion.example.com', name: 'bastion');

    test('a host brings its hops first, once', () {
      final a = _host('10.0.0.1', via: [bastion]);
      final b = _host('10.0.0.2', via: [bastion]);
      final plan = planDiscoveredServers([a, b], const []);
      expect(plan.add.map((e) => e.id), ['b', 'id-10.0.0.1', 'id-10.0.0.2']);
    });

    test('a hop that is a server already is pointed at, not added', () {
      final kept = sshServerFixture(
        name: 'jump',
        id: 'kept',
        host: 'bastion.example.com',
      );
      final plan = planDiscoveredServers(
        [_host('10.0.0.1', via: [bastion])],
        [kept.spi],
        nodesById: kept.nodesById,
        credentialsById: kept.credentialsById,
      );
      expect(plan.add.map((e) => e.id), ['id-10.0.0.1']);
      expect(plan.add.single.jumpServerIds, ['kept']);
      expect(plan.ids['b'], 'kept');
    });

    test('one machine picked from two sources is added once', () {
      final lan = _host('192.168.1.5');
      final cfg = DiscoveredSshHost(
        key: 'nas',
        server: _draft('cfg-nas', '192.168.1.5', name: 'nas'),
        userKnown: true,
      );
      final plan = planDiscoveredServers([lan, cfg], const []);
      expect(plan.add.map((e) => e.id), ['id-192.168.1.5']);
      expect(plan.ids['cfg-nas'], 'id-192.168.1.5');
    });

    test('a hop at a merged-away address is the server it went into', () {
      final merged = DiscoveredSshHost(
        key: 'bastion',
        server: _draft(
          'ts-b',
          'bastion.example.ts.net',
          name: 'bastion',
          alternate: (host: 'bastion.example.com', port: 22),
        ),
      );
      final plan = planDiscoveredServers([
        merged,
        _host('10.0.0.1', via: [bastion]),
      ], const []);
      expect(plan.add.map((e) => e.id), ['ts-b', 'id-10.0.0.1']);
      expect(plan.add.last.jumpServerIds, ['ts-b']);
    });

    test('alternate-address matching scopes by tailscaleAccountId', () {
      final tsMerged = DiscoveredSshHost(
        key: 'bastion-ts',
        server: _draft(
          'ts-b',
          'bastion.example.ts.net',
          name: 'bastion',
          tailscaleAccountId: 'acct-a',
          alternate: (host: 'bastion.example.com', port: 22),
        ),
      );
      final sameAcctHop = _draft(
        'hop-a',
        'bastion.example.com',
        name: 'bastion-a',
        tailscaleAccountId: 'acct-a',
      );
      final otherAcctHop = _draft(
        'hop-b',
        'bastion.example.com',
        name: 'bastion-b',
        tailscaleAccountId: 'acct-b',
      );

      final mismatched = planDiscoveredServers([
        tsMerged,
        _host('10.0.0.1', via: [bastion]),
        _host('10.0.0.2', via: [otherAcctHop]),
      ], const []);
      expect(
        mismatched.add.map((e) => e.id),
        containsAll(['ts-b', 'b', 'hop-b']),
      );
      expect(mismatched.ids['b'], 'b');
      expect(mismatched.ids['hop-b'], 'hop-b');

      final matched = planDiscoveredServers([
        tsMerged,
        _host('10.0.0.3', via: [sameAcctHop]),
      ], const []);
      expect(matched.add.map((e) => e.id), ['ts-b', 'id-10.0.0.3']);
      expect(matched.ids['hop-a'], 'ts-b');
    });

    test('a ProxyCommand host is not the alternate of a direct one', () {
      final direct = DiscoveredSshHost(
        key: 'a',
        server: _draft(
          'a',
          '10.0.0.1',
          alternate: (host: '10.0.0.2', port: 22),
        ),
      );
      final command = DiscoveredSshHost(
        key: 'b',
        server: SshHostDraft(
          name: 'b',
          host: '10.0.0.2',
          proxyCommand: 'nc %h %p',
        ).withId('b'),
      );
      final plan = planDiscoveredServers([direct, command], const []);
      expect(plan.add.map((e) => e.id), ['a', 'b']);
      expect(plan.ids['b'], 'b');
    });

    test('a saved route through another bastion is not this host', () {
      final bastionA = sshServerFixture(
        name: 'bastion-a',
        id: 'ba',
        host: 'a.example.com',
      );
      final aNode = bastionA.nodes.whereType<SshNode>().single;
      final behindA = sshServerFixture(
        name: 'db',
        id: 'db',
        host: '10.0.0.2',
        via: aNode.id,
      );
      final nodes = {...bastionA.nodesById, ...behindA.nodesById};
      final creds = {...bastionA.credentialsById, ...behindA.credentialsById};
      bool isServer(SshHostDraft hop) => DiscoveredSshHost(
        key: 'db',
        server: _draft('d', '10.0.0.2', jumps: [hop.id]),
        via: [hop],
      ).isServer(behindA.spi, nodesById: nodes, credentialsById: creds);

      expect(isServer(_draft('b', 'b.example.com')), isFalse);
      expect(isServer(_draft('a', 'a.example.com')), isTrue);
    });

    test('only the hop it jumps through directly counts, not one further out', () {
      final bastionA = sshServerFixture(
        name: 'bastion-a',
        id: 'ba',
        host: 'a.example.com',
      );
      final aNode = bastionA.nodes.whereType<SshNode>().single;
      final behindA = sshServerFixture(
        name: 'db',
        id: 'db',
        host: '10.0.0.2',
        via: aNode.id,
      );
      final a = _draft('a', 'a.example.com');
      final b = _draft('b', 'b.example.com', jumps: const ['a']);
      final found = DiscoveredSshHost(
        key: 'db',
        server: _draft('d', '10.0.0.2', jumps: const ['b']),
        via: [a, b],
      );
      expect(
        found.isServer(
          behindA.spi,
          nodesById: {...bastionA.nodesById, ...behindA.nodesById},
          credentialsById: {
            ...bastionA.credentialsById,
            ...behindA.credentialsById,
          },
        ),
        isFalse,
      );
    });

    test('a saved route through a command is only that command', () {
      final saved = sshServerFixture(
        name: 'edge',
        id: 'edge',
        host: 'edge.example.com',
        proxyCommand: 'cloudflared access ssh --hostname %h',
      );
      bool isServer(String command) => DiscoveredSshHost(
        key: 'edge',
        server: SshHostDraft(
          name: 'edge',
          host: 'edge.example.com',
          proxyCommand: command,
        ),
      ).isServer(
        saved.spi,
        nodesById: saved.nodesById,
        credentialsById: saved.credentialsById,
      );

      expect(isServer('cloudflared access ssh --hostname %h'), isTrue);
      expect(isServer('nc %h %p'), isFalse);
    });

    test('the same address through another command or jump is another server', () {
      final viaNc = DiscoveredSshHost(
        key: 'nc',
        server: SshHostDraft(
          name: 'nc',
          host: '10.0.0.5',
          proxyCommand: 'nc %h %p',
        ).withId('nc'),
      );
      final viaCf = DiscoveredSshHost(
        key: 'cf',
        server: SshHostDraft(
          name: 'cf',
          host: '10.0.0.5',
          proxyCommand: 'cloudflared access ssh --hostname %h',
        ).withId('cf'),
      );
      final jumpA = _draft('ja', 'a.example.com');
      final jumpB = _draft('jb', 'b.example.com');
      final viaA = DiscoveredSshHost(
        key: 'va',
        server: _draft('va', '10.0.0.6', jumps: const ['ja']),
        via: [jumpA],
      );
      final viaB = DiscoveredSshHost(
        key: 'vb',
        server: _draft('vb', '10.0.0.6', jumps: const ['jb']),
        via: [jumpB],
      );
      final plan = planDiscoveredServers([viaNc, viaCf, viaA, viaB], const []);
      expect(
        plan.add.map((e) => e.id).toSet(),
        {'nc', 'cf', 'ja', 'jb', 'va', 'vb'},
      );
    });

    test('jumps at the same address with different commands or upstream hops stay distinct', () {
      final jumpCf = SshHostDraft(
        name: 'jump-cf',
        host: 'bastion.internal',
        proxyCommand: 'cloudflared access ssh --hostname %h',
      ).withId('j-cf');
      final jumpNc = SshHostDraft(
        name: 'jump-nc',
        host: 'bastion.internal',
        proxyCommand: 'nc -X connect %h %p',
      ).withId('j-nc');
      final jumpDirect = _draft('j-dir', 'bastion.internal');
      final jumpCfDup = SshHostDraft(
        name: 'jump-cf-2',
        host: 'bastion.internal',
        proxyCommand: 'cloudflared access ssh --hostname %h',
      ).withId('j-cf-2');

      final viaCf = DiscoveredSshHost(
        key: 't-cf',
        server: _draft('t-cf', '10.0.0.9', jumps: const ['j-cf']),
        via: [jumpCf],
      );
      final viaNc = DiscoveredSshHost(
        key: 't-nc',
        server: _draft('t-nc', '10.0.0.9', jumps: const ['j-nc']),
        via: [jumpNc],
      );
      final viaDirect = DiscoveredSshHost(
        key: 't-dir',
        server: _draft('t-dir', '10.0.0.9', jumps: const ['j-dir']),
        via: [jumpDirect],
      );
      final viaCfDup = DiscoveredSshHost(
        key: 't-cf-2',
        server: _draft('t-cf-2', '10.0.0.9', jumps: const ['j-cf-2']),
        via: [jumpCfDup],
      );

      final plan = planDiscoveredServers(
        [viaCf, viaNc, viaDirect, viaCfDup],
        const [],
      );
      expect(
        plan.add.map((e) => e.id).toSet(),
        {'j-cf', 'j-nc', 'j-dir', 't-cf', 't-nc', 't-dir'},
      );
      expect(plan.ids['t-cf-2'], 't-cf');
      expect(plan.ids['j-cf-2'], 'j-cf');

      // Different upstream hops behind the same intermediate jump address.
      final outerA = _draft('oa', 'outer-a.example.com');
      final outerB = _draft('ob', 'outer-b.example.com');
      final midA = _draft('ma', '10.0.0.1', jumps: const ['oa']);
      final midB = _draft('mb', '10.0.0.1', jumps: const ['ob']);
      final deepA = DiscoveredSshHost(
        key: 'da',
        server: _draft('da', '10.0.0.50', jumps: const ['ma']),
        via: [outerA, midA],
      );
      final deepB = DiscoveredSshHost(
        key: 'db',
        server: _draft('db', '10.0.0.50', jumps: const ['mb']),
        via: [outerB, midB],
      );
      final deepPlan = planDiscoveredServers([deepA, deepB], const []);
      expect(
        deepPlan.add.map((e) => e.id).toSet(),
        {'oa', 'ob', 'ma', 'mb', 'da', 'db'},
      );

      // Different Tailscale accounts on the same jump address.
      final jumpTsA = _draft(
        'j-ts-a',
        'bastion.internal',
        tailscaleAccountId: 'acct-a',
      );
      final jumpTsB = _draft(
        'j-ts-b',
        'bastion.internal',
        tailscaleAccountId: 'acct-b',
      );
      final tsDrafts = {jumpTsA.id: jumpTsA, jumpTsB.id: jumpTsB};
      expect(
        DiscoveredSshHost.sameDraftWay(
          _draft('x1', '10.0.0.9', jumps: const ['j-ts-a']),
          _draft('x2', '10.0.0.9', jumps: const ['j-ts-b']),
          draftOf: (id) => tsDrafts[id],
        ),
        isFalse,
      );

      // Different SSH usernames on the same jump address stay distinct.
      final jumpAlice = _draft('j-alice', 'bastion.internal').withUser('alice');
      final jumpBob = _draft('j-bob', 'bastion.internal').withUser('bob');
      final viaAlice = DiscoveredSshHost(
        key: 't-alice',
        server: _draft('t-alice', '10.0.0.9', jumps: const ['j-alice']),
        via: [jumpAlice],
      );
      final viaBob = DiscoveredSshHost(
        key: 't-bob',
        server: _draft('t-bob', '10.0.0.9', jumps: const ['j-bob']),
        via: [jumpBob],
      );
      final userPlan = planDiscoveredServers([viaAlice, viaBob], const []);
      expect(
        userPlan.add.map((e) => e.id).toSet(),
        {'j-alice', 'j-bob', 't-alice', 't-bob'},
      );

      // Multi-jump order-insensitivity, subset distinction, self-jump parity,
      // and jumpServerIds precedence over hop (matching SshHostDraft.toServer).
      final j1 = _draft('j1', 'j1.example.com');
      final j2 = _draft('j2', 'j2.example.com');
      final multiDrafts = {j1.id: j1, j2.id: j2};
      expect(
        DiscoveredSshHost.sameDraftWay(
          _draft('m1', '10.0.0.9', jumps: const ['j1', 'j2']),
          _draft('m2', '10.0.0.9', jumps: const ['j2', 'j1']),
          draftOf: (id) => multiDrafts[id],
        ),
        isTrue,
      );
      expect(
        DiscoveredSshHost.sameDraftWay(
          _draft('m1', '10.0.0.9', jumps: const ['j1', 'j2']),
          _draft('m3', '10.0.0.9', jumps: const ['j1']),
          draftOf: (id) => multiDrafts[id],
        ),
        isFalse,
      );
      final withSelf = _draft('m-self', '10.0.0.9', jumps: const ['m-self', 'j1']);
      expect(
        DiscoveredSshHost.sameDraftWay(
          withSelf,
          _draft('m-clean', '10.0.0.9', jumps: const ['j1']),
          draftOf: (id) => id == withSelf.id ? withSelf : multiDrafts[id],
        ),
        isTrue,
      );
      expect(
        DiscoveredSshHost.sameDraftWay(
          SshHostDraft(
            name: 'm-prec',
            host: '10.0.0.9',
            proxyCommand: 'nc %h %p',
            jumpServerIds: const ['j1'],
          ).withId('m-prec'),
          _draft('m-jump', '10.0.0.9', jumps: const ['j1']),
          draftOf: (id) => multiDrafts[id],
        ),
        isTrue,
      );
    });

    test('saved route matching checks a jump hop own command, user, Tailscale, and upstream hops', () {
      final bastionCf = sshServerFixture(
        name: 'bastion-cf',
        id: 'bcf',
        host: 'bastion.internal',
        user: 'alice',
        proxyCommand: 'cloudflared access ssh --hostname %h',
      );
      final bastionCfNode = bastionCf.nodes.whereType<SshNode>().single;
      final savedBehindCf = sshServerFixture(
        name: 'db',
        id: 'db',
        host: '10.0.0.9',
        via: bastionCfNode.id,
      );
      final cfNodes = {...bastionCf.nodesById, ...savedBehindCf.nodesById};
      final cfCreds = {
        ...bastionCf.credentialsById,
        ...savedBehindCf.credentialsById,
      };

      bool matchesSavedCf(SshHostDraft jump) => DiscoveredSshHost(
        key: 'db',
        server: _draft('d', '10.0.0.9', jumps: [jump.id]),
        via: [jump],
      ).isServer(savedBehindCf.spi, nodesById: cfNodes, credentialsById: cfCreds);

      expect(
        matchesSavedCf(
          SshHostDraft(
            name: 'j',
            host: 'bastion.internal',
            user: 'alice',
            proxyCommand: 'cloudflared access ssh --hostname %h',
          ).withId('j1'),
        ),
        isTrue,
      );
      expect(
        matchesSavedCf(
          SshHostDraft(
            name: 'j',
            host: 'bastion.internal',
            user: 'bob',
            proxyCommand: 'cloudflared access ssh --hostname %h',
          ).withId('j-bob'),
        ),
        isFalse,
      );
      expect(
        matchesSavedCf(
          SshHostDraft(
            name: 'j',
            host: 'bastion.internal',
            user: 'alice',
            proxyCommand: 'nc %h %p',
          ).withId('j2'),
        ),
        isFalse,
      );
      expect(
        matchesSavedCf(_draft('j3', 'bastion.internal').withUser('alice')),
        isFalse,
      );

      // Saved bastion with two routes (direct + cloudflared): jumpNodeOverrides
      // pins the exact route node whose hop chain matches the discovered jump.
      final bastionCred = const route.SshCredential(
        id: 'c-bmulti',
        ownerServerId: 'bmulti',
        user: 'alice',
      );
      final cmdNode = const CommandNode(
        id: 'cmd-bmulti',
        ownerServerId: 'bmulti',
        command: 'cloudflared access ssh --hostname %h',
      );
      final directJumpNode = SshNode(
        id: 'n-bmulti-dir',
        ownerServerId: 'bmulti',
        host: 'bastion.internal',
        credentialId: bastionCred.id,
      );
      final cfJumpNode = SshNode(
        id: 'n-bmulti-cf',
        ownerServerId: 'bmulti',
        host: 'bastion.internal',
        credentialId: bastionCred.id,
        via: cmdNode.id,
      );
      final multiBastionSpi = Spi(
        id: 'bmulti',
        name: 'bastion',
        routes: [
          ServerRoute(nodeId: directJumpNode.id),
          ServerRoute(nodeId: cfJumpNode.id),
        ],
      );
      final discoveredCfJump = SshHostDraft(
        name: 'bastion',
        host: 'bastion.internal',
        user: 'alice',
        proxyCommand: 'cloudflared access ssh --hostname %h',
      ).withId('d-bcf');
      final multiPlan = planDiscoveredServers(
        [
          DiscoveredSshHost(
            key: 'app',
            server: _draft('app', '10.0.0.20', jumps: const ['d-bcf']),
            via: [discoveredCfJump],
          ),
        ],
        [multiBastionSpi],
        nodesById: {
          cmdNode.id: cmdNode,
          directJumpNode.id: directJumpNode,
          cfJumpNode.id: cfJumpNode,
        },
        credentialsById: {bastionCred.id: bastionCred},
      );
      expect(multiPlan.add.map((e) => e.id), ['app']);
      expect(multiPlan.jumpNodeOverrides['app'], {
        'bmulti': [cfJumpNode.id],
      });

      // Saved jump hop reached over Tailscale: matches only the same account.
      final tsNode = const TailscaleNode(
        id: 'ts-acct-a',
        name: 'tailnet-a',
        accountId: 'acct-a',
      );
      final bastionTs = sshServerFixture(
        name: 'bastion-ts',
        id: 'bts',
        host: 'bastion.ts.net',
        via: tsNode.id,
      );
      final bastionTsNode = bastionTs.nodes.whereType<SshNode>().single;
      final savedBehindTs = sshServerFixture(
        name: 'db-ts',
        id: 'db-ts',
        host: '10.0.0.12',
        via: bastionTsNode.id,
      );
      final tsNodes = {
        tsNode.id: tsNode,
        ...bastionTs.nodesById,
        ...savedBehindTs.nodesById,
      };
      final tsCreds = {
        ...bastionTs.credentialsById,
        ...savedBehindTs.credentialsById,
      };
      expect(
        DiscoveredSshHost(
          key: 'db-ts',
          server: _draft('dts', '10.0.0.12', jumps: const ['jtsa']),
          via: [_draft('jtsa', 'bastion.ts.net', tailscaleAccountId: 'acct-a')],
        ).isServer(savedBehindTs.spi, nodesById: tsNodes, credentialsById: tsCreds),
        isTrue,
      );
      expect(
        DiscoveredSshHost(
          key: 'db-ts',
          server: _draft('dts', '10.0.0.12', jumps: const ['jtsb']),
          via: [_draft('jtsb', 'bastion.ts.net', tailscaleAccountId: 'acct-b')],
        ).isServer(savedBehindTs.spi, nodesById: tsNodes, credentialsById: tsCreds),
        isFalse,
      );

      // Two-hop saved chain: db -> mid -> outerA.
      final outerA = sshServerFixture(
        name: 'outer-a',
        id: 'oa',
        host: 'outer-a.example.com',
      );
      final outerANode = outerA.nodes.whereType<SshNode>().single;
      final midSaved = sshServerFixture(
        name: 'mid',
        id: 'mid',
        host: '10.0.0.1',
        via: outerANode.id,
      );
      final midNode = midSaved.nodes.whereType<SshNode>().single;
      final deepSaved = sshServerFixture(
        name: 'deep',
        id: 'deep',
        host: '10.0.0.50',
        via: midNode.id,
      );
      final deepNodes = {
        ...outerA.nodesById,
        ...midSaved.nodesById,
        ...deepSaved.nodesById,
      };
      final deepCreds = {
        ...outerA.credentialsById,
        ...midSaved.credentialsById,
        ...deepSaved.credentialsById,
      };

      final draftOuterA = _draft('doa', 'outer-a.example.com');
      final draftOuterB = _draft('dob', 'outer-b.example.com');
      final draftMidA = _draft('dma', '10.0.0.1', jumps: const ['doa']);
      final draftMidB = _draft('dmb', '10.0.0.1', jumps: const ['dob']);
      final draftMidDirect = _draft('dmd', '10.0.0.1');

      expect(
        DiscoveredSshHost(
          key: 'deep',
          server: _draft('dd', '10.0.0.50', jumps: const ['dma']),
          via: [draftOuterA, draftMidA],
        ).isServer(deepSaved.spi, nodesById: deepNodes, credentialsById: deepCreds),
        isTrue,
      );
      expect(
        DiscoveredSshHost(
          key: 'deep',
          server: _draft('dd', '10.0.0.50', jumps: const ['dmb']),
          via: [draftOuterB, draftMidB],
        ).isServer(deepSaved.spi, nodesById: deepNodes, credentialsById: deepCreds),
        isFalse,
      );
      expect(
        DiscoveredSshHost(
          key: 'deep',
          server: _draft('dd', '10.0.0.50', jumps: const ['dmd']),
          via: [draftMidDirect],
        ).isServer(deepSaved.spi, nodesById: deepNodes, credentialsById: deepCreds),
        isFalse,
      );
    });

    test('cyclic jump drafts terminate safely in sameDraftWay and matchingRouteNodeId', () {
      final c1 = _draft('c1', '10.0.0.1', jumps: const ['c2']);
      final c2 = _draft('c2', '10.0.0.2', jumps: const ['c1']);
      final byId = {'c1': c1, 'c2': c2};

      expect(
        DiscoveredSshHost.sameDraftWay(c1, c1, draftOf: (id) => byId[id]),
        isTrue,
      );
      expect(
        DiscoveredSshHost.sameDraftWay(c1, c2, draftOf: (id) => byId[id]),
        isFalse,
      );

      final saved = sshServerFixture(
        name: 's1',
        id: 's1',
        host: '10.0.0.1',
        via: 'n-cycle',
      );
      final savedNode = saved.nodes.whereType<SshNode>().single;
      final cycleHop = SshNode(
        id: 'n-cycle',
        ownerServerId: 's1',
        host: '10.0.0.2',
        credentialId: savedNode.credentialId,
        via: savedNode.id,
      );
      expect(
        DiscoveredSshHost.matchingRouteNodeId(
          c1,
          saved.spi,
          user: false,
          draftOf: (id) => byId[id],
          nodesById: {...saved.nodesById, cycleHop.id: cycleHop},
          credentialsById: saved.credentialsById,
        ),
        isNull,
      );
    });

    test('each server after its hops, along a chain', () {
      final edge = _draft('e', '10.0.0.1', name: 'edge', jumps: const ['b']);
      final e = DiscoveredSshHost(key: 'edge', server: edge, via: [bastion]);
      final d = DiscoveredSshHost(
        key: 'db',
        server: _draft('d', '10.0.0.2', name: 'db', jumps: const ['e']),
        via: [bastion, edge],
      );
      final plan = planDiscoveredServers([e, d], const []);
      expect(plan.add.map((s) => s.id), ['b', 'e', 'd']);
    });

    test('names already taken get a suffix', () {
      final nas = sshServerFixture(name: 'pi', id: 'x', host: '1.1.1.1');
      final plan = planDiscoveredServers(
        [_host('10.0.0.3', name: 'pi')],
        [nas.spi],
        nodesById: nas.nodesById,
        credentialsById: nas.credentialsById,
      );
      expect(plan.add.single.name, isNot('pi'));
    });
  });

  testWidgets('a host whose hop fails to add is not added', (tester) async {
    final bastion = _draft('b', 'bastion.example.com', name: 'bastion');
    await pump(
      tester,
      SshDiscoveryView.batch(
        thisDevice: false,
        probe: _noKey,
        sources: [
          _Source('cfg', [_host('10.0.0.1', name: 'web', via: [bastion])]),
        ],
      ),
    );
    servers.refuse.add('b');
    await tester.tap(find.text(_l10n.discoveryScan));
    await tester.pump();
    await tester.tap(find.text('web'));
    await tester.pump();
    await tester.tap(find.text(_l10n.discoveryAddN(1)));
    await tester.pump();
    expect(servers.state.servers.keys, ['nas']);
    // Still checked, to try again.
    expect(find.text(_l10n.discoverySelected(1)), findsOneWidget);
  });

  group('this device card visibility', () {
    final unsupported = !LocalServer.isSupported;

    testWidgets('hides this device when a local server already exists', (
      tester,
    ) async {
      final local = seedLocalServer(id: 'local-1', name: 'my-mac');
      await pump(
        tester,
        SshDiscoveryView.batch(
          probe: _noKey,
          sources: [_Source('cfg', const [])],
        ),
        initial: local,
      );
      expect(find.text(_l10n.thisDevice), findsNothing);
    }, skip: unsupported);

    testWidgets(
      'clears self selection and hides card if local server arrives externally',
      (tester) async {
        await pump(
          tester,
          SshDiscoveryView.batch(
            probe: _noKey,
            sources: [_Source('cfg', const [])],
          ),
        );
        expect(find.text(_l10n.thisDevice), findsOneWidget);

        await tester.tap(find.text(_l10n.thisDevice));
        await tester.pump();
        expect(find.text(_l10n.discoverySelected(1)), findsOneWidget);

        // Simulate external addition (e.g., sync or another window).
        final local = seedLocalServer(id: 'local-ext', name: 'my-mac');
        await servers.save(null, local);
        await tester.pump();
        await tester.pump();

        expect(find.text(_l10n.thisDevice), findsNothing);
        expect(find.text(_l10n.discoverySelected(1)), findsNothing);
      },
      skip: unsupported,
    );

    testWidgets(
      'detects imported local server from node store even when routeNodesProvider snapshot is stale',
      (tester) async {
        await pump(
          tester,
          SshDiscoveryView.batch(
            probe: _noKey,
            sources: [_Source('cfg', const [])],
          ),
        );
        expect(find.text(_l10n.thisDevice), findsOneWidget);
        await tester.tap(find.text(_l10n.thisDevice));
        await tester.pump();
        expect(find.text(_l10n.discoverySelected(1)), findsOneWidget);

        // Persist a local server into SQLite and serversProvider state WITHOUT
        // reloading routeNodesProvider so its snapshot misses the new node.
        final imported = seedLocalServer(id: 'imported-local', name: 'my-mac');
        servers.injectWithoutReloadingNodes(imported);

        // Tap Add before the next build hides the row: _addSelected must see
        // the imported LocalNode from Stores.node and avoid saving a duplicate.
        await tester.tap(find.text(_l10n.discoveryAddN(1)));
        await tester.pump();

        expect(
          servers.state.servers.values.where(SpiRouteQuery.isLocalServer).length,
          1,
        );
        expect(servers.state.servers.keys, contains('imported-local'));
      },
      skip: unsupported,
    );
  });
}

final class _Source implements SshDiscovery {
  _Source(
    this.id,
    this.hosts, {
    this.auto = false,
    bool token = false,
    this.error,
  }) : credential = token
           ? const SshDiscoveryCredential(label: 'Token', hint: 'needs read')
           : null;

  @override
  final String id;
  final List<DiscoveredSshHost> hosts;
  final SshDiscoveryException? error;
  int runs = 0;
  final inputs = <String?>[];

  @override
  final bool auto;

  @override
  final SshDiscoveryCredential? credential;

  @override
  String get label => id;

  @override
  IconData get icon => Icons.wifi;

  @override
  Future<String?> scope() async => '10.0.0.0/24';

  @override
  Future<SshDiscoveryRun> discover({String? input}) async {
    runs++;
    inputs.add(input);
    if (error case final e?) throw e;
    return (hosts: hosts, scope: null);
  }
}

final class _Servers extends ServersNotifier {
  _Servers(this.initial);

  final Spi initial;

  @override
  ServersState build() =>
      ServersState(servers: {initial.id: initial}, serverOrder: [initial.id]);

  final refuse = <String>{};

  @override
  Future<void> save(
    Spi? old,
    Spi spi, {
    Map<String, route.Credential>? expectedOwnedCredentials,
    Map<String, Node>? expectedOwnedNodes,
    List<route.Credential>? ownedCredentials,
    List<Node>? ownedNodes,
    Map<String, TailscaleNode> pendingTailscaleNodes = const {},
    Set<String> clearedPendingViaNodeIds = const {},
    PveConfig? pve,
    BmcCfg? bmc,
    String? sudoPassword,
    bool updateSudoPassword = false,
  }) async {
    if (refuse.contains(spi.id)) throw StateError('refused');
    Stores.server.saveWithOwned(
      spi,
      credentials: ownedCredentials ?? const [],
      nodes: ownedNodes ?? const [],
      pendingTailscaleNodes: pendingTailscaleNodes,
      clearedPendingViaNodeIds: clearedPendingViaNodeIds,
    );
    ref.read(routeNodesProvider.notifier).reload();
    state = state.copyWith(
      servers: {...state.servers, spi.id: spi},
      serverOrder: [...state.serverOrder, spi.id],
    );
  }

  void injectWithoutReloadingNodes(Spi spi) {
    state = state.copyWith(
      servers: {...state.servers, spi.id: spi},
      serverOrder: [...state.serverOrder, spi.id],
    );
  }
}
