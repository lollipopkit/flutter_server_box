import 'dart:async';
import 'dart:io';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/ssh/client.dart';
import 'package:server_box/data/model/app/error.dart';

void main() {
  group('Jump failover errors', () {
    test('network and non-auth proxy CONNECT errors can fail over', () {
      expect(
        isJumpFailoverError(const SocketException('Connection refused')),
        isTrue,
      );
      expect(isJumpFailoverError(TimeoutException('timed out')), isTrue);
      expect(
        isJumpFailoverError(SSHChannelOpenError(2, 'forwardLocal failed')),
        isTrue,
      );
      expect(
        isJumpFailoverError(SSHKeepAliveError('keep-alive failed')),
        isTrue,
      );
      expect(
        isJumpFailoverError(
          SSHStateError('Connection closed while waiting for channel open'),
        ),
        isTrue,
      );
      expect(
        isJumpFailoverError(const ProcessException('ssh', [])),
        isTrue,
      );
      expect(
        isJumpFailoverError(
          SSHErr(
            type: SSHErrType.connect,
            message: 'HTTP proxy CONNECT failed: HTTP/1.1 502 Bad Gateway',
            retryable: true,
          ),
        ),
        isTrue,
      );
      expect(
        isJumpFailoverError(
          SSHErr(
            type: SSHErrType.connect,
            message:
                'HTTP proxy CONNECT failed: HTTP/1.1 503 Non-Authoritative Service Unavailable',
            retryable: true,
          ),
        ),
        isTrue,
      );
      expect(
        isJumpFailoverError(
          SSHErr(
            type: SSHErrType.connect,
            message: 'HTTP proxy CONNECT failed: HTTP/1.1 500 Bad Authority',
            retryable: true,
          ),
        ),
        isTrue,
      );
      expect(
        isJumpFailoverError(
          SSHErr(
            type: SSHErrType.connect,
            message: 'HTTP proxy CONNECT failed: HTTP/1.1 400 Invalid Authority',
            retryable: true,
          ),
        ),
        isTrue,
      );
      expect(
        isJumpFailoverError(
          SSHErr(
            type: SSHErrType.connect,
            message: 'SOCKS5 CONNECT failed: host unreachable',
            retryable: true,
          ),
        ),
        isTrue,
      );
      expect(
        isJumpFailoverError(
          SSHErr(
            type: SSHErrType.connect,
            message: 'SOCKS5 CONNECT failed: connection refused',
            retryable: true,
          ),
        ),
        isTrue,
      );
      expect(
        isJumpFailoverError(
          SSHErr(
            type: SSHErrType.connect,
            message: 'SSH proxy not found for bastion: p-missing',
            retryable: true,
          ),
        ),
        isTrue,
      );
      expect(
        isJumpFailoverError(
          SSHErr(
            type: SSHErrType.connect,
            message: 'SSH proxy not found for auth-bastion: p-missing',
            retryable: true,
          ),
        ),
        isTrue,
      );
      // Typed transport errors must still fail over even when the hostname
      // contains "auth" (regression against _authFailurePattern false positive).
      expect(
        isJumpFailoverError(
          const SocketException("Failed host lookup: 'auth.example.com'"),
        ),
        isTrue,
      );
      expect(
        isJumpFailoverError(
          TimeoutException('Timed out connecting to auth.example.com'),
        ),
        isTrue,
      );
      expect(
        isJumpFailoverError(SSHChannelOpenError(2, 'connect failed')),
        isTrue,
      );
      expect(
        isJumpFailoverError(
          SSHAuthAbortError(
            'aborted',
            SSHHandshakeError('Invalid version: Not allowed at this time'),
          ),
        ),
        isTrue,
      );
    });

    test('auth, host key, untyped, and non-retryable config errors do not fail over', () {
      expect(isJumpFailoverError('Connection refused'), isFalse);
      expect(isJumpFailoverError('Authentication failed'), isFalse);
      expect(isJumpFailoverError('Too many authentication failures'), isFalse);
      expect(isJumpFailoverError(SSHHostkeyError('host key rejected')), isFalse);
      expect(isJumpFailoverError(Exception('Permission denied')), isFalse);
      expect(
        isJumpFailoverError(
          SSHErr(
            type: SSHErrType.auth,
            message: 'HTTP proxy authentication required (407)',
          ),
        ),
        isFalse,
      );
      expect(
        isJumpFailoverError(
          SSHErr(
            type: SSHErrType.auth,
            message: 'HTTP proxy CONNECT failed: HTTP/1.1 401 Unauthorized',
          ),
        ),
        isFalse,
      );
      expect(
        isJumpFailoverError(
          SSHErr(
            type: SSHErrType.auth,
            message: 'HTTP proxy CONNECT failed: HTTP/1.1 403 Forbidden',
          ),
        ),
        isFalse,
      );
      expect(
        isJumpFailoverError(
          SSHErr(
            type: SSHErrType.auth,
            message: 'SOCKS5 CONNECT failed: connection not allowed by ruleset',
          ),
        ),
        isFalse,
      );
      // Permanent SSHErrType.connect errors default to retryable: false.
      expect(
        isJumpFailoverError(
          const SSHErr(
            type: SSHErrType.connect,
            message: 'Reconnect limit reached for prod',
          ),
        ),
        isFalse,
      );
      expect(
        isJumpFailoverError(
          const SSHErr(
            type: SSHErrType.connect,
            message: 'Invalid jump chain: cycle detected',
          ),
        ),
        isFalse,
      );
      expect(
        isJumpFailoverError(
          SSHErr(
            type: SSHErrType.connect,
            message: 'wrapped auth failure',
            cause: SSHAuthFailError('bad key'),
          ),
        ),
        isFalse,
      );
      expect(isJumpFailoverError(SSHAuthFailError('bad key')), isFalse);
    });
  });

  group('isProxyDenialError', () {
    test('classifies SSHErrType.auth as proxy denial', () {
      expect(
        isProxyDenialError(
          SSHErr(
            type: SSHErrType.auth,
            message: 'SOCKS5 authentication failed',
          ),
        ),
        isTrue,
      );
      expect(
        isProxyDenialError(
          SSHErr(
            type: SSHErrType.auth,
            message: 'SOCKS5 CONNECT failed: connection not allowed by ruleset',
          ),
        ),
        isTrue,
      );
      expect(
        isProxyDenialError(
          SSHErr(
            type: SSHErrType.auth,
            message: 'HTTP proxy CONNECT failed: HTTP/1.1 403 Forbidden',
          ),
        ),
        isTrue,
      );
    });

    test('does not classify 5xx, 400, network, or missing-proxy errors as denials', () {
      for (final err in <Object>[
        'Connection refused',
        'SocketException: timed out',
        SSHErr(
          type: SSHErrType.connect,
          message: 'HTTP proxy CONNECT failed: HTTP/1.1 502 Bad Gateway',
        ),
        SSHErr(
          type: SSHErrType.connect,
          message: 'HTTP proxy CONNECT failed: HTTP/1.1 503 Service Unavailable',
        ),
        SSHErr(
          type: SSHErrType.connect,
          message: 'HTTP proxy CONNECT failed: HTTP/1.1 400 Bad Request',
        ),
        SSHErr(
          type: SSHErrType.connect,
          message: 'SOCKS5 CONNECT failed: host unreachable',
        ),
        SSHErr(
          type: SSHErrType.connect,
          message: 'SOCKS5 CONNECT failed: connection refused',
        ),
        SSHErr(
          type: SSHErrType.connect,
          message: 'SSH proxy not found for bastion: p-missing',
        ),
      ]) {
        expect(isProxyDenialError(err), isFalse, reason: '$err');
      }
    });
  });

  group('isAuthFailureMessage', () {
    test('matches explicit authentication failure statements', () {
      for (final msg in const [
        'Permission denied (publickey).',
        'Authentication failed',
        'Too many authentication failures',
        'No more authentication methods to try',
        'Access denied',
        'HTTP/1.1 401 Unauthorized',
        'user is not authenticated',
        'Proxy authentication required',
        'cloudflared: failed to authenticate',
        'invalid credentials',
      ]) {
        expect(isAuthFailureMessage(msg), isTrue, reason: msg);
      }
    });

    test('does not match isolated auth tokens in hostnames or non-auth text', () {
      for (final msg in const [
        'ssh: Could not resolve hostname auth.bastion.example: Name or service not known',
        'connect to host auth.example.com port 22: Connection refused',
        'nc: connect to auth-proxy.internal failed',
        'HTTP/1.1 503 Non-Authoritative Service Unavailable',
        'HTTP/1.1 500 Bad Authority',
        'authz.service.local: Connection timed out',
      ]) {
        expect(isAuthFailureMessage(msg), isFalse, reason: msg);
      }
    });
  });
}
