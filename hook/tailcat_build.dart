import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:flutter_rust_bridge_hooks/flutter_rust_bridge_hooks.dart';

/// Adds a locally staged Tailcat library through Flutter's native asset packager.
Future<void> bundleTailcat(BuildInput input, BuildOutputBuilder output) async {
  if (!input.config.buildCodeAssets) return;
  final config = input.config.code;
  final arch = config.targetArchitecture;
  final String relativePath;
  switch (config.targetOS) {
    case OS.android:
      final abi = switch (arch) {
        Architecture.arm64 => 'arm64-v8a',
        Architecture.arm => 'armeabi-v7a',
        Architecture.x64 => 'x86_64',
        _ => null,
      };
      if (abi == null) return;
      relativePath = 'jniLibs/$abi/libtailcat.so';
    case OS.iOS:
      final sdk = config.iOS.targetSdk == IOSSdk.iPhoneOS
          ? 'iphoneos'
          : 'iphonesimulator';
      final appleArch = switch (arch) {
        Architecture.arm64 => 'arm64',
        Architecture.x64 => 'x86_64',
        _ => null,
      };
      if (appleArch == null) return;
      relativePath = 'ios/$sdk/$appleArch/libtailcat.dylib';
    case OS.macOS:
      final appleArch = switch (arch) {
        Architecture.arm64 => 'arm64',
        Architecture.x64 => 'x86_64',
        _ => null,
      };
      if (appleArch == null) return;
      relativePath = 'macos/$appleArch/libtailcat.dylib';
    case OS.linux:
      final linuxArch = switch (arch) {
        Architecture.arm64 => 'arm64',
        Architecture.x64 => 'x86_64',
        _ => null,
      };
      if (linuxArch == null) return;
      relativePath = 'linux/$linuxArch/libtailcat.so';
    case OS.windows:
      final winArch = switch (arch) {
        Architecture.arm64 => 'arm64',
        Architecture.x64 => 'x86_64',
        _ => null,
      };
      if (winArch == null) return;
      relativePath = 'windows/$winArch/libtailcat.dll';
    default:
      return;
  }

  final source = File.fromUri(
    input.packageRoot.resolve('tools/tailcat-lib/prebuilt/$relativePath'),
  );
  if (!await source.exists()) {
    // A later staging run must invalidate this cached, asset-free build.
    var directory = source.parent;
    while (!await directory.exists()) {
      directory = directory.parent;
    }
    output.dependencies.add(directory.uri);
    return;
  }
  output.dependencies.add(source.uri);
  output.assets.code.add(
    CodeAsset(
      package: input.packageName,
      name: 'tailcat',
      linkMode: DynamicLoadingBundled(),
      file: source.uri,
    ),
  );
}
