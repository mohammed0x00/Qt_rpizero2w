#!/usr/bin/env bash
# Download Bookworm arm64 -dev packages (matching the runtime versions in the
# image) into an isolated APT root and add headers, .so links and pkg-config
# files to the sysroot. Usage: sysroot-dev-packages.sh graphics|modules
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

case "${1:?graphics|modules}" in
    graphics)
        label="EGLFS/KMS"; marker="$ROOT/sysroot/.graphics-dev-complete"
        missing_runtime=die; entries=( "${GRAPHICS_DEV_PACKAGES[@]}" )
        required_files=( usr/include/xf86drm.h usr/include/gbm.h usr/include/libinput.h
            usr/include/libudev.h usr/lib/aarch64-linux-gnu/libdrm.so
            usr/lib/aarch64-linux-gnu/libgbm.so usr/lib/aarch64-linux-gnu/libinput.so ) ;;
    modules)
        label="Qt add-on module"; marker="$ROOT/sysroot/.module-dev-complete"
        missing_runtime=skip; entries=( "${MODULE_DEV_PACKAGES[@]}" )
        required_files=( usr/lib/aarch64-linux-gnu/pkgconfig/glib-2.0.pc ) ;;
    *) die "Unknown package set: $1" ;;
esac

debian_keyring=/usr/share/keyrings/debian-archive-keyring.gpg
rpi_keyring="$ROOT/sysroot/usr/share/keyrings/raspberrypi-archive-keyring.gpg"
[[ -r "$debian_keyring" ]] || die "Install debian-archive-keyring on the host"
[[ -r "$rpi_keyring" ]] || die "The sysroot has no Raspberry Pi archive keyring"

say "Downloading Bookworm arm64 $label development packages"
# libdrm, Mesa (GBM) and several multimedia libraries come from the Raspberry
# Pi archive, so it is listed beside Debian. Both are signature-verified.
isolated_apt "$ROOT/dependencies/bookworm-rpi-apt" "\
deb [arch=arm64 signed-by=$debian_keyring] https://deb.debian.org/debian bookworm main
deb [arch=arm64 signed-by=$debian_keyring] https://deb.debian.org/debian bookworm-updates main
deb [arch=arm64 signed-by=$debian_keyring] https://security.debian.org/debian-security bookworm-security main
deb [arch=arm64 signed-by=$rpi_keyring] https://archive.raspberrypi.com/debian bookworm main"

specs=()
summary "" "<details><summary>$label development packages</summary>" "" \
    "| -dev package | Runtime in image | Requested |" "|---|---|---|"
for entry in "${entries[@]}"; do
    dev_package="${entry%%:*}"
    runtime_package="${entry#*:}"
    runtime_version="$(sysroot_package_version "$runtime_package")"
    if [[ -z "$runtime_version" ]]; then
        [[ "$missing_runtime" == skip ]] \
            || die "The sysroot does not contain $runtime_package; it is required on the device too"
        warn "The image has no $runtime_package; skipping $dev_package (that backend stays disabled)"
        summary "| $dev_package | _missing_ | skipped |"
        continue
    fi
    spec="$dev_package:arm64=$runtime_version"
    if ! LC_ALL=C apt-cache "${APT_OPTIONS[@]}" madison "$dev_package" \
        | awk -v want="$runtime_version" '$3 == want {found=1} END {exit !found}'; then
        warn "$dev_package $runtime_version is no longer published; using the current candidate"
        spec="$dev_package:arm64"
    fi
    specs+=( "$spec" )
    summary "| $dev_package | $runtime_package $runtime_version | \`${spec#*:arm64}\` |"
done
summary "" "</details>"
((${#specs[@]})) || die "No $label development packages could be selected"

stage="$(mktemp -d "$ROOT/dependencies/.devpkgs-XXXXXX")"
mkdir -p "$stage/packages" "$stage/root"
(cd "$stage/packages" && apt-get "${APT_OPTIONS[@]}" download "${specs[@]}")
: > "$stage/manifest"
for package in "$stage/packages/"*.deb; do
    [[ -f "$package" ]] || die "$label package download did not produce .deb files"
    [[ "$(dpkg-deb -f "$package" Architecture)" == arm64 ]] || die "Unexpected architecture in $package"
    dpkg-deb -x "$package" "$stage/root"   # extract only; no maintainer scripts
    printf '%s %s\n' "$(dpkg-deb -f "$package" Package)" "$(dpkg-deb -f "$package" Version)" >> "$stage/manifest"
done

# Never replace a file already in the sysroot: runtime libraries stay those
# of the image.
for directory in usr/include usr/lib usr/share/pkgconfig; do
    [[ -d "$stage/root/$directory" ]] || continue
    mkdir -p "$ROOT/sysroot/$directory"
    rsync -a --ignore-existing "$stage/root/$directory/" "$ROOT/sysroot/$directory/"
done
for required in "${required_files[@]}"; do
    [[ -e "$ROOT/sysroot/$required" ]] \
        || die "$label development file missing or dangling in the sysroot: $required"
done
if [[ "$missing_runtime" == skip ]]; then
    { printf '# packages: %s\n' "${entries[*]}"; cat "$stage/manifest"; } > "$marker"
else
    cp "$stage/manifest" "$marker"
fi
count="$(wc -l < "$stage/manifest")"
rm -rf -- "$stage"
summary "- $label: $count development packages added to the sysroot"
