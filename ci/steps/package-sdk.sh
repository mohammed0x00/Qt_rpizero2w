#!/usr/bin/env bash
# Assemble and compress the redistributable SDK with maximum xz compression.
# Contents: cross toolchain, sysroot, target Qt, host Qt, OpenSSL prefix,
# CMake toolchain file, deployment helpers. Build trees, sources, images
# and APT caches are left out.
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

name="rpi-zero2w-aarch64-qt-${QT_VERSION}-sdk"
out_dir="${PACKAGE_DIR:?}"
mkdir -p "$out_dir"
cd "$ROOT"

# Small record of how this SDK was built (qtbase config + per-module markers).
mkdir -p build-info
cp qt-build/qtbase/config.summary build-info/qtbase-config.summary
for module in "${SELECTED_MODULES[@]}"; do
    [[ -f "qt-build/$module/config.summary" ]] && cp "qt-build/$module/config.summary" "build-info/$module-config.summary"
done
{
    printf 'Qt %s for Raspberry Pi Zero 2 W (Cortex-A53), Raspberry Pi OS Bookworm arm64\n' "$QT_VERSION"
    printf 'Build recipe: %s\n' "$BUILD_RECIPE"
    printf 'Built: %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    printf 'Commit: %s\n' "${GITHUB_SHA:-unknown}"
    printf 'Workflow run: %s\n' "${GITHUB_SERVER_URL:-}/${GITHUB_REPOSITORY:-}/actions/runs/${GITHUB_RUN_ID:-}"
    printf 'SDK build root: %s\n' "$ROOT"
    printf 'OS image: %s\n' "$(cat sysroot/.rpi-zero2w-aarch64-managed)"
    printf 'Cross compiler: %s\n' "$("$TOOLCHAIN_ROOT/bin/aarch64-none-linux-gnu-gcc" --version | head -n1)"
    printf 'OpenSSL: %s\n' "$(cat dependencies/openssl/.complete)"
    printf 'Add-on modules (%s): %s\n' "${#SELECTED_MODULES[@]}" "${SELECTED_MODULES[*]}"
    printf 'Skipped modules: %s\n' "${SKIP_MODULES:-none}"
} > BUILD-INFO.txt

contents=(
    BUILD-INFO.txt DEPLOYMENT.txt .sdk-build-root build-info
    deploy-qt-runtime.sh relocate-sdk.sh register-qtcreator-kit.sh toolchain-zero2w-aarch64.cmake
    toolchains/"$GNU_TOOLCHAIN_DIR" sysroot qt-target "host-tools/Qt/$QT_VERSION/gcc_64"
    dependencies/openssl diagnostics
)
raw="$(du -scb "${contents[@]}" | tail -n1 | cut -f1)"
summary "| Part | Size |" "|---|---|"
for part in toolchains sysroot qt-target host-tools dependencies; do
    summary "| $part | $(human_size "$part") |"
done

say "Compressing $((raw / 1048576)) MiB with xz -9e (multi-threaded)"
start=$SECONDS
# Sorting by name groups similar files, which improves the compression ratio.
# The archive's top-level directory is the build root's name so that
# "tar -xJf ... -C /opt" recreates /opt/rpi-zero2w-aarch64-qt.
top="$(basename "$ROOT")"
tar -C "$(dirname "$ROOT")" --sort=name --numeric-owner --owner=0 --group=0 \
    -cf - "${contents[@]/#/$top/}" \
    | xz -9e -T0 --memlimit-compress=75% > "$out_dir/$name.tar.xz"
elapsed=$((SECONDS - start))
xz -t "$out_dir/$name.tar.xz"
packed="$(stat -c %s "$out_dir/$name.tar.xz")"

# GitHub release assets are limited to 2 GiB each; split larger archives.
cd "$out_dir"
if ((packed > 1900 * 1048576)); then
    split -b 1900M -d -a 2 "$name.tar.xz" "$name.tar.xz.part-"
    rm -f -- "$name.tar.xz"
    files=( "$name".tar.xz.part-* )
    join_note="Join with: cat $name.tar.xz.part-* > $name.tar.xz"
else
    files=( "$name.tar.xz" )
    join_note=""
fi
sha256sum "${files[@]}" > SHA256SUMS
cat SHA256SUMS

ratio="$(awk -v r="$raw" -v p="$packed" 'BEGIN {printf "%.1f%%", 100 * p / r}')"
summary "" "### Compressed SDK" "" \
    "| | |" "|---|---|" \
    "| Uncompressed | $((raw / 1048576)) MiB |" \
    "| Compressed (xz -9e) | **$((packed / 1048576)) MiB** ($ratio of original) |" \
    "| Compression time | $((elapsed / 60)) min $((elapsed % 60)) s |" \
    "| Files | ${files[*]} |" ${join_note:+"| Note | $join_note |"}
output name "$name"
