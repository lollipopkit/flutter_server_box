import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/app/tab.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/terminal/terminal_source.dart';
import 'package:server_box/view/page/ssh/page/args.dart';

import '../../helpers/route_fixture.dart';
import '../../helpers/test_db.dart';

void main() {
  late Spi remoteSpi;
  late Spi localSpi;

  setUp(() async {
    await openTestDb();
    remoteSpi = seedSshServer(id: 'srv-1', name: 'Remote', host: '10.0.0.1');
    localSpi = seedLocalServer(id: 'local-1', name: 'This Mac');
  });

  tearDown(closeTestDb);

  group('SshPageArgs', () {
    test('exposes spi and canReconnect according to TerminalSource', () {
      final remoteArgs = SshPageArgs(source: ServerSource(remoteSpi));
      expect(remoteArgs.spi, remoteSpi);
      expect(remoteArgs.canReconnect, isTrue);
      expect(remoteArgs.notFromTab, isTrue);
      expect(remoteArgs.homeTab, AppTab.ssh);

      final localSpiArgs = SshPageArgs(source: ServerSource(localSpi));
      expect(localSpiArgs.spi, localSpi);
      expect(localSpiArgs.canReconnect, isFalse);

      const localArgs = SshPageArgs(source: LocalSource());
      expect(localArgs.spi, isNull);
      expect(localArgs.canReconnect, isFalse);

      final consoleArgs = SshPageArgs(
        source: ConsoleSource(
          id: 'vm-1',
          label: 'VM 1',
          connect: () => throw UnimplementedError(),
        ),
      );
      expect(consoleArgs.spi, isNull);
      expect(consoleArgs.canReconnect, isTrue);
    });

    test('asserts visibleListenable is required when notFromTab is false', () {
      expect(
        () => SshPageArgs(source: const LocalSource(), notFromTab: false),
        throwsA(isA<AssertionError>()),
      );
    });

    test('embeddedIn preserves configuration and switches to embedded tab mode', () {
      final visible = ValueNotifier<bool>(true);
      final focus = FocusNode();
      addTearDown(visible.dispose);
      addTearDown(focus.dispose);

      var ended = false;
      final base = SshPageArgs(
        source: ServerSource(remoteSpi),
        initCmd: 'journalctl -f',
        reenter: true,
        initCmdSudo: true,
        detachInput: const [0x1d],
        skipAutoTmux: true,
      );

      final embedded = base.embeddedIn(
        AppTab.workspace,
        visible: visible,
        focusNode: focus,
        onSessionEnd: () => ended = true,
      );

      expect(embedded.source, base.source);
      expect(embedded.initCmd, 'journalctl -f');
      expect(embedded.reenter, isTrue);
      expect(embedded.initCmdSudo, isTrue);
      expect(embedded.detachInput, const [0x1d]);
      expect(embedded.skipAutoTmux, isTrue);
      expect(embedded.notFromTab, isFalse);
      expect(embedded.homeTab, AppTab.workspace);
      expect(embedded.visibleListenable, same(visible));
      expect(embedded.focusNode, same(focus));

      embedded.onSessionEnd?.call();
      expect(ended, isTrue);
    });
  });
}
