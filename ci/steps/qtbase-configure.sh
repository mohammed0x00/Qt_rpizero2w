#!/usr/bin/env bash
# Configure qtbase: EGLFS (KMS/GBM, OpenGL ES 2) + LinuxFB, SSL with the
# OpenSSL runtime backend, mtdev off, installed to ROOT/qt-target with the
# device prefix /usr/local/qt6.
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

source_dir="$ROOT/qt-source/qtbase-everywhere-src-$QT_VERSION"
build_dir="$ROOT/qt-build/qtbase"
openssl_prefix="$ROOT/dependencies/openssl"
mkdir -p "$build_dir" "$ROOT/qt-target"
printf '%s\n' "Qt $QT_VERSION; Cortex-A53; Bookworm arm64" > "$ROOT/qt-target/.rpi-zero2w-aarch64-managed"

tls_options=(
    "-DINPUT_openssl=runtime"
    "-DFEATURE_ssl=ON"
    "-DFEATURE_openssl=ON"
    "-DFEATURE_openssl_runtime=ON"
    "-DFEATURE_openssl_linked=OFF"
    "-DOPENSSL_ROOT_DIR=$openssl_prefix"
    "-DOPENSSL_INCLUDE_DIR=$openssl_prefix/include"
    "-DOPENSSL_SSL_LIBRARY=$openssl_prefix/lib/libssl.so"
    "-DOPENSSL_CRYPTO_LIBRARY=$openssl_prefix/lib/libcrypto.so"
    "-DOPENSSL_USE_STATIC_LIBS=OFF"
    "-DQT_HOST_PATH=$HOST_QT"
)
graphics_options=(
    "-DINPUT_opengl=es2"
    "-DFEATURE_opengl=ON"
    "-DFEATURE_opengles2=ON"
    "-DFEATURE_egl=ON"
    "-DFEATURE_eglfs=ON"
    "-DFEATURE_kms=ON"
    "-DFEATURE_gbm=ON"
    "-DFEATURE_eglfs_gbm=ON"
    "-DFEATURE_linuxfb=ON"
    "-DFEATURE_evdev=ON"
    "-DFEATURE_libudev=ON"
    "-DFEATURE_libinput=ON"
    "-DFEATURE_xkbcommon=ON"
    # mtdev makes evdevtouch treat single-touch ADS7846 panels as multi-touch
    # (ABS_MT ranges 0..0), so every touch position becomes NaN.
    "-DFEATURE_mtdev=OFF"
    "-DFEATURE_xcb=OFF"
    "-DQT_QPA_DEFAULT_PLATFORM=eglfs"
)
# Qt Wayland needs Qt Gui's wayland feature (only when qtwayland is built).
module_selected qtwayland && graphics_options+=( "-DFEATURE_wayland=ON" )

cd "$build_dir"
bash "$source_dir/configure" \
    -release -opensource -confirm-license \
    -nomake examples -nomake tests \
    -opengl es2 -no-xcb -openssl-runtime \
    -qt-host-path "$HOST_QT" \
    -extprefix "$ROOT/qt-target" \
    -prefix /usr/local/qt6 \
    -- \
    -DCMAKE_TOOLCHAIN_FILE="$ROOT/toolchain-zero2w-aarch64.cmake" \
    "${tls_options[@]}" "${graphics_options[@]}"

configuration_fingerprint > "$build_dir/.sdk-configured"
summary "<details><summary>qtbase config.summary</summary>" "" '```' \
    "$(cat "$build_dir/config.summary")" '```' "</details>"
