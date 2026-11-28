cmake_minimum_required(VERSION 3.18)
include_guard(GLOBAL)

set(CMAKE_SYSTEM_NAME Linux)
set(CMAKE_SYSTEM_PROCESSOR aarch64)

# Resolve SDK paths relative to this file so the SDK remains relocatable.
get_filename_component(RPI_ZERO2W_SDK_ROOT
    "${CMAKE_CURRENT_LIST_DIR}" ABSOLUTE)
set(TARGET_SYSROOT "${RPI_ZERO2W_SDK_ROOT}/sysroot")
set(TARGET_QT "${RPI_ZERO2W_SDK_ROOT}/qt-target")
set(CROSS_ROOT
    "${RPI_ZERO2W_SDK_ROOT}/toolchains/arm-gnu-toolchain-12.2.rel1-x86_64-aarch64-none-linux-gnu")

set(CMAKE_SYSROOT "${TARGET_SYSROOT}")
set(CMAKE_C_COMPILER "${CROSS_ROOT}/bin/aarch64-none-linux-gnu-gcc")
set(CMAKE_CXX_COMPILER "${CROSS_ROOT}/bin/aarch64-none-linux-gnu-g++")
set(CMAKE_ASM_COMPILER "${CROSS_ROOT}/bin/aarch64-none-linux-gnu-gcc")
set(CMAKE_AR "${CROSS_ROOT}/bin/aarch64-none-linux-gnu-ar")
set(CMAKE_RANLIB "${CROSS_ROOT}/bin/aarch64-none-linux-gnu-ranlib")
set(CMAKE_STRIP "${CROSS_ROOT}/bin/aarch64-none-linux-gnu-strip")
set(CMAKE_READELF "${CROSS_ROOT}/bin/aarch64-none-linux-gnu-readelf")
set(CMAKE_OBJCOPY "${CROSS_ROOT}/bin/aarch64-none-linux-gnu-objcopy")
set(CMAKE_OBJDUMP "${CROSS_ROOT}/bin/aarch64-none-linux-gnu-objdump")

# Raspberry Pi Zero 2 W is a Cortex-A53. AArch64 already defines the
# floating-point and Advanced SIMD ABI, so ARM32 -mfpu/-mfloat-abi flags
# must not be used here.
set(CMAKE_C_FLAGS_INIT "-mcpu=cortex-a53")
set(CMAKE_CXX_FLAGS_INIT "-mcpu=cortex-a53")
set(CMAKE_ASM_FLAGS_INIT "-mcpu=cortex-a53")

# Raspberry Pi OS keeps libraries in Debian multiarch directories. Let CMake
# search them, and let the linker resolve indirect dependencies there (for
# example libEGL.so.1 -> libGLdispatch.so.0, libinput.so.10 -> libwacom.so.9).
set(CMAKE_LIBRARY_ARCHITECTURE aarch64-linux-gnu)
set(RPI_ZERO2W_RPATH_LINK
    "-Wl,-rpath-link,${TARGET_SYSROOT}/lib/aarch64-linux-gnu -Wl,-rpath-link,${TARGET_SYSROOT}/usr/lib/aarch64-linux-gnu")

set(CMAKE_EXE_LINKER_FLAGS_INIT "-Wl,-O1 -Wl,--as-needed ${RPI_ZERO2W_RPATH_LINK}")
set(CMAKE_SHARED_LINKER_FLAGS_INIT "-Wl,-O1 -Wl,--as-needed ${RPI_ZERO2W_RPATH_LINK}")
set(CMAKE_MODULE_LINKER_FLAGS_INIT "-Wl,-O1 -Wl,--as-needed ${RPI_ZERO2W_RPATH_LINK}")

set(ENV{PKG_CONFIG_PATH} "")
set(ENV{PKG_CONFIG_SYSROOT_DIR} "${TARGET_SYSROOT}")
set(ENV{PKG_CONFIG_LIBDIR}
    "${TARGET_SYSROOT}/usr/lib/aarch64-linux-gnu/pkgconfig:${TARGET_SYSROOT}/usr/lib/pkgconfig:${TARGET_SYSROOT}/usr/share/pkgconfig")

list(PREPEND CMAKE_PREFIX_PATH "${TARGET_QT}")
set(CMAKE_FIND_ROOT_PATH "${TARGET_SYSROOT}" "${TARGET_QT}")
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_PACKAGE ONLY)

set(QT_QPA_DEFAULT_PLATFORM eglfs CACHE STRING "" FORCE)
