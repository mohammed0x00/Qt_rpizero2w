#!/usr/bin/env bash
# Pack SDK-relative paths into ARTIFACT_DIR/NAME.tar.zst to hand them to a
# later job. Fast zstd is used here; the final SDK uses xz -9e.
# Usage: pack.sh NAME PATH...
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

name="$1"; shift
mkdir -p "$ARTIFACT_DIR"
archive="$ARTIFACT_DIR/$name.tar.zst"
start=$SECONDS
tar -C "$ROOT" --numeric-owner -cf - "$@" | zstd -T0 -6 -q -o "$archive"
printf 'Packed %s: %s -> %s in %ss\n' "$name" "$(cd "$ROOT" && human_size "$@" | paste -sd+)" \
    "$(human_size "$archive")" "$((SECONDS - start))"
summary "- Handoff artifact \`$name\`: $(human_size "$archive")"
