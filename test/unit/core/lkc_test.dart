import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/lkc.dart';

void main() {
  group('Lkc', () {
    test('exposes expected static configuration constants', () {
      expect(Lkc.app, 'serverbox');
      expect(Lkc.redirectUrl, 'serverbox://auth/callback');
      expect(Lkc.enabled, isFalse);
    });

    test('configures singleton LkcClient with serverbox OIDC settings', () {
      expect(Lkc.client.oidc.clientId, 'serverbox');
      expect(Lkc.client.oidc.redirectUrl, Lkc.redirectUrl);
      expect(Lkc.client.user.value, isNull);
    });
  });
}
