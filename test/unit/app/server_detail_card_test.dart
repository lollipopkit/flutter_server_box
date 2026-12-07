import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/app/feature.dart';
import 'package:server_box/data/model/app/server_detail_card.dart';
import 'package:server_box/generated/l10n/l10n_en.dart';

void main() {
  setUpAll(() {
    l10n = AppLocalizationsEn();
  });

  group('ServerDetailCards', () {
    test('every card has a localized or standard label', () {
      expect(ServerDetailCards.about.toStr, libL10n.about);
      expect(ServerDetailCards.cpu.toStr, 'CPU');
      expect(ServerDetailCards.mem.toStr, 'RAM');
      expect(ServerDetailCards.swap.toStr, 'Swap');
      expect(ServerDetailCards.gpu.toStr, 'GPU');
      expect(ServerDetailCards.disk.toStr, libL10n.disk);
      expect(ServerDetailCards.smart.toStr, l10n.diskHealth);
      expect(ServerDetailCards.net.toStr, libL10n.net);
      expect(ServerDetailCards.sensor.toStr, libL10n.sensors);
      expect(ServerDetailCards.temp.toStr, libL10n.temperature);
      expect(ServerDetailCards.battery.toStr, libL10n.battery);
      expect(ServerDetailCards.pve.toStr, 'PVE');
      expect(ServerDetailCards.bmc.toStr, 'BMC');
      expect(ServerDetailCards.webApps.toStr, l10n.webApps);
      expect(ServerDetailCards.custom.toStr, libL10n.cmd);
    });

    test('mark reflects feature beta state', () {
      expect(ServerDetailCards.bmc.mark, Feature.bmc.beta ? isA<BetaTag>() : isNull);
      expect(
        ServerDetailCards.webApps.mark,
        Feature.monitor.beta ? isA<BetaTag>() : isNull,
      );
      for (final card in ServerDetailCards.values) {
        if (card == ServerDetailCards.bmc || card == ServerDetailCards.webApps) {
          continue;
        }
        expect(card.mark, isNull, reason: card.name);
      }
    });

    test('listTitle returns plain Text when card has no mark', () {
      final title = ServerDetailCards.cpu.listTitle;
      expect(title, isA<Text>());
      expect((title as Text).data, 'CPU');
    });

    test('listTitle returns Row with Text and BetaTag when card has a mark', () {
      final title = ServerDetailCards.bmc.listTitle;
      if (Feature.bmc.beta) {
        expect(title, isA<Row>());
        final row = title as Row;
        expect(row.mainAxisSize, MainAxisSize.min);
        expect(row.children.length, 3);
        expect(row.children[0], isA<Flexible>());
        expect(row.children[1], isA<SizedBox>());
        expect(row.children[2], isA<BetaTag>());
      } else {
        expect(title, isA<Text>());
      }
    });

    testWidgets('listTitle renders cleanly for both marked and unmarked cards', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                ServerDetailCards.cpu.listTitle,
                ServerDetailCards.bmc.listTitle,
              ],
            ),
          ),
        ),
      );

      expect(find.text('CPU'), findsOneWidget);
      expect(find.text('BMC'), findsOneWidget);
    });
  });
}
