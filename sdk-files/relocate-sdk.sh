#!/usr/bin/env bash
# Rewrites the absolute SDK path recorded in Qt's CMake/helper text files after
# the SDK was extracted somewhere other than the directory it was built in.
# Binary files are never modified. Safe to run more than once.
set -Eeuo pipefail
sdk_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
old_root="$(cat "$sdk_root/.sdk-build-root")"
if [[ "$old_root" == "$sdk_root" ]]; then
    printf 'SDK already configured for %s\n' "$sdk_root"
    exit 0
fi
printf 'Relocating SDK: %s -> %s\n' "$old_root" "$sdk_root"
count=0
while IFS= read -r -d '' file; do
    sed -i "s|$old_root|$sdk_root|g" "$file"
    count=$((count + 1))
done < <(grep -rlIZF -- "$old_root" "$sdk_root/qt-target" "$sdk_root/host-tools" \
             "$sdk_root"/*.cmake 2>/dev/null || true)
printf '%s\n' "$sdk_root" > "$sdk_root/.sdk-build-root"
printf 'Updated %d files.\n' "$count"
