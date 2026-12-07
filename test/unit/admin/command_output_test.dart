import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/admin/command_output.dart';

void main() {
  group('lastOutputLine', () {
    test('returns fallback for empty or whitespace-only output', () {
      expect(lastOutputLine('', 'fallback'), 'fallback');
      expect(lastOutputLine('   \n\t\n  ', 'fallback'), 'fallback');
      expect(lastOutputLine('\r\n\r\n', 'none'), 'none');
    });

    test('returns trimmed single line', () {
      expect(lastOutputLine('  permission denied  ', 'fallback'), 'permission denied');
    });

    test('returns last non-empty trimmed line ignoring trailing blanks', () {
      const output = 'line 1\n  line 2  \n\n   \n  final error message  \n\n';
      expect(lastOutputLine(output, 'fallback'), 'final error message');
    });

    test('handles CRLF line endings', () {
      const output = 'first\r\nsecond\r\n  last line  \r\n\r\n';
      expect(lastOutputLine(output, 'fallback'), 'last line');
    });
  });

  group('firstOutputLine', () {
    test('returns null for empty or newline-only first line', () {
      expect(firstOutputLine(''), isNull);
      expect(firstOutputLine('\n'), isNull);
      expect(firstOutputLine('\r'), isNull);
      expect(firstOutputLine('\r\n'), isNull);
      expect(firstOutputLine('\nsecond line'), isNull);
      expect(firstOutputLine('\r\nsecond line'), isNull);
    });

    test('returns first line without trailing CR while preserving inner whitespace', () {
      expect(firstOutputLine('  hello world  '), '  hello world  ');
      expect(firstOutputLine('first\nsecond\nthird'), 'first');
      expect(firstOutputLine('first\r\nsecond\r\n'), 'first');
      expect(firstOutputLine('only-cr\r'), 'only-cr');
    });
  });
}
