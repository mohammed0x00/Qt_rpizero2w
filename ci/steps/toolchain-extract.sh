#!/usr/bin/env bash
# Extract the toolchain and check that it is GCC 12.
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

archive="$ROOT/toolchains/downloads/$GNU_TOOLCHAIN_ARCHIVE"
if [[ ! -x "$TOOLCHAIN_ROOT/bin/aarch64-none-linux-gnu-g++" ]]; then
    say "Extracting $GNU_TOOLCHAIN_ARCHIVE"
    rm -rf -- "$TOOLCHAIN_ROOT"
    tar -xJf "$archive" -C "$ROOT/toolchains"
fi
[[ -x "$TOOLCHAIN_ROOT/bin/aarch64-none-linux-gnu-gcc" ]] \
    || die "The Arm GNU Toolchain archive has an unexpected layout"
version="$("$TOOLCHAIN_ROOT/bin/aarch64-none-linux-gnu-gcc" -dumpfullversion -dumpversion)"
[[ "$version" == 12.* ]] || die "Expected GCC 12, but the compiler reports $version"
printf 'Cross compiler: GCC %s (%s)\n' "$version" "$TOOLCHAIN_ROOT"
# The archive is not part of the SDK; free the space now.
rm -rf -- "$ROOT/toolchains/downloads"
summary "- Cross compiler: GCC **$version**, $(human_size "$TOOLCHAIN_ROOT") extracted"
