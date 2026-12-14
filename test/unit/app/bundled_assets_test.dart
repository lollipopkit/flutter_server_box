import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  // App Store validation walks everything inside `Runner.app` and treats a
  // file it reads as executable code as a nested code object that must be
  // signed on its own. Nothing under `flutter_assets` is.
  test('no bundled asset reads as executable code', () {
    const scriptSuffixes = ['.sh', '.bash', '.zsh', '.py', '.pl', '.rb'];

    final assets = _declaredAssets();
    expect(assets, isNotEmpty, reason: 'pubspec.yaml assets: could not be read');

    for (final path in assets) {
      expect(
        scriptSuffixes.any(path.endsWith),
        isFalse,
        reason: '$path has a script suffix and cannot be bundled',
      );

      final bytes = File(path).readAsBytesSync();
      expect(
        bytes.length >= 2 && bytes[0] == 0x23 && bytes[1] == 0x21,
        isFalse,
        reason: '$path starts with a shebang and cannot be bundled',
      );
    }
  });
}

List<String> _declaredAssets() {
  final assets = <String>[];
  var inSection = false;

  for (final line in File('pubspec.yaml').readAsLinesSync()) {
    if (RegExp(r'^  assets:\s*$').hasMatch(line)) {
      inSection = true;
      continue;
    }
    if (!inSection) continue;

    final entry = RegExp(r'^    -\s+(\S+)\s*$').firstMatch(line);
    if (entry == null) {
      if (line.trim().isEmpty || line.trimLeft().startsWith('#')) continue;
      break;
    }

    final path = entry.group(1)!;
    if (path.endsWith('/')) {
      final dir = Directory(path);
      if (dir.existsSync()) {
        assets.addAll(dir.listSync().whereType<File>().map((f) => f.path));
      }
    } else {
      assets.add(path);
    }
  }

  return assets;
}
