#!/usr/bin/env bash
# Download the Raspberry Pi OS Bookworm 64-bit image and verify its checksum.
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

mkdir -p "$ROOT/images"
image="$ROOT/images/$(basename "$IMAGE_URL")"
[[ "$image" == *.img || "$image" == *.img.xz ]] || die "Image must end in .img or .img.xz"
say "Downloading $(basename "$IMAGE_URL")"
download_file "$IMAGE_URL" "$image"
if download_file "${IMAGE_URL}.sha256" "${image}.sha256"; then
    (cd "$ROOT/images" && sha256sum -c "$(basename "${image}.sha256")") \
        || die "Raspberry Pi OS image checksum failed"
    verified="SHA-256 verified"
else
    warn "No checksum sidecar found for $IMAGE_URL"
    verified="**no checksum available**"
fi
output image "$image"
summary "- OS image: \`$(basename "$image")\` ($(human_size "$image")), $verified"
