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
    CGO_ENABLED=1 "$GO" build -buildmode=c-shared -tags "$TAGS" -ldflags "-s -w" \
      -o "$OUT_ABS/libtailcat.dylib" ./cmd/libtailcat
    echo "Built $OUT_ABS/libtailcat.dylib"
    ;;
  linux)
    CGO_ENABLED=1 "$GO" build -buildmode=c-shared -tags "$TAGS" -ldflags "-s -w" \
      -o "$OUT_ABS/libtailcat.so" ./cmd/libtailcat
    echo "Built $OUT_ABS/libtailcat.so"
    ;;
  windows)
    CGO_ENABLED=1 "$GO" build -buildmode=c-shared -tags "$TAGS" -ldflags "-s -w" \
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
    case "$ABI" in
      arm64-v8a)
        GOARCH=arm64
        CC="$TOOLCHAIN/aarch64-linux-android${API}-clang"
        ;;
      armeabi-v7a)
        GOARCH=arm
        CC="$TOOLCHAIN/armv7a-linux-androideabi${API}-clang"
        ;;
      x86_64)
        GOARCH=amd64
        CC="$TOOLCHAIN/x86_64-linux-android${API}-clang"
        ;;
      *)
        echo "error: unsupported ANDROID_ABI $ABI" >&2
        exit 1
        ;;
    esac
    mkdir -p "$OUT_ABS/jniLibs/$ABI"
    CGO_ENABLED=1 GOOS=android GOARCH="$GOARCH" CC="$CC" \
      "$GO" build -buildmode=c-shared -tags "$TAGS" -ldflags "-s -w" \
      -o "$OUT_ABS/jniLibs/$ABI/libtailcat.so" ./cmd/libtailcat
    echo "Built $OUT_ABS/jniLibs/$ABI/libtailcat.so"
    ;;
  ios)
    make -C "$TAILCAT_SRC/swift" xcframework
    rm -rf "$OUT_ABS/CTailcat.xcframework"
    cp -R "$TAILCAT_SRC/swift/CTailcat.xcframework" "$OUT_ABS/CTailcat.xcframework"
    echo "Built $OUT_ABS/CTailcat.xcframework"
    ;;
  *)
    echo "error: unknown target '$TARGET' (expected host|macos|linux|windows|android|ios)" >&2
    exit 1
    ;;
esac
