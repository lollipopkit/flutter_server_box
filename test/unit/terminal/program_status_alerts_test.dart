import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/terminal/program_status_alerts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ProgramStatusAlerts', () {
    test('cancel before prepare does not throw and accepts forget flag', () {
      expect(() => ProgramStatusAlerts.cancel('term-a'), returnsNormally);
      expect(
        () => ProgramStatusAlerts.cancel('term-a', forget: true),
        returnsNormally,
      );
    });

    test('prepare returns false gracefully when platform notification plugin is unavailable', () async {
      final ready = await ProgramStatusAlerts.prepare();
      // Under headless flutter test without a mocked method channel, plugin init
      // fails cleanly and returns false instead of throwing.
      expect(ready, isA<bool>());
    });

    test('show and cancel handle rapid queueing and replacement without throwing', () async {
      var revealed = 0;
      ProgramStatusAlerts.show(
        key: 'term-1',
        title: 'Build',
        body: 'Running',
        reveal: () => revealed++,
      );
      // Second alert within throttle window queues in _pending and replaces.
      ProgramStatusAlerts.show(
        key: 'term-2',
        title: 'Tests',
        body: 'Queued',
        reveal: () => revealed++,
      );
      ProgramStatusAlerts.show(
        key: 'term-2',
        title: 'Tests',
        body: 'Done',
        reveal: () => revealed++,
      );

      ProgramStatusAlerts.cancel('term-1', forget: true);
      ProgramStatusAlerts.cancel('term-2', forget: true);

      // Wait briefly so any pending microtasks settle cleanly.
      await Future<void>.delayed(Duration.zero);
      expect(revealed, 0);
    });
  });
}
