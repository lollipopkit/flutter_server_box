import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/server/monitor/monitor_exec_output.dart';

void main() {
  group('MonitorExecOutput', () {
    test('uses expected defaults', () {
      const out = MonitorExecOutput();
      expect(out.exitCode, isNull);
      expect(out.stdout, '');
      expect(out.stderr, '');
      expect(out.truncated, isFalse);
      expect(out.timedOut, isFalse);
    });

    test('fromJson parses complete payload', () {
      final out = MonitorExecOutput.fromJson(const {
        'exit_code': 0,
        'stdout': 'ok\n',
        'stderr': 'warn\n',
        'truncated': true,
        'timed_out': true,
      });

      expect(out.exitCode, 0);
      expect(out.stdout, 'ok\n');
      expect(out.stderr, 'warn\n');
      expect(out.truncated, isTrue);
      expect(out.timedOut, isTrue);
    });

    test('fromJson handles missing, null, and non-boolean fields safely', () {
      final empty = MonitorExecOutput.fromJson(const {});
      expect(empty.exitCode, isNull);
      expect(empty.stdout, '');
      expect(empty.stderr, '');
      expect(empty.truncated, isFalse);
      expect(empty.timedOut, isFalse);

      final coerced = MonitorExecOutput.fromJson(const {
        'exit_code': 2.0,
        'stdout': null,
        'stderr': null,
        'truncated': 'true',
        'timed_out': 1,
      });
      expect(coerced.exitCode, 2);
      expect(coerced.stdout, '');
      expect(coerced.stderr, '');
      expect(coerced.truncated, isFalse);
      expect(coerced.timedOut, isFalse);
    });

    test('toString reports exitCode, byte lengths, and flags', () {
      const out = MonitorExecOutput(
        exitCode: 137,
        stdout: 'hello',
        stderr: 'killed',
        truncated: true,
        timedOut: false,
      );

      expect(
        out.toString(),
        'MonitorExecOutput(exitCode: 137, stdout: 5B, stderr: 6B, '
        'truncated: true, timedOut: false)',
      );
    });
  });
}
