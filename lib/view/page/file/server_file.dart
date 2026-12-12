import 'dart:async';
import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:fl_tty/fl_tty.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/local/files.dart';
import 'package:server_box/core/route/route_dial_service.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/utils/transport_failover.dart';
import 'package:server_box/data/file/backend/local.dart';
import 'package:server_box/data/file/backend/monitor.dart';
import 'package:server_box/data/file/file_preview.dart';
import 'package:server_box/data/file/transfer.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/file/file_backend.dart';
import 'package:server_box/data/model/file/file_ref.dart';
import 'package:server_box/data/model/route/node.dart' show NodeKind;
import 'package:server_box/data/model/route/route_graph.dart';
import 'package:server_box/data/model/server/capabilities.dart';
import 'package:server_box/data/model/server/monitor/monitor_access.dart';
import 'package:server_box/data/model/server/monitor/monitor_capabilities.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/system.dart';
import 'package:server_box/data/provider/file_transfer.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/view/page/file/file_browser.dart';
import 'package:server_box/view/page/file/file_edit.dart';
import 'package:server_box/view/page/file/send_to.dart';
import 'package:server_box/view/page/file/sftp.dart';
import 'package:server_box/view/page/file/show_transfers.dart';

export 'package:server_box/view/page/file/args.dart' show ServerFilePageArgs;

/// Whether a server's files come from its agent rather than over SFTP.
///
/// [ServerFilePage] builds the browser and `send_to` chooses the transfer ref
/// with the same rule, so browsing and queueing a transfer agree on which
/// filesystem is addressed.
///
/// The transport the user put first decides, unless [activeTransport] reports
/// that the status poller has already failed over to the agent. When only one
/// of the two can serve files at all there is nothing to order: the agent alone
/// answers with its file API, and SSH alone with SFTP.
///
/// [granted] rather than `ServerCapabilities.files`: the capabilities of a
/// both-transports server are the union, and SFTP is files, so that question
/// answers true for every such server whatever the agent allows. What is being
/// asked here is whether the *agent* can serve them.
bool serverFilesUseAgent(
  Spi spi,
  MonitorAccess? granted, {
  ServerTransport? activeTransport,
}) {
  if (!SpiRouteQuery.hasEnabledKind(spi, NodeKind.monitor) ||
      granted?.ok != true) {
    return false;
  }
  if (activeTransport == ServerTransport.monitorHttp) return true;
  if (activeTransport == ServerTransport.ssh &&
      SpiRouteQuery.hasEnabledKind(spi, NodeKind.ssh)) {
    return false;
  }
  return ServerCapabilities.filesViaAgent(spi);
}

enum _FileRoute { local, monitor, sftp, probing, unavailable }

typedef _FileResolution = ({
  _FileRoute route,
  int gen,
  bool allowSftpFallback,
  bool allowMonitorFallback,
});

/// Whether [error] indicates the Monitor transport itself cannot serve files
/// (unreachable, auth failure, access refused) rather than a path-level error
/// such as `forbidden` (which offers reachable root chips) or `notFound`.
bool _isMonitorTransportFailure(Object error) {
  if (isTransportFailoverBlocked(error)) return false;
  return switch (error) {
    MonitorHttpErr(:final type) => switch (type) {
      MonitorHttpErrType.net ||
      MonitorHttpErrType.loginFailed ||
      MonitorHttpErrType.auth ||
      MonitorHttpErrType.invalidResponse ||
      MonitorHttpErrType.notGranted ||
      MonitorHttpErrType.agentTooOld ||
      MonitorHttpErrType.clientTooOld ||
      MonitorHttpErrType.unknown => true,
      MonitorHttpErrType.certUnconfirmed ||
      MonitorHttpErrType.certChanged ||
      MonitorHttpErrType.cancelled ||
      MonitorHttpErrType.forbidden ||
      MonitorHttpErrType.reauth ||
      MonitorHttpErrType.conflict ||
      MonitorHttpErrType.modified ||
      MonitorHttpErrType.notFound ||
      MonitorHttpErrType.badRequest ||
      MonitorHttpErrType.sudoRefused ||
      MonitorHttpErrType.targetUnreachable ||
      MonitorHttpErrType.relayForbidden => false,
    },
    _ => false,
  };
}

/// Probes a monitor agent's capabilities for file browsing fallback.
typedef MonitorFileCapabilitiesProbe =
    Future<MonitorCapabilities> Function(Spi spi);

Future<MonitorCapabilities> _defaultProbeMonitorFileCapabilities(Spi spi) =>
    RouteDialService.probeMonitorCapabilities(spi);

/// A server's files, whichever way they are reached.
///
/// The one place that decides. Which transport carries the bytes is not a
/// distinction anybody browsing files should be shown — the terminal does not
/// show whether it reached sshd directly or through the agent's tunnel — so
/// the file tab opens *a server*, and this answers how, failing over across
/// both configured transports in the user's configured order.
class ServerFilePage extends ConsumerStatefulWidget {
  const ServerFilePage({
    super.key,
    required this.args,
    this.probeMonitorCapabilities,
  });

  final ServerFilePageArgs args;

  /// Injectable probe for tests; defaults to querying [RouteDialService.acquireMonitor].
  final MonitorFileCapabilitiesProbe? probeMonitorCapabilities;

  static const route = AppRouteArg<String, ServerFilePageArgs>(
    page: ServerFilePage.new,
    path: '/files/server',
  );

  static final _pickedNodeObservers = Expando<
      void Function(String? path, String? nodeId, String? routeSignature)
  >();

  /// Attaches [onNodeChanged] to [args] so directory-picker callers receive
  /// the exact directory path, Monitor route node ID, and chain signature of
  /// the displayed directory listing atomically.
  static ServerFilePageArgs observeMonitorNode(
    ServerFilePageArgs args,
    void Function(String? path, String? nodeId, String? routeSignature)
    onNodeChanged,
  ) {
    _pickedNodeObservers[args] = onNodeChanged;
    return args;
  }

  static void _notifyMonitorNode(
    ServerFilePageArgs args,
    String? path,
    String? nodeId, [
    String? routeSignature,
  ]) {
    _pickedNodeObservers[args]?.call(path, nodeId, routeSignature);
  }

  @override
  ConsumerState<ServerFilePage> createState() => _ServerFilePageState();
}

class _ServerFilePageState extends ConsumerState<ServerFilePage> {
  final _resolution = ValueNotifier<_FileResolution>((
    route: _FileRoute.probing,
    gen: 0,
    allowSftpFallback: false,
    allowMonitorFallback: false,
  ));
  int _resolveGen = 0;
  String? _lastRouteDigest;

  void _checkRouteChange(Spi? prev, Spi next) {
    final digest = fileEndpointRouteDigest(next);
    if (digest != _lastRouteDigest ||
        (prev != null && !sameFileEndpoint(prev, next))) {
      _lastRouteDigest = digest;
      _resolve();
    }
  }

  Spi get _currentSpi {
    try {
      return ref.read(serverProvider(widget.args.spi.id)).spi;
    } catch (_) {
      return widget.args.spi;
    }
  }

  ServerState? get _currentServer {
    try {
      return ref.read(serverProvider(widget.args.spi.id));
    } catch (_) {
      return null;
    }
  }

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  @override
  void dispose() {
    _resolveGen++;
    _resolution.dispose();
    super.dispose();
  }

  void _recordActiveTransport(
    Spi spi,
    ServerTransport transport, {
    bool primaryFailed = false,
  }) {
    if (!mounted) return;
    try {
      ref
          .read(serverProvider(spi.id).notifier)
          .recordActiveTransport(
            spi,
            transport,
            primaryFailed: primaryFailed,
          );
    } catch (_) {}
  }

  Future<({MonitorCapabilities? caps, Object? error})> _probeMonitor(
    Spi spi, {
    required int expectedGen,
    required String expectedDigest,
  }) async {
    final probe =
        widget.probeMonitorCapabilities ?? _defaultProbeMonitorFileCapabilities;
    try {
      final caps = await probe(spi);
      // Reject stale capability results before publishing to `serverProvider`
      // so an in-place route edit that started a newer probe is never
      // overwritten by the superseded agent's capabilities.
      if (mounted &&
          expectedGen == _resolveGen &&
          fileEndpointRouteDigest(_currentSpi) == expectedDigest) {
        try {
          ref
              .read(serverProvider(spi.id).notifier)
              .recordAgentCapabilities(spi, caps);
        } catch (_) {}
      }
      return (caps: caps, error: null);
    } catch (e, s) {
      Loggers.app.warning('Probe monitor files for ${spi.name} failed', e, s);
      return (caps: null, error: e);
    }
  }

  void _setResolution(
    _FileRoute route, {
    required int gen,
    bool allowSftpFallback = false,
    bool allowMonitorFallback = false,
  }) {
    // Clear any previously observed Monitor node on every new resolution so
    // directory-picker callers never pin to a stale node across transport
    // switches or in-place route edits.
    ServerFilePage._notifyMonitorNode(widget.args, null, null);
    _resolution.value = (
      route: route,
      gen: gen,
      allowSftpFallback: allowSftpFallback,
      allowMonitorFallback: allowMonitorFallback,
    );
    switch (route) {
      case _FileRoute.local:
        widget.args.onTransportChanged?.call(ServerTransport.local);
      case _FileRoute.monitor:
        widget.args.onTransportChanged?.call(ServerTransport.monitorHttp);
      case _FileRoute.sftp:
        widget.args.onTransportChanged?.call(ServerTransport.ssh);
      case _FileRoute.probing || _FileRoute.unavailable:
        break;
    }
  }

  void _resolve({bool forceLead = false}) {
    final gen = ++_resolveGen;
    final server = _currentServer;
    final spi = server?.spi ?? widget.args.spi;
    final expectedDigest = fileEndpointRouteDigest(spi);
    _lastRouteDigest = expectedDigest;
    final granted = server?.agentAccess;
    final activeTransport = server?.activeTransport;
    final caps =
        server?.capabilities ?? ServerCapabilities.ofSpi(spi, granted: granted);

    if (SpiRouteQuery.isLocalServer(spi)) {
      _setResolution(
        caps.files ? _FileRoute.local : _FileRoute.unavailable,
        gen: gen,
      );
      return;
    }

    final hasSsh = SpiRouteQuery.hasEnabledKind(spi, NodeKind.ssh);
    final hasMonitor = SpiRouteQuery.hasEnabledKind(spi, NodeKind.monitor);

    if (!hasMonitor) {
      _setResolution(
        hasSsh ? _FileRoute.sftp : _FileRoute.unavailable,
        gen: gen,
      );
      return;
    }

    if (!hasSsh) {
      if (!forceLead && granted?.ok == true) {
        _setResolution(_FileRoute.monitor, gen: gen);
        return;
      }
      _setResolution(_FileRoute.probing, gen: gen);
      unawaited(() async {
        final probed = await _probeMonitor(
          spi,
          expectedGen: gen,
          expectedDigest: expectedDigest,
        );
        if (!mounted ||
            gen != _resolveGen ||
            fileEndpointRouteDigest(_currentSpi) != expectedDigest) {
          return;
        }
        if (probed.error != null && isTransportFailoverBlocked(probed.error!)) {
          _setResolution(_FileRoute.monitor, gen: gen);
          return;
        }
        _setResolution(
          probed.caps?.access.ok == true
              ? _FileRoute.monitor
              : _FileRoute.unavailable,
          gen: gen,
        );
      }());
      return;
    }

    // Dual-transport server: follow active failover unless retrying from the
    // configured lead transport.
    final primaryIsMonitor =
        SpiRouteQuery.primaryTransportOf(spi) == ServerTransport.monitorHttp;
    final preferMonitor = forceLead
        ? primaryIsMonitor
        : activeTransport == ServerTransport.monitorHttp ||
              (activeTransport == null && primaryIsMonitor);

    if (preferMonitor) {
      if (!forceLead &&
          activeTransport == ServerTransport.monitorHttp &&
          granted?.ok == true) {
        _setResolution(
          _FileRoute.monitor,
          gen: gen,
          allowMonitorFallback: true,
        );
        return;
      }
      _setResolution(_FileRoute.probing, gen: gen);
      unawaited(() async {
        final probed = await _probeMonitor(
          spi,
          expectedGen: gen,
          expectedDigest: expectedDigest,
        );
        if (!mounted ||
            gen != _resolveGen ||
            fileEndpointRouteDigest(_currentSpi) != expectedDigest) {
          return;
        }
        if (probed.caps?.access.ok == true) {
          _recordActiveTransport(spi, ServerTransport.monitorHttp);
          _setResolution(
            _FileRoute.monitor,
            gen: gen,
            allowMonitorFallback: true,
          );
          return;
        }
        // Certificate errors and other failover-blocked errors must surface
        // inside the Monitor browser rather than silently moving to SSH.
        if (probed.error != null && isTransportFailoverBlocked(probed.error!)) {
          _setResolution(_FileRoute.monitor, gen: gen);
          return;
        }
        Loggers.app.info(
          'Files over monitorHttp for ${spi.name} unavailable, '
          'falling back to ssh',
        );
        _setResolution(_FileRoute.sftp, gen: gen);
      }());
      return;
    }

    _setResolution(_FileRoute.sftp, gen: gen, allowSftpFallback: true);
  }

  Future<bool> _fallbackSshToMonitor(int expectedGen, Object error) async {
    if (_resolveGen != expectedGen) return false;
    if (isTransportFailoverBlocked(error)) return false;
    final spi = _currentSpi;
    if (!SpiRouteQuery.hasEnabledKind(spi, NodeKind.monitor)) return false;
    Loggers.app.info(
      'Files over ssh for ${spi.name} failed, falling back to monitorHttp',
      error,
    );
    final expectedDigest = fileEndpointRouteDigest(spi);
    final probed = await _probeMonitor(
      spi,
      expectedGen: expectedGen,
      expectedDigest: expectedDigest,
    );
    if (!mounted ||
        _resolveGen != expectedGen ||
        fileEndpointRouteDigest(_currentSpi) != expectedDigest) {
      return false;
    }
    if (probed.caps?.access.ok == true) {
      _recordActiveTransport(
        spi,
        ServerTransport.monitorHttp,
        primaryFailed: true,
      );
      _setResolution(_FileRoute.monitor, gen: ++_resolveGen);
      return true;
    }
    return false;
  }

  void _fallbackMonitorToSsh(int expectedGen) {
    if (!mounted || _resolveGen != expectedGen) return;
    final spi = _currentSpi;
    if (!SpiRouteQuery.hasEnabledKind(spi, NodeKind.ssh)) return;
    Loggers.app.info(
      'Initial monitor file listing for ${spi.name} failed, '
      'falling back to ssh',
    );
    _setResolution(_FileRoute.sftp, gen: ++_resolveGen);
  }

  Widget _buildScaffold(Widget body) {
    if (widget.args.actionsSink != null) return Scaffold(body: body);
    return Scaffold(
      appBar: CustomAppBar(title: Text(_currentSpi.name)),
      body: body,
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(serverProvider(widget.args.spi.id).select((s) => s.spi), (
      prev,
      next,
    ) {
      _checkRouteChange(prev, next);
    });
    ref.listen(
      serversProvider.select(
        (s) => (spi: s.servers[widget.args.spi.id], rev: s.routeRevision),
      ),
      (prev, next) {
        final nextSpi = next.spi;
        if (nextSpi != null) {
          _checkRouteChange(prev?.spi, nextSpi);
        } else {
          _checkRouteChange(prev?.spi, _currentSpi);
        }
      },
    );

    return ListenBuilder(
      listenable: _resolution,
      builder: () {
        final res = _resolution.value;
        final spi = _currentSpi;
        final dualTransport =
            SpiRouteQuery.hasEnabledKind(spi, NodeKind.ssh) &&
            SpiRouteQuery.hasEnabledKind(spi, NodeKind.monitor);
        return switch (res.route) {
          _FileRoute.local => _LocalServerFilePage(args: widget.args),
          _FileRoute.monitor => _MonitorFilePage(
            key: ValueKey('monitor-${res.gen}'),
            args: widget.args,
            onInitialTransportFailure: res.allowMonitorFallback
                ? () => _fallbackMonitorToSsh(res.gen)
                : null,
          ),
          _FileRoute.sftp => SftpPage(
            key: ValueKey('sftp-${res.gen}'),
            args: widget.args,
            onOpenFailed: res.allowSftpFallback
                ? (err) => _fallbackSshToMonitor(res.gen, err)
                : null,
            onOpened: () => _recordActiveTransport(spi, ServerTransport.ssh),
            onRetry: dualTransport ? () => _resolve(forceLead: true) : null,
          ),
          _FileRoute.probing => _buildScaffold(UIs.centerLoading),
          _FileRoute.unavailable => _buildScaffold(
            PageIssueView(
              title: l10n.serverUnreachable,
              // Named rather than left as "no": the two ways in are a reachable
              // sshd and an agent with its file API switched on, and neither is
              // something the app can turn on from here.
              explain: l10n.serverFilesUnavailableTip,
              icon: Icons.folder_off_outlined,
              onRetry: () => _resolve(forceLead: true),
            ),
          ),
        };
      },
    );
  }
}

/// The files of a server that is this device (`Spi.local`).
///
/// [LocalFileBackend] over the whole filesystem, which is what separates it
/// from `LocalFilePage`: that one is the app's own files directory, where
/// downloads land and uploads are picked from. A server's file browser shows
/// the machine, so it opens at home and goes up to the root.
class _LocalServerFilePage extends StatelessWidget {
  const _LocalServerFilePage({required this.args});

  final ServerFilePageArgs args;

  /// `/`, or on Windows the drive holding home — `LocalFileBackend` takes
  /// forward slashes everywhere and has no view above the drive letters.
  static String get _root {
    final home = LocalShellBackend.homeDir;
    if (!isWindows || home == null) return '/';
    final drive = RegExp(r'^[A-Za-z]:').firstMatch(home)?.group(0);
    return drive == null ? '/' : '$drive/';
  }

  static String? get _home => LocalShellBackend.homeDir?.replaceAll(r'\', '/');

  @override
  Widget build(BuildContext context) {
    final spi = args.spi;
    final lastPath = Stores.setting.sftpOpenLastPath.fetch()
        ? Stores.history.sftpLastPath.fetch(spi.id)
        : null;
    return FileBrowserPage(
      args: FileBrowserArgs(
        backend: const LocalFileBackend(),
        root: _root,
        initialPath: args.initPath ?? lastPath ?? _home,
        homePath: _home,
        isPickDir: args.isSelect,
        actionsSink: args.actionsSink,
        onPathChanged: (path) {
          args.onPathChanged?.call(path);
          if (Stores.setting.sftpOpenLastPath.fetch()) {
            Stores.history.sftpLastPath.put(spi.id, path);
          }
        },
        extraActions: (_) => [transfersBarAction(context)],
        // This device's files are this device's, whichever page lists them:
        // a transfer from here needs no server to reach them.
        refOf: LocalFileRef.new,
        onOpenFile: (handle, entry, path) =>
            _open(context, handle, entry, path, forceEditor: false),
        entryActions: (handle, entry, path) => [
          if (!entry.isDir)
            ContextMenuAction(
              icon: Icons.edit,
              text: libL10n.edit,
              onTap: () =>
                  _open(context, handle, entry, path, forceEditor: true),
            ),
        ],
      ),
    );
  }

  /// In place: the file is already on this device.
  static Future<void> _open(
    BuildContext context,
    FileBrowserHandle handle,
    FileEntry entry,
    String path, {
    required bool forceEditor,
  }) async {
    final resolved = await resolveRegularFile(
      const LocalFileBackend(),
      entry,
      path,
    );
    if (resolved == null || !context.mounted) return;
    final native = LocalFileBackend.nativePath(path);
    await openLocalPreviewOrEditor(
      context,
      nativePath: native,
      title: entry.name,
      modified: resolved.modified,
      forceEditor: forceEditor,
      openEditor: (ctx) => EditorPage.route.go(
        ctx,
        args: fileEditorArgs(
          path: native,
          title: entry.name,
          onSave: (_) {
            Toast.show(libL10n.saved);
            handle.refresh();
            return true;
          },
        ),
      ),
    );
  }
}

/// A server's files over its `monitor` agent.
///
/// Thin next to [SftpPage] because there is less to be peculiar about: the
/// agent runs as one account with no way to ask for another, so there is no
/// sudo; it has no shell to unpack an archive in; and a transfer is the same
/// `FileTransfer` every other pair uses.
/// [MonitorFileBackend] that records which route node and snapshot served each
/// listed path (so displayed-listing pinning ignores autocomplete requests) and
/// optionally hands off to another transport when its very first directory
/// listing fails with a transport error.
class _BrowserMonitorBackend extends MonitorFileBackend {
  _BrowserMonitorBackend.forServer(
    super.spi, {
    super.preferNodeId,
    super.permissions,
    this.onInitialTransportFailure,
  }) : super.forServer();

  final VoidCallback? onInitialTransportFailure;
  ({int seq, String path, String? nodeId, RouteGraph? graph})? _completingRoute;
  int _listSeq = 0;
  bool _settled = false;

  /// Returns the answering route and monotonic sequence of the `list(path)`
  /// result currently delivering its rows synchronously to
  /// `FileBrowserPage._list()`, or null.
  ///
  /// Because `list()` resolves through a synchronous [Completer], only the
  /// exact listing whose rows the browser accepts triggers `onPathChanged`
  /// while `_completingRoute` is populated; concurrent autocomplete lookups
  /// never call `onPathChanged` and leave zero cached state behind.
  ({int seq, String? nodeId, RouteGraph? graph})? completingRouteForPath(
    String path,
  ) {
    final active = _completingRoute;
    if (active == null || active.path != path) return null;
    return (seq: active.seq, nodeId: active.nodeId, graph: active.graph);
  }

  @override
  Future<void> close() {
    _completingRoute = null;
    return super.close();
  }

  @override
  Future<List<FileEntry>> list(String path) {
    final seq = ++_listSeq;
    final completer = Completer<List<FileEntry>>.sync();
    unawaited(_listInto(path, seq, completer));
    return completer.future;
  }

  Future<void> _listInto(
    String path,
    int seq,
    Completer<List<FileEntry>> completer,
  ) async {
    try {
      String? answeredNodeId;
      RouteGraph? answeredGraph;
      final entries = await runPinned((pinned) async {
        answeredNodeId = pinned.activeNodeId;
        answeredGraph = pinned.activeRouteGraph;
        return pinned.list(path);
      });
      _settled = true;
      final prev = _completingRoute;
      _completingRoute = (
        seq: seq,
        path: path,
        nodeId: answeredNodeId,
        graph: answeredGraph,
      );
      try {
        completer.complete(entries);
      } finally {
        _completingRoute = prev;
      }
    } catch (e, s) {
      if (completer.isCompleted) return;
      if (!_settled &&
          onInitialTransportFailure != null &&
          _isMonitorTransportFailure(e)) {
        _settled = true;
        onInitialTransportFailure!();
        completer.complete(const []);
        return;
      }
      _settled = true;
      completer.completeError(e, s);
    }
  }
}

class _MonitorFilePage extends ConsumerStatefulWidget {
  const _MonitorFilePage({
    super.key,
    required this.args,
    this.onInitialTransportFailure,
  });

  final ServerFilePageArgs args;
  final VoidCallback? onInitialTransportFailure;

  @override
  ConsumerState<_MonitorFilePage> createState() => _MonitorFilePageState();
}

class _MonitorFilePageState extends ConsumerState<_MonitorFilePage> {
  late final _BrowserMonitorBackend _backend;
  String? _displayedNodeId;
  RouteGraph? _displayedGraph;
  int _displayedSeq = 0;

  Spi get _spi {
    try {
      return ref.read(serverProvider(widget.args.spi.id)).spi;
    } catch (_) {
      return widget.args.spi;
    }
  }

  @override
  void initState() {
    super.initState();
    final spi = _spi;
    if (!SpiRouteQuery.hasEnabledKind(spi, NodeKind.monitor)) {
      throw StateError('${spi.name} has no Monitor to browse');
    }
    final server = ref.read(serverProvider(spi.id));
    final permissions = server.status.system != SystemType.windows;
    final onFailure = widget.onInitialTransportFailure;
    String? preferNodeId() {
      if (!mounted) return null;
      try {
        return ref.read(serverProvider(spi.id)).activeRouteNodeId;
      } catch (_) {
        return null;
      }
    }

    _backend = _BrowserMonitorBackend.forServer(
      spi,
      preferNodeId: preferNodeId,
      permissions: permissions,
      onInitialTransportFailure: onFailure,
    );
  }

  @override
  void dispose() {
    // The session, and the sockets under it. A file tab left open on several
    // servers would otherwise hold one connection pool per browser for as long
    // as the app runs.
    _backend.close().ignore();
    super.dispose();
  }

  /// Where this server was left, or null to open at the root.
  ///
  /// The same store and the same setting `SftpPage` uses. Both are named after
  /// SFTP because it was the only server backend when they were written; what
  /// they hold is "where this server id was last browsed", which is the same
  /// question here.
  ///
  /// Not checked before use, unlike SFTP's — that check costs a round trip
  /// before the page can be built, and the failure it would avoid is the one
  /// this page already handles well: a refusal offers the agent's roots as
  /// chips, which is one tap.
  String? get _lastPath {
    if (!Stores.setting.sftpOpenLastPath.fetch()) return null;
    return Stores.history.sftpLastPath.fetch(_spi.id);
  }

  void _onPathChanged(String path) {
    final listed = _backend.completingRouteForPath(path);
    if (listed != null) {
      // Ignore a slower refresh whose `Future` was already superseded by a
      // newer listing in `FutureBuilder`, while never advancing `_displayedSeq`
      // from autocomplete lookups (which do not invoke `onPathChanged`).
      if (listed.seq < _displayedSeq) return;
      _displayedSeq = listed.seq;
      _displayedNodeId = listed.nodeId;
      _displayedGraph = listed.graph;
      final sig = (_displayedNodeId != null && _displayedGraph != null)
          ? RouteDialService.routeChainSignatureFor(
              _displayedGraph!,
              _displayedNodeId!,
            )
          : null;
      ServerFilePage._notifyMonitorNode(
        widget.args,
        path,
        _displayedNodeId,
        sig,
      );
    } else {
      _displayedNodeId = null;
      _displayedGraph = null;
      ServerFilePage._notifyMonitorNode(widget.args, path, null, null);
    }
    widget.args.onPathChanged?.call(path);
    if (Stores.setting.sftpOpenLastPath.fetch()) {
      Stores.history.sftpLastPath.put(_spi.id, path);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FileBrowserPage(
      args: FileBrowserArgs(
        backend: _backend,
        // The agent confines every request to the roots its operator named.
        // Still `/`, which is right where the roots are the whole machine and
        // is a refusal otherwise — and a refusal now offers those roots as
        // chips (see `FileBrowserPage`'s error view), so the way on is one tap
        // rather than a guess. Picking a root to open at instead would mean
        // holding the page back on a round trip, every time, for the case the
        // user can resolve in one.
        root: '/',
        // Where it was left, which `/` never is: the agent confines every
        // request to the roots its operator named, so opening at the root
        // means a refusal on every single visit. Nothing remembered still
        // opens at `/` and still offers those roots as chips — that is the
        // first visit, and it is one tap.
        initialPath: widget.args.initPath ?? _lastPath,
        isPickDir: widget.args.isSelect,
        actionsSink: widget.args.actionsSink,
        onPathChanged: _onPathChanged,
        extraActions: (_) => [transfersBarAction(context)],
        refOf: (path) => (_displayedNodeId != null && _displayedGraph != null)
            ? MonitorFileRef.fromGraph(
                _spi,
                path,
                routeGraph: _displayedGraph!,
                pinnedNodeId: _displayedNodeId,
              )
            : MonitorFileRef.forServer(
                _spi,
                path,
                pinnedNodeId: _displayedNodeId,
              ),
        onOpenFile: (handle, entry, path) =>
            _open(handle, entry, path, forceEditor: false),
        entryActions: (handle, entry, path) => [
          if (!entry.isDir)
            ContextMenuAction(
              icon: Icons.edit,
              text: libL10n.edit,
              onTap: () => _open(handle, entry, path, forceEditor: true),
            ),
        ],
      ),
    );
  }

  /// Previews or edits a server file over the agent, falling back to a chunked
  /// remote viewer when the file exceeds the local staging threshold.
  Future<void> _open(
    FileBrowserHandle handle,
    FileEntry entry,
    String path, {
    required bool forceEditor,
  }) async {
    // Bind the entire file open (metadata resolution, size re-stat, staging,
    // chunked viewer, download, and editor save-back) to the agent that
    // supplied the displayed directory entry so a mid-open route switch fails
    // cleanly instead of opening another agent's bytes with this entry's
    // metadata.
    var resolvedNodeId = _displayedNodeId;
    var resolvedGraph = _displayedGraph;
    MonitorFileBackend? ownedOpenBackend;
    if (resolvedNodeId != null) {
      ownedOpenBackend = MonitorFileBackend.forServer(
        _spi,
        graph: resolvedGraph,
        onlyNodeId: resolvedNodeId,
        permissions: _backend.traits.permissions,
      );
    }

    try {
      final FileEntry? resolved;
      try {
        if (ownedOpenBackend != null) {
          resolved = await ownedOpenBackend.runPinned((pinned) {
            resolvedNodeId ??= pinned.activeNodeId;
            resolvedGraph ??= pinned.activeRouteGraph;
            return resolveRegularFile(pinned, entry, path);
          });
        } else {
          resolved = await _backend.runPinned((pinned) {
            resolvedNodeId = pinned.activeNodeId;
            resolvedGraph = pinned.activeRouteGraph;
            return resolveRegularFile(pinned, entry, path);
          });
          if (resolvedNodeId != null) {
            ownedOpenBackend = MonitorFileBackend.forServer(
              _spi,
              graph: resolvedGraph,
              onlyNodeId: resolvedNodeId,
              permissions: _backend.traits.permissions,
            );
          }
        }
      } catch (e, s) {
        Loggers.app.warning('Failed to open $path on pinned Monitor route', e, s);
        if (mounted) Toast.error('${libL10n.fail}: ${entry.name}', body: '$e');
        return;
      }
      if (resolved == null || !mounted) return;
      final openBackend = ownedOpenBackend ?? _backend;

      final kindByName = classifyFilePreviewByName(entry.name);
      final downloadCap = forceEditor
          ? FilePreviewLimits.editorMaxBytes()
          : FilePreviewLimits.downloadCapFor(kindByName);
      var knownSize = resolved.size;
      var effectiveModified = resolved.modified;

      Future<void> queueDownloadFor({
        required String? nodeId,
        required RouteGraph? graph,
      }) async {
        try {
          await LocalFiles.ensure();
        } catch (e, s) {
          Loggers.app.warning('Prepare ${Paths.file}', e, s);
          if (mounted) context.showErrSheet(e, s);
          return;
        }
        if (!mounted) return;
        final destPath = serverLocalPath(_spi.id, path);
        final settled = await settleTakenNames(
          context,
          const LocalFileBackend(),
          [(name: entry.name, isDir: false, path: destPath)],
        );
        if (settled == null || settled.go.isEmpty || !mounted) return;
        final MonitorFileRef sourceRef;
        if (nodeId != null && graph != null) {
          sourceRef = MonitorFileRef.fromGraph(
            _spi,
            path,
            routeGraph: graph,
            pinnedNodeId: nodeId,
          );
        } else {
          final baseRef = MonitorFileRef.forServer(_spi, path);
          sourceRef = nodeId == null
              ? baseRef
              : baseRef.withPinnedNode(nodeId, routeGraph: graph);
        }
        ref.read(fileTransferProvider.notifier).add(
          FileTransfer(
            from: sourceRef,
            to: LocalFileRef(destPath),
            replace: settled.replacing.containsKey(destPath),
            approved: settled.replacing[destPath],
          ),
        );
        Toast.show(libL10n.download);
      }

      Future<void> openChunkedFor({
        required String? nodeId,
        required RouteGraph? graph,
        required int totalSize,
      }) async {
        final pinnedViewerBackend = nodeId == null
            ? null
            : MonitorFileBackend.forServer(
                _spi,
                graph: graph,
                onlyNodeId: nodeId,
                permissions: _backend.traits.permissions,
              );
        try {
          await openRemoteChunkedViewer(
            context,
            backend: pinnedViewerBackend ?? openBackend,
            remotePath: path,
            title: entry.name,
            totalSize: totalSize,
            supportsRandomAccess: true,
            initialHex: isKnownBinaryPreviewKind(kindByName),
            onDownload: () => queueDownloadFor(nodeId: nodeId, graph: graph),
          );
        } finally {
          await pinnedViewerBackend?.close();
        }
      }

      if (downloadCap == null || (knownSize != null && knownSize > downloadCap)) {
        FileEntry? fresh;
        try {
          fresh = await openBackend.runPinned((pinned) {
            resolvedNodeId ??= pinned.activeNodeId;
            resolvedGraph ??= pinned.activeRouteGraph;
            return pinned.stat(path, followLinks: true);
          });
        } catch (e, s) {
          Loggers.app.warning('Failed to stat $path', e, s);
          if (mounted) Toast.error('${libL10n.fail}: ${entry.name}', body: '$e');
          return;
        }
        if (!mounted) return;
        if (fresh == null || fresh.kind != FileKind.file || fresh.size == null) {
          Toast.error('${libL10n.fail}: ${entry.name}');
          return;
        }
        knownSize = fresh.size!;
        effectiveModified = fresh.modified ?? effectiveModified;
        // Reapply the staging decision with the refreshed remote size so a file
        // that shrank below the cap can still open in the editor/preview.
        if (downloadCap == null || knownSize > downloadCap) {
          await openChunkedFor(
            nodeId: resolvedNodeId,
            graph: resolvedGraph,
            totalSize: knownSize,
          );
          return;
        }
      }

      final stagingPath = serverStagingPath(_spi.id, path);
      int? oversizedBytes;
      final (opened, err, cancelled) = await runCancellableDownload<
        ({String? version, String? nodeId, RouteGraph? graph})?
      >(
        context,
        fileName: entry.name,
        fn: (onProgress, isCancelled, cancelSignal, beginCommit) async {
          // Run baseline version read and content download on the exact same
          // pinned Monitor route that supplied the entry metadata.
          return openBackend.runPinned((pinned) async {
            final nodeId = resolvedNodeId ?? pinned.activeNodeId;
            final graph = resolvedGraph ?? pinned.activeRouteGraph;
            // Before the bytes: a change in between then reads as a change at
            // save, never as one silently overwritten.
            final version = await pinned.versionOf(path);
            if (isCancelled()) return null;
            try {
              await stageStreamToLocalFile(
                pinned.read(path),
                stagingPath,
                maxBytes: downloadCap,
                onProgress: (bytes) => onProgress(bytes, knownSize),
                cancelled: isCancelled,
                cancelSignal: cancelSignal,
                onBeforeCommit: beginCommit,
              );
            } on FileTooLargeException catch (e) {
              final fresh = await pinned.stat(path, followLinks: true);
              if (fresh?.size == null || fresh!.size! < e.size) {
                rethrow;
              }
              oversizedBytes = fresh.size!;
              resolvedNodeId ??= nodeId;
              resolvedGraph ??= graph;
              return null;
            }
            return (version: version, nodeId: nodeId, graph: graph);
          });
        },
      );
      if (cancelled || !mounted) return;
      if (oversizedBytes != null) {
        await openChunkedFor(
          nodeId: resolvedNodeId,
          graph: resolvedGraph,
          totalSize: oversizedBytes!,
        );
        return;
      }
      if (err != null || opened == null) return;
      var version = opened.version;
      final saveNodeId = opened.nodeId ?? resolvedNodeId;
      final saveGraph = opened.graph ?? resolvedGraph;
      final pinnedSaveBackend = saveNodeId == null
          ? null
          : MonitorFileBackend.forServer(
              _spi,
              graph: saveGraph,
              onlyNodeId: saveNodeId,
              permissions: _backend.traits.permissions,
            );
      try {
        await openLocalPreviewOrEditor(
          context,
          nativePath: stagingPath,
          title: entry.name,
          modified: effectiveModified,
          forceEditor: forceEditor,
          openEditor: (ctx) => openRemoteFileEditor(
            ctx,
            handle: handle,
            remotePath: path,
            localPath: stagingPath,
            title: entry.name,
            saveBack: () async {
              final saved = await _saveBack(
                entry.name,
                path,
                stagingPath,
                version,
                backend: pinnedSaveBackend ?? openBackend,
              );
              if (saved == null) return false;
              version = saved.version;
              return true;
            },
          ),
        );
      } finally {
        await pinnedSaveBackend?.close();
      }
    } finally {
      await ownedOpenBackend?.close();
    }
  }

  /// Writes [localPath] back to [path]; null when it was not written, which
  /// has already been said.
  Future<({String? version})?> _saveBack(
    String name,
    String path,
    String localPath,
    String? version, {
    required MonitorFileBackend backend,
  }) async {
    if (!mounted) return null;
    // A failure is the loading dialog's to show.
    Future<_SaveResult> write(String? expected) async {
      final (saved, err) = await context.showLoadingSheet(
        fn: () async {
          final bytes = await File(localPath).readAsBytes();
          try {
            final left = await backend.writeIfUnchanged(path, bytes, expected);
            return _SaveResult.written(left);
          } on MonitorHttpErr catch (e) {
            if (e.type == MonitorHttpErrType.modified) {
              return const _SaveResult.modified();
            }
            rethrow;
          }
        },
      );
      return err != null || saved == null ? const _SaveResult.failed() : saved;
    }

    var result = await write(version);
    if (result.modified) {
      if (!await confirmOverwriteRemoteFile(context, name)) return null;
      result = await write(null);
    }
    if (!result.written) return null;
    return (version: result.version);
  }
}

/// How a save back to the agent went.
final class _SaveResult {
  const _SaveResult.written(this.version) : written = true, modified = false;
  const _SaveResult.modified()
    : version = null,
      written = false,
      modified = true;
  const _SaveResult.failed()
    : version = null,
      written = false,
      modified = false;

  final bool written;

  /// The file had changed on the server since it was opened.
  final bool modified;

  /// What the write left, for the next save to name.
  final String? version;
}
