#!/usr/bin/env bash
# Install the relocatable AArch64 Cortex-A53 CMake toolchain file.
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

install -m 0644 "$REPO_DIR/sdk-files/toolchain-zero2w-aarch64.cmake" \
    "$ROOT/toolchain-zero2w-aarch64.cmake"
summary "- CMake toolchain file written: \`toolchain-zero2w-aarch64.cmake\`"
