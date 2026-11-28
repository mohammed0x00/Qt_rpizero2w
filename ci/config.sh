# shellcheck shell=bash
# Build configuration shared by every workflow stage. These values are the
# same as in build-rpi-zero2w-aarch64-qt-6.8.3.sh (recipe 4).

QT_VERSION="6.8.3"
GNU_TOOLCHAIN_VERSION="12.2.rel1"
GNU_TOOLCHAIN_DIR="arm-gnu-toolchain-${GNU_TOOLCHAIN_VERSION}-x86_64-aarch64-none-linux-gnu"
GNU_TOOLCHAIN_ARCHIVE="${GNU_TOOLCHAIN_DIR}.tar.xz"
GNU_TOOLCHAIN_URL="https://developer.arm.com/-/media/Files/downloads/gnu/${GNU_TOOLCHAIN_VERSION}/binrel/${GNU_TOOLCHAIN_ARCHIVE}"
IMAGE_URL="${IMAGE_URL:-https://downloads.raspberrypi.com/raspios_arm64/images/raspios_arm64-2025-05-13/2025-05-13-raspios-bookworm-arm64.img.xz}"

# Recipe 3 adds EGLFS (KMS/GBM, OpenGL ES 2) beside LinuxFB.
# Recipe 4 disables mtdev so evdevtouch works with single-touch ADS7846.
BUILD_RECIPE=4

# Stop before configuring a module when less disk space than this is free.
MIN_FREE_GIB=6

# "dev-package:runtime-package". The runtime version found in the sysroot is
# requested so headers match the libraries on the device.
GRAPHICS_DEV_PACKAGES=(
    libdrm-dev:libdrm2
    libgbm-dev:libgbm1
    libudev-dev:libudev1
    libinput-dev:libinput10
    libevdev-dev:libevdev2
    libmtdev-dev:libmtdev1
    libxkbcommon-dev:libxkbcommon0
)

# Optional: a package whose runtime library is not in the image is skipped.
MODULE_DEV_PACKAGES=(
    libffi-dev:libffi8
    libwayland-dev:libwayland-client0
    libasound2-dev:libasound2
    libpulse-dev:libpulse0
    libpcre2-dev:libpcre2-8-0
    libglib2.0-dev:libglib2.0-0
    liborc-0.4-dev:liborc-0.4-0
    libgstreamer1.0-dev:libgstreamer1.0-0
    libgstreamer-plugins-base1.0-dev:libgstreamer-plugins-base1.0-0
    libgstreamer-plugins-bad1.0-dev:libgstreamer-plugins-bad1.0-0
    libbluetooth-dev:libbluetooth3
    libunwind-dev:libunwind8
    libdw-dev:libdw1
    libelf-dev:libelf1
    liblzma-dev:liblzma5
    libzstd-dev:libzstd1
    libbz2-dev:libbz2-1.0
    libmount-dev:libmount1
    libblkid-dev:libblkid1
    libselinux1-dev:libselinux1
    libsepol-dev:libsepol2
    libx11-xcb-dev:libx11-xcb1
    libgudev-1.0-dev:libgudev-1.0-0
)

# Every Qt 6.8.3 add-on module except qtwebengine/qtwebview (Chromium),
# qtactiveqt (Windows) and qtdoc, in dependency order.
QT_ADDON_MODULES=(
    qtshadertools qtsvg qtimageformats qtlanguageserver qtdeclarative
    qtserialport qtserialbus qtwebsockets qthttpserver qtnetworkauth
    qtpositioning qtlocation qtsensors qtconnectivity qtwebchannel qtscxml
    qtremoteobjects qt5compat qttools qttranslations qtquicktimeline
    qtquick3d qtquick3dphysics qtmultimedia qtspeech qtcharts qtdatavis3d
    qtgraphs qtlottie qt3d qtvirtualkeyboard qtwayland qtgrpc
    qtquickeffectmaker
)

# Host-Qt modules installed with aqt (code generators used while
# cross-building). "-m all" is avoided: it adds GBs of debug info/WebEngine.
HOST_QT_AQT_MODULES=(
    qt3d qt5compat qtcharts qtconnectivity qtdatavis3d qtgraphs
    qtgrpc qthttpserver qtimageformats qtlanguageserver qtlocation
    qtlottie qtmultimedia qtnetworkauth qtpositioning qtquick3d
    qtquick3dphysics qtquickeffectmaker qtquicktimeline
    qtremoteobjects qtscxml qtsensors qtserialbus qtserialport
    qtshadertools qtspeech qtvirtualkeyboard qtwaylandcompositor
    qtwebchannel qtwebsockets
)

# "module:path-in-host-Qt" code generators required by the add-on modules.
HOST_QT_TOOLS=(
    qtshadertools:bin/qsb
    qtdeclarative:libexec/qmlcachegen
    qttools:bin/lrelease
    qttranslations:bin/lrelease
    qtwayland:libexec/qtwaylandscanner
    qtremoteobjects:libexec/repc
    qtscxml:libexec/qscxmlc
    qtgrpc:libexec/qtprotobufgen
    qtquick3d:bin/balsam
    qtquick3d:bin/shadergen
)
