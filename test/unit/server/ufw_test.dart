import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/data/model/server/firewall/ufw.dart';

import '../../helpers/rust_lib_helper.dart';

void main() {
  setUpAll(initRustLibForTest);

  group('UfwActionX', () {
    test('maps every UfwAction to its distinct semantic color', () {
      expect(UfwAction.allow.color, Colors.green);
      expect(UfwAction.deny.color, Colors.red);
      expect(UfwAction.reject.color, Colors.orange);
      expect(UfwAction.limit.color, Colors.blue);
    });
  });

  group('UfwDirectionX', () {
    test('returns ufw CLI direction tokens', () {
      expect(UfwDirection.incoming.token, 'in');
      expect(UfwDirection.outgoing.token, 'out');
    });
  });

  group('UfwLogX', () {
    test('returns ufw CLI log tokens', () {
      expect(UfwLog.log.token, 'log');
      expect(UfwLog.logAll.token, 'log-all');
    });
  });
}
