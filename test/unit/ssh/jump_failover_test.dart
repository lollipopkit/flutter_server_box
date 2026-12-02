import 'package:dartssh2/dartssh2.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/ssh/client.dart';
import 'package:server_box/data/model/app/error.dart';

void main() {
  group('Jump failover errors', () {
    test('network and non-auth proxy CONNECT errors can fail over', () {
      expect(isJumpFailoverError('Connection refused'), isTrue);
      expect(isJumpFailoverError('SocketException: timed out'), isTrue);
      expect(isJumpFailoverError('forwardLocal failed'), isTrue);
      expect(
        isJumpFailoverError(
          SSHErr(
            type: SSHErrType.connect,
            message: 'HTTP proxy CONNECT failed: HTTP/1.1 502 Bad Gateway',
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
          ),
        ),
        isTrue,
      );
      expect(
        isJumpFailoverError(
          SSHErr(
            type: SSHErrType.connect,
            message: 'HTTP proxy CONNECT failed: HTTP/1.1 500 Bad Authority',
          ),
        ),
        isTrue,
      );
      expect(
        isJumpFailoverError(
          SSHErr(
            type: SSHErrType.connect,
            message: 'HTTP proxy CONNECT failed: HTTP/1.1 400 Invalid Authority',
          ),
        ),
        isTrue,
      );
      expect(
        isJumpFailoverError(
          SSHErr(
            type: SSHErrType.connect,
            message: 'SOCKS5 CONNECT failed: host unreachable',
          ),
        ),
        isTrue,
      );
      expect(
        isJumpFailoverError(
          SSHErr(
            type: SSHErrType.connect,
            message: 'SOCKS5 CONNECT failed: connection refused',
          ),
        ),
        isTrue,
      );
      expect(
        isJumpFailoverError(
          SSHErr(
            type: SSHErrType.connect,
            message: 'SSH proxy not found for bastion: p-missing',
          ),
        ),
        isTrue,
      );
      expect(
        isJumpFailoverError(
          SSHErr(
            type: SSHErrType.connect,
            message: 'SSH proxy not found for auth-bastion: p-missing',
          ),
        ),
        isTrue,
      );
    });

    test('auth and host key errors do not fail over', () {
      expect(isJumpFailoverError('Authentication failed'), isFalse);
      expect(isJumpFailoverError('Too many authentication failures'), isFalse);
      expect(isJumpFailoverError('User rejected new SSH host key'), isFalse);
      expect(isJumpFailoverError('Permission denied'), isFalse);
      expect(isJumpFailoverError('Access denied'), isFalse);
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
            type: SSHErrType.connect,
            message: 'HTTP proxy CONNECT failed: HTTP/1.1 401 Unauthorized',
          ),
        ),
        isFalse,
      );
      expect(
        isJumpFailoverError(
          SSHErr(
            type: SSHErrType.connect,
            message: 'HTTP proxy CONNECT failed: HTTP/1.1 401',
          ),
        ),
        isFalse,
      );
      expect(
        isJumpFailoverError(
          SSHErr(
            type: SSHErrType.connect,
            message: 'HTTP proxy CONNECT failed: HTTP/1.1 403',
          ),
        ),
        isFalse,
      );
      expect(
        isJumpFailoverError(
          SSHErr(
            type: SSHErrType.connect,
            message: 'HTTP proxy CONNECT failed: HTTP/1.1 407',
          ),
        ),
        isFalse,
      );
      expect(
        isJumpFailoverError(
          SSHErr(
            type: SSHErrType.connect,
            message: 'SOCKS5 CONNECT failed: connection not allowed by ruleset',
          ),
        ),
        isFalse,
      );
      expect(isJumpFailoverError(SSHAuthFailError('bad key')), isFalse);
    });
  });

  group('isProxyDenialError', () {
    test('classifies proxy auth, SOCKS5 ruleset, and HTTP 401/403/407 denials', () {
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
            type: SSHErrType.connect,
            message: 'SOCKS5 CONNECT failed: connection not allowed by ruleset',
          ),
        ),
        isTrue,
      );
      for (final status in const [
        'HTTP/1.1 401 Unauthorized',
        'HTTP/1.1 401',
        'HTTP/1.1 403 Forbidden',
        'HTTP/1.1 403',
        'HTTP/1.1 407 Proxy Authentication Required',
        'HTTP/1.1 407',
      ]) {
        expect(
          isProxyDenialError(
            SSHErr(
              type: SSHErrType.connect,
              message: 'HTTP proxy CONNECT failed: $status',
            ),
          ),
          isTrue,
          reason: status,
        );
      }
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
}
