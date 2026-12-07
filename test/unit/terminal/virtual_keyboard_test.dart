import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/provider/virtual_keyboard.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:xterm_plus/core.dart';

import '../../helpers/test_db.dart';

TerminalKeyboardEvent _keyEvent(
  TerminalKey key, {
  bool ctrl = false,
  bool alt = false,
  bool shift = false,
}) => TerminalKeyboardEvent(
  key: key,
  shift: shift,
  ctrl: ctrl,
  alt: alt,
  state: Terminal(),
  altBuffer: false,
  platform: TerminalTargetPlatform.linux,
);

void main() {
  late ProviderContainer container;

  setUp(() async {
    await openTestDb();
    container = ProviderContainer();
  });

  tearDown(() async {
    container.dispose();
    await closeTestDb();
  });

  group('VirtualKeyboard', () {
    test('starts with all modifiers off and updates via setters', () {
      final notifier = container.read(virtualKeyboardProvider.notifier);
      expect(notifier.ctrl, isFalse);
      expect(notifier.alt, isFalse);
      expect(notifier.shift, isFalse);

      var notifications = 0;
      container.listen(virtualKeyboardProvider, (_, _) => notifications++);

      notifier.setCtrl(true);
      notifier.setCtrl(true); // no-op when unchanged
      notifier.setAlt(true);
      notifier.setShift(true);

      expect(notifier.ctrl, isTrue);
      expect(notifier.alt, isTrue);
      expect(notifier.shift, isTrue);
      expect(notifications, 3);
    });

    test('reset clears only modifiers present on the event', () {
      final notifier = container.read(virtualKeyboardProvider.notifier);
      notifier.setCtrl(true);
      notifier.setAlt(true);
      notifier.setShift(true);

      notifier.reset(_keyEvent(TerminalKey.keyC, ctrl: true));
      expect(notifier.ctrl, isFalse);
      expect(notifier.alt, isTrue);
      expect(notifier.shift, isTrue);
    });

    test('call merges virtual modifiers into event and auto-resets when sshVirtualKeyAutoOff is true', () {
      Stores.setting.sshVirtualKeyAutoOff.putSync(true);
      final notifier = container.read(virtualKeyboardProvider.notifier);
      notifier.setCtrl(true);

      // Ctrl+C -> ASCII ETX (\x03)
      final seq = notifier.call(_keyEvent(TerminalKey.keyC));
      expect(seq, '\x03');
      expect(notifier.ctrl, isFalse);
    });

    test('call preserves virtual modifiers when sshVirtualKeyAutoOff is false', () {
      Stores.setting.sshVirtualKeyAutoOff.putSync(false);
      final notifier = container.read(virtualKeyboardProvider.notifier);
      notifier.setCtrl(true);

      final seq = notifier.call(_keyEvent(TerminalKey.keyC));
      expect(seq, '\x03');
      expect(notifier.ctrl, isTrue);
    });
  });
}
