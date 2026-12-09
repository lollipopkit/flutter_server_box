import 'dart:async';
import 'dart:io';

import 'package:fl_lib/theme.dart';
import 'package:fl_pi_llm/fl_pi_llm.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/app.dart';
import 'package:server_box/core/monitor/monitor_login_devices.dart';
import 'package:server_box/core/service/theme_host.dart';
import 'package:server_box/src/rust/frb_generated.dart';

/// Runs before every test file.
///
/// The shared theme code reads the app's settings through a host set once at
/// launch; the app does it in `main`, and this is the tests' launch. The store
/// it reads is resolved per call, so each test's own store is the one read.
///
/// fl_lib reads themes in Rust and fl_pi_llm reads skills in Rust; the app
/// loads both at launch. Here they are the libraries the build hooks put under
/// `build/native_assets`.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  initThemeHost();
  installAppRoutes();
  // The platform Keychain/Keystore is not there under `flutter test`, and
  // what one test's agent handed out is not the next test's.
  MonitorLoginDevices.store = MemoryDeviceTokenStore();
  setUp(MonitorLoginDevices.resetForTest);
  if (_nativeAsset('fl_lib_ffi') case final lib?) {
    await ThemeRust.ensureInitialized(library: lib);
  }
  if (_nativeAsset('fl_pi_llm') case final lib?) {
    await FlPiLlm.loadLibrary(externalLibrary: lib);
  }
  if (!RustLib.instance.initialized) {
    if (_nativeAsset('sbm_ffi') case final lib?) {
      await RustLib.init(externalLibrary: lib);
    }
  }
  await testMain();
}

ExternalLibrary? _nativeAsset(String name) {
  final candidates = switch (Platform.operatingSystem) {
    'macos' => [
      'build/native_assets/macos/lib$name.dylib',
      if (name == 'sbm_ffi') 'target/debug/lib$name.dylib',
    ],
    'windows' => [
      'build/native_assets/windows/$name.dll',
      if (name == 'sbm_ffi') 'target/debug/$name.dll',
    ],
    _ => [
      'build/native_assets/linux/lib$name.so',
      if (name == 'sbm_ffi') 'target/debug/lib$name.so',
    ],
  };
  for (final path in candidates) {
    if (File(path).existsSync()) return ExternalLibrary.open(path);
  }
  return null;
}
