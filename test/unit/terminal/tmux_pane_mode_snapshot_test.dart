import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/terminal/tmux/tmux_pane_mode_snapshot.dart';

void main() {
  group('TmuxPaneModeSnapshot.parse', () {
    test('returns defaults when line has fewer than 20 tab-separated fields', () {
      final snap = TmuxPaneModeSnapshot.parse('1\t2\t3');
      expect(snap.alternateScreen, isFalse);
      expect(snap.cursorVisible, isTrue);
      expect(snap.wrapMode, isTrue);
      expect(snap.cursorShape, 'default');
      expect(snap.extendedKeyMode, 'VT10x');
    });

    test('parses all 20 fields including boolean variants and trims whitespace', () {
      final line = [
        '1', // alternate_on
        '12', // alternate_saved_x
        '5', // alternate_saved_y
        '0', // cursor_flag
        'true', // cursor_blinking
        ' bar ', // cursor_shape
        'yes', // cursor_very_visible
        '1', // insert_flag
        '1', // origin_flag
        '0', // wrap_flag
        '1', // keypad_cursor_flag
        '1', // keypad_flag
        '1', // bracket_paste_flag
        '1', // mouse_standard_flag
        '0', // mouse_button_flag
        '1', // mouse_any_flag
        '0', // mouse_all_flag
        '1', // mouse_sgr_flag
        '0', // mouse_utf8_flag
        ' ExtKeys ', // pane_key_mode
      ].join('\t');

      final snap = TmuxPaneModeSnapshot.parse(line);
      expect(snap.alternateScreen, isTrue);
      expect(snap.alternateSavedX, 12);
      expect(snap.alternateSavedY, 5);
      expect(snap.cursorVisible, isFalse);
      expect(snap.cursorBlinking, isTrue);
      expect(snap.cursorShape, 'bar');
      expect(snap.cursorVeryVisible, isTrue);
      expect(snap.insertMode, isTrue);
      expect(snap.originMode, isTrue);
      expect(snap.wrapMode, isFalse);
      expect(snap.applicationCursorKeys, isTrue);
      expect(snap.applicationKeypad, isTrue);
      expect(snap.bracketedPaste, isTrue);
      expect(snap.mouseStandard, isTrue);
      expect(snap.mouseButton, isFalse);
      expect(snap.mouseAny, isTrue);
      expect(snap.mouseAll, isFalse);
      expect(snap.mouseSgr, isTrue);
      expect(snap.mouseUtf8, isFalse);
      expect(snap.extendedKeyMode, 'ExtKeys');
    });

    test('clamps negative and UINT_MAX-like saved cursor coordinates to 0', () {
      final fields = List<String>.filled(20, '0');
      fields[1] = '-4';
      fields[2] = '2147483647'; // 0x7fffffff
      fields[5] = '';
      fields[19] = '';

      final snap = TmuxPaneModeSnapshot.parse(fields.join('\t'));
      expect(snap.alternateSavedX, 0);
      expect(snap.alternateSavedY, 0);
      expect(snap.cursorShape, 'default');
      expect(snap.extendedKeyMode, 'VT10x');
    });
  });

  group('TmuxPaneModeSnapshot.restorePrefix', () {
    test('emits baseline ANSI/DEC resets and normal keypad for defaults', () {
      const snap = TmuxPaneModeSnapshot();
      final seq = snap.restorePrefix;

      expect(seq, contains('\x1b[4l'));
      expect(seq, contains('\x1b[?1l'));
      expect(seq, contains('\x1b[?6l'));
      expect(seq, contains('\x1b[?7h'));
      expect(seq, contains('\x1b[?25h'));
      expect(seq, contains('\x1b[?12l'));
      expect(seq, contains('\x1b[?2004l'));
      expect(seq, endsWith('\x1b>'));
      expect(seq, isNot(contains('\x1b[?1049h')));
    });

    test('emits cursor shape DECSCUSR codes for blinking and steady shapes', () {
      expect(
        const TmuxPaneModeSnapshot(cursorShape: 'block', cursorBlinking: true).restorePrefix,
        contains('\x1b[1 q'),
      );
      expect(
        const TmuxPaneModeSnapshot(cursorShape: 'block', cursorBlinking: false).restorePrefix,
        contains('\x1b[2 q'),
      );
      expect(
        const TmuxPaneModeSnapshot(cursorShape: 'underline', cursorBlinking: true).restorePrefix,
        contains('\x1b[3 q'),
      );
      expect(
        const TmuxPaneModeSnapshot(cursorShape: 'underline', cursorBlinking: false).restorePrefix,
        contains('\x1b[4 q'),
      );
      expect(
        const TmuxPaneModeSnapshot(cursorShape: 'bar', cursorBlinking: true).restorePrefix,
        contains('\x1b[5 q'),
      );
      expect(
        const TmuxPaneModeSnapshot(cursorShape: 'bar', cursorBlinking: false).restorePrefix,
        contains('\x1b[6 q'),
      );
    });

    test('prioritizes mouseAll > mouseButton > mouseStandard and prefers SGR over UTF-8', () {
      final allSgr = const TmuxPaneModeSnapshot(
        mouseStandard: true,
        mouseButton: true,
        mouseAll: true,
        mouseSgr: true,
        mouseUtf8: true,
      ).restorePrefix;
      expect(allSgr, contains('\x1b[?1003h'));
      expect(allSgr, contains('\x1b[?1006h'));
      expect(allSgr, isNot(contains('\x1b[?1005h')));

      final buttonUtf8 = const TmuxPaneModeSnapshot(
        mouseStandard: true,
        mouseButton: true,
        mouseUtf8: true,
      ).restorePrefix;
      expect(buttonUtf8, contains('\x1b[?1002h'));
      expect(buttonUtf8, contains('\x1b[?1005h'));

      final stdOnly = const TmuxPaneModeSnapshot(mouseStandard: true).restorePrefix;
      expect(stdOnly, contains('\x1b[?1000h'));
    });

    test('positions cursor to 1-based saved coords and enters alternate screen last', () {
      const snap = TmuxPaneModeSnapshot(
        alternateScreen: true,
        alternateSavedX: 9,
        alternateSavedY: 4,
        applicationKeypad: true,
      );
      final seq = snap.restorePrefix;
      expect(seq, endsWith('\x1b=\x1b[5;10H\x1b[?1049h'));
    });

    test('toString includes key flags and extended key mode', () {
      const snap = TmuxPaneModeSnapshot(
        alternateScreen: true,
        applicationCursorKeys: true,
        bracketedPaste: true,
        extendedKeyMode: 'CSIu',
      );
      expect(
        snap.toString(),
        'TmuxPaneMode(alternate=true,cursorKeys=true,keypad=false,paste=true,extendedKeys=CSIu)',
      );
    });
  });
}
