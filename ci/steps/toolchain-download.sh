#!/usr/bin/env bash
# Download the Bookworm-compatible Arm GNU Toolchain and verify its checksum.
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

downloads="$ROOT/toolchains/downloads"
mkdir -p "$downloads"
archive="$downloads/$GNU_TOOLCHAIN_ARCHIVE"
say "Downloading Arm GNU Toolchain $GNU_TOOLCHAIN_VERSION"
download_file "$GNU_TOOLCHAIN_URL" "$archive"
download_file "${GNU_TOOLCHAIN_URL}.sha256asc" "${archive}.sha256asc"
(cd "$downloads" && sha256sum -c "$(basename "${archive}.sha256asc")") \
    || die "Arm GNU Toolchain checksum failed"
summary "- Toolchain archive: \`$GNU_TOOLCHAIN_ARCHIVE\` ($(human_size "$archive")), SHA-256 verified"
