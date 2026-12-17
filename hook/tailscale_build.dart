import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:hooks/hooks.dart';

import 'deployment_target.dart';

/// Builds `native/tailscale` (`serverbox_tsnet`, backed by `tailscale.com/tsnet`)
/// as a Dart native code asset.
///
/// The Go module is compiled with `-trimpath -buildvcs=false -ldflags="-s -w"`
/// and the minimal feature-omission tags in `native/tailscale/build_tags.txt`
/// so release binaries stay reproducible and compact across all five platforms.
///
/// Set `hooks: user_defines: server_box: tailscale: false` in `pubspec.yaml`
/// to skip compiling the Go native library in environments without a Go
/// toolchain; the Dart runtime degrades cleanly
/// (`TailscaleManager.shared.isAvailable == false`).
Future<void> buildTailscaleAsset(BuildInput input, BuildOutputBuilder output) async {
  if (!input.config.buildCodeAssets) return;
  if (input.userDefines['tailscale'] == false) {
    return;
  }

  final root = input.packageRoot;
  final goDir = root.resolve('native/tailscale/');
  final goMod = File.fromUri(goDir.resolve('go.mod'));
  if (!goMod.existsSync()) return;

  final goBin = _findGoBinary();
  if (goBin == null) {
    throw StateError(
      'Go toolchain not found on PATH while building native/tailscale. '
      'Install Go or set hooks.user_defines.server_box.tailscale: false in '
      'pubspec.yaml to build without it.',
    );
  }

  final code = input.config.code;
  final targetOS = code.targetOS;
  final targetArch = code.targetArchitecture;
  final goos = _goosOf(targetOS);
  final goarch = _goarchOf(targetArch);
  if (goos == null || goarch == null) return;

  final tagsFile = File.fromUri(goDir.resolve('build_tags.txt'));
  final baseTags = tagsFile.existsSync()
      ? tagsFile
            .readAsLinesSync()
            .map((l) => l.trim())
            .where((l) => l.isNotEmpty && !l.startsWith('#'))
            .toList()
      : const <String>[];
  final tags = <String>[
    ...baseTags,
    if (targetOS == OS.iOS) 'ios',
  ];

  final isIos = targetOS == OS.iOS;
  final buildMode = isIos ? 'c-archive' : 'c-shared';
  final fileName = switch (targetOS) {
    OS.macOS || OS.iOS => 'libserverbox_tsnet.dylib',
    OS.linux || OS.android => 'libserverbox_tsnet.so',
    OS.windows => 'serverbox_tsnet.dll',
    _ => 'libserverbox_tsnet.so',
  };

  final targetSubdir =
      isIos && code.iOS.targetSdk == IOSSdk.iPhoneSimulator
          ? '${goos}_sim_$goarch'
          : '${goos}_$goarch';
  final outDirUri = input.outputDirectoryShared.resolve('tailscale/$targetSubdir/');
  final outDir = Directory.fromUri(outDirUri)..createSync(recursive: true);
  final outFile = File.fromUri(outDirUri.resolve(fileName));
  final goOutFile = isIos
      ? File.fromUri(outDirUri.resolve('libserverbox_tsnet.a'))
      : outFile;

  final env = <String, String>{
    ...Platform.environment,
    'CGO_ENABLED': '1',
    'GOOS': goos,
    'GOARCH': goarch,
  };
  // `hooks_runner` strips non-allowlisted environment variables, so offline
  // F-Droid builds signal via `.dart_tool/fdroid-offline`.
  final offline =
      File.fromUri(root.resolve('.dart_tool/fdroid-offline')).existsSync();
  if (offline) {
    env['GOPROXY'] = 'off';
    env['GOTOOLCHAIN'] = 'local';
  }
  if (targetArch == Architecture.arm) {
    env['GOARM'] = '7';
  }
  final cc = code.cCompiler?.compiler.toFilePath();
  if (cc != null && cc.isNotEmpty && !_isMsvcCompiler(cc)) {
    env['CC'] = _quoteCgoFlag(cc);
  }
  final cgoCFlags = <String>[
    if (env['CGO_CFLAGS'] case final existing? when existing.isNotEmpty)
      existing,
  ];
  final cgoLdFlags = <String>[
    if (env['CGO_LDFLAGS'] case final existing? when existing.isNotEmpty)
      existing,
  ];

  String? iosSdkPath;
  String? darwinArch;
  String? iosMinFlag;
  String? iosClang;
  if (targetOS == OS.macOS || isIos) {
    final sdk = targetOS == OS.macOS
        ? 'macosx'
        : (code.iOS.targetSdk == IOSSdk.iPhoneSimulator
              ? 'iphonesimulator'
              : 'iphoneos');
    final sdkPath = _xcrunSdkPath(sdk);
    if (sdkPath != null) {
      env['SDKROOT'] = sdkPath;
      final quotedSdk = _quoteCgoFlag(sdkPath);
      cgoCFlags.addAll(['-isysroot', quotedSdk]);
      cgoLdFlags.addAll(['-isysroot', quotedSdk]);
    }
    if (isIos) {
      iosSdkPath = sdkPath;
      iosClang = _xcrunFind(sdk, 'clang');
      if (iosClang != null) {
        env['CC'] = _quoteCgoFlag(iosClang);
      }
    }
    darwinArch = switch (targetArch) {
      Architecture.arm64 => 'arm64',
      Architecture.x64 => 'x86_64',
      _ => null,
    };
    if (darwinArch != null) {
      cgoCFlags.addAll(['-arch', darwinArch]);
      cgoLdFlags.addAll(['-arch', darwinArch]);
    }
    if (targetOS == OS.macOS) {
      cgoLdFlags.add('-Wl,-headerpad_max_install_names');
      final minMac = formatAppleDeploymentVersion(code.macOS.deploymentVersion);
      if (minMac != null) {
        final minFlag = '-mmacosx-version-min=$minMac';
        cgoCFlags.add(minFlag);
        cgoLdFlags.add(minFlag);
      }
    } else if (isIos) {
      final minIos =
          formatAppleDeploymentVersion(code.iOS.deploymentVersion) ?? '15.0';
      final flagName = code.iOS.targetSdk == IOSSdk.iPhoneSimulator
          ? '-miphonesimulator-version-min'
          : '-miphoneos-version-min';
      iosMinFlag = '$flagName=$minIos';
      cgoCFlags.add(iosMinFlag);
      cgoLdFlags.add(iosMinFlag);
    }
  } else if (targetOS == OS.android) {
    final api = code.android.targetNdkApi;
    final triple = switch (targetArch) {
      Architecture.arm64 => 'aarch64-linux-android',
      Architecture.arm => 'armv7a-linux-androideabi',
      Architecture.x64 => 'x86_64-linux-android',
      Architecture.ia32 => 'i686-linux-android',
      _ => null,
    };
    if (triple != null) {
      cgoCFlags.add('--target=$triple$api');
      cgoLdFlags.add('--target=$triple$api');
    }
    cgoCFlags.add(_quoteCgoFlag('-ffile-prefix-map=${root.toFilePath()}=.'));
    cgoLdFlags.addAll(['-Wl,-z,max-page-size=16384', '-Wl,--build-id=none']);
  } else if (targetOS == OS.linux) {
    cgoCFlags.add(_quoteCgoFlag('-ffile-prefix-map=${root.toFilePath()}=.'));
    cgoLdFlags.add('-Wl,--build-id=none');
  } else if (targetOS == OS.windows) {
    // Statically link MinGW runtime libraries so `serverbox_tsnet.dll` does
    // not depend on external `libgcc_s_seh-1.dll` / `libwinpthread-1.dll`.
    cgoCFlags.add(_quoteCgoFlag('-ffile-prefix-map=${root.toFilePath()}=.'));
    cgoLdFlags.addAll([
      '-static-libgcc',
      '-Wl,-Bstatic',
      '-lpthread',
      '-Wl,-Bdynamic',
    ]);
  }

  if (cgoCFlags.isNotEmpty) {
    env['CGO_CFLAGS'] = cgoCFlags.join(' ');
  }
  if (cgoLdFlags.isNotEmpty) {
    env['CGO_LDFLAGS'] = cgoLdFlags.join(' ');
  }

  // Keep Android symbol table so AGP can extract native debug symbols before stripping.
  final tsVersion = _readTailscaleVersion(goMod);
  final ldFlagsParts = <String>[
    if (targetOS != OS.android) '-s',
    '-w',
    '-buildid=',
    if (tsVersion != null) ...[
      '-X',
      'tailscale.com/version.shortStamp=$tsVersion',
      '-X',
      'tailscale.com/version.longStamp=$tsVersion',
    ],
  ];
  final ldFlags = ldFlagsParts.join(' ');
  final args = <String>[
    'build',
    '-mod=readonly',
    '-buildmode=$buildMode',
    '-trimpath',
    '-buildvcs=false',
    '-ldflags=$ldFlags',
    if (tags.isNotEmpty) '-tags=${tags.join(',')}',
    '-o',
    goOutFile.path,
    '.',
  ];

  final result = await Process.run(
    goBin,
    args,
    workingDirectory: goDir.toFilePath(),
    environment: env,
  );
  if (result.exitCode != 0) {
    throw ProcessException(
      goBin,
      args,
      '${result.stdout}\n${result.stderr}',
      result.exitCode,
    );
  }

  if (isIos) {
    // Flutter's native_assets manifest supports DynamicLoadingBundled and wraps
    // iOS dylibs into frameworks, whereas Go's darwin/ios toolchain only builds
    // c-archive. Link the archive into a framework dylib and clean intermediates.
    final linker = iosClang ?? (cc != null && cc.isNotEmpty ? cc : 'clang');
    final linkArgs = <String>[
      '-dynamiclib',
      if (iosSdkPath != null) ...['-isysroot', iosSdkPath],
      if (darwinArch != null) ...['-arch', darwinArch],
      ?iosMinFlag,
      '-Wl,-force_load,${goOutFile.path}',
      '-Wl,-headerpad_max_install_names',
      '-install_name',
      '@rpath/serverbox_tsnet.framework/serverbox_tsnet',
      '-framework',
      'CoreFoundation',
      '-framework',
      'Security',
      '-framework',
      'SystemConfiguration',
      '-framework',
      'Network',
      '-lresolv',
      '-o',
      outFile.path,
    ];
    final linkResult = await Process.run(
      linker,
      linkArgs,
      workingDirectory: outDir.path,
      environment: env,
    );
    if (linkResult.exitCode != 0) {
      throw ProcessException(
        linker,
        linkArgs,
        '${linkResult.stdout}\n${linkResult.stderr}',
        linkResult.exitCode,
      );
    }
    if (goOutFile.existsSync()) goOutFile.deleteSync();
    final headerFile = File.fromUri(outDirUri.resolve('libserverbox_tsnet.h'));
    if (headerFile.existsSync()) headerFile.deleteSync();
  }

  output.assets.code.add(
    CodeAsset(
      package: input.packageName,
      name: 'serverbox_tsnet',
      linkMode: DynamicLoadingBundled(),
      file: outFile.uri,
    ),
  );

  for (final dep in const ['go.mod', 'go.sum', 'build_tags.txt']) {
    final f = File.fromUri(goDir.resolve(dep));
    if (f.existsSync()) output.dependencies.add(f.uri);
  }
  // The directory itself, so an added or removed source file rebuilds too.
  output.dependencies.add(goDir);
  for (final f in Directory.fromUri(goDir).listSync().whereType<File>()) {
    final name = f.uri.pathSegments.last;
    if (name.endsWith('.go') && !name.endsWith('_test.go')) {
      output.dependencies.add(f.uri);
    }
  }
}

String? _readTailscaleVersion(File goMod) {
  final match = RegExp(
    r'^\s*(?:require\s+)?tailscale\.com\s+v([0-9]+\.[0-9]+\.[0-9]+[^\s]*)',
    multiLine: true,
  ).firstMatch(goMod.readAsStringSync());
  return match?.group(1);
}

String? _goosOf(OS os) => switch (os) {
  OS.android => 'android',
  OS.iOS => 'ios',
  OS.linux => 'linux',
  OS.macOS => 'darwin',
  OS.windows => 'windows',
  _ => null,
};

String? _goarchOf(Architecture arch) => switch (arch) {
  Architecture.arm64 => 'arm64',
  Architecture.x64 => 'amd64',
  Architecture.arm => 'arm',
  Architecture.ia32 => '386',
  _ => null,
};

String? _findGoBinary() {
  final candidates = <String>[
    if (Platform.isWindows) 'go.exe' else 'go',
    if (Platform.isMacOS) ...['/opt/homebrew/bin/go', '/usr/local/go/bin/go'],
    if (Platform.isLinux) ...['/usr/local/go/bin/go', '/usr/bin/go'],
  ];
  for (final c in candidates) {
    try {
      final res = Process.runSync(c, const ['version']);
      if (res.exitCode == 0) return c;
    } catch (_) {}
  }
  return null;
}

bool _isMsvcCompiler(String path) {
  final lower = path.toLowerCase();
  return lower.endsWith(r'\cl.exe') || lower.endsWith('/cl.exe') || lower == 'cl.exe';
}

/// Quotes a single flag for Go's `CGO_CFLAGS`/`CGO_LDFLAGS` (`quoted.Split`),
/// which splits on ASCII whitespace and supports `'...'` / `"..."` without
/// backslash unescaping inside quotes.
String _quoteCgoFlag(String flag) {
  if (!flag.contains(RegExp(r'''[\s'"]'''))) return flag;
  if (!flag.contains("'")) return "'$flag'";
  if (!flag.contains('"')) return '"$flag"';
  throw ArgumentError(
    'CGO flag cannot contain both single and double quotes: $flag',
  );
}

String? _xcrun(List<String> args) {
  try {
    final res = Process.runSync('xcrun', args);
    if (res.exitCode != 0) return null;
    final value = (res.stdout as String).trim();
    return value.isEmpty ? null : value;
  } catch (_) {
    return null;
  }
}

String? _xcrunSdkPath(String sdk) => _xcrun(['--sdk', sdk, '--show-sdk-path']);

String? _xcrunFind(String sdk, String tool) => _xcrun(['--sdk', sdk, '--find', tool]);
