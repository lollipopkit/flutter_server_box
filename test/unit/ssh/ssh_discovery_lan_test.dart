import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/ssh_discovery/lan.dart';
import 'package:server_box/generated/l10n/l10n_en.dart';

void main() {
  group('LanSshDiscovery', () {
    const discovery = LanSshDiscovery();

    setUpAll(() {
      l10n = AppLocalizationsEn();
    });

    test('exposes static metadata and platform support', () {
      expect(discovery.id, 'lan');
      expect(discovery.label, l10n.lan);
      expect(discovery.icon, Icons.wifi);
      expect(discovery.auto, isFalse);
      expect(discovery.credential, isNull);
      expect(
        LanSshDiscovery.isSupported,
        Platform.isLinux || Platform.isMacOS,
      );
    });

    test('scope returns null or comma-separated CIDR strings without throwing', () async {
      final scope = await discovery.scope();
      if (scope != null) {
        final parts = scope.split(', ');
        expect(parts, isNotEmpty);
        for (final part in parts) {
          expect(part, matches(RegExp(r'^\d+\.\d+\.\d+\.\d+/(2[4-9]|30)$')));
        }
      }
    });
  });
}
