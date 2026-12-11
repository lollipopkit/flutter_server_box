import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:fl_pi_llm/fl_pi_llm.dart' show LlmPermissionMode;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:server_box/core/monitor/http.dart';
import 'package:server_box/core/route/route_dial_service.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/route_graph.dart';
import 'package:server_box/data/model/server/monitor/agent_endpoint.dart';
import 'package:server_box/data/model/server/monitor/monitor_agent.dart';
import 'package:server_box/data/model/server/monitor/monitor_capabilities.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/provider/ai/agent_scope.dart';
import 'package:server_box/data/provider/app_container.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/single.dart';

/// A task of a monitor agent: which server, which task.
typedef RemoteTaskRef = ({String serverId, String flowId});

/// The Agent mode tasks of every server whose monitor agent runs them for
/// this account, listed in the Agent's history beside the device's own
/// chats.
///
/// They stay on their machines: what is here is the agent's list as it last
/// said, kept current by its event stream while something follows it
/// ([follow]). Each server gets one client and one stream, shared by the
/// list and an open task ([events]).
abstract final class RemoteAgentTasks {
  /// Per server id, its tasks, newest first.
  static final tasks = ValueNotifier<Map<String, List<MonitorAgentFlow>>>(const {});

  /// The task shown in the Agent's conversation pane, instead of a chat of
  /// this device. Exclusive with `AgentChats.of(null)`: picking one clears
  /// the other.
  static final selected = ValueNotifier<RemoteTaskRef?>(null);
  static RemoteTaskRef? _selectedForEndpoints;
  static Set<String>? _selectedAgentEndpoints;

  /// Returns the Monitor agent endpoint identities explicitly captured when
  /// [ref] was selected (e.g. from a search result row), or null.
  static Set<String>? selectedAgentEndpointsFor(RemoteTaskRef ref) =>
      _selectedForEndpoints == ref ? _selectedAgentEndpoints : null;

  /// Where a new conversation is made: null for this device, else the id of
  /// a server whose agent runs it as a task. Kept while the app runs.
  static final newOn = ValueNotifier<String?>(null);

  /// Per server id, the permission mode a new task runs in unless another is
  /// picked, and whether `bypass` may be, as its list last said.
  static final modes = ValueNotifier<Map<String, ({LlmPermissionMode defaultMode, bool bypassAllowed})>>(const {});

  /// Server [serverId]'s new tasks now start in [mode].
  static void setDefaultMode(String serverId, LlmPermissionMode mode) {
    final m = modes.value[serverId];
    if (m == null) return;
    modes.value = {...modes.value, serverId: (defaultMode: mode, bypassAllowed: m.bypassAllowed)};
  }

  /// Per server id, why its list could not be read, for the history to say.
  static final errors = ValueNotifier<Map<String, String>>(const {});

  /// Per server id, the cursor of the page after what [tasks] holds; absent
  /// once the list is whole.
  static final more = ValueNotifier<Map<String, String>>(const {});

  /// Servers whose first page is being read: nothing of theirs is listed yet.
  static final loading = ValueNotifier<Set<String>>(const {});

  /// Per-server token of the latest in-flight `_load`, so an older request's
  /// `finally` never clears a replacement request's loading indicator.
  static final _loadTokens = <String, Object>{};

  /// Servers whose next page is being read.
  static final _loadingMore = <String>{};

  /// Tasks read per page.
  static const pageSize = 50;

  /// Per-server endpoint identities of the agent that supplied the currently
  /// cached [tasks] list, used to bind task-scoped replies/actions even across
  /// full link replacements.
  static final _tasksAgentEndpoints = <String, Set<String>>{};

  static final _links = <String, _Link>{};
  static int _followers = 0;
  static ProviderSubscription<ServersState>? _serversSub;
  static final _serverSubs = <String, ProviderSubscription<bool>>{};

  /// Servers whose agent offers Agent mode to this account: their id and
  /// name, in the order the server list has them.
  static List<({String id, String name})> servers() {
    final container = AppContainer.maybeContainer;
    if (container == null) return const [];
    final all = container.read(serversProvider);
    return [
      for (final id in all.serverOrder)
        if (all.servers[id] case final spi?
            when SpiRouteQuery.hasEnabledKind(spi, NodeKind.monitor) &&
                _offers(container.read(serverProvider(id))))
          (id: id, name: spi.name),
    ];
  }

  static bool _offers(ServerState s) {
    final caps = s.agentCapabilities;
    return caps != null && caps.features.contains(MonitorFeature.agentMode) && caps.access.ok;
  }

  /// Canonical set of normalized endpoint identities for the Monitor agent
  /// behind [node] on [spi].
  ///
  /// Nodes forming a recognized legacy direct primary/fallback pair share their
  /// combined URL set so failing over between the pair's LAN and WAN URLs (or
  /// dropping `fallbackAddr`) stays on the same agent, while editing both URLs
  /// to a different agent produces a disjoint set and resets cached state.
  /// Independent Monitor nodes scope non-direct URLs with their upstream `via`
  /// routing path so two agents sharing a loopback URL over different SSH hops
  /// never collide.
  static Set<String> _agentEndpointsForNode(
    Spi spi,
    MonitorNode node, {
    RouteGraph? graph,
  }) {
    final equivIds = SpiRouteQuery.equivalentMonitorAgentNodeIds(
      spi,
      node.id,
      graph: graph,
    );
    final urls = <String>{};
    if (equivIds.length > 1) {
      final nodes = graph != null
          ? [
              for (final r in graph.routes)
                if (r.enabled && graph.nodes[r.nodeId] is MonitorNode)
                  graph.nodes[r.nodeId]! as MonitorNode,
            ]
          : SpiRouteQuery.enabledMonitorNodesOf(spi);
      for (final candidate in nodes) {
        if (!equivIds.contains(candidate.id)) continue;
        final url = normalizeAgentEndpoint(candidate.url.toString());
        if (url.isNotEmpty) urls.add('url:$url');
      }
    }
    final selfUrl = normalizeAgentEndpoint(node.url.toString());
    final viaKey = RouteDialService.monitorViaRoutingKeyFor(
      spi,
      node,
      graph: graph,
    );
    if (selfUrl.isNotEmpty) {
      urls.add(viaKey == null ? 'url:$selfUrl' : 'via:$viaKey|url:$selfUrl');
    }
    if (urls.isEmpty) {
      urls.add(viaKey == null ? 'node:${node.id}' : 'via:$viaKey|node:${node.id}');
    }
    return urls;
  }

  static Set<String> _monitorIdentityKeys(Spi spi) {
    final keys = <String>{};
    for (final node in SpiRouteQuery.enabledMonitorNodesOf(spi)) {
      keys.addAll(_agentEndpointsForNode(spi, node));
    }
    if (keys.isEmpty) {
      final legacy = spi.monitorOn;
      if (legacy != null) {
        final addr = normalizeAgentEndpoint(legacy.addr);
        if (addr.isNotEmpty) keys.add('url:$addr');
        final fb = legacy.fallbackAddr;
        if (fb != null) {
          final normFb = normalizeAgentEndpoint(fb);
          if (normFb.isNotEmpty) keys.add('url:$normFb');
        }
      }
    }
    return keys;
  }

  static _Link? _link(String serverId) {
    final spi = AppContainer.maybeContainer?.read(serversProvider).servers[serverId];
    if (spi == null || !SpiRouteQuery.hasEnabledKind(spi, NodeKind.monitor)) {
      _drop(serverId);
      return null;
    }
    final digest = RouteDialService.monitorConfigDigest(spi);
    final nextKeys = _monitorIdentityKeys(spi);
    final link = _links[serverId];
    if (link != null) {
      if (link.digest == digest) return link;
      // Preserve UI selection, cached tasks, and live event subscribers only
      // when the actual responding agent (if known) still shares a URL with the
      // updated routes — never merely because some other fallback URL overlaps.
      final activeEndpoints = link.respondingAgentEndpoints;
      final sameAgent = activeEndpoints != null
          ? activeEndpoints.any(nextKeys.contains)
          : link.identityKeys.any(nextKeys.contains);
      if (sameAgent) {
        link.rebind(spi, digest, nextKeys);
        return link;
      }
      _drop(serverId);
    }
    return _links[serverId] = _Link(serverId, spi, digest, nextKeys);
  }

  /// Clears cached task list, pagination cursor, modes, errors, and selection
  /// for [serverId] without closing its active [_Link] (used when a live link
  /// switches to a different responding Monitor agent).
  static void _clearCachedState(String serverId) {
    _loadTokens.remove(serverId);
    _tasksAgentEndpoints.remove(serverId);
    if (loading.value.contains(serverId)) {
      loading.value = {...loading.value}..remove(serverId);
    }
    if (tasks.value.containsKey(serverId)) {
      tasks.value = {...tasks.value}..remove(serverId);
    }
    if (more.value.containsKey(serverId)) {
      more.value = {...more.value}..remove(serverId);
    }
    if (modes.value.containsKey(serverId)) {
      modes.value = {...modes.value}..remove(serverId);
    }
    if (errors.value.containsKey(serverId)) {
      errors.value = {...errors.value}..remove(serverId);
    }
    if (selected.value?.serverId == serverId) {
      _selectedForEndpoints = null;
      _selectedAgentEndpoints = null;
      selected.value = null;
    }
  }

  /// Normalized endpoint identities of the Monitor agent currently associated
  /// with [serverId]'s open tasks, or null if no agent has answered yet.
  static Set<String>? agentEndpointsOf(String serverId) {
    final eps =
        _links[serverId]?.respondingAgentEndpoints ??
        _tasksAgentEndpoints[serverId];
    return eps == null ? null : Set<String>.unmodifiable(eps);
  }

  /// Whether [serverId] currently has an enabled Monitor route configured.
  static bool hasServer(String serverId) => _link(serverId) != null;

  /// Runs [action] against server [serverId]'s pooled route Monitor client,
  /// or returns null when [serverId] has no enabled Monitor route or when the
  /// lease switched to a different independent Monitor agent before running
  /// [action] (preventing stale task IDs or answers from hitting the wrong
  /// agent).
  ///
  /// When [expectedAgentEndpoints] is supplied, the call is bound to that
  /// specific agent identity even if `_link` replaced the server's link after
  /// an in-place route edit.
  static Future<T?> run<T>(
    String serverId,
    Future<T> Function(MonitorHttpClient client) action, {
    Set<String>? expectedAgentEndpoints,
    void Function(Set<String> endpoints)? onAgentEndpoints,
    bool throwOnAgentSwitch = false,
  }) async {
    final link = _link(serverId);
    if (link == null) return null;
    if (expectedAgentEndpoints != null) {
      final known = link.respondingAgentEndpoints ?? link.identityKeys;
      if (!known.any(expectedAgentEndpoints.contains)) {
        if (throwOnAgentSwitch) throw const RemoteAgentSwitchedException();
        return null;
      }
    }
    try {
      return await link.run(
        action,
        abortOnAgentSwitch: true,
        expectedAgentEndpoints: expectedAgentEndpoints,
        onAgentEndpoints: onAgentEndpoints,
      );
    } on RemoteAgentSwitchedException {
      if (identical(_links[serverId], link) && link.isRunning) {
        unawaited(_load(serverId));
      }
      if (throwOnAgentSwitch) rethrow;
      return null;
    }
  }

  /// Server [serverId]'s events while it is followed: `flow`, `removed`,
  /// `pending`, `output`, `event`, `resync`.
  static Stream<MonitorAgentEvent> events(String serverId) {
    final link = _link(serverId);
    return link?.events.stream ?? const Stream.empty();
  }

  /// Keeps the lists current until the matching [unfollow]: what the history
  /// does while it is on screen.
  static void follow() {
    if (_followers++ > 0) return;
    final container = AppContainer.maybeContainer;
    if (container == null) return;
    _serversSub = container.listen(serversProvider, (_, _) => _sync(), fireImmediately: false);
    _sync();
  }

  static void unfollow() {
    if (--_followers > 0) return;
    _followers = 0;
    _serversSub?.close();
    _serversSub = null;
    for (final s in _serverSubs.values) {
      s.close();
    }
    _serverSubs.clear();
    for (final l in _links.values) {
      l.stop();
    }
  }

  /// Reads every list again.
  static Future<void> refresh() => Future.wait([for (final s in servers()) _load(s.id)]);

  /// Follows the servers that offer Agent mode now, and forgets the rest.
  static void _sync() {
    final container = AppContainer.maybeContainer;
    if (container == null) return;
    // A server's capabilities arrive with its first poll, after it is listed.
    for (final id in container.read(serversProvider).servers.keys) {
      _serverSubs[id] ??= container.listen(
        serverProvider(id).select((s) => _offers(s)),
        (_, _) => _sync(),
      );
    }
    final offering = {for (final s in servers()) s.id};
    for (final id in [..._serverSubs.keys]) {
      if (!container.read(serversProvider).servers.containsKey(id)) _serverSubs.remove(id)?.close();
    }
    for (final id in [...tasks.value.keys, ..._links.keys]) {
      if (!offering.contains(id)) _drop(id);
    }
    for (final id in offering) {
      if (_link(id) case final link?) {
        link.start();
        if (!tasks.value.containsKey(id)) unawaited(_load(id));
      }
    }
  }

  /// Reads server [serverId]'s newest page. What was read before it stays:
  /// a page further down is still where the list left off.
  static Future<void> _load(String serverId) async {
    final link = _link(serverId);
    if (link == null) return;
    final expectedDigest = link.digest;
    final initialAgentGen = link.agentGen;
    int? leaseAgentGen;
    Set<String>? leaseEndpoints;
    final token = Object();
    _loadTokens[serverId] = token;
    final first = !tasks.value.containsKey(serverId);
    if (first) loading.value = {...loading.value, serverId};
    try {
      final page = await link.run(
        (c) => c.agentFlows(limit: pageSize),
        onAgentEndpoints: (eps) => leaseEndpoints = eps,
        onLeaseRecorded: (switched) {
          leaseAgentGen = link.agentGen;
          if (switched && identical(_links[serverId], link)) {
            _loadTokens.putIfAbsent(serverId, () => token);
            if (!tasks.value.containsKey(serverId)) {
              loading.value = {...loading.value, serverId};
            }
          }
        },
      );
      if (!identical(_links[serverId], link) ||
          link.digest != expectedDigest ||
          link.agentGen != leaseAgentGen ||
          !identical(_loadTokens[serverId], token)) {
        return;
      }
      if (leaseEndpoints != null) {
        _tasksAgentEndpoints[serverId] = leaseEndpoints!;
      }
      final had = tasks.value[serverId];
      final fresh = {for (final f in page.flows) f.id};
      final kept = [...page.flows, ...?had?.where((f) => !fresh.contains(f.id))]
        ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      tasks.value = {...tasks.value, serverId: kept};
      modes.value = {...modes.value, serverId: (defaultMode: page.defaultMode, bypassAllowed: page.bypassAllowed)};
      // Further than one page already read: the cursor of the furthest read.
      if (had == null || !more.value.containsKey(serverId) && had.length <= page.flows.length) {
        more.value = {...more.value}..remove(serverId);
        if (page.next case final n?) more.value = {...more.value, serverId: n};
      }
      if (errors.value.containsKey(serverId)) errors.value = {...errors.value}..remove(serverId);
      if (loading.value.contains(serverId)) loading.value = {...loading.value}..remove(serverId);
    } catch (e) {
      Loggers.app.warning('Agent tasks of $serverId', e);
      if (identical(_links[serverId], link) &&
          link.digest == expectedDigest &&
          link.agentGen == (leaseAgentGen ?? initialAgentGen) &&
          identical(_loadTokens[serverId], token)) {
        errors.value = {...errors.value, serverId: '$e'};
      }
    } finally {
      if (identical(_loadTokens[serverId], token)) {
        _loadTokens.remove(serverId);
        if (loading.value.contains(serverId)) {
          loading.value = {...loading.value}..remove(serverId);
        }
      }
    }
  }

  /// Reads server [serverId]'s next page, if it has one and is not reading
  /// it already.
  static Future<void> loadMore(String serverId) async {
    final cursor = more.value[serverId];
    final link = _link(serverId);
    if (cursor == null || link == null || !_loadingMore.add(serverId)) return;
    final expectedDigest = link.digest;
    final expectedAgentGen = link.agentGen;
    try {
      final page = await link.run(
        (c) => c.agentFlows(limit: pageSize, before: cursor),
        abortOnAgentSwitch: true,
      );
      if (!identical(_links[serverId], link) ||
          link.digest != expectedDigest ||
          link.agentGen != expectedAgentGen) {
        return;
      }
      final had = tasks.value[serverId] ?? const <MonitorAgentFlow>[];
      final known = {for (final f in had) f.id};
      tasks.value = {
        ...tasks.value,
        serverId: [...had, ...page.flows.where((f) => !known.contains(f.id))]
          ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt)),
      };
      more.value = {...more.value}..remove(serverId);
      if (page.next case final n?) more.value = {...more.value, serverId: n};
    } on RemoteAgentSwitchedException {
      if (identical(_links[serverId], link) && link.isRunning) {
        unawaited(_load(serverId));
      }
    } catch (e) {
      Loggers.app.warning('More agent tasks of $serverId', e);
    } finally {
      _loadingMore.remove(serverId);
    }
  }

  static bool loadingMore(String serverId) => _loadingMore.contains(serverId);

  /// Tasks whose title or last line has [needle], per server, as each agent
  /// finds them: the whole list, not only the pages read.
  /// Searches every server's remote tasks and returns each server's matching
  /// flows paired with the answering Monitor agent's endpoint identities.
  static Future<
    Map<
      String,
      ({List<MonitorAgentFlow> flows, Set<String>? agentEndpoints})
    >
  >
  searchWithAgents(String needle) async {
    final out =
        <
          String,
          ({List<MonitorAgentFlow> flows, Set<String>? agentEndpoints})
        >{};
    Future<void> one(String id, _Link link) async {
      try {
        Set<String>? answeredEndpoints;
        final page = await link.run(
          (c) => c.agentFlows(limit: pageSize, query: needle),
          onAgentEndpoints: (eps) => answeredEndpoints = eps,
        );
        if (answeredEndpoints != null) {
          out[id] = (flows: page.flows, agentEndpoints: answeredEndpoints);
        }
      } catch (e) {
        Loggers.app.warning('Agent task search on $id', e);
      }
    }

    await Future.wait([
      for (final s in servers())
        if (_link(s.id) case final link?) one(s.id, link),
    ]);
    return out;
  }

  static Future<Map<String, List<MonitorAgentFlow>>> search(
    String needle,
  ) async {
    final found = await searchWithAgents(needle);
    return {for (final entry in found.entries) entry.key: entry.value.flows};
  }

  static void _onEvent(String serverId, MonitorAgentEvent e) {
    final list = [...?tasks.value[serverId]];
    switch (e) {
      case MonitorAgentFlowEvent(:final flow):
        list
          ..removeWhere((x) => x.id == flow.id)
          ..add(flow)
          ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
        tasks.value = {...tasks.value, serverId: list};
      case MonitorAgentRemovedEvent(:final id):
        list.removeWhere((x) => x.id == id);
        tasks.value = {...tasks.value, serverId: list};
        if (selected.value case (serverId: final s, flowId: final f) when s == serverId && f == id) {
          _selectedForEndpoints = null;
          _selectedAgentEndpoints = null;
          selected.value = null;
        }
      case MonitorAgentResyncEvent():
        unawaited(_load(serverId));
      case MonitorAgentPendingEvent() || MonitorAgentOutputEvent() || MonitorAgentPiEvent():
        break;
    }
  }

  static void _drop(String serverId) {
    _links.remove(serverId)?.close();
    _loadTokens.remove(serverId);
    _tasksAgentEndpoints.remove(serverId);
    if (loading.value.contains(serverId)) {
      loading.value = {...loading.value}..remove(serverId);
    }
    if (tasks.value.containsKey(serverId)) tasks.value = {...tasks.value}..remove(serverId);
    if (more.value.containsKey(serverId)) more.value = {...more.value}..remove(serverId);
    if (modes.value.containsKey(serverId)) modes.value = {...modes.value}..remove(serverId);
    // A server no longer listed has nothing to say why it is not.
    if (errors.value.containsKey(serverId)) errors.value = {...errors.value}..remove(serverId);
    if (selected.value?.serverId == serverId) {
      _selectedForEndpoints = null;
      _selectedAgentEndpoints = null;
      selected.value = null;
    }
  }

  /// Shows task [ref] in the Agent's pane, optionally carrying the Monitor
  /// [agentEndpoints] that supplied [ref] (for example from a search result
  /// row) so opening the task binds to that exact agent identity.
  static void select(RemoteTaskRef? ref, {Set<String>? agentEndpoints}) {
    if (ref != null) {
      AgentChats.onAppScopeSelected = () {
        _selectedForEndpoints = null;
        _selectedAgentEndpoints = null;
        selected.value = null;
      };
      _selectedForEndpoints = ref;
      _selectedAgentEndpoints = agentEndpoints == null
          ? null
          : Set<String>.unmodifiable(agentEndpoints);
    } else {
      _selectedForEndpoints = null;
      _selectedAgentEndpoints = null;
    }
    selected.value = ref;
  }

  @visibleForTesting
  static void reset() {
    for (final l in _links.values) {
      l.close();
    }
    _links.clear();
    _loadTokens.clear();
    _tasksAgentEndpoints.clear();
    _followers = 0;
    _serversSub?.close();
    _serversSub = null;
    for (final s in _serverSubs.values) {
      s.close();
    }
    _serverSubs.clear();
    _loadingMore.clear();
    newOn.value = null;
    tasks.value = const {};
    errors.value = const {};
    more.value = const {};
    modes.value = const {};
    loading.value = const {};
    _selectedForEndpoints = null;
    _selectedAgentEndpoints = null;
    selected.value = null;
    AgentChats.onAppScopeSelected = null;
  }
}

/// Raised when an agent-bound remote task action is rejected because the
/// server switched to a different Monitor agent before the request ran.
final class RemoteAgentSwitchedException implements Exception {
  const RemoteAgentSwitchedException();
}

/// One server's pooled route Monitor holder and its event stream, reconnected
/// while followed.
final class _Link {
  _Link(this.serverId, this.spi, this.digest, this.identityKeys);

  final String serverId;
  Spi spi;
  String digest;
  Set<String> identityKeys;
  Set<String>? _respondingAgentEndpoints;
  Set<String>? get respondingAgentEndpoints => _respondingAgentEndpoints;
  int _agentGen = 0;
  int get agentGen => _agentGen;
  late RouteMonitorHolder _holder = _createHolder(spi);

  static RouteMonitorHolder _createHolder(Spi spi) => RouteMonitorHolder(
    (cancel) => RouteDialService.acquireMonitor(spi, cancel: cancel),
  );

  final events = StreamController<MonitorAgentEvent>.broadcast();
  StreamSubscription<MonitorAgentEvent>? _sub;
  Timer? _retry;
  var _backoff = const Duration(seconds: 1);
  var _running = false;
  bool get isRunning => _running;
  var _connected = false;
  var _connectGen = 0;

  bool _recordRespondingLease(
    RouteMonitorLease lease, {
    bool fromConnect = false,
  }) {
    final nextEndpoints = RemoteAgentTasks._agentEndpointsForNode(
      spi,
      lease.destination,
      graph: lease.connection.dialedGraph,
    );
    final prevEndpoints = _respondingAgentEndpoints;
    _respondingAgentEndpoints = nextEndpoints;
    if (prevEndpoints != null && !prevEndpoints.any(nextEndpoints.contains)) {
      _agentGen++;
      RemoteAgentTasks._clearCachedState(serverId);
      final oldSub = _sub;
      _sub = null;
      if (oldSub != null) {
        unawaited(oldSub.cancel().catchError((_) {}));
      }
      if (!fromConnect) {
        _connectGen++;
        _retry?.cancel();
        _retry = null;
        if (_running) {
          _backoff = const Duration(seconds: 1);
          unawaited(_connect());
        }
      }
      return true;
    }
    return false;
  }

  /// Rebinds this link to updated route config [nextSpi]/[nextDigest] without
  /// closing [events] or dropping UI selection state.
  void rebind(Spi nextSpi, String nextDigest, Set<String> nextIdentityKeys) {
    final oldHolder = _holder;
    spi = nextSpi;
    digest = nextDigest;
    identityKeys = nextIdentityKeys;
    if (_respondingAgentEndpoints case final active?) {
      final narrowed = active.intersection(nextIdentityKeys);
      if (narrowed.isNotEmpty) _respondingAgentEndpoints = narrowed;
    }
    _holder = _createHolder(nextSpi);
    final wasRunning = _running;
    _connectGen++;
    _retry?.cancel();
    _retry = null;
    final sub = _sub;
    _sub = null;
    unawaited(() async {
      try {
        await sub?.cancel();
      } catch (e) {
        Loggers.app.fine('Agent events of $serverId closed during rebind', e);
      } finally {
        oldHolder.release();
      }
    }());
    if (wasRunning) {
      _backoff = const Duration(seconds: 1);
      unawaited(_connect());
      // If a first-page load had not yet populated `tasks`, rebinding invalidates
      // the in-flight load's digest so we must explicitly fetch a fresh page on
      // the new holder rather than waiting for `_connected` to become true.
      if (!RemoteAgentTasks.tasks.value.containsKey(serverId)) {
        unawaited(RemoteAgentTasks._load(serverId));
      }
    }
  }

  Future<T> run<T>(
    Future<T> Function(MonitorHttpClient client) action, {
    bool abortOnAgentSwitch = false,
    Set<String>? expectedAgentEndpoints,
    void Function(Set<String> endpoints)? onAgentEndpoints,
    void Function(bool switched)? onLeaseRecorded,
  }) {
    final holder = _holder;
    final expectedAgentGen = _agentGen;
    return holder.run(
      action,
      onLease: (lease) {
        if (!identical(holder, _holder)) {
          if (abortOnAgentSwitch || expectedAgentEndpoints != null) {
            throw const RemoteAgentSwitchedException();
          }
          if (onAgentEndpoints != null) {
            final leaseEndpoints = RemoteAgentTasks._agentEndpointsForNode(
              spi,
              lease.destination,
              graph: lease.connection.dialedGraph,
            );
            onAgentEndpoints(Set<String>.unmodifiable(leaseEndpoints));
          }
          return;
        }
        final switched = _recordRespondingLease(lease);
        final activeEndpoints = _respondingAgentEndpoints;
        if (expectedAgentEndpoints != null &&
            (activeEndpoints == null ||
                !activeEndpoints.any(expectedAgentEndpoints.contains))) {
          throw const RemoteAgentSwitchedException();
        }
        if (activeEndpoints != null) {
          onAgentEndpoints?.call(Set<String>.unmodifiable(activeEndpoints));
        }
        final genChanged = switched || _agentGen != expectedAgentGen;
        onLeaseRecorded?.call(genChanged);
        if (genChanged && abortOnAgentSwitch) {
          throw const RemoteAgentSwitchedException();
        }
      },
    );
  }

  void start() {
    if (_running) return;
    _running = true;
    unawaited(_connect());
  }

  Future<void> _connect() async {
    if (!_running) return;
    final gen = ++_connectGen;
    final RouteMonitorLease lease;
    try {
      lease = await _holder.current();
    } catch (e) {
      if (!_running || gen != _connectGen) return;
      Loggers.app.warning('Agent events dial of $serverId', e);
      _again();
      return;
    }
    if (!_running || gen != _connectGen) return;
    final switchedAgent = _recordRespondingLease(lease, fromConnect: true);
    _sub = lease.client.agentEvents().listen(
      (e) {
        if (!_running || gen != _connectGen) return;
        _backoff = const Duration(seconds: 1);
        RemoteAgentTasks._onEvent(serverId, e);
        events.add(e);
      },
      // An error ends the subscription without `onDone`: it reconnects too.
      onError: (Object e) {
        if (!_running || gen != _connectGen) return;
        Loggers.app.warning('Agent events of $serverId', e);
        if (RouteDialService.isMonitorTransportError(e)) lease.invalidate();
        _again();
      },
      onDone: () {
        if (!_running || gen != _connectGen) return;
        _again();
      },
      cancelOnError: true,
    );
    // Anything missed while down, after an agent switch, or when no initial
    // page load is currently in flight: read a fresh page after stream opens.
    if (_connected ||
        switchedAgent ||
        (!RemoteAgentTasks.tasks.value.containsKey(serverId) &&
            !RemoteAgentTasks._loadTokens.containsKey(serverId))) {
      unawaited(RemoteAgentTasks._load(serverId));
    }
    _connected = true;
  }

  void _again() {
    _sub = null;
    if (!_running) return;
    _retry = Timer(_backoff, () => unawaited(_connect()));
    final next = _backoff * 2;
    _backoff = next > const Duration(seconds: 30) ? const Duration(seconds: 30) : next;
  }

  void stop() => unawaited(_stop());

  Future<void> _stop() async {
    _running = false;
    _connectGen++;
    _retry?.cancel();
    final sub = _sub;
    _sub = null;
    try {
      await sub?.cancel();
    } catch (e) {
      // The request ends with the stream, and ending it closes the
      // connection: that is what was asked for, not a failure.
      Loggers.app.fine('Agent events of $serverId closed', e);
    }
  }

  /// [stop], and lets go of the route lease once the stream has let go of its
  /// response: released first, the client's forced close broke the response
  /// still being read, and that error had no listener left to go to.
  void close() => unawaited(_stop().whenComplete(_holder.release));
}
