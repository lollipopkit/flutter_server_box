import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/model/terminal/theme_mode.dart';
import 'package:server_box/data/res/terminal.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/data/terminal/terminal_session.dart';
import 'package:server_box/data/terminal/terminal_source.dart';
import 'package:server_box/view/widget/terminal_look_scope.dart';
import 'package:xterm_plus/core.dart';

import '../../helpers/test_db.dart';

final _light = TerminalColorScheme(
  foreground: 0x000000,
  background: 0xfff8f8,
  cursor: 0x000000,
  palette: List.filled(16, 0),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Spi server() => Spi(
    name: 'ssh',
    id: 'ssh',
    ssh: const SshCredential(ip: '10.0.0.1'),
  );

  tearDown(
    () => TerminalSession.colorScheme.value = TerminalColorScheme.defaultDark,
  );

  test('a session answers with the look before any view shows it', () {
    TerminalSession.colorScheme.value = _light;
    final session = TerminalSession(source: ServerSource(server()));
    addTearDown(session.dispose);
    final output = <String>[];
    session.terminal.onOutput = output.add;

    session.terminal.write('\x1b]11;?\x07\x1b[?996n');

    expect(output, ['\x1b]11;rgb:ffff/f8f8/f8f8\x07', '\x1b[?997;2n']);
  });

  test('a session follows the look until it ends', () {
    final session = TerminalSession(source: ServerSource(server()));
    final output = <String>[];
    session.terminal.onOutput = output.add;
    session.terminal.write('\x1b[?2031h');

    TerminalSession.colorScheme.value = _light;
    expect(output, ['\x1b[?997;2n']);

    session.dispose();
    TerminalSession.colorScheme.value = TerminalColorScheme.defaultDark;
    expect(output, hasLength(1));
  });

  testWidgets('TerminalColorSchemeSync keeps the look of the terminal', (
    tester,
  ) async {
    await openTestDb();
    addTearDown(closeTestDb);
    Stores.setting.termTheme.put(TerminalThemeMode.light);

    late TerminalLookData look;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: TerminalColorSchemeSync(
          child: Builder(
            builder: (context) {
              look = TerminalLook.resolve(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );

    expect(TerminalSession.colorScheme.value, look.theme.toColorScheme());
    expect(TerminalSession.colorScheme.value.isDark, isFalse);

    Stores.setting.termTheme.put(TerminalThemeMode.dark);
    await tester.pump();
    expect(TerminalSession.colorScheme.value.isDark, isTrue);
  });
}
