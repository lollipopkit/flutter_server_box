import 'dart:io';

import 'package:flutter_rust_bridge_hooks/flutter_rust_bridge_hooks.dart';

import 'deployment_target.dart';
import 'rust_build_environment.dart';
import 'tailscale_build.dart';

/// Builds `crates/sbm_ffi` and `native/tailscale` and hands the results to the
/// Dart/Flutter SDK as code assets.
///
/// This replaces cargokit, which drove cargo from a CocoaPods `script_phase` on
/// Apple platforms, a CMake step on Linux and Windows, and a gradle plugin on
/// Android — four integrations, one per platform, and the Apple one had no
/// Swift Package Manager equivalent: a SwiftPM build tool plugin runs in a
/// sandbox that denies writes to the project directory, so cargo cannot write
/// `target/` or `~/.cargo` from one. That mattered because CocoaPods' registry
/// goes read-only on 2026-12-02 and Flutter's fallback to it is removed some
/// time after.
///
/// A build hook sidesteps the question rather than answering it: it is neither
/// a pod nor a Swift package, so it produces no `.podspec` and no
/// `Package.swift`, and the same file covers all five platforms.
void main(List<String> args) async {
  await build(args, (input, output) async {
    await FlutterRustBridgeNativeAssetsBuilder(
      cratePath: 'crates/sbm_ffi',
      extraCargoEnvironmentVariables: {
        ...reproducibleCargoEnvironment(
          environment: Platform.environment,
          packageRoot: Directory.fromUri(input.packageRoot).path,
          isWindows: Platform.isWindows,
        ),
        ...deploymentTargetEnvironment(input),
      },
    ).run(input: input, output: output);
    await buildTailscaleAsset(input, output);
  });
}
