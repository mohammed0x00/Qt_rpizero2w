#!/usr/bin/env bash
# Unpack handoff artifacts (ARTIFACT_DIR/*.tar.zst, in the order given) into
# ROOT and delete each archive once extracted.  Usage: unpack.sh NAME...
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

for name in "$@"; do
    archive="$(find "$ARTIFACT_DIR" -name "$name.tar.zst" -print -quit)"
    [[ -n "$archive" ]] || die "Handoff artifact $name.tar.zst was not downloaded"
    start=$SECONDS
    zstd -T0 -dc -q "$archive" | tar -C "$ROOT" -xf -
    rm -f -- "$archive"
    printf 'Unpacked %s in %ss\n' "$name" "$((SECONDS - start))"
done
printf 'Free disk after unpacking: %s GiB\n' "$(free_gib "$ROOT")"
