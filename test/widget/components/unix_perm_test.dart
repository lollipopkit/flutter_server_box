import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/view/widget/unix_perm.dart';

void main() {
  group('UnixPerm model', () {
    test('fromValue decodes octal bits and formats perm string', () {
      final p = UnixPerm.fromValue(0x1ED); // 0o755
      expect(p.perm, '755');
      expect(p.value, 0x1ED);
      expect((p.user.r, p.user.w, p.user.x), (true, true, true));
      expect((p.group.r, p.group.w, p.group.x), (true, false, true));
      expect((p.other.r, p.other.w, p.other.x), (true, false, true));
    });

    test('valueWith preserves high bits such as setuid/setgid/sticky and file type', () {
      const sudoMode = 0x89ED; // 0o104755 (regular file + setuid + 755)
      final edited = UnixPerm.fromValue(sudoMode).copyWithScope(
        UnixPermScope.group,
        const UnixPermOp(r: true, w: true, x: true),
      );
      expect(edited.perm, '775');
      expect(edited.valueWith(sudoMode), 0x89FD); // 0o104775
    });

    test('empty has all bits cleared and UnixPermScope titles match', () {
      expect(UnixPerm.empty.perm, '000');
      expect(UnixPerm.empty.value, 0);
      expect(UnixPermScope.user.title, 'User');
      expect(UnixPermScope.group.title, 'Group');
      expect(UnixPermScope.other.title, 'Other');
    });
  });

  testWidgets('UnixPermEditor renders 3x3 switches and emits updated permissions', (
    tester,
  ) async {
    final changes = <UnixPerm>[];
    final initial = UnixPerm.fromValue(0x1ED); // 755

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 360,
              child: UnixPermEditor(perm: initial, onChanged: changes.add),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Read'), findsOneWidget);
    expect(find.text('Writ'), findsOneWidget);
    expect(find.text('Exec'), findsOneWidget);
    expect(find.text('User'), findsOneWidget);
    expect(find.text('Group'), findsOneWidget);
    expect(find.text('Other'), findsOneWidget);

    final switches = find.byType(SwitchX);
    expect(switches, findsNWidgets(9));

    // Index 7 is Other -> Writ (initially false).
    await tester.tap(switches.at(7));
    await tester.pump();
    expect(changes.last.perm, '757');

    // Index 2 is User -> Exec (initially true).
    await tester.tap(switches.at(2));
    await tester.pump();
    expect(changes.last.perm, '657');
  });
}
