import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/server/remote_desktop.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/src/rust/api/remote_desktop.dart' as ffi;
import 'package:server_box/view/page/remote_desktop/viewer_keybar.dart';
import 'package:server_box/view/page/remote_desktop/viewer_toolbar.dart';

void main() {
  testWidgets('RemoteDesktopKeybar sends sticky modifier chords and clears modifiers', (
    tester,
  ) async {
    final sent = <(int, bool, bool)>[];
    var cadCount = 0;

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: RemoteDesktopKeybar(
              scopeKey: 'rdp-1',
              protocol: RemoteDesktopProtocol.rdp,
              enabled: true,
              onSendKey: (code, down, {extended = false}) =>
                  sent.add((code, down, extended)),
              onSendCtrlAltDelete: () => cadCount++,
            ),
          ),
        ),
      ),
    );

    // Tap sticky Ctrl + Alt, then Tab -> sends Ctrl down, Alt down, Tab down/up, Alt up, Ctrl up.
    await tester.tap(find.byKey(const ValueKey('rd:key:mod:ctrl')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('rd:key:mod:alt')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('rd:key:tab')));
    await tester.pump();

    expect(sent, [
      (0x1d, true, false),
      (0x38, true, false),
      (0x0f, true, false),
      (0x0f, false, false),
      (0x38, false, false),
      (0x1d, false, false),
    ]);

    // Modifiers are auto-cleared: next Esc sends only Esc.
    sent.clear();
    await tester.tap(find.byKey(const ValueKey('rd:key:esc')));
    await tester.pump();
    expect(sent, [(0x01, true, false), (0x01, false, false)]);

    // Ctrl+Alt+Del triggers dedicated callback.
    await tester.tap(find.byKey(const ValueKey('rd:key:cad')));
    await tester.pump();
    expect(cadCount, 1);
  });

  testWidgets('RemoteDesktopKeybar uses X11 keysyms for VNC and ignores taps when disabled', (
    tester,
  ) async {
    final sent = <(int, bool, bool)>[];

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: RemoteDesktopKeybar(
              scopeKey: 'vnc-1',
              protocol: RemoteDesktopProtocol.vnc,
              enabled: true,
              onSendKey: (code, down, {extended = false}) =>
                  sent.add((code, down, extended)),
              onSendCtrlAltDelete: () {},
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('rd:key:mod:meta')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('rd:key:left')));
    await tester.pump();
    expect(sent, [
      (0xffeb, true, false),
      (0xff51, true, false),
      (0xff51, false, false),
      (0xffeb, false, false),
    ]);

    // Disabled state ignores taps.
    sent.clear();
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: RemoteDesktopKeybar(
              scopeKey: 'vnc-1',
              protocol: RemoteDesktopProtocol.vnc,
              enabled: false,
              onSendKey: (code, down, {extended = false}) =>
                  sent.add((code, down, extended)),
              onSendCtrlAltDelete: () {},
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('rd:key:esc')));
    await tester.pump();
    expect(sent, isEmpty);
  });

  testWidgets('RemoteDesktopFullscreenHudPill expands HUD on tap', (
    tester,
  ) async {
    var expanded = 0;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: app_locale.appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: RemoteDesktopFullscreenHudPill(
            name: 'DevBox',
            connectionState: ffi.RemoteDesktopConnectionState.connected,
            onExpand: () => expanded++,
          ),
        ),
      ),
    );

    expect(find.text('DevBox'), findsOneWidget);
    await tester.tap(find.text('DevBox'));
    await tester.pump();
    expect(expanded, 1);
  });
}
