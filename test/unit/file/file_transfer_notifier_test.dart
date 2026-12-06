import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/file/transfer.dart';
import 'package:server_box/data/file/transfer_worker.dart';
import 'package:server_box/data/model/file/file_ref.dart';
import 'package:server_box/data/provider/file_transfer.dart';
import 'package:server_box/data/store/stores.dart';

import '../../helpers/rust_lib_helper.dart';
import '../../helpers/test_db.dart';

void main() {
  // A copy commits without replacing, through the native no-replace rename.
  setUpAll(initRustLibForTest);

  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late ProviderContainer container;

  setUp(() async {
    await openTestDb();
    tempDir = await Directory.systemTemp.createTemp('sb-transfer-notifier-');
    container = ProviderContainer();
  });

  tearDown(() async {
    container.read(fileTransferProvider.notifier).dispose();
    container.dispose();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
    await getIt.reset();
    await closeTestDb();
  });

  test('add runs local copy, updates state, and completes completer true', () async {
    final src = File('${tempDir.path}/src.txt');
    final dst = File('${tempDir.path}/dst.txt');
    await src.writeAsString('transfer notifier payload');

    final notifier = container.read(fileTransferProvider.notifier);
    final done = Completer<bool>();
    final id = notifier.add(
      FileTransfer(from: LocalFileRef(src.path), to: LocalFileRef(dst.path)),
      completer: done,
    );

    expect(notifier.get(id), isNotNull);
    expect(container.read(fileTransferProvider).transfers, hasLength(1));

    final finished = await done.future.timeout(const Duration(seconds: 5));
    expect(finished, isTrue);
    expect(await dst.readAsString(), 'transfer notifier payload');

    final status = notifier.get(id)!;
    expect(status.status, FileTransferStage.finished);
    expect(status.error, isNull);
    expect(container.read(fileTransferProvider).revision, greaterThan(1));
  });

  test('cancel removes row and completes completer with false', () async {
    final src = File('${tempDir.path}/big.bin');
    final dst = File('${tempDir.path}/big-copy.bin');
    // Missing source isn't needed; cancel immediately after add before _runHere finishes.
    await src.writeAsBytes(List<int>.filled(2 * 1024 * 1024, 7));

    final notifier = container.read(fileTransferProvider.notifier);
    final done = Completer<bool>();
    final id = notifier.add(
      FileTransfer(from: LocalFileRef(src.path), to: LocalFileRef(dst.path)),
      completer: done,
    );

    notifier.cancel(id);

    expect(notifier.get(id), isNull);
    expect(container.read(fileTransferProvider).transfers, isEmpty);
    expect(await done.future, isFalse);
  });

  test('cancel during commit keeps row visible and retains error if commit fails', () async {
    final src = File('${tempDir.path}/commit-src.bin');
    final dst = File('${tempDir.path}/commit-dst.bin');
    await src.writeAsBytes(List<int>.filled(2 * 1024 * 1024, 9));

    final notifier = container.read(fileTransferProvider.notifier);
    final done = Completer<bool>();
    final id = notifier.add(
      FileTransfer(from: LocalFileRef(src.path), to: LocalFileRef(dst.path)),
      completer: done,
    );
    final status = notifier.get(id)!;

    expect(
      status.onAside(
        TransferAside('${tempDir.path}/dst.sb-part-1', '${tempDir.path}/dst'),
      ),
      isTrue,
    );

    notifier.cancel(id);

    expect(notifier.get(id), same(status));
    expect(status.cancelling, isTrue);
    expect(done.isCompleted, isFalse);

    final failure = Exception('commit failed');
    status.onNotify(failure);

    expect(notifier.get(id), same(status));
    expect(status.error, same(failure));
    expect(status.cancelling, isFalse);
    expect(await done.future, isFalse);
  });

  test('cancel with unknown id is a no-op', () {
    final notifier = container.read(fileTransferProvider.notifier);
    final revBefore = container.read(fileTransferProvider).revision;

    notifier.cancel(999999);

    expect(container.read(fileTransferProvider).revision, revBefore);
    expect(notifier.get(999999), isNull);
  });

  test('dispose clears all transfers', () async {
    final src = File('${tempDir.path}/a.txt');
    final dst = File('${tempDir.path}/b.txt');
    await src.writeAsString('abc');

    final notifier = container.read(fileTransferProvider.notifier);
    final done = Completer<bool>();
    notifier.add(
      FileTransfer(from: LocalFileRef(src.path), to: LocalFileRef(dst.path)),
      completer: done,
    );
    await done.future.timeout(const Duration(seconds: 5));
    expect(container.read(fileTransferProvider).transfers, hasLength(1));

    notifier.dispose();
    expect(container.read(fileTransferProvider).transfers, isEmpty);
  });

  test('refreshTransferSpeeds updates loading transfer speed and bumps revision', () async {
    final src = File('${tempDir.path}/s.txt');
    final dst = File('${tempDir.path}/d.txt');
    await src.writeAsString('hello');

    final notifier = container.read(fileTransferProvider.notifier);
    final done = Completer<bool>();
    final id = notifier.add(
      FileTransfer(from: LocalFileRef(src.path), to: LocalFileRef(dst.path)),
      completer: done,
    );
    await done.future.timeout(const Duration(seconds: 5));

    final status = notifier.get(id)!;
    // Simulate an active loading state with a deterministic sample delta
    // independent of the real copy's final progress timestamp.
    status.status = FileTransferStage.loading;
    final baseline = DateTime.now().add(const Duration(seconds: 1));
    status.transferredBytes = 0;
    status.refreshSpeed(baseline);
    status.transferredBytes = 1024;
    final revBefore = container.read(fileTransferProvider).revision;

    notifier.refreshTransferSpeeds(baseline.add(const Duration(seconds: 1)));

    expect(status.speedBytesPerSecond, 1024);
    expect(container.read(fileTransferProvider).revision, greaterThan(revBefore));
  });
}
