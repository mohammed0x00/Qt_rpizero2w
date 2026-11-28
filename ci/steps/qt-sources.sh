#!/usr/bin/env bash
# Download, verify and extract the Qt source archives for the given modules.
# Usage: qt-sources.sh MODULE...   (unselected modules are ignored)
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

qt_series="${QT_VERSION%.*}" base_url=""
for candidate in \
    "https://download.qt.io/archive/qt/$qt_series/$QT_VERSION/submodules" \
    "https://download.qt.io/official_releases/qt/$qt_series/$QT_VERSION/submodules"; do
    if curl -fsIL --retry 3 -o /dev/null "$candidate/qtbase-everywhere-src-${QT_VERSION}.tar.xz.sha256"; then
        base_url="$candidate"; break
    fi
done
[[ -n "$base_url" ]] || die "Could not find Qt $QT_VERSION sources on download.qt.io"
printf 'Source mirror: %s\n' "$base_url"

mkdir -p "$ROOT/qt-source"
cd "$ROOT/qt-source"
for module in "$@"; do
    [[ "$module" == qtbase ]] || module_selected "$module" || continue
    name="${module}-everywhere-src-${QT_VERSION}"
    [[ -f "$name/CMakeLists.txt" ]] && continue
    download_file "$base_url/$name.tar.xz" "$name.tar.xz"
    download_file "$base_url/$name.tar.xz.sha256" "$name.tar.xz.sha256"
    sha256sum -c "$name.tar.xz.sha256" || die "Checksum failed for $module"
    tar -xJf "$name.tar.xz"
    [[ -f "$name/CMakeLists.txt" ]] || die "Could not extract $module"
    rm -f -- "$name.tar.xz"   # keep only the extracted tree
    printf '%-22s %s\n' "$module" "$(human_size "$name")"
done
