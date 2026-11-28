#!/usr/bin/env bash
# Decompress the image, loop-mount the root partition read-only and copy it
# into ROOT/sysroot. The image files are deleted afterwards to save space.
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

image="${1:?image path}"
raw_image="$image"
mount_dir="$(mktemp -d)"
loop_device=""
cleanup() {
    set +e
    mountpoint -q "$mount_dir" && sudo umount "$mount_dir"
    [[ -n "$loop_device" ]] && sudo losetup -d "$loop_device" 2>/dev/null
    rmdir "$mount_dir" 2>/dev/null
}
trap cleanup EXIT

if [[ "$image" == *.xz ]]; then
    raw_image="${image%.xz}"
    say "Decompressing $(basename "$image")"
    xz -T0 -dc -- "$image" > "${raw_image}.part"
    mv -- "${raw_image}.part" "$raw_image"
    rm -f -- "$image"   # the compressed image is no longer needed
fi

loop_device="$(sudo losetup --find --partscan --show "$raw_image")"
root_partition="${loop_device}p2"
for _ in 1 2 3 4 5; do [[ -b "$root_partition" ]] && break; sleep 1; done
[[ -b "$root_partition" ]] || die "Root partition not found: $root_partition"
sudo mount -o ro "$root_partition" "$mount_dir"

grep -qi 'bookworm' "$mount_dir/etc/os-release" || die "The selected image is not Bookworm"
[[ -d "$mount_dir/usr/lib/aarch64-linux-gnu" ]] || die "The selected image is not arm64"

say "Extracting the Bookworm arm64 sysroot"
mkdir -p "$ROOT/sysroot"
# Device nodes, FIFOs and sockets are never used by a cross-compiler and
# cannot be recreated by an unprivileged tar, so pseudo-filesystem contents
# are skipped (the empty directories are kept).
sudo rsync -aHAX --delete --no-devices --no-specials \
    --exclude='/dev/*' --exclude='/proc/*' --exclude='/sys/*' --exclude='/run/*' \
    "$mount_dir/" "$ROOT/sysroot/"
sudo chown -R "$(id -u):$(id -g)" "$ROOT/sysroot"
chmod -R u+rwX "$ROOT/sysroot"   # later stages must be able to pack every file
special="$(find "$ROOT/sysroot" \( -type b -o -type c -o -type p -o -type s \) -print -delete | wc -l)"
printf 'Removed %s special files\n' "$special"
printf '%s\n' "$(basename "$image")" > "$ROOT/sysroot/.rpi-zero2w-aarch64-managed"

cleanup
trap - EXIT
rm -rf -- "$ROOT/images"

# shellcheck disable=SC1091
pretty="$(. "$ROOT/sysroot/etc/os-release" && printf '%s' "$PRETTY_NAME")"
summary "- Root filesystem: $pretty, $(human_size "$ROOT/sysroot") copied"
