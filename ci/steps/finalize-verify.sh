#!/usr/bin/env bash
# Verify the finished AArch64 SDK: ELF machine, Bookworm ABI, EGLFS/LinuxFB,
# TLS, touch (no mtdev), QML and every selected add-on module.
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

qt="$ROOT/qt-target"
summary "| Component | Check | Result |" "|---|---|---|"
check_library() {
    local library="$1" abi
    [[ -e "$library" ]] || die "Required component was not installed: ${library#"$ROOT/"}"
    verify_aarch64_elf "$library"
    abi="$(verify_bookworm_abi "$library")"; echo "$abi"
    summary "| \`${library#"$qt/"}\` | AArch64, ${abi#ABI requirements: } | ✅ |"
}
for library in \
    lib/libQt6Core.so.6 lib/libQt6Gui.so.6 lib/libQt6Network.so.6 lib/libQt6Qml.so.6 \
    plugins/tls/libqopensslbackend.so lib/libssl.so.3 lib/libcrypto.so.3 \
    plugins/platforms/libqeglfs.so \
    plugins/egldeviceintegrations/libqeglfs-kms-integration.so \
    lib/libQt6EglFSDeviceIntegration.so.6 lib/libQt6OpenGL.so.6; do
    check_library "$qt/$library"
done
[[ -f "$qt/lib/cmake/Qt6Quick/Qt6QuickConfig.cmake" ]] || die "Qt Quick was not installed"
[[ -f "$qt/plugins/platforms/libqlinuxfb.so" ]] || die "LinuxFB was not installed"
summary "| LinuxFB platform plugin | installed | ✅ |"
touch_plugin="$qt/plugins/generic/libqevdevtouchplugin.so"
[[ -f "$touch_plugin" ]] || die "The evdevtouch plugin was not installed"
if readelf -d "$touch_plugin" | grep -q libmtdev; then
    die "The installed evdevtouch plugin still uses mtdev"
fi
summary "| evdevtouch plugin | no libmtdev dependency | ✅ |"
[[ -d "$qt/qml/QtQuick" ]] || die "Qt Quick QML modules were not installed"
summary "| Qt Quick QML modules | installed | ✅ |"
if module_selected qtvirtualkeyboard &&
   [[ ! -f "$qt/plugins/platforminputcontexts/libqtvirtualkeyboardplugin.so" ]]; then
    warn "Qt Virtual Keyboard input-context plugin was not found"
fi
missing=""
for module in "${SELECTED_MODULES[@]}"; do
    [[ -f "$ROOT/qt-build/$module/.sdk-installed" ]] || missing+=" $module"
done
[[ -z "$missing" ]] || die "These modules were not installed:$missing"
summary "| Add-on modules | ${#SELECTED_MODULES[@]} installed | ✅ |"
module_selected qtserialport && check_library "$qt/lib/libQt6SerialPort.so.6"
if module_selected qtmultimedia &&
   [[ -z "$(find "$qt/plugins/multimedia" -name '*.so' -print -quit 2>/dev/null)" ]]; then
    warn "Qt Multimedia has no backend plugin (GStreamer/FFmpeg not found)"
    summary "| Qt Multimedia backend | none found | ⚠️ |"
elif module_selected qtmultimedia; then
    summary "| Qt Multimedia backend | $(find "$qt/plugins/multimedia" -name '*.so' -printf '%f ') | ✅ |"
fi
say "SDK verified: ${#SELECTED_MODULES[@]} add-on modules: ${SELECTED_MODULES[*]}"
