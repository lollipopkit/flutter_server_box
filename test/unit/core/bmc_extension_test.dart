import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/extension/bmc.dart';
import 'package:server_box/src/rust/api/bmc.dart';

void main() {
  group('BmcErrorX', () {
    test('returns failure name when detail is null', () {
      const err = BmcError(failure: RedfishFailure.unauthorized);
      expect(err.message, 'unauthorized');
    });

    test('includes detail separated by colon when detail is provided', () {
      const err = BmcError(
        failure: RedfishFailure.unreachable,
        detail: 'connection refused',
      );
      expect(err.message, 'unreachable: connection refused');
    });

    test('preserves empty string detail', () {
      const err = BmcError(
        failure: RedfishFailure.forbidden,
        detail: '',
      );
      expect(err.message, 'forbidden: ');
    });

    test('formats every RedfishFailure variant consistently', () {
      for (final failure in RedfishFailure.values) {
        expect(BmcError(failure: failure).message, failure.name);
        expect(
          BmcError(failure: failure, detail: 'ctx').message,
          '${failure.name}: ctx',
        );
      }
    });
  });

  group('CertInfoX', () {
    test('converts unix seconds to local DateTime for start and end validity', () {
      const notBefore = 1700000000;
      const notAfter = 1731536000;
      const cert = CertInfo(
        fingerprint: 'abcdef0123456789',
        subject: '/CN=bmc.local',
        issuer: '/CN=bmc.local',
        notBefore: notBefore,
        notAfter: notAfter,
      );

      expect(
        cert.startValidity,
        DateTime.fromMillisecondsSinceEpoch(notBefore * 1000),
      );
      expect(
        cert.endValidity,
        DateTime.fromMillisecondsSinceEpoch(notAfter * 1000),
      );
      expect(cert.startValidity.isUtc, isFalse);
      expect(cert.endValidity.isUtc, isFalse);
      expect(cert.endValidity.isAfter(cert.startValidity), isTrue);
    });

    test('handles epoch zero and negative timestamps', () {
      const cert = CertInfo(
        fingerprint: '00',
        subject: '/CN=old',
        issuer: '/CN=old',
        notBefore: -86400,
        notAfter: 0,
      );

      expect(
        cert.startValidity,
        DateTime.fromMillisecondsSinceEpoch(-86400 * 1000),
      );
      expect(cert.endValidity, DateTime.fromMillisecondsSinceEpoch(0));
    });
  });
}
