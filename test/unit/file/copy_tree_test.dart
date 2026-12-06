import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:server_box/data/file/backend/local.dart';
import 'package:server_box/data/file/copy_tree.dart';
import 'package:server_box/data/model/file/file_backend.dart';

import '../../helpers/rust_lib_helper.dart';

void main() {
  late Directory tempDir;
  const backend = LocalFileBackend();

  String at(String relative) => '${tempDir.path}/$relative';

  // A commit without replacing is the native no-replace rename.
  setUpAll(initRustLibForTest);

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('server-box-copy-tree-');
  });

  tearDown(() => tempDir.delete(recursive: true));

  test('a single file is a plan of one, sized', () async {
    await File(at('a.txt')).writeAsString('0123456789');

    final plan = await planCopy(
      backend,
      at('a.txt'),
      at('b.txt'),
      isDir: false,
    );

    expect(plan.items, hasLength(1));
    expect(plan.dirs, isEmpty);
    expect(plan.totalBytes, 10);
  });

  test('a tree is walked before anything is moved', () async {
    // So progress has a denominator from the first byte, rather than a total
    // that keeps growing as the copy discovers more work.
    await Directory(at('src/deep')).create(recursive: true);
    await File(at('src/one.txt')).writeAsString('aaa');
    await File(at('src/deep/two.txt')).writeAsString('bbbb');

    final plan = await planCopy(backend, at('src'), at('dst'), isDir: true);

    expect(plan.totalBytes, 7);
    // Staged beside the destination, which it takes once all of it is there.
    final staging = plan.staged!.staging;
    expect(plan.staged!.target, at('dst'));
    expect(p.dirname(staging), tempDir.path);
    expect(
      plan.items.map((e) => e.to),
      containsAll(['$staging/one.txt', '$staging/deep/two.txt']),
    );
    expect(plan.dirs, containsAll([staging, '$staging/deep']));
  });

  test('copying a tree reproduces it, contents and all', () async {
    await Directory(at('src/deep')).create(recursive: true);
    await File(at('src/one.txt')).writeAsString('hello');
    await File(at('src/deep/two.txt')).writeAsString('world');

    final plan = await planCopy(backend, at('src'), at('dst'), isDir: true);
    final progress = <int>[];
    await runCopy(plan, backend, backend, onProgress: progress.add);

    expect(File(at('dst/one.txt')).readAsStringSync(), 'hello');
    expect(File(at('dst/deep/two.txt')).readAsStringSync(), 'world');
    // Running total, not per-chunk deltas: the last one is everything.
    expect(progress.last, 10);
    expect(progress, orderedEquals(List.of(progress)..sort()));
  });

  test('an empty directory is still created', () async {
    await Directory(at('src/empty')).create(recursive: true);

    final plan = await planCopy(backend, at('src'), at('dst'), isDir: true);
    await runCopy(plan, backend, backend, onProgress: (_) {});

    expect(Directory(at('dst/empty')).existsSync(), isTrue);
    expect(plan.items, isEmpty);
  });

  test(
    'a confirmed destination directory is replaced',
    () async {
      await Directory(at('src')).create();
      await File(at('src/one.txt')).writeAsString('x');
      await Directory(at('dst')).create();

      final plan = await planCopy(backend, at('src'), at('dst'), isDir: true);
      await runCopy(
        plan,
        backend,
        backend,
        onProgress: (_) {},
        replace: true,
      );

      expect(File(at('dst/one.txt')).readAsStringSync(), 'x');
    },
  );

  test(
    'a file that dies halfway leaves nothing under its final name',
    () async {
      // What `write` promises, inherited by every copy that goes through it.
      await File(at('dest.txt')).writeAsString('the good one');

      await expectLater(
        backend.write(
          at('dest.txt'),
          () => Stream<List<int>>.fromIterable([
            utf8.encode('partial'),
          ]).followedBy(Stream.error(StateError('link died'))),
        ),
        throwsA(isA<StateError>()),
      );

      expect(File(at('dest.txt')).readAsStringSync(), 'the good one');
      expect(
        Directory(tempDir.path).listSync().map((e) => p.basename(e.path)),
        ['dest.txt'],
      );
    },
  );

  group('removeMovedSource', () {
    Future<SourceTreeSnapshot> tree() async {
      await Directory(at('src/deep')).create(recursive: true);
      await Directory(at('src/other')).create();
      await File(at('src/one.txt')).writeAsString('one');
      await File(at('src/deep/two.txt')).writeAsString('two');
      await File(at('src/other/three.txt')).writeAsString('three');
      return snapshotSourceTree(backend, at('src'));
    }

    test('an unchanged tree is removed', () async {
      final snapshot = await tree();

      await removeMovedSource(backend, at('src'), snapshot: snapshot);

      expect(Directory(at('src')).existsSync(), isFalse);
    });

    test('a tree holding a link is removed', () async {
      await Directory(at('src')).create();
      await File(at('src/one.txt')).writeAsString('one');
      await Link(at('src/link')).create(at('src/one.txt'));
      final snapshot = await snapshotSourceTree(backend, at('src'));

      await removeMovedSource(backend, at('src'), snapshot: snapshot);

      expect(Directory(at('src')).existsSync(), isFalse);
    });

    test('a link to a directory is removed, never walked into', () async {
      await Directory(at('outside')).create();
      await File(at('outside/keep.txt')).writeAsString('keep');
      await Directory(at('src')).create();
      await Link(at('src/link')).create(at('outside'));
      final snapshot = await snapshotSourceTree(backend, at('src'));

      expect(snapshot.dirChildren.keys, [at('src')]);
      await removeMovedSource(backend, at('src'), snapshot: snapshot);

      expect(Directory(at('src')).existsSync(), isFalse);
      expect(File(at('outside/keep.txt')).readAsStringSync(), 'keep');
    });

    test('a dangling link is removed', () async {
      await Directory(at('src')).create();
      await Link(at('src/dangling')).create(at('nowhere'));
      final snapshot = await snapshotSourceTree(backend, at('src'));

      await removeMovedSource(backend, at('src'), snapshot: snapshot);

      expect(Directory(at('src')).existsSync(), isFalse);
    });

    test('a directory swapped for a link is not descended into', () async {
      final snapshot = await tree();
      await Directory(at('outside')).create();
      await File(at('outside/three.txt')).writeAsString('three');
      await Directory(at('src/other')).delete(recursive: true);
      await Link(at('src/other')).create(at('outside'));

      await expectLater(
        removeMovedSource(backend, at('src'), snapshot: snapshot),
        throwsA(isA<MoveConflictException>()),
      );
      expect(File(at('outside/three.txt')).existsSync(), isTrue);
    });

    test('a change anywhere keeps the whole tree', () async {
      // So a retry finds every entry where it was.
      final snapshot = await tree();
      await File(
        at('src/deep/two.txt'),
      ).writeAsString(' appended', mode: FileMode.append);
      await File(at('src/other/new.txt')).writeAsString('new');

      await expectLater(
        removeMovedSource(backend, at('src'), snapshot: snapshot),
        throwsA(isA<MoveConflictException>()),
      );

      expect(File(at('src/one.txt')).existsSync(), isTrue);
      expect(File(at('src/other/three.txt')).existsSync(), isTrue);
      expect(File(at('src/deep/two.txt')).readAsStringSync(), 'two appended');
      expect(File(at('src/other/new.txt')).existsSync(), isTrue);
    });

    test('a parent that can be searched but not read is enough', () async {
      // Home directories are often 0711.
      // The immediate parent, so listing it instead of a `stat` would fail.
      await Directory(at('home/me')).create(recursive: true);
      await File(at('home/me/a.txt')).writeAsString('a');
      final chmod = Process.runSync('chmod', ['711', at('home/me')]);
      expect(chmod.exitCode, 0);
      addTearDown(() => Process.runSync('chmod', ['755', at('home/me')]));

      final snapshot = await snapshotSourceTree(backend, at('home/me/a.txt'));
      await removeMovedSource(backend, at('home/me/a.txt'), snapshot: snapshot);

      expect(File(at('home/me/a.txt')).existsSync(), isFalse);
    }, skip: Platform.isWindows);

    test('a changed single file is kept', () async {
      await File(at('a.txt')).writeAsString('a');
      final snapshot = await snapshotSourceTree(backend, at('a.txt'));
      await File(at('a.txt')).writeAsString('ab');

      await expectLater(
        removeMovedSource(backend, at('a.txt'), snapshot: snapshot),
        throwsA(isA<MoveConflictException>()),
      );
      expect(File(at('a.txt')).readAsStringSync(), 'ab');
    });

    test('a cancelled move removes nothing', () async {
      final snapshot = await tree();

      await expectLater(
        removeMovedSource(
          backend,
          at('src'),
          snapshot: snapshot,
          cancelled: () => true,
        ),
        throwsA(isA<CopyCancelled>()),
      );
      expect(File(at('src/one.txt')).existsSync(), isTrue);
      expect(File(at('src/deep/two.txt')).existsSync(), isTrue);
    });
  });

  group('committing without replacing', () {
    test('a file taken since is not overwritten', () async {
      await File(at('a.txt')).writeAsString('mine');
      await File(at('b.txt')).writeAsString('theirs');
      final plan = await planCopy(
        backend,
        at('a.txt'),
        at('b.txt'),
        isDir: false,
      );

      await expectLater(
        runCopy(plan, backend, backend, onProgress: (_) {}),
        throwsA(isA<DestinationExistsException>()),
      );
      expect(File(at('b.txt')).readAsStringSync(), 'theirs');
      expect(Directory(tempDir.path).listSync(), hasLength(2));
    });

    test('a tree onto a directory taken since is refused', () async {
      await Directory(at('src')).create();
      await File(at('src/one.txt')).writeAsString('mine');
      await Directory(at('dst')).create();
      await File(at('dst/one.txt')).writeAsString('theirs');
      final plan = await planCopy(backend, at('src'), at('dst'), isDir: true);

      await expectLater(
        runCopy(plan, backend, backend, onProgress: (_) {}),
        throwsA(anything),
      );
      expect(File(at('dst/one.txt')).readAsStringSync(), 'theirs');
      // The staged tree is gone with the failure.
      expect(
        Directory(tempDir.path).listSync().map((e) => p.basename(e.path)),
        unorderedEquals(['src', 'dst']),
      );
    });

    test('a confirmed replacement swaps the whole tree', () async {
      await Directory(at('src')).create();
      await File(at('src/one.txt')).writeAsString('new');
      await Directory(at('dst')).create();
      await File(at('dst/old.txt')).writeAsString('old');
      final plan = await planCopy(backend, at('src'), at('dst'), isDir: true);

      await runCopy(plan, backend, backend, onProgress: (_) {}, replace: true);

      expect(File(at('dst/one.txt')).readAsStringSync(), 'new');
      expect(File(at('dst/old.txt')).existsSync(), isFalse);
      expect(
        Directory(tempDir.path).listSync().map((e) => p.basename(e.path)),
        unorderedEquals(['src', 'dst']),
      );
    });

    test('a failed copy leaves the replaced tree in place', () async {
      await Directory(at('dst')).create();
      await File(at('dst/old.txt')).writeAsString('old');
      final plan = CopyPlan(
        items: [CopyItem(from: at('missing.txt'), to: '${at('dst')}.staged/x')],
        dirs: ['${at('dst')}.staged'],
        totalBytes: 0,
        staged: (staging: '${at('dst')}.staged', target: at('dst')),
      );

      await expectLater(
        runCopy(plan, backend, backend, onProgress: (_) {}, replace: true),
        throwsA(anything),
      );
      expect(File(at('dst/old.txt')).readAsStringSync(), 'old');
      expect(Directory('${at('dst')}.staged').existsSync(), isFalse);
    });

    test('a rename that only changes letter case goes through', () async {
      await File(at('readme.md')).writeAsString('mine');

      await backend.rename(at('readme.md'), at('README.md'), replace: false);

      expect(
        Directory(tempDir.path).listSync().map((e) => p.basename(e.path)),
        ['README.md'],
      );
      expect(File(at('README.md')).readAsStringSync(), 'mine');
    });

    test('a replacement reports the old tree while it is aside', () async {
      await Directory(at('src')).create();
      await File(at('src/one.txt')).writeAsString('new');
      await Directory(at('dst')).create();
      final plan = await planCopy(backend, at('src'), at('dst'), isDir: true);
      final asides = <(String, String)>[];
      final staged = <String>[];

      await runCopy(
        plan,
        backend,
        backend,
        onProgress: (_) {},
        replace: true,
        onStaging: staged.add,
        onAside: (aside, target) async {
          asides.add((aside, target));
          return true;
        },
      );

      expect(asides, hasLength(2));
      expect(asides.first.$2, at('dst'));
      expect(asides.last, ('', ''));
      expect(staged, [plan.staged!.staging, '']);
    });

    test('a tree changed since it was approved is not replaced', () async {
      await Directory(at('src')).create();
      await File(at('src/one.txt')).writeAsString('new');
      await Directory(at('dst')).create();
      final approved = await backend.stat(at('dst'));
      final plan = await planCopy(backend, at('src'), at('dst'), isDir: true);
      // Directory times are second-grained on some filesystems.
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      await File(at('dst/theirs.txt')).writeAsString('theirs');

      await expectLater(
        runCopy(
          plan,
          backend,
          backend,
          onProgress: (_) {},
          replace: true,
          approved: approved,
        ),
        throwsA(isA<DestinationExistsException>()),
      );
      expect(File(at('dst/theirs.txt')).readAsStringSync(), 'theirs');
      expect(File(at('dst/one.txt')).existsSync(), isFalse);
    });

    test('an unchanged approved tree is replaced', () async {
      await Directory(at('src')).create();
      await File(at('src/one.txt')).writeAsString('new');
      await Directory(at('dst')).create();
      await File(at('dst/old.txt')).writeAsString('old');
      final approved = await backend.stat(at('dst'));
      final plan = await planCopy(backend, at('src'), at('dst'), isDir: true);

      await runCopy(
        plan,
        backend,
        backend,
        onProgress: (_) {},
        replace: true,
        approved: approved,
      );
      expect(File(at('dst/one.txt')).readAsStringSync(), 'new');
      expect(File(at('dst/old.txt')).existsSync(), isFalse);
    });

    test('a refused move aside leaves the old tree in place', () async {
      await Directory(at('src')).create();
      await File(at('src/one.txt')).writeAsString('new');
      await Directory(at('dst')).create();
      await File(at('dst/old.txt')).writeAsString('old');
      final plan = await planCopy(backend, at('src'), at('dst'), isDir: true);

      await expectLater(
        runCopy(
          plan,
          backend,
          backend,
          onProgress: (_) {},
          replace: true,
          onAside: (_, _) async => false,
        ),
        throwsA(isA<CopyCancelled>()),
      );
      expect(File(at('dst/old.txt')).readAsStringSync(), 'old');
      expect(
        Directory(tempDir.path).listSync().map((e) => p.basename(e.path)),
        unorderedEquals(['src', 'dst']),
      );
    });

    test(
      'commitStagedTree restores aside and refuses commit if moved tree no longer matches approved',
      () async {
        final approved = FileEntry(
          name: 'dst',
          kind: FileKind.dir,
          modified: DateTime.utc(2026, 1, 1, 0, 0, 1),
          mode: 0x1ed,
        );
        final changed = FileEntry(
          name: 'dst',
          kind: FileKind.dir,
          modified: DateTime.utc(2026, 1, 1, 0, 0, 2),
          mode: 0x1ed,
        );
        final dest = _MutatingAsideBackend(
          initialTarget: approved,
          asideAfterMove: changed,
        );
        final asides = <(String, String)>[];

        await expectLater(
          commitStagedTree(
            dest,
            (staging: '/parent/dst.sb-part-1', target: '/parent/dst'),
            replace: true,
            approved: approved,
            onAside: (aside, target) async {
              asides.add((aside, target));
              return true;
            },
          ),
          throwsA(isA<DestinationExistsException>()),
        );

        expect(dest.renames, [
          (from: '/parent/dst', to: asides.first.$1, replace: false),
          (from: asides.first.$1, to: '/parent/dst', replace: false),
        ]);
        expect(dest.removed, isEmpty);
        expect(asides, hasLength(2));
        expect(asides.last, ('', ''));
      },
    );

    test(
      'commitStagedTree inspects aside without following symlinks on statFollowsLinks backends',
      () async {
        final approved = FileEntry(
          name: 'dst',
          kind: FileKind.dir,
          modified: DateTime.utc(2026, 1, 1, 0, 0, 1),
          mode: 0x1ed,
        );
        final danglingLink = FileEntry(
          name: 'placeholder',
          kind: FileKind.link,
          modified: DateTime.utc(2026, 1, 1, 0, 0, 1),
          mode: 0x1ed,
          linkTarget: '/nowhere',
        );
        final dest = _FollowLinksAsideBackend(
          initialTarget: approved,
          asideEntryInListing: danglingLink,
        );
        final asides = <(String, String)>[];

        await expectLater(
          commitStagedTree(
            dest,
            (staging: '/parent/dst.sb-part-1', target: '/parent/dst'),
            replace: true,
            approved: approved,
            onAside: (aside, target) async {
              asides.add((aside, target));
              return true;
            },
          ),
          throwsA(isA<DestinationExistsException>()),
        );

        // Must restore the dangling link back to target instead of dropping it
        // because stat(aside) returned null.
        expect(dest.renames, [
          (from: '/parent/dst', to: asides.first.$1, replace: false),
          (from: asides.first.$1, to: '/parent/dst', replace: false),
        ]);
        expect(asides.last, ('', ''));
      },
    );

    test('a rename onto a name taken since is refused', () async {
      await File(at('a.txt')).writeAsString('mine');
      await File(at('b.txt')).writeAsString('theirs');

      await expectLater(
        backend.rename(at('a.txt'), at('b.txt'), replace: false),
        throwsA(isA<DestinationExistsException>()),
      );
      expect(File(at('a.txt')).readAsStringSync(), 'mine');
      expect(File(at('b.txt')).readAsStringSync(), 'theirs');

      await backend.rename(at('a.txt'), at('c.txt'), replace: false);
      expect(File(at('c.txt')).readAsStringSync(), 'mine');
    });
  });

  test(
    'a replay reopens the source without double-counting progress',
    () async {
      final source = _ReplaySource();
      final dest = _ReplayDestination();
      final progress = <int>[];
      const plan = CopyPlan(
        items: [CopyItem(from: '/from', to: '/to', size: 6)],
        dirs: [],
        totalBytes: 6,
      );

      await runCopy(plan, source, dest, onProgress: progress.add);

      expect(source.reads, 2);
      expect(dest.attempts, [
        [1, 2, 3, 4, 5, 6],
        [1, 2, 3, 4, 5, 6],
      ]);
      expect(progress, [1, 3, 6]);
    },
  );
}

extension _Follow<T> on Stream<T> {
  Stream<T> followedBy(Stream<T> other) async* {
    yield* this;
    yield* other;
  }
}

abstract class _TestBackend implements FileBackend {
  @override
  FileBackendTraits get traits => const FileBackendTraits();

  @override
  Future<void> chmod(String path, int mode) async {}

  @override
  Future<void> close() async {}

  @override
  Future<List<FileEntry>> list(String path) async => const [];

  @override
  Future<void> mkdir(String path) async {}

  @override
  Future<List<String>> reachableRoots() async => const [];

  @override
  Future<void> remove(String path, {bool recursive = false}) async {}

  @override
  Future<void> rename(String from, String to, {bool replace = true}) async {}

  @override
  Future<FileEntry?> stat(String path, {bool followLinks = false}) async =>
      null;

  @override
  Future<String> resolvePath(String path) async => path;

  @override
  FileBackend withoutEscalation() => this;
}

final class _ReplaySource extends _TestBackend {
  int reads = 0;

  @override
  Stream<List<int>> read(String path, {int offset = 0}) async* {
    reads++;
    yield const [1];
    yield const [2, 3];
    yield const [4, 5, 6];
  }

  @override
  Future<void> write(
    String path,
    Stream<List<int>> Function() open, {
    int? size,
    void Function(String staging)? onStaging,
    void Function(FileEntry entry)? onWrittenEntry,
    bool replace = true,
  }) => throw UnsupportedError('source only');
}

final class _ReplayDestination extends _TestBackend {
  final attempts = <List<int>>[];

  @override
  Stream<List<int>> read(String path, {int offset = 0}) =>
      throw UnsupportedError('destination only');

  @override
  Future<void> write(
    String path,
    Stream<List<int>> Function() open, {
    int? size,
    void Function(String staging)? onStaging,
    void Function(FileEntry entry)? onWrittenEntry,
    bool replace = true,
  }) async {
    attempts.add(await open().expand((chunk) => chunk).toList());
    attempts.add(await open().expand((chunk) => chunk).toList());
  }
}

final class _MutatingAsideBackend extends _TestBackend {
  _MutatingAsideBackend({
    required this.initialTarget,
    required this.asideAfterMove,
  });

  final FileEntry initialTarget;
  final FileEntry asideAfterMove;
  final renames = <({String from, String to, bool replace})>[];
  final removed = <String>[];
  String? _asidePath;

  @override
  Future<FileEntry?> stat(String path, {bool followLinks = false}) async {
    if (path == '/parent/dst' && _asidePath == null) return initialTarget;
    if (path == _asidePath) return asideAfterMove;
    return null;
  }

  @override
  Future<void> rename(String from, String to, {bool replace = true}) async {
    renames.add((from: from, to: to, replace: replace));
    if (from == '/parent/dst') {
      _asidePath = to;
    } else if (from == _asidePath && to == '/parent/dst') {
      _asidePath = null;
    }
  }

  @override
  Future<void> remove(String path, {bool recursive = false}) async {
    removed.add(path);
  }

  @override
  Stream<List<int>> read(String path, {int offset = 0}) =>
      throw UnsupportedError('unused');

  @override
  Future<void> write(
    String path,
    Stream<List<int>> Function() open, {
    int? size,
    void Function(String staging)? onStaging,
    void Function(FileEntry entry)? onWrittenEntry,
    bool replace = true,
  }) => throw UnsupportedError('unused');
}

final class _FollowLinksAsideBackend extends _TestBackend {
  _FollowLinksAsideBackend({
    required this.initialTarget,
    required this.asideEntryInListing,
  });

  final FileEntry initialTarget;
  final FileEntry asideEntryInListing;
  final renames = <({String from, String to, bool replace})>[];
  String? _asidePath;

  @override
  FileBackendTraits get traits =>
      const FileBackendTraits(statFollowsLinks: true);

  @override
  Future<FileEntry?> stat(String path, {bool followLinks = false}) async {
    // Dangling symlinks vanish from a following stat().
    if (path == _asidePath) return null;
    if (path == '/parent/dst' && _asidePath == null) return initialTarget;
    return null;
  }

  @override
  Future<List<FileEntry>> list(String path) async {
    if (path != '/parent') return const [];
    if (_asidePath case final aside?) {
      return [
        FileEntry(
          name: p.basename(aside),
          kind: asideEntryInListing.kind,
          modified: asideEntryInListing.modified,
          mode: asideEntryInListing.mode,
          linkTarget: asideEntryInListing.linkTarget,
        ),
      ];
    }
    return [initialTarget];
  }

  @override
  Future<void> rename(String from, String to, {bool replace = true}) async {
    renames.add((from: from, to: to, replace: replace));
    if (from == '/parent/dst') {
      _asidePath = to;
    } else if (from == _asidePath && to == '/parent/dst') {
      _asidePath = null;
    }
  }

  @override
  Stream<List<int>> read(String path, {int offset = 0}) =>
      throw UnsupportedError('unused');

  @override
  Future<void> write(
    String path,
    Stream<List<int>> Function() open, {
    int? size,
    void Function(String staging)? onStaging,
    void Function(FileEntry entry)? onWrittenEntry,
    bool replace = true,
  }) => throw UnsupportedError('unused');
}
