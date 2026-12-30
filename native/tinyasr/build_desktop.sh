#!/usr/bin/env bash
# Builds the dictation library of the Windows and Mac apps, on the system it is
# for, and leaves it in native/tinyasr/prebuilt/, where hook/build.dart takes
# it from. Run it before `flutter build windows` or `flutter build macos`; an
# app built without it uses the system dictation. Needs git, curl and Rust.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
work="$here/desktop"
out="$here/prebuilt"
. "$here/fetch.sh"

# Fetched every time, so it never keeps an old or half-done engine.
rm -rf "$work/tinyasr"
fetch_engine "$work/tinyasr"
mkdir -p "$work/miniaudio" "$out"
curl -fsSL https://raw.githubusercontent.com/mackron/miniaudio/0.11.22/miniaudio.h -o "$work/miniaudio/miniaudio.h"
echo "9019743287e443c55e5737a7297f38e5e358561701d6db2d905afb114390c410  $work/miniaudio/miniaudio.h" > "$work/miniaudio/sum"
if command -v sha256sum >/dev/null; then sha256sum -c "$work/miniaudio/sum"; else shasum -a 256 -c "$work/miniaudio/sum"; fi

cd "$work"
case "$(uname -s)" in
  Darwin)
    export MACOSX_DEPLOYMENT_TARGET=12.0
    for pair in aarch64:arm64 x86_64:x64; do
      rustup target add "${pair%%:*}-apple-darwin"
      cargo build --release --target "${pair%%:*}-apple-darwin"
      cp "target/${pair%%:*}-apple-darwin/release/libnotelink_asr.dylib" "$out/macos-${pair##*:}.dylib"
    done ;;
  Linux) # only for the tests
    cargo build --release
    cp target/release/libnotelink_asr.so "$out/linux-x64.so" ;;
  *)
    # Static runtime: works without installing anything.
    RUSTFLAGS="-C target-feature=+crt-static" cargo build --release --target x86_64-pc-windows-msvc
    cp target/x86_64-pc-windows-msvc/release/notelink_asr.dll "$out/windows-x64.dll" ;;
esac
ls -l "$out"
