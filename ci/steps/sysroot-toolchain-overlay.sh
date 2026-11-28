#!/usr/bin/env bash
# Raspberry Pi OS images omit libc6-dev. Add the self-consistent glibc 2.36
# development set (headers, crt*.o, linker scripts) from the Arm toolchain.
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

compiler_sysroot="$("$TOOLCHAIN_ROOT/bin/aarch64-none-linux-gnu-gcc" -print-sysroot)"
[[ -n "$compiler_sysroot" && -d "$compiler_sysroot" ]] \
    || die "The Arm GNU Toolchain did not provide a usable sysroot"
compiler_sysroot="$(realpath -e "$compiler_sysroot")"
case "$compiler_sysroot/" in
    "$TOOLCHAIN_ROOT/"*) ;;
    *) die "Compiler sysroot is outside the managed toolchain: $compiler_sysroot" ;;
esac

say "Adding missing development files to the sysroot"
# Keep Raspberry Pi runtime files; add missing files, then replace the
# standard header set as one unit (mixing glibc header sets breaks builds).
rsync -a --ignore-existing --exclude='/usr/include/' "$compiler_sysroot/" "$ROOT/sysroot/"
mkdir -p "$ROOT/sysroot/usr/include"
rsync -a --checksum "$compiler_sysroot/usr/include/" "$ROOT/sysroot/usr/include/"
printf '%s\n' "$compiler_sysroot" > "$ROOT/sysroot/.arm-gnu-${GNU_TOOLCHAIN_VERSION}-development-overlay"

for required_file in crt1.o crti.o crtn.o libc.so; do
    [[ -n "$(find "$ROOT/sysroot" -type f -name "$required_file" -print -quit)" ]] \
        || die "Completed sysroot is still missing $required_file"
done
[[ -f "$ROOT/sysroot/usr/include/stdio.h" ]] || die "Sysroot is missing the C library headers"
summary "- glibc 2.36 development overlay from the Arm toolchain added"
