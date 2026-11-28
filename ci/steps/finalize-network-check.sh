#!/usr/bin/env bash
# Cross-build the qt-network-check TLS diagnostic with the finished SDK. This
# is also an end-to-end test of qt-cmake + the toolchain file.
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

source_dir="$ROOT/diagnostics/network-check"
build_dir="$ROOT/qt-build/network-check"
mkdir -p "$source_dir"
cp "$REPO_DIR/sdk-files/diagnostics/network-check/"* "$source_dir/"
bash "$ROOT/qt-target/bin/qt-cmake" -S "$source_dir" -B "$build_dir" \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_TOOLCHAIN_FILE="$ROOT/toolchain-zero2w-aarch64.cmake"
cmake --build "$build_dir" --parallel "$JOBS"
mkdir -p "$ROOT/qt-target/libexec"
cp "$build_dir/qt-network-check" "$ROOT/qt-target/libexec/qt-network-check"
rm -rf -- "$build_dir"
verify_aarch64_elf "$ROOT/qt-target/libexec/qt-network-check"
abi="$(verify_bookworm_abi "$ROOT/qt-target/libexec/qt-network-check")"; echo "$abi"
summary "- qt-network-check cross-built with qt-cmake (${abi#ABI requirements: })"
