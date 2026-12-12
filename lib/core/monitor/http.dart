import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:fl_pi_llm/fl_pi_llm.dart' show LlmPermissionMode, LlmPermissions, LlmPermissionsView;
import 'package:meta/meta.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/monitor/dial_hooks.dart';
import 'package:server_box/core/monitor/monitor_login_devices.dart';
import 'package:server_box/core/route/dial_cancel.dart';
import 'package:server_box/core/route/failures.dart';
import 'package:server_box/core/route/loopback_bridge.dart';
import 'package:server_box/core/route/route_transport.dart';
import 'package:server_box/core/tailscale/errors.dart';
import 'package:server_box/core/tailscale/manager.dart';
import 'package:server_box/core/utils/cert_fingerprint.dart';
import 'package:server_box/core/utils/secure_endpoint.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/server/monitor/monitor_agent.dart';
import 'package:server_box/data/model/server/monitor/monitor_api_token.dart';
import 'package:server_box/data/model/server/monitor/monitor_capabilities.dart';
import 'package:server_box/data/model/server/monitor/monitor_desk_app.dart';
import 'package:server_box/data/model/server/monitor/monitor_exec_output.dart';
import 'package:server_box/data/model/server/monitor/monitor_fs.dart';
import 'package:server_box/data/model/server/monitor/monitor_http_credential.dart';
import 'package:server_box/data/model/server/monitor/monitor_metrics.dart';
import 'package:server_box/data/model/server/monitor/monitor_overview.dart';
import 'package:server_box/data/model/server/monitor/monitor_push.dart';
import 'package:server_box/data/model/server/monitor/monitor_settings.dart';
import 'package:server_box/data/model/server/monitor/monitor_stack.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/data/store/tailscale_account.dart';
import 'package:server_box/src/rust/api/bmc.dart' show certPinAccepts;
import 'package:server_box/src/rust/api/protocol.dart';

/// A [MonitorHttpClient] shared by every holder of a lease on the same
/// credential: one sign-in, one connection pool. The status poll, the Monitor
/// tab, settings, web apps, terminals and file browsers each hold one; the
/// client goes with the last [release].
final class MonitorClientLease {
  MonitorClientLease(
    MonitorHttpCredential monitor, {
    TailscaleAccount? tailscaleAccount,
    String? tailscaleStateRoot,
  }) : _shared = _SharedClient.acquire(
         monitor,
         tailscaleAccount: tailscaleAccount,
         tailscaleStateRoot: tailscaleStateRoot,
       );

  final _SharedClient _shared;
  var _released = false;

  MonitorHttpClient get client => _shared.client;

  /// Idempotent.
  void release() {
    if (_released) return;
    _released = true;
    _shared.release();
  }
}

typedef _SharedClientKey = (
  MonitorHttpCredential monitor,
  TailscaleAccount? tailscaleAccount,
  String? tailscaleStateRoot,
);

final class _SharedClient {
  _SharedClient(this.key, {required this.client});

  static final _clients = <_SharedClientKey, _SharedClient>{};

  final _SharedClientKey key;
  final MonitorHttpClient client;
  int _references = 0;

  static _SharedClient acquire(
    MonitorHttpCredential monitor, {
    TailscaleAccount? tailscaleAccount,
    String? tailscaleStateRoot,
  }) {
    final key = (monitor, tailscaleAccount, tailscaleStateRoot);
    final shared = _clients.putIfAbsent(
      key,
      () => _SharedClient(
        key,
        client: MonitorHttpClient(
          monitor,
          tailscaleAccount: tailscaleAccount,
          tailscaleStateRoot: tailscaleStateRoot,
        ),
      ),
    );
    shared._references++;
    return shared;
  }

  void release() {
    if (_references == 0) return;
    _references--;
    if (_references != 0) return;
    if (identical(_clients[key], this)) _clients.remove(key);
    client.dispose();
  }
}

/// Talks to one server's `monitor` HTTP API. Long-lived surfaces (status poll,
/// Monitor tab, settings, terminals, web apps, file browsers, Agent tasks)
/// share one through [MonitorClientLease]; a one-shot task (a sync, a sheet)
/// makes its own.
///
/// Holds the [MonitorHttpCredential] rather than the full
/// `ServerConnectCredentialMonitorHttp`: nothing here needs the `Spi`, and a
/// bare credential is all a caller has to carry to reach one agent.
/// Opens a [RouteTransport] to [uri] for [MonitorHttpClient] when reaching a
/// Monitor through a route hop chain (SSH, proxy, Tailscale, or another
/// Monitor relay) (#2107).
typedef MonitorTransportOpener =
    Future<RouteTransport> Function(
      Uri uri,
      Duration timeout,
      DialCancel? cancel,
    );

class MonitorHttpClient {
  MonitorHttpClient(
    this.monitor, {
    this.nodeId,
    this.tailscaleAccount,
    this.tailscaleStateRoot,
    this.transportOpener,
  }) : _initialDeviceGen =
           nodeId == null ? null : MonitorLoginDevices.generationOf(nodeId);

  /// For updating an agent too old for this app, which refuses it otherwise:
  /// signs in without asking its protocol. Ask it only what updating needs.
  ///
  /// TODO: remove with `MonitorHttpCredential.legacyUser`.
  MonitorHttpClient.toUpdate(
    this.monitor, {
    this.nodeId,
    this.tailscaleAccount,
    this.tailscaleStateRoot,
    this.transportOpener,
  }) : _protocolChecked = true,
       _initialDeviceGen =
           nodeId == null ? null : MonitorLoginDevices.generationOf(nodeId);

  static const _connectTimeout = Duration(seconds: 10);
  static const _sendTimeout = Duration(seconds: 30);
  static const _receiveTimeout = Duration(seconds: 30);

  final MonitorHttpCredential monitor;

  /// Optional `MonitorNode.id` this client dials, used to scope device tokens
  /// in [MonitorLoginDevices] per `(nodeId, endpoint)` (#2107).
  final String? nodeId;

  /// Generation of [nodeId] captured when this client was bound to [monitor.addr],
  /// so a URL edit occurring before or during `_checkProtocol` / `/login` stops
  /// the stale response from storing a device token under the edited node.
  final int? _initialDeviceGen;
  final TailscaleAccount? tailscaleAccount;
  final String? tailscaleStateRoot;

  /// Optional route-layer transport opener for Monitor nodes reached via hops.
  final MonitorTransportOpener? transportOpener;

  Dio? _dio;
  String? _token;

  /// Whether `/health` said the two of us understand each other; asked once,
  /// before the first sign-in. An agent replaced later by one that no longer
  /// answers this app says so with `426` instead.
  bool _protocolChecked = false;
  Future<void>? _loginFuture;
  bool _disposed = false;

  /// Completes on [dispose]: a sign-in of this client others wait for stops
  /// holding them (`MonitorLoginDevices.signingIn`).
  final _abandoned = Completer<void>();

  /// Which of [MonitorHttpCredential.addrs] requests go to now. Moved by
  /// [_failover] when one cannot be connected to, and back to the first by
  /// [_probePrimary] once it can be again.
  int _route = 0;

  /// When [_probePrimary] last ran, and whether one is running.
  DateTime? _probedAt;
  bool _probing = false;
  static const _probeEvery = Duration(minutes: 1);
  static const _probeTimeout = Duration(seconds: 3);
  static const _tailscaleProbeTimeout = Duration(seconds: 12);

  String get _addr => _addrAt(_route);

  /// [MonitorHttpCredential.addrs] at [i], without its trailing slash. Throws
  /// for one this connection may not use in plaintext.
  String _addrAt(int i) {
    final addr = monitor.addrs[i].trim();
    final normalized = addr.endsWith('/')
        ? addr.substring(0, addr.length - 1)
        : addr;
    final uri = Uri.tryParse(normalized);
    if (uri == null ||
        !isSecureRemoteEndpoint(uri, allowInsecure: monitor.allowInsecure)) {
      throw MonitorHttpErr(
        type: MonitorHttpErrType.net,
        message: l10n.monitorHttpsRequired,
      );
    }
    return normalized;
  }

  Dio _session() {
    if (_disposed) throw StateError('MonitorHttpClient disposed');
    final existing = _dio;
    if (existing != null) return existing;
    final dio =
        Dio(
            BaseOptions(
              baseUrl: _addr,
              connectTimeout: _connectTimeout,
              sendTimeout: _sendTimeout,
              receiveTimeout: _receiveTimeout,
              headers: {MonitorProtocol.header: '${MonitorProtocol.current}'},
            ),
          )
          ..httpClientAdapter = IOHttpClientAdapter(
            createHttpClient: _httpClient,
          );
    dio.interceptors.add(InterceptorsWrapper(onRequest: (options, handler) {
      _probePrimary(dio);
      handler.next(options);
    }, onError: (e, handler) async {
      try {
        final retried = await _failover(dio, e);
        if (retried == null) return handler.next(e);
        handler.resolve(retried);
      } on DioException catch (again) {
        handler.next(again);
      }
    }));
    _dio = dio;
    return dio;
  }

  /// [e]'s request sent again to the next address, when [e] is one that
  /// could not be connected to and another address is configured.
  ///
  /// Only a connection that never opened moves the route, which is what dio
  /// reports as a connect timeout or a [SocketException] from opening it:
  /// nothing was sent, so resending cannot run a command twice. An answer,
  /// even an error, came from the agent; a connection closed before the
  /// response (an [HttpException]) may have run the request; and a refused
  /// certificate is the same certificate at every address. A request that
  /// failed at an address another one already moved away from is resent to
  /// where it went.
  Future<Response<dynamic>?> _failover(Dio dio, DioException e) async {
    final addrs = monitor.addrs;
    if (addrs.length < 2 || _disposed) return null;
    final neverOpened =
        e.type == DioExceptionType.connectionTimeout ||
        (e.type == DioExceptionType.connectionError &&
            e.error is SocketException) ||
        (e.error is NodeDialFailure &&
            (e.error as NodeDialFailure).failureClass ==
                DialFailureClass.unreachable) ||
        (e.error is TailscaleErr && (e.error as TailscaleErr).isRetryable);
    if (!neverOpened) return null;
    // Every address tried once for this request: let the failure through.
    final hops = e.requestOptions.extra[_failoverHops] as int? ?? 0;
    if (hops >= addrs.length - 1) return null;
    if (e.requestOptions.baseUrl == _addr) {
      final next = (_route + 1) % addrs.length;
      try {
        _addrAt(next);
      } on MonitorHttpErr {
        return null;
      }
      Loggers.app.info('Monitor unreachable at $_addr, trying ${addrs[next]}');
      _route = next;
      dio.options.baseUrl = _addr;
    }
    return dio.fetch<dynamic>(
      e.requestOptions.copyWith(
        baseUrl: _addr,
        extra: {...e.requestOptions.extra, _failoverHops: hops + 1},
      ),
    );
  }

  static const _failoverHops = 'sbm_failover_hops';

  /// Moves back to [MonitorHttpCredential.addr] once a connection to it
  /// opens again: a phone back on its LAN should not go on reaching the agent
  /// the long way round. A TCP connect with a short timeout, at most once a
  /// [_probeEvery] while requests are made, and never in a request's way.
  void _probePrimary(Dio dio) {
    if (_route == 0 || _probing || _disposed) return;
    // Under a test's network ([MonitorDialHooks]) only [probePrimary] dials:
    // one started by the clock would land in the record at a time of its own.
    if (MonitorDialHooks.current != null) return;
    final now = DateTime.now();
    if (_probedAt case final at? when now.difference(at) < _probeEvery) return;
    _probedAt = now;
    unawaited(probePrimary());
  }

  /// [_probePrimary] now, whatever the interval says.
  ///
  /// An `https://` address counts as back only once a TLS handshake there
  /// passes the same check requests make ([_httpClient]): a port that accepts
  /// a connection and never completes a handshake — a captive portal, a
  /// half-started proxy — would otherwise take every request back to an
  /// address where each fails with a handshake error, which does not fail
  /// over.
  @visibleForTesting
  Future<void> probePrimary() async {
    final dio = _dio;
    if (dio == null || _route == 0 || _probing || _disposed) return;
    final uri = Uri.tryParse(_addrAt(0));
    if (uri == null || uri.host.isEmpty) return;
    _probing = true;
    try {
      final tsAccount = _resolveTailscaleAccount();
      if (MonitorDialHooks.current case final hooks?) {
        final port = uri.hasPort ? uri.port : (uri.isScheme('https') ? 443 : 80);
        final socket = await hooks.connect(
          MonitorDialAttempt(
            uri: uri.replace(port: port),
            tailscaleAccountId: tsAccount?.id,
          ),
        );
        socket.destroy();
      } else if (transportOpener case final opener?) {
        final useTls = uri.isScheme('https') || uri.isScheme('wss');
        final probeCancel = DialCancel();
        _probeRouteCancel = probeCancel;
        void Function()? abortBridge;
        var timedOutOrAborted = false;
        try {
          final transport = await opener(uri, _probeTimeout, probeCancel)
              .timeout(_probeTimeout);
          if (_disposed || probeCancel.isCancelled) {
            transport.destroy();
            return;
          }
          final (:socket, :abort) = await LoopbackSocketBridge.bridge(
            transport,
            timeout: _probeTimeout,
            cancel: probeCancel,
          );
          abortBridge = abort;
          if (_disposed || probeCancel.isCancelled) {
            abort();
            socket.destroy();
            return;
          }
          if (useTls) {
            final handshake = SecureSocket.secure(
              socket,
              host: uri.host,
              onBadCertificate: (cert) =>
                  certPinAccepts(pin: monitor.certSha256, der: cert.der),
            );
            unawaited(
              handshake.then<void>(
                (lateSock) {
                  if (timedOutOrAborted || _disposed) {
                    lateSock.destroy();
                  }
                },
                onError: (Object _) {},
              ),
            );
            final secure = await handshake.timeout(
              _probeTimeout,
              onTimeout: () {
                timedOutOrAborted = true;
                probeCancel.cancel();
                abort();
                socket.destroy();
                throw TimeoutException(
                  'Routed TLS probe timed out',
                  _probeTimeout,
                );
              },
            );
            await secure.close();
          } else {
            socket.destroy();
          }
        } finally {
          timedOutOrAborted = true;
          if (identical(_probeRouteCancel, probeCancel)) {
            _probeRouteCancel = null;
          }
          probeCancel.cancel();
          abortBridge?.call();
        }
      } else if (tsAccount != null) {
        final useTls = uri.isScheme('https') || uri.isScheme('wss');
        final port = uri.hasPort ? uri.port : (useTls ? 443 : 80);
        final (:socket, :abort) = await TailscaleManager.shared
            .connectSocketWithAbort(
              tsAccount,
              uri.host,
              port,
              timeout: _tailscaleProbeTimeout,
              stateRoot: tailscaleStateRoot,
            );
        if (_disposed) {
          abort();
          return;
        }
        _probeTailscaleAbort = abort;
        var timedOutOrAborted = false;
        try {
          if (useTls) {
            final handshake = SecureSocket.secure(
              socket,
              host: uri.host,
              onBadCertificate: (cert) =>
                  certPinAccepts(pin: monitor.certSha256, der: cert.der),
            );
            unawaited(
              handshake.then<void>(
                (lateSock) {
                  if (timedOutOrAborted || _disposed) {
                    lateSock.destroy();
                  }
                },
                onError: (Object _) {},
              ),
            );
            final secure = await handshake.timeout(
              _tailscaleProbeTimeout,
              onTimeout: () {
                timedOutOrAborted = true;
                abort();
                throw TimeoutException(
                  'Tailscale TLS probe timed out',
                  _tailscaleProbeTimeout,
                );
              },
            );
            await secure.close();
          }
        } finally {
          timedOutOrAborted = true;
          if (identical(_probeTailscaleAbort, abort)) {
            _probeTailscaleAbort = null;
          }
          abort();
        }
      } else {
        // Held as the raw socket, so a handshake that never completes can be
        // ended here rather than left open: the secure layer is put on this
        // same object, and closing it is what aborts the handshake.
        final raw = await RawSocket.connect(uri.host, uri.port, timeout: _probeTimeout);
        _probeSocket = raw;
        try {
          if (uri.isScheme('https')) {
            final secure = await RawSecureSocket.secure(
              raw,
              host: uri.host,
              onBadCertificate: (cert) =>
                  certPinAccepts(pin: monitor.certSha256, der: cert.der),
            ).timeout(_probeTimeout);
            await secure.close();
          }
        } finally {
          _probeSocket = null;
          await raw.close();
        }
      }
      if (_disposed || _route == 0) return;
      Loggers.app.info('Monitor reachable again at ${_addrAt(0)}');
      _route = 0;
      dio.options.baseUrl = _addr;
    } catch (_) {
      // Still unreachable: stay where requests work.
    } finally {
      _probing = false;
    }
  }

  /// The connection [probePrimary] has open, closed by [dispose].
  RawSocket? _probeSocket;
  void Function()? _probeTailscaleAbort;
  DialCancel? _probeRouteCancel;

  /// The certificate a handshake refused, for [_certErr]. Kept, not taken:
  /// the pin is fixed for this client's life (a changed credential is a new
  /// client), so a certificate refused once is refused on every connection,
  /// and requests failing together all read it.
  X509Certificate? _refusedCert;

  String? get _tailscaleAccountId {
    final id = monitor.tailscaleAccountId?.trim();
    return id == null || id.isEmpty ? null : id;
  }

  TailscaleAccount? _resolveTailscaleAccount() {
    final id = _tailscaleAccountId;
    if (id == null) return null;
    if (tailscaleAccount case final supplied?) {
      if (supplied.id == id) return supplied;
      throw TailscaleErr(
        type: TailscaleErrType.accountNotFound,
        message: 'Tailscale account mismatch: expected $id, got ${supplied.id}',
      );
    }
    final scoped = TailscaleManager.shared.scopedRouteAccount(
      id,
      currentTailscaleScopedRouteToken(id),
    );
    if (!getIt.isRegistered<TailscaleAccountStore>()) {
      if (scoped != null) return scoped;
      throw TailscaleErr(
        type: TailscaleErrType.accountNotFound,
        message: 'Tailscale account not found: $id',
      );
    }
    final account = Stores.tailscaleAccount.fetchOne(id) ?? scoped;
    if (account == null) {
      throw TailscaleErr(
        type: TailscaleErrType.accountNotFound,
        message: 'Tailscale account not found: $id',
      );
    }
    return account;
  }

  /// Trusts what the system trusts, and otherwise only the certificate
  /// [MonitorHttpCredential.certSha256] names — an agent's own self-signed
  /// one, accepted by the user once (`sbm_redfish`'s `cert_pin_accepts`).
  HttpClient _httpClient() {
    final client = HttpClient()
      ..badCertificateCallback = (cert, _, _) {
        if (certPinAccepts(pin: monitor.certSha256, der: cert.der)) return true;
        _refusedCert = cert;
        return false;
      };
    if (transportOpener case final opener?) {
      client.findProxy = (_) => 'DIRECT';
      client.connectionFactory = (uri, _, _) async {
        final useTls = uri.isScheme('https') || uri.isScheme('wss');
        if (!useTls) {
          return LoopbackSocketBridge.startConnect(
            (cancel) => opener(uri, _connectTimeout, cancel),
            bridgeTimeout: _connectTimeout,
          );
        }
        final cancel = DialCancel();
        void Function()? abortTransport;
        SecureSocket? secureSock;
        final secureFuture = () async {
          final transport = await opener(uri, _connectTimeout, cancel);
          if (cancel.isCancelled) {
            transport.destroy();
            throw const DialCancelledException();
          }
          final (:socket, :abort) = await LoopbackSocketBridge.bridge(
            transport,
            timeout: _connectTimeout,
            cancel: cancel,
          );
          abortTransport = abort;
          if (cancel.isCancelled) {
            abort();
            socket.destroy();
            throw const DialCancelledException();
          }
          final handshake = SecureSocket.secure(
            socket,
            host: uri.host,
            onBadCertificate: (cert) {
              if (certPinAccepts(pin: monitor.certSha256, der: cert.der)) {
                return true;
              }
              _refusedCert = cert;
              return false;
            },
          );
          unawaited(
            handshake.then<void>(
              (lateSock) {
                if (cancel.isCancelled) lateSock.destroy();
              },
              onError: (Object _) {},
            ),
          );
          try {
            final secure = await handshake.timeout(
              _connectTimeout,
              onTimeout: () {
                cancel.cancel();
                abort();
                throw TimeoutException(
                  'Route TLS handshake timed out',
                  _connectTimeout,
                );
              },
            );
            secureSock = secure;
            if (cancel.isCancelled) {
              secure.destroy();
              abort();
              throw const DialCancelledException();
            }
            return secure;
          } catch (_) {
            abort();
            rethrow;
          }
        }();
        secureFuture.ignore();
        return ConnectionTask.fromSocket(
          secureFuture,
          () {
            cancel.cancel();
            abortTransport?.call();
            secureSock?.destroy();
          },
        );
      };
      return client;
    }
    if (MonitorDialHooks.current case final hooks?) {
      client.findProxy = (_) => 'DIRECT';
      client.connectionFactory = (uri, _, _) async {
        // Resolved as the real dial does: a missing account fails here.
        final account = _resolveTailscaleAccount();
        final socket = await hooks.connect(
          MonitorDialAttempt(uri: uri, tailscaleAccountId: account?.id),
        );
        return ConnectionTask.fromSocket(Future.value(socket), () {});
      };
      return client;
    }
    if (_tailscaleAccountId != null) {
      client.findProxy = (_) => 'DIRECT';
      client.connectionFactory = (uri, proxyHost, proxyPort) async {
        final account = _resolveTailscaleAccount()!;
        final useTls = uri.isScheme('https') || uri.isScheme('wss');
        final port = uri.hasPort ? uri.port : (useTls ? 443 : 80);
        if (!useTls) {
          return TailscaleManager.shared.startConnect(
            account,
            uri.host,
            port,
            timeout: _connectTimeout,
            stateRoot: tailscaleStateRoot,
          );
        }
        var cancelled = false;
        void Function()? abortTransport;
        SecureSocket? secureSock;
        final secureFuture = () async {
          final (:socket, :abort) = await TailscaleManager.shared
              .connectSocketWithAbort(
                account,
                uri.host,
                port,
                timeout: _connectTimeout,
                stateRoot: tailscaleStateRoot,
              );
          abortTransport = abort;
          if (cancelled) {
            abort();
            throw const SocketException('Connection attempt cancelled');
          }
          final handshake = SecureSocket.secure(
            socket,
            host: uri.host,
            onBadCertificate: (cert) {
              if (certPinAccepts(pin: monitor.certSha256, der: cert.der)) {
                return true;
              }
              _refusedCert = cert;
              return false;
            },
          );
          // Destroy any SecureSocket that completes after timeout or cancel.
          unawaited(
            handshake.then<void>(
              (lateSock) {
                if (cancelled) lateSock.destroy();
              },
              onError: (Object _) {},
            ),
          );
          try {
            final secure = await handshake.timeout(
              _connectTimeout,
              onTimeout: () {
                cancelled = true;
                abort();
                throw TimeoutException(
                  'Tailscale TLS handshake timed out',
                  _connectTimeout,
                );
              },
            );
            secureSock = secure;
            if (cancelled) {
              secure.destroy();
              abort();
              throw const SocketException('Connection attempt cancelled');
            }
            return secure;
          } catch (_) {
            abort();
            rethrow;
          }
        }();
        secureFuture.ignore();
        return ConnectionTask.fromSocket(
          secureFuture,
          () {
            cancelled = true;
            abortTransport?.call();
            secureSock?.destroy();
          },
        );
      };
    }
    return client;
  }

  /// [cause] as the certificate refusal it is, when the handshake refused one.
  MonitorHttpErr? _certErr(Object? cause) {
    final cert = _refusedCert;
    if (cert == null || cause is! HandshakeException) return null;
    final info = certInfoOf(cert);
    final pin = monitor.certSha256;
    final changed = pin != null && pin.isNotEmpty;
    return MonitorHttpErr(
      type: changed ? MonitorHttpErrType.certChanged : MonitorHttpErrType.certUnconfirmed,
      message: info.prettyFingerprint,
      cert: info,
      previousFingerprint: changed ? pin : null,
      nodeId: nodeId,
    );
  }

  /// Performs unauthenticated TCP + TLS + `certSha256` + `/api/v1/health`
  /// verification without sending `/login` credentials — used by `RouteDialer`
  /// so Monitor races verify candidates before authenticating the winner (#2107).
  Future<void> probeHealth({DialCancel? cancel}) async {
    cancel?.throwIfCancelled();
    final cancelToken = CancelToken();
    final disposeCancel = cancel?.listen(() {
      if (!cancelToken.isCancelled) cancelToken.cancel('Dial cancelled');
    });
    try {
      await _checkProtocol(cancelToken: cancelToken);
      cancel?.throwIfCancelled();
    } on DioException catch (e) {
      if (cancel != null && cancel.isCancelled) {
        throw const DialCancelledException();
      }
      _rethrowRouteDialError(e);
      throw _toMonitorHttpErr(e);
    } finally {
      disposeCancel?.call();
    }
  }

  /// Signs into the agent once (called on the winning Monitor candidate after
  /// [probeHealth] succeeds). A client disposed before or during it is not
  /// signed in, and says so.
  Future<void> authenticate() async {
    await _login();
    if (_disposed || _token == null) {
      throw const MonitorHttpErr(type: MonitorHttpErrType.cancelled);
    }
  }

  /// Whether this client has not been disposed and can still serve requests.
  bool get isAlive => !_disposed;

  /// Whether this agent has advertised `stream_half_close` in `/capabilities` (#2117).
  bool get supportsStreamHalfClose => _supportsStreamHalfClose;
  bool _supportsStreamHalfClose = false;

  Future<void> _login() {
    final existing = _loginFuture;
    if (existing != null) return existing;
    final future = _loginImpl();
    _loginFuture = future;
    return future.whenComplete(() {
      if (identical(_loginFuture, future)) _loginFuture = null;
    });
  }

  /// What this device is called in the agent's list of signed-in devices.
  @visibleForTesting
  static String get deviceName => 'ServerBox on ${Pfs.type.name} (${Platform.localHostname})';

  Future<void> _loginImpl() async {
    if (_disposed) return;
    final pwd = monitor.pwd ?? '';
    try {
      await _checkProtocol();
      if (_disposed) return;
      final resp = await MonitorLoginDevices.signingIn(
        monitor.addr,
        nodeId: nodeId,
        abandoned: _abandoned.future,
        (device) async {
          final resp = await _object(
            '/api/v1/login',
            // TODO: drop `username` with `MonitorHttpCredential.legacyUser`.
            post: {'username': ?monitor.legacyUser, 'password': pwd, 'device': ?device, 'name': deviceName},
          );
          if (resp['device'] case final String issued when issued.isNotEmpty) {
            await MonitorLoginDevices.remember(
              monitor.addr,
              issued,
              nodeId: nodeId,
              expectedGeneration: _initialDeviceGen,
            );
          }
          return resp;
        },
      );
      if (_disposed) return;
      final token = resp['token'] as String?;
      if (token == null || token.isEmpty) {
        throw const MonitorHttpErr(
          type: MonitorHttpErrType.loginFailed,
          message: 'Empty token in login response',
        );
      }
      _token = token;
      _session().options.headers['Authorization'] = 'Bearer $token';
    } on DioException catch (e) {
      if (_disposed) return;
      _rethrowRouteDialError(e);
      // An agent from before it had one account wants a user name, and its
      // JSON extractor refuses a body without one before anything else.
      // TODO: remove with `MonitorHttpCredential.legacyUser`.
      final status = e.response?.statusCode;
      if ((status == 400 || status == 422) && '${e.response?.data}'.contains('username')) {
        throw MonitorHttpErr(type: MonitorHttpErrType.agentTooOld, message: l10n.monitorAgentTooOld);
      }
      throw _toMonitorHttpErr(e);
    }
  }

  /// Refuses an agent this app cannot talk to, before signing in to it —
  /// `sbm_parser::protocol::compat` on what `/health` says.
  Future<void> _checkProtocol({CancelToken? cancelToken}) async {
    if (_protocolChecked) return;
    Map<String, dynamic> health = const {};
    try {
      health = await _object('/api/v1/health', cancelToken: cancelToken);
    } on DioException catch (e) {
      // An agent from before `/health` has no such route: too old. Anything
      // else — a proxy's error page, a link that failed — is that error, not
      // a reason to update an agent that may be current.
      if (e.response?.statusCode != 404) rethrow;
    }
    final agent = switch (health['protocol']) {
      final int n => n,
      _ => null,
    };
    final minClient = switch (health['min_client_protocol']) {
      final int n => n,
      _ => null,
    };
    switch (monitorProtocolCompat(agent: agent, minClient: minClient)) {
      case ProtocolCompat.ok:
        _protocolChecked = true;
      case ProtocolCompat.agentTooOld:
        throw MonitorHttpErr(type: MonitorHttpErrType.agentTooOld, message: l10n.monitorAgentTooOld);
      case ProtocolCompat.clientTooOld:
        throw MonitorHttpErr(type: MonitorHttpErrType.clientTooOld, message: l10n.monitorClientTooOld);
    }
  }

  /// A JSON object from [path], or a [MonitorHttpErr] saying what came instead.
  ///
  /// Typed as `dynamic` on the way in and checked here rather than asking Dio
  /// to cast the body for us: that cast runs before the status code is looked
  /// at, so an endpoint the agent does not have — a 404 with a line of text —
  /// surfaced as a type-cast error naming two Dart types, which says nothing
  /// about what went wrong.
  Future<Map<String, dynamic>> _object(
    String path, {
    Object? post,
    Object? put,
    Map<String, dynamic>? query,
    CancelToken? cancelToken,
  }) async {
    final dio = _session();
    final resp = switch ((post, put)) {
      (final Object post, _) => await dio.post<dynamic>(
        path,
        data: post,
        queryParameters: query,
        cancelToken: cancelToken,
      ),
      (_, final Object put) => await dio.put<dynamic>(
        path,
        data: put,
        queryParameters: query,
        cancelToken: cancelToken,
      ),
      _ => await dio.get<dynamic>(
        path,
        queryParameters: query,
        cancelToken: cancelToken,
      ),
    };
    final data = resp.data;
    if (data is Map<String, dynamic>) return data;
    throw MonitorHttpErr(
      type: MonitorHttpErrType.invalidResponse,
      message: data == null || (data is String && data.isEmpty)
          ? 'Empty $path response'
          : '$path answered with ${data.runtimeType}, not a JSON object',
    );
  }

  Future<T> _authed<T>(Future<T> Function() fn) async {
    if (_token == null) {
      await _login();
    }
    final used = _token;
    try {
      return await fn();
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        // Token expired/invalid: re-login once if no other caller has already
        // refreshed it, then retry.
        if (identical(_token, used)) _token = null;
        if (_token == null) await _login();
        try {
          return await fn();
        } on DioException catch (e2) {
          throw _toMonitorHttpErr(e2);
        }
      }
      throw _toMonitorHttpErr(e);
    }
  }

  Future<MonitorMetrics> metrics() {
    return _authed(() async {
      return MonitorMetrics.fromJson(await _object('/api/v1/metrics'));
    });
  }

  /// Mints a read-only, independently revocable credential for a second
  /// device. The normal session token is never handed to one.
  ///
  /// The agent's `expires_at` is returned rather than dropped: these live 90
  /// days, and a caller that keeps the token without keeping the deadline has
  /// no way to renew it before the device it was given to starts answering
  /// 401 with nobody to report it to. Zero when the agent did not say — an
  /// older one — which [ScopedToken] treats as due for renewal.
  Future<({String token, int expiresAt})> issueWatchToken(String clientId) {
    return _authed(() async {
      final resp = await _object(
        '/api/v1/watch-token',
        post: {'client_id': clientId},
      );
      final token = resp['token'] as String?;
      if (token == null || token.isEmpty) {
        throw const MonitorHttpErr(
          type: MonitorHttpErrType.invalidResponse,
          message: 'Empty token in /api/v1/watch-token response',
        );
      }
      final expiresAt = resp['expires_at'];
      return (
        token: token,
        expiresAt: expiresAt is num ? expiresAt.toInt() : 0,
      );
    });
  }

  Future<void> revokeWatchToken(String clientId) {
    return _authed(() async {
      await _session().delete<dynamic>(
        '/api/v1/watch-token',
        data: {'client_id': clientId},
      );
    });
  }

  /// [maxPoints] is how many points to come back with; the agent averages the
  /// window into that many buckets rather than answering with its own default
  /// of 300 for the caller to throw most of away.
  Future<List<MonitorHistoryPoint>> history({
    int minutes = 60,
    int maxPoints = 300,
    DateTime? from,
    DateTime? to,
  }) {
    return _authed(() async {
      // The endpoint answers with a bare JSON array of points, not an
      // envelope object — see `get_metrics_history` in monitor's api/server.rs
      //
      // `from`/`to` name a window outright and the agent ignores `minutes`
      // when they are given; an agent too old for them falls back to it, which
      // is why it is still sent.
      final resp = await _session().get<dynamic>(
        '/api/v1/metrics/history',
        queryParameters: {
          'minutes': minutes,
          'max_points': maxPoints,
          if (from != null) 'from': from.millisecondsSinceEpoch ~/ 1000,
          if (to != null) 'to': to.millisecondsSinceEpoch ~/ 1000,
        },
      );
      final points = resp.data;
      if (points is! List) {
        throw MonitorHttpErr(
          type: MonitorHttpErrType.invalidResponse,
          message:
              '/api/v1/metrics/history answered with '
              '${points.runtimeType}, not a JSON array',
        );
      }
      return points
          .map((p) => MonitorHistoryPoint.fromJson(p as Map<String, dynamic>))
          .toList();
    });
  }

  /// Runs one command on the agent's machine and collects what it printed.
  ///
  /// [cmd] is handed to a POSIX shell, so it may be a pipeline or a script.
  /// [stdin] is written before the command's input closes — a sudo password
  /// with no terminal to type it into. The agent caps output and running time
  /// and reports when it had to; see [MonitorExecOutput].
  ///
  /// Answers 403 when the agent refuses this connection (plaintext HTTP
  /// without its `allow_insecure`), which it re-checks per request: what
  /// `/capabilities` said earlier decides what the app *offers*, not what the
  /// agent allows.
  Future<MonitorExecOutput> exec(
    String cmd, {
    String? stdin,
    Map<String, String>? env,
  }) {
    return _authed(() async {
      try {
        return MonitorExecOutput.fromJson(
          await _object(
            '/api/v1/exec',
            post: {
              'cmd': cmd,
              'stdin': ?stdin,
              if (env != null && env.isNotEmpty) 'env': env,
            },
          ),
        );
      } on DioException catch (e) {
        // Both are told apart from a generic failure because they are the ones
        // the user can do something about, and because retrying neither will
        // ever help.
        switch (e.response?.statusCode) {
          case 403:
            // Typed rather than worded: a caller has to tell "the agent said
            // no" from "the agent could not be reached", and only the type
            // survives being wrapped on the way up.
            throw const MonitorHttpErr(
              type: MonitorHttpErrType.notGranted,
              message:
                  'The Monitor refuses to run commands over this '
                  'connection.',
            );
          case 404:
            throw MonitorHttpErr(
              type: MonitorHttpErrType.unknown,
              message:
                  'This Monitor has no command endpoint. It is older '
                  'than this app expects; update the Monitor.\n$e',
            );
          default:
            rethrow;
        }
      }
    });
  }

  // --------------------------------------------------------------- files
  //
  // `/api/v1/fs/*`, which the agent serves only when its operator switched it
  // on and named the directories it may reach. Every path is absolute and is
  // resolved against those roots on the agent's side; nothing here has to
  // sanitise one, and nothing here should try — a second opinion about what a
  // path means is how the two ends stop agreeing.

  /// The directories this agent will serve at all.
  ///
  /// Asked rather than assumed: the roots are its operator's decision, they are
  /// the only paths any other call here can succeed on, and a browser that does
  /// not know them can only start at `/` and be refused.
  Future<List<String>> fsRoots() {
    return _authed(() async {
      final resp = await _object('/api/v1/fs/roots');
      final roots = resp['roots'];
      if (roots is! List) {
        throw MonitorHttpErr(
          type: MonitorHttpErrType.invalidResponse,
          message:
              '/api/v1/fs/roots answered with '
              '${roots.runtimeType}, not a JSON array',
        );
      }
      return roots.whereType<String>().toList();
    });
  }

  /// One directory, as the agent's `EntryView` describes it.
  Future<List<MonitorFsEntry>> fsList(String path) {
    return _authed(() async {
      // A bare JSON array, like `/metrics/history`.
      final resp = await _session().get<dynamic>(
        '/api/v1/fs/list',
        queryParameters: {'path': path},
      );
      final entries = resp.data;
      if (entries is! List) {
        throw MonitorHttpErr(
          type: MonitorHttpErrType.invalidResponse,
          message:
              '/api/v1/fs/list answered with '
              '${entries.runtimeType}, not a JSON array',
        );
      }
      return [for (final e in entries.cast<Map<String, dynamic>>()) MonitorFsEntry.fromJson(e)];
    });
  }

  /// One entry, or null where there is nothing there.
  ///
  /// The agent answers 404 both for absent and for out-of-bounds, on purpose:
  /// telling those apart would let a caller map the filesystem one status code
  /// at a time. Null therefore means "nothing you can have", which is the same
  /// thing from here.
  Future<MonitorFsEntry?> fsStat(String path) {
    return _authed(() async {
      try {
        return MonitorFsEntry.fromJson(await _object('/api/v1/fs/stat', query: {'path': path}));
      } on DioException catch (e) {
        if (e.response?.statusCode == 404) return null;
        rethrow;
      }
    });
  }

  /// The bytes, from [offset].
  ///
  /// Streamed rather than collected: this is the path that has to move a file
  /// bigger than the app is willing to hold.
  Future<Stream<List<int>>> fsRead(
    String path, {
    int offset = 0,
    CancelToken? cancel,
  }) {
    return _authed(() async {
      final resp = await _session().get<ResponseBody>(
        '/api/v1/fs/read',
        cancelToken: cancel,
        queryParameters: {'path': path, if (offset > 0) 'offset': offset},
        options: Options(responseType: ResponseType.stream),
      );
      final body = resp.data;
      if (body == null) {
        throw const MonitorHttpErr(
          type: MonitorHttpErrType.invalidResponse,
          message: 'Empty /api/v1/fs/read response',
        );
      }
      // A body cut short fails as the request would have. Once [cancel] has
      // fired, whatever ends the body is that: a last lease's close drops the
      // connection before Dio reports the cancel.
      return body.stream
          .cast<List<int>>()
          .transform(
            StreamTransformer<List<int>, List<int>>.fromHandlers(
              handleError: (e, s, sink) => sink.addError(switch (e) {
                _ when cancel?.isCancelled ?? false => const MonitorHttpErr(
                  type: MonitorHttpErrType.cancelled,
                ),
                final DioException e => _toMonitorHttpErr(e),
                _ => e,
              }, s),
            ),
          );
    });
  }

  /// Sends the byte stream opened by [open] to [path]. The agent stages it and
  /// renames, so a write that dies halfway leaves no half-file under the
  /// destination's name.
  ///
  /// Passing [open] as a factory lets [_authed] open a fresh stream if the
  /// token expires and the PUT has to retry after re-signing in.
  ///
  /// With [ifVersion], the `version` the caller last saw: a file changed
  /// since is left alone and this throws [MonitorHttpErrType.modified].
  /// [noReplace] is as in [fsRename].
  ///
  /// Answers the `version` the write left, or null from an agent that does
  /// not report one.
  Future<String?> fsWrite(
    String path,
    Stream<List<int>> Function() open, {
    int? size,
    String? ifVersion,
    bool noReplace = false,
    CancelToken? cancel,
  }) => _authed(() async {
    final resp = await _session().put<dynamic>(
      '/api/v1/fs/write',
      queryParameters: {
        'path': path,
        'if_version': ?ifVersion,
        if (noReplace) 'no_replace': true,
      },
      data: open(),
      cancelToken: cancel,
      options: Options(
        // Dio will not set one for a stream, and the agent needs to know
        // where the body ends. Null sends it chunked, which the agent reads
        // to completion either way.
        headers: {
          'content-type': 'application/octet-stream',
          'content-length': ?size,
        },
      ),
    );
    final answer = resp.data;
    return answer is Map ? answer['version'] as String? : null;
  });

  Future<void> fsMkdir(String path) =>
      _fsAct('/api/v1/fs/mkdir', {'path': path});

  /// With [noReplace], an occupied [to] is refused with
  /// [MonitorHttpErrType.conflict] — by an agent listing `fs_no_replace`; an
  /// older one ignores it.
  Future<void> fsRename(String from, String to, {bool noReplace = false}) =>
      _fsAct('/api/v1/fs/rename', {
        'from': from,
        'to': to,
        if (noReplace) 'no_replace': true,
      });

  Future<void> fsChmod(String path, int mode) =>
      _fsAct('/api/v1/fs/chmod', {'path': path, 'mode': mode});

  /// One of the endpoints that answers 200 and nothing else.
  ///
  /// Not [_object], which requires a JSON object and would turn every
  /// successful mkdir into "Empty /api/v1/fs/mkdir response" — a failure
  /// reported for an operation that worked, with the browser then skipping the
  /// refresh that would have shown it did.
  Future<void> _fsAct(String path, Map<String, Object?> body) {
    return _authed(() async {
      await _session().post<dynamic>(path, data: body);
    });
  }

  Future<void> fsRemove(String path, {bool recursive = false}) {
    return _authed(() async {
      await _session().request<dynamic>(
        '/api/v1/fs/remove',
        data: {'path': path, 'recursive': recursive},
        options: Options(method: 'DELETE'),
      );
    });
  }

  // ------------------------------------------------------------ web apps
  //
  // `/api/v1/stacks*`: the web apps the agent deployed, any account.

  /// The deployed web apps, in the agent's order.
  Future<List<MonitorWebApp>> stacks() => _authed(
    () async => MonitorWebApp.deployed(await _object('/api/v1/stacks')),
  );

  /// A single-use ticket into web app [id] through the agent's proxy, which
  /// a browser takes within seconds ([MonitorStackEntry.uri]).
  Future<MonitorStackEntry> stackEnter(String id) => _authed(
    () async => MonitorStackEntry.fromJson(
      await _object('/api/v1/stacks/${Uri.encodeComponent(id)}/enter', post: const {}),
    ),
  );

  /// The agent's address, which a proxy without a host of its own shares.
  Uri get agentUri => Uri.parse(_addr);

  // ------------------------------------------------------------ desk apps
  //
  // `/api/v1/apps`: the apps installed on the agent's desk, any account.

  /// The approved desk apps, in the agent's order.
  Future<List<MonitorDeskApp>> deskApps() => _authed(
    () async => MonitorDeskApp.approved(await _object('/api/v1/apps')),
  );

  // ------------------------------------------------------------ overview
  //
  // What the Monitor tab reads beside the apps: the rules firing now, the
  // notifications, the audit log, and what is signed in and open.

  /// The monitoring rules firing at the agent's last check.
  Future<MonitorAlerts> alerts() => _authed(
    () async => MonitorAlerts.fromJson(await _object('/api/v1/alerts')),
  );

  /// Whether a newer agent is released, and how this one is updated; with
  /// [check], the agent reads its releases again first.
  Future<MonitorUpdate> update({bool check = false}) => _authed(
    () async => MonitorUpdate.fromJson(await _object('/api/v1/update', query: {if (check) 'check': 1})),
  );

  /// Starts the agent's update (`POST /api/v1/update/run`): it runs apart
  /// from the agent and outlives its restart; [update] then says how it goes.
  /// [password] is sudo's, where the agent `needsPassword`.
  Future<void> startUpdate({String? password}) => _authed(() async {
    await _session().post<dynamic>('/api/v1/update/run', data: {'password': ?password});
  });

  /// The newest [limit] notifications, and how many are unread.
  Future<MonitorNotices> notices({int limit = 100}) => _authed(
    () async => MonitorNotices.fromJson(
      await _object('/api/v1/desk/notifications', query: {'limit': limit}),
    ),
  );

  /// Marks [ids] read, or every notification with [all].
  Future<void> markNoticesRead({List<int> ids = const [], bool all = false}) => _authed(() async {
    await _session().post<dynamic>(
      '/api/v1/desk/notifications/read',
      data: {'ids': ids, 'all': all},
    );
  });

  /// A page of the audit log, newest first: rows older than [before], of one
  /// [kind] and [result] when given. Over a link the account may act on only.
  Future<MonitorAuditPage> audit({int? before, String? kind, String? result, int limit = 100}) => _authed(
    () async => MonitorAuditPage.fromJson(
      await _object(
        '/api/v1/audit',
        query: {'limit': limit, 'before': ?before, 'kind': ?kind, 'result': ?result},
      ),
    ),
  );

  /// Terminal sessions, connections, watch tokens and signed-in devices.
  Future<MonitorLive> live() => _authed(
    () async => MonitorLive.fromJson(await _object('/api/v1/live')),
  );

  Future<void> endSession(String id) => _authed(() async {
    await _session().delete<dynamic>('/api/v1/live/sessions/${Uri.encodeComponent(id)}');
  });

  Future<void> endConnection(String id) => _authed(() async {
    await _session().delete<dynamic>('/api/v1/live/connections/${Uri.encodeComponent(id)}');
  });

  /// Forgets a signed-in device: its next sign-in is a new device's. It does
  /// not sign it out; a new password does.
  Future<void> forgetDevice(int id) => _authed(() async {
    await _session().delete<dynamic>('/api/v1/live/devices/$id');
  });

  // ------------------------------------------------------------ settings
  //
  // The agent's own configuration, not this app's record of the server. Two
  // endpoints rather than one: a notification channel holds a credential the
  // agent will not disclose, and keeping that on its own save means an edit to
  // an interval can never be what drops one. See `monitor_push.dart`.

  Future<MonitorSettings> settings() {
    return _authed(() async {
      return MonitorSettings.fromJson(await _object('/api/v1/settings'));
    });
  }

  /// Replaces every field the payload names. Nothing here merges: the agent
  /// takes the whole whitelist at once, so [settings] must be what was loaded
  /// with the edits applied.
  Future<void> saveSettings(MonitorSettings settings) {
    return _authed(() async {
      await _session().put<dynamic>(
        '/api/v1/settings',
        data: settings.toPayload(),
      );
    });
  }

  Future<MonitorPushList> push() {
    return _authed(() async {
      return MonitorPushList.fromJson(await _object('/api/v1/push'));
    });
  }

  // ------------------------------------------------------------- MCP tokens
  //
  // Credentials and global permission ceiling for MCP clients (`/api/v1/api-tokens*`, #1681).

  String get mcpEndpointUrl =>
      '${monitor.addr.trim().replaceAll(RegExp(r'/+$'), '')}/api/v1/mcp';

  Future<MonitorMcpPolicy> mcpPolicy() {
    return _authed(() async {
      final json = await _object('/api/v1/api-tokens/policy');
      return MonitorMcpPolicy.fromJson(json);
    });
  }

  Future<MonitorMcpPolicy> saveMcpPolicy({
    required List<String> scopes,
    required MonitorMcpCommandPolicy commands,
  }) {
    return _authed(() async {
      final json = await _object(
        '/api/v1/api-tokens/policy',
        put: {
          'scopes': scopes,
          'commands': commands.toJson(),
        },
      );
      return MonitorMcpPolicy.fromJson(json);
    });
  }

  Future<List<MonitorApiToken>> apiTokens() {
    return _authed(() async {
      final data = (await _session().get<dynamic>('/api/v1/api-tokens')).data;
      return MonitorApiToken.listFrom(data);
    });
  }

  /// Mints a token, shown this once. [days] defaults to 90 and maxes at 3650.
  Future<({MonitorApiToken token, String value})> createApiToken({
    required String name,
    required String password,
    List<String>? scopes,
    MonitorMcpCommandPolicy? commands,
    int? days,
  }) {
    return _authed(() async {
      final json = await _object(
        '/api/v1/api-tokens',
        post: {
          'name': name,
          'password': password,
          'scopes': ?scopes,
          'commands': ?commands?.toJson(),
          'days': ?days,
        },
      );
      return (
        token: MonitorApiToken.fromJson(json),
        value: json['token_value'] as String? ?? '',
      );
    });
  }

  Future<MonitorApiToken> updateApiToken(
    int id, {
    required String name,
    required List<String> scopes,
    required MonitorMcpCommandPolicy commands,
  }) {
    return _authed(() async {
      final json = await _object(
        '/api/v1/api-tokens/$id',
        put: {
          'name': name,
          'scopes': scopes,
          'commands': commands.toJson(),
        },
      );
      return MonitorApiToken.fromJson(json);
    });
  }

  Future<void> revokeApiToken(int id) => _authed(() async {
    await _session().delete<dynamic>('/api/v1/api-tokens/$id');
  });

  // ------------------------------------------------------------- account
  //
  // One account, signed in with its password — `docs/src/content/docs/development/monitor-agent.md`.

  /// Changes this account's own password. The app keeps logging in with the
  /// one it has stored, so a caller updates that as well.
  Future<void> changeOwnPassword({
    required String currentPassword,
    required String newPassword,
  }) {
    return _authed(() async {
      await _session().put<dynamic>(
        '/api/v1/me/password',
        data: {
          'current_password': currentPassword,
          'new_password': newPassword,
        },
      );
    });
  }

  // ---------------------------------------------------------------------------
  // Agent mode (`/api/v1/agent*`)

  /// The account's tasks, newest change first: [limit] of them after the
  /// cursor [before] (a page's `next`), only those whose title or last line
  /// has [query]; every one without a [limit]. An agent from before paging
  /// ignores the three and answers them all, with no `next`.
  Future<MonitorAgentFlows> agentFlows({int? limit, String? before, String? query}) => _authed(
    () async => MonitorAgentFlows.fromJson(
      await _object(
        '/api/v1/agent/flows',
        query: {'limit': ?limit, 'before': ?before, if (query != null && query.isNotEmpty) 'q': query},
      ),
    ),
  );

  /// Task [id] with its conversation.
  Future<MonitorAgentDetail> agentFlow(String id) => _authed(
    () async => MonitorAgentDetail.fromJson(
      await _object('/api/v1/agent/flows/${Uri.encodeComponent(id)}'),
    ),
  );

  /// Starts a task; [mode] null is the admin's default, [model] and
  /// [thinkingLevel] null the machine's. [files] are upload ids
  /// ([agentUpload]).
  Future<MonitorAgentFlow> agentStart(
    String prompt, {
    LlmPermissionMode? mode,
    List<String> files = const [],
    MonitorAgentModel? model,
    String? thinkingLevel,
  }) => _authed(
    () async => MonitorAgentFlow.fromJson(
      await _object(
        '/api/v1/agent/flows',
        post: {
          'prompt': prompt,
          'mode': ?mode?.name,
          if (files.isNotEmpty) 'files': files,
          'model': ?model?.toJson(),
          'thinkingLevel': ?thinkingLevel,
        },
      ),
    ),
  );

  /// Says [text] to task [id]: the next turn while it runs, an edit or an
  /// answer while it waits, a new run once it is done. [files] are upload ids
  /// ([agentUpload]); [model] and [thinkingLevel] hold from then on.
  Future<MonitorAgentFlow> agentReply(
    String id,
    String text, {
    List<String> files = const [],
    MonitorAgentModel? model,
    String? thinkingLevel,
  }) => _authed(
    () async => MonitorAgentFlow.fromJson(
      await _object(
        '/api/v1/agent/flows/${Uri.encodeComponent(id)}/reply',
        post: {
          'text': text,
          if (files.isNotEmpty) 'files': files,
          'model': ?model?.toJson(),
          'thinkingLevel': ?thinkingLevel,
        },
      ),
    ),
  );

  /// What a task may run with: the models and thinking levels there are.
  Future<MonitorAgentChoices> agentChoices() => _authed(
    () async => MonitorAgentChoices.fromJson(await _object('/api/v1/agent/choices')),
  );

  /// How the server's Agent tasks have their commands approved.
  Future<LlmPermissionsView> agentPermissions() => _authed(
    () async => LlmPermissionsView.fromJson(await _object('/api/v1/agent/permissions')),
  );

  /// Replaces [agentPermissions] with [p]; answers what the agent kept.
  Future<LlmPermissionsView> saveAgentPermissions(LlmPermissions p) => _authed(
    () async => LlmPermissionsView.fromJson(
      await _object('/api/v1/agent/permissions', put: p.toJson()),
    ),
  );

  /// The most one attachment may be, as the agent takes it.
  static const agentUploadMax = 20 << 20;

  /// Sends [file] for a task the next message names; answers its id. Read
  /// as it is sent, not held whole.
  Future<String> agentUpload(File file, {String? mime}) async {
    final size = await file.length();
    if (size > agentUploadMax) {
      throw const MonitorHttpErr(type: MonitorHttpErrType.badRequest, message: 'tooLarge');
    }
    final name = file.uri.pathSegments.lastOrNull ?? 'file';
    // An image goes to the model as one only under its own type.
    final type = mime ?? await file.mimeType ?? 'application/octet-stream';
    return _authed(() async {
      final resp = await _session().post<dynamic>(
        '/api/v1/agent/files',
        queryParameters: {'name': name},
        data: file.openRead(),
        options: Options(
          headers: {
            Headers.contentLengthHeader: size,
            Headers.contentTypeHeader: type,
          },
        ),
      );
      final id = resp.data is Map ? resp.data['id'] : null;
      if (id is! String) {
        throw const MonitorHttpErr(type: MonitorHttpErrType.invalidResponse, message: 'No id in /api/v1/agent/files response');
      }
      return id;
    });
  }

  /// Answers [pendingId] that task [id] waits on.
  Future<void> agentAnswer(
    String id,
    String pendingId,
    MonitorAgentAnswer answer,
  ) => _authed(() async {
    await _session().post<dynamic>(
      '/api/v1/agent/flows/${Uri.encodeComponent(id)}/answer',
      data: answer.toJson(pendingId),
    );
  });

  Future<void> agentStop(String id) => _authed(() async {
    await _session().post<dynamic>('/api/v1/agent/flows/${Uri.encodeComponent(id)}/stop');
  });

  Future<void> agentDelete(String id) => _authed(() async {
    await _session().delete<dynamic>('/api/v1/agent/flows/${Uri.encodeComponent(id)}');
  });

  /// The account's Agent mode events (`flow`, `removed`, `pending`, `output`,
  /// `event`, `resync`), until the agent ends the stream or the
  /// subscription is cancelled. The agent pings every 25 s, so a stream
  /// silent for longer than [_eventsSilence] is gone.
  Stream<MonitorAgentEvent> agentEvents() {
    // Cancelling the stream ends the request at once. An `async*` body would
    // reach its `finally` only at its next `yield`, which an idle agent,
    // sending only `: ping`, never gives it.
    final cancel = CancelToken();
    StreamSubscription<String>? frames;
    late final StreamController<MonitorAgentEvent> out;
    out = StreamController(
      onListen: () async {
        try {
          final body = await _authed(() async {
            final resp = await _session().get<ResponseBody>(
              '/api/v1/agent/events',
              cancelToken: cancel,
              options: Options(responseType: ResponseType.stream, receiveTimeout: _eventsSilence),
            );
            return resp.data;
          });
          if (body == null || cancel.isCancelled) {
            // Cancelled while the headers arrived: the body still holds the
            // connection until it is cancelled.
            if (body != null) unawaited(body.stream.listen(null).cancel());
            return unawaited(out.close());
          }
          var pending = '';
          frames = body.stream.cast<List<int>>().transform(utf8.decoder).listen(
            (chunk) {
              pending += chunk.replaceAll('\r\n', '\n');
              for (var end = pending.indexOf('\n\n'); end >= 0; end = pending.indexOf('\n\n')) {
                final frame = pending.substring(0, end);
                pending = pending.substring(end + 2);
                if (sseData(frame) case final raw?) {
                  if (MonitorAgentEvent.fromJson(raw) case final event?) {
                    out.add(event);
                  }
                }
              }
            },
            // `cancelOnError` skips `onDone`: the error ends the stream too.
            onError: (Object e, StackTrace s) {
              if (!cancel.isCancelled) out.addError(e, s);
              unawaited(out.close());
            },
            onDone: out.close,
            cancelOnError: true,
          );
        } catch (e, s) {
          // After a cancel nothing listens, and the cancel is the reason.
          if (!cancel.isCancelled) out.addError(e, s);
          unawaited(out.close());
        }
      },
      onCancel: () async {
        cancel.cancel();
        try {
          await frames?.cancel();
        } catch (_) {
          // The connection the cancel closed.
        }
      },
    );
    return out.stream;
  }

  static const _eventsSilence = Duration(seconds: 75);

  /// The JSON object an event-stream frame carries in its `data:` lines; null
  /// for a comment (`: ping`) or anything else.
  @visibleForTesting
  static Map<String, dynamic>? sseData(String frame) {
    final data = [
      for (final line in const LineSplitter().convert(frame))
        if (line.startsWith('data:')) line.substring(5).trimLeft(),
    ].join('\n');
    if (data.isEmpty) return null;
    try {
      final v = json.decode(data);
      return v is Map<String, dynamic> ? v : null;
    } on FormatException {
      return null;
    }
  }

  /// What a refusal means, from its status and the agent's
  /// `{"error": code, "message": ...}` body; null for a 401 and for anything
  /// that is not one of these.
  @visibleForTesting
  static MonitorHttpErr? accessErr(int? status, Object? body) {
    final code = body is Map ? body['error'] : null;
    final said = body is Map ? body['message'] : null;
    final type = switch ((status, code)) {
      (403, 'reauth') => MonitorHttpErrType.reauth,
      (403, 'sudo_password') => MonitorHttpErrType.sudoRefused,
      // The agent's transport check (`authz::Why::InsecureTransport`): only
      // the link changes this answer, as for `/exec` and `/ws-ticket`.
      (403, _) when said == 'insecure_transport' => MonitorHttpErrType.notGranted,
      (409, _) => MonitorHttpErrType.conflict,
      (403, _) => MonitorHttpErrType.forbidden,
      (404, _) => MonitorHttpErrType.notFound,
      (400, _) => MonitorHttpErrType.badRequest,
      _ => null,
    };
    if (type == null) return null;
    return MonitorHttpErr(
      type: type,
      message: said is String && said.isNotEmpty ? said : '$status $code',
    );
  }

  /// Answers with the saved set read back, not with what was sent: after a
  /// reorder the `from_index` positions an editor needs next are the new ones.
  Future<MonitorPushList> savePush(MonitorPushList pushes) {
    return _authed(() async {
      final resp = await _session().put<dynamic>(
        '/api/v1/push',
        data: pushes.toPayload(),
      );
      final data = resp.data;
      if (data is! Map<String, dynamic>) {
        throw MonitorHttpErr(
          type: MonitorHttpErrType.invalidResponse,
          message:
              '/api/v1/push answered with ${data.runtimeType}, '
              'not a JSON object',
        );
      }
      return MonitorPushList.fromJson(data);
    });
  }

  /// Sends one notification through [entry] as it stands, saved or not.
  ///
  /// A withheld credential is resolved against `entry.fromIndex` on the
  /// agent's side, so a channel can be tested without the app ever holding its
  /// key. [message] travels with the request so it arrives in the user's
  /// language; the agent caps its length.
  Future<MonitorPushTestResult> testPush(
    MonitorPushEntry entry,
    String message,
  ) {
    return _authed(() async {
      return MonitorPushTestResult.fromJson(
        await _object(
          '/api/v1/push/test',
          post: {'push': entry.toJson(), 'message': message},
        ),
      );
    });
  }

  /// Opens the agent's terminal endpoint and returns the raw WebSocket.
  ///
  /// The agent runs the shell itself; what travels here is PTY bytes and
  /// control JSON in the clear, so it refuses plaintext links that are not
  /// loopback. See `MonitorShellBackend` for the protocol spoken over it.
  Future<WebSocket> openTerminal({Duration? timeout}) =>
      _openWs(timeout: timeout);

  /// Opens the agent's TCP relay and returns the raw WebSocket.
  ///
  /// The connection itself is asked for over the socket rather than in the URL
  /// — the address is the operator's own network and there is no reason to
  /// write it into every access log between here and the agent. See
  /// `MonitorTunnelChannel` for the protocol spoken over it.
  Future<WebSocket> openStream({Duration? timeout}) =>
      _openWs(timeout: timeout, purpose: 'stream', path: '/api/v1/stream/ws');

  /// Opens the agent's listener endpoint and returns the raw WebSocket: the
  /// control socket of a remote port forward. See `MonitorRemoteListener` for
  /// the protocol spoken over it.
  Future<WebSocket> openListen({Duration? timeout}) =>
      _openWs(timeout: timeout, purpose: 'listen', path: '/api/v1/listen/ws');

  /// What this agent will accept right now, and what it runs on.
  ///
  /// Reports what the agent will *do*, not what its config asks for — the
  /// transport check is already folded into `access`, so a caller can hide an
  /// entry rather than offer one that answers 403.
  Future<MonitorCapabilities> capabilities() {
    return _authed(() async {
      final caps = MonitorCapabilities.fromJson(
        await _object('/api/v1/capabilities'),
      );
      _supportsStreamHalfClose =
          caps.features.contains(MonitorFeature.streamHalfClose);
      return caps;
    });
  }

  /// Takes a single-use ticket, then upgrades.
  ///
  /// Where the terminal upgrade is opened, carrying no ticket.
  ///
  /// Split out, and paired with [terminalWsProtocol], because this is one half
  /// of a contract whose other half is in another language: the agent reads
  /// the ticket in `api/ws/terminal.rs` and the panel sends it from
  /// `frontend/src/lib/terminal.svelte.ts`. The panel's two functions are
  /// shaped this way for the same reason and are tested the same way — this
  /// side had it inline and untested, which is how it went on sending
  /// `?ticket=` for a release after the agent stopped reading it.
  ///
  /// Scheme compared case-insensitively: `Uri.parse` lowercases it, but [addr]
  /// is whatever the user typed, and reading `HTTPS://` as plaintext would
  /// dial `ws://` at a TLS port and hang.
  @visibleForTesting
  static Uri terminalWsUrl(String addr) =>
      _wsUrl(addr, '/api/v1/terminal/ws');

  /// The relay's upgrade URL. Same contract, one endpoint further along.
  @visibleForTesting
  static Uri streamWsUrl(String addr) => _wsUrl(addr, '/api/v1/stream/ws');

  static Uri _wsUrl(String addr, String path) {
    // Rebuilt rather than `.replace`d: an empty `queryParameters` map is a
    // query, so the URL came out with a bare `?` on the end — the same
    // cosmetic half of the bug the empty fragment used to be.
    final base = Uri.parse(addr);
    return Uri(
      scheme: addr.toLowerCase().startsWith('https') ? 'wss' : 'ws',
      userInfo: base.userInfo,
      host: base.host,
      port: base.hasPort ? base.port : null,
      path: path,
    );
  }

  /// What the agent reads the ticket out of — `TICKET_PROTOCOL_PREFIX` in
  /// `monitor/src/api/ws/terminal.rs`, and `terminalWsProtocol` in the panel.
  /// All three have to say the same thing.
  @visibleForTesting
  static String terminalWsProtocol(String ticket) => 'sbm-ticket.$ticket';

  /// A browser can't put a bearer token on a WebSocket handshake, so the agent
  /// authorises upgrades with a short-lived, single-use ticket instead.
  ///
  /// [purpose] and [path] are the two halves of which endpoint this is; the
  /// ticket carries the first and the agent checks it against the second, so a
  /// ticket minted for one is refused at the other.
  Future<WebSocket> _openWs({
    Duration? timeout,
    String purpose = 'terminal',
    String path = '/api/v1/terminal/ws',
  }) {
    return _authed(() async {
      final Map<String, dynamic> resp;
      try {
        resp = await _object('/api/v1/ws-ticket', post: {'purpose': purpose});
      } on DioException catch (e) {
        // The agent mints a ticket only over a connection it serves, so a 403
        // here is its transport check speaking — what a caller that has not
        // read `/capabilities` yet learns instead, and must be able to tell
        // from a link that failed.
        if (e.response?.statusCode != 403) rethrow;
        final body = e.response?.data;
        final said = body is Map ? body['error'] : null;
        throw MonitorHttpErr(
          type: MonitorHttpErrType.notGranted,
          message: said is String && said.isNotEmpty
              ? 'The Monitor refused: $said'
              : 'The Monitor refused the $purpose endpoint',
        );
      }
      final ticket = resp['ticket'] as String?;
      if (ticket == null || ticket.isEmpty) {
        throw const MonitorHttpErr(
          type: MonitorHttpErrType.invalidResponse,
          message: 'Empty ticket in /api/v1/ws-ticket response',
        );
      }

      final WebSocket socket;
      final client = _httpClient();
      var connected = false;
      try {
        socket = await WebSocket.connect(
            _wsUrl(_addr, path).toString(),
            // The ticket rides the subprotocol, not the query string. A URL is
            // what every access log, proxy and error message writes down, and
            // this one authorises a shell — the agent stopped reading
            // `?ticket=` for that reason and answers 401 to anything that
            // still sends it that way.
            protocols: [terminalWsProtocol(ticket)],
            headers: {MonitorProtocol.header: '${MonitorProtocol.current}'},
            // The same endpoint the status poll uses, so it trusts the same
            // certificate.
            customClient: client,
          ).timeout(
            timeout ?? const Duration(seconds: 15),
            onTimeout: () => throw MonitorHttpErr(
              type: MonitorHttpErrType.net,
              message: 'Timed out opening the monitor $purpose',
            ),
          );
        connected = true;
      } on HandshakeException catch (e) {
        throw _certErr(e) ??
            MonitorHttpErr(type: MonitorHttpErrType.net, message: '$e');
      } on TailscaleErr catch (e) {
        throw MonitorHttpErr(type: MonitorHttpErrType.net, message: e.message);
      } on SocketException catch (e) {
        throw MonitorHttpErr(type: MonitorHttpErrType.net, message: '$e');
      } on WebSocketException catch (e) {
        throw MonitorHttpErr(type: MonitorHttpErrType.net, message: '$e');
      } on HttpException catch (e) {
        throw MonitorHttpErr(type: MonitorHttpErrType.net, message: '$e');
      } finally {
        client.close(force: !connected);
      }
      return socket;
    });
  }

  void dispose() {
    _disposed = true;
    if (!_abandoned.isCompleted) _abandoned.complete();
    _dio?.close(force: true);
    _dio = null;
    unawaited(_probeSocket?.close());
    _probeSocket = null;
    _probeTailscaleAbort?.call();
    _probeTailscaleAbort = null;
    _probeRouteCancel?.cancel();
    _probeRouteCancel = null;
    _token = null;
    _loginFuture = null;
  }

  /// Whether this client was built from the same monitor connection config
  /// as [other] — used to decide whether a cached client can be reused
  /// across refreshes or must be rebuilt (and re-logged-in) instead.
  bool matches(
    MonitorHttpCredential other, {
    TailscaleAccount? tailscaleAccount,
    String? tailscaleStateRoot,
  }) =>
      monitor == other &&
      this.tailscaleAccount == tailscaleAccount &&
      this.tailscaleStateRoot == tailscaleStateRoot;

  static void _rethrowRouteDialError(DioException e) {
    final err = e.error;
    if (err is NodeDialFailure ||
        err is RouteConfigurationException ||
        err is ProxyDenialException ||
        err is DialCancelledException) {
      Error.throwWithStackTrace(err!, e.stackTrace);
    }
  }

  MonitorHttpErr _toMonitorHttpErr(DioException e) {
    if (_certErr(e.error) case final err?) return err;
    if (e.error case final TailscaleErr tsErr) {
      return MonitorHttpErr(type: MonitorHttpErrType.net, message: tsErr.message);
    }
    // A hop of the route ([transportOpener]) that could not carry the
    // connection; a refused credential or a bad config is not the network.
    if (e.error case final NodeDialFailure f
        when f.failureClass == DialFailureClass.unreachable) {
      return MonitorHttpErr(type: MonitorHttpErrType.net, message: '${f.error}');
    }
    if (e.type == DioExceptionType.cancel) {
      return const MonitorHttpErr(type: MonitorHttpErrType.cancelled);
    }
    if (e.type == DioExceptionType.connectionError ||
        e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.sendTimeout ||
        e.type == DioExceptionType.receiveTimeout) {
      // The cause, never Dio's paragraph about it, which is advice to the
      // developer: a timeout has no cause of its own.
      return MonitorHttpErr(
        type: MonitorHttpErrType.net,
        message: switch (e) {
          DioException(error: final cause?) => '$cause',
          DioException(type: DioExceptionType.connectionError) => libL10n.fail,
          _ => libL10n.timedOut,
        },
      );
    }
    final status = e.response?.statusCode;
    final data = e.response?.data;
    final said = data is Map ? data['message'] ?? data['reason'] ?? data['error'] : null;
    final message = [
      if (status != null) 'HTTP $status',
      if (said is String && said.isNotEmpty) said else ?e.message,
    ].join(': ');
    if (status == 401) {
      return MonitorHttpErr(type: MonitorHttpErrType.auth, message: message);
    }
    if (status == 426) {
      return MonitorHttpErr(type: MonitorHttpErrType.clientTooOld, message: message);
    }
    if (status == 409 && data is Map && data['error'] == 'modified') {
      return MonitorHttpErr(type: MonitorHttpErrType.modified, message: message);
    }
    // Every endpoint maps a refusal the same way.
    return accessErr(status, data) ??
        MonitorHttpErr(type: MonitorHttpErrType.unknown, message: message);
  }
}

/// `sbm_parser::protocol` as this app speaks it, read once.
abstract final class MonitorProtocol {
  static final header = monitorProtocolHeader();
  static final current = monitorProtocol();
}
