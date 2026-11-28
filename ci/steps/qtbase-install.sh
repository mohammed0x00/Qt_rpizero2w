#!/usr/bin/env bash
# Install qtbase into ROOT/qt-target, then drop its object files.
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

build_dir="$ROOT/qt-build/qtbase"
cmake --install "$build_dir" || die "qtbase installation failed"
[[ -f "$ROOT/qt-target/lib/cmake/Qt6Core/Qt6CoreTargets.cmake" ]] \
    || die "qtbase installation is incomplete: Qt6CoreTargets.cmake is missing"
configuration_fingerprint > "$build_dir/.sdk-installed"
verify_aarch64_elf "$ROOT/qt-target/lib/libQt6Core.so.6"
abi="$(verify_bookworm_abi "$ROOT/qt-target/lib/libQt6Core.so.6")"; echo "$abi"
summary "- qtbase installed: qt-target is $(human_size "$ROOT/qt-target"); libQt6Core ${abi#ABI requirements: }"

# Later stages only need the configuration record, not the object files.
find "$build_dir" -mindepth 1 -maxdepth 1 \
    ! -name .sdk-configured ! -name .sdk-installed ! -name config.summary ! -name CMakeCache.txt \
    -exec rm -rf -- {} +
rm -rf -- "$ROOT/qt-source"
printf 'Free disk after pruning qtbase objects: %s GiB\n' "$(free_gib "$ROOT")"
