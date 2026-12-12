import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';
import 'package:server_box/core/route/dial_cancel.dart';
import 'package:server_box/core/route/failures.dart';
import 'package:server_box/core/route/route_transport.dart';
import 'package:server_box/core/ssh/socks5.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/route/node.dart' show ProxyNode, ProxyType;
import 'package:server_box/data/model/server/ssh_proxy.dart';

/// An [SSHSocket] tunnelled through a SOCKS5 (RFC 1928 / RFC 1929) or
/// HTTP CONNECT (RFC 9110 §9.3.6) proxy.
class ProxySocket implements SSHSocket {
  ProxySocket._(
    this._socket,
    this._stream,
    this._proxyLabel,
    this._target,
  );

  final Socket _socket;
  final Stream<Uint8List> _stream;
  final String _proxyLabel;
  final String _target;

  static const _defaultTimeout = Duration(seconds: 15);
  static const _maxHttpHeaderBytes = 16 * 1024;
  static const _maxStatusLineLogChars = 120;
  static const _crlf2 = <int>[0x0D, 0x0A, 0x0D, 0x0A];

  static final _httpStatusLine = RegExp(r'^HTTP/1\.[01]\s+(\d{3})(?:\s+(.*))?$');
  static final _controlChars = RegExp(r'[\x00-\x1F\x7F]');

  /// Connects to [host]:[port] via a [ProxyNode] endpoint within [timeout].
  static Future<SSHSocket> connectViaEndpoint({
    required ProxyType type,
    required String proxyHost,
    required int proxyPort,
    String? user,
    String? pwd,
    required String host,
    required int port,
    Duration? timeout,
  }) async {
    final cleanProxyHost = ProxyNode.stripBrackets(proxyHost);
    final proxyLabel =
        '${type.scheme}://${_formatAuthority(cleanProxyHost, port: proxyPort)}';
    if (!ProxyNode.isValidHost(cleanProxyHost) ||
        proxyPort < 1 ||
        proxyPort > 65535) {
      throw SSHErr(
        type: SSHErrType.connect,
        message: 'Invalid proxy endpoint: $proxyLabel',
      );
    }
    final targetHost = ProxyNode.stripBrackets(host);
    if (!ProxyNode.isValidHost(targetHost) || port < 1 || port > 65535) {
      throw SSHErr(
        type: SSHErrType.connect,
        message: 'Invalid SSH target: $host:$port',
      );
    }
    final hasAuth =
        (user != null && user.isNotEmpty) || (pwd != null && pwd.isNotEmpty);

    // Validate protocol-specific inputs before opening any TCP connection.
    switch (type) {
      case ProxyType.socks5:
        if (!ProxyNode.isValidSocks5Auth(user, pwd)) {
          throw SSHErr(
            type: SSHErrType.auth,
            message:
                'SOCKS5 authentication requires both username and password (1-255 bytes each)',
          );
        }
        _encodeSocks5Address(targetHost);
      case ProxyType.http:
        if (hasAuth && (user ?? '').contains(':')) {
          throw SSHErr(
            type: SSHErrType.auth,
            message: 'HTTP proxy username cannot contain ":"',
          );
        }
    }

    final overallTimeout = timeout ?? _defaultTimeout;
    final stopwatch = Stopwatch()..start();
    Duration remaining() {
      final left = overallTimeout - stopwatch.elapsed;
      if (left <= Duration.zero) {
        throw TimeoutException(
          'Proxy connection timed out after ${overallTimeout.inSeconds}s',
        );
      }
      return left;
    }

    final socket = await Socket.connect(
      cleanProxyHost,
      proxyPort,
      timeout: remaining(),
    );
    socket.setOption(SocketOption.tcpNoDelay, true);
    final head = SocketHead(socket);
    try {
      switch (type) {
        case ProxyType.socks5:
          await _handshakeSocks5(
            sink: socket,
            flush: socket.flush,
            head: head,
            user: user,
            pwd: pwd,
            hasAuth: hasAuth,
            targetHost: targetHost,
            targetPort: port,
            remaining: remaining,
          );
        case ProxyType.http:
          await _handshakeHttpConnect(
            sink: socket,
            flush: socket.flush,
            head: head,
            user: user,
            pwd: pwd,
            hasAuth: hasAuth,
            targetHost: targetHost,
            targetPort: port,
            remaining: remaining,
          );
      }
      final stream = head.rest().map(
        (chunk) => chunk is Uint8List ? chunk : Uint8List.fromList(chunk),
      );
      return ProxySocket._(
        socket,
        stream,
        proxyLabel,
        _formatAuthority(targetHost, port: port),
      );
    } catch (_) {
      try {
        await head.cancel();
      } catch (_) {}
      socket.destroy();
      rethrow;
    }
  }

  /// Connects to [host]:[port] via legacy [proxy] within a single overall [timeout].
  static Future<SSHSocket> connect({
    required SshProxy proxy,
    required String host,
    required int port,
    Duration? timeout,
  }) => connectViaEndpoint(
    type: ProxyType.fromLegacy(proxy.type),
    proxyHost: proxy.host,
    proxyPort: proxy.port,
    user: proxy.user,
    pwd: proxy.pwd,
    host: host,
    port: port,
    timeout: timeout,
  );

  /// Runs the SOCKS5 or HTTP CONNECT handshake over an already-opened
  /// [transport] (which may itself traverse SSH, Tailscale, or another proxy)
  /// and returns a [RouteTransport] carrying the tunnelled stream (#2107).
  static Future<RouteTransport> connectOverTransport(
    RouteTransport transport, {
    required ProxyType type,
    String? user,
    String? pwd,
    required String host,
    required int port,
    Duration? timeout,
    DialCancel? cancel,
  }) async {
    final targetHost = ProxyNode.stripBrackets(host);
    if (!ProxyNode.isValidHost(targetHost) || port < 1 || port > 65535) {
      transport.destroy();
      throw SSHErr(
        type: SSHErrType.connect,
        message: 'Invalid proxy target: $host:$port',
      );
    }
    final hasAuth =
        (user != null && user.isNotEmpty) || (pwd != null && pwd.isNotEmpty);
    switch (type) {
      case ProxyType.socks5:
        if (!ProxyNode.isValidSocks5Auth(user, pwd)) {
          transport.destroy();
          throw const ProxyDenialException(
            'SOCKS5 authentication requires both username and password (1-255 bytes each)',
          );
        }
        try {
          _encodeSocks5Address(targetHost);
        } catch (_) {
          transport.destroy();
          rethrow;
        }
      case ProxyType.http:
        if (hasAuth && (user ?? '').contains(':')) {
          transport.destroy();
          throw const ProxyDenialException(
            'HTTP proxy username cannot contain ":"',
          );
        }
    }

    final overallTimeout = timeout ?? _defaultTimeout;
    final stopwatch = Stopwatch()..start();
    Duration remaining() {
      cancel?.throwIfCancelled();
      final left = overallTimeout - stopwatch.elapsed;
      if (left <= Duration.zero) {
        throw TimeoutException(
          'Proxy connection timed out after ${overallTimeout.inSeconds}s',
        );
      }
      return left;
    }

    final disposeCancel = cancel?.listen(transport.destroy);
    final head = SocketHead(transport.stream);
    try {
      cancel?.throwIfCancelled();
      final handshake = switch (type) {
        ProxyType.socks5 => _handshakeSocks5(
          sink: transport.sink,
          flush: transport.flush,
          head: head,
          user: user,
          pwd: pwd,
          hasAuth: hasAuth,
          targetHost: targetHost,
          targetPort: port,
          remaining: remaining,
        ),
        ProxyType.http => _handshakeHttpConnect(
          sink: transport.sink,
          flush: transport.flush,
          head: head,
          user: user,
          pwd: pwd,
          hasAuth: hasAuth,
          targetHost: targetHost,
          targetPort: port,
          remaining: remaining,
        ),
      };
      if (cancel == null) {
        await handshake;
      } else {
        // A write stalled on the link does not end with the transport it was
        // destroyed under; the cancel does not wait for it.
        handshake.ignore();
        await Future.any<void>([
          handshake,
          cancel.onCancel.then<void>(
            (_) => throw const DialCancelledException(),
          ),
        ]);
      }
      cancel?.throwIfCancelled();
      final stream = head.rest().map(
        (chunk) => chunk is Uint8List ? chunk : Uint8List.fromList(chunk),
      );
      return _TransportProxyWrapper(transport, stream);
    } on SSHErr catch (e) {
      unawaited(head.cancel().catchError((_) {}));
      transport.destroy();
      if (e.type == SSHErrType.auth) {
        throw ProxyDenialException(e.message ?? 'Proxy denied connection', cause: e);
      }
      rethrow;
    } catch (_) {
      unawaited(head.cancel().catchError((_) {}));
      transport.destroy();
      if (cancel != null && cancel.isCancelled) {
        throw const DialCancelledException();
      }
      rethrow;
    } finally {
      disposeCancel?.call();
    }
  }

  static Future<void> _handshakeSocks5({
    required StreamSink<List<int>> sink,
    required Future<void> Function() flush,
    required SocketHead head,
    required String? user,
    required String? pwd,
    required bool hasAuth,
    required String targetHost,
    required int targetPort,
    required Duration Function() remaining,
  }) async {
    final useAuth = hasAuth;
    if (!SshProxy.isValidSocks5Auth(user, pwd)) {
      throw SSHErr(
        type: SSHErrType.auth,
        message:
            'SOCKS5 authentication requires both username and password (1-255 bytes each)',
      );
    }
    final userBytes = useAuth ? utf8.encode(user!) : const <int>[];
    final pwdBytes = useAuth ? utf8.encode(pwd!) : const <int>[];

    // 1. Greeting & auth method selection (RFC 1928 §3).
    sink.add(
      useAuth ? const [0x05, 0x02, 0x00, 0x02] : const [0x05, 0x01, 0x00],
    );
    await flush().timeout(remaining());

    final choice = await head.take(2).timeout(remaining());
    if (choice[0] != 0x05) {
      throw SSHErr(
        type: SSHErrType.connect,
        message: 'Invalid SOCKS5 version: ${choice[0]}',
        retryable: true,
      );
    }
    switch (choice[1]) {
      case 0x00:
        break;
      case 0x02 when useAuth:
        // RFC 1929 username/password subnegotiation.
        sink.add(<int>[
          0x01,
          userBytes.length,
          ...userBytes,
          pwdBytes.length,
          ...pwdBytes,
        ]);
        await flush().timeout(remaining());
        final authReply = await head.take(2).timeout(remaining());
        if (authReply[0] != 0x01 || authReply[1] != 0x00) {
          throw SSHErr(
            type: SSHErrType.auth,
            message: 'SOCKS5 authentication failed (status ${authReply[1]})',
          );
        }
      case 0xFF:
        throw SSHErr(
          type: SSHErrType.auth,
          message: 'SOCKS5 proxy rejected all authentication methods',
        );
      default:
        throw SSHErr(
          type: SSHErrType.connect,
          message: 'Unsupported SOCKS5 authentication method: ${choice[1]}',
          retryable: true,
        );
    }

    // 2. CONNECT request (RFC 1928 §4).
    final addrPayload = _encodeSocks5Address(targetHost);
    sink.add(<int>[
      0x05,
      0x01,
      0x00,
      ...addrPayload,
      (targetPort >> 8) & 0xFF,
      targetPort & 0xFF,
    ]);
    await flush().timeout(remaining());

    // 3. Reply (RFC 1928 §6).
    final header = await head.take(4).timeout(remaining());
    if (header[0] != 0x05) {
      throw SSHErr(
        type: SSHErrType.connect,
        message: 'Invalid SOCKS5 reply version: ${header[0]}',
        retryable: true,
      );
    }
    final rep = header[1];
    if (rep != 0x00) {
      final isPolicyDenial = rep == 0x02;
      throw SSHErr(
        // RFC 1928 §6: 0x02 is an explicit proxy policy/ruleset denial and
        // must not trigger alterUrl retries or jump-candidate failover.
        type: isPolicyDenial ? SSHErrType.auth : SSHErrType.connect,
        message: 'SOCKS5 CONNECT failed: ${_socks5ReplyMessage(rep)}',
        retryable: !isPolicyDenial,
      );
    }
    switch (header[3]) {
      case 0x01:
        await head.take(4 + 2).timeout(remaining());
      case 0x04:
        await head.take(16 + 2).timeout(remaining());
      case 0x03:
        final len = (await head.take(1).timeout(remaining()))[0];
        await head.take(len + 2).timeout(remaining());
      default:
        throw SSHErr(
          type: SSHErrType.connect,
          message: 'Unsupported SOCKS5 reply address type: ${header[3]}',
          retryable: true,
        );
    }
  }

  static Future<void> _handshakeHttpConnect({
    required StreamSink<List<int>> sink,
    required Future<void> Function() flush,
    required SocketHead head,
    required String? user,
    required String? pwd,
    required bool hasAuth,
    required String targetHost,
    required int targetPort,
    required Duration Function() remaining,
  }) async {
    final authority = _formatAuthority(targetHost, port: targetPort);
    final req = StringBuffer()
      ..write('CONNECT $authority HTTP/1.1\r\n')
      ..write('Host: $authority\r\n');

    if (hasAuth) {
      final u = user ?? '';
      final p = pwd ?? '';
      final token = base64Encode(utf8.encode('$u:$p'));
      req.write('Proxy-Authorization: Basic $token\r\n');
    }
    req.write('\r\n');

    sink.add(utf8.encode(req.toString()));
    await flush().timeout(remaining());

    // Skip interim 1xx informational responses (e.g. 103 Early Hints) until
    // the final response, enforcing one shared timeout and total header budget.
    var remainingHeaderBytes = _maxHttpHeaderBytes;
    while (true) {
      if (remainingHeaderBytes < _crlf2.length) {
        throw SSHErr(
          type: SSHErrType.connect,
          message:
              'HTTP proxy response header exceeded $_maxHttpHeaderBytes bytes',
          retryable: true,
        );
      }
      final Uint8List rawHeader;
      try {
        rawHeader = await head
            .takeUntil(_crlf2, maxBytes: remainingHeaderBytes)
            .timeout(remaining());
      } on FormatException {
        throw SSHErr(
          type: SSHErrType.connect,
          message:
              'HTTP proxy response header exceeded $_maxHttpHeaderBytes bytes',
          retryable: true,
        );
      }
      remainingHeaderBytes -= rawHeader.length;
      final headerText = latin1.decode(rawHeader);
      final firstLineEnd = headerText.indexOf('\r\n');
      final statusLine = firstLineEnd == -1
          ? headerText
          : headerText.substring(0, firstLineEnd);
      final safeStatus = _sanitizeStatusLine(statusLine);
      final match = _httpStatusLine.firstMatch(statusLine);
      if (match == null) {
        throw SSHErr(
          type: SSHErrType.connect,
          message: 'Invalid HTTP proxy response: $safeStatus',
          retryable: true,
        );
      }
      final statusCode = int.parse(match.group(1)!);
      if (statusCode >= 100 && statusCode < 200 && statusCode != 101) {
        continue;
      }
      if (statusCode == 407) {
        throw SSHErr(
          type: SSHErrType.auth,
          message: 'HTTP proxy authentication required (407)',
        );
      }
      if (statusCode == 401 || statusCode == 403) {
        throw SSHErr(
          type: SSHErrType.auth,
          message: 'HTTP proxy CONNECT failed: $safeStatus',
        );
      }
      if (statusCode < 200 || statusCode >= 300) {
        throw SSHErr(
          type: SSHErrType.connect,
          message: 'HTTP proxy CONNECT failed: $safeStatus',
          retryable: true,
        );
      }
      return;
    }
  }

  static String _sanitizeStatusLine(String line) {
    final cleaned = line.replaceAll(_controlChars, ' ').trim();
    if (cleaned.length <= _maxStatusLineLogChars) return cleaned;
    return '${cleaned.substring(0, _maxStatusLineLogChars)}...';
  }

  static List<int> _encodeSocks5Address(String host) {
    final zoneIdx = host.indexOf('%');
    final addrCandidate = zoneIdx == -1 ? host : host.substring(0, zoneIdx);
    final ip = InternetAddress.tryParse(addrCandidate);
    if (ip != null) {
      if (ip.type == InternetAddressType.IPv4) {
        return <int>[0x01, ...ip.rawAddress];
      }
      if (ip.type == InternetAddressType.IPv6) {
        return <int>[0x04, ...ip.rawAddress];
      }
    }
    final domainBytes = utf8.encode(host);
    if (domainBytes.isEmpty || domainBytes.length > 255) {
      throw SSHErr(
        type: SSHErrType.connect,
        message: 'SOCKS5 target hostname must be 1..255 bytes',
      );
    }
    return <int>[0x03, domainBytes.length, ...domainBytes];
  }

  static String _socks5ReplyMessage(int rep) => switch (rep) {
    0x01 => 'general SOCKS server failure',
    0x02 => 'connection not allowed by ruleset',
    0x03 => 'network unreachable',
    0x04 => 'host unreachable',
    0x05 => 'connection refused',
    0x06 => 'TTL expired',
    0x07 => 'command not supported',
    0x08 => 'address type not supported',
    _ => 'error code 0x${rep.toRadixString(16).padLeft(2, '0')}',
  };

  static String _formatAuthority(String host, {required int port}) {
    final bare = ProxyNode.stripBrackets(host);
    final zoneIdx = bare.indexOf('%');
    final withoutZone = zoneIdx == -1 ? bare : bare.substring(0, zoneIdx);
    final formattedHost = withoutZone.contains(':')
        ? '[$withoutZone]'
        : withoutZone;
    return '$formattedHost:$port';
  }

  @override
  Stream<Uint8List> get stream => _stream;

  @override
  StreamSink<List<int>> get sink => _socket;

  @override
  Future<void> close() => _socket.close();

  @override
  Future<void> get done => _socket.done;

  @override
  void destroy() => _socket.destroy();

  @override
  Future<void> flush() => _socket.flush();

  @override
  String toString() => 'ProxySocket($_proxyLabel -> $_target)';
}

final class _TransportProxyWrapper implements RouteTransport {
  _TransportProxyWrapper(this._inner, this._stream);

  final RouteTransport _inner;
  final Stream<Uint8List> _stream;

  @override
  String? get remoteIp => null;

  @override
  bool get halfClose => _inner.halfClose;

  @override
  Stream<Uint8List> get stream => _stream;

  @override
  StreamSink<List<int>> get sink => _inner.sink;

  @override
  Future<void> get done => _inner.done;

  @override
  Future<void> closeWrite() => _inner.closeWrite();

  @override
  Future<void> flush() => _inner.flush();

  @override
  void destroy() => _inner.destroy();
}
