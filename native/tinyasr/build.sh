#!/usr/bin/env bash
# Rebuilds android/app/src/main/jniLibs/*/libnotelink_asr.so. Only needed when
# the engine, the patch or jni.c change; the app build uses the committed files.
# Needs: git, rustup, and ANDROID_NDK (r27 or later).
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
out="$here/../../android/app/src/main/jniLibs"
commit=c2e03f26442ab2e4b9e14c3919a85eede2f86d84
api=24
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

git -C "$work" init -q src
cd "$work/src"
# Without the models (over 1 GB): the app downloads the one it needs.
git fetch -q --depth 1 --filter=blob:none https://github.com/dkaraush/tinyasr "$commit"
git sparse-checkout set --no-cone '/*' '!/models' '!/web'
git checkout -q FETCH_HEAD
git apply "$here/notelink-alternatives.patch"

bin="$(ls -d "$ANDROID_NDK"/toolchains/llvm/prebuilt/*/bin)"
build() { # rust target, clang prefix, ABI
  rustup target add "$1" >/dev/null 2>&1
  cargo rustc --release --features c-api --target "$1" --crate-type staticlib
  mkdir -p "$out/$3"
  "$bin/$2$api-clang" -shared -O2 -fvisibility=hidden -I include "$here/jni.c" "target/$1/release/libtinyasr.a" \
    -o "$out/$3/libnotelink_asr.so" -Wl,--gc-sections -Wl,--exclude-libs,ALL -Wl,-z,max-page-size=16384 -lm -ldl -s
}
build aarch64-linux-android aarch64-linux-android arm64-v8a
# 32-bit phones: every one with Android 7+ has NEON, which the engine needs.
build thumbv7neon-linux-androideabi armv7a-linux-androideabi armeabi-v7a
build x86_64-linux-android x86_64-linux-android x86_64
ls -l "$out"/*/
