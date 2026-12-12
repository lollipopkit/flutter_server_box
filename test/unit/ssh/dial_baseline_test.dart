/// The dial order of the build before routes (#2107): every case of the v52
/// fixture database, dialled through `genClient` with the network played by
/// [_Network], recorded as each stream opened, each forward asked of a jump
/// and each client made (as whom, verified by whose recorded host keys).
///
/// Both fixtures were written by this build (`SBM_WRITE_DIAL_BASELINE=1`) and
/// are never regenerated: the route migration (#2107 PR 2) is lossless when
/// the routes it writes perform these attempts, in this order.
///
/// The routes the migration writes are dialled against the same record
/// ([_replay]): every attempt this build made, in its order, plus the extras
/// #2107 names ([_routeExtras]).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/monitor/dial_hooks.dart';
import 'package:server_box/core/monitor/http.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/ssh/client.dart';
import 'package:server_box/core/ssh/dial_hooks.dart';
import 'package:server_box/core/ssh/host_keys.dart';
import 'package:server_box/core/tailscale/errors.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/legacy_spi.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/route_graph.dart';
import 'package:server_box/data/model/server/monitor/monitor_http_credential.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/model/server/ssh_proxy.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/store/migrations/all.dart';
import 'package:server_box/data/store/schema.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/data/store/tables.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/rust_lib_helper.dart';

const _db = 'test/fixtures/schema/v52_store.db';
const _attempts = 'test/fixtures/route/v52_dial_attempts.json';
final _write = Platform.environment['SBM_WRITE_DIAL_BASELINE'] == '1';

/// The fixture's servers, by the case each is the target of. Addresses are
/// unique across the fixture, so an address names its server.
const _cases = [
  'direct',
  'alter-same-user',
  'alter-other-user',
  'jump-alter-both-ends',
  'chain-b',
  'chain-c',
  'proxy-alter',
  'tailscale-alter',
  'command-alter',
  'tailcat',
  'tailcat-alter',
  'master-jump',
  'through-command-jump',
  'ssh-off',
  'monitor-off',
  'monitor-first',
  'local',
  'pending-proxy',
  'pending-tailscale',
  'bad-alter',
];

void _seed() {
  const ops = 'ops@pub.example.com:2222';
  final liftedP1 = LegacySpi.liftProxy(
    const SshProxy(
      id: 'p1',
      name: 'office-socks',
      host: '192.0.2.50',
      port: 1080,
      user: 'proxyuser',
      pwd: 'proxypass',
    ),
  );
  if (liftedP1.credential case final cred?) Stores.credential.put(cred);
  Stores.node.put(liftedP1.node);
  Stores.tailscaleAccount.put(
    const TailscaleAccount(id: 't1', name: 'homelab'),
  );
  void put(Spi spi) => Stores.server.put(spi);

  // Jumps first: a server names its jumps by id.
  put(const Spi(
    id: 'jump-p',
    name: 'P',
    ssh: SshCredential(ip: '10.9.0.1', user: 'pjump'),
  ));
  put(const Spi(
    id: 'jump-a',
    name: 'A',
    ssh: SshCredential(
      ip: '10.8.0.1',
      user: 'ajump',
      alterUrl: 'ajump@a.example.com:22',
      jumpIds: ['jump-p'],
    ),
  ));
  put(const Spi(
    id: 'jump-b',
    name: 'B',
    ssh: SshCredential(ip: '10.7.0.1', user: 'bjump'),
  ));
  put(const Spi(
    id: 'jump-m',
    name: 'M',
    ssh: SshCredential(
      ip: '10.6.0.1',
      user: 'mjump',
      controlPath: '~/.ssh/cm-%r@%h:%p',
    ),
  ));
  put(const Spi(
    id: 'jump-cmd',
    name: 'Q',
    ssh: SshCredential(
      ip: '10.5.0.1',
      user: 'qjump',
      alterUrl: 'qjump@q.example.com:22',
      proxyCommand: 'nc -X 5 -x 192.0.2.60:1080 %h %p',
    ),
  ));

  put(const Spi(
    id: 'direct',
    name: 'direct',
    ssh: SshCredential(ip: '10.0.0.1', user: 'root', pwd: 'pw'),
  ));
  put(const Spi(
    id: 'alter-same-user',
    name: 'alter-same-user',
    ssh: SshCredential(
      ip: '10.0.0.2',
      user: 'root',
      alterUrl: 'root@alt2.example.com:22',
    ),
  ));
  put(const Spi(
    id: 'alter-other-user',
    name: 'alter-other-user',
    ssh: SshCredential(ip: '10.0.0.3', user: 'root', alterUrl: ops),
  ));
  put(const Spi(
    id: 'jump-alter-both-ends',
    name: 'jump-alter-both-ends',
    ssh: SshCredential(
      ip: '10.0.0.4',
      user: 'root',
      alterUrl: 'ops@t4.example.com:2222',
      jumpIds: ['jump-a', 'jump-b'],
    ),
  ));
  // B → A → P, and another server through A.
  put(const Spi(
    id: 'chain-b',
    name: 'chain-b',
    ssh: SshCredential(ip: '10.0.0.5', user: 'root', jumpIds: ['jump-a']),
  ));
  put(const Spi(
    id: 'chain-c',
    name: 'chain-c',
    ssh: SshCredential(ip: '10.0.0.6', user: 'root', jumpIds: ['jump-a']),
  ));
  put(const Spi(
    id: 'proxy-alter',
    name: 'proxy-alter',
    ssh: SshCredential(
      ip: '10.0.0.7',
      user: 'root',
      alterUrl: 'ops@t7.example.com:2222',
      proxyId: 'p1',
    ),
  ));
  put(const Spi(
    id: 'tailscale-alter',
    name: 'tailscale-alter',
    ssh: SshCredential(
      ip: '100.64.0.8',
      user: 'root',
      alterUrl: 'ops@t8.example.com:2222',
      tailscaleAccountId: 't1',
    ),
    monitorHttp: MonitorHttpCredential(
      addr: 'https://100.64.0.8:3770',
      fallbackAddr: 'https://t8m.example.com:3770',
      tailscaleAccountId: 't1',
    ),
  ));
  put(const Spi(
    id: 'command-alter',
    name: 'command-alter',
    ssh: SshCredential(
      ip: '10.0.0.9',
      user: 'root',
      alterUrl: 'ops@t9.example.com:2222',
      proxyCommand: 'cloudflared access ssh --hostname %h',
    ),
  ));
  put(const Spi(
    id: 'tailcat',
    name: 'tailcat',
    ssh: SshCredential(
      ip: '',
      port: 2222,
      user: 'ops',
      tailcatAddress: 'tcAQIDBAUGBwgJCgsMDQ4PEA',
      tailcatDerpMapUrl: 'https://derp.example.com/derpmap.json',
    ),
  ));
  put(const Spi(
    id: 'tailcat-alter',
    name: 'tailcat-alter',
    ssh: SshCredential(
      ip: '',
      port: 2222,
      user: 'ops',
      tailcatAddress: 'tcEBESExQVFhcYGRobHB0eHw',
      alterUrl: 'root@t11.example.com:22',
    ),
  ));
  put(const Spi(
    id: 'master-jump',
    name: 'master-jump',
    ssh: SshCredential(
      ip: '10.0.0.12',
      user: 'root',
      alterUrl: 'ops@t12.example.com:2222',
      jumpIds: ['jump-m'],
    ),
  ));
  // Through a jump whose own way in is a ProxyCommand with an alterUrl: that
  // alterUrl is never dialled.
  put(const Spi(
    id: 'through-command-jump',
    name: 'through-command-jump',
    ssh: SshCredential(ip: '10.0.0.13', user: 'root', jumpIds: ['jump-cmd']),
  ));
  put(const Spi(
    id: 'ssh-off',
    name: 'ssh-off',
    sshEnabled: false,
    ssh: SshCredential(ip: '10.0.0.14', user: 'root'),
    monitorHttp: MonitorHttpCredential(
      addr: 'https://10.0.0.14:3770',
      fallbackAddr: 'https://m14.example.com',
    ),
  ));
  put(const Spi(
    id: 'monitor-off',
    name: 'monitor-off',
    monitorEnabled: false,
    ssh: SshCredential(ip: '10.0.0.15', user: 'root'),
    monitorHttp: MonitorHttpCredential(addr: 'https://10.0.0.15:3770'),
  ));
  put(const Spi(
    id: 'monitor-first',
    name: 'monitor-first',
    preferredTransport: ServerTransport.monitorHttp,
    ssh: SshCredential(
      ip: '10.0.0.16',
      user: 'root',
      alterUrl: 'ops@pub16.example.com:2222',
    ),
    monitorHttp: MonitorHttpCredential(
      addr: 'https://mon16.example.com',
      fallbackAddr: 'https://10.0.0.16:3770',
    ),
  ));
  put(const Spi(
    id: 'local',
    name: 'local',
    local: true,
    ssh: SshCredential(ip: '10.0.0.17', user: 'root'),
  ));

  // References that arrived before what they name (`pending_link:*`): the
  // proxy and the Tailscale account are not here. Written as sync writes
  // them, the row first and then its links, which keeps what is missing as
  // pending rather than failing the foreign key.
  void pending(Spi spi) {
    put(spi.copyWith(
      ssh: spi.ssh?.copyWith(proxyId: () => null, tailscaleAccountId: () => null),
      monitorHttp: spi.monitorHttp?.withTailscaleAccountId(null),
    ));
    Stores.server.writeLinks(spi);
  }

  pending(const Spi(
    id: 'pending-proxy',
    name: 'pending-proxy',
    ssh: SshCredential(
      ip: '10.0.0.18',
      user: 'root',
      alterUrl: 'ops@t18.example.com:2222',
      proxyId: 'p-missing',
    ),
  ));
  pending(const Spi(
    id: 'pending-tailscale',
    name: 'pending-tailscale',
    ssh: SshCredential(
      ip: '100.64.0.19',
      user: 'root',
      tailscaleAccountId: 't-missing',
    ),
    monitorHttp: MonitorHttpCredential(
      addr: 'https://100.64.0.19:3770',
      tailscaleAccountId: 't-missing',
    ),
  ));
  // A malformed alterUrl: parsed leniently, and dialled as the host it
  // yields (`[::1`).
  put(const Spi(
    id: 'bad-alter',
    name: 'bad-alter',
    ssh: SshCredential(ip: '10.0.0.20', user: 'root', alterUrl: 'ops@[::1'),
  ));

  // Host keys only in the setting for most servers; for `direct` the
  // `known_host` table (read by nothing since m012) disagrees with it.
  Stores.setting.sshKnownHostFingerprints.put({
    for (final id in ['direct', 'jump-a', 'jump-b', 'chain-b'])
      '$id::ssh-ed25519': 'SHA256:${base64.encode(utf8.encode(id)).replaceAll('=', '')}',
  });
  SqliteDb.instance.execute(
    'INSERT INTO known_host (server_id, key_type, fingerprint) '
    "VALUES ('direct', 'ssh-ed25519', 'SHA256:table-disagrees');",
  );
}

/// Which addresses answer.
enum _Scenario {
  /// None.
  none,

  /// All.
  all,

  /// Every server's but the case's own: what is recorded is how the case is
  /// tried through each way in.
  hops,

  /// All but the case's primary address.
  primaryDown,

  /// All but the primary address of every other server with an alterUrl: a
  /// jump is reached at its alterUrl.
  hopsPrimaryDown,

  /// None, and a proxy or a Tailscale account refuses rather than fails to
  /// connect: nothing else is tried.
  denied,
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tmp;
  late int storedVersion;

  setUpAll(() async {
    // The binding answers every request 400; the Monitor cases make real ones.
    HttpOverrides.global = null;
    await initRustLibForTest();
    final rng = Random(52);
    FlutterSecureStorage.setMockInitialValues({
      'hivePwd': base64UrlEncode(
        Uint8List.fromList(List<int>.generate(32, (_) => rng.nextInt(256))),
      ),
    });
    SharedPreferences.setMockInitialValues({});
    await PrefStore.shared.init();
    tmp = await Directory.systemTemp.createTemp('sb-dial-baseline-');
    Paths.doc = tmp.path;
    final dir = Directory('${tmp.path}/store')..createSync();
    final file = File('${dir.path}/${SqliteDb.fileName}');
    if (_write) {
      // Written by the build it describes, once: never over the file with a
      // later schema.
      if (SchemaVersion.current != 52) {
        throw StateError('v52_store.db is written by a v52 build only');
      }
      await SqliteDb.open(dir.path);
      await Stores.init();
      await SchemaVersion.migrate(kSchemaMigrations);
      _seed();
      await getIt.reset();
      await closeTables();
      await SqliteDb.close();
      await file.copy(_db);
    } else {
      await File(_db).copy(file.path);
    }
    await SqliteDb.open(dir.path);
    storedVersion = SchemaVersion.stored;
    await Stores.init();
    await SchemaVersion.migrate(kSchemaMigrations);
  });

  tearDownAll(() async {
    SshDialHooks.current = null;
    MonitorDialHooks.current = null;
    await getIt.reset();
    await closeTables();
    await SqliteDb.close();
    if (tmp.existsSync()) await tmp.delete(recursive: true);
  });

  test('the fixture is v52', () {
    expect(storedVersion, 52);
  });

  test('every case is dialled as recorded', () async {
    // What answers a connection the Monitor network lets through: any answer
    // from the agent ends a request's failover, which is all that is asked.
    final agent = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => agent.close(force: true));
    agent.listen((req) {
      req.response
        ..statusCode = 500
        ..close();
    });

    final recorded = <String, Object?>{};
    for (final id in _cases) {
      final spi = Stores.server.fetchOneRaw(id)!;
      recorded[id] = {
        'transports': [
          for (final t in SpiRouteQuery.orderedTransportsOf(spi)) t.name,
        ],
        'ssh': {
          for (final scenario in _Scenario.values)
            scenario.name: await _dial(spi, scenario),
        },
        'monitor': {
          for (final scenario in _Scenario.values)
            scenario.name: await _dialMonitor(spi, scenario, agent.port),
        },
      };
    }
    final json = const JsonEncoder.withIndent('  ').convert(recorded);
    if (_write) {
      File(_attempts)
        ..parent.createSync(recursive: true)
        ..writeAsStringSync('$json\n');
    }
    final expected = Map<String, Object?>.from(
      jsonDecode(File(_attempts).readAsStringSync()) as Map,
    );
    // Decision (#2107 PR 2): malformed `alterUrl` (`ops@[::1` on `bad-alter`)
    // is discarded during v52 -> v53 migration instead of dialing a broken
    // bracketed host.
    final badAlterActual = recorded.remove('bad-alter') as Map<String, Object?>;
    expected.remove('bad-alter');
    final badAlterSsh = badAlterActual['ssh'] as Map<String, Object?>;
    expect(badAlterSsh['none'], [
      'open bad-alter: direct 10.0.0.20:22',
      '= failed: SocketException',
    ]);
    expect(badAlterSsh['all'], [
      'open bad-alter: direct 10.0.0.20:22',
      'client bad-alter: root over [direct 10.0.0.20:22] keys [] ca 10.0.0.20',
      '= connected',
    ]);
    expect(badAlterSsh['primaryDown'], [
      'open bad-alter: direct 10.0.0.20:22',
      '= failed: SocketException',
    ]);

    // In PR 3 (#2107), `genClient` dials through `RouteDialService` /
    // `RouteDialer`. Every case must still emit every recorded v52 event in
    // order, with only the documented `_routeExtras` (trying a jump's alterUrl
    // after its primary connected and failed to forward) added on SSH.
    final problems = <String>[];
    for (final id in expected.keys) {
      final expCase = expected[id]! as Map<String, Object?>;
      final actCase = recorded[id]! as Map<String, Object?>;
      expect(actCase['transports'], expCase['transports'], reason: id);
      expect(actCase['monitor'], expCase['monitor'], reason: '$id monitor');
      final expSsh = expCase['ssh']! as Map<String, Object?>;
      final actSsh = actCase['ssh']! as Map<String, Object?>;
      for (final scenario in _Scenario.values) {
        final expEvents = (expSsh[scenario.name]! as List).cast<String>();
        final actEvents = (actSsh[scenario.name]! as List).cast<String>();
        final allowedExtras =
            _routeExtras[id]?[scenario.name] ?? const <String>[];
        if (allowedExtras.isEmpty) {
          if (!listEquals(actEvents, expEvents)) {
            problems.add(
              '$id ssh ${scenario.name}:\n'
              '  expected: $expEvents\n'
              '  actual:   $actEvents',
            );
          }
          continue;
        }
        var at = 0;
        final extra = <String>[];
        for (final e in actEvents) {
          if (at < expEvents.length && e == expEvents[at]) {
            at++;
          } else {
            extra.add(e);
          }
        }
        final comparableExtras = [
          for (final e in extra) _comparable(e),
        ];
        if (at != expEvents.length) {
          problems.add(
            '$id ssh ${scenario.name} misses ${expEvents.skip(at).toList()} (actual: $actEvents)',
          );
        }
        if (!listEquals(comparableExtras, allowedExtras)) {
          problems.add(
            '$id ssh ${scenario.name} extra $comparableExtras != $allowedExtras',
          );
        }
      }
    }
    expect(problems, isEmpty, reason: problems.join('\n'));
  });

  test('the migrated routes perform every recorded attempt', () {
    final baseline = jsonDecode(File(_attempts).readAsStringSync()) as Map;
    final planner = Stores.server.routePlanner();
    final problems = <String>[];
    for (final id in _cases) {
      final spi = Stores.server.fetchOneRaw(id)!;
      final candidates = planner.candidates(spi);
      final recorded = baseline[id] as Map;
      for (final scenario in _Scenario.values) {
        for (final monitor in [false, true]) {
          final kind = monitor ? 'monitor' : 'ssh';
          final events = (recorded[kind] as Map)[scenario.name] as List;
          final extras = monitor
              ? const <String>[]
              : _routeExtras[id]?[scenario.name] ?? const <String>[];
          final actual = _replay(spi, candidates, scenario, monitor: monitor);
          final expected = (monitor ? null : _decided[id]?[scenario.name]) ??
              _expected(events);
          // Every recorded attempt, in its order; what is left over is extra.
          var at = 0;
          final extra = <String>[];
          for (final e in actual) {
            if (at < expected.length && e == expected[at]) {
              at++;
            } else {
              extra.add(e);
            }
          }
          final where = '$id $kind ${scenario.name}: $actual';
          if (at != expected.length) problems.add('$where misses ${expected.skip(at).toList()}');
          if (!listEquals(extra, extras)) problems.add('$where extra $extra');
        }
      }
    }
    expect(problems, isEmpty, reason: problems.join('\n'));
  });
}

/// What the routes try that this build did not (#2107, the migration table's
/// `jumpIds` row): through a jump whose ip connects but reaches neither of
/// the target's addresses, the target again through the jump's alterUrl
/// before the next jump.
const _routeExtras = <String, Map<String, List<String>>>{
  'jump-alter-both-ends': {
    'hops': [
      'forward jump-p: a.example.com:22',
      'client jump-a: ajump over [direct 10.9.0.1:22 > a.example.com:22] keys [jump-a::ssh-ed25519=SHA256:anVtcC1h]',
      'forward jump-a: 10.0.0.4:22',
      'forward jump-a: t4.example.com:2222',
    ],
  },
  'chain-b': {
    'hops': [
      'forward jump-p: a.example.com:22',
      'client jump-a: ajump over [direct 10.9.0.1:22 > a.example.com:22] keys [jump-a::ssh-ed25519=SHA256:anVtcC1h]',
      'forward jump-a: 10.0.0.5:22',
    ],
    'primaryDown': [
      'forward jump-p: a.example.com:22',
      'client jump-a: ajump over [direct 10.9.0.1:22 > a.example.com:22] keys [jump-a::ssh-ed25519=SHA256:anVtcC1h]',
      'forward jump-a: 10.0.0.5:22',
    ],
  },
  'chain-c': {
    'hops': [
      'forward jump-p: a.example.com:22',
      'client jump-a: ajump over [direct 10.9.0.1:22 > a.example.com:22] keys [jump-a::ssh-ed25519=SHA256:anVtcC1h]',
      'forward jump-a: 10.0.0.6:22',
    ],
    'primaryDown': [
      'forward jump-p: a.example.com:22',
      'client jump-a: ajump over [direct 10.9.0.1:22 > a.example.com:22] keys [jump-a::ssh-ed25519=SHA256:anVtcC1h]',
      'forward jump-a: 10.0.0.6:22',
    ],
  },
};

/// Where the routes are meant to differ from the record: `bad-alter`'s
/// malformed alterUrl (`ops@[::1`) is dropped by the migration, so with its
/// ip down nothing is left to connect to.
const _decided = <String, Map<String, List<String>>>{
  'bad-alter': {
    'primaryDown': ['open bad-alter: direct 10.0.0.20:22', '= failed'],
  },
};

/// A recorded event as [_replay] says it: which names a host certificate
/// must carry is the dial layer's (PR 3), and an error's type the transport's.
String _comparable(String event) {
  if (event.startsWith('= failed') || event == '= net') return '= failed';
  if (event == '= answered' || event == '= unknown') return '= connected';
  final ca = event.indexOf(' ca ');
  return event.startsWith('client ') && ca > 0 ? event.substring(0, ca) : event;
}

/// The recorded [events] the routes perform: up to the Monitor's probe (the
/// client's, not a route's), without the malformed alterUrl the migration
/// drops.
List<String> _expected(List<Object?> events) => [
  for (final e in events.cast<String>().takeWhile((e) => e != '-- primary back'))
    if (!e.contains('[::1')) _comparable(e),
];

/// [spi]'s migrated routes dialled under [scenario] as #2107 dials them: in
/// order, one at a time; a hop that connected carries every later candidate
/// through it, one that failed excludes them; a proxy or Tailscale account
/// that refuses ends the dial. The network is [_Network]'s.
List<String> _replay(
  Spi spi,
  List<RouteCandidate> candidates,
  _Scenario scenario, {
  required bool monitor,
}) {
  final wanted = [
    for (final c in candidates)
      if (monitor
          ? c.destinationOrNull is MonitorNode
          : c.destinationOrNull is SshNode || c.destinationOrNull == null)
        c,
  ];
  if (wanted.isEmpty) {
    return [monitor ? 'not dialled over the Monitor' : 'not dialled over SSH'];
  }
  final events = <String>[];
  final network = _Network(spi, scenario);
  final known = Stores.setting.sshKnownHostFingerprints.get();
  final connected = <String, String>{};
  final failed = <String>{};
  final masterAbsent = <String>{};

  String owner(Node node) => node.ownerServerId ?? node.id;

  for (final c in wanted) {
    if (c.isPending) continue;
    if (c.destination case final MonitorNode dest) {
      final account = c.hops.whereType<TailscaleNode>().firstOrNull?.accountId;
      final through = account == null ? '' : ' through $account';
      events.add('connect ${dest.url.host}:${dest.url.port}$through');
      final primary = Uri.parse(spi.monitorHttp!.addr).host == dest.url.host;
      final answers = switch (scenario) {
        _Scenario.none || _Scenario.denied || _Scenario.hops => false,
        _Scenario.all || _Scenario.hopsPrimaryDown => true,
        _Scenario.primaryDown => !primary,
      };
      if (answers) return [...events, '= connected'];
      if (account != null && scenario == _Scenario.denied) break;
      continue;
    }

    // The stream [node] is reached over once its client is made, or a throw.
    String reach(SshNode node, {required bool hop}) {
      if (connected[node.id] case final over?) return over;
      if (failed.contains(node.id)) throw const _Excluded();
      final via = node.via == null
          ? null
          : c.chain.firstWhere((n) => n.id == node.via);
      final at = '${node.host}:${node.port}';
      Never unreachable() {
        if (hop) failed.add(node.id);
        throw const _Unreachable();
      }

      String open(String desc, String host, {bool refuses = false}) {
        events.add('open ${owner(node)}: $desc');
        if (network._answers(host, node.port)) return desc;
        if (refuses && scenario == _Scenario.denied) throw const _Refused();
        unreachable();
      }

      final over = switch (via) {
        null => open('direct $at', node.host),
        final ProxyNode p => open('proxy $at through ${p.id}', node.host, refuses: true),
        final TailscaleNode t => open('tailscale $at through ${t.accountId}', node.host, refuses: true),
        final CommandNode cmd => open('command $at through ${cmd.command}', node.host),
        final TailcatNode tc => open(
          'tailcat ${tc.address}:${node.port}${tc.derpMapUrl == null ? '' : ' through ${tc.derpMapUrl}'}',
          tc.address,
        ),
        final SshNode jump => () {
          if (jump.controlPath case final template?
              when !masterAbsent.contains(jump.id)) {
            events.add('master ${owner(jump)}: $at at $template');
            if (scenario != _Scenario.all && scenario != _Scenario.primaryDown) {
              masterAbsent.add(jump.id);
            } else if (network._answers(node.host, node.port)) {
              return 'master of ${owner(jump)} > $at';
            } else {
              throw const _Unreachable();
            }
          }
          final through = reach(jump, hop: true);
          events.add('forward ${owner(jump)}: $at');
          if (!network._answers(node.host, node.port)) unreachable();
          return '$through > $at';
        }(),
        final other => throw StateError('${other.kind} is not an SSH hop'),
      };
      final user = (c.credentialOf(node)! as route.SshCredential).user;
      final keys = [
        for (final MapEntry(:key, :value) in known.entries)
          if (splitHostKeyStorageKey(key) case (final id, final type)
              when id == node.id)
            '${owner(node)}::$type=$value',
      ];
      events.add('client ${owner(node)}: $user over [$over] keys $keys');
      if (hop) connected[node.id] = over;
      return over;
    }

    try {
      reach(c.destination as SshNode, hop: false);
      return [...events, '= connected'];
    } on _Refused {
      break;
    } on _Unreachable {
      continue;
    } on _Excluded {
      continue;
    }
  }
  return [...events, '= failed'];
}

final class _Unreachable implements Exception {
  const _Unreachable();
}

final class _Refused implements Exception {
  const _Refused();
}

final class _Excluded implements Exception {
  const _Excluded();
}

/// [spi] dialled under [scenario]: the events, then how it ended.
Future<List<String>> _dial(Spi spi, _Scenario scenario) async {
  if (spi.sshOn == null) return const ['not dialled over SSH'];
  final network = _Network(spi, scenario);
  SshDialHooks.current = network;
  try {
    final client = await genClient(
      spi,
      knownHostFingerprints: Stores.setting.sshKnownHostFingerprints.get(),
      hostCertAuthorities: const [],
      onHostKeyAccepted: (_, _) async {},
      onHostKeyPrompt: (_) async => false,
      timeout: const Duration(milliseconds: 50),
    );
    client.close();
    network.events.add('= connected');
  } catch (e) {
    network.events.add('= failed: ${e.runtimeType}');
  } finally {
    SshDialHooks.current = null;
  }
  return network.events;
}

/// [spi]'s agent asked for its capabilities under [scenario]: the connections
/// opened, then how it ended. A connection let through reaches [agentPort].
Future<List<String>> _dialMonitor(Spi spi, _Scenario scenario, int agentPort) async {
  final monitor = spi.monitorOn;
  if (monitor == null) return const ['not dialled over the Monitor'];
  final events = <String>[];
  MonitorDialHooks.current = _MonitorNetwork(monitor, scenario, agentPort, events);
  final accountId = monitor.tailscaleAccountId;
  final client = MonitorHttpClient(
    monitor,
    tailscaleAccount: accountId == null
        ? null
        : Stores.tailscaleAccount.fetchOne(accountId),
  );
  final network = MonitorDialHooks.current! as _MonitorNetwork;
  Future<void> ask() async {
    try {
      await client.capabilities();
      events.add('= answered');
    } on MonitorHttpErr catch (e) {
      events.add('= ${e.type.name}');
    } catch (e) {
      events.add('= failed: ${e.runtimeType}');
    }
  }

  try {
    await ask();
    if (scenario == _Scenario.primaryDown) {
      // The primary answers again: the next probe takes requests back to it.
      network.primaryBack = true;
      events.add('-- primary back');
      await client.probePrimary();
      await ask();
    }
  } finally {
    client.dispose();
    MonitorDialHooks.current = null;
  }
  return events;
}

/// The network a scenario describes for an agent's addresses.
final class _MonitorNetwork implements MonitorDialHooks {
  _MonitorNetwork(this.monitor, this.scenario, this.agentPort, this.events);

  final MonitorHttpCredential monitor;
  final _Scenario scenario;
  final int agentPort;
  final List<String> events;
  var primaryBack = false;

  @override
  Future<Socket> connect(MonitorDialAttempt a) async {
    final through = a.tailscaleAccountId == null
        ? ''
        : ' through ${a.tailscaleAccountId}';
    events.add('connect ${a.uri.host}:${a.uri.port}$through');
    final primary = Uri.parse(monitor.addr).host == a.uri.host;
    // Every address here is the case's own.
    final answers = switch (scenario) {
      _Scenario.none || _Scenario.denied || _Scenario.hops => false,
      _Scenario.all || _Scenario.hopsPrimaryDown => true,
      _Scenario.primaryDown => !primary || primaryBack,
    };
    if (answers) {
      return Socket.connect(InternetAddress.loopbackIPv4, agentPort);
    }
    if (a.tailscaleAccountId != null) {
      throw TailscaleErr(
        type: scenario == _Scenario.denied
            ? TailscaleErrType.authRequired
            : TailscaleErrType.dialFailed,
        message: 'unreachable',
      );
    }
    throw const SocketException('unreachable');
  }
}

/// The network a scenario describes, recording what is asked of it.
final class _Network implements SshDialHooks {
  _Network(this.target, this.scenario);

  final Spi target;
  final _Scenario scenario;
  final events = <String>[];

  /// The stream last handed out, which the next client is made on: a forward
  /// reaches `genClient` wrapped, and its wrapper says nothing of it.
  String? _stream;

  /// The server whose address [host]:[port] is: one, or the fixture is
  /// wrong.
  String _owner(String host, int port) {
    bool at(SshCredential ssh) {
      if ((ssh.ip == host || ssh.tailcatAddress == host) && ssh.port == port) {
        return true;
      }
      if (ssh.alterUrl == null) return false;
      final (h, _, p) = ssh.parseAlterUrl();
      return h == host && p == port;
    }

    final owners = <String>{
      for (final spi in Stores.server.fetch())
        if (spi.ssh case final ssh? when at(ssh)) spi.id,
    };
    if (owners.length != 1) {
      throw StateError('$host:$port belongs to $owners, not to one server');
    }
    return owners.single;
  }

  bool _answers(String host, int port) {
    final owner = _owner(host, port);
    return switch (scenario) {
      _Scenario.none || _Scenario.denied => false,
      _Scenario.all => true,
      _Scenario.hops => owner != target.id,
      _Scenario.primaryDown => !(owner == target.id && _primary(owner, host)),
      _Scenario.hopsPrimaryDown =>
        owner == target.id ||
            !_primary(owner, host) ||
            Stores.server.fetchOneRaw(owner)!.ssh!.alterUrl == null,
    };
  }

  /// Whether [host] is [server]'s own address, not its alterUrl's.
  bool _primary(String server, String host) {
    final ssh = Stores.server.fetchOneRaw(server)!.ssh!;
    return host == ssh.ip || host == ssh.tailcatAddress;
  }

  @override
  Future<SSHSocket> open(SshDialAttempt a) async {
    final through = a.through == null ? '' : ' through ${a.through}';
    final desc = '${a.via.name} ${a.host}:${a.port}$through';
    events.add('open ${a.server.id}: $desc');
    if (_answers(a.host, a.port)) return _Socket(_stream = desc);
    final denied = scenario == _Scenario.denied;
    // What each way in throws when it cannot connect, or (denied) refuses.
    throw switch (a.via) {
      SshDialVia.tailscale || SshDialVia.tailcat => TailscaleErr(
        type: denied && a.via == SshDialVia.tailscale
            ? TailscaleErrType.authRequired
            : TailscaleErrType.dialFailed,
        message: 'unreachable',
      ),
      SshDialVia.proxy when denied => SSHErr(
        type: SSHErrType.auth,
        message: 'proxy refused',
      ),
      _ => const SocketException('unreachable'),
    };
  }

  /// A master is running in `all` and `primaryDown`, and opens what answers:
  /// a stream it cannot open is the failover error it throws.
  @override
  Future<SSHSocket?> master(SshDialAttempt a) async {
    events.add('master ${a.server.id}: ${a.host}:${a.port} at ${a.through}');
    if (scenario != _Scenario.all && scenario != _Scenario.primaryDown) {
      return null;
    }
    if (_answers(a.host, a.port)) {
      return _Socket(_stream = 'master of ${a.server.id} > ${a.host}:${a.port}');
    }
    throw SSHErr(type: SSHErrType.connect, message: 'channel open failed', retryable: true);
  }

  @override
  Future<SSHClient> client(SshClientAttempt a) async {
    final over = _stream!;
    // In v53 (#2107), m052 remaps `sshKnownHostFingerprints` from
    // `serverId::keyType` to `nodeId::keyType`. Verify every presented key
    // belongs to a route node owned by `a.server` and normalize its prefix
    // back to `a.server.id` for direct comparison against the frozen v52
    // baseline.
    final routeNodeIds = {for (final r in a.server.routes) r.nodeId};
    final normalizedKeys = <String, String>{};
    for (final e in a.hostKeys.entries) {
      final (ownerId, keyType) = splitHostKeyStorageKey(e.key);
      if (ownerId == a.server.id || routeNodeIds.contains(ownerId)) {
        normalizedKeys['${a.server.id}::$keyType'] = e.value;
      } else {
        normalizedKeys[e.key] = e.value;
      }
    }
    final keys = [
      for (final e in normalizedKeys.entries) '${e.key}=${e.value}',
    ];
    final ca = a.certifiedAs?.join(' ') ?? 'none';
    events.add(
      'client ${a.server.id}: ${a.user} over [$over] keys $keys ca $ca',
    );
    return _Client(this, a.server.id, over);
  }

  Future<SSHForwardChannel> forward(_Client jump, String host, int port) async {
    events.add('forward ${jump.server}: $host:$port');
    if (_answers(host, port)) {
      return _Forward(_stream = '${jump.over} > $host:$port');
    }
    throw TimeoutException('unreachable');
  }
}

final class _Socket implements SSHSocket {
  _Socket(this.desc);

  final String desc;

  @override
  Future<void> get done => Future.value();

  @override
  void destroy() {}

  @override
  Future<void> close() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _Forward extends _Socket implements SSHForwardChannel {
  _Forward(super.desc);
}

final class _Client implements SSHClient {
  _Client(this.network, this.server, this.over);

  final _Network network;
  final String server;
  final String over;

  @override
  Future<void> get authenticated async {}

  @override
  Future<void> get done => Future.value();

  @override
  bool get isClosed => false;

  @override
  Future<SSHForwardChannel> forwardLocal(
    String remoteHost,
    int remotePort, {
    String localHost = 'localhost',
    int localPort = 0,
  }) => network.forward(this, remoteHost, remotePort);

  @override
  void close() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
