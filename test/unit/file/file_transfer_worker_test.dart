import 'dart:async';
import 'dart:isolate';

import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/file/transfer.dart';
import 'package:server_box/data/file/transfer_worker.dart';
import 'package:server_box/data/model/file/file_ref.dart';
import 'package:server_box/data/model/route/server_route.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/src/rust/frb_generated.dart';

import '../../helpers/route_fixture.dart';
import '../../helpers/rust_lib_helper.dart';
import '../../helpers/test_db.dart';

void _silentReadyEntryPoint(SendPort mainSendPort) {
  final port = ReceivePort();
  mainSendPort.send(port.sendPort);
  port.listen((dynamic _) {});
}

void _neverReadyEntryPoint(SendPort mainSendPort) {
  // Keeps the isolate alive without sending its command port.
  final port = ReceivePort();
  port.listen((dynamic _) {});
}

void _throwingEntryPoint(SendPort mainSendPort) {
  final port = ReceivePort();
  mainSendPort.send(port.sendPort);
  port.listen((dynamic _) {
    throw StateError('boom in transfer worker');
  });
}

void _prematureExitEntryPoint(SendPort mainSendPort) {
  final port = ReceivePort();
  mainSendPort.send(port.sendPort);
  port.listen((dynamic _) {
    port.close();
  });
}

void _finishingEntryPoint(SendPort mainSendPort) {
  final port = ReceivePort();
  mainSendPort.send(port.sendPort);
  port.listen((dynamic _) {
    mainSendPort.send(FileTransferStage.preparing);
    mainSendPort.send(const Duration(milliseconds: 5));
    mainSendPort.send(FileTransferStage.finished);
    port.close();
  });
}

void _unknownEventEntryPoint(SendPort mainSendPort) {
  final port = ReceivePort();
  mainSendPort.send(port.sendPort);
  port.listen((dynamic _) {
    unawaited(isolateMessageHandler('not-a-transfer-event', mainSendPort));
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    await openTestDb();
  });

  tearDown(() async {
    await getIt.reset();
    await closeTestDb();
  });

  FileTransfer sampleJob() => FileTransfer(
    from: const LocalFileRef('/source'),
    to: const LocalFileRef('/destination'),
  );

  test(
    'dispose during spawn kills the isolate and prevents the job from starting',
    () async {
      final spawnStarted = Completer<void>();
      final spawnRelease = Completer<void>();
      final events = <Object>[];

      final worker = FileTransferWorker(
        onNotify: events.add,
        onAside: (_) => true,
        job: sampleJob(),
        entryPoint: _silentReadyEntryPoint,
        spawn: (entryPoint, message, {onError, onExit}) async {
          spawnStarted.complete();
          await spawnRelease.future;
          return Isolate.spawn(
            entryPoint,
            message,
            onError: onError,
            onExit: onExit,
          );
        },
      );

      final initializing = worker.init();
      await spawnStarted.future;
      worker.dispose();
      spawnRelease.complete();
      await initializing;

      expect(events, isEmpty);
    },
  );

  test(
    'dispose while waiting for isolate readiness returns without hanging',
    () async {
      final spawned = Completer<void>();
      final events = <Object>[];

      final worker = FileTransferWorker(
        onNotify: events.add,
        onAside: (_) => true,
        job: sampleJob(),
        entryPoint: _neverReadyEntryPoint,
        spawn: (entryPoint, message, {onError, onExit}) async {
          final isolate = await Isolate.spawn(
            entryPoint,
            message,
            onError: onError,
            onExit: onExit,
          );
          spawned.complete();
          return isolate;
        },
      );

      final initializing = worker.init();
      await spawned.future;
      worker.dispose();
      await initializing;

      expect(events, isEmpty);
    },
  );

  test('uncaught isolate error is forwarded to onNotify', () async {
    final notified = Completer<Object>();
    final worker = FileTransferWorker(
      onAside: (_) => true,
      onNotify: (event) {
        if (!notified.isCompleted) notified.complete(event);
      },
      job: sampleJob(),
      entryPoint: _throwingEntryPoint,
    );
    addTearDown(worker.dispose);

    await worker.init();
    final event = await notified.future.timeout(const Duration(seconds: 5));

    expect(event, isA<TransferWorkerException>());
    expect(event.toString(), contains('boom in transfer worker'));
  });

  test('premature isolate exit is forwarded as an error to onNotify', () async {
    final notified = Completer<Object>();
    final worker = FileTransferWorker(
      onAside: (_) => true,
      onNotify: (event) {
        if (!notified.isCompleted) notified.complete(event);
      },
      job: sampleJob(),
      entryPoint: _prematureExitEntryPoint,
    );
    addTearDown(worker.dispose);

    await worker.init();
    final event = await notified.future.timeout(const Duration(seconds: 5));

    expect(event, isA<TransferWorkerExitedException>());
  });

  test(
    'normal completion followed by isolate exit does not emit an exit error',
    () async {
      final finished = Completer<void>();
      final events = <Object>[];
      final worker = FileTransferWorker(
        onAside: (_) => true,
        onNotify: (event) {
          events.add(event);
          if (event == FileTransferStage.finished && !finished.isCompleted) {
            finished.complete();
          }
        },
        job: sampleJob(),
        entryPoint: _finishingEntryPoint,
      );
      addTearDown(worker.dispose);

      await worker.init();
      await finished.future.timeout(const Duration(seconds: 5));
      // Allow onExit to arrive after the isolate closes its ReceivePort.
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(events, contains(FileTransferStage.finished));
      expect(events.whereType<TransferWorkerExitedException>(), isEmpty);
      expect(events.whereType<TransferWorkerException>(), isEmpty);
    },
  );

  test(
    'unknown isolate event surfaces as TransferWorkerException via onError',
    () async {
      final notified = Completer<Object>();
      final worker = FileTransferWorker(
        onAside: (_) => true,
        onNotify: (event) {
          if (!notified.isCompleted) notified.complete(event);
        },
        job: sampleJob(),
        entryPoint: _unknownEventEntryPoint,
      );
      addTearDown(worker.dispose);

      await worker.init();
      final event = await notified.future.timeout(const Duration(seconds: 5));

      expect(event, isA<TransferWorkerException>());
      expect(event.toString(), contains('unknown event'));
    },
  );

  test(
    'transferNeedsNativeLibrary allows local-to-SFTP uploads without RustLib and guards native-dependent jobs',
    () async {
      final sftpSpi = seedSshServer(name: 'srv', id: 'srv', host: '10.0.0.1');
      final scpSpi = seedSshServer(
        name: 'srv',
        id: 'srv-scp',
        host: '10.0.0.1',
        sshUsage: const SshUsage(fileTransport: SshFileTransport.scp),
      );
      final sftpRef = SshFileRef.forServer(sftpSpi, '/remote/file.txt');
      final scpRef = SshFileRef.forServer(scpSpi, '/remote/file.txt');
      const localRef = LocalFileRef('/tmp/file.txt');

      expect(
        transferNeedsNativeLibrary(
          FileTransfer(from: localRef, to: sftpRef, replace: false),
        ),
        isFalse,
      );
      expect(
        transferNeedsNativeLibrary(
          FileTransfer(from: localRef, to: sftpRef, replace: true),
        ),
        isFalse,
      );
      expect(
        transferNeedsNativeLibrary(
          FileTransfer(from: sftpRef, to: localRef, replace: true),
        ),
        isFalse,
      );
      expect(
        transferNeedsNativeLibrary(
          FileTransfer(from: sftpRef, to: localRef, replace: false),
        ),
        isTrue,
      );
      expect(
        transferNeedsNativeLibrary(
          FileTransfer(from: sftpRef, to: localRef, isDir: true, replace: true),
        ),
        isTrue,
      );
      expect(
        transferNeedsNativeLibrary(
          FileTransfer(from: localRef, to: scpRef, replace: true),
        ),
        isTrue,
      );

      // Simulate an uninitialized RustLib in this isolate (the global test
      // config initializes RustLib for BLAKE3 route IDs).
      final wasInitialized = RustLib.instance.initialized;
      if (wasInitialized) {
        RustLib.dispose();
        addTearDown(initRustLibForTest);
      }

      final replies = ReceivePort();
      addTearDown(replies.close);
      await isolateMessageHandler(
        FileTransfer(from: sftpRef, to: localRef, replace: false),
        replies.sendPort,
      );
      final first = await replies.first.timeout(const Duration(seconds: 5));
      expect(first, isA<TransferNativeLibraryMissing>());
    },
  );
}
