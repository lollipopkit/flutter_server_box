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
}
