import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart'
    show PlatformInt64;
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/sync/lkc.dart';
import 'package:server_box/data/model/app/bak/backup2.dart';
import 'package:server_box/data/res/misc.dart';

final class _FakeSyncKeyHandle implements SyncKeyHandle {
  bool throwOnOpen = false;

  @override
  bool get isDisposed => false;

  @override
  void dispose() {}

  @override
  Future<void> check({required bool force}) async {}

  @override
  String id() => 'fake-key';

  @override
  String nameOf({required List<int> data}) => 'hash-${utf8.decode(data)}';

  @override
  Future<Uint8List> seal({required List<int> plain}) async =>
      Uint8List.fromList(plain);

  @override
  Future<Uint8List> open({required List<int> sealed}) async {
    if (throwOnOpen) throw StateError('decrypt failed');
    return Uint8List.fromList(sealed);
  }
}

final class _FakeLkcSync implements LkcSync {
  final files = <String, ({Uint8List bytes, DateTime? updatedAt})>{};
  final backupVersions = <String, Uint8List>{};
  final missingVersions = <String>{};
  final uploaded = <String>[];
  final deleted = <String>[];

  LkcSyncError? uploadError;
  Object? downloadVersionError;

  @override
  bool get isDisposed => false;

  @override
  void dispose() {}

  @override
  Future<List<LkcSyncFile>> list() async => [
    for (final MapEntry(key: name, value: entry) in files.entries)
      LkcSyncFile(
        name: name,
        etag: 'etag-$name',
        size: BigInt.from(entry.bytes.length),
        updatedAt: entry.updatedAt?.toUtc().toIso8601String() ?? 'not-a-date',
      ),
  ];

  @override
  Future<String> upload({
    required String name,
    required String from,
    String? ifMatch,
  }) async {
    if (uploadError case final err?) throw err;
    final bytes = await File(from).readAsBytes();
    files[name] = (bytes: bytes, updatedAt: DateTime.utc(2026, 1, 10));
    uploaded.add(name);
    return 'etag-$name';
  }

  @override
  Future<LkcFetched> download({
    required String name,
    required String to,
    String? known,
  }) async {
    final entry = files[name];
    if (entry == null) {
      return const LkcFetched(missing: true, saved: false);
    }
    await File(to).writeAsBytes(entry.bytes, flush: true);
    return LkcFetched(missing: false, saved: true, etag: 'etag-$name');
  }

  @override
  Future<bool> delete({required String name, String? ifMatch}) async {
    deleted.add(name);
    files.remove(name);
    return true;
  }

  @override
  Future<List<LkcSyncVersion>> versions({required String name}) async {
    if (name != Miscs.bakFileName) return const [];
    return [
      for (final etag in {...backupVersions.keys, ...missingVersions})
        LkcSyncVersion(
          etag: etag,
          size: BigInt.from(backupVersions[etag]?.length ?? 0),
          writtenAt: DateTime.utc(2026, 1, 1).toIso8601String(),
          replacedAt: DateTime.utc(2026, 1, 2).toIso8601String(),
        ),
    ];
  }

  @override
  Future<LkcFetched> downloadVersion({
    required String name,
    required String etag,
    required String to,
  }) async {
    if (downloadVersionError case final err?) throw err;
    if (missingVersions.contains(etag)) {
      return const LkcFetched(missing: true, saved: false);
    }
    final bytes = backupVersions[etag];
    if (bytes == null) {
      return const LkcFetched(missing: true, saved: false);
    }
    await File(to).writeAsBytes(bytes, flush: true);
    return LkcFetched(missing: false, saved: true, etag: etag);
  }

  @override
  Future<LkcAppended> append({required String key, required List<int> body}) =>
      throw UnimplementedError();

  @override
  Future<LkcSnapshot?> downloadSnapshot({required String to}) =>
      throw UnimplementedError();

  @override
  Future<String?> head({required String name}) => throw UnimplementedError();

  @override
  Stream<LkcSyncEvent> listen() => throw UnimplementedError();

  @override
  PlatformInt64 offsetMs() => throw UnimplementedError();

  @override
  Future<String> putSnapshot({required PlatformInt64 seq, required String from}) =>
      throw UnimplementedError();

  @override
  Future<LkcLogRead> readLog({
    required PlatformInt64 after,
    String? log,
    int? limit,
  }) => throw UnimplementedError();

  @override
  void stopListening() {}
}

Uint8List _backupBytesWithThemes(List<String> blobNames) {
  final bak = BackupV2(
    version: BackupV2.formatVer,
    date: 1700000000000,
    spis: const {},
    snippets: const {},
    keys: const {},
    container: const {},
    history: const {},
    settings: const {},
    themes: {
      for (var i = 0; i < blobNames.length; i++)
        'theme-$i': {'blob': blobNames[i]},
    },
  );
  return Uint8List.fromList(utf8.encode(bak.toJsonString()));
}

void main() {
  final now = DateTime.utc(2026, 6, 10, 12);
  final old = now.subtract(const Duration(days: 2));
  final withinGrace = now.subtract(const Duration(hours: 12));

  late _FakeLkcSync sync;
  late _FakeSyncKeyHandle key;
  late LkcThemeBlobs blobs;

  setUp(() {
    sync = _FakeLkcSync();
    key = _FakeSyncKeyHandle();
    blobs = LkcThemeBlobs.forTest(
      syncFactory: () async => sync,
      keyProvider: ({bool create = true}) async => key,
      now: () => now,
    );
  });

  test('put deduplicates against listed remote blobs', () async {
    final existingName = 'blob-hash-alpha.age';
    sync.files[existingName] = (
      bytes: Uint8List.fromList(utf8.encode('alpha')),
      updatedAt: old,
    );

    blobs.begin();
    final name1 = await blobs.put('t1', Uint8List.fromList(utf8.encode('alpha')));
    final name2 = await blobs.put('t2', Uint8List.fromList(utf8.encode('beta')));

    expect(name1, existingName);
    expect(name2, 'blob-hash-beta.age');
    expect(sync.uploaded, ['blob-hash-beta.age']);
  });

  test('put ignores LkcSyncErrorKind.changed race and rethrows other errors', () async {
    sync.uploadError = const LkcSyncError(
      kind: LkcSyncErrorKind.changed,
      detail: 'already uploaded by peer',
    );

    blobs.begin();
    final name = await blobs.put('t1', Uint8List.fromList(utf8.encode('raced')));
    expect(name, 'blob-hash-raced.age');

    sync.uploadError = const LkcSyncError(
      kind: LkcSyncErrorKind.unreachable,
      detail: 'offline',
    );
    await expectLater(
      blobs.put('t2', Uint8List.fromList(utf8.encode('other'))),
      throwsA(isA<LkcSyncError>()),
    );
  });

  test('sweep respects grace window, used blobs, keep() retention, and non-blob files', () async {
    sync.files[Miscs.bakFileName] = (
      bytes: Uint8List.fromList(const [1, 2, 3]),
      updatedAt: old,
    );
    sync.files['blob-used.age'] = (
      bytes: Uint8List.fromList(utf8.encode('used')),
      updatedAt: old,
    );
    sync.files['blob-kept.age'] = (
      bytes: Uint8List.fromList(utf8.encode('kept')),
      updatedAt: old,
    );
    sync.files['blob-recent.age'] = (
      bytes: Uint8List.fromList(utf8.encode('recent')),
      updatedAt: withinGrace,
    );
    sync.files['blob-no-date.age'] = (
      bytes: Uint8List.fromList(utf8.encode('nodate')),
      updatedAt: null,
    );
    sync.files['blob-stale.age'] = (
      bytes: Uint8List.fromList(utf8.encode('stale')),
      updatedAt: old,
    );

    blobs.begin();
    // Mark blob-used via put (deduped) and blob-kept via keep().
    sync.files['blob-hash-used.age'] = (
      bytes: Uint8List.fromList(utf8.encode('used')),
      updatedAt: old,
    );
    await blobs.put('t1', Uint8List.fromList(utf8.encode('used')));
    blobs.keep(['blob-kept.age']);

    await blobs.sweep();

    expect(sync.deleted, unorderedEquals(['blob-used.age', 'blob-stale.age']));
    expect(sync.files.keys, containsAll([
      Miscs.bakFileName,
      'blob-hash-used.age',
      'blob-kept.age',
      'blob-recent.age',
      'blob-no-date.age',
    ]));
  });

  test('sweep retains blobs named by kept backup versions and skips missing versions', () async {
    sync.files['blob-in-version.age'] = (
      bytes: Uint8List.fromList(utf8.encode('v')),
      updatedAt: old,
    );
    sync.files['blob-orphan.age'] = (
      bytes: Uint8List.fromList(utf8.encode('o')),
      updatedAt: old,
    );
    sync.backupVersions['v1'] = _backupBytesWithThemes(['blob-in-version.age']);
    sync.missingVersions.add('v-gone');

    blobs.begin();
    await blobs.sweep();

    expect(sync.deleted, ['blob-orphan.age']);
    expect(sync.files.containsKey('blob-in-version.age'), isTrue);
  });

  test('sweep deletes nothing when a version download throws', () async {
    sync.files['blob-orphan.age'] = (
      bytes: Uint8List.fromList(utf8.encode('o')),
      updatedAt: old,
    );
    sync.backupVersions['v1'] = _backupBytesWithThemes([]);
    sync.downloadVersionError = StateError('network timeout');

    blobs.begin();
    await blobs.sweep();

    expect(sync.deleted, isEmpty);
    expect(sync.files.containsKey('blob-orphan.age'), isTrue);
  });

  test('sweep deletes nothing when opening a kept version throws', () async {
    sync.files['blob-orphan.age'] = (
      bytes: Uint8List.fromList(utf8.encode('o')),
      updatedAt: old,
    );
    sync.backupVersions['v1'] = _backupBytesWithThemes([]);
    key.throwOnOpen = true;

    blobs.begin();
    await blobs.sweep();

    expect(sync.deleted, isEmpty);
    expect(sync.files.containsKey('blob-orphan.age'), isTrue);
  });

  test('get downloads and opens blob, throwing ThemeBlobMissingException when missing', () async {
    sync.files['blob-present.age'] = (
      bytes: Uint8List.fromList(utf8.encode('payload')),
      updatedAt: now,
    );

    final data = await blobs.get('t1', 'blob-present.age');
    expect(utf8.decode(data), 'payload');

    await expectLater(
      blobs.get('t2', 'blob-missing.age'),
      throwsA(isA<ThemeBlobMissingException>()),
    );
  });
}
