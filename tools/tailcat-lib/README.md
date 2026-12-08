# `libtailcat` native library packaging

ServerBox's native Tailcat SSH transport (`lib/core/ssh/tailcat_ffi.dart` + `lib/core/ssh/tailcat_socket.dart`) speaks directly to upstream `github.com/tailscale/tailcat`'s C ABI v1 (`cmd/libtailcat`, `tailcat.h`).

No Go code is forked in this repository and no CocoaPods dependency is introduced.

## Build from upstream `tailscale/tailcat`

Pin or clone upstream `github.com/tailscale/tailcat` (`v0.8.0+`, commit `9245129f` or later) and run:

```sh
# macOS / Linux / Windows (host shared library)
TAILCAT_SRC=/path/to/tailcat sh tools/tailcat-lib/build.sh host build/tailcat

# Android (run once per deployment ABI, with the NDK pinned in android/ndk-version.txt)
TAILCAT_SRC=/path/to/tailcat ANDROID_NDK_HOME=/path/to/ndk \
  ANDROID_ABI=arm64-v8a sh tools/tailcat-lib/build.sh android tools/tailcat-lib/prebuilt

# iOS simulator on Apple silicon (use APPLE_ARCH=x86_64 on Intel)
TAILCAT_SRC=/path/to/tailcat APPLE_SDK=iphonesimulator APPLE_ARCH=arm64 \
  sh tools/tailcat-lib/build.sh ios-shared tools/tailcat-lib/prebuilt

# iOS device
TAILCAT_SRC=/path/to/tailcat APPLE_SDK=iphoneos \
  sh tools/tailcat-lib/build.sh ios-shared tools/tailcat-lib/prebuilt

# Standalone static XCFramework (requires full Xcode with iOS SDK)
TAILCAT_SRC=/path/to/tailcat sh tools/tailcat-lib/build.sh ios build/tailcat
```

The Flutter build hook (`hook/tailcat_build.dart`) automatically includes staged
libraries under `tools/tailcat-lib/prebuilt/` for the target platform and
architecture:

- Android: `jniLibs/<abi>/libtailcat.so` (`arm64-v8a`, `armeabi-v7a`, `x86_64`)
- iOS: `ios/<sdk>/<arch>/libtailcat.dylib` (`iphoneos`/`iphonesimulator`, `arm64`/`x86_64`)
- macOS: `macos/<arch>/libtailcat.dylib` (`arm64`, `x86_64`)
- Linux: `linux/<arch>/libtailcat.so` (`arm64`, `x86_64`)
- Windows: `windows/<arch>/libtailcat.dll` (`arm64`, `x86_64`)

Flutter places the Android library in the APK and creates and signs the iOS
framework. The iOS framework exports only the Tailcat C API so Go runtime
symbols stay private to the framework. The staging directory is ignored by Git.
Distribution builds must stage each required slice. The upstream BSD-3-Clause
notice is included in the app's license screen.

## Run the mobile SSH integration test

Start a temporary authenticated SSH service behind a Tailcat peer. Use a
disposable SSH key, since Flutter embeds the test defines in the application.
Put `TAILCAT_TEST_ADDRESS`, `TAILCAT_TEST_USER`, the expected OpenSSH
`TAILCAT_TEST_FINGERPRINT`, and `TAILCAT_TEST_PRIVATE_KEY_B64` in a private JSON
file. Set `TAILCAT_TEST_PORT` for a port other than 22 or
`TAILCAT_TEST_DERP_MAP_URL` for a custom relay map.

```sh
flutter test integration_test/tailcat_ssh_test.dart -d <device> \
  --dart-define-from-file=/path/to/private-test-defines.json
```

Verified on an arm64 Android API 36 emulator and an arm64 iOS 27.2 simulator.
Both installed debug apps loaded their bundled native library, verified an
OpenSSH host fingerprint on a Linux VPS, authenticated with an SSH key, and
checked a remote command's output over Tailcat.

## Runtime lookup order

`TailcatLibrary.open()` searches in this order:

1. Explicit `libraryPath` argument (tests) or `SERVERBOX_TAILCAT_LIB` environment variable.
2. Process image (`DynamicLibrary.process()`) on iOS/macOS when `CTailcat.xcframework` is statically linked (`-force_load` / `tc_abi_version` retained).
3. Platform shared library, including the mobile build's `libtailcat.so` on
   Android or `tailcat.framework` in the iOS app.

If `libtailcat` is not bundled in a build, all existing SSH connection types (Direct, Jump, Proxy, ProxyCommand) continue to work untouched, and attempting a Tailcat connection returns an `SSHErr` stating the library is unavailable.
