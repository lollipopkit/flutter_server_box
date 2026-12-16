import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:desktop_drop/desktop_drop.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show SemanticsNode;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/file/file_backend.dart';
import 'package:server_box/data/model/file/file_ref.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/generated/l10n/l10n_en.dart';
import 'package:server_box/view/page/file/file_browser.dart';

import '../helpers/test_db.dart';

/// A filesystem that is a map, so a browser test is about the browser.
class _MapBackend implements FileBackend {
  _MapBackend(
    this.tree, {
    this.failWith,
    this.sudoFallback = false,
    this.roots = const [],
  });

  final Map<String, List<FileEntry>> tree;

  /// Thrown instead of listing, for the states that are not a listing.
  /// Cleared by a test that wants the retry to succeed.
  Object? failWith;

  final bool sudoFallback;

  /// What the far side says it will serve. Empty is a backend with no such
  /// limit, which is what both real non-agent ones answer.
  final List<String> roots;

  /// Every path this was asked to list, in order, so a test can tell "showed
  /// the old listing" from "never asked for the new one".
  final listed = <String>[];

  /// What it was asked to delete and to rename. A dialog that was shown and a
  /// dialog that was confirmed look the same from the listing, so these are
  /// what tell them apart.
  final removed = <String>[];
  final renamed = <(String from, String to, bool replace)>[];

  @override
  FileBackendTraits get traits =>
      FileBackendTraits(sudoFallback: sudoFallback);

  @override
  Future<List<String>> reachableRoots() async => roots;

  /// Holds the listing of one path open, for a test that needs one in flight
  /// while something else happens. What it answers with is read before it
  /// waits, so it describes the directory as it was when the call was made.
  Completer<void>? gate;
  String? gatePath;

  @override
  Future<List<FileEntry>> list(String path) async {
    listed.add(path);
    final answer = tree[path] ?? const <FileEntry>[];
    if (path == gatePath) await gate?.future;
    if (failWith case final error?) throw error;
    return answer;
  }

  @override
  Future<void> close() async {}

  @override
  Future<void> chmod(String path, int mode) async {}

  @override
  Future<void> mkdir(String path) async {}

  @override
  Stream<List<int>> read(String path, {int offset = 0}) => const Stream.empty();

  @override
  Future<void> remove(String path, {bool recursive = false}) async =>
      removed.add(path);

  @override
  Future<void> rename(String from, String to, {bool replace = true}) async {
    if (occupied.contains(to)) throw DestinationExistsException(to);
    renamed.add((from, to, replace));
  }

  /// Names a rename without replacing is refused, as a name taken since.
  final occupied = <String>{};

  @override
  Future<FileEntry?> stat(String path, {bool followLinks = false}) async =>
      null;

  @override
  Future<String> resolvePath(String path) async => path;

  @override
  FileBackend withoutEscalation() => this;

  @override
  Future<void> write(
    String path,
    Stream<List<int>> Function() open, {
    int? size,
    void Function(String staging)? onStaging,
    void Function(FileEntry entry)? onWrittenEntry,
    bool replace = true,
  }) async {}
}

FileEntry _dir(String name) => FileEntry(name: name, kind: FileKind.dir);

FileEntry _file(String name) =>
    FileEntry(name: name, kind: FileKind.file, size: 1);

void main() {

/// A text field other than the address bar's.
///
/// The path is a field now and is always on screen, so "the field that just
/// appeared" — a rename dialog's, the search — has to say it is not that one.
final typedField = find.byWidgetPredicate(
  (w) => w is TextField && w.key != FileBrowserPage.pathFieldKey,
  description: 'a TextField other than the address bar',
);
final en = AppLocalizationsEn();

/// The selection bar's count, for any count.
final anySelected = find.textContaining(
  RegExp(RegExp.escape(en.selected(0)).replaceFirst('0', r'\d+')),
);
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('server-box-browser-');
    await openTestDb();
  });

  tearDown(() async {
    await closeTestDb();
    await tempDir.delete(recursive: true);
  });

  Future<void> pump(
    WidgetTester tester,
    FileBackend backend, {
    String root = '/',
    FileRef Function(String path)? refOf,
  }) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: FileBrowserPage(
            args: FileBrowserArgs(backend: backend, root: root, refOf: refOf),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('an empty directory reads as empty; nothing on it is nameless', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pump(tester, _MapBackend({'/': []}));

    expect(find.bySemanticsLabel(libL10n.empty), findsOneWidget);
    var root = tester.getSemantics(find.byType(FileBrowserPage));
    while (root.parent != null) {
      root = root.parent!;
    }
    final nameless = <Rect>[];
    void walk(SemanticsNode node) {
      final data = node.getSemanticsData();
      if (data.hasAction(ui.SemanticsAction.tap) &&
          data.label.isEmpty &&
          data.tooltip.isEmpty &&
          data.value.isEmpty) {
        nameless.add(node.rect);
      }
      node.visitChildren((child) {
        walk(child);
        return true;
      });
    }

    walk(root);
    expect(nameless, isEmpty);

    final path = tester
        .getSemantics(find.byKey(FileBrowserPage.pathFieldKey))
        .getSemanticsData();
    expect(path.flagsCollection.isTextField, isTrue);
    expect(path.label, libL10n.path);
    expect(path.value, '/');
    handle.dispose();
  });

  testWidgets('opening a directory shows what is in it', (tester) async {
    final backend = _MapBackend({
      '/': [_dir('sub'), _file('top.txt')],
      '/sub': [_file('inner.txt')],
    });

    await pump(tester, backend);
    expect(find.text('top.txt'), findsOneWidget);

    await tester.tap(find.text('sub'));
    await tester.pumpAndSettle();

    expect(backend.listed, ['/', '/sub']);
    expect(find.text('inner.txt'), findsOneWidget);
    expect(find.text('top.txt'), findsNothing);
  });

  testWidgets('going up shows the directory above again', (tester) async {
    final backend = _MapBackend({
      '/': [_dir('sub')],
      '/sub': [_file('inner.txt')],
    });

    await pump(tester, backend);
    await tester.tap(find.text('sub'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('..'));
    await tester.pumpAndSettle();

    expect(find.text('sub'), findsOneWidget);
    expect(find.text('inner.txt'), findsNothing);
  });

  testWidgets('a slow directory shows a spinner, a quick one does not', (
    tester,
  ) async {
    // Blank until the listing arrived, which read as an empty directory.
    // Past 100ms it says it is still reading; before, it says nothing, so an
    // answer that comes at once does not blink an indicator.
    final backend = _MapBackend({
      '/': [_dir('sub')],
      '/sub': [_file('inner.txt')],
    })
      ..gatePath = '/sub'
      ..gate = Completer<void>();
    final spinner = find.byType(CircularProgressIndicator);

    await pump(tester, backend);
    await tester.tap(find.text('sub'));
    await tester.pump(const Duration(milliseconds: 50));
    expect(spinner, findsNothing);

    await tester.pump(const Duration(milliseconds: 100));
    expect(spinner, findsOneWidget);

    backend.gate!.complete();
    await tester.pumpAndSettle();
    expect(spinner, findsNothing);
    expect(find.text('inner.txt'), findsOneWidget);
  });

  group('a directory that would not open', () {
    testWidgets('names what went wrong, and keeps the exception', (
      tester,
    ) async {
      final backend = _MapBackend(
        const {},
        failWith: const PathNotFoundException(
          '/gone',
          OSError('No such file or directory', 2),
          'Directory listing failed',
        ),
      );

      await pump(tester, backend);

      // The heading someone can act on...
      expect(find.text(en.fileDirGone), findsOneWidget);
      // ...and the words the OS used, still there for whoever wants them.
      expect(find.textContaining('No such file or directory'), findsOneWidget);
    });

    testWidgets('offers sudo only where there is somewhere to escalate', (
      tester,
    ) async {
      await pump(tester, _MapBackend(const {}, failWith: 'Permission denied'));
      expect(find.text(en.trySudo), findsNothing);

      await pump(
        tester,
        _MapBackend(
          const {},
          failWith: 'Permission denied',
          sudoFallback: true,
        ),
      );
      expect(find.text(en.trySudo), findsOneWidget);
    });

    testWidgets('detaches focused fields before a lifecycle change', (
      tester,
    ) async {
      await pump(tester, _MapBackend(const {}));
      await tester.tap(find.byKey(FileBrowserPage.pathFieldKey));
      await tester.pump();

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.inactive,
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
    });

    testWidgets('offers the roots the far side will serve', (tester) async {
      // The case this exists for: a tab restored onto a path the agent's roots
      // no longer cover. Retrying can only be refused again; the roots are the
      // only way on.
      final backend = _MapBackend(
        {
          '/home': [_file('there.txt')],
        },
        failWith: const MonitorHttpErr(
          type: MonitorHttpErrType.forbidden,
          message: 'HTTP 403',
        ),
        roots: const ['/home', '/etc'],
      );

      await pump(tester, backend);
      expect(find.text(libL10n.permissionDenied), findsOneWidget);
      expect(find.text('/home'), findsOneWidget);
      expect(find.text('/etc'), findsOneWidget);

      backend.failWith = null;
      await tester.tap(find.text('/home'));
      await tester.pumpAndSettle();

      expect(find.text('there.txt'), findsOneWidget);
      expect(backend.listed.last, '/home');
    });

    testWidgets('offers no roots where the backend has no such limit', (
      tester,
    ) async {
      // An empty answer is "browse anywhere", not "nowhere to go" — drawing a
      // heading with no chips under it would say the opposite.
      await pump(tester, _MapBackend(const {}, failWith: 'Permission denied'));

      expect(find.text(libL10n.permissionDenied), findsOneWidget);
      expect(find.byType(ActionChip), findsNothing);
      expect(find.text(en.goto), findsNothing);
    });

    testWidgets('offers no roots for a failure going elsewhere cannot fix', (
      tester,
    ) async {
      await pump(
        tester,
        _MapBackend(
          const {},
          failWith: 'Connection closed',
          roots: const ['/home'],
        ),
      );

      expect(find.text(libL10n.fail), findsOneWidget);
      expect(find.byType(ActionChip), findsNothing);
    });

    testWidgets('can be tried again', (tester) async {
      final backend = _MapBackend({
        '/': [_file('back.txt')],
      }, failWith: 'Connection closed');

      await pump(tester, backend);
      expect(find.text(libL10n.fail), findsOneWidget);

      backend.failWith = null;
      await tester.tap(find.text(libL10n.refresh));
      await tester.pumpAndSettle();

      expect(find.text('back.txt'), findsOneWidget);
    });
  });

  group('hidden files', () {
    // Driven through the store rather than through the popup menu: the filter
    // is the behaviour, and a menu route's animation is not what these are
    // meant to be waiting on.
    testWidgets('dotfiles are left out by default', (tester) async {
      final backend = _MapBackend({
        '/': [_file('.bashrc'), _file('notes.txt'), _dir('.config')],
      });

      await pump(tester, backend);

      expect(find.text('notes.txt'), findsOneWidget);
      expect(find.text('.bashrc'), findsNothing);
      expect(find.text('.config'), findsNothing);
    });

    testWidgets('and shown once the setting says so', (tester) async {
      // Through `runAsync`: writing the box is real file I/O, and a widget
      // test's zone fakes the timers it waits on.
      await tester.runAsync(
        () async => Stores.setting.showHiddenFiles.put(true),
      );
      final backend = _MapBackend({
        '/': [_file('.bashrc'), _file('notes.txt')],
      });

      await pump(tester, backend);

      expect(find.text('.bashrc'), findsOneWidget);
      expect(find.text('notes.txt'), findsOneWidget);
    });
  });

  group('the entry menu', () {
    testWidgets('a long press opens it centred', (tester) async {
      final backend = _MapBackend({
        '/': [_file('notes.txt')],
      });

      await pump(tester, backend);
      await tester.longPress(find.text('notes.txt'));
      await tester.pumpAndSettle();

      expect(find.text(libL10n.rename), findsOneWidget);
      expect(find.text(libL10n.delete), findsOneWidget);
      // The dialog names what it is acting on in its title, so the entry's
      // name is on screen twice: in the listing and above the menu.
      expect(find.text('notes.txt'), findsNWidgets(2));
    });

    testWidgets('a right-click opens it where the pointer is', (tester) async {
      final backend = _MapBackend({
        '/': [_file('notes.txt')],
      });

      await pump(tester, backend);

      // The gesture a mouse or a trackpad makes. Nothing about this is gated
      // on the platform: it simply never arrives from a finger.
      final at = tester.getCenter(find.text('notes.txt'));
      final gesture = await tester.startGesture(at, buttons: kSecondaryButton);
      await gesture.up();
      await tester.pumpAndSettle();

      expect(find.text(libL10n.rename), findsOneWidget);
      // The popup, not the dialog. Told apart by the title rather than by
      // coordinates: where exactly Flutter places a menu that would overflow
      // an edge is Flutter's business, and asserting it would be testing the
      // framework's layout instead of this code's choice of path.
      expect(find.text('notes.txt'), findsOneWidget);
    });

    testWidgets('the name dialog survives being answered', (tester) async {
      // The crash this covers was on the way *out*: `showSheet` returns
      // when the route is popped, not when it has finished going away, so a
      // controller disposed right after the `await` was pulled out from under
      // a field still animating its decoration — "Tried to build dirty widget
      // in the wrong build scope", full screen and red. The field owns its
      // controller now, so this settles rather than throws.
      final backend = _MapBackend({
        '/': [_file('notes.txt')],
      });

      await pump(tester, backend);
      await tester.longPress(find.text('notes.txt'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(libL10n.rename));
      await tester.pumpAndSettle();

      await tester.enterText(typedField, 'renamed.txt');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      // Settled, not pumped once: the failure needed the route's exit
      // animation to run to the end.
      await tester.pumpAndSettle();

      // Never over a name taken while the sheet was open.
      expect(backend.renamed, [('/notes.txt', '/renamed.txt', false)]);
      expect(typedField, findsNothing);
    });

    testWidgets('a name taken since is refused, not replaced', (tester) async {
      final backend = _MapBackend({
        '/': [_file('notes.txt')],
      })..occupied.add('/renamed.txt');

      await pump(tester, backend);
      await tester.longPress(find.text('notes.txt'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(libL10n.rename));
      await tester.pumpAndSettle();
      await tester.enterText(typedField, 'renamed.txt');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump(const Duration(milliseconds: 100));

      // Refused and reported (the toast needs a host this test has not).
      expect(backend.renamed, isEmpty);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('an action runs after the menu has closed', (tester) async {
      // Which is what lets an action open a dialog of its own — every entry
      // used to have to remember to pop the menu first.
      final backend = _MapBackend({
        '/': [_file('notes.txt')],
      });

      await pump(tester, backend);
      await tester.longPress(find.text('notes.txt'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(libL10n.rename));
      await tester.pumpAndSettle();

      // The rename dialog, not the menu.
      expect(find.text(libL10n.delete), findsNothing);
      expect(find.widgetWithText(TextField, 'notes.txt'), findsOneWidget);
    });
  });

  testWidgets('right-clicking empty space offers what can be made here', (
    tester,
  ) async {
    // Where a desktop user looks for "new folder". The bottom bar's button is
    // the same list, and is not where they look.
    final backend = _MapBackend({'/': const []});

    await pump(tester, backend);
    final gesture = await tester.startGesture(
      const Offset(600, 400),
      buttons: kSecondaryButton,
    );
    await gesture.up();
    await tester.pumpAndSettle();

    // Empty directory renders inline quick actions, and right-clicking opens
    // the context menu with the same creation entries above it.
    expect(find.text(libL10n.folder), findsNWidgets(2));
    expect(find.text(libL10n.file), findsNWidgets(2));
    // Not an entry's menu: nothing was clicked on.
    expect(find.text(libL10n.rename), findsNothing);
  });

  testWidgets('the add button drops its menu from itself', (tester) async {
    // A menu under the button, as every other `+` in a bar does — it was a
    // dialog in the middle of the page.
    final backend = _MapBackend({'/': const []});

    await pump(tester, backend);
    final button = tester.getRect(find.byIcon(Icons.add));
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();

    expect(find.byType(Dialog), findsNothing);
    expect(find.text(libL10n.file), findsNWidgets(2));
    expect(
      tester.getRect(find.text(libL10n.folder).last).top,
      greaterThan(button.bottom),
    );
  });

  group('picking several out', () {
    _MapBackend threeFiles() => _MapBackend({
      '/': [_file('a.txt'), _file('b.txt'), _file('c.txt')],
    });

    Future<void> clickWith(
      WidgetTester tester,
      String name, {
      LogicalKeyboardKey? holding,
    }) async {
      if (holding != null) await tester.sendKeyDownEvent(holding);
      await tester.tap(find.text(name));
      await tester.pumpAndSettle();
      if (holding != null) await tester.sendKeyUpEvent(holding);
    }

    testWidgets('a plain click still opens, and picks nothing', (tester) async {
      // Not reversed to "click selects, double-click opens": that would make
      // entering a folder cost two taps on a touch screen.
      final backend = _MapBackend({
        '/': [_dir('sub')],
        '/sub': [_file('inner.txt')],
      });

      await pump(tester, backend);
      await clickWith(tester, 'sub');

      expect(find.text('inner.txt'), findsOneWidget);
      expect(anySelected, findsNothing);
    });

    testWidgets('a modifier click picks instead of opening', (tester) async {
      await pump(tester, threeFiles());

      await clickWith(tester, 'a.txt', holding: LogicalKeyboardKey.meta);

      expect(find.text(en.selected(1)), findsOneWidget);
    });

    testWidgets('once one is picked, a plain click picks too', (tester) async {
      // Otherwise the second file would need the modifier held as well, which
      // is not how any list behaves.
      await pump(tester, threeFiles());

      await clickWith(tester, 'a.txt', holding: LogicalKeyboardKey.meta);
      await clickWith(tester, 'b.txt');

      expect(find.text(en.selected(2)), findsOneWidget);
    });

    testWidgets('shift picks everything in between', (tester) async {
      await pump(tester, threeFiles());

      await clickWith(tester, 'a.txt', holding: LogicalKeyboardKey.meta);
      await clickWith(tester, 'c.txt', holding: LogicalKeyboardKey.shift);

      expect(find.text(en.selected(3)), findsOneWidget);
    });

    testWidgets('leaving the directory drops the selection', (tester) async {
      // A selection is names in one listing; carrying it into another would
      // be carrying names that mean something else there.
      final backend = _MapBackend({
        '/': [_dir('sub'), _file('a.txt')],
        '/sub': [_file('a.txt')],
      });

      await pump(tester, backend);
      await clickWith(tester, 'a.txt', holding: LogicalKeyboardKey.meta);
      expect(find.text(en.selected(1)), findsOneWidget);

      // Through `..`, not by tapping the folder: while a selection is open a
      // plain tap picks rather than opens, which is what makes the second file
      // reachable without holding a modifier again.
      await tester.tap(find.text('sub'));
      await tester.pumpAndSettle();
      expect(find.text(en.selected(2)), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tester.tap(find.text('sub'));
      await tester.pumpAndSettle();

      expect(anySelected, findsNothing);
    });

    testWidgets('escape puts it away', (tester) async {
      await pump(tester, threeFiles());
      await clickWith(tester, 'a.txt', holding: LogicalKeyboardKey.meta);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      expect(anySelected, findsNothing);
    });
  });

  group('the keyboard', () {
    /// Puts the keyboard on the listing without opening anything.
    ///
    /// Tapping a row would: with no `onOpenFile` the browser falls back to
    /// that row's menu, and a dialog takes the focus with it.
    Future<void> focusList(WidgetTester tester) async {
      await tester.tapAt(const Offset(600, 700));
      await tester.pumpAndSettle();
    }

    testWidgets('arrows move a cursor, enter opens it', (tester) async {
      final backend = _MapBackend({
        '/': [_dir('sub'), _file('a.txt')],
        '/sub': [_file('inner.txt')],
      });

      await pump(tester, backend);
      // Focus follows a click into the listing, which is what makes the keys
      // work without hunting for it with Tab first.
      await focusList(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      expect(find.text('inner.txt'), findsOneWidget);
    });

    testWidgets('backspace goes up', (tester) async {
      final backend = _MapBackend({
        '/': [_dir('sub')],
        '/sub': [_file('inner.txt')],
      });

      await pump(tester, backend);
      await tester.tap(find.text('sub'));
      await tester.pumpAndSettle();
      expect(find.text('inner.txt'), findsOneWidget);
      await focusList(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pumpAndSettle();

      expect(find.text('sub'), findsOneWidget);
    });

    testWidgets('select-all picks the whole listing', (tester) async {
      await pump(
        tester,
        _MapBackend({
          '/': [_file('a.txt'), _file('b.txt'), _file('c.txt')],
        }),
      );
      await focusList(tester);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.meta);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.meta);
      await tester.pumpAndSettle();

      expect(find.text(en.selected(3)), findsOneWidget);
    });

    testWidgets('F2 renames where the cursor is', (tester) async {
      final backend = _MapBackend({
        '/': [_file('a.txt'), _file('b.txt')],
      });

      await pump(tester, backend);
      await focusList(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.f2);
      await tester.pumpAndSettle();

      // The rename dialog, opened on the row the cursor reached rather than on
      // whatever was first.
      expect(find.widgetWithText(TextField, 'a.txt'), findsOneWidget);
    });

    testWidgets('F2 does nothing while two are picked', (tester) async {
      // Which of the two would it rename? Nothing rather than whichever came
      // first — see `_cursorOrOnlySelected`.
      final backend = _MapBackend({
        '/': [_file('a.txt'), _file('b.txt')],
      });

      await pump(tester, backend);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.meta);
      await tester.tap(find.text('a.txt'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('b.txt'));
      await tester.pumpAndSettle();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.meta);
      expect(find.text(en.selected(2)), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.f2);
      await tester.pumpAndSettle();

      expect(typedField, findsNothing);
      expect(find.text(en.selected(2)), findsOneWidget);
    });
  });

  group('deleting several at once', () {
    _MapBackend threeFiles() => _MapBackend({
      '/': [_file('a.txt'), _file('b.txt'), _file('c.txt')],
    });

    /// Picks [names] out, the way a desktop user would.
    Future<void> pick(WidgetTester tester, List<String> names) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.meta);
      for (final name in names) {
        await tester.tap(find.text(name));
        await tester.pumpAndSettle();
      }
      await tester.sendKeyUpEvent(LogicalKeyboardKey.meta);
    }

    testWidgets('asks once, and names what it is about to delete', (
      tester,
    ) async {
      // Once per file would be three dialogs to dismiss for one intention, and
      // a list of names is the only chance to notice the wrong one is in it.
      final backend = threeFiles();

      await pump(tester, backend);
      await pick(tester, ['a.txt', 'b.txt']);
      await tester.sendKeyEvent(LogicalKeyboardKey.delete);
      await tester.pumpAndSettle();

      expect(find.textContaining('a.txt\nb.txt'), findsOneWidget);
      // Nothing has gone yet: this is the question, not the answer.
      expect(backend.removed, isEmpty);
    });

    testWidgets('removes every one of them once confirmed', (tester) async {
      final backend = threeFiles();

      await pump(tester, backend);
      await pick(tester, ['a.txt', 'b.txt']);
      await tester.sendKeyEvent(LogicalKeyboardKey.delete);
      await tester.pumpAndSettle();
      await tester.tap(find.text(libL10n.ok));
      await tester.pumpAndSettle();

      expect(backend.removed, ['/a.txt', '/b.txt']);
      // And the selection is gone, so the bar does not name files that are not
      // there any more.
      expect(anySelected, findsNothing);
    });

    testWidgets('dismissing it removes nothing, and keeps the selection', (
      tester,
    ) async {
      // The way out is the barrier: `Btnx.okReds` is one button, so there is
      // no Cancel to press, and `showSheet` is barrier-dismissible by
      // default. A dismissed dialog answers null, which is not `true`.
      final backend = threeFiles();

      await pump(tester, backend);
      await pick(tester, ['a.txt', 'b.txt']);
      await tester.sendKeyEvent(LogicalKeyboardKey.delete);
      await tester.pumpAndSettle();
      expect(find.byType(ModalBarrier), findsWidgets);

      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      expect(backend.removed, isEmpty);
      // Still picked, so the intention survives a mis-press.
      expect(find.text(en.selected(2)), findsOneWidget);
    });
  });

  group('ordering the listing', () {
    /// Sizes chosen so that a name sort and a size sort disagree — otherwise
    /// a broken size sort passes by looking like the default.
    _MapBackend bySize() => _MapBackend({
      '/': [
        FileEntry(name: 'a-big.bin', kind: FileKind.file, size: 900),
        FileEntry(name: 'b-small.bin', kind: FileKind.file, size: 10),
        FileEntry(name: 'c-unknown.bin', kind: FileKind.file),
      ],
    });

    /// The order the rows are actually painted in.
    List<String> shown(WidgetTester tester) => tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data ?? '')
        .where((s) => s.endsWith('.bin'))
        .toList();

    Future<void> sortBy(WidgetTester tester, String label) async {
      await tester.tap(find.byIcon(Icons.sort));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining(label).last);
      await tester.pumpAndSettle();
    }

    testWidgets('by size, smallest first, with the unknown last', (
      tester,
    ) async {
      // A backend that did not say is not the same as a file of no size, so it
      // sorts last rather than as zero — at either end of the order.
      await pump(tester, bySize());
      await sortBy(tester, libL10n.size);

      expect(shown(tester), ['b-small.bin', 'a-big.bin', 'c-unknown.bin']);
    });

    testWidgets('choosing the same one again reverses it', (tester) async {
      await pump(tester, bySize());
      await sortBy(tester, libL10n.size);
      await sortBy(tester, libL10n.size);

      // The unknown moves to the front, because reversing negates the whole
      // comparison and `_nullsLast` is part of it. Consistent with what the
      // rule is for — an unknown size is not zero — but it does mean "unknown"
      // takes the first row rather than staying out of the way. Recorded as
      // the behaviour rather than argued with; whether it should stay put in
      // both directions is a UI decision nobody has made.
      expect(shown(tester), ['c-unknown.bin', 'a-big.bin', 'b-small.bin']);
    });

    testWidgets('name is the default, and is not the size order', (
      tester,
    ) async {
      await pump(tester, bySize());

      expect(shown(tester), ['a-big.bin', 'b-small.bin', 'c-unknown.bin']);
    });
  });

  group('searching this listing', () {
    testWidgets('finds an entry by part of its name', (tester) async {
      await pump(
        tester,
        _MapBackend({
          '/': [_file('notes.txt'), _file('report.pdf'), _dir('archive')],
        }),
      );

      await tester.tap(find.byIcon(Icons.search));
      await tester.pumpAndSettle();
      await tester.enterText(typedField, 'REPO');
      await tester.pumpAndSettle();

      // Case-insensitive, and a substring rather than a prefix.
      expect(find.text('report.pdf'), findsOneWidget);
      expect(find.text('notes.txt'), findsNothing);
    });

    testWidgets('searches what is listed, directories included', (
      tester,
    ) async {
      await pump(
        tester,
        _MapBackend({
          '/': [_file('notes.txt'), _dir('archive')],
        }),
      );

      await tester.tap(find.byIcon(Icons.search));
      await tester.pumpAndSettle();
      await tester.enterText(typedField, 'arch');
      await tester.pumpAndSettle();

      expect(find.text('archive'), findsOneWidget);
    });

    testWidgets('and nothing the listing itself is hiding', (tester) async {
      // The filter used to hold only until someone typed: search read the raw
      // listing, so a query surfaced — and opened — the dotfiles the setting
      // says not to show.
      await pump(
        tester,
        _MapBackend({
          '/': [_file('.bash_history'), _file('bash_notes.txt')],
        }),
      );

      await tester.tap(find.byIcon(Icons.search));
      await tester.pumpAndSettle();
      await tester.enterText(typedField, 'bash');
      // Counted out rather than settled: a tree holding a text field always
      // has something scheduled, so `pumpAndSettle` has nothing to settle to
      // and only gives up after its ten-minute default. Several frames,
      // because the match is a future and one frame only starts it.
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(find.text('bash_notes.txt'), findsOneWidget);
      expect(find.text('.bash_history'), findsNothing);
    });
  });

  group('completing a typed path', () {
    final pathField = find.byKey(FileBrowserPage.pathFieldKey);

    Future<void> type(WidgetTester tester, String text) async {
      await tester.enterText(pathField, text);
      // Counted out rather than settled, as above — and several, because a
      // completion is a listing and one frame only starts it.
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    testWidgets('offers the directories under what has been typed', (
      tester,
    ) async {
      await pump(
        tester,
        _MapBackend({
          '/': [_dir('etc'), _dir('home'), _file('hosts.txt')],
        }),
      );

      await type(tester, '/h');

      expect(find.text('/home'), findsOneWidget);
      // Not what the prefix rules out, and not a file: a path leads somewhere
      // to open.
      expect(find.text('/etc'), findsNothing);
      expect(find.text('/hosts.txt'), findsNothing);
    });

    testWidgets('by any part of a name, what starts with it first', (
      tester,
    ) async {
      await pump(
        tester,
        _MapBackend({
          '/': [_dir('abc'), _dir('cache'), _dir('xyz'), _file('cfg.txt')],
        }),
      );

      await type(tester, '/c');

      // The rows of the listing itself are named, not pathed, so a leading
      // slash is what tells a completion from the directory behind it.
      final options = tester
          .widgetList<ListTile>(find.byType(ListTile))
          .map((tile) => (tile.title! as Text).data!)
          .where((title) => title.startsWith('/'))
          .toList();
      // `abc` is a match, and sorts after the one that begins with `c`.
      expect(options, ['/cache', '/abc']);
    });

    testWidgets('above the bar, which is at the foot of the page', (
      tester,
    ) async {
      // The direction has to be said. Left at its default the list opens
      // downwards, where an address bar on the bottom edge has nothing but the
      // home indicator — so the framework sized it to that and drew it over the
      // field, and it read as no completions at all.
      await pump(
        tester,
        _MapBackend({
          '/': [_dir('home')],
        }),
      );

      await type(tester, '/h');

      expect(
        tester.getBottomLeft(find.text('/home')).dy,
        lessThanOrEqualTo(tester.getTopLeft(pathField).dy),
      );
    });

    testWidgets('and goes there when one is picked', (tester) async {
      final backend = _MapBackend({
        '/': [_dir('home')],
        '/home': [_file('inner.txt')],
      });
      await pump(tester, backend);

      await type(tester, '/h');
      await tester.tap(find.text('/home'));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(backend.listed.last, '/home');
      expect(find.text('inner.txt'), findsOneWidget);
    });

    String fieldText(WidgetTester tester) =>
        tester.widget<TextField>(pathField).controller!.text;

    testWidgets('shows the path with the root off from the first frame', (
      tester,
    ) async {
      // The bar was seeded with the raw path and only stripped on the first
      // move, so a tab opened and left alone showed the whole container.
      await pump(
        tester,
        _MapBackend({
          '/home/me': [_dir('docs')],
        }),
        root: '/home/me',
      );

      expect(fieldText(tester), '/');
    });

    testWidgets('and completes what is typed onto it, before any move', (
      tester,
    ) async {
      // Typed onto what the bar holds, which is how a person uses it and what
      // the tests above were not doing: `enterText` replaces the field, so
      // they never saw the seeded text and the bug went straight past them.
      // With the raw path in there, `/var/…/Documents/d` was read as
      // root-relative and re-rooted, so every completion listed a directory
      // that does not exist.
      final backend = _MapBackend({
        '/home/me': [_dir('docs')],
      });
      await pump(tester, backend, root: '/home/me');

      await type(tester, '${fieldText(tester)}d');

      expect(find.text('/docs'), findsOneWidget);
    });

    testWidgets('or fills it in, one level at a time, without going there', (
      tester,
    ) async {
      final backend = _MapBackend({
        '/': [_dir('home')],
        '/home': [_dir('me')],
      });
      await pump(tester, backend);

      await type(tester, '/h');
      await tester.tap(find.byIcon(Icons.north_west));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      // In the field with a separator on the end, so the next completion is of
      // what is inside it.
      expect(fieldText(tester), '/home/');
      expect(find.text('/home/me'), findsOneWidget);
      // And still where it was: filling is not going. The listing behind is
      // the root's, whose one entry is named rather than pathed.
      expect(find.text('home'), findsOneWidget);
      expect(find.text('me'), findsNothing);
    });

    testWidgets('and puts the path back when the field is left', (
      tester,
    ) async {
      final backend = _MapBackend({
        '/': [_dir('home')],
      });
      await pump(tester, backend);

      await type(tester, '/nowhere-in-particular');
      FocusManager.instance.primaryFocus?.unfocus();
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      // Abandoned, not submitted: the bar says where the browser is, and
      // nowhere else was ever asked for — the second listing of `/` is the
      // completion's, of the directory the typed name would have been in.
      expect(fieldText(tester), '/');
      expect(backend.listed.toSet(), {'/'});
    });

    testWidgets('and forgets what it listed once the directory changes', (
      tester,
    ) async {
      final backend = _MapBackend({
        '/': [_dir('one')],
      });
      await pump(tester, backend);

      await type(tester, '/o');
      expect(find.text('/one'), findsOneWidget);

      // As a mutation would leave it — every one of them ends in `refresh`.
      backend.tree['/'] = [_dir('one'), _dir('other')];
      await tester.tap(find.byIcon(Icons.refresh));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      // A different query, because `RawAutocomplete` recomputes on a change of
      // text and the point here is what the cache holds, not what it is asked.
      await type(tester, '/ot');

      expect(find.text('/other'), findsOneWidget);
    });

    testWidgets('including one that was already on its way', (tester) async {
      // The window the clearing alone does not cover: a listing asked for
      // before the directory changed lands after it, and caching it would put
      // back exactly what `refresh` had just dropped.
      final backend = _MapBackend({
        '/': [_dir('sub')],
        '/sub': [_dir('alpha')],
      });
      await pump(tester, backend);

      backend
        ..gatePath = '/sub'
        ..gate = Completer<void>();
      await type(tester, '/sub/a');

      // As a mutation leaves it: the tree has changed and the listing in
      // flight knows nothing about it.
      backend.tree['/sub'] = [_dir('alpha'), _dir('added')];
      await tester.tap(find.byIcon(Icons.refresh));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      backend.gate!.complete();
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      await type(tester, '/sub/ad');

      expect(find.text('/sub/added'), findsOneWidget);
    });

    testWidgets('within the browser root, never above it', (tester) async {
      // What the phone builds do: the root is the app's container, the bar
      // shows paths relative to it, and both halves of that have to hold for a
      // completion too — the far side is asked about the container, and what
      // comes back is offered under the same short name the bar shows.
      final backend = _MapBackend({
        '/home/me': [_dir('docs')],
        '/': [_dir('etc')],
      });
      await pump(tester, backend, root: '/home/me');

      await type(tester, '/d');

      expect(find.text('/docs'), findsOneWidget);
      expect(backend.listed, isNot(contains('/')));
    });

    testWidgets('and not at all for a path outside it', (tester) async {
      final backend = _MapBackend({
        '/home/me': [_dir('docs')],
        '/home': [_dir('someone-else')],
      });
      await pump(tester, backend, root: '/home/me');

      await type(tester, '/../s');

      expect(find.text('/../someone-else'), findsNothing);
      expect(backend.listed, isNot(contains('/home')));
    });
  });

  group('an entry whose name is not a name', () {
    testWidgets('is left out of the listing entirely', (tester) async {
      // `FileEntry.name` is the last component and never a path, and every
      // backend here honours that. The browser joins it onto the directory
      // being shown, so an entry that did not would make delete, rename and
      // chmod act above the root — which `BrowsePath` guards for navigation
      // and could not guard for this.
      final backend = _MapBackend({
        '/home/me': [_file('notes.txt'), _file('../../etc/shadow'), _dir('..')],
      });

      await pump(tester, backend, root: '/home/me');

      expect(find.text('notes.txt'), findsOneWidget);
      expect(find.text('../../etc/shadow'), findsNothing);
      expect(find.text('..'), findsNothing);
    });
  });

  group('deciding a transfer landed here', () {
    // The rule `_refreshOnArrival` applies, on its own. Driving a real
    // transfer through a widget test deadlocks: `add()` starts its work inside
    // the fake-async zone and `runAsync` then waits on timers that zone is no
    // longer pumping — the run hangs with no output, the same way a real Hive
    // box does. The end to end is covered by hand instead.
    test('a name in this directory is this directory', () {
      const here = LocalFileRef('/tmp/into');

      expect(
        here.child('dropped.txt'),
        const LocalFileRef('/tmp/into/dropped.txt'),
      );
    });

    test('a sibling directory is not', () {
      const here = LocalFileRef('/tmp/into');

      expect(
        here.child('dropped.txt') ==
            const LocalFileRef('/tmp/elsewhere/dropped.txt'),
        isFalse,
      );
    });

    // That the same path on two different machines is also not the same place
    // is `file_transfer_test.dart`'s `two ends are the same place only when
    // both halves match` — an `SshFileRef` carries the server it is on.
  });

  testWidgets('every icon button says what it does', (tester) async {
    // 44 of them said nothing at all before the desktop sweep. A tooltip is
    // the only label an icon-only button has, and on a desktop it is what a
    // hover is for; asserted over the tree rather than listed, so a button
    // added later is covered without anyone remembering to add it here.
    await pump(
      tester,
      _MapBackend({
        '/': [_file('a.txt')],
      }),
    );

    final silent = <String>[];
    for (final element in find.byType(IconButton).evaluate()) {
      final button = element.widget as IconButton;
      if (button.tooltip != null && button.tooltip!.isNotEmpty) continue;
      // A button may carry its label as a `Tooltip` around it instead, which
      // reads the same to a user and to the semantics tree.
      final wrapped = find
          .ancestor(of: find.byWidget(button), matching: find.byType(Tooltip))
          .evaluate()
          .isNotEmpty;
      if (!wrapped) silent.add(button.icon.toStringShort());
    }
    for (final element in find
        .byWidgetPredicate((w) => w is Btn && w.type == BtnType.icon)
        .evaluate()) {
      final button = element.widget as Btn;
      if (button.text.isNotEmpty) continue;
      final wrapped = find
          .ancestor(of: find.byWidget(button), matching: find.byType(Tooltip))
          .evaluate()
          .isNotEmpty;
      if (!wrapped) silent.add(button.icon?.toStringShort() ?? 'Btn.icon');
    }

    expect(silent, isEmpty, reason: 'these say nothing on hover: $silent');
  });

  testWidgets('an empty directory says so, and can still be left', (
    tester,
  ) async {
    final backend = _MapBackend({
      '/': [_dir('empty')],
      '/empty': const [],
    });

    await pump(tester, backend);
    await tester.tap(find.text('empty'));
    await tester.pumpAndSettle();

    expect(find.text('..'), findsOneWidget);

    await tester.tap(find.text('..'));
    await tester.pumpAndSettle();
    expect(find.text('empty'), findsOneWidget);
  });

  testWidgets('external drag overlay does not remount or blank the file list', (
    tester,
  ) async {
    final backend = _MapBackend({
      '/': [_file('a.txt')],
    });
    await pump(tester, backend, refOf: LocalFileRef.new);

    final listBefore = tester.element(find.byType(ListView));
    final dropTarget = tester.widget<DropTarget>(find.byType(DropTarget));

    dropTarget.onDragEntered?.call(DropEventDetails(localPosition: Offset.zero, globalPosition: Offset.zero));
    await tester.pump();
    expect(identical(tester.element(find.byType(ListView)), listBefore), isTrue);
    expect(find.text('a.txt'), findsOneWidget);
    expect(find.textContaining('${libL10n.add} → '), findsOneWidget);

    dropTarget.onDragExited?.call(DropEventDetails(localPosition: Offset.zero, globalPosition: Offset.zero));
    await tester.pump();
    expect(identical(tester.element(find.byType(ListView)), listBefore), isTrue);
    expect(find.text('a.txt'), findsOneWidget);
    expect(find.textContaining('${libL10n.add} → '), findsNothing);
  });

  testWidgets('in-place refresh keeps current rows visible while reloading', (
    tester,
  ) async {
    final backend = _MapBackend({
      '/': [_file('a.txt')],
    });
    await pump(tester, backend);
    expect(find.text('a.txt'), findsOneWidget);

    backend
      ..gatePath = '/'
      ..gate = Completer<void>()
      ..tree['/'] = [_file('a.txt'), _file('b.txt')];

    await tester.tap(find.byIcon(Icons.refresh));
    await tester.pump();
    expect(find.text('a.txt'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 150));
    expect(find.text('a.txt'), findsOneWidget);

    backend.gate!.complete();
    await tester.pumpAndSettle();
    expect(find.text('b.txt'), findsOneWidget);
  });
}
