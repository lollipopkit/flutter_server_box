import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/file/file_ref.dart';
import 'package:server_box/view/page/file/send_to.dart';

void main() {
  test('a directory is not copied into itself', () {
    expect(
      canTransferEntry(
        const LocalFileRef('/a/b'),
        const LocalFileRef('/a/b/c/b'),
        isDir: true,
      ),
      isFalse,
    );
  });

  test('nothing goes onto a directory that holds it', () {
    // Replacing `/a/c` would remove `/a/c/c` before it was copied.
    expect(
      canTransferEntry(
        const LocalFileRef('/a/c/c'),
        const LocalFileRef('/a/c'),
        isDir: true,
      ),
      isFalse,
    );
    expect(
      canTransferEntry(
        const LocalFileRef('/a/c/c'),
        const LocalFileRef('/a/c'),
        isDir: false,
      ),
      isFalse,
    );
  });

  test('a sibling is allowed', () {
    expect(
      canTransferEntry(
        const LocalFileRef('/a/c/x'),
        const LocalFileRef('/a/x'),
        isDir: true,
      ),
      isTrue,
    );
    expect(
      canTransferEntry(
        const LocalFileRef('/data/x'),
        const LocalFileRef('/data2'),
        isDir: false,
      ),
      isTrue,
    );
  });

  test('a path through a symlinked directory is the same place', () async {
    final dir = await Directory.systemTemp.createTemp('server-box-send-');
    addTearDown(() => dir.delete(recursive: true));
    final root = await dir.resolveSymbolicLinks();
    await Directory('$root/real/sub').create(recursive: true);
    await Link('$root/alias').create('$root/real');

    // Onto itself, spelled through the link.
    expect(
      canTransferEntry(
        LocalFileRef('$root/real/a.txt'),
        LocalFileRef('$root/alias/a.txt'),
        isDir: false,
      ),
      isFalse,
    );
    // Into its own descendant, spelled through the link.
    expect(
      canTransferEntry(
        LocalFileRef('$root/real'),
        LocalFileRef('$root/alias/sub/real'),
        isDir: true,
      ),
      isFalse,
    );
    // The link itself is an entry of its own.
    expect(
      canTransferEntry(
        LocalFileRef('$root/alias'),
        LocalFileRef('$root/real/sub/alias'),
        isDir: false,
      ),
      isTrue,
    );
  }, skip: Platform.isWindows);
}
