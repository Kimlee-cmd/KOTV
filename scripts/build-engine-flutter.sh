#!/usr/bin/env bash
# 编译 Go 引擎并放入 Flutter assets（桌面）或 jniLibs（Android）。
# 用法:
#   ./scripts/build-engine-flutter.sh              # 本机 OS/ARCH
#   ./scripts/build-engine-flutter.sh android       # arm64 + armeabi-v7a（需 NDK）
#   ./scripts/build-engine-flutter.sh android-x64   # x86_64（安卓模拟器）
#   ./scripts/build-engine-flutter.sh android-arm64
#   ./scripts/build-engine-flutter.sh android-arm
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT_DIR="$ROOT/flutter/assets/engine"
mkdir -p "$OUT_DIR"
TARGET="${1:-host}"
NAME=kotv-engine

cd "$ROOT"

resolve_ndk() {
  if [[ -n "${ANDROID_NDK_HOME:-}" && -d "${ANDROID_NDK_HOME}" ]]; then
    return
  fi
  for cand in \
    "$HOME/Library/Android/sdk/ndk"/* \
    "$HOME/Android/Sdk/ndk"/* \
    /usr/local/lib/android/sdk/ndk/* \
    "${ANDROID_HOME:-}/ndk"/*
  do
    if [[ -d "$cand" ]]; then
      ANDROID_NDK_HOME="$cand"
      return
    fi
  done
  : "${ANDROID_NDK_HOME:?set ANDROID_NDK_HOME or install Android NDK}"
}

build_android_abi() {
  local abi="$1"  # arm64-v8a | armeabi-v7a
  local api=24
  local prebuilt cc cxx goarch goarm=""
  prebuilt="$(ls -d "$ANDROID_NDK_HOME"/toolchains/llvm/prebuilt/* | head -1)"
  case "$abi" in
    arm64-v8a)
      cc="$prebuilt/bin/aarch64-linux-android${api}-clang"
      goarch=arm64
      ;;
    armeabi-v7a)
      cc="$prebuilt/bin/armv7a-linux-androideabi${api}-clang"
      goarch=arm
      goarm=7
      ;;
    x86_64)
      # 安卓模拟器（Google 官方 x86_64 / ps16k 镜像）用；模拟器没有 ARM 翻译执行权，
      # arm64 引擎 .so 无法 exec，必须出真 x86_64 引擎。
      cc="$prebuilt/bin/x86_64-linux-android${api}-clang"
      goarch=amd64
      ;;
    *)
      echo "unsupported abi: $abi" >&2
      exit 1
      ;;
  esac
  # CGO 若链入 C++（Go 1.27 + 新依赖更易触发），须用 NDK clang++，否则会落到主机 g++ 链 AArch64。
  cxx="${cc}++"
  local jni_dir="$ROOT/flutter/android/app/src/main/jniLibs/$abi"
  mkdir -p "$jni_dir"
  # anet（torrent 间接依赖）在 Go 1.23+ 仍用 //go:linkname 访问 net.zoneCache。
  # 引擎从 nativeLibraryDir 直接 exec，动态链接器不会搜可执行文件所在目录，
  # 即使 APK 里已有 libc++_shared.so 也加载不到。静态链入 libc++。
  local ldflags="-s -w -checklinkname=0 -extld=${cxx} -extldflags=-static-libstdc++"
  echo "==> android $abi (GOARCH=$goarch${goarm:+ GOARM=$goarm})"
  if [[ -n "$goarm" ]]; then
    CGO_ENABLED=1 GOOS=android GOARCH="$goarch" GOARM="$goarm" CC="$cc" CXX="$cxx" \
      go build -tags kotv_android -ldflags "$ldflags" -o "$jni_dir/libkotv_engine.so" ./cmd/engine
  else
    CGO_ENABLED=1 GOOS=android GOARCH="$goarch" CC="$cc" CXX="$cxx" \
      go build -tags kotv_android -ldflags "$ldflags" -o "$jni_dir/libkotv_engine.so" ./cmd/engine
  fi
  # 直接 exec 时动态链接器只提供系统库；再出现 libc++_shared 就是这次的启动失败。
  if "$prebuilt/bin/llvm-readelf" -d "$jni_dir/libkotv_engine.so" | grep -F 'libc++_shared.so' >/dev/null; then
    echo "ERROR: $jni_dir/libkotv_engine.so still NEEDED libc++_shared.so" >&2
    "$prebuilt/bin/llvm-readelf" -d "$jni_dir/libkotv_engine.so" >&2 || true
    exit 1
  fi
  echo "built $jni_dir/libkotv_engine.so"
}

case "$TARGET" in
  host)
    go build -o "$OUT_DIR/$NAME" ./cmd/engine
    chmod +x "$OUT_DIR/$NAME"
    echo "built $OUT_DIR/$NAME"
    ;;
  android)
    resolve_ndk
    # KOTV_ENGINE_ABIS 可指定子集/追加 x86_64；默认仍是手机+电视双架构。
    for abi in ${KOTV_ENGINE_ABIS:-arm64-v8a armeabi-v7a}; do
      build_android_abi "$abi"
    done
    ;;
  android-x64|android-x86_64)
    resolve_ndk
    build_android_abi x86_64
    ;;
  android-arm64)
    resolve_ndk
    build_android_abi arm64-v8a
    ;;
  android-arm|android-armv7|android-armeabi-v7a)
    resolve_ndk
    build_android_abi armeabi-v7a
    ;;
  *)
    echo "usage: $0 [host|android|android-arm64|android-arm|android-x64]" >&2
    exit 1
    ;;
esac
