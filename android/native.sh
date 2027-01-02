#!/usr/bin/env bash
# Build from android/ with Go 1.26.1, Android NDK r28c and a POSIX shell.
# Based on guohuiyuan/go-music-dl 848e9e3 desktop_app/android (AGPL-3.0).
set -euo pipefail
cd "$(dirname "$0")"
: "${ANDROID_NDK_HOME:=${ANDROID_HOME}/ndk/28.2.13676358}"
host=linux-x86_64
if [[ $(uname) == Darwin ]]; then host=darwin-x86_64; fi
export GOOS=android CGO_ENABLED=1 GOWORK=off
for abi in ${ABIS:-arm64-v8a x86_64 armeabi-v7a x86}; do
    case "$abi" in
      arm64-v8a) arch=arm64; triple=aarch64 ;;
      x86_64) arch=amd64; triple=x86_64 ;;
      armeabi-v7a) arch=arm; triple=armv7a; export GOARM=7 ;;
      x86) arch=386; triple=i686 ;;
      *) exit 1 ;;
    esac
    suffix=android
    if [[ "$arch" == arm ]]; then suffix=androideabi; fi
    export GOARCH=$arch CC="$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/$host/bin/$triple-linux-${suffix}26-clang"
    mkdir -p "build/libs/$abi"
    echo "Building $abi"
    go build -mod=readonly -trimpath -buildmode=c-shared -ldflags="-s -w -extldflags=-Wl,-z,max-page-size=16384" -o "build/libs/$abi/libunora.so" ./backend
done
python3 notices.py
