#!/usr/bin/env bash
set -Eeuo pipefail
# Run on the BUILD HOST to populate an app/package staging directory.
# This copies the SDK runtime; it does not compile/copy the app or its assets.
sdk_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
if (($# != 1)) || [[ "$1" == --help || "$1" == -h ]]; then
    printf 'Usage: bash %s APP_DIRECTORY\n' "$0"
    printf 'Example: bash %s ./package/opt/sterilizer-conveyor\n' "$0"
    exit 0
fi
app_dir="$(realpath -m -- "$1")"
[[ "$app_dir" != / ]] || { printf 'Refusing to use /\n' >&2; exit 1; }
case "$app_dir/" in
    "$sdk_root/qt-target/"*|"$sdk_root/sysroot/"*|"$sdk_root/qt-build/"*|"$sdk_root/dependencies/"*)
        printf 'Use an app/package staging directory outside SDK internals\n' >&2; exit 1 ;;
esac
qt_dir="$sdk_root/qt-target"
for required in plugins/tls/libqopensslbackend.so lib/libssl.so.3 lib/libcrypto.so.3 libexec/qt-network-check; do
    [[ -f "$qt_dir/$required" ]] || { printf 'Missing SDK runtime: %s\n' "$required" >&2; exit 1; }
done
mkdir -p "$app_dir/lib" "$app_dir/plugins" "$app_dir/qml" "$app_dir/licenses"
# Copy all shared Qt libraries and their symlinks, not CMake development files.
while IFS= read -r -d '' library; do
    cp -a "$library" "$app_dir/lib/"
done < <(find "$qt_dir/lib" -maxdepth 1 \( -type f -o -type l \) -name '*.so*' -print0)
# Preserve the plugin type directories, including tls, imageformats and input.
rsync -a "$qt_dir/plugins/" "$app_dir/plugins/"
rsync -a "$qt_dir/qml/" "$app_dir/qml/"
rsync -a "$qt_dir/licenses/" "$app_dir/licenses/"
cp "$qt_dir/libexec/qt-network-check" "$app_dir/qt-network-check"
cat > "$app_dir/qt.conf" <<'CONF'
[Paths]
Prefix=.
Libraries=lib
Plugins=plugins
QmlImports=qml
CONF
cat > "$app_dir/run-with-qt-runtime.sh" <<'RUN'
#!/bin/sh
set -eu
runtime_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
export LD_LIBRARY_PATH="$runtime_dir/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export QT_PLUGIN_PATH="$runtime_dir/plugins"
export QML_IMPORT_PATH="$runtime_dir/qml"
export QML2_IMPORT_PATH="$runtime_dir/qml"
# eglfs (GPU, KMS/GBM) is the built-in default. QT_QPA_PLATFORM=linuxfb
# selects the framebuffer plugin, which needs Qt Quick's software renderer.
case "${QT_QPA_PLATFORM:-eglfs}" in
    linuxfb*)
        export QT_QUICK_BACKEND="${QT_QUICK_BACKEND:-software}" ;;
    eglfs*)
        export QT_QPA_EGLFS_INTEGRATION="${QT_QPA_EGLFS_INTEGRATION:-eglfs_kms}" ;;
esac
if [ -d "$runtime_dir/fonts" ]; then
    export QT_QPA_FONTDIR="$runtime_dir/fonts"
fi
if [ "$#" -eq 0 ]; then
    printf 'Usage: %s EXECUTABLE [ARGS...]\n' "$0" >&2
    exit 2
fi
cd "$runtime_dir"
exec "$@"
RUN
cat > "$app_dir/check-qt-network.sh" <<'CHECK'
#!/bin/sh
set -eu
runtime_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
exec "$runtime_dir/run-with-qt-runtime.sh" "$runtime_dir/qt-network-check" "$@"
CHECK
chmod +x "$app_dir/run-with-qt-runtime.sh" "$app_dir/check-qt-network.sh" "$app_dir/qt-network-check"
printf 'Qt runtime copied to %s\n' "$app_dir"
printf 'On the Pi: cd %s && ./check-qt-network.sh\n' "$app_dir"
