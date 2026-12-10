import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/core/local/server.dart';
import 'package:server_box/core/monitor/http.dart';
import 'package:server_box/core/monitor/tunnel.dart';
import 'package:server_box/core/route/loopback_bridge.dart';
import 'package:server_box/core/route/route_dial_service.dart';
import 'package:server_box/core/route/route_transport.dart';
import 'package:server_box/core/ssh/local_tunnel.dart';
import 'package:server_box/core/utils/transport_failover.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/server/connect_credential.dart';
import 'package:server_box/data/model/server/monitor/monitor_access.dart';
import 'package:server_box/data/model/server/monitor/monitor_http_credential.dart';
import 'package:server_box/data/model/server/server_private_info.dart';

/// An open SSH connection, as far as [ServerTcpDialer] needs one: a way to
/// open a direct-tcpip channel, and the connection's end.
class ServerTcpSsh {
  const ServerTcpSsh({required this.forward, required this.done});

  ServerTcpSsh.client(SSHClient client)
    : this(
        forward: (host, port) => SshLocalTunnel.forward(client, host, port),
        done: client.done,
      );

  final Future<SshTunnelChannel> Function(String host, int port) forward;
  final Future<void> done;
}

/// A connection opened by [ServerTcpDialer.open], and the transport it went
/// over.
class ServerTcpChannel implements SshTunnelChannel {
  ServerTcpChannel._(this.transport, this._inner);

  final ServerTransport transport;
  final SshTunnelChannel _inner;

  @override
  Stream<List<int>> get stream => _inner.stream;

  @override
  StreamSink<List<int>> get sink => _inner.sink;

  @override
  Future<void> close() => _inner.close();
}

/// Opens TCP connections to `host:port` *as seen from a server*, over
/// whichever way that server is reached.
///
/// - SSH: a direct-tcpip channel (`SSHClient.forwardLocal`).
/// - monitor agent: `MonitorTunnelChannel`, dialled by the agent from its own
///   machine — only when its `access` is not refused.
/// - local: `Socket.connect` from this device, which is the server.
///
/// So a host name resolves on the far end, and `localhost` means the server
/// in all three.
///
/// Same ordering as `ServerNotifier.ensureExec()`: the leading transport is
/// tried, and a server carrying both falls through to the other when the
/// first cannot open the connection. Every failure is a [ServerTcpErr] naming
/// the transport, and, when there were two, what happened on the other.
///
/// Holds one [MonitorHttpClient] for [open] and [connect], created on first
/// use and released by [close]: it carries the login the relay is authorised
/// with, and one per connection would log in again for each. A [loopback]
/// tunnel owns its own instead, for the tunnel's life, so it outlives neither
/// the dialer nor the other way round.
class ServerTcpDialer {
  ServerTcpDialer({
    required this.spi,
    required this._ssh,
    MonitorAccess? Function()? relayGrant,
    ServerTransport? Function()? activeTransport,
    String? Function()? activeRouteNodeId,
    this.transports = const {...ServerTransport.values},
  }) : _relayGrant = relayGrant ?? _notRead,
       _activeTransport = activeTransport ?? _noActiveTransport,
       _activeRouteNodeId = activeRouteNodeId ?? _noActiveRoute;

  static const openTimeout = Duration(seconds: 15);

  final Spi spi;

  /// Which transports the caller uses. One left out is skipped as though it
  /// could not carry the connection — remote desktop leaves out `local`.
  final Set<ServerTransport> transports;

  final Future<ServerTcpSsh> Function() _ssh;
  final MonitorAccess? Function() _relayGrant;
  final ServerTransport? Function() _activeTransport;
  final String? Function() _activeRouteNodeId;

  /// The server's shared client ([MonitorClientLease] or pooled route-dialed
  /// [RouteMonitorLease]), held until [close].
  MonitorClientLease? _monitor;
  late final _routeMonitor = _RouteMonitorHolder(_acquireRouteMonitor);
  bool _closed = false;

  static MonitorAccess? _notRead() => null;
  static ServerTransport? _noActiveTransport() => null;
  static String? _noActiveRoute() => null;

  /// A byte stream to [host]:[port].
  Future<ServerTcpChannel> open(String host, int port) =>
      _either((credential) async {
        final channel = await _channelOver(credential, host, port);
        return ServerTcpChannel._(credential.transport, channel);
      });

  /// A `dart:io` [Socket] to [host]:[port], for what needs one — an
  /// `HttpClient.connectionFactory`, or `SecureSocket.secure` on top.
  ///
  /// Local is a direct socket. Otherwise a loopback socket pair whose far end
  /// is bridged to the channel: `SecureSocket` only wraps a socket `dart:io`
  /// made itself, so a channel cannot be handed over as one.
  Future<Socket> connect(String host, int port) => _either((credential) async {
    if (credential is ServerConnectCredentialLocal) {
      return Socket.connect(host, port, timeout: openTimeout);
    }
    return _socketPair(await _channelOver(credential, host, port));
  });

  /// [connect] in the shape `HttpClient.connectionFactory` returns.
  ///
  /// A socket that arrives after the task was cancelled is destroyed.
  ConnectionTask<Socket> startConnect(String host, int port) {
    var cancelled = false;
    final socket = connect(host, port).then((socket) {
      if (!cancelled) return socket;
      socket.destroy();
      throw const SocketException('Connection attempt cancelled');
    });
    // `HttpClient` listens to the task's socket only after it has awaited the
    // factory's own future. A refusal decided before dialling — a relay the
    // agent does not grant — fails this first, and a future that fails with
    // no listener is reported to the zone as uncaught even though the request
    // then fails with it as it should. Marked handled; `HttpClient` still gets
    // the error when it listens.
    socket.ignore();
    return ConnectionTask.fromSocket(socket, () => cancelled = true);
  }

  /// A listener on an ephemeral IPv4 loopback port whose every accepted
  /// socket is carried to [host]:[port] — for a client that must be given a
  /// port number, such as the remote desktop engine.
  ///
  /// Authenticated: a connection must present the tunnel's
  /// `SshLocalTunnel.accessToken` first, which the engine is handed with the
  /// port. Another process on this device gets nothing from the port.
  ///
  /// The transport is chosen when the listener is bound, not per connection,
  /// and the choice is made by opening the first connection to [host]:[port]
  /// then: a transport that can bind a listener but not reach the target
  /// fails here, where the other can still be tried, rather than at the
  /// client's first connect, where nothing would try it. That connection is
  /// what the first accepted socket is carried over; later ones dial again.
  /// The tunnel closes itself when an SSH connection under it ends.
  Future<SshLocalTunnel> loopback(String host, int port) =>
      _either((credential) => _loopbackOver(credential, host, port));

  /// Releases the monitor client [open] and [connect] share. Channels and
  /// tunnels already open are not affected.
  void close() {
    _closed = true;
    _routeMonitor.release();
    _monitor?.release();
    _monitor = null;
  }

  /// Tries the leading transport, then the other — preferring the fallback
  /// first when the status poller has already failed over to it.
  Future<T> _either<T>(
    Future<T> Function(ServerConnectCredential credential) over,
  ) async {
    if (_closed) throw StateError('ServerTcpDialer used after close');
    final candidates = ServerConnectCredential.orderedOf(
      spi,
      prefer: _activeTransport(),
    );
    final firstCred = candidates.isEmpty
        ? ServerConnectCredential.fromSpi(spi)
        : candidates.first;
    final secondCred = candidates.length > 1 ? candidates[1] : null;

    final ServerTcpErr first;
    final StackTrace firstTrace;
    try {
      return await _attempt(firstCred, over);
    } on ServerTcpErr catch (e, s) {
      first = e;
      firstTrace = s;
    }

    // Reached for a transport that will not carry this as well as for one
    // that failed: both mean "not this way".
    // Closed while the first attempt was pending: [close] has run, and
    // nothing would release what a second attempt opens.
    // Blocked errors (e.g. certChanged/certUnconfirmed/SSHHostkeyError) must
    // surface directly rather than silently failing over to another transport.
    final cause = first.cause;
    if (secondCred == null ||
        _closed ||
        (cause != null && isTransportFailoverBlocked(cause))) {
      Error.throwWithStackTrace(first, firstTrace);
    }
    if (first.type == ServerTcpErrType.dial) {
      Loggers.app.info(
        'TCP over ${first.transport.name} for ${spi.name} failed, '
        'falling back to ${secondCred.transport.name}',
        first.cause,
        firstTrace,
      );
    }
    try {
      return await _attempt(secondCred, over);
    } on ServerTcpErr catch (second, s) {
      // What was actually tried is the better answer; a transport skipped
      // before anything was dialled is the context.
      if (second.type != ServerTcpErrType.dial &&
          first.type == ServerTcpErrType.dial) {
        Error.throwWithStackTrace(_withOther(first, second), firstTrace);
      }
      Error.throwWithStackTrace(_withOther(second, first), s);
    }
  }

  Future<T> _attempt<T>(
    ServerConnectCredential credential,
    Future<T> Function(ServerConnectCredential credential) over,
  ) async {
    final transport = credential.transport;
    final refusal = _refusal(credential, transport);
    if (refusal != null) throw refusal;
    try {
      return await over(credential);
    } on ServerTcpErr {
      rethrow;
    } catch (e, s) {
      // A refused relay found out from the agent — it will not mint a stream
      // ticket — rather than from the grant [_refusal] reads first. Typed the
      // same, so what the user is told does not depend on whether the status
      // poll had answered yet.
      final refused =
          e is MonitorHttpErr &&
          (e.type == MonitorHttpErrType.notGranted ||
              e.type == MonitorHttpErrType.relayForbidden);
      Error.throwWithStackTrace(
        ServerTcpErr(
          type: refused
              ? ServerTcpErrType.relayNotGranted
              : ServerTcpErrType.dial,
          transport: transport,
          message: refused ? e.message : e.toString(),
          cause: e,
        ),
        s,
      );
    }
  }

  /// Why [credential] cannot carry a connection, decided without dialling;
  /// null when it may.
  ///
  /// An agent's grant that has not been read yet is not a "no". Nothing has
  /// asked this agent, and treating "not looked" as "cannot" would hide a
  /// server that can, which is the same mistake the server list refuses to
  /// make.
  ServerTcpErr? _refusal(
    ServerConnectCredential credential,
    ServerTransport transport,
  ) {
    if (!transports.contains(transport)) {
      return ServerTcpErr(
        type: ServerTcpErrType.notOffered,
        transport: transport,
        message: 'Not used for this connection',
      );
    }
    switch (credential) {
      case ServerConnectCredentialSsh():
        return null;
      case ServerConnectCredentialMonitorHttp():
        // Asked before dialling: an agent that refuses this connection
        // answers 403. Finding that out at the dial would be after a loopback
        // listener had been handed to a client.
        final granted = _relayGrant();
        if (granted != null && !granted.ok) {
          return ServerTcpErr(
            type: ServerTcpErrType.relayNotGranted,
            transport: transport,
            message: 'The Monitor refuses to relay over this connection',
          );
        }
        return null;
      case ServerConnectCredentialLocal():
        if (LocalServer.isSupported) return null;
        return ServerTcpErr(
          type: ServerTcpErrType.localUnsupported,
          transport: transport,
          message: 'This device cannot stand for a local server',
        );
    }
  }

  Future<SshTunnelChannel> _channelOver(
    ServerConnectCredential credential,
    String host,
    int port,
  ) async {
    switch (credential) {
      case ServerConnectCredentialSsh():
        final ssh = await _ssh();
        return _opened(ssh.forward(host, port));
      case ServerConnectCredentialMonitorHttp(:final monitor):
        if (_closed) throw StateError('ServerTcpDialer used after close');
        if (RouteDialService.usesRouteMonitorDial(spi)) {
          return _routeMonitor.dial(host, port);
        }
        return _monitorDial(_legacyMonitorClient(monitor), host, port);
      case ServerConnectCredentialLocal():
        return _SocketChannel(
          await Socket.connect(host, port, timeout: openTimeout),
        );
    }
  }

  Future<SshLocalTunnel> _loopbackOver(
    ServerConnectCredential credential,
    String host,
    int port,
  ) async {
    final SshTunnelDialer dial;
    final Future<void> done;
    void Function()? release;
    switch (credential) {
      case ServerConnectCredentialSsh():
        final ssh = await _ssh();
        dial = () => _opened(ssh.forward(host, port));
        done = ssh.done;
      case ServerConnectCredentialMonitorHttp(:final monitor):
        // The server's shared client for the tunnel's life rather than one
        // per dial: it holds the login the relay socket is authorised with.
        // A route-dialed one is acquired again once a transport error or a
        // network change retires it, so later connections take another route.
        if (RouteDialService.usesRouteMonitorDial(spi)) {
          final holder = _RouteMonitorHolder(_acquireRouteMonitor);
          dial = () => holder.dial(host, port);
          release = holder.release;
        } else {
          final lease = MonitorClientLease(monitor);
          dial = () => _monitorDial(lease.client, host, port);
          release = lease.release;
        }
        // No SSH connection to outlive: the relay socket is opened per
        // accepted connection, and `MonitorTunnelChannel.close` ends it.
        done = Completer<void>().future;
      case ServerConnectCredentialLocal():
        dial = () async => _SocketChannel(
          await Socket.connect(host, port, timeout: openTimeout),
        );
        done = Completer<void>().future;
    }

    SshTunnelChannel? held;
    try {
      held = await dial();
      final tunnel = await SshLocalTunnel.bindWithDialer(
        bindHost: InternetAddress.loopbackIPv4.address,
        sshDone: done,
        dialer: () async {
          final first = held;
          held = null;
          return first ?? await dial();
        },
        authenticated: true,
      );
      unawaited(
        tunnel.done.whenComplete(() {
          // Never taken: no client connected before the tunnel ended.
          final unused = held;
          held = null;
          if (unused != null) unawaited(unused.close().catchError((_) {}));
          release?.call();
        }),
      );
      return tunnel;
    } catch (_) {
      await held?.close().catchError((_) {});
      release?.call();
      rethrow;
    }
  }

  Future<RouteMonitorLease> _acquireRouteMonitor() =>
      RouteDialService.acquireMonitor(
        spi,
        preferNodeId: _activeRouteNodeId(),
        timeout: openTimeout,
      );

  // TODO(#2107): remove legacy MonitorClientLease fallback once PR 4
  // migrates all Monitor callers to route-layer MonitorConnection.
  MonitorHttpClient _legacyMonitorClient(MonitorHttpCredential monitor) {
    final held = _monitor;
    if (held != null && held.client.monitor == monitor) return held.client;
    held?.release();
    return (_monitor = MonitorClientLease(monitor)).client;
  }

  static Future<SshTunnelChannel> _monitorDial(
    MonitorHttpClient client,
    String host,
    int port,
  ) => MonitorTunnelChannel.dial(
    client: client,
    remoteHost: host,
    remotePort: port,
    halfClose: client.supportsStreamHalfClose,
    timeout: openTimeout,
  );

  /// [opening] within [openTimeout]. A direct-tcpip open cannot be cancelled
  /// through dartssh2, so one that completes late is closed on arrival.
  static Future<SshTunnelChannel> _opened(
    Future<SshTunnelChannel> opening,
  ) async {
    try {
      return await opening.timeout(openTimeout);
    } on TimeoutException {
      unawaited(
        opening.then<void>((late) => late.close()).catchError((_) {}),
      );
      rethrow;
    }
  }

  /// A connected loopback socket whose peer is bridged to [channel] via the
  /// unified [LoopbackSocketBridge] (#2107).
  static Future<Socket> _socketPair(SshTunnelChannel channel) async {
    final transport = _TunnelChannelRouteTransport(channel);
    final (:socket, abort: _) = await LoopbackSocketBridge.bridge(
      transport,
      timeout: openTimeout,
    );
    return socket;
  }

  static ServerTcpErr _withOther(ServerTcpErr err, ServerTcpErr other) =>
      ServerTcpErr(
        type: err.type,
        transport: err.transport,
        message: err.message,
        cause: err.cause,
        other: other,
      );
}

final class _TunnelChannelRouteTransport implements RouteTransport {
  _TunnelChannelRouteTransport(this._channel) {
    _stream = _channel.stream.map(
      (chunk) => chunk is Uint8List ? chunk : Uint8List.fromList(chunk),
    );
  }

  final SshTunnelChannel _channel;
  late final Stream<Uint8List> _stream;
  final _done = Completer<void>();
  var _closed = false;

  @override
  String? get remoteIp => null;

  @override
  bool get halfClose => true;

  @override
  Stream<Uint8List> get stream => _stream;

  @override
  StreamSink<List<int>> get sink => _channel.sink;

  @override
  Future<void> get done => _done.future;

  @override
  Future<void> closeWrite() async {
    if (_channel case final MonitorTunnelChannel mon) {
      // Legacy Monitor relays without `streamHalfClose` still keep reading
      // remote replies after the local writer sends EOF; only propagate a
      // write-side half-close when the relay supports it.
      if (mon.halfClose) {
        await mon.closeWrite();
      }
    } else {
      await _channel.sink.close();
    }
  }

  /// A Monitor relay paces its writer here (resolves once the relay takes
  /// more); the other channels have no outbound buffer of their own.
  @override
  Future<void> flush() async {
    if (_channel case final MonitorTunnelChannel mon) await mon.flush();
  }

  @override
  void destroy() {
    if (_closed) return;
    _closed = true;
    unawaited(
      _channel.close().whenComplete(() {
        if (!_done.isCompleted) _done.complete();
      }).catchError((_) {
        if (!_done.isCompleted) _done.complete();
      }),
    );
  }
}

/// A plain socket as a tunnel channel: the local case, where this device is
/// the server and there is nothing to tunnel through.
class _SocketChannel implements SshTunnelChannel {
  _SocketChannel(this._socket);

  final Socket _socket;

  // Typed as `Stream<List<int>>` at runtime too, or piping it into another
  // socket fails: a `Stream<Uint8List>` wants a `StreamConsumer<Uint8List>`.
  @override
  Stream<List<int>> get stream => _socket.cast<List<int>>();

  @override
  StreamSink<List<int>> get sink => _socket;

  @override
  Future<void> close() async => _socket.destroy();
}

/// A [RouteMonitorLease] held across relay dials: acquired again once it stops
/// being alive (invalidated after a transport error, superseded by an edit or
/// a network change), with concurrent callers sharing one acquisition.
final class _RouteMonitorHolder {
  _RouteMonitorHolder(this._acquire);

  final Future<RouteMonitorLease> Function() _acquire;
  RouteMonitorLease? _lease;
  Future<RouteMonitorLease>? _opening;
  var _released = false;

  Future<RouteMonitorLease> current() async {
    if (_released) throw StateError('Route monitor lease used after release');
    final held = _lease;
    if (held != null && held.isAlive) return held;
    final lease = await (_opening ??= _open().whenComplete(
      () => _opening = null,
    ));
    if (_released) throw StateError('Route monitor lease used after release');
    return lease;
  }

  Future<RouteMonitorLease> _open() async {
    final lease = await _acquire();
    if (_released) {
      lease.release();
      throw StateError('Route monitor lease used after release');
    }
    _lease?.release();
    return _lease = lease;
  }

  /// A relay channel to [host]:[port] over the held lease, retiring the lease
  /// when the agent itself could not be reached.
  Future<SshTunnelChannel> dial(String host, int port) async {
    final lease = await current();
    try {
      return await ServerTcpDialer._monitorDial(lease.client, host, port);
    } catch (e) {
      if (RouteDialService.isMonitorTransportError(e)) lease.invalidate();
      rethrow;
    }
  }

  void release() {
    _released = true;
    _lease?.release();
    _lease = null;
  }
}
