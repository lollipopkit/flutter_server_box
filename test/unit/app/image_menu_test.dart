import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/app/menu/image.dart';
import 'package:server_box/generated/l10n/l10n_en.dart';

void main() {
  setUpAll(() {
    l10n = AppLocalizationsEn();
  });

  group('ImageMenu', () {
    test('items lists pull and rm in order', () {
      expect(ImageMenu.items, [ImageMenu.pull, ImageMenu.rm]);
      expect(ImageMenu.items, ImageMenu.values);
    });

    test('maps each menu item to its expected icon', () {
      expect(ImageMenu.pull.icon, Icons.download);
      expect(ImageMenu.rm.icon, Icons.delete);
    });

    test('maps each menu item to its localized label', () {
      expect(ImageMenu.pull.toStr, l10n.pull);
      expect(ImageMenu.rm.toStr, libL10n.delete);
    });
  });
}
