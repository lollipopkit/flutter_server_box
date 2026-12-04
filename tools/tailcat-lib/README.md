# `libtailcat` native library packaging

ServerBox's native Tailcat SSH transport (`lib/core/ssh/tailcat_ffi.dart` + `lib/core/ssh/tailcat_socket.dart`) speaks directly to upstream `github.com/tailscale/tailcat`'s C ABI v1 (`cmd/libtailcat`, `tailcat.h`).

No Go code is forked in this repository and no CocoaPods dependency is introduced.

## Build from upstream `tailscale/tailcat`

Pin or clone upstream `github.com/tailscale/tailcat` (`v0.8.0+`, commit `9245129f` or later) and run:

```sh
# macOS / Linux / Windows (host shared library)
TAILCAT_SRC=/path/to/tailcat sh tools/tailcat-lib/build.sh host build/tailcat

# Android (arm64-v8a / armeabi-v7a / x86_64)
TAILCAT_SRC=/path/to/tailcat ANDROID_NDK_HOME=/path/to/ndk \
  sh tools/tailcat-lib/build.sh android build/tailcat

# iOS + macOS XCFramework (requires full Xcode with iOS SDK)
TAILCAT_SRC=/path/to/tailcat sh tools/tailcat-lib/build.sh ios build/tailcat
```

## Runtime lookup order

`TailcatLibrary.open()` searches in this order:

1. Explicit `libraryPath` argument (tests) or `SERVERBOX_TAILCAT_LIB` environment variable.
2. Process image (`DynamicLibrary.process()`) on iOS/macOS when `CTailcat.xcframework` is statically linked (`-force_load` / `tc_abi_version` retained).
3. Platform shared library (`libtailcat.dylib`, `libtailcat.so`, `libtailcat.dll`, or `CTailcat.framework/CTailcat`).

If `libtailcat` is not bundled in a build, all existing SSH connection types (Direct, Jump, Proxy, ProxyCommand) continue to work untouched, and attempting a Tailcat connection returns an `SSHErr` stating the library is unavailable.
