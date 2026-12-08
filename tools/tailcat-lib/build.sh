#!/usr/bin/env sh
# Build upstream github.com/tailscale/tailcat's C ABI v1 library (cmd/libtailcat)
# for macOS, Linux, Windows, Android, or iOS without modifying Go sources.
#
# Usage:
#   TAILCAT_SRC=/path/to/tailcat sh tools/tailcat-lib/build.sh <target> [out-dir]
#
# Targets:
#   host       Current host platform shared library (default)
#   macos      macOS shared library (.dylib) for current arch
#   linux      Linux shared library (.so) for current arch
#   windows    Windows DLL (.dll) via MinGW-w64 gcc
#   android    Android shared library (arm64-v8a; set ANDROID_NDK_HOME)
#   ios        iOS/macOS CTailcat.xcframework via upstream swift/Makefile (Xcode + iOS SDK)
#   ios-shared iOS dylib for Flutter packaging (APPLE_SDK and APPLE_ARCH select the slice)
set -eu

TARGET="${1:-host}"
OUT_DIR="${2:-build/tailcat}"
TAILCAT_SRC="${TAILCAT_SRC:-}"
GO="${GO:-go}"

if [ -z "$TAILCAT_SRC" ] || [ ! -f "$TAILCAT_SRC/cmd/libtailcat/main.go" ]; then
  echo "error: set TAILCAT_SRC to a checkout of github.com/tailscale/tailcat (v0.8.0+)" >&2
  exit 1
fi

TAGS="$(cat "$TAILCAT_SRC/build-tags.txt")"
mkdir -p "$OUT_DIR"
OUT_ABS="$(cd "$OUT_DIR" && pwd)"

if [ "$TARGET" = "host" ]; then
  case "$(uname -s)" in
    Darwin) TARGET="macos" ;;
    Linux) TARGET="linux" ;;
    MINGW*|MSYS*|CYGWIN*) TARGET="windows" ;;
    *) echo "error: unsupported host OS $(uname -s)" >&2; exit 1 ;;
  esac
fi

cd "$TAILCAT_SRC"
case "$TARGET" in
  macos)
    CGO_ENABLED=1 "$GO" build -trimpath -buildmode=c-shared -tags "$TAGS" \
      -ldflags "-s -w -buildid=" \
      -o "$OUT_ABS/libtailcat.dylib" ./cmd/libtailcat
    echo "Built $OUT_ABS/libtailcat.dylib"
    ;;
  linux)
    CGO_ENABLED=1 "$GO" build -trimpath -buildmode=c-shared -tags "$TAGS" \
      -ldflags "-s -w -buildid=" \
      -o "$OUT_ABS/libtailcat.so" ./cmd/libtailcat
    echo "Built $OUT_ABS/libtailcat.so"
    ;;
  windows)
    CGO_ENABLED=1 "$GO" build -trimpath -buildmode=c-shared -tags "$TAGS" \
      -ldflags "-s -w -buildid=" \
      -o "$OUT_ABS/libtailcat.dll" ./cmd/libtailcat
    echo "Built $OUT_ABS/libtailcat.dll"
    ;;
  android)
    if [ -z "${ANDROID_NDK_HOME:-}" ]; then
      echo "error: ANDROID_NDK_HOME must point to an Android NDK installation" >&2
      exit 1
    fi
    ABI="${ANDROID_ABI:-arm64-v8a}"
    API="${ANDROID_API:-24}"
    HOST_TAG="$(uname -s | tr '[:upper:]' '[:lower:]')-$(uname -m)"
    case "$HOST_TAG" in
      darwin-arm64|darwin-x86_64) HOST_TAG="darwin-x86_64" ;;
      linux-x86_64) HOST_TAG="linux-x86_64" ;;
    esac
    TOOLCHAIN="$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/$HOST_TAG/bin"
    EXTRA_GOARM=""
    EXTRA_CGO_LDFLAGS="${CGO_LDFLAGS:-}"
    case "$ABI" in
      arm64-v8a)
        GOARCH=arm64
        CC="$TOOLCHAIN/aarch64-linux-android${API}-clang"
        EXTRA_CGO_LDFLAGS="$EXTRA_CGO_LDFLAGS -Wl,-z,max-page-size=16384"
        ;;
      armeabi-v7a)
        GOARCH=arm
        EXTRA_GOARM=7
        CC="$TOOLCHAIN/armv7a-linux-androideabi${API}-clang"
        ;;
      x86_64)
        GOARCH=amd64
        CC="$TOOLCHAIN/x86_64-linux-android${API}-clang"
        EXTRA_CGO_LDFLAGS="$EXTRA_CGO_LDFLAGS -Wl,-z,max-page-size=16384"
        ;;
      *)
        echo "error: unsupported ANDROID_ABI $ABI" >&2
        exit 1
        ;;
    esac
    mkdir -p "$OUT_ABS/jniLibs/$ABI"
    CGO_ENABLED=1 GOOS=android GOARCH="$GOARCH" GOARM="$EXTRA_GOARM" CC="$CC" \
      CGO_LDFLAGS="$EXTRA_CGO_LDFLAGS" \
      "$GO" build -trimpath -buildmode=c-shared -tags "$TAGS" \
      -ldflags "-s -w -buildid=" \
      -o "$OUT_ABS/jniLibs/$ABI/libtailcat.so" ./cmd/libtailcat
    echo "Built $OUT_ABS/jniLibs/$ABI/libtailcat.so"
    ;;
  ios)
    make -C "$TAILCAT_SRC/swift" xcframework
    rm -rf "$OUT_ABS/CTailcat.xcframework"
    cp -R "$TAILCAT_SRC/swift/CTailcat.xcframework" "$OUT_ABS/CTailcat.xcframework"
    echo "Built $OUT_ABS/CTailcat.xcframework"
    ;;
  ios-shared)
    APPLE_SDK="${APPLE_SDK:-iphonesimulator}"
    APPLE_ARCH="${APPLE_ARCH:-arm64}"
    case "$APPLE_SDK:$APPLE_ARCH" in
      iphoneos:arm64) CLANG_TARGET=arm64-apple-ios15.0; GOARCH=arm64 ;;
      iphonesimulator:arm64) CLANG_TARGET=arm64-apple-ios15.0-simulator; GOARCH=arm64 ;;
      iphonesimulator:x86_64) CLANG_TARGET=x86_64-apple-ios15.0-simulator; GOARCH=amd64 ;;
      *) echo "error: unsupported Apple SDK/architecture $APPLE_SDK:$APPLE_ARCH" >&2; exit 1 ;;
    esac
    SDK_PATH="$(xcrun --sdk "$APPLE_SDK" --show-sdk-path)"
    CLANG="$(xcrun --sdk "$APPLE_SDK" --find clang)"
    SLICE="$OUT_ABS/ios/$APPLE_SDK/$APPLE_ARCH"
    mkdir -p "$SLICE"
    WORK="$(mktemp -d "$SLICE/.build.XXXXXXXX")"
    trap 'rm -rf "$WORK"' EXIT
    trap 'exit 1' HUP INT TERM
    cat >"$WORK/cc" <<'EOF'
#!/bin/sh
exec "$TAILCAT_CLANG" -target "$TAILCAT_CLANG_TARGET" -isysroot "$TAILCAT_SDK_PATH" "$@"
EOF
    chmod +x "$WORK/cc"
    TAILCAT_CLANG="$CLANG" TAILCAT_CLANG_TARGET="$CLANG_TARGET" TAILCAT_SDK_PATH="$SDK_PATH" \
      CGO_ENABLED=1 GOOS=ios GOARCH="$GOARCH" CC="$WORK/cc" \
      "$GO" build -trimpath -buildmode=c-archive -tags "ios,$TAGS" \
      -ldflags "-s -w -buildid=" \
      -o "$WORK/libtailcat.a" ./cmd/libtailcat
    # Keep Go runtime symbols private to this framework.
    xcrun nm -gjU "$WORK/libtailcat.a" | awk '/^_tc_/' | sort -u >"$WORK/exports"
    if ! grep -qx '_tc_abi_version' "$WORK/exports"; then
      echo 'error: libtailcat does not export tc_abi_version' >&2
      exit 1
    fi
    "$CLANG" -target "$CLANG_TARGET" -isysroot "$SDK_PATH" -dynamiclib \
      -Wl,-install_name,@rpath/tailcat.framework/tailcat \
      -Wl,-force_load,"$WORK/libtailcat.a" -Wl,-exported_symbols_list,"$WORK/exports" \
      -framework CoreFoundation -framework Security -lresolv -o "$WORK/libtailcat.dylib"
    mv "$WORK/libtailcat.dylib" "$SLICE/libtailcat.dylib"
    echo "Built $SLICE/libtailcat.dylib"
    ;;
  *)
    echo "error: unknown target '$TARGET' (expected host|macos|linux|windows|android|ios|ios-shared)" >&2
    exit 1
    ;;
esac
