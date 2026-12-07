import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/server/remote_desktop.dart';
import 'package:server_box/data/provider/remote_desktop.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/src/rust/api/remote_desktop.dart' as ffi;
import 'package:server_box/view/page/remote_desktop/frame_decoder.dart';
import 'package:server_box/view/page/remote_desktop/geometry.dart';
import 'package:server_box/view/page/remote_desktop/viewer_canvas.dart';

RemoteDesktopSessionView _session({
  String id = 'sess-1',
  RemoteDesktopProtocol protocol = RemoteDesktopProtocol.rdp,
  ffi.RemoteDesktopConnectionState state =
      ffi.RemoteDesktopConnectionState.connected,
  int reconnectAttempt = 0,
  int width = 800,
  int height = 600,
  String? error,
  String? hint,
  RemoteDesktopCertificatePrompt? certificate,
  bool viewOnly = false,
}) {
  return RemoteDesktopSessionView(
    profile: RemoteDesktopProfile.defaults(
      id: id,
      serverId: 'srv-1',
      name: 'Desktop',
      protocol: protocol,
    ),
    connectionState: state,
    reconnectAttempt: reconnectAttempt,
    width: width,
    height: height,
    error: error,
    hint: hint,
    certificate: certificate,
    viewOnly: viewOnly,
  );
}

Future<ui.Image> _makeTestImage() {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(
    const Rect.fromLTWH(0, 0, 4, 4),
    Paint()..color = Colors.blue,
  );
  final picture = recorder.endRecording();
  final image = picture.toImage(4, 4);
  picture.dispose();
  return image;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpApp(
    WidgetTester tester,
    Widget child, {
    Size size = const Size(600, 400),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: app_locale.appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) {
            app_locale.l10n = AppLocalizations.of(context)!;
            context.setLibL10n();
            return Scaffold(body: child);
          },
        ),
      ),
    );
    await tester.pump();
  }

  group('RemoteDesktopStatusView', () {
    testWidgets('renders connection states and reconnect button when disconnected', (
      tester,
    ) async {
      var reconnects = 0;

      await pumpApp(
        tester,
        RemoteDesktopStatusView(
          session: _session(state: ffi.RemoteDesktopConnectionState.connecting),
          failureText: null,
          onReconnect: () => reconnects++,
        ),
      );
      expect(
        find.text(app_locale.l10n.remoteDesktopConnecting),
        findsOneWidget,
      );
      expect(find.text(app_locale.l10n.remoteDesktopReconnect), findsNothing);

      await pumpApp(
        tester,
        RemoteDesktopStatusView(
          session: _session(
            state: ffi.RemoteDesktopConnectionState.reconnecting,
            reconnectAttempt: 2,
          ),
          failureText: null,
          onReconnect: () => reconnects++,
        ),
      );
      expect(
        find.text(app_locale.l10n.remoteDesktopReconnectAttempt(2)),
        findsOneWidget,
      );

      await pumpApp(
        tester,
        RemoteDesktopStatusView(
          session: _session(state: ffi.RemoteDesktopConnectionState.connected),
          failureText: null,
          onReconnect: () => reconnects++,
        ),
      );
      expect(find.text(app_locale.l10n.remoteDesktopWaiting), findsOneWidget);

      await pumpApp(
        tester,
        RemoteDesktopStatusView(
          session: _session(
            state: ffi.RemoteDesktopConnectionState.disconnected,
          ),
          failureText: 'Auth failed',
          onReconnect: () => reconnects++,
        ),
      );
      expect(find.text('Auth failed'), findsOneWidget);
      await tester.tap(find.text(app_locale.l10n.remoteDesktopReconnect));
      await tester.pump();
      expect(reconnects, 1);
    });

    testWidgets('shows secondary session error alongside failureText and prioritizes certificate prompt', (
      tester,
    ) async {
      await pumpApp(
        tester,
        RemoteDesktopStatusView(
          session: _session(
            state: ffi.RemoteDesktopConnectionState.disconnected,
            error: 'raw protocol error',
          ),
          failureText: 'Friendly failure',
          onReconnect: () {},
        ),
      );
      expect(find.text('Friendly failure'), findsOneWidget);
      expect(find.text('raw protocol error'), findsOneWidget);

      await pumpApp(
        tester,
        RemoteDesktopStatusView(
          session: _session(
            state: ffi.RemoteDesktopConnectionState.disconnected,
            certificate: const RemoteDesktopCertificatePrompt(
              sha256: 'abc',
              subject: 'CN=host',
              issuer: 'CN=host',
              validFrom: '2026-01-01',
              validTo: '2027-01-01',
            ),
          ),
          failureText: 'Ignored while cert prompt active',
          onReconnect: () {},
        ),
      );
      expect(
        find.text(app_locale.l10n.remoteDesktopCertificateRequired),
        findsOneWidget,
      );
      expect(find.text(app_locale.l10n.remoteDesktopReconnect), findsNothing);
    });
  });

  group('RemoteDesktopViewerCanvas', () {
    testWidgets('renders status view before frame and RawImage + cursor once frame arrives', (
      tester,
    ) async {
      final frame = RemoteDesktopFrameDecoder(
        decode: (_, _, _, _) => _makeTestImage(),
      );
      final focus = FocusNode();
      final pointer = ValueNotifier<Offset?>(null);
      addTearDown(frame.dispose);
      addTearDown(focus.dispose);
      addTearDown(pointer.dispose);

      var placeCalls = 0;

      await pumpApp(
        tester,
        RemoteDesktopViewerCanvas(
          session: _session(protocol: RemoteDesktopProtocol.vnc),
          frame: frame,
          scaleMode: RemoteDesktopScaleMode.fit,
          customScale: 1.0,
          pan: Offset.zero,
          keyboardFocus: focus,
          canvasKey: GlobalKey(),
          pointer: pointer,
          pointerOr: (_) => null,
          failureText: null,
          onPlacePointer: (_) => placeCalls++,
          onPointerDown: (_, _) {},
          onPointerMove: (_, _) {},
          onPointerUp: (_, _) {},
          onPointerHover: (_, _) {},
          onPointerCancel: (_) {},
          onPointerSignal: (_, _) {},
          onCustomScaleChanged: (_) {},
          onTwoFingerScroll: (_, _) {},
          onResize: (_, _, _, _, _) {},
          onReconnect: () {},
          cursorBuilder: (_) => const SizedBox(key: ValueKey('rd-cursor')),
        ),
      );

      expect(placeCalls, greaterThan(0));
      expect(find.byType(RemoteDesktopStatusView), findsOneWidget);
      expect(find.byType(RawImage), findsNothing);
      expect(find.byKey(const ValueKey('rd-cursor')), findsNothing);

      await tester.runAsync(() async {
        final decoded = Completer<void>();
        void onFrame() {
          if (frame.image != null && !decoded.isCompleted) decoded.complete();
        }

        frame.addListener(onFrame);
        try {
          frame.submit(
            pixels: Uint8List(4 * 4 * 4),
            width: 4,
            height: 4,
            sequence: BigInt.one,
          );
          await decoded.future.timeout(const Duration(seconds: 5));
        } finally {
          frame.removeListener(onFrame);
        }
      });
      await tester.pump();

      expect(find.byType(RemoteDesktopStatusView), findsNothing);
      expect(find.byType(RawImage), findsOneWidget);
      expect(find.byKey(const ValueKey('rd-cursor')), findsOneWidget);
    });

    testWidgets('debounces RDP resize after 300ms and skips resize for VNC', (
      tester,
    ) async {
      final frame = RemoteDesktopFrameDecoder();
      final focus = FocusNode();
      final pointer = ValueNotifier<Offset?>(null);
      addTearDown(frame.dispose);
      addTearDown(focus.dispose);
      addTearDown(pointer.dispose);

      final resizes = <(int, int, int)>[];

      Widget buildCanvas(RemoteDesktopSessionView session) =>
          RemoteDesktopViewerCanvas(
            session: session,
            frame: frame,
            scaleMode: RemoteDesktopScaleMode.fit,
            customScale: 1.0,
            pan: Offset.zero,
            keyboardFocus: focus,
            canvasKey: GlobalKey(),
            pointer: pointer,
            pointerOr: (_) => null,
            failureText: null,
            onPlacePointer: (_) {},
            onPointerDown: (_, _) {},
            onPointerMove: (_, _) {},
            onPointerUp: (_, _) {},
            onPointerHover: (_, _) {},
            onPointerCancel: (_) {},
            onPointerSignal: (_, _) {},
            onCustomScaleChanged: (_) {},
            onTwoFingerScroll: (_, _) {},
            onResize: (w, h, scale, _, _) => resizes.add((w, h, scale)),
            onReconnect: () {},
            cursorBuilder: (_) => null,
          );

      // VNC should never trigger onResize.
      await pumpApp(
        tester,
        buildCanvas(_session(id: 'vnc-1', protocol: RemoteDesktopProtocol.vnc)),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(resizes, isEmpty);

      // RDP triggers onResize after 300ms debounce.
      await pumpApp(
        tester,
        buildCanvas(_session(id: 'rdp-1', protocol: RemoteDesktopProtocol.rdp)),
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(resizes, isEmpty);
      await tester.pump(const Duration(milliseconds: 150));
      expect(resizes, [(600, 400, 100)]);
    });

    testWidgets('forwards pointer down, move, and up events with viewport transform', (
      tester,
    ) async {
      final frame = RemoteDesktopFrameDecoder();
      final focus = FocusNode();
      final pointer = ValueNotifier<Offset?>(null);
      final canvasKey = GlobalKey();
      addTearDown(frame.dispose);
      addTearDown(focus.dispose);
      addTearDown(pointer.dispose);

      var downs = 0;
      var moves = 0;
      var ups = 0;

      await pumpApp(
        tester,
        RemoteDesktopViewerCanvas(
          session: _session(protocol: RemoteDesktopProtocol.vnc),
          frame: frame,
          scaleMode: RemoteDesktopScaleMode.fit,
          customScale: 1.0,
          pan: Offset.zero,
          keyboardFocus: focus,
          canvasKey: canvasKey,
          pointer: pointer,
          pointerOr: (_) => null,
          failureText: null,
          onPlacePointer: (_) {},
          onPointerDown: (_, _) => downs++,
          onPointerMove: (_, _) => moves++,
          onPointerUp: (_, _) => ups++,
          onPointerHover: (_, _) {},
          onPointerCancel: (_) {},
          onPointerSignal: (_, _) {},
          onCustomScaleChanged: (_) {},
          onTwoFingerScroll: (_, _) {},
          onResize: (_, _, _, _, _) {},
          onReconnect: () {},
          cursorBuilder: (_) => null,
        ),
      );

      final gesture = await tester.startGesture(const Offset(100, 100));
      await gesture.moveBy(const Offset(20, 10));
      await gesture.up();
      await tester.pump();

      expect(downs, 1);
      expect(moves, greaterThanOrEqualTo(1));
      expect(ups, 1);
    });
  });
}
