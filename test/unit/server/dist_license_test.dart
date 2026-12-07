import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/server/dist_license.dart';

void main() {
  group('registerDistMarkLicenses', () {
    test('registers preamble and all four distro mark notices in LicenseRegistry', () async {
      registerDistMarkLicenses();

      const expectedPackage = 'Distribution marks (assets/distro)';
      final entries = await LicenseRegistry.licenses
          .where((e) => e.packages.contains(expectedPackage))
          .toList();

      expect(entries, hasLength(5));

      final texts = entries
          .map((e) => e.paragraphs.map((p) => p.text).join('\n'))
          .toList();

      expect(texts[0], contains('Four distribution logos'));
      expect(texts[1], contains('Debian Open Use Logo'));
      expect(texts[1], contains('creativecommons.org/licenses/by-sa/3.0/'));
      expect(texts[2], contains('Gentoo'));
      expect(texts[2], contains('creativecommons.org/licenses/by-sa/2.5/'));
      expect(texts[3], contains('NixOS logo'));
      expect(texts[3], contains('creativecommons.org/licenses/by/4.0/'));
      expect(texts[4], contains('Alpine Linux'));
      expect(texts[4], contains('simple geometric shapes'));
    });
  });
}
