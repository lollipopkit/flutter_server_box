import 'dart:async';
import 'dart:io';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/route/failures.dart';
import 'package:server_box/core/ssh/client.dart';
import 'package:server_box/data/model/app/error.dart';

void main() {
  group('isTransientSshError', () {
    test('a proxy denial is final, bare or wrapped in a socket error', () {
      const denial = ProxyDenialException('SOCKS5 authentication failed');
      expect(isTransientSshError(denial), isFalse);
      expect(isTransientSshError(SSHSocketError(denial)), isFalse);
    });

    test('network and non-auth proxy CONNECT errors can fail over', () {
      expect(
        isTransientSshError(const SocketException('Connection refused')),
        isTrue,
      );
      expect(isTransientSshError(TimeoutException('timed out')), isTrue);
      expect(
        isTransientSshError(SSHChannelOpenError(2, 'forwardLocal failed')),
        isTrue,
      );
      expect(
        isTransientSshError(SSHKeepAliveError('keep-alive failed')),
        isTrue,
      );
      expect(
        isTransientSshError(
          SSHStateError('Connection closed while waiting for channel open'),
        ),
        isTrue,
      );
      expect(
        isTransientSshError(const ProcessException('ssh', [])),
        isTrue,
      );
      expect(
        isTransientSshError(
          SSHErr(
            type: SSHErrType.connect,
            message: 'HTTP proxy CONNECT failed: HTTP/1.1 502 Bad Gateway',
            retryable: true,
          ),
        ),
        isTrue,
      );
      expect(
        isTransientSshError(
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
        isTransientSshError(
          SSHErr(
            type: SSHErrType.connect,
            message: 'HTTP proxy CONNECT failed: HTTP/1.1 500 Bad Authority',
            retryable: true,
          ),
        ),
        isTrue,
      );
      expect(
        isTransientSshError(
          SSHErr(
            type: SSHErrType.connect,
            message: 'HTTP proxy CONNECT failed: HTTP/1.1 400 Invalid Authority',
            retryable: true,
          ),
        ),
        isTrue,
      );
      expect(
        isTransientSshError(
          SSHErr(
            type: SSHErrType.connect,
            message: 'SOCKS5 CONNECT failed: host unreachable',
            retryable: true,
          ),
        ),
        isTrue,
      );
      expect(
        isTransientSshError(
          SSHErr(
            type: SSHErrType.connect,
            message: 'SOCKS5 CONNECT failed: connection refused',
            retryable: true,
          ),
        ),
        isTrue,
      );
      expect(
        isTransientSshError(
          SSHErr(
            type: SSHErrType.connect,
            message: 'SSH proxy not found for bastion: p-missing',
            retryable: true,
          ),
        ),
        isTrue,
      );
      expect(
        isTransientSshError(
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
        isTransientSshError(
          const SocketException("Failed host lookup: 'auth.example.com'"),
        ),
        isTrue,
      );
      expect(
        isTransientSshError(
          TimeoutException('Timed out connecting to auth.example.com'),
        ),
        isTrue,
      );
      expect(
        isTransientSshError(SSHChannelOpenError(2, 'connect failed')),
        isTrue,
      );
      expect(
        isTransientSshError(
          SSHAuthAbortError(
            'aborted',
            SSHHandshakeError('Invalid version: Not allowed at this time'),
          ),
        ),
        isTrue,
      );
    });

    test('auth, host key, untyped, and non-retryable config errors do not fail over', () {
      expect(isTransientSshError('Connection refused'), isFalse);
      expect(isTransientSshError('Authentication failed'), isFalse);
      expect(isTransientSshError('Too many authentication failures'), isFalse);
      expect(isTransientSshError(SSHHostkeyError('host key rejected')), isFalse);
      expect(isTransientSshError(Exception('Permission denied')), isFalse);
      expect(
        isTransientSshError(
          SSHErr(
            type: SSHErrType.auth,
            message: 'HTTP proxy authentication required (407)',
          ),
        ),
        isFalse,
      );
      expect(
        isTransientSshError(
          SSHErr(
            type: SSHErrType.auth,
            message: 'HTTP proxy CONNECT failed: HTTP/1.1 401 Unauthorized',
          ),
        ),
        isFalse,
      );
      expect(
        isTransientSshError(
          SSHErr(
            type: SSHErrType.auth,
            message: 'HTTP proxy CONNECT failed: HTTP/1.1 403 Forbidden',
          ),
        ),
        isFalse,
      );
      expect(
        isTransientSshError(
          SSHErr(
            type: SSHErrType.auth,
            message: 'SOCKS5 CONNECT failed: connection not allowed by ruleset',
          ),
        ),
        isFalse,
      );
      // Permanent SSHErrType.connect errors default to retryable: false.
      expect(
        isTransientSshError(
          const SSHErr(
            type: SSHErrType.connect,
            message: 'Reconnect limit reached for prod',
          ),
        ),
        isFalse,
      );
      expect(
        isTransientSshError(
          const SSHErr(
            type: SSHErrType.connect,
            message: 'Invalid jump chain: cycle detected',
          ),
        ),
        isFalse,
      );
      expect(
        isTransientSshError(
          SSHErr(
            type: SSHErrType.connect,
            message: 'wrapped auth failure',
            cause: SSHAuthFailError('bad key'),
          ),
        ),
        isFalse,
      );
      expect(isTransientSshError(SSHAuthFailError('bad key')), isFalse);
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
