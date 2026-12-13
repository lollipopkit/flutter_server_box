import 'package:flutter_test/flutter_test.dart';

import '../../helpers/route_fixture.dart';

void main() {
  group('needsInsecureOptIn', () {
    test('plaintext away from loopback needs the opt-in', () {
      expect(monitorNodeAt('http://10.0.0.1:3770').needsInsecureOptIn, isTrue);
      // The address the app actually reaches an OrbStack VM on.
      expect(monitorNodeAt('http://[fd07::1]:3770').needsInsecureOptIn, isTrue);
    });

    test('but https, loopback and an existing opt-in do not', () {
      for (final node in [
        monitorNodeAt('https://10.0.0.1:3770'),
        monitorNodeAt('http://localhost:3770'),
        monitorNodeAt('http://127.0.0.1:3770'),
        monitorNodeAt('http://10.0.0.1:3770', allowInsecure: true),
      ]) {
        expect(node.needsInsecureOptIn, isFalse, reason: '${node.url}');
      }
    });

    test('allowing it changes that and nothing else', () {
      final before = monitorNodeAt(
        'http://10.0.0.1:3770',
        certSha256: 'abababababababababababababababababababababababababababababababab',
      );
      final after = before.copyWith(allowInsecure: true);

      expect(after.needsInsecureOptIn, isFalse);
      expect(after.url, before.url);
      expect(after.certSha256, before.certSha256);
      // A changed node is what reconnects after the one-tap fix.
      expect(after, isNot(before));
    });
  });
}
