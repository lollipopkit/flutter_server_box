import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/app.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/terminal/terminal_source.dart';
import 'package:server_box/view/page/file/args.dart';
import 'package:server_box/view/page/routes.dart';
import 'package:server_box/view/page/ssh/page/args.dart';

void main() {
  tearDown(installAppRoutes);

  testWidgets('register forwards openSsh, openLocalFiles, and openServerFiles', (
    tester,
  ) async {
    SshPageArgs? seenSsh;
    LocalFilePageArgs? seenLocal;
    ServerFilePageArgs? seenServer;
    BuildContext? capturedContext;

    AppRoutes.register(
      openSsh: (context, args) async {
        seenSsh = args;
      },
      openLocalFiles: (context, args) async {
        seenLocal = args;
        return '/local/picked.txt';
      },
      openServerFiles: (context, args) async {
        seenServer = args;
        return '/remote/picked.txt';
      },
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            capturedContext = context;
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    const spi = Spi(id: 'srv-route', name: 'RouteHost');
    final sshArgs = SshPageArgs(source: ServerSource(spi), initCmd: 'ls');
    await AppRoutes.openSsh(capturedContext!, sshArgs);
    expect(seenSsh, same(sshArgs));

    const localArgs = LocalFilePageArgs(isPickFile: true, initDir: '/tmp');
    final localResult = await AppRoutes.openLocalFiles(
      capturedContext!,
      localArgs,
    );
    expect(seenLocal, same(localArgs));
    expect(localResult, '/local/picked.txt');

    final serverArgs = ServerFilePageArgs(spi: spi, initPath: '/var');
    final serverResult = await AppRoutes.openServerFiles(
      capturedContext!,
      serverArgs,
    );
    expect(seenServer, same(serverArgs));
    expect(serverResult, '/remote/picked.txt');
  });
}
