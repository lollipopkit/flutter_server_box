import 'package:fl_lib/fl_lib.dart' show ShortId;
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/route_graph.dart';
import 'package:server_box/data/model/server/custom.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/system.dart';
import 'package:server_box/data/model/server/wol_cfg.dart';
import 'package:server_box/data/store/stores.dart';

/// Pure route-backed server fixture bundle (zero legacy `Spi` connection
/// fields, zero Rust FFI dependency) (#2107).
typedef RouteServerFixture = ({
  Spi spi,
  List<Node> nodes,
  List<route.Credential> credentials,
});

extension RouteServerFixtureX on RouteServerFixture {
  Map<String, Node> get nodesById => {for (final n in nodes) n.id: n};

  Map<String, route.Credential> get credentialsById => {
    for (final c in credentials) c.id: c,
  };

  /// A self-contained snapshot of this fixture, dialled without any store.
  RouteGraph get graph => RouteGraph(
    serverId: spi.id,
    serverName: spi.name,
    routes: spi.routes,
    nodes: nodesById,
    credentials: credentialsById,
    tailscaleAccounts: const {},
    dialMode: spi.dialMode,
    sshUsage: spi.sshUsage,
  );

  /// Persists this fixture atomically into `Stores.server`, `Stores.node`, and
  /// `Stores.credential`, returning the pure route-backed [Spi].
  Spi save({bool strict = true}) {
    Stores.server.saveWithOwned(
      spi,
      credentials: credentials,
      nodes: nodes,
      strict: strict,
    );
    return spi;
  }
}

String _resolveServerId(String id) => id.isNotEmpty ? id : ShortId.generate();

/// Builds an in-memory route-backed SSH server fixture.
///
/// Uses pure-Dart deterministic IDs derived from [id] (no Rust FFI required).
RouteServerFixture sshServerFixture({
  required String name,
  String id = '',
  String host = '10.0.0.1',
  int port = 22,
  String user = 'root',
  String? pwd,
  String? keyId,
  List<String>? keyIds,
  String? keyPath,
  List<String>? identityFiles,
  String? identityAgent,
  bool forwardAgent = false,
  String? controlPath,
  bool legacyAlgorithms = false,
  String? proxyCommand,
  String? via,
  String? alterHost,
  int alterPort = 22,
  String? alterUser,
  SshUsage? sshUsage,
  bool enabled = true,
  DialMode? dialMode,
  List<String>? tags,
  bool autoConnect = true,
  ServerCustom? custom,
  WakeOnLanCfg? wolCfg,
  Map<String, String>? envs,
  SystemType? customSystemType,
  List<String>? disabledCmdTypes,
}) {
  final sid = _resolveServerId(id);
  final resolvedKeyIds = keyIds ?? (keyId == null ? const <String>[] : [keyId]);
  final resolvedIdentityFiles =
      identityFiles ?? (keyPath == null ? const <String>[] : [keyPath]);
  final credId = '$sid:ssh-cred';
  final nodeId = '$sid:ssh';
  final creds = <route.Credential>[
    route.SshCredential(
      id: credId,
      ownerServerId: sid,
      user: user,
      pwd: pwd,
      keyIds: resolvedKeyIds,
      identityFiles: resolvedIdentityFiles,
      identityAgent: identityAgent,
      forwardAgent: forwardAgent,
    ),
  ];
  final nodes = <Node>[];
  assert(
    via == null || proxyCommand == null || proxyCommand.trim().isEmpty,
    'Specify either via or proxyCommand, not both',
  );
  String? effectiveVia = via;
  if (effectiveVia == null &&
      proxyCommand != null &&
      proxyCommand.trim().isNotEmpty) {
    final cmdId = '$sid:cmd';
    nodes.add(
      CommandNode(
        id: cmdId,
        ownerServerId: sid,
        command: proxyCommand,
      ),
    );
    effectiveVia = cmdId;
  }
  nodes.add(
    SshNode(
      id: nodeId,
      ownerServerId: sid,
      host: host,
      port: port,
      credentialId: credId,
      via: effectiveVia,
      legacyAlgorithms: legacyAlgorithms,
      controlPath: controlPath,
    ),
  );
  final routes = <ServerRoute>[ServerRoute(nodeId: nodeId, enabled: enabled)];

  if (alterHost != null && alterHost.trim().isNotEmpty) {
    var altCredId = credId;
    if (alterUser != null && alterUser.isNotEmpty && alterUser != user) {
      altCredId = '$sid:ssh-cred-alt';
      creds.add(
        route.SshCredential(
          id: altCredId,
          ownerServerId: sid,
          user: alterUser,
          pwd: pwd,
          keyIds: resolvedKeyIds,
          identityFiles: resolvedIdentityFiles,
          identityAgent: identityAgent,
          forwardAgent: forwardAgent,
        ),
      );
    }
    final altNodeId = '$sid:ssh-alt';
    nodes.add(
      SshNode(
        id: altNodeId,
        ownerServerId: sid,
        host: alterHost,
        port: alterPort,
        credentialId: altCredId,
        via: effectiveVia,
        legacyAlgorithms: legacyAlgorithms,
        controlPath: controlPath,
      ),
    );
    routes.add(ServerRoute(nodeId: altNodeId, enabled: enabled));
  }

  final spi = Spi(
    id: sid,
    name: name,
    routes: routes,
    dialMode: dialMode,
    sshUsage: sshUsage,
    tags: tags,
    autoConnect: autoConnect,
    custom: custom,
    wolCfg: wolCfg,
    envs: envs,
    customSystemType: customSystemType,
    disabledCmdTypes: disabledCmdTypes,
  );
  return (spi: spi, nodes: nodes, credentials: creds);
}

/// Builds an in-memory route-backed Monitor HTTP server fixture.
RouteServerFixture monitorServerFixture({
  required String name,
  String id = '',
  String url = 'https://10.0.0.1:3770',
  String? fallbackUrl,
  String? pwd,
  String? certSha256,
  bool allowInsecure = false,
  String? via,
  bool enabled = true,
  DialMode? dialMode,
  List<String>? tags,
  bool autoConnect = true,
  ServerCustom? custom,
  WakeOnLanCfg? wolCfg,
  Map<String, String>? envs,
  SystemType? customSystemType,
  List<String>? disabledCmdTypes,
}) {
  final sid = _resolveServerId(id);
  final credId = '$sid:mon-cred';
  final nodeId = '$sid:mon';
  final creds = <route.Credential>[
    route.MonitorCredential(id: credId, ownerServerId: sid, pwd: pwd),
  ];
  final nodes = <Node>[
    MonitorNode(
      id: nodeId,
      ownerServerId: sid,
      url: Uri.parse(url),
      credentialId: credId,
      certSha256: certSha256,
      allowInsecure: allowInsecure,
      via: via,
    ),
  ];
  final routes = <ServerRoute>[ServerRoute(nodeId: nodeId, enabled: enabled)];
  if (fallbackUrl != null && fallbackUrl.trim().isNotEmpty) {
    final altId = '$sid:mon-alt';
    nodes.add(
      MonitorNode(
        id: altId,
        ownerServerId: sid,
        url: Uri.parse(fallbackUrl),
        credentialId: credId,
        certSha256: certSha256,
        allowInsecure: allowInsecure,
        via: via,
      ),
    );
    routes.add(ServerRoute(nodeId: altId, enabled: enabled));
  }
  final spi = Spi(
    id: sid,
    name: name,
    routes: routes,
    dialMode: dialMode,
    tags: tags,
    autoConnect: autoConnect,
    custom: custom,
    wolCfg: wolCfg,
    envs: envs,
    customSystemType: customSystemType,
    disabledCmdTypes: disabledCmdTypes,
  );
  return (spi: spi, nodes: nodes, credentials: creds);
}

/// Builds an in-memory route-backed local-host server fixture.
RouteServerFixture localServerFixture({
  required String name,
  String id = '',
  bool enabled = true,
  List<String>? tags,
  bool autoConnect = true,
  ServerCustom? custom,
  WakeOnLanCfg? wolCfg,
  Map<String, String>? envs,
  SystemType? customSystemType,
  List<String>? disabledCmdTypes,
}) {
  final sid = _resolveServerId(id);
  final nodeId = '$sid:local';
  final spi = Spi(
    id: sid,
    name: name,
    routes: [ServerRoute(nodeId: nodeId, enabled: enabled)],
    tags: tags,
    autoConnect: autoConnect,
    custom: custom,
    wolCfg: wolCfg,
    envs: envs,
    customSystemType: customSystemType,
    disabledCmdTypes: disabledCmdTypes,
  );
  return (
    spi: spi,
    nodes: [LocalNode(id: nodeId, ownerServerId: sid)],
    credentials: const <route.Credential>[],
  );
}

/// Builds an in-memory route-backed server with both SSH and Monitor routes.
RouteServerFixture dualServerFixture({
  required String name,
  String id = '',
  String host = '10.0.0.1',
  int port = 22,
  String user = 'root',
  String? sshPwd,
  String? keyId,
  List<String>? keyIds,
  String? sshVia,
  String monitorUrl = 'https://10.0.0.1:3770',
  String? fallbackMonitorUrl,
  String? monitorPwd,
  String? certSha256,
  bool allowInsecure = false,
  String? monitorVia,
  bool monitorFirst = false,
  bool sshEnabled = true,
  bool monitorEnabled = true,
  SshUsage? sshUsage,
  DialMode? dialMode,
  List<String>? tags,
  bool autoConnect = true,
  ServerCustom? custom,
  WakeOnLanCfg? wolCfg,
  Map<String, String>? envs,
  SystemType? customSystemType,
  List<String>? disabledCmdTypes,
}) {
  final sid = _resolveServerId(id);
  final ssh = sshServerFixture(
    id: sid,
    name: name,
    host: host,
    port: port,
    user: user,
    pwd: sshPwd,
    keyId: keyId,
    keyIds: keyIds,
    via: sshVia,
    enabled: sshEnabled,
  );
  final mon = monitorServerFixture(
    id: sid,
    name: name,
    url: monitorUrl,
    fallbackUrl: fallbackMonitorUrl,
    pwd: monitorPwd,
    certSha256: certSha256,
    allowInsecure: allowInsecure,
    via: monitorVia,
    enabled: monitorEnabled,
  );
  final routes = monitorFirst
      ? [...mon.spi.routes, ...ssh.spi.routes]
      : [...ssh.spi.routes, ...mon.spi.routes];
  final spi = Spi(
    id: sid,
    name: name,
    routes: routes,
    dialMode: dialMode,
    sshUsage: sshUsage,
    tags: tags,
    autoConnect: autoConnect,
    custom: custom,
    wolCfg: wolCfg,
    envs: envs,
    customSystemType: customSystemType,
    disabledCmdTypes: disabledCmdTypes,
  );
  return (
    spi: spi,
    nodes: [...ssh.nodes, ...mon.nodes],
    credentials: [...ssh.credentials, ...mon.credentials],
  );
}

/// Persists a route-backed SSH server into `Stores` and returns its [Spi].
Spi seedSshServer({
  required String name,
  String id = '',
  String host = '10.0.0.1',
  int port = 22,
  String user = 'root',
  String? pwd,
  String? keyId,
  List<String>? keyIds,
  String? keyPath,
  List<String>? identityFiles,
  String? identityAgent,
  bool forwardAgent = false,
  String? controlPath,
  bool legacyAlgorithms = false,
  String? proxyCommand,
  String? via,
  String? alterHost,
  int alterPort = 22,
  String? alterUser,
  SshUsage? sshUsage,
  bool enabled = true,
  DialMode? dialMode,
  List<String>? tags,
  bool autoConnect = true,
  ServerCustom? custom,
  WakeOnLanCfg? wolCfg,
  Map<String, String>? envs,
  SystemType? customSystemType,
  List<String>? disabledCmdTypes,
  bool strict = true,
}) => sshServerFixture(
  name: name,
  id: id,
  host: host,
  port: port,
  user: user,
  pwd: pwd,
  keyId: keyId,
  keyIds: keyIds,
  keyPath: keyPath,
  identityFiles: identityFiles,
  identityAgent: identityAgent,
  forwardAgent: forwardAgent,
  controlPath: controlPath,
  legacyAlgorithms: legacyAlgorithms,
  proxyCommand: proxyCommand,
  via: via,
  alterHost: alterHost,
  alterPort: alterPort,
  alterUser: alterUser,
  sshUsage: sshUsage,
  enabled: enabled,
  dialMode: dialMode,
  tags: tags,
  autoConnect: autoConnect,
  custom: custom,
  wolCfg: wolCfg,
  envs: envs,
  customSystemType: customSystemType,
  disabledCmdTypes: disabledCmdTypes,
).save(strict: strict);

/// Persists a route-backed Monitor server into `Stores` and returns its [Spi].
Spi seedMonitorServer({
  required String name,
  String id = '',
  String url = 'https://10.0.0.1:3770',
  String? fallbackUrl,
  String? pwd,
  String? certSha256,
  bool allowInsecure = false,
  String? via,
  bool enabled = true,
  DialMode? dialMode,
  List<String>? tags,
  bool autoConnect = true,
  ServerCustom? custom,
  WakeOnLanCfg? wolCfg,
  Map<String, String>? envs,
  SystemType? customSystemType,
  List<String>? disabledCmdTypes,
  bool strict = true,
}) => monitorServerFixture(
  name: name,
  id: id,
  url: url,
  fallbackUrl: fallbackUrl,
  pwd: pwd,
  certSha256: certSha256,
  allowInsecure: allowInsecure,
  via: via,
  enabled: enabled,
  dialMode: dialMode,
  tags: tags,
  autoConnect: autoConnect,
  custom: custom,
  wolCfg: wolCfg,
  envs: envs,
  customSystemType: customSystemType,
  disabledCmdTypes: disabledCmdTypes,
).save(strict: strict);

/// Persists a route-backed local server into `Stores` and returns its [Spi].
Spi seedLocalServer({
  required String name,
  String id = '',
  bool enabled = true,
  List<String>? tags,
  bool autoConnect = true,
  ServerCustom? custom,
  WakeOnLanCfg? wolCfg,
  Map<String, String>? envs,
  SystemType? customSystemType,
  List<String>? disabledCmdTypes,
  bool strict = true,
}) => localServerFixture(
  name: name,
  id: id,
  enabled: enabled,
  tags: tags,
  autoConnect: autoConnect,
  custom: custom,
  wolCfg: wolCfg,
  envs: envs,
  customSystemType: customSystemType,
  disabledCmdTypes: disabledCmdTypes,
).save(strict: strict);

/// Persists a route-backed dual (SSH + Monitor) server into `Stores`.
Spi seedDualServer({
  required String name,
  String id = '',
  String host = '10.0.0.1',
  int port = 22,
  String user = 'root',
  String? sshPwd,
  String? keyId,
  List<String>? keyIds,
  String? sshVia,
  String monitorUrl = 'https://10.0.0.1:3770',
  String? fallbackMonitorUrl,
  String? monitorPwd,
  String? certSha256,
  bool allowInsecure = false,
  String? monitorVia,
  bool monitorFirst = false,
  bool sshEnabled = true,
  bool monitorEnabled = true,
  SshUsage? sshUsage,
  DialMode? dialMode,
  List<String>? tags,
  bool autoConnect = true,
  ServerCustom? custom,
  WakeOnLanCfg? wolCfg,
  Map<String, String>? envs,
  SystemType? customSystemType,
  List<String>? disabledCmdTypes,
  bool strict = true,
}) => dualServerFixture(
  name: name,
  id: id,
  host: host,
  port: port,
  user: user,
  sshPwd: sshPwd,
  keyId: keyId,
  keyIds: keyIds,
  sshVia: sshVia,
  monitorUrl: monitorUrl,
  fallbackMonitorUrl: fallbackMonitorUrl,
  monitorPwd: monitorPwd,
  certSha256: certSha256,
  allowInsecure: allowInsecure,
  monitorVia: monitorVia,
  monitorFirst: monitorFirst,
  sshEnabled: sshEnabled,
  monitorEnabled: monitorEnabled,
  sshUsage: sshUsage,
  dialMode: dialMode,
  tags: tags,
  autoConnect: autoConnect,
  custom: custom,
  wolCfg: wolCfg,
  envs: envs,
  customSystemType: customSystemType,
  disabledCmdTypes: disabledCmdTypes,
).save(strict: strict);

/// A direct `MonitorNode` for the agent at [url], for a test that talks to an
/// agent through one `MonitorHttpClient`.
MonitorNode monitorNodeAt(
  String url, {
  String id = 'agent',
  String? certSha256,
  bool allowInsecure = false,
}) => MonitorNode(
  id: id,
  url: Uri.parse(url),
  credentialId: '$id-cred',
  certSha256: certSha256,
  allowInsecure: allowInsecure,
);
